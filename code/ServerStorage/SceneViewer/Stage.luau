-- Puts a scene's people in the world (edit mode, nothing is running) and poses
-- them at any moment. The folder is never saved with the place.
local ServerStorage = game:GetService("ServerStorage")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Data = require(script.Parent.Data)
local Sim = require(script.Parent.Sim)
local animations = ServerStorage:WaitForChild("Animations")
local Holds = require(game:GetService("ServerScriptService").Server.Living.Holds:Clone())

local NAME = "SceneViewerStage"
local SKY = CFrame.new(0, 1500, 0)
local Stage = {}
Stage.__index = Stage

local ids = {}
local function animationFor(name)
	local animation = Instance.new("Animation")
	if name == "Idle" then animation.AnimationId = Data.IDLE
	elseif name == "Walk" then animation.AnimationId = Data.WALK
	else
		local seq = animations[name]
		local known = ids[name]
		if not known or known.seq ~= seq then
			known = { seq = seq, id = KeyframeSequenceProvider:RegisterKeyframeSequence(seq) }
			ids[name] = known
		end
		animation.AnimationId = known.id
	end
	return animation
end

function Stage.looks()
	local list = {}
	for _, folder in { ServerStorage:FindFirstChild("StoryCast"), ServerStorage:FindFirstChild("CitizenLooks") } do
		local group = {}
		for _, m in folder:GetChildren() do
			local h = m:FindFirstChildOfClass("Humanoid")
			if h and h.RigType == Enum.HumanoidRigType.R6 and m:FindFirstChild("Torso") and m:FindFirstChild("HumanoidRootPart") then table.insert(group, m.Name) end
		end
		table.sort(group, function(a, b)
			local x, y = tonumber(a:match("%d+$")), tonumber(b:match("%d+$"))
			if x and y and x ~= y then return x < y end
			return a < b
		end)
		table.move(group, 1, #group, #list + 1, list)
	end
	return list
end

function Stage.new()
	Stage.sweep()
	local folder = Instance.new("Folder")
	folder.Name = NAME
	folder.Archivable = false
	folder.Parent = workspace
	return setmetatable({ folder = folder, base = SKY, sky = true, rigs = {}, furnitureOn = true }, Stage)
end
function Stage.sweep()
	local old = workspace:FindFirstChild(NAME)
	if old then old:Destroy() end
end

local function block(parent, size, cf, color, material)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.Locked = true, false, false, true
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

---------------------------------------------------------------- furniture (floor at y = 0, person at the origin facing -Z)
local WOOD, DARK, CLOTH = Color3.fromRGB(150, 105, 70), Color3.fromRGB(70, 72, 80), Color3.fromRGB(120, 50, 50)
local BUILD = {
	Chair = function(b) b(Vector3.new(2.2, 0.3, 2), CFrame.new(0, 1.97, 0.1), CLOTH) b(Vector3.new(2.2, 2.4, 0.3), CFrame.new(0, 3.2, 1.2), CLOTH) b(Vector3.new(1.6, 1.8, 1.4), CFrame.new(0, 0.9, 0.2), DARK) end,
	Stool = function(b) b(Vector3.new(1.8, 0.3, 1.8), CFrame.new(0, 1.85, 0), CLOTH) b(Vector3.new(0.4, 1.7, 0.4), CFrame.new(0, 0.85, 0), DARK) end,
	Table = function(b) b(Vector3.new(4, 0.25, 3), CFrame.new(0, 2.95, -3), WOOD) b(Vector3.new(0.5, 2.8, 0.5), CFrame.new(0, 1.4, -3), DARK) end,
	Bar = function(b) b(Vector3.new(4, 0.25, 2.2), CFrame.new(0, 2.9, -2.2), WOOD) b(Vector3.new(4, 2.8, 1), CFrame.new(0, 1.4, -2.6), DARK) end,
	Counter = function(b) b(Vector3.new(5, 0.25, 2.2), CFrame.new(0, 2.5, -1.9), WOOD) b(Vector3.new(4.9, 2.4, 2), CFrame.new(0, 1.2, -1.95), DARK) end,
	Wall = function(b) b(Vector3.new(7, 8, 0.6), CFrame.new(0, 4, 1.0), Color3.fromRGB(150, 90, 75), Enum.Material.Brick) end,
	PunchBag = function(b) b(Vector3.new(1.7, 4, 1.7), CFrame.new(0, 3.6, -2.9), CLOTH) b(Vector3.new(0.15, 4, 0.15), CFrame.new(0, 7.6, -2.9), DARK) end,
	Bed = function(b) b(Vector3.new(4, 1.6, 8), CFrame.new(0, 0.8, 0), WOOD) b(Vector3.new(3.8, 0.4, 7.6), CFrame.new(0, 1.8, 0), Color3.fromRGB(215, 220, 230)) end,
}
-- How high the root sits: seat top + the lift the game uses (Actor.sit)
local SEAT = { Chair = 2.12, Stool = 2.0, Bed = 2.0 }
local LIFT = { Chair = 1.5, Stool = 1.3, Bed = 0.6 }

function Stage:floorAt(x, z)
	if self.sky then return self.base.Y end
	local from = (self.base * CFrame.new(x, 0, z)).Position + Vector3.new(0, 3, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -30, 0), self.params)
	return hit and hit.Position.Y or self.base.Y
