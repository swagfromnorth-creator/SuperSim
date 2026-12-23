--!strict
-- One citizen living their life in a place (Server.Living): walks there on a
-- real path, lines up exactly on a marker, sits, plays clips with props in
-- hand, and hands things over at the right moment of a clip.
--
-- Everything here yields and is run inside the actor's own thread. If a fight,
-- a player talking to them, a flee, or their body going away takes over, the
-- next call throws Actor.INTERRUPT; Living catches it, cleans up (drops what
-- they hold, frees their spots) and starts their role again later.
--
-- The root is anchored the whole time: moving is a glide along the path at
-- walking speed with the walk animation, always resting on the floor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Markers = require(ReplicatedStorage:WaitForChild("Markers"))
local Nav = require(script.Parent.Parent.Nav)
local Holds = require(script.Parent.Holds)

local FLAT = Vector3.new(1, 0, 1)
local SNUG = 0.8 -- studs from the root to the front of a worktop, counter or shelf
local TURN = 10 -- how fast they turn while walking

local Actor = {}
local livingModule: any = nil
local function Living_actors()
	if not livingModule then
		livingModule = require(script.Parent)
	end
	return pairs(livingModule.actors)
end
Actor.__index = Actor
Actor.INTERRUPT = setmetatable({}, { __tostring = function() return "interrupted" end })

local animations = game:GetService("ServerStorage"):WaitForChild("Animations") -- the full clips; players only get light copies (ServerStorage.ClipStore)
local itemsFolder = workspace:FindFirstChild("LivingItems") or Instance.new("Folder")
itemsFolder.Name = "LivingItems"
itemsFolder.Parent = workspace
Actor.items = itemsFolder

---------------------------------------------------------------- clip info

type ClipInfo = { length: number, loop: boolean, marks: { { t: number, name: string } } }
local clips: { [string]: ClipInfo } = {}
function Actor.clip(name: string): ClipInfo
	local known = clips[name]
	if known then
		return known
	end
	local sequence = animations:FindFirstChild(name) :: KeyframeSequence?
	local info: ClipInfo = { length = 1, loop = false, marks = {} }
	if sequence then
		local length = 0
		for _, keyframe in sequence:GetKeyframes() do
			local k = keyframe :: Keyframe
			length = math.max(length, k.Time)
			for _, marker in k:GetMarkers() do
				table.insert(info.marks, { t = k.Time, name = marker.Name })
			end
		end
		table.sort(info.marks, function(a, b) return a.t < b.t end)
		info.length = math.max(length, 0.1)
		info.loop = sequence.Loop
	else
		warn("[Living] no clip", name)
	end
	clips[name] = info
	return info
end

---------------------------------------------------------------- the floor

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
floorParams.FilterDescendantsInstances = { workspace:WaitForChild("City") }

-- The top of whatever is under this point (floor, seat), searching down.
function Actor.floorAt(position: Vector3, above: number?, depth: number?): number?
	local from = position + Vector3.new(0, above or 2, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -(depth or 8), 0), floorParams)
	return if hit then hit.Position.Y else nil
end

-- A straight walk between two floor points with nothing in the way, from the
-- ankles to above the head (so not under a tabletop either).
local wayParams = RaycastParams.new()
wayParams.FilterType = Enum.RaycastFilterType.Include
wayParams.FilterDescendantsInstances = { workspace:WaitForChild("City") }
local boxParams = OverlapParams.new()
boxParams.FilterType = Enum.RaycastFilterType.Include
boxParams.FilterDescendantsInstances = { workspace:WaitForChild("City") }
boxParams.RespectCanCollide = false
-- Checked with boxes laid along the way (a sweep would miss what it starts
-- touching, like the counter someone stands snug against). The first box
-- starts half a stud ahead, so what is right behind or beside them is not in
-- the way of walking off. Parts that can't be touched or seen don't count.
function Actor.clearWay(fromFloor: Vector3, toFloor: Vector3, width: number?): boolean
	local flat = (toFloor - fromFloor) * Vector3.new(1, 0, 1)
	local length = flat.Magnitude
	if length < 0.5 then
		return true
	end
	local dir = flat / length
	local size = Vector3.new(width or 2.1, 4.1, 0.9)
	local d = 0.5
	while d <= length + 0.01 do
		local at = fromFloor + dir * math.min(d, length) + Vector3.new(0, 0.5 + 2.05, 0)
		for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(at, at + dir), size, boxParams) do
			if part.CanCollide or (part.CanQuery and part.Transparency < 0.9 and part.Size.Magnitude > 1.2) then
				return false
			end
		end
		d += 0.6
	end
	return true
