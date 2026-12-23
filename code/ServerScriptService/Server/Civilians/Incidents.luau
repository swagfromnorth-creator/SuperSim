--!strict
-- Noticing strange things (fights, smashed walls, flying) and reacting. Part of Server.Civilians: adds its methods to Civilians.

local Shared = require(script.Parent.Shared)
local Players = Shared.Players
local CollectionService = Shared.CollectionService
local FLAT = Shared.FLAT
local SEEN_BASE = Shared.SEEN_BASE
local SEEN_PER = Shared.SEEN_PER
local WATCH_FOR = Shared.WATCH_FOR
local SAFE_DISTANCE = Shared.SAFE_DISTANCE
local BUZZ_TIME = Shared.BUZZ_TIME
local FLY_HEIGHT = Shared.FLY_HEIGHT
local FLY_TIME = Shared.FLY_TIME
local GOSSIP = Shared.GOSSIP
local BUZZ = Shared.BUZZ
local pick = Shared.pick
local between = Shared.between
local trait = Shared.trait
local rootOf = Shared.rootOf
local canSee = Shared.canSee

return function(Civilians: any)

---------------------------------------------------------------- strange things

-- Something happened that people would stop and stare at.
-- kind: fight, knockout, smash, flying.  severity 1..3.
function Civilians.report(self: any, kind: string, position: Vector3, severity: number, actor: Player?)
	local now = os.clock()
	local radius = SEEN_BASE + SEEN_PER * severity
	local incident = { kind = kind, position = position, severity = severity, actor = actor, time = now }
	for _, body in self.population.bodies do
		local away = (body.root.Position - position).Magnitude
		if away > radius or body.fight or body.talk or not body.root.Parent or Civilians.isDown(body) then
			continue -- busy, or down / dead: they notice nothing
		end
		if body.act and body.act.kind == "flee" then
			continue -- already running
		end
		local sees = canSee(body.root.Position, position)
		if not sees and (severity < 3 or away > radius * 0.5) then
			continue -- heard nothing, or only a thud far off
		end
		body.buzz = incident
		body.buzzUntil = now + BUZZ_TIME
		-- Gossip worth repeating: who did it.
		if actor and sees and GOSSIP[kind] then
			self:remember(body.citizen, actor, kind, position, nil)
		end
		task.delay(self.random:NextNumber(0.05, 0.45), function()
			self:_react(body, incident, sees)
		end)
	end
end

-- Every punch and every falling wall is reported, so one fight is many
-- incidents. The first one gets the full reaction; while it keeps going nearby
-- people carry on with what they're already doing about it.
local SAME_EVENT = 8 -- seconds of quiet before it counts as something new
local SAME_PLACE = 40 -- studs
local GASP_AGAIN = 8 -- seconds between Wary / Startled for one person

function Civilians._gasp(self: any, body: any, move: string)
	local now = os.clock()
	if now < (body.gaspAgain or 0) then
		return
	end
	body.gaspAgain = now + GASP_AGAIN
	self.play(body.model, move)
end

