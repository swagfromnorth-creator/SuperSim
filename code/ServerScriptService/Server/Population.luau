--!strict
-- Decides which citizens have a body right now.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)
local Paths = require(script.Parent.Paths)
local Bodies = require(script.Parent.Bodies)
local Nav = require(script.Parent.Nav) -- also hides Workspace.NavHelpers in a game

local TICK = 0.25
local SPAWNS_PER_TICK = 6
local HIDDEN_TICKS = 4 -- out of sight this long before a body is removed
local FADE_TIME = 1
local KEEP_BONUS = 40 -- stops people near the limit from flickering in and out

local Population = {}
Population.__index = Population

function Population.new(citizens: { any }, onInteract: (Player, any, string) -> ())
	local random = Random.new(Config.CitizenSeed + 2)
	local paths = {}
	for _, citizen in citizens do
		paths[citizen.id] = Paths.make(random, Config.GridSize, Config.CellSize)
	end

	local interiors = {}
	for _, model in CollectionService:GetTagged("Interior") do
		local interior = { placeId = model:GetAttribute("PlaceId"), door = model.Door, staff = {}, guests = {}, people = {}, lastNear = 0 }
		for _, spot in model:GetDescendants() do
			if spot:IsA("Attachment") and spot.Name == "StaffSpot" then
				table.insert(interior.staff, spot.WorldCFrame)
			elseif spot:IsA("Attachment") and spot.Name == "GuestSpot" then
				table.insert(interior.guests, spot.WorldCFrame)
			end
		end
		table.insert(interiors, interior)
	end

	local self = setmetatable({
		citizens = citizens,
		paths = paths,
		interiors = interiors,
		bodies = {} :: { [string]: any },
		count = 0,
		lastPositions = {} :: { [Player]: Vector3 },
		onInteract = onInteract,
		-- Set by Server.Living: guestsFor(interior) -> number? (how many guests
		-- to fill in, nil = the usual) and onFilled(interior) after a fill.
		guestsFor = nil :: ((any) -> number?)?,
		onFilled = nil :: ((any) -> ())?,
	}, Population)
	Population.current = self
	return self
end

local function walked(): number
	return os.clock() * Config.WalkSpeed
end

local function refreshCitizen(citizen: any, hasBody: boolean)
	if citizen.status == "Knocked" and not hasBody and os.clock() >= (citizen.wakeAt or 0) then
		citizen.status = "Alive"
		if (citizen.health or 0) <= 0 then
			citizen.health = 35
			citizen.injured = true
		end
		citizen.wakeAt = nil
	end
end

function Population._spawn(self: any, citizen: any, feet: CFrame, corner: number?)
	refreshCitizen(citizen, false)
	if citizen.status == "Dead" or citizen.status == "Knocked" then
		return
	end
	-- Everyone has their own pace, always the same for the same person.
	local number = tonumber(string.match(citizen.id, "%d+")) or 0
	local walkSpeed = Config.WalkSpeed * Random.new(number * 4111):NextNumber(0.8, 1.2)
	local actualSpeed = if citizen.injured then walkSpeed * 0.62 else walkSpeed
	local body: any = Bodies.create(citizen, feet, if corner then actualSpeed else nil, self.onInteract)
	body.walkSpeed = actualSpeed
	body.corner = corner
	self.bodies[citizen.id] = body
	self.count += 1
end

function Population._remove(self: any, id: string)
	local body = self.bodies[id]
	if not body then
		return
	end
	if body.corner and body.root.Parent then
		Paths.sync(self.paths[id], walked(), body.root.Position, body.corner)
	end
	body.model:SetAttribute("Leaving", true) -- clients fade it out
	task.delay(FADE_TIME, body.model.Destroy, body.model)
	self.bodies[id] = nil
	self.count -= 1
end