end

-- Something in front at waist height (worktop, counter, shelf, fridge)?
function Actor.frontOf(position: Vector3, look: Vector3, reach: number): Vector3?
	-- A body-sized slab swept forward (from the shins to above the head), not a
	-- single ray: a ray at waist height slips between a shelf's boards and
	-- finds its back panel, which would put them inside the shelf.
	local flat = (look * FLAT)
	if flat.Magnitude < 0.01 then
		return nil
	end
	flat = flat.Unit
	local hit = workspace:Blockcast(CFrame.lookAt(position, position + flat), Vector3.new(1.6, 4.0, 0.1), flat * reach, floorParams)
	return if hit then hit.Position else nil
end

-- Nudge a path's middle points away from what they pass close to (the path
-- finder works on a coarse grid and cuts close to shelves and counters).
local relaxParams = RaycastParams.new()
relaxParams.FilterType = Enum.RaycastFilterType.Include
relaxParams.FilterDescendantsInstances = { workspace:WaitForChild("City") }
function Actor.relax(points: { Vector3 }, floorY: (Vector3) -> number)
	-- short legs first, so a leg that cuts a corner has a point to push out
	local i = 1
	while i < #points and #points < 60 do
		local gap = ((points[i + 1] - points[i]) * FLAT).Magnitude
		if gap > 2.5 then
			table.insert(points, i + 1, points[i]:Lerp(points[i + 1], 2.2 / gap))
		end
		i += 1
	end
	for _ = 1, 2 do
		for i = 2, #points - 1 do
			local p = points[i]
			local base = Vector3.new(p.X, floorY(p), p.Z)
			local push = Vector3.zero
			for k = 0, 7 do
				local dir = Vector3.new(math.cos(k * math.pi / 4), 0, math.sin(k * math.pi / 4))
				for _, h in { 1.0, 2.6 } do
					local hit = workspace:Raycast(base + Vector3.new(0, h, 0), dir * 1.7, relaxParams)
					if hit and hit.Instance.CanCollide then
						push -= dir * (1.7 - hit.Distance)
					end
				end
			end
			if push.Magnitude > 0.05 then
				push = push.Unit * math.min(push.Magnitude, 1.2)
				local moved = p + push
				if Actor.clearWay(base, base + push, 1.2) then
					points[i] = moved
				end
			end
		end
	end
end

---------------------------------------------------------------- life cycle

function Actor.new(living: any, body: any, place: any, role: string)
	local self = setmetatable({
		living = living,
		body = body,
		place = place,
		role = role,
		held = {} :: { Model },
		claims = {} :: { [BasePart]: boolean },
		serial = 0,
		moving = nil :: any,
		seated = nil :: any,
		alive = true,
		act = nil :: any,
		speed = math.clamp((body.walkSpeed or 8) * 0.8, 5.5, 8),
		scale = body.model:GetScale(),
		random = Random.new(),
		stage = nil :: string?,
	}, Actor)
	self:tag(true)
	return self
end

-- Take the body over from the street life (Civilians, Population).
function Actor.own(self: any)
	local body = self.body
	self.act = { kind = "living", ends = math.huge, living = self }
	body.act = self.act
	body.root.Anchored = true
	body.humanoid.WalkSpeed = 0
	body.gait(0)
	body.model:SetAttribute("Activity", "Living")
end

-- Still ours to run?
function Actor.ok(self: any): boolean
	local body = self.body
	return self.alive
		and not self.alarm
		and body.root.Parent ~= nil
		and body.act == self.act
		and not body.fight
		and not body.talk
		and body.humanoid.Health > 0
		and self.living.population.bodies[body.citizen.id] == body
end

function Actor.check(self: any)
	if not self:ok() then
		error(Actor.INTERRUPT, 0)
	end
end

function Actor.wait(self: any, seconds: number)
	local done = os.clock() + seconds
	repeat
		task.wait(0.1)
		self:check()
	until os.clock() >= done
end

-- Wait until a test passes (or time runs out). Returns whether it passed.
function Actor.waitFor(self: any, test: () -> boolean, seconds: number): boolean
	local done = os.clock() + seconds
	while not test() do
		if os.clock() >= done then
			return false
		end
		task.wait(0.2)
		self:check()
	end
	return true