-- More of what they already reacted to? Then no new reaction. Worse than
-- before (a fight becomes a knockout) counts as new.
function Civilians._stillGoing(self: any, body: any, incident: any, sees: boolean): boolean
	local now = os.clock()
	local last = body.reacted
	if not last or now > last.till or incident.severity > last.severity or (incident.position - last.position).Magnitude > SAME_PLACE or (sees and not last.sees) then
		body.reacted = { till = now + SAME_EVENT, severity = incident.severity, position = incident.position, sees = sees }
		return false
	end
	last.till = now + SAME_EVENT
	last.position = incident.position
	local act = body.act
	if act and act.kind == "watch" then
		act.face = incident.position
		act.ends = math.max(act.ends, now + 3) -- it isn't over: keep watching
		-- It came to them: now they run (unless they're the curious kind).
		local curious = trait(body.citizen, 2) > 72 and trait(body.citizen, 3) > 35
		if not curious and ((body.root.Position - incident.position) * FLAT).Magnitude < SAFE_DISTANCE * 0.6 and now > (body.fleeAgain or 0) then
			body.fleeAgain = now + 3
			self:_flee(body, incident, trait(body.citizen, 1))
		end
	end
	return true
end

function Civilians._react(self: any, body: any, incident: any, sees: boolean)
	if body.fight or body.talk or not body.root.Parent or self.population.bodies[body.citizen.id] ~= body or Civilians.isDown(body) then
		return
	end
	-- Someone Server.Living runs (staff at work, a seated customer) may react in place.
	if self.onReact and self.onReact(body, incident, sees) then
		return
	end
	if body.act and body.act.kind == "flee" then
		return
	end
	if self:_stillGoing(body, incident, sees) then
		return
	end
	if body.act and body.act.kind == "chat" then
		self:_endChat(body.act.chat)
	elseif body.act then
		self:_finish(body)
	end
	local courage = trait(body.citizen, 3)
	local curiosity = trait(body.citizen, 2)
	local fear = trait(body.citizen, 1)
	local startled = if not sees then "surprised" elseif fear > courage + 20 then "scared" else "surprised"
	body.mood:react(startled, 0.35 + 0.15 * incident.severity, 5)
	self:_gasp(body, if fear > courage + 20 then "Wary" else "Startled")
	if incident.severity < 2 or not sees then
		self:_begin(body, "startled", 1.6, nil, incident.position)
		return
	end
	if curiosity > 72 and courage > 35 then
		self:_watch(body, incident)
		return
	end
	-- Close by, or scared: run to a SafeSpot (Workspace.NavHelpers), calm down,
	-- then walk back the long way round (Trips).
	local away = ((body.root.Position - incident.position) * FLAT)
	local safety = if fear > 65 then SAFE_DISTANCE + 5 else SAFE_DISTANCE
	if (away.Magnitude < safety * 2 or fear > courage) and self:_flee(body, incident, fear) then
		return
	end
	-- Nowhere safe to go: back off to a safe distance, then stay and watch.
	if away.Magnitude < safety and not body.root.Anchored then
		local back = if away.Magnitude > 0.1 then away.Unit else -body.root.CFrame.LookVector
		self:_begin(body, "backoff", 2, nil, nil)
		body.humanoid.WalkSpeed = body.walkSpeed * 1.6
		body.gait(body.walkSpeed * 1.6)
		body.humanoid:MoveTo(body.root.Position + back * (safety - away.Magnitude + 2))
		task.delay(1.6, function()
			if body.act and body.act.kind == "backoff" then
				self:_watch(body, incident)
			end
		end)
	else
		task.delay(0.9, function()
			if body.act and body.act.kind == "startled" or not body.act then
				self:_watch(body, incident)
			end
		end)
		self:_begin(body, "startled", 2, nil, incident.position)
	end
end

function Civilians._watch(self: any, body: any, incident: any)
	if body.fight or body.talk or not body.root.Parent then
		return
	end
	body.act = nil
	local loop = if self.random:NextNumber() < 0.35 then "Film" else "Watch"
	local seconds = between(self.random, WATCH_FOR) * (0.6 + 0.3 * incident.severity)
	self:_begin(body, "watch", seconds, loop, incident.position)
	body.act.incident = incident
	if self.random:NextNumber() < 0.4 then
		task.delay(self.random:NextNumber(0.5, 2), function()
			if body.act and body.act.kind == "watch" then
				self.play(body.model, "Point")
				self.speak(body.model, pick(self.random, BUZZ[incident.kind] or BUZZ.fight), "scared")
			end
		end)
	end
end

---------------------------------------------------------------- watching for strange things

function Civilians._watchSkies(self: any, now: number)
	self.airborne = self.airborne or {}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if not root then
			self.airborne[player] = nil
			continue
		end
		params.FilterDescendantsInstances = { player.Character :: Instance }
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -FLY_HEIGHT - 3, 0), params)
		local info = self.airborne[player]
		if hit then
			if info then
				info.since = nil
			end
		else
			info = info or { next = 0 }
			self.airborne[player] = info
			info.since = info.since or now
			if now - info.since > FLY_TIME and now > info.next then
				info.next = now + 15
				self:report("flying", root.Position, 2, player)
			end
		end
	end
end

-- Someone tears past low overhead: people under it drop and cover their heads,
-- those a little further off brace and hold on to their hats.
local BUZZED_SPEED, DUCK_WITHIN, BRACE_WITHIN, BUZZED_HEIGHT, DUCK_AGAIN = 45, 11, 26, 24, 5
function Civilians._flyBy(self: any)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if not root or root.AssemblyLinearVelocity.Magnitude < BUZZED_SPEED then
			continue
		end
		local velocity = root.AssemblyLinearVelocity * FLAT
		if velocity.Magnitude < 20 then
			continue -- straight up or down
		end
		local way = velocity.Unit
		for _, body in self.population.bodies do
			if not body.root.Parent or body.root.Anchored or body.fight or body.talk or now < (body.duckAgain or 0) or Civilians.isDown(body) then
				continue
			end
			if body.act and (body.act.kind == "flee" or body.act.kind == "backoff") then
				continue
			end
			local gap = root.Position - body.root.Position
			local along = -(gap * FLAT):Dot(way) -- how far in front of you they are
			local away = (gap * FLAT + way * along).Magnitude -- how close you'll pass
			if along < -6 or along > velocity.Magnitude * 0.45 or away > BRACE_WITHIN or gap.Y > BUZZED_HEIGHT or gap.Y < -6 or not canSee(body.root.Position, root.Position) then
				continue
			end
			body.duckAgain = now + DUCK_AGAIN
			local duck = away < DUCK_WITHIN
			if not body.act then
				self:_begin(body, "startled", if duck then 2 else 1.7, nil, root.Position)
			end
			body.gaspAgain = math.max(body.gaspAgain or 0, now + 2.5) -- no gasp on top of it
			self.play(body.model, if duck then "DuckHat" else "WindBrace")
		end
	end
end

-- Walls being smashed (workspace.demolishion deletes pieces of the City).
function Civilians._watchWalls(self: any)
	local pending: { Vector3 } = {}
	workspace:WaitForChild("City").DescendantRemoving:Connect(function(item)
		if item:IsA("BasePart") and CollectionService:HasTag(item, "Destroyable") then
			table.insert(pending, item.Position)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if #pending > 0 then
				local middle = Vector3.zero
				for _, position in pending do
					middle += position / #pending
				end
				table.clear(pending)
				local nearest, close = nil, 30
				for _, player in Players:GetPlayers() do
					local root = rootOf(player)
					if root and (root.Position - middle).Magnitude < close then
						nearest, close = player, (root.Position - middle).Magnitude
					end
				end
				self:report("smash", middle, 3, nearest)
			end
		end
	end)
end

end
