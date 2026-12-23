--!strict
-- Going somewhere with a real path: running to a safe spot when something
-- scary happens, popping into a shop, and finding the way back to their usual
-- walk afterwards. Part of Server.Civilians: adds its methods to Civilians.
--
-- A trip is a body.act with act.trip set. Population doesn't walk anyone with
-- a body.act, so the trip loop here moves them, every TRIP_TICK. A trip is a
-- list of steps, done in order:
--   { go = place, speed = n, direct = true? }  walk or run there (paths via Server.Nav)
--   { door = part }                             open a door if it's shut
--   { wait = seconds, loop = name?, face = place? }
--   { rejoin = true, avoid = place?, avoidRadius = n? }  back onto their loop
-- The places come from Workspace.NavHelpers (SafeSpots, DoorLinks, WalkZones).

local Shared = require(script.Parent.Shared)
local Nav = require(script.Parent.Parent.Nav)
local Paths = require(script.Parent.Parent.Paths)
local Doors = require(script.Parent.Parent.Doors)

local FLAT = Shared.FLAT
local SCARED_LINES = Shared.SCARED_LINES
local pick = Shared.pick
local between = Shared.between

local TRIP_TICK = 0.1
local STUCK_AFTER = 4 -- seconds without getting closer
local FLEE_REACH = 140 -- studs: safe spots further than this are no help
local FLEE_LIMIT = 75 -- seconds a whole flee trip may take
local CALM = { 8, 16 } -- seconds at the safe spot before heading back
local DANGER_TIME = 45 -- seconds calm paths keep away from an incident
local ERRAND_CHECK = 2 -- seconds between looks for a shop to pop into
local ERRAND_NEAR = 12 -- studs from the DoorLink when passing
local ERRAND_CHANCE = 0.2
local ERRAND_AGAIN = { 90, 180 }
local ERRAND_STAY = { 8, 15 }
local ERRAND_LIMIT = 70

return function(Civilians: any)

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function isDown(body: any): boolean
	local status = body.citizen.status
	return status == "Dead" or status == "Knocked" or (body.fight ~= nil and body.fight.down == true)
end
Civilians.isDown = isDown

---------------------------------------------------------------- starting and ending

function Civilians._startTrip(self: any, body: any, kind: string, seconds: number, trip: any)
	trip.at = 1
	trip.steps = trip.steps or {}
	body.act = { kind = kind, ends = os.clock() + seconds, trip = trip }
	body.model:SetAttribute("Activity", nil)
	self.trips[body] = trip
end

-- Stop tracking it (the act may already be gone: a fight or a player took over).
function Civilians._dropTrip(self: any, body: any, trip: any)
	self.trips[body] = nil
	if trip.spot then
		Nav.release(trip.spot)
		trip.spot = nil
	end
	if body.act and body.act.trip == trip then
		body.act.face = nil
	end
end

-- Done: back to walking their loop from wherever they rejoined it.
function Civilians._endTrip(self: any, body: any, trip: any)
	if trip.corner then
		body.corner = trip.corner
	end
	self:_dropTrip(body, trip)
	if body.act and body.act.trip == trip then
		self:_finish(body)
	end
end

---------------------------------------------------------------- steps

function Civilians._goStep(self: any, body: any, trip: any, step: any, now: number): any
	local position = body.root.Position
	local left = flatDistance(position, step.go)
	if left < (step.near or 2.5) then
		return true
	end
	if not step.started then
		step.started = now
		step.from, step.progress = position, now
		body.humanoid.WalkSpeed = step.speed
		body.gait(step.speed)
		trip.moving = true
	end
	-- Stuck means not moving (a detour may lead away from the goal for a while).
	if flatDistance(position, step.from) > 1.5 then
		step.from, step.progress = position, now
	elseif now - step.progress > STUCK_AFTER then
		return "stuck"
	end
	local target = step.go
	-- Real paths only near players; out of sight a straight line will do.
	if not step.direct and Nav.nearPlayer(position) then
		if not step.route and now >= (step.recheck or 0) then
			step.recheck = now + 1
			if not Nav.clear(position, step.go, true) then
				local route: any = { at = 1 }
				step.route = route
				Nav.request(position, step.go, function(points)
					if step.route == route then
						if points then
							route.points, route.at = points, Nav.startAt(points, body.root.Position)
						else
							route.failed = true
						end
					end
				end)
			end
		end
		local route = step.route
		if route then
			if route.failed then
				step.route, step.direct = nil, true -- no way round: straight, and hope
			elseif route.points then
				local point = Nav.nextPoint(route, position, math.max(2, step.speed * TRIP_TICK * 2))
				if point then
					target = point
				else
					step.route = nil
				end
			else
				target = step.meanwhile or position -- still working it out
				step.progress = now
			end
		end
	end
	body.humanoid:MoveTo(target)
	return false
