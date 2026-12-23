--!strict
-- Everyday life for citizens with a body: walking around people, stopping for a
-- while, noticing strange things, chatting with each other, and passing on
-- gossip about players.
--
-- One thing runs a citizen at a time. A fight (Brains, body.fight) beats a
-- player talking to them (Main, body.talk), which beats what they're doing here
-- (body.act). While body.act is set they stand still; Population won't walk them.
-- The model's "Activity" attribute tells clients which loop to play (CitizenMoves).
local Shared = require(script:WaitForChild("Shared"))
local RunService = Shared.RunService
local TICK = Shared.TICK
local FLAT = Shared.FLAT
local TURN_SPEED = Shared.TURN_SPEED
local OFFSCREEN_EVERY = Shared.OFFSCREEN_EVERY

local Civilians = {}
Civilians.__index = Civilians

-- deps: speak(model, text, tone), play(model, move)
function Civilians.new(population: any, relationships: any, deps: any)
	local self = setmetatable({
		population = population,
		relationships = relationships,
		speak = deps.speak,
		play = deps.play,
		random = Random.new(),
		chats = {} :: { any },
		incidents = {} :: { any },
		trips = {} :: { [any]: any }, -- body -> trip (Trips)
		-- Server.Living: onErrand(body, link) -> true when it takes a passer-by
		-- in through that door as a customer.
		onErrand = nil :: ((any, BasePart) -> boolean)?,
	-- Server.Living: onReact(body, incident, sees) -> true when it handled the reaction
	onReact = nil :: ((any, any, boolean) -> boolean)?,
	}, Civilians)
	Civilians.current = self -- for Server.Living
	return self
end

-- Free to start something new here?
function Civilians._free(self: any, body: any): boolean
	return body.root.Parent ~= nil
		and not body.fight
		and not body.talk
		and not body.act
		and self.population.bodies[body.citizen.id] == body
		and body.humanoid.Health > 0
end

---------------------------------------------------------------- doing things

-- Stand still and do something. kind is for this module; loop is the animation.
function Civilians._begin(self: any, body: any, kind: string, seconds: number, loop: string?, face: Vector3?)
	body.act = { kind = kind, ends = os.clock() + seconds, face = face, home = if body.root.Anchored then body.root.CFrame else nil }
	if not body.root.Anchored then
		body.humanoid:MoveTo(body.root.Position)
		body.humanoid.WalkSpeed = 0
	end
	body.gait(0)
	body.model:SetAttribute("Activity", loop)
end

function Civilians._loop(_self: any, body: any, loop: string?)
	if body.model.Parent then
		body.model:SetAttribute("Activity", loop)
	end
end

-- Back to their day. Something else (a fight, a player) may have taken over.
function Civilians._finish(self: any, body: any)
	local act = body.act
	if not act then
		return
	end
	body.act = nil
	if body.model.Parent then
		body.model:SetAttribute("Activity", nil)
	end
	if not body.root.Parent or body.fight or body.talk then
		return
	end
	if body.corner then
		body.humanoid.WalkSpeed = body.walkSpeed
		body.gait(body.walkSpeed)
	elseif act.home and body.root.Anchored then
		game:GetService("TweenService"):Create(body.root, TweenInfo.new(0.6), { CFrame = act.home }):Play()
	end
end

-- The rest lives in the modules inside this one.
for _, part in { "Walking", "Incidents", "Gossip", "Chats", "Trips" } do
	require(script:WaitForChild(part) :: ModuleScript)(Civilians)
end

---------------------------------------------------------------- every tick

function Civilians._tick(self: any)
	local now = os.clock()
	for _, body in self.population.bodies do
		if not body.root.Parent then
			continue
		end
		-- Something else took over.
		if body.act and (body.fight or body.talk) then
			if body.act.chat then
				self:_endChat(body.act.chat)
			end
			body.act = nil
			body.model:SetAttribute("Activity", nil)
		end
		local act = body.act
		if act and now > act.ends then
			if act.chat then
				self:_endChat(act.chat) -- a chat that never finished
			else
				self:_finish(body)
			end
		end
		if not body.fight and not body.talk then
			self:_players(body, now)
			if self:_free(body) then
				self:_errands(body, now)
			end
			if self:_free(body) then
				self:_pauses(body, now)
			end
		end
	end
	self:_findChats(now)
	self:_watchSkies(now)
end

function Civilians.start(self: any)
	self:_watchWalls()
	self:_startTrips()
	task.spawn(function() -- quicker than the tick: a flyer is past in a blink
		while true do
			task.wait(0.1)
			local ok, problem = pcall(self._flyBy, self)
			if not ok then
				warn("[Civilians] fly-by", problem)
				task.wait(5)
			end
		end
	end)
	task.spawn(function()
		while true do
			local ok, problem = pcall(self._tick, self)
			if not ok then
				warn("[Civilians]", problem)
			end
			task.wait(TICK)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(OFFSCREEN_EVERY)
			pcall(self._offscreen, self)
		end
	end)
	-- Turn to face what they're doing something about.
	RunService.Heartbeat:Connect(function(dt)
		for _, body in self.population.bodies do
			local act = body.act
			if act and act.face and body.root.Parent and not body.fight and not body.talk and not (act.trip and act.trip.moving) then
				local dir = (act.face - body.root.Position) * FLAT
				if dir.Magnitude > 0.1 then
					local want = CFrame.lookAt(body.root.Position, body.root.Position + dir)
					body.root.CFrame = body.root.CFrame:Lerp(want, 1 - math.exp(-dt * TURN_SPEED))
				end
			end
		end
	end)
end

return Civilians
