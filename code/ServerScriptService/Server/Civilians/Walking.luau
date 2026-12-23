--!strict
-- Walking around people, stopping now and then, and noticing players. Part of Server.Civilians: adds its methods to Civilians.

local Shared = require(script.Parent.Shared)
local Players = Shared.Players
local FLAT = Shared.FLAT
local LOOK_AHEAD = Shared.LOOK_AHEAD
local SIDESTEP = Shared.SIDESTEP
local MAX_LANE = Shared.MAX_LANE
local PAUSE_EVERY = Shared.PAUSE_EVERY
local PAUSE_FOR = Shared.PAUSE_FOR
local GREET_DISTANCE = Shared.GREET_DISTANCE
local GREET_AGAIN = Shared.GREET_AGAIN
local SPACE = Shared.SPACE
local SPACE_AFTER = Shared.SPACE_AFTER
local SPACE_AGAIN = Shared.SPACE_AGAIN
local GREET = Shared.GREET
local GRUMBLE = Shared.GRUMBLE
local SPACE_LINES = Shared.SPACE_LINES
local SCARED_LINES = Shared.SCARED_LINES
local pick = Shared.pick
local between = Shared.between
local trait = Shared.trait
local fill = Shared.fill
local playerId = Shared.playerId
local rootOf = Shared.rootOf
local canSee = Shared.canSee

return function(Civilians: any)

---------------------------------------------------------------- walking

-- Where to head this tick instead of straight at the corner: around people.
function Civilians.steer(self: any, body: any, goal: Vector3): Vector3
	local position = body.root.Position
	local ahead = (goal - position) * FLAT
	if ahead.Magnitude < 0.5 then
		return goal
	end
	local forward = ahead.Unit
	local right = forward:Cross(Vector3.yAxis)
	local push = 0
	local hurry = false

	local function avoid(other: Vector3, strength: number, reach: number)
		local offset = (other - position) * FLAT
		local along = offset:Dot(forward)
		local across = offset:Dot(right)
		-- Ahead of them, or still alongside: keep clear until they're past.
		if along > -3 and along < reach and math.abs(across) < SIDESTEP + (strength - 1) * 2 then
			-- Step away from them; head-on, everyone keeps right.
			local side = if across > 0.4 then -1 elseif across < -0.4 then 1 else 1
			local near = if along <= 2 then 1 else 1 - (along - 2) / reach
			push += side * strength * near * (SIDESTEP + 0.6)
		end
	end

	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (root.Position - position).Magnitude < 16 then
			local edge = self.relationships:get(body.citizen.id, playerId(player))
			if edge and edge.fear >= 40 then
				avoid(root.Position, 2.2, 12) -- a wide berth, and quicker steps
				hurry = (root.Position - position).Magnitude < 12
			else
				avoid(root.Position, 1.3, LOOK_AHEAD * 1.8) -- players are seen coming from further
			end
		end
	end
	for _, other in self.population.bodies do
		if other ~= body and (other.root.Position - position).Magnitude < LOOK_AHEAD + 1 then
			avoid(other.root.Position, 1, LOOK_AHEAD)
		end
	end

	-- Quick to step aside, slow to drift back.
	local want = math.clamp(push, -MAX_LANE, MAX_LANE)
	local lane = body.lane or 0
	body.lane = lane + (want - lane) * (if math.abs(want) > math.abs(lane) then 0.6 else 0.2)
	local speed = if hurry then body.walkSpeed * 1.5 else body.walkSpeed
	if body.humanoid.WalkSpeed ~= speed then
		body.humanoid.WalkSpeed = speed
		body.gait(speed)
	end
	if math.abs(body.lane) < 0.1 then
		return goal
	end
	-- The lane is measured from their usual line (last corner to next corner),
	-- so they come back to it instead of drifting.
	local corners = self.population.paths[body.citizen.id].corners
	local from = corners[(body.corner - 2) % 4 + 1]
	local line = (goal - from) * FLAT
	local onLine = position
	if line.Magnitude > 0.5 then
		local unit = line.Unit
		onLine = from + unit * math.clamp((position - from):Dot(unit), 0, line.Magnitude)
		forward, right = unit, unit:Cross(Vector3.yAxis)
	end
	-- Aim close ahead, so the step aside is a real step and not a slow drift.
	local reach = math.min(((goal - onLine) * FLAT).Magnitude, 3)
	return Vector3.new(onLine.X, position.Y, onLine.Z) + forward * reach + right * body.lane