end
function Stage:height(rig, seat, x, z)
	local floor = self:floorAt(x, z)
	if seat == "Air" then return floor + 7 end
	if seat then return floor + (if self.furnitureOn or self.sky then SEAT[seat] else 0) + LIFT[seat] * rig.scale end
	return floor + 3 * rig.scale
end

---------------------------------------------------------------- props
local function newProp(name)
	if name == "Barbell" then
		local model = Instance.new("Model")
		local bar = block(model, Vector3.new(7, 0.2, 0.2), CFrame.new(), Color3.fromRGB(180, 180, 185))
		model.PrimaryPart = bar
		for _, x in { -3, 3 } do
			local plate = block(model, Vector3.new(0.4, 2, 2), CFrame.new(x, 0, 0), DARK)
			local w = Instance.new("WeldConstraint") w.Part0 = bar w.Part1 = plate w.Parent = plate
		end
		return model, { arm = "Right Arm", at = CFrame.new(-1.5, -1, 0) }
	end
	local source = ServerStorage.Props:FindFirstChild(name)
	return source and source:Clone(), Holds[name]
end
local function hold(rig, key)
	local name, arm = key:match("^([^:]+):?(.*)$")
	local prop, info = newProp(name)
	if not prop or not info then return end
	local handle = prop.PrimaryPart
	for _, p in prop:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true end
	end
	local grip = handle:FindFirstChild("Grip")
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = rig.model[arm ~= "" and arm or info.arm], handle
	weld.C0, weld.C1 = info.at, CFrame.new(grip and grip.Position or Vector3.zero)
	weld.Parent = handle
	return prop
end

---------------------------------------------------------------- people
local function newRig(self, person, index)
	local source = (ServerStorage:FindFirstChild("StoryCast") and ServerStorage.StoryCast:FindFirstChild(person.look)) or ServerStorage.CitizenLooks:FindFirstChild(person.look) or ServerStorage.CitizenLooks["npc:1"]
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored, d.CanCollide = false, false end
	end
	model.Name = "Person " .. index
	local root = model.HumanoidRootPart
	root.Anchored = true
	model.PrimaryPart = root
	model.WorldPivot = root.CFrame
	root.PivotOffset = CFrame.identity
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	model.Parent = self.folder
	return { model = model, root = root, animator = animator, look = person.look, scale = model:GetScale(), tracks = {}, props = {}, shown = {} }
