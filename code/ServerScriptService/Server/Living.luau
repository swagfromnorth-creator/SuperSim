--!strict
-- The Living City: people with jobs work them, customers come in from the
-- street, sit, order, eat, pay and go, and things pass from hand to hand
-- (an order becomes a ticket, a patty, a plate on the pass, a plate on the
-- table, a dirty plate in the sink, a clean one on the rack).
--
-- Built on what's already there:
--   Population fills an interior with staff and guests when a player comes
--     near (and empties it when they leave): Living takes those bodies over.
--   Passers-by near a door (Civilians errands) can be taken in as customers.
--   Map markers (ReplicatedStorage.Markers) say where every job, seat and
--     slot is, the opening hours, and who's using what.
--   Server.Clock moves the time of day; places open and close with it.
-- Only places a player is near are run at all, so the rest of the city costs
-- nothing. Each place is a module in here (Diner, Shop, Gym) with a role
-- function per job and one for customers.
--
-- Debug (Studio command bar, in a playtest): _G.Living.places, _G.Living.say(true)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Markers = require(ReplicatedStorage:WaitForChild("Markers"))
local Nav = require(script.Parent.Nav)
local Clock = require(script.Parent.Clock)
local Actor = require(script.Actor)

local FLAT = Vector3.new(1, 0, 1)

local Living = {}
Living.Actor = Actor
Living.actors = {} :: { [any]: any } -- body -> actor
Living.places = {} :: { [any]: any } -- interior -> place
Living.debug = false

local PLACES = { diner = "Diner", shop = "Shop", gym = "Gym" }

function Living.log(...)
	if Living.debug then
		print("[Living]", ...)
	end
end

---------------------------------------------------------------- places

local Place = {}
Place.__index = Place
Living.Place = Place

function Place.new(interior: any, kind: string)
	local model = interior.door.Parent :: Model
	local inward = (model:GetPivot().Position - interior.door.Position) * FLAT
	local area = Markers.areaAt(interior.door.Position + inward.Unit * 4 + Vector3.new(0, 2, 0))
	local link: BasePart? = nil
	for _, candidate in Nav.doorLinks() do
		local value = candidate:FindFirstChild("Door")
		if value and value:IsA("ObjectValue") and value.Value == interior.door then
			link = candidate
		end
	end
	local self = setmetatable({
		kind = kind,
		interior = interior,
		model = model,
		area = area,
		door = interior.door,
		link = link,
		staff = {} :: { [string]: any }, -- role -> actor
		customers = {} :: { any },
		random = Random.new(),
	}, Place)
	return self
end

function Place.isOpen(self: any): boolean
	return self.area == nil or Markers.isOpen(self.area)
end

-- Markers of this place.
function Place.find(self: any, query: any): { BasePart }
	query.area = self.area
	return Markers.find(query)
end

function Place.outside(self: any): Vector3
	return if self.link then self.link.Position else self.door.Position + (self.door.Position - self.model:GetPivot().Position) * FLAT * 0.3
end

function Place.inside(self: any): Vector3
	if self.link then
		local inner = Nav.through(self.link)
		return inner
	end
	return self.door.Position + (self.model:GetPivot().Position - self.door.Position) * FLAT * 0.3
end