end

function Civilians._doorStep(self: any, body: any, trip: any, step: any, now: number): boolean
	if not step.started then
		step.started = now
		trip.moving = false
		body.humanoid:MoveTo(body.root.Position)
		local door = step.door
		if door and door.Parent and door:GetAttribute("Open") ~= true then
			Doors.toggle(door)
		end
	end
	return now - step.started > 0.6
end

function Civilians._waitStep(self: any, body: any, trip: any, step: any, now: number): boolean
	if not step.started then
		step.started = now
		trip.moving = false
		body.humanoid:MoveTo(body.root.Position)
		body.humanoid.WalkSpeed = 0
		body.gait(0)
		body.act.face = step.face
		self:_loop(body, step.loop)
		if step.play then
			self:_gasp(body, step.play) -- not again right after the first fright
		end
	end
	if now - step.started >= step.wait then
		body.act.face = nil
		self:_loop(body, nil)
		return true
	end
	return false
end

-- Turns itself into a walk to the nearest good place on their loop: away from
-- where it happened, and on a WalkZone when there's one about.
function Civilians._rejoinStep(self: any, body: any, trip: any, step: any)
	local path = self.population.paths[body.citizen.id]
	local position = body.root.Position
	local point, corner = Paths.rejoin(path, position, step.avoid, step.avoidRadius, nil)
	local zoned, zonedCorner = Paths.rejoin(path, position, step.avoid, step.avoidRadius, Nav.inWalkZone)
	-- A WalkZone point wins unless it's much further away.
	if zoned and (not point or flatDistance(zoned, position) <= flatDistance(point :: Vector3, position) + 15) then
		point, corner = zoned, zonedCorner
	end
	if not point then
		point, corner = Paths.rejoin(path, position, nil, nil, nil)
	end
	trip.corner = corner
	step.rejoin = nil
	step.go = Vector3.new((point :: Vector3).X, position.Y, (point :: Vector3).Z)
	step.speed = step.speed or body.walkSpeed
	step.near = 3
	step.last = true
end