end
local function track(rig, name)
	local seq = animations:FindFirstChild(name)
	local t = rig.tracks[name]
	if t and t.seq == seq then return t.track end
	if t then t.track:Stop(0) end
	local made = rig.animator:LoadAnimation(animationFor(name))
	made.Looped = true -- so the last frame holds; the time is always set by hand
	rig.tracks[name] = { track = made, seq = seq }
	return made
end

function Stage:load(scene)
	self.scene = scene
	self:refresh(true)
end
-- Something in the scene changed: work it out again, rebuild only what differs.
function Stage:refresh(fresh)
	local scene = self.scene
	self.plan = Sim.compile(scene)
	for i, person in scene.people do
		local rig = self.rigs[i]
		if not rig or rig.look ~= person.look or not rig.model.Parent then
			if rig then rig.model:Destroy() end
			self.rigs[i] = newRig(self, person, i)
		end
		self.rigs[i].last = nil
	end
	for i = #self.rigs, #scene.people + 1, -1 do
		self.rigs[i].model:Destroy()
		self.rigs[i] = nil
	end
	self:decorate()
end
function Stage:decorate()
	if self.decor then self.decor:Destroy() end
	local decor = Instance.new("Folder")
	decor.Name = "Set"
	decor.Parent = self.folder
	self.decor = decor
	local reach = 8
	for _, st in self.plan.people do
		for _, seg in st.segs do reach = math.max(reach, math.abs(seg.p1.X) + 5, math.abs(seg.p1.Z) + 5) end
	end
	self.reach = reach
	if self.sky then
		block(decor, Vector3.new(reach * 2, 1, reach * 2), self.base * CFrame.new(0, -0.5, 0), Color3.fromRGB(128, 134, 140))
		for k = -math.floor(reach / 4), math.floor(reach / 4) do -- a line every 4 studs, so slides and distances show
			block(decor, Vector3.new(0.06, 0.02, reach * 2), self.base * CFrame.new(k * 4, 0, 0), Color3.fromRGB(105, 110, 116))
			block(decor, Vector3.new(reach * 2, 0.02, 0.06), self.base * CFrame.new(0, 0, k * 4), Color3.fromRGB(105, 110, 116))
		end
	end
	if self.sky or self.furnitureOn then
		local placed = {}
		for _, st in self.plan.people do
			for kind, at in st.furniture do
				local middle = at * CFrame.new(0, 0, (kind == "Table" and -3) or 0).Position
				local shared = false
				for _, other in placed do if kind == "Table" and other.kind == kind and (other.middle - middle).Magnitude < 2.5 then shared = true end end
				if not shared then
					table.insert(placed, { kind = kind, middle = middle })
					local origin = self.base * at
					origin += Vector3.new(0, self:floorAt(at.X, at.Z) - origin.Y, 0)
					BUILD[kind](function(size, cf, color, material) block(decor, size, origin * cf, color, material) end)
				end
			end
		end
	end
end

-- Somebody moved a person with Studio's own Move / Rotate tools: keep it.
function Stage:moved()
	local changed = nil
	for i, rig in self.rigs do
		local last = rig.last
		if last and rig.root.Parent then
			local now = rig.root.CFrame
			local off = now.Position - last.Position
			local _, y0 = last:ToOrientation()
			local _, y1 = now:ToOrientation()
			local turn = (y1 - y0 + math.pi) % (2 * math.pi) - math.pi
			if Vector3.new(off.X, 0, off.Z).Magnitude > 0.03 or math.abs(turn) > 0.02 then
				local person = self.scene.people[i]
				local flat = self.base:VectorToObjectSpace(off)
				person.x = math.round((person.x + flat.X) * 100) / 100
				person.z = math.round((person.z + flat.Z) * 100) / 100
				person.face = math.round((person.face + math.deg(turn)) % 360)
				changed = i
			end
		end
	end
	return changed
end