-- Where the players are. "fresh" means they just joined or teleported, so
-- there is no believable way for people to have walked up to them.
function Population._viewers(self: any)
	local viewers, seen = {}, {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character.PrimaryPart
		if root then
			local last = self.lastPositions[player]
			seen[player] = root.Position
			table.insert(viewers, { position = root.Position, fresh = not last or (root.Position - last).Magnitude > 100 })
		end
	end
	self.lastPositions = seen
	return viewers
end

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Include
sight.FilterDescendantsInstances = { workspace:WaitForChild("City") }

-- Could any player within this distance see someone standing here? Checked
-- from head height and from above, because cameras sit higher than heads.
function Population._seen(_self: any, viewers: { any }, position: Vector3, limit: number): boolean
	local target = position + Vector3.new(0, 2, 0)
	for _, viewer in viewers do
		if (viewer.position - position).Magnitude < limit then
			for _, height in { 2, 10 } do
				local from = viewer.position + Vector3.new(0, height, 0)
				if not workspace:Raycast(from, target - from, sight) then
					return true
				end
			end
		end
	end
	return false
end

-- Usually the way to the next corner is a clear straight line, and people just
-- steer round each other. When it isn't (rubble, a Blocker in
-- Workspace.NavHelpers, a danger zone) and a player is near enough to notice,
-- they follow a real path (Server.Nav) instead. Returns the place to walk to, or
-- nil to walk on as usual.
local DETOUR_CHECK = 1.5 -- seconds between looks at the way ahead
function Population._detour(self: any, body: any, goal: Vector3, now: number): Vector3?
	local detour = body.detour
	if detour and detour.goal ~= goal then
		body.detour, detour = nil, nil -- reached that corner, or moved on
	end
	local position = body.root.Position
	if not detour then
		if now < (body.nextLook or 0) then
			return nil
		end
		body.nextLook = now + DETOUR_CHECK * (0.8 + math.random() * 0.4)
		if not Nav.nearPlayer(position) or Nav.clear(position, goal, true) then
			return nil
		end
		detour = { goal = goal, at = 1 }
		body.detour = detour
		Nav.request(position, goal, function(points)
			if body.detour == detour then
				if points then
					detour.points, detour.at = points, Nav.startAt(points, body.root.Position)
				else
					detour.failed = true
				end
			end
		end)
	end
	if detour.failed then
		body.detour = nil
		body.nextLook = now + 5 -- no way round: straight on, and look again later
		return nil
	end
	if not detour.points then
		return nil -- still working it out
	end
	local point = Nav.nextPoint(detour, position, 3)
	if not point then
		body.detour = nil
	end
	return point
end

function Population._walk(self: any)
	local now = os.clock()
	for id, body in self.bodies do
		if not body.root.Parent or body.humanoid.Health <= 0 or body.root.Position.Y < -20 then
			self:_remove(id)
		elseif body.corner and not body.fight and not body.talk and not body.act then
			-- talk: a player is focused on them (Main). act: stopped for something (Civilians).
			local corners = self.paths[id].corners
			local offset = corners[body.corner] - body.root.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude < 3 then
				body.corner = body.corner % 4 + 1
			end
			-- Repeated because MoveTo gives up after 8 seconds.
			local goal = corners[body.corner]
			local detour = self:_detour(body, goal, now)
			if detour then
				body.humanoid:MoveTo(detour)
			else
				body.humanoid:MoveTo(if self.steer then self.steer(body, goal) else goal) -- around people
			end
		elseif body.detour then
			body.detour = nil
		end
	end
end

function Population._fill(self: any, interior: any)
	local random = Random.new()
	local free = {}
	for _, citizen in self.citizens do
		refreshCitizen(citizen, self.bodies[citizen.id] ~= nil)
		if not self.bodies[citizen.id] and citizen.status ~= "Dead" and citizen.status ~= "Knocked" then
			table.insert(free, citizen)
		end
	end
	random:Shuffle(free)

	local function place(spots: { CFrame }, amount: number, allowed: (any) -> boolean)
		local order = table.clone(spots)
		random:Shuffle(order)
		for i = #free, 1, -1 do
			if amount <= 0 or #order == 0 or self.count >= Config.MaxBodies then
				return
			end
			if allowed(free[i]) then
				local citizen = table.remove(free, i)
				self:_spawn(citizen, table.remove(order) :: CFrame, nil)
				table.insert(interior.people, citizen.id)
				amount -= 1
			end
		end
	end
	place(interior.staff, #interior.staff, function(citizen)
		return citizen.workplace == interior.placeId
	end)
	local guests = if self.guestsFor then self.guestsFor(interior) else nil
	place(interior.guests, guests or random:NextInteger(3, 6), function(citizen)
		return citizen.workplace ~= interior.placeId
	end)
	if self.onFilled then
		self.onFilled(interior)
	end
