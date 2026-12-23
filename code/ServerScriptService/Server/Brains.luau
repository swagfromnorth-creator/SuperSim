--!strict
-- What citizens do about violence: fight back, run away, or help a friend.
-- It depends on how brave they are and how much they fear the attacker.

local Config = require(script.Parent.Config)
local Nav = require(script.Parent.Nav) -- shared paths (cached, a few new ones per frame)

local TICK = 0.15
local RUN_SPEED, CHASE_SPEED = 18, 15 -- players walk at 16
local RUN_TIME = 7
local PUNCH_DISTANCE = 3.4
local GIVE_UP_DISTANCE = 40 -- from the attacker, or from where it started
local GIVE_UP_AFTER = 8 -- seconds without anyone landing a hit
local RETURN_TIMEOUT = 12
local PATH_TRIES = 4 -- failed routes in a row before giving up
local MAX_ATTACKERS = 3 -- on one player
local TURN_GAP = 0.45 -- people ganging up take turns
local TACKLE_COURAGE = 50
local BOLD = 45 -- extra nerve for the rest of a fight after throwing someone off

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances = { workspace:WaitForChild("City") }

local Tags = require(game:GetService("ReplicatedStorage"):WaitForChild("Combat"):WaitForChild("Tags"))

local Brains = {}
Brains.__index = Brains

-- fearOf(citizenId, player) -> 0..100
function Brains.new(population: any, combat: any, fearOf: (string, Player) -> number, relationships: any)
	return setmetatable({
		population = population,
		combat = combat,
		fearOf = fearOf,
		relationships = relationships,
		random = Random.new(),
		lastSwingAt = setmetatable({}, { __mode = "k" }) :: any,
	}, Brains)
end

-- 0 to 100, always the same for the same person.
function Brains.courage(citizen: any): number
	local number = tonumber(string.match(citizen.id, "%d+")) or 0
	local courage = Random.new(number * 7919):NextInteger(0, 100) + (citizen.courage or 0)
	if citizen.job == "Officer" then
		courage += 40
	end
	if citizen.age > 60 then
		courage -= 20
	end
	return math.clamp(courage, 0, 100)
end

local function distance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function Brains._start(self: any, body: any, player: Player, mode: string)
	local fight = self.combat:engage(body)
	if fight.mode ~= mode then
		fight.nextPunch = os.clock() + self.random:NextNumber(0.5, 1)
	end
	fight.mode = mode
	self.combat:guard(body, mode == "fight")
	fight.foe = player
	fight.last = os.clock()
	fight.spot = nil
	fight.route = nil
	fight.failed = 0
	if mode == "run" then
		fight.runUntil = os.clock() + RUN_TIME
		if body.corner and not fight.direction then
			-- Run along their usual path, whichever way leads away.
			local corners = self.population.paths[body.citizen.id].corners
			local root = self.combat.livingRoot(player)
			local ahead = corners[body.corner] - body.root.Position
			local away = if root then body.root.Position - root.Position else ahead
			fight.direction = if ahead:Dot(away) >= 0 then 1 else -1
		end
	else
		fight.direction = nil
	end
end

-- They were just hit by a player.
function Brains.wasHit(self: any, body: any, player: Player)
	local fight = body.fight
	local lost = 100 - math.max(fight.health, 0)
	local nerve = Brains.courage(body.citizen) - self.fearOf(body.citizen.id, player) - lost * 0.3 + (if fight.bold then BOLD else 0)
	self:_start(body, player, if nerve >= 25 then "fight" else "run")
end

-- They saw a player attack someone. friend: do they care about the victim?
function Brains.saw(self: any, body: any, player: Player, friend: boolean)
	local root = self.combat.livingRoot(player)
	if body.fight or not root then
		return
	end
	local eyes = Vector3.new(0, 1.5, 0)
	if workspace:Raycast(body.root.Position + eyes, root.Position - body.root.Position, walls) then
		return -- heard it through a wall
	end
	local nerve = Brains.courage(body.citizen) - self.fearOf(body.citizen.id, player)
	if friend and nerve >= 35 then
		local attackers = 0
		for _, other in self.population.bodies do
			if other.fight and other.fight.mode == "fight" and other.fight.foe == player then
				attackers += 1
			end
		end
		if attackers < MAX_ATTACKERS then
			self:_start(body, player, "fight")
		end
	elseif not friend and nerve < 25 and body.corner then
		self:_start(body, player, "run")
	end
end

-- Is the way clear at knee height?
local function clear(from: Vector3, to: Vector3): boolean
	return Nav.clear(from, to, false)
end