function Stage:pose(t)
	for i, rig in self.rigs do
		local st = self.plan.people[i]
		if not st or not rig.root.Parent then continue end
		local pos, face, s0, s1, u, clips = Sim.at(st, t)
		local y = self:height(rig, s0, pos.X, pos.Z)
		if s0 ~= s1 then y += (self:height(rig, s1, pos.X, pos.Z) - y) * u end
		local at = self.base * CFrame.new(pos.X, 0, pos.Z) * CFrame.Angles(0, face, 0)
		at += Vector3.new(0, y - at.Y, 0)
		if rig.last ~= at then
			rig.root.CFrame = at
			rig.last = rig.root.CFrame
		end
		-- props: what the clip needs, plus what they always hold
		local main = clips[1][1]
		local person = self.scene.people[i]
		local wanted = {}
		for _, key in Data.props[main] or {} do wanted[key] = true end
		local arms
		if next(wanted) == nil then
			for _, key in person.props or {} do
				wanted[key] = true
				if main == "Idle" or main == "Walk" then arms = Data.carry[key] or arms end
			end
		end
		for key in wanted do
			if rig.props[key] == nil then rig.props[key] = hold(rig, key) or false end
		end
		for key, prop in rig.props do
			if prop then
				local parent = if wanted[key] then rig.model else nil
				if prop.Parent ~= parent then prop.Parent = parent end
			end
		end
		-- clips
		local want = {}
		for _, c in clips do want[c[1]] = { c[2], c[3], Enum.AnimationPriority.Action } end
		if not Data.clip(main).whole and not want.Idle then want.Idle = { t % 1, 1, Enum.AnimationPriority.Idle } end
		if arms and not want[arms] then want[arms] = { t % Data.clip(arms).length, 1, Enum.AnimationPriority.Action4 } end
		for name, tr in rig.tracks do
			if not want[name] and tr.track.IsPlaying then tr.track:Stop(0) end
		end
		for name, w in want do
			local tr = track(rig, name)
			tr.Priority = w[3]
			local weight = math.max(w[2], 0.001)
			if not tr.IsPlaying then tr:Play(0, weight, 0) else tr:AdjustWeight(weight, 0) end
			local length = if tr.Length > 0 then tr.Length else 1
			local time = w[1]
			if name == "Idle" or name == "Walk" then time = (t * (name == "Walk" and 7 / 14.5 or 1)) % length end
			tr.TimePosition = math.clamp(time, 0, math.max(length - 0.002, 0))
		end
		rig.animator:StepAnimations(0)
	end
end

function Stage:place(cf) -- nil = back to the empty stage in the sky
	self.sky = cf == nil
	self.base = cf or SKY
	self.params = RaycastParams.new()
	self.params.FilterType = Enum.RaycastFilterType.Exclude
	self.params.FilterDescendantsInstances = { self.folder }
	for _, rig in self.rigs do rig.last = nil end
	if self.plan then self:decorate() end
end
function Stage:frame()
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, st in self.plan.people do
		for _, seg in st.segs do low, high = low:Min(seg.p1), high:Max(seg.p1) end
	end
	local middle = self.base * ((low + high) / 2) + Vector3.new(0, 2.6, 0)
	local size = math.max((high - low).Magnitude, 4) + 5
	local cam = workspace.CurrentCamera
	local aspect = cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
	local far = size / 2 / math.tan(math.rad(cam.FieldOfView / 2)) / math.clamp(aspect, 0.6, 1.6) + 5
	local wide = (high.X - low.X) > (high.Z - low.Z)
	local from = self.base:VectorToWorldSpace((if wide then Vector3.new(0.25, 0.32, 1) else Vector3.new(1, 0.28, 0.35)).Unit)
	cam.CameraType = Enum.CameraType.Fixed
	cam.CFrame = CFrame.lookAt(middle + from * far, middle)
	cam.Focus = CFrame.new(middle)
end
function Stage:destroy() self.folder:Destroy() end
return Stage