end

function Population._updateInteriors(self: any, viewers: { any })
	local now = os.clock()
	for _, interior in self.interiors do
		local nearest = math.huge
		for _, viewer in viewers do
			nearest = math.min(nearest, (viewer.position - interior.door.Position).Magnitude)
		end
		if nearest < Config.InteriorKeepDistance then
			interior.lastNear = now
		end
		if #interior.people == 0 then
			if nearest < Config.InteriorFillDistance and not interior.door:GetAttribute("Open") then
				self:_fill(interior)
			end
		elseif now - interior.lastNear > Config.InteriorEmptyAfter then
			for _, id in interior.people do
				self:_remove(id)
			end
			interior.people = {}
		end
	end
end

function Population._updateStreets(self: any, viewers: { any })
	local distance = walked()
	local wanted: { [string]: any } = {}
	local closest: { [string]: any } = {}

	local people = {}
	for _, citizen in self.citizens do
		local body = self.bodies[citizen.id]
		refreshCitizen(citizen, body ~= nil)
		if citizen.status == "Dead" then
			continue
		elseif citizen.status == "Knocked" then
			if body and body.corner then
				table.insert(people, { citizen = citizen, position = body.root.Position, body = body })
			end
		elseif not body then
			local position, corner = Paths.at(self.paths[citizen.id], distance)
			table.insert(people, { citizen = citizen, position = position, corner = corner })
		elseif body.corner then
			table.insert(people, { citizen = citizen, position = body.root.Position, body = body })
		end
	end

	for _, viewer in viewers do
		local near = {}
		for _, person in people do
			local away = (person.position - viewer.position).Magnitude
			if away < (if person.body then Config.BodyKeepRadius else Config.BodyRadius) then
				local id = person.citizen.id
				local best = closest[id]
				if not best or away < best.away then
					closest[id] = { away = away, fresh = viewer.fresh }
				end
				table.insert(near, { person = person, score = away - (if person.body then KEEP_BONUS else 0) })
			end
		end
		table.sort(near, function(a, b)
			return a.score < b.score
		end)
		for i = 1, math.min(#near, Config.BodiesPerPlayer) do
			wanted[near[i].person.citizen.id] = near[i].person
		end
	end

	for id, body in self.bodies do
		if body.corner then
			if wanted[id] or self:_seen(viewers, body.root.Position, Config.VisibleRemoveDistance) then
				body.hidden = 0
			else
				body.hidden = (body.hidden or 0) + 1
				if body.hidden >= HIDDEN_TICKS then
					self:_remove(id)
				end
			end
		end
	end

	local arriving = {}
	for id, person in wanted do
		local info = closest[id]
		if
			not person.body
			and (
				info.fresh
				or info.away >= Config.VisibleSpawnDistance
				or info.away >= Config.MinSpawnDistance
					and not self:_seen(viewers, person.position + Vector3.new(0, 3, 0), Config.VisibleSpawnDistance)
			)
		then
			table.insert(arriving, { person = person, info = info })
		end
	end
	table.sort(arriving, function(a, b)
		return a.info.away < b.info.away
	end)
	local quick = 0
	for _, arrival in arriving do
		if self.count >= Config.MaxBodies then
			break
		end
		if not arrival.info.fresh then
			quick += 1
			if quick > SPAWNS_PER_TICK then
				continue
			end
		end
		local person = arrival.person
		local target = self.paths[person.citizen.id].corners[person.corner]
		local feet = if (target - person.position).Magnitude > 0.1
			then CFrame.lookAt(person.position, target)
			else CFrame.new(person.position)
		self:_spawn(person.citizen, feet, person.corner)
	end
end

-- Everyone with a body close enough to see what happened.
function Population.witnesses(self: any, position: Vector3, radius: number): { string }
	local ids = {}
	for id, body in self.bodies do
		if (body.root.Position - position).Magnitude <= radius then
			table.insert(ids, id)
		end
	end
	return ids
end

function Population.start(self: any)
	task.spawn(function()
		while true do
			local viewers = self:_viewers()
			self:_walk()
			self:_updateInteriors(viewers)
			self:_updateStreets(viewers)
			task.wait(TICK)
		end
	end)
end

return Population