-- Walks or runs towards a place, around anything in the way.
function Brains._go(self: any, body: any, goal: Vector3, speed: number)
	local fight = body.fight
	self.combat:plant(body, false)
	speed *= Tags.speed(body.model) -- still shaking off a hit
	body.humanoid.WalkSpeed = speed
	body.gait(speed)
	local position = body.root.Position
	if clear(position, goal) then
		fight.route = nil
		fight.failed = 0
		body.humanoid:MoveTo(goal)
		return
	end

	local route = fight.route
	local now = os.clock()
	if not route or (now - route.made > 0.8 and (route.failed or distance(route.goal, goal) > 4)) then
		route = { goal = goal, made = now, points = if route then route.points else nil, at = if route then route.at else 1 }
		fight.route = route
		Nav.request(position, goal, function(points)
			if fight.route == route then
				if points then
					route.points, route.at = points, Nav.startAt(points, body.root.Position)
					route.failed = nil
					fight.failed = 0
				else
					route.points, route.failed = nil, true
					fight.failed = (fight.failed or 0) + 1
				end
			end
		end, "chase")
	end
	if route.points then
		local point = Nav.nextPoint(route, position)
		if point then
			body.humanoid:MoveTo(point)
		else
			fight.route = nil
		end
	end
end

function Brains._face(self: any, body: any, target: Vector3)
	self.combat:plant(body, true)
	local position = body.root.Position
	local look = Vector3.new(target.X, position.Y, target.Z)
	if (look - position).Magnitude > 0.1 and body.root.CFrame.LookVector:Dot((look - position).Unit) < 0.98 then
		self.combat:shift(body, CFrame.lookAt(position, look), 0.12)
	end
end

function Brains._startBrawl(self: any, a: any, b: any)
	for body, foe in { [a] = b, [b] = a } do
		local fight = self.combat:engage(body)
		fight.mode = "fight"
		fight.foeBody = foe
		fight.foe = nil
		fight.last = os.clock()
		fight.nextPunch = os.clock() + self.random:NextNumber(0.6, 1.4)
		fight.route, fight.failed = nil, 0
		self.combat:guard(body, true)
	end
end

function Brains.citizenHit(self: any, attacker: any, target: any, event: string)
	if attacker and target then
		self.relationships:change(attacker.citizen.id, target.citizen.id, -5, 0)
		self.relationships:change(target.citizen.id, attacker.citizen.id, -7, 2)
	end
	if event == "knockout" then
		for _, body in { attacker, target } do
			if body and body.fight then
				self:_return(body)
			end
		end
	end
end

function Brains._fightNpc(self: any, body: any)
	local fight = body.fight
	local foe = fight.foeBody
	local now = os.clock()
	if not foe or not self.combat:isHere(foe) or not foe.fight or foe.fight.foeBody ~= body or foe.fight.dead then
		self:_return(body)
		return
	end
	if foe.fight.down then
		if foe.fight.health <= 0 then -- out cold: it's over
			self:_return(body)
			return
		end
		-- Only knocked over: wait for them to get up, then carry on.
		fight.last = now
		fight.nextPunch = now + self.random:NextNumber(0.4, 0.9)
		self:_face(body, foe.root.Position)
		return
	end
	if now - fight.last > 7 then
		self:_return(body)
		return
	end
	local root = foe.root
	local away = distance(root.Position, body.root.Position)
	if away > GIVE_UP_DISTANCE then self:_return(body); return end
	if away > PUNCH_DISTANCE then
		self:_go(body, root.Position, CHASE_SPEED)
		return
	end
	self:_face(body, root.Position)
	if now >= fight.nextPunch then
		fight.nextPunch = now + self.random:NextNumber(1.0, 1.7)
		fight.left = not fight.left
		self.combat:citizenPunchBody(body, if fight.left then "StreetJab" else "StreetCross", foe)
	end
end

function Brains._fight(self: any, body: any, root: BasePart?)
	local fight = body.fight
	local now = os.clock()
	local position = body.root.Position
	if
		not root
		or now - fight.last > GIVE_UP_AFTER
		or distance(root.Position, position) > GIVE_UP_DISTANCE
		or distance(fight.home.Position, position) > GIVE_UP_DISTANCE
		or (fight.failed or 0) >= PATH_TRIES
	then
		self:_return(body)
		return
	end
	if self.combat:isDown(fight.foe) then
		body.mood:react("smug", 1, 5) -- won
		self:_return(body)
		return
	end
	-- Backing away from someone brave is asking to be tackled.
	local away = distance(root.Position, position)
	if away > 6.5 and away < 12 and now >= (fight.nextTackle or 0) and Brains.courage(body.citizen) >= TACKLE_COURAGE then
		fight.nextTackle = now + self.random:NextNumber(4, 8)
		if self.random:NextNumber() < 0.6 and clear(position, root.Position) then
			task.spawn(self.combat.citizenDive, self.combat, body, fight.foe)
			return
		end
	end
	if away > PUNCH_DISTANCE then
		self:_go(body, root.Position, CHASE_SPEED)
		return
	end
	self:_face(body, root.Position)
	if now >= fight.nextPunch and now - (self.lastSwingAt[fight.foe] or 0) > TURN_GAP then
		self.lastSwingAt[fight.foe] = now
		fight.nextPunch = now + self.random:NextNumber(0.8, 1.6)
		fight.left = not fight.left
		self.combat:citizenPunch(body, if fight.left then "StreetJab" else "StreetCross", fight.foe)
	end