function Civilians._stepTrip(self: any, body: any, trip: any, now: number)
	local act = body.act
	if not act or act.trip ~= trip or not body.root.Parent or self.population.bodies[body.citizen.id] ~= body
		or body.fight or body.talk or isDown(body) then
		self:_dropTrip(body, trip)
		return
	end
	if trip.choosing then
		trip.moving = true
		body.humanoid:MoveTo(trip.meanwhile)
		return
	end
	local step = trip.steps[trip.at]
	if not step then
		self:_endTrip(body, trip)
		return
	end
	local done: any = false
	if step.rejoin then
		self:_rejoinStep(body, trip, step)
	elseif step.go then
		done = self:_goStep(body, trip, step, now)
	elseif step.door then
		done = self:_doorStep(body, trip, step, now)
	elseif step.wait then
		done = self:_waitStep(body, trip, step, now)
	else
		done = true
	end
	if done == "stuck" then
		-- Can't get there. Head back to their walk, or if that's what failed, give up
		-- and let Population walk them on from here.
		local last = trip.steps[#trip.steps]
		if not step.last and last and (last.rejoin or last.last) and trip.at < #trip.steps then
			trip.at = #trip.steps
			last.started, last.route, last.from = nil, nil, nil
		else
			self:_endTrip(body, trip)
		end
	elseif done then
		trip.at += 1
	end
end

function Civilians._startTrips(self: any)
	task.spawn(function()
		while true do
			task.wait(TRIP_TICK)
			local now = os.clock()
			for body, trip in self.trips do
				local ok, problem = pcall(self._stepTrip, self, body, trip, now)
				if not ok then
					warn("[Civilians] trip:", problem)
					self.trips[body] = nil
					if body.act and body.act.trip == trip then
						self:_finish(body)
					end
				end
			end
		end
	end)
end

---------------------------------------------------------------- running away

-- Run to the nearest safe spot they can reach, calm down, then walk back to
-- their loop the long way round the incident. false: nowhere to go.
function Civilians._flee(self: any, body: any, incident: any, fear: number): boolean
	if not body.corner or body.root.Anchored or isDown(body) or not self.population.paths[body.citizen.id] then
		return false
	end
	local position = body.root.Position
	local spots = Nav.safeSpots(position, incident.position, FLEE_REACH)
	if #spots == 0 then
		return false
	end
	if not incident.danger then
		incident.danger = true
		Nav.danger(incident.position, 8 + 4 * incident.severity, DANGER_TIME)
	end
	local away = (position - incident.position) * FLAT
	away = if away.Magnitude > 0.1 then away.Unit else -body.root.CFrame.LookVector
	local run = math.max(body.walkSpeed * 2, 14)
	local trip: any = { meanwhile = position + away * 10, choosing = true, incident = incident, run = run, fear = fear }
	self:_startTrip(body, "flee", FLEE_LIMIT, trip)
	body.humanoid.WalkSpeed = run
	body.gait(run)
	body.mood:react("scared", 0.8, 8)
	if self.random:NextNumber() < 0.4 then
		self.speak(body.model, pick(self.random, SCARED_LINES), "scared")
	end
	self:_pickSpot(body, trip, spots, 1)
	return true
end

-- Tries the spots in order until one has a way there.
function Civilians._pickSpot(self: any, body: any, trip: any, spots: { BasePart }, i: number)
	if not body.act or body.act.trip ~= trip then
		return
	end
	local spot = spots[i]
	local incident = trip.incident
	local avoidRadius = 8 + 4 * incident.severity + 6
	local calm = between(self.random, CALM) * (0.8 + trip.fear / 200)
	if not spot or i > 3 then
		-- Nowhere reachable: back off a little, watch from there, then carry on.
		trip.choosing = false
		trip.steps = {
			{ go = trip.meanwhile, speed = trip.run, direct = true },
			{ wait = calm * 0.6, loop = "Watch", face = incident.position },
			{ rejoin = true, avoid = incident.position, avoidRadius = avoidRadius },
		}
		return
	end
	local position = body.root.Position
	local linkName = spot:GetAttribute("DoorLink")
	local link = if typeof(linkName) == "string" then Nav.doorLink(linkName) else nil
	local first = if link then link.Position else spot.Position

	local function chosen()
		if not body.act or body.act.trip ~= trip then
			return
		end
		Nav.claim(spot)
		trip.spot = spot
		local stand = Nav.standOn(spot, self.random)
		local walk = body.walkSpeed
		local hide = { wait = calm, loop = if self.random:NextNumber() < 0.5 then "Phone" else nil, play = "Wary", face = incident.position }
		local back = { rejoin = true, avoid = incident.position, avoidRadius = avoidRadius, speed = walk * 0.9 }
		if link then
			local inner, door = Nav.through(link)
			hide.face = link.Position -- keep an eye on the door
			trip.steps = {
				{ go = link.Position, speed = trip.run, meanwhile = trip.meanwhile },
				{ door = door },
				{ go = inner, speed = trip.run * 0.6, direct = true },
				{ go = stand, speed = walk },
				hide,
				{ go = inner, speed = walk },
				{ door = door },
				{ go = link.Position, speed = walk, direct = true },
				back,
			}
		else
			trip.steps = {
				{ go = stand, speed = trip.run, meanwhile = trip.meanwhile },
				hide,
				back,
			}
		end
		trip.choosing = false
	end

	if not Nav.nearPlayer(position) or Nav.clear(position, first, true) then
		chosen()
		return
	end
	Nav.request(position, first, function(points)
		if points then
			chosen()
		else
			self:_pickSpot(body, trip, spots, i + 1)
		end
	end)
end

---------------------------------------------------------------- popping into shops

-- Walkers passing a DoorLink sometimes go in for a bit.
function Civilians._errands(self: any, body: any, now: number)
	if not body.corner or body.root.Anchored or now < (body.nextErrand or 0) then
		return
	end
	body.nextErrand = now + ERRAND_CHECK
	local position = body.root.Position
	if not Nav.nearPlayer(position) or not self.population.paths[body.citizen.id] then
		return
	end
	for _, link in Nav.doorLinks() do
		if flatDistance(link.Position, position) < ERRAND_NEAR and math.abs(link.Position.Y - position.Y) < 6 then
			-- A place that runs its own life (Server.Living) may want them in as a customer.
			if self.onErrand and self.onErrand(body, link) then
				return
			end
			if self.random:NextNumber() >= ERRAND_CHANCE then
				return
			end
			body.nextErrand = now + between(self.random, ERRAND_AGAIN)
			local inner, door = Nav.through(link)
			local inward = (inner - link.Position) * FLAT
			inward = if inward.Magnitude > 0.1 then inward.Unit else Vector3.zero
			local walk = body.walkSpeed
			local spot = inner + inward * self.random:NextNumber(1, 4) + inward:Cross(Vector3.yAxis) * self.random:NextNumber(-3, 3)
			self:_startTrip(body, "errand", ERRAND_LIMIT, {
				steps = {
					{ go = link.Position, speed = walk },
					{ door = door },
					{ go = inner, speed = walk, direct = true },
					{ go = spot, speed = walk, direct = true },
					{ wait = between(self.random, ERRAND_STAY), loop = if self.random:NextNumber() < 0.5 then "Window" else "Phone", face = spot + inward * 6 },
					{ go = inner, speed = walk, direct = true },
					{ door = door },
					{ go = link.Position, speed = walk, direct = true },
					{ rejoin = true },
				},
			})
			return
		end
	end
end

end