end

---------------------------------------------------------------- spots

function Actor.claim(self: any, marker: BasePart): boolean
	if Markers.claim(marker, self) then
		self.claims[marker] = true
		return true
	end
	return false
end

function Actor.release(self: any, marker: BasePart?)
	if marker then
		Markers.release(marker, self)
		self.claims[marker] = nil
	end
end

function Actor.releaseAll(self: any)
	for marker in self.claims do
		Markers.release(marker, self)
	end
	self.claims = {}
end

---------------------------------------------------------------- clips

function Actor.setClip(self: any, name: string?, restart: boolean?)
	-- The same loop again: leave it running (a restart shows as a jump back
	-- to its first frame). One-shot clips, and loops with markers to keep in
	-- step (restart = true), always start over.
	if name and name == self.clipName and not restart and Actor.clip(name).loop then
		return
	end
	self.clipName = name
	self.serial += 1
	if self.body.model.Parent then
		self.body.model:SetAttribute("Clip", if name then `{name}:{self.serial}` else nil)
	end
end

function Actor.arms(self: any, name: string?)
	if self.body.model.Parent then
		self.body.model:SetAttribute("Arms", name)
	end
end

-- Runs the clip's markers as they come round: marks[name](count). Loops for
-- `seconds` (loop clips) or once (the clip's length).
function Actor.play(self: any, name: string, marks: { [string]: (number) -> () }?, seconds: number?, stop: (() -> boolean)?)
	local info = Actor.clip(name)
	-- Looping the same loop again: let it run on (restarting it every few
	-- seconds shows as the same few moves over and over).
	self:setClip(name, marks ~= nil or not seconds)
	local start = os.clock()
	local total = seconds or info.length
	local cycle, nextMark, count = 0, 1, {}
	while true do
		local elapsed = os.clock() - start
		if elapsed >= total or (stop and stop()) then
			break
		end
		local inCycle = elapsed - cycle * info.length
		if inCycle >= info.length then
			if not info.loop then
				break
			end
			cycle += 1
			nextMark = 1
			inCycle -= info.length
		end
		while marks and info.marks[nextMark] and info.marks[nextMark].t <= inCycle do
			local mark = info.marks[nextMark].name
			nextMark += 1
			local callback = marks[mark]
			if callback then
				count[mark] = (count[mark] or 0) + 1
				callback(count[mark])
			end
		end
		task.wait(0.03)
		self:check()
	end
end

-- Loop for a while, then nothing (back to the idle the server chooses next).
function Actor.loop(self: any, name: string, seconds: number, marks: { [string]: (number) -> () }?)
	self:play(name, marks, seconds)
end

---------------------------------------------------------------- props

local function quiet(model: Model, anchored: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = anchored and part == model.PrimaryPart
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
		end
	end
end

function Actor.newProp(name: string): Model
	local model = (ServerStorage:WaitForChild("Props") :: Folder):FindFirstChild(name)
	assert(model, "no prop " .. name)
	local copy = (model :: Model):Clone()
	quiet(copy, false)
	return copy
end

-- Put something in their hand (a new prop, or one that was lying somewhere).
function Actor.hold(self: any, what: string | Model, arm: string?): Model
	local prop = if type(what) == "string" then Actor.newProp(what) else what
	local info = Holds[prop.Name] or { arm = "Right Arm", at = CFrame.new(0, -1, 0) }
	local part = self.body.model:FindFirstChild(arm or info.arm) :: BasePart
	quiet(prop, false)
	local handle = prop.PrimaryPart :: BasePart
	local old = handle:FindFirstChild("HoldWeld")
	if old then
		old:Destroy()
	end
	local grip = handle:FindFirstChild("Grip") :: Attachment?
	local weld = Instance.new("Weld")
	weld.Name = "HoldWeld"
	weld.Part0 = part
	weld.Part1 = handle
	weld.C0 = info.at
	weld.C1 = CFrame.new(if grip then grip.Position else Vector3.zero)
	weld.Parent = handle
	prop.Parent = self.body.model
	table.insert(self.held, prop)
	return prop
end

-- Pick something up that is lying in the world: it is welded where it lies
-- (seen from the torso as the clip will have it at that moment: `torso` is
-- the torso's pose from the root, e.g. leaning in) and slides into its held
-- spot over `seconds`, so it travels with the hands instead of jumping.
function Actor.holdFrom(self: any, prop: Model, torso: CFrame, seconds: number): Model
	local lying = (prop.PrimaryPart :: BasePart).CFrame
	self:hold(prop)
	local handle = prop.PrimaryPart :: BasePart
	local weld = handle:FindFirstChild("HoldWeld") :: Weld?
	if weld then
		local goal = weld.C0
		local seen = self.body.root.CFrame * torso
		weld.C0 = seen:ToObjectSpace(lying) * weld.C1
		TweenService:Create(weld, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { C0 = goal }):Play()
	end
	return prop
end

local function unhold(self: any, prop: Model)
	local index = table.find(self.held, prop)
	if index then
		table.remove(self.held, index)
	end
	local handle = prop.PrimaryPart
	local weld = handle and handle:FindFirstChild("HoldWeld")
	if weld then
		weld:Destroy()
	end
end

-- Set it down (or make it appear) exactly here; it stays put.
function Actor.put(self: any?, prop: Model, at: CFrame)
	if self then
		unhold(self, prop)
	end
	quiet(prop, true)
	prop:PivotTo(at)
	prop.Parent = itemsFolder
end

-- Gone (eaten, put in a pocket, into the till).
function Actor.drop(self: any, prop: Model)
	unhold(self, prop)
	prop:Destroy()
end

-- Let everything fall (they were hit, they ran off).
function Actor.dropAll(self: any)
	for _, prop in table.clone(self.held) do
		unhold(self, prop)
		for _, part in prop:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = false
				part.CanCollide = true
				part.Massless = false
			end
		end
		prop.Parent = itemsFolder
		Debris:AddItem(prop, 25)
	end
	self.held = {}
end

---------------------------------------------------------------- moving

function Actor.hip(self: any): number
	return 3 * self.scale
end

-- Where the root goes to stand on the floor at this point.
function Actor.standing(self: any, position: Vector3): Vector3
	-- From knee height down: never steps up onto a seat or a table.
	local floor = Actor.floorAt(position, 1.5 - self:hip(), 8)
	if not floor then
		floor = Actor.floorAt(position, 1.5, 6) -- given a point at floor level
	end
	return Vector3.new(position.X, (floor or (position.Y - self:hip())) + self:hip(), position.Z)
end

-- Walk somewhere, round whatever's in the way.
function Actor.walkTo(self: any, goal: Vector3, speed: number?, direct: boolean?)
	self:check()
	local root = self.body.root
	local from = root.Position
	if ((goal - from) * FLAT).Magnitude < 0.6 then
		return
	end
	local points: { Vector3 }? = nil
	self:setClip(nil) -- whatever they were doing stops when they walk off
	-- Snug against a counter or worktop? Step back from it first: the body is
	-- 2 wide, and walking off sideways would put a shoulder through it.
	local look = (root.CFrame.LookVector * FLAT).Unit
	local waist = from - Vector3.new(0, 0.5, 0)
	if not direct and ((goal - from) * FLAT).Magnitude > 1.5 and Actor.frontOf(waist, look, 1.3) then
		local back = from - look * 0.9
		if Actor.clearWay(from - Vector3.new(0, self:hip(), 0), back - Vector3.new(0, self:hip(), 0), 1.4) then
			back = self:standing(back)
			self:settle(CFrame.lookAt(back, back + look), 0.35)
			from = back
		end
	end
	local far = ((goal - from) * FLAT).Magnitude > 24 -- long walks always take a path
	if direct or (not far and Actor.clearWay(from - Vector3.new(0, self:hip(), 0), goal - Vector3.new(0, self:hip(), 0))) then
		points = { goal }
	else
		local answered = false
		Nav.request(from, goal, function(found)
			points, answered = found, true
		end, "calm")
		self:waitFor(function() return answered end, 20)
		if not points then
			-- No way there from here: try right beside the goal, else give up
			-- and let the role pick again (never straight through things).
			local near = Actor.nearGoal(goal, self:hip())
			if near then
				answered = false
				Nav.request(from, near, function(found)
					points, answered = found, true
				end, "calm")
				self:waitFor(function() return answered end, 20)
			end
			if not points then
				error(Actor.INTERRUPT, 0)
			end
			table.insert(points :: { Vector3 }, near :: Vector3)
		end
		local hip = self:hip()
		Actor.relax(points :: { Vector3 }, function(p: Vector3): number
			return Actor.floorAt(Vector3.new(p.X, from.Y, p.Z), 1.5 - hip, 8) or (from.Y - hip)
		end)
		-- A path that stops short (a partial one) is no path: never finish it
		-- off with a straight line through whatever is in between.
		local last = (points :: { Vector3 })[#(points :: { Vector3 })]
		local ends = last and Vector3.new(last.X, goal.Y, last.Z) or from
		if ((ends - goal) * FLAT).Magnitude > 2 and not Actor.clearWay(ends - Vector3.new(0, self:hip(), 0), goal - Vector3.new(0, self:hip(), 0)) then
			error(Actor.INTERRUPT, 0)
		end
		table.insert(points :: { Vector3 }, goal)
	end
	local moving = { points = points, at = 1, speed = speed or self.speed, done = false }
	self.moving = moving
	self.body.gait(moving.speed)
	local ok = pcall(function()
		self:waitFor(function() return moving.done end, 60)
	end)
	if self.moving == moving then
		self.moving = nil
	end
	self.body.gait(0)
	if not ok or moving.failed then
		error(Actor.INTERRUPT, 0)
	end
end

-- An open spot a step from the goal (for when the goal itself is snug
-- against something the path finder keeps clear of).
function Actor.nearGoal(goal: Vector3, hip: number): Vector3?
	local floor = goal - Vector3.new(0, hip, 0)
	for _, r in { 1.5, 2.5 } do
		for i = 0, 7 do
			local angle = i * math.pi / 4
			local p = floor + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			if Actor.clearWay(p, p + Vector3.new(0.01, 0, 0.51)) and Actor.clearWay(p, floor) then
				return p + Vector3.new(0, hip, 0)
			end
		end
	end
	return nil
end

-- Someone else (a working NPC or a player) right in front, in the way?
local players = game:GetService("Players")
function Actor.blockedBy(self: any, position: Vector3, dir: Vector3): boolean
	local function inFront(p: Vector3): boolean
		local off = (p - position) * FLAT
		local ahead = off:Dot(dir)
		return ahead > 0.3 and ahead < 2.2 and (off - dir * ahead).Magnitude < 1.5 and math.abs(p.Y - position.Y) < 4
	end
	for body, other in Living_actors() do
		if other ~= self and not other.seated and body.root and inFront(body.root.Position) then
			return true
		end
	end
	for _, player in players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and inFront(root.Position) then
			return true
		end
	end
	return false
end

-- Called every frame by Living for actors that are walking.
function Actor.step(self: any, dt: number)
	local moving = self.moving
	local root = self.body.root
	if not moving or not root.Parent then
		return
	end
	local position = root.Position
	local target = moving.points[moving.at]
	local flat = (target - position) * FLAT
	local travel = moving.speed * dt
	local look = root.CFrame.LookVector
	while flat.Magnitude <= travel do
		if moving.at >= #moving.points then
			local final = self:standing(Vector3.new(target.X, position.Y, target.Z))
			root.CFrame = CFrame.lookAt(final, final + (look * FLAT).Unit)
			moving.done = true
			return
		end
		moving.at += 1
		target = moving.points[moving.at]
		flat = (target - position) * FLAT
	end
	-- Give way to people in front; after a while, step round them.
	if self:blockedBy(position, flat.Unit) then
		moving.waited = (moving.waited or 0) + dt
		if moving.waited < 1.2 then
			self.body.gait(0)
			moving.paused = true
			return
		end
		-- Step round only where the whole way round is open; else keep waiting,
		-- and in the end give up so the role can pick again.
		local side = flat.Unit:Cross(Vector3.yAxis)
		local floorHere = position - Vector3.new(0, self:hip(), 0)
		local stepped = false
		if not moving.sidestepped then
			for _, s in { 1, -1 } do
				local aside = floorHere + side * s * 1.8
				local past = aside + flat.Unit * 2.2
				if Actor.clearWay(floorHere, aside, 2.0) and Actor.clearWay(aside, past, 2.0) then
					table.insert(moving.points, moving.at, past + Vector3.new(0, self:hip(), 0))
					table.insert(moving.points, moving.at, aside + Vector3.new(0, self:hip(), 0))
					moving.sidestepped = true
					stepped = true
					break
				end
			end
		end
		if stepped then
			moving.waited = 0
		elseif moving.waited > 5 then
			moving.done = true
			moving.failed = true
		end
	elseif moving.paused then
		moving.paused = false
		moving.waited = 0
		self.body.gait(moving.speed)
	end
	local nextPoint = position + flat.Unit * travel
	nextPoint = self:standing(nextPoint)
	local want = flat.Unit
	local turned = (look * FLAT).Unit:Lerp(want, math.clamp(dt * TURN, 0, 1))
	if turned.Magnitude < 0.01 then
		turned = want
	end
	root.CFrame = CFrame.lookAt(nextPoint, nextPoint + turned.Unit)
end

-- Turn on the spot to face a direction or a point.
function Actor.face(self: any, toward: Vector3, isPoint: boolean?)
	local root = self.body.root
	local dir = (if isPoint then toward - root.Position else toward) * FLAT
	if dir.Magnitude < 0.01 then
		return
	end
	local goal = CFrame.lookAt(root.Position, root.Position + dir.Unit)
	local tween = TweenService:Create(root, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { CFrame = goal })
	tween:Play()
	self:wait(0.35)
end

-- Slide into an exact spot (the last half step).
function Actor.settle(self: any, goal: CFrame, seconds: number?)
	local tween = TweenService:Create(self.body.root, TweenInfo.new(seconds or 0.35, Enum.EasingStyle.Sine), { CFrame = goal })
	tween:Play()
	self:wait(seconds or 0.35)
end

-- Where to stand to use a marker: on its floor point, facing its way, stepped
-- up close to whatever is in front (a worktop, a counter) unless snug = false.
function Actor.spotFor(self: any, marker: BasePart, snug: boolean?, gap: number?): CFrame
	local base = Markers.standAt(marker)
	local look = (marker.CFrame.LookVector * FLAT).Unit
	local position = base.Position
	if snug ~= false then
		local waist = position + Vector3.new(0, -0.5, 0) - look * 0.5
		local front = Actor.frontOf(waist, look, 3.5)
		if front then
			local distance = ((front - position) * FLAT):Dot(look)
			position += look * (distance - (gap or SNUG))
		end
	end
	position = self:standing(position)
	return CFrame.lookAt(position, position + look)
end

-- Walk to a marker and line up on it. Returns the CFrame they ended at.
function Actor.goTo(self: any, marker: BasePart, snug: boolean?, gap: number?): CFrame
	local spot = self:spotFor(marker, snug, gap)
	-- Come in from a step back (the body is 2 wide: walking sideways along a
	-- counter at the snug spot would put a shoulder through it), then step in.
	local approach = spot.Position - spot.LookVector * 0.9
	self:walkTo(self:standing(approach))
	self:settle(spot, 0.4)
	return spot
end

---------------------------------------------------------------- sitting

-- Sit on the seat under a marker (Anim = "chair" or "stool"). Chairs are
-- reached from the side, stools from behind.
function Actor.sit(self: any, marker: BasePart)
	local look = (marker.CFrame.LookVector * FLAT).Unit
	local kind = if marker:GetAttribute("Anim") == "stool" then "Stool" else "Chair"
	local top = Actor.floorAt(marker.Position + Vector3.new(0, 0.5, 0), 3, 6) or (marker.Position.Y + 1.6)
	local lift = if kind == "Stool" then 1.3 else 1.5
	local seat = Vector3.new(marker.Position.X, top + lift * self.scale, marker.Position.Z)
	local side = look:Cross(Vector3.yAxis)
	local approach: Vector3
	if marker:GetAttribute("Anim") == "bench" then
		approach = seat + look * 2.4 -- a bench has no back: from the front
	elseif kind == "Stool" then
		approach = seat - look * 2.3
	else
		-- whichever side is clear
		local a, b = seat + side * 2.3, seat - side * 2.3
		local clearA = Nav.clear(Vector3.new(a.X, top + 0.5, a.Z), Vector3.new(a.X, top + 0.5, a.Z) + look * 0.1, false)
		approach = if clearA then a else b
	end
	approach = self:standing(approach)
	self:walkTo(approach)
	self:settle(CFrame.lookAt(approach, approach + look), 0.3)
	local seated = CFrame.lookAt(seat, seat + look)
	if marker:GetAttribute("Anim") == "bench" then
		-- back up onto it rather than slide in from the side
		self.seated = { marker = marker, kind = kind, approach = approach, cf = seated }
		TweenService:Create(self.body.root, TweenInfo.new(0.7, Enum.EasingStyle.Sine), { CFrame = seated }):Play()
		self:play("LChairDown")
		self.body.root.CFrame = seated
		self:setClip("LSitChair")
		return
	end
	self.seated = { marker = marker, kind = kind, approach = approach, cf = seated }
	TweenService:Create(self.body.root, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { CFrame = seated }):Play()
	self:play("L" .. kind .. "Down")
	self.body.root.CFrame = seated
	self:setClip("LSit" .. kind)
end

function Actor.standUp(self: any)
	local seated = self.seated
	if not seated then
		return
	end
	local root = self.body.root
	local look = root.CFrame.LookVector * FLAT
	local goal = CFrame.lookAt(seated.approach, seated.approach + look)
	if seated.kind == "Chair" and seated.marker:GetAttribute("Anim") ~= "bench" then
		-- push back from the table before getting up
		local back = root.CFrame - look.Unit * 0.5
		TweenService:Create(root, TweenInfo.new(0.25, Enum.EasingStyle.Sine), { CFrame = back }):Play()
		task.wait(0.25)
	end
	TweenService:Create(root, TweenInfo.new(0.65, Enum.EasingStyle.Sine), { CFrame = goal }):Play()
	self.seated = nil
	self:play("L" .. seated.kind .. "Up")
	root.CFrame = goal
	self:setClip(nil)
end

-- Already sitting there (they were there when the player arrived).
function Actor.sitNow(self: any, marker: BasePart)
	local look = (marker.CFrame.LookVector * FLAT).Unit
	local kind = if marker:GetAttribute("Anim") == "stool" then "Stool" else "Chair"
	local top = Actor.floorAt(marker.Position + Vector3.new(0, 0.5, 0), 3, 6) or (marker.Position.Y + 1.6)
	local lift = if kind == "Stool" then 1.3 else 1.5
	local seat = Vector3.new(marker.Position.X, top + lift * self.scale, marker.Position.Z)
	local side = look:Cross(Vector3.yAxis)
	local approach = self:standing(if marker:GetAttribute("Anim") == "bench" then seat + look * 2.4 elseif kind == "Stool" then seat - look * 2.3 else seat + side * 2.3)
	local seated = CFrame.lookAt(seat, seat + look)
	self.seated = { marker = marker, kind = kind, approach = approach, cf = seated }
	self.body.root.CFrame = seated
	self:setClip("LSit" .. kind)
end

-- After an interruption: off the seat without a clip (they were hit, or ran).
function Actor.leaveSeat(self: any)
	local seated = self.seated
	if seated and self.body.root.Parent then
		self.body.root.CFrame = CFrame.lookAt(seated.approach, seated.approach + seated.cf.LookVector)
	end
	self.seated = nil
end

---------------------------------------------------------------- tidy up

-- What's left when they stop being run (interrupted, finished, gone).
-- The name tag says what they're doing here (Cook, Coach...), not their day job.
local TITLES = {
	cook = "Cook", server = "Server", dishwasher = "Dishwasher",
	cashier = "Cashier", stocker = "Stocker",
	coach = "Coach", boxer = "Boxer", cleaner = "Cleaner",
}
function Actor.tag(self: any, on: boolean)
	local title = TITLES[self.role]
	if not title then
		return
	end
	for _, label in self.body.model:GetDescendants() do
		if label:IsA("TextLabel") and label:FindFirstAncestorOfClass("BillboardGui") then
			if on then
				label:SetAttribute("DayText", label:GetAttribute("DayText") or label.Text)
				label.Text = `{self.body.citizen.name}, {title}`
			elseif label:GetAttribute("DayText") then
				label.Text = label:GetAttribute("DayText")
				label:SetAttribute("DayText", nil)
			end
		end
	end
end

function Actor.cleanup(self: any, keepSeat: boolean?)
	if self.body.model.Parent then
		self.body.model:SetAttribute("Rope", nil)
	end
	self.moving = nil
	local body = self.body
	if body.model.Parent then
		body.gait(0)
		if not keepSeat then
			self:setClip(nil)
		end
		self:arms(nil)
	end
	self:dropAll()
	if not keepSeat then
		self:leaveSeat()
		self:releaseAll()
	end
end

return Actor