end

-- The room they are in, if any.
function Brains._hideout(self: any, body: any, from: Vector3): Vector3
	local nearest, close = nil :: any, math.huge
	for _, interior in self.population.interiors do
		local away = (interior.door.Position - body.root.Position).Magnitude
		if away < close then
			nearest, close = interior, away
		end
	end
	local best, farthest = body.root.Position, 0
	for _, spot in nearest and nearest.guests or {} do
		local away = distance(spot.Position, from)
		if away > farthest then
			best, farthest = spot.Position, away
		end
	end
	return best
end

function Brains._run(self: any, body: any, root: BasePart?)
	local fight = body.fight
	if not root or os.clock() > fight.runUntil then
		self:_return(body)
		return
	end
	local position = body.root.Position
	if body.corner then
		local corners = self.population.paths[body.citizen.id].corners
		local goal = if fight.direction == 1 then body.corner else (body.corner - 2) % 4 + 1
		if distance(corners[goal], position) < 3 then
			body.corner = if fight.direction == 1 then body.corner % 4 + 1 else goal
			goal = if fight.direction == 1 then body.corner else (body.corner - 2) % 4 + 1
		end
		self.combat:plant(body, false)
		local speed = RUN_SPEED * Tags.speed(body.model)
		body.humanoid.WalkSpeed = speed
		body.gait(speed)
		body.humanoid:MoveTo(corners[goal])
		return
	end
	-- Indoors: get as far away as the room allows, and watch them.
	if not fight.spot or (distance(fight.spot, position) < 3 and distance(root.Position, position) < 8) then
		fight.spot = self:_hideout(body, root.Position)
	end
	if distance(fight.spot, position) > 2 and (fight.failed or 0) < PATH_TRIES then
		self:_go(body, fight.spot, RUN_SPEED)
	else
		self:_face(body, root.Position)
	end
end

-- Walk back to where they were before it started.
function Brains._return(self: any, body: any)
	local fight = body.fight
	if body.corner and fight.mode == "run" then
		self.combat:calm(body) -- never left their path
		return
	end
	fight.mode = "return"
	fight.route = nil
	fight.failed = 0
	fight.returnBy = os.clock() + RETURN_TIMEOUT
	self.combat:guard(body, false)
end

function Brains._think(self: any, body: any)
	local fight = body.fight
	if fight.down or os.clock() < fight.busyUntil or not fight.mode then
		return
	end
	if fight.mode == "return" then
		local away = distance(fight.home.Position, body.root.Position)
		if away < 2 then
			self.combat:calm(body)
		elseif os.clock() > fight.returnBy then
			self.combat:plant(body, true)
			body.root.CFrame = fight.home
			self.combat:calm(body)
		else
			self:_go(body, fight.home.Position, body.walkSpeed or Config.WalkSpeed)
		end
		return
	end
	local root = if fight.foe and fight.foe.Parent then self.combat.livingRoot(fight.foe) else nil
	if fight.mode == "fight" then
		if fight.foeBody then
			self:_fightNpc(body)
		else
			self:_fight(body, root)
		end
	else
		self:_run(body, root)
	end
end

function Brains.start(self: any)
	task.spawn(function()
		while true do
			for _, body in self.population.bodies do
				if body.fight and body.root.Parent then
					self:_think(body)
				end
			end
			if not self.nextBrawl or os.clock() >= self.nextBrawl then
				self.nextBrawl = os.clock() + 2
				local active = 0
				for _, body in self.population.bodies do
					if body.fight and body.fight.foeBody then active += 1 end
				end
				if active < 2 then
					for _, body in self.population.bodies do
						if body.corner and not body.fight and not body.talk and not body.act and body.root.Parent then
							local others = {}
							for _, other in self.population.bodies do
								if other ~= body and other.corner and not other.fight and not other.talk and not other.act
									and other.root.Parent and (other.root.Position - body.root.Position).Magnitude < 7 then
									local edge = self.relationships:get(body.citizen.id, other.citizen.id)
									local temper = Random.new((tonumber(string.match(body.citizen.id, "%d+")) or 0) * 3571):NextInteger(0, 100)
									if edge and edge.feeling <= -75 and temper >= 62 then table.insert(others, other) end
								end
							end
							if #others > 0 and self.random:NextNumber() < 0.035 then
								self:_startBrawl(body, others[self.random:NextInteger(1, #others)])
								break
							end
						end
					end
				end
			end
			task.wait(TICK)
		end
	end)
end

return Brains