-- Through the front door, one way or the other.
function Place.useDoor(self: any, actor: any, goingIn: boolean)
	local outside, inside = self:outside(), self:inside()
	local from, to = if goingIn then outside else inside, if goingIn then inside else outside
	-- Someone else at the door: wait a step or two back, in line.
	local function taken(p: Vector3): boolean
		for _, other in Living.actors do
			if other ~= actor and other.body.root and ((other.body.root.Position - p) * FLAT).Magnitude < 1.5 then
				return true
			end
		end
		return false
	end
	local back = ((from - to) * FLAT).Unit
	if taken(from) then
		local slot = from
		for k = 1, 4 do
			slot = from + back * (2 * k)
			if not taken(slot) then
				break
			end
		end
		actor:walkTo(actor:standing(slot))
		actor:face(to, true)
		actor:setClip("LWait")
		actor:waitFor(function()
			return not taken(from)
		end, 10)
	end
	actor:walkTo(actor:standing(from))
	actor:face(to, true)
	local door = self.door
	-- Open a while already? It shuts itself 6 s after opening: let it, then
	-- open it again, rather than walk into it as it swings shut.
	local openedAt = door:GetAttribute("LivingOpenedAt")
	if door:GetAttribute("Open") and (typeof(openedAt) ~= "number" or os.clock() - openedAt > 3.5) then
		actor:waitFor(function()
			return not door:GetAttribute("Open")
		end, 4)
		actor:wait(0.4) -- the swing shut
	end
	if not door:GetAttribute("Open") then
		actor:play("LDoor", {
			push = function()
				if not door:GetAttribute("Open") then
					-- Swings away from whoever pushes it (the door module reads
					-- the pusher's position from Character.PrimaryPart).
					local pusher: any = { Character = { PrimaryPart = actor.body.root } }
					require(script.Parent.Doors).toggle(door, pusher)
					door:SetAttribute("LivingOpenedAt", os.clock())
				end
			end,
		})
		actor:wait(0.3) -- let it swing clear first
	end
	actor:walkTo(actor:standing(to), nil, true)
end

-- How many guests Population should fill in (nil: its own choice).
function Place.guestsWanted(self: any): number?
	if not self:isOpen() then
		return 0
	end
	return nil
end

-- Population just filled the interior: run everyone in it.
function Place.filled(self: any)
	local population = Living.population
	for _, id in self.interior.people do
		local body = population.bodies[id]
		if body and not Living.actors[body] then
			if body.citizen.workplace == self.interior.placeId then
				self:hire(body)
			else
				self:seatGuest(body)
			end
		end
	end
end

-- Place modules override these.
function Place.hire(self: any, body: any) end
function Place.seatGuest(self: any, body: any) end
function Place.offerCustomer(self: any, body: any): boolean
	return false
end

-- A customer is done here: back out to the street and their usual walk.
function Place.release(self: any, actor: any)
	local body = actor.body
	local index = table.find(self.customers, actor)
	if index then
		table.remove(self.customers, index)
	end
	local people = self.interior.people
	local at = table.find(people, body.citizen.id)
	if at then
		table.remove(people, at)
	end
	Living.toStreet(actor)
end

---------------------------------------------------------------- running actors

-- Start running a body with a role function. role(actor) is called again
-- after every interruption, until it returns (then the actor is done).
function Living.run(body: any, place: any, role: string, fn: (any) -> ())
	local actor = Actor.new(Living, body, place, role)
	Living.actors[body] = actor
	actor.fn = fn
	task.spawn(function()
		local backoff = 0
		while actor.alive do
			local civilians = Living.civilians
			local status = body.citizen.status
			if not body.root.Parent or body.humanoid.Health <= 0 or status == "Dead"
				or Living.population.bodies[body.citizen.id] ~= body then
				break -- gone for good
			end
			if Living.actors[body] ~= actor then
				break -- someone else runs them now
			end
			if body.act and body.act ~= actor.act then
				if body.act.trip then
					break -- running away / walking off: the street has them now
				end
			end
			local free = not body.fight and not body.talk and not civilians.isDown(body)
				and (body.act == nil or body.act == actor.act)
			if free and os.clock() >= backoff then
				actor:own()
				if actor.alarm then
					Living.react(actor)
				end
				local ok, problem = pcall(fn, actor)
				local interrupted = not ok and problem == Actor.INTERRUPT
				if not ok and not interrupted then
					warn("[Living]", role, body.citizen.id, problem)
				end
				local talking = body.talk ~= nil
				-- talked to, or startled: stay in the seat (reacting happens next time round)
				actor:cleanup((talking or actor.alarm ~= nil) and actor.seated ~= nil)
				if body.act == actor.act then
					body.act = nil
					if body.model.Parent then
						body.model:SetAttribute("Activity", nil)
					end
				end
				if ok then
					break -- the role ended (a customer left)
				end
				backoff = os.clock() + (if actor.alarm then 0 elseif interrupted then 2.5 else 8)
			elseif body.talk and actor.seated then
				-- Keep sitting while a player talks to them.
				body.model:SetAttribute("Clip", `LSit{actor.seated.kind}:0`)
			end
			task.wait(0.5)
		end
		actor.alive = false
		local replaced = Living.actors[body] ~= nil and Living.actors[body] ~= actor
		if replaced then
			-- only what is ours: the body's clip and pose belong to the new owner
			actor.moving = nil
			actor:dropAll()
			actor:releaseAll()
		else
			actor:cleanup()
			actor:tag(false)
		end
		if Living.actors[body] == actor then
			Living.actors[body] = nil
		end
		if place and place.lost then
			place:lost(actor)
		end
	end)
	return actor
end

-- Hand a body back to the streets: unanchor, walk back onto their loop.
---------------------------------------------------------------- reactions

-- Roles that keep to their place when something kicks off: they get down
-- behind the counter and wait it out, then carry on.
local STAFF = { cook = true, server = true, dishwasher = true, cashier = true, stocker = true, coach = true, boxer = true, cleaner = true }

-- Civilians tells us about a fight, a knockout, a smashed wall. true = handled here.
function Living.onReact(body: any, incident: any, sees: boolean): boolean
	local actor = Living.actors[body]
	if not actor or not actor.alive or actor.alarm then
		return actor ~= nil and actor.alarm ~= nil
	end
	local place = actor.place
	if place and place.kind == "outside" then
		return false -- out on the street: the usual (watch, film, run)
	end
	local root = body.root
	local away = ((root.Position - incident.position) * Vector3.new(1, 0, 1)).Magnitude
	local severity = incident.severity or 1
	-- right on top of them and serious: they run like anyone would
	if away < 7 and severity >= 3 and not STAFF[actor.role] then
		return false
	end
	local alarm = { look = incident.position, ends = os.clock() + 1.6, clip = nil :: string? }
	if sees and severity >= 2 then
		if actor.seated then
			alarm.ends = os.clock() + actor.random:NextNumber(4, 7)
		elseif STAFF[actor.role] then
			alarm.clip = "LDuck"
			alarm.ends = os.clock() + actor.random:NextNumber(8, 14)
		else
			alarm.clip = if severity >= 3 and actor.random:NextNumber() < 0.4 then "LHandsUp" else "LCower"
			alarm.ends = os.clock() + actor.random:NextNumber(5, 9)
		end
	end
	actor.alarm = alarm
	return true
end

-- Do the reaction (called by the run loop once the role has let go).
function Living.react(actor: any)
	local alarm = actor.alarm
	local body = actor.body
	pcall(function()
		local root = body.root
		if not actor.seated and alarm.look then
			local flat = (alarm.look - root.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.1 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
			end
		end
		if alarm.clip then
			body.model:SetAttribute("Clip", `{alarm.clip}:{actor.serial + 1}`)
			actor.serial += 1
			actor.clipName = alarm.clip
		end
		while os.clock() < alarm.ends and root.Parent and body.humanoid.Health > 0 do
			task.wait(0.2)
		end
		if alarm.clip and actor.clipName == alarm.clip then
			actor:setClip(nil)
		end
	end)
	actor.alarm = nil
end

function Living.toStreet(actor: any)
	local body = actor.body
	actor.alive = false
	actor:cleanup()
	actor:tag(false)
	if Living.actors[body] == actor then
		Living.actors[body] = nil
	end
	if not body.root.Parent then
		return
	end
	if body.act == actor.act then
		body.act = nil
	end
	body.model:SetAttribute("Activity", nil)
	body.root.Anchored = false
	pcall(function()
		body.root:SetNetworkOwner(nil)
	end)
	body.walkSpeed = body.walkSpeed or 8
	body.humanoid.WalkSpeed = body.walkSpeed
	body.gait(body.walkSpeed)
	Living.civilians:_startTrip(body, "home", 60, { steps = { { rejoin = true } } })
end

---------------------------------------------------------------- start

local started = false
function Living.start()
	if started then
		return
	end
	started = true
	Clock.start()
	local Civilians = require(script.Parent.Civilians)
	while not (Civilians :: any).current do
		task.wait(0.5)
	end
	local civilians = (Civilians :: any).current
	Living.civilians = civilians
	Living.population = civilians.population

	for _, interior in Living.population.interiors do
		local name = PLACES[interior.placeId]
		local module = name and script:FindFirstChild(name)
		if module then
			local ok, place = pcall(function()
				return (require(module :: ModuleScript) :: any)(Living).new(Living, interior)
			end)
			if ok then
				Living.places[interior] = place
			else
				warn("[Living] couldn't set up", name, place)
			end
		end
	end

	-- the street: benches, walls, little groups (near players)
	do
		local ok, outside = pcall(function()
			return (require(script.Outside) :: any)(Living).new(Living)
		end)
		if ok then
			Living.outside = outside
			outside:start()
		else
			warn("[Living] couldn't set up the street", outside)
		end
	end

	Living.population.guestsFor = function(interior: any): number?
		local place = Living.places[interior]
		return if place then place:guestsWanted() else nil
	end
	Living.population.onFilled = function(interior: any)
		local place = Living.places[interior]
		if place then
			local ok, problem = pcall(place.filled, place)
			if not ok then
				warn("[Living] fill", problem)
			end
		end
	end
	civilians.onReact = Living.onReact
	civilians.onErrand = function(body: any, link: BasePart): boolean
		for _, place in Living.places do
			if place.link == link and not Living.actors[body] then
				local ok, taken = pcall(place.offerCustomer, place, body)
				return ok and taken == true
			end
		end
		return false
	end

	RunService.Heartbeat:Connect(function(dt)
		for _, actor in Living.actors do
			if actor.moving then
				actor:step(dt)
			end
		end
	end)

	-- Each place keeps its own time (orders, closing up).
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, place in Living.places do
				if place.tick then
					local ok, problem = pcall(place.tick, place)
					if not ok then
						warn("[Living] tick", place.kind, problem)
					end
				end
			end
		end
	end)

	if RunService:IsStudio() then
		(_G :: any).Living = Living
	end
end

function Living.say(on: boolean)
	Living.debug = on
end

return Living