end

-- Now and then, a walker stops to check their phone or look in a window.
function Civilians._pauses(self: any, body: any, now: number)
	if not body.corner then
		return
	end
	body.nextPause = body.nextPause or now + between(self.random, PAUSE_EVERY)
	if now < body.nextPause then
		return
	end
	body.nextPause = now + between(self.random, PAUSE_EVERY)
	local corners = self.population.paths[body.citizen.id].corners
	local middle = (corners[1] + corners[2] + corners[3] + corners[4]) / 4
	local toward = (middle - body.root.Position) * FLAT
	-- The buildings are on the inside of their loop.
	local forward = ((corners[body.corner] - body.root.Position) * FLAT)
	local inward = if forward.Magnitude > 0.1 then forward.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	if inward:Dot(toward) < 0 then
		inward = -inward
	end
	if trait(body.citizen, 2) > 48 then
		self:_begin(body, "pause", between(self.random, PAUSE_FOR), "Window", body.root.Position + inward * 10)
	else
		self:_begin(body, "pause", between(self.random, PAUSE_FOR), "Phone", nil)
	end
end

-- Friends wave, enemies grumble, and people standing still don't like you too close.
function Civilians._players(self: any, body: any, now: number)
	body.greeted = body.greeted or {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if not root then
			continue
		end
		local away = ((root.Position - body.root.Position) * FLAT).Magnitude
		local id = playerId(player)
		if away < GREET_DISTANCE and now > (body.greeted[player] or 0) and canSee(body.root.Position, root.Position) then
			local edge = self.relationships:get(body.citizen.id, id)
			if edge and edge.fear >= 40 then
				body.greeted[player] = now + GREET_AGAIN
				body.mood:react("scared", 0.7, 4)
				if self.random:NextNumber() < 0.5 then
					self.speak(body.model, pick(self.random, SCARED_LINES), "scared")
				end
			elseif edge and edge.feeling >= 30 then
				body.greeted[player] = now + GREET_AGAIN
				self.play(body.model, "Wave")
				body.mood:react("happy", 0.6, 4)
				self.speak(body.model, fill(pick(self.random, GREET), { name = player.DisplayName }), "compliment")
			elseif edge and edge.feeling <= -30 then
				body.greeted[player] = now + GREET_AGAIN
				body.mood:react("angry", 0.5, 4)
				self.speak(body.model, pick(self.random, GRUMBLE), "insult")
			end
		end
		-- Too close to someone standing still.
		local standing = (body.act and not (body.act.trip and body.act.trip.moving)) or body.root.Anchored
		if standing and not body.talk and away < SPACE then
			body.crowded = body.crowded or now
			if now - body.crowded > SPACE_AFTER and now > (body.spaceAgain or 0) then
				body.spaceAgain = now + SPACE_AGAIN
				body.crowded = nil
				self.play(body.model, "Wary")
				self.speak(body.model, pick(self.random, SPACE_LINES), "cold")
				body.mood:react("angry", 0.3, 3)
				if not body.root.Anchored then
					local back = (body.root.Position - root.Position) * FLAT
					back = if back.Magnitude > 0.1 then back.Unit else -body.root.CFrame.LookVector
					body.humanoid.WalkSpeed = body.walkSpeed
					body.humanoid:MoveTo(body.root.Position + back * 4)
					task.delay(0.8, function()
						if body.act and body.root.Parent then
							body.humanoid.WalkSpeed = 0
						end
					end)
				end
			end
		elseif away < SPACE + 1 then
			-- still close
		else
			body.crowded = nil
		end
	end
end

end
