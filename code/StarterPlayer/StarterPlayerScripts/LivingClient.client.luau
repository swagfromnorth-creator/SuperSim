--!strict
-- Plays the Living City clips (jobs, meals, chores) on citizens. Owned by the
-- NPC / Living City work (Server.Living); CitizenMoves is left alone.
--   "Clip"  = "LGrill:12"     one full-body clip; the number changes to restart it
--   "Arms"  = "LCarryTray"    arms only, over the walk (carrying something)
-- Both play at Action2, above everyday loops, and stop when the citizen ragdolls.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MoveTracks = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("MoveTracks"))
local animations = ReplicatedStorage:WaitForChild("Animations")

local FADE = 0.25
local RunService = game:GetService("RunService")

-- "Rope" = true: a skipping rope from hand to hand, turning in time with the
-- LJumpRope clip (one turn per 0.5 s, under the feet at the top of each hop).
local ROPE_POINTS = 13
local ropeFolder = Instance.new("Folder")
ropeFolder.Name = "LivingRopes"
ropeFolder.Parent = workspace

local function makeRope(model: Model, clipTrack: () -> AnimationTrack?): () -> ()
	local parts = {}
	for i = 1, ROPE_POINTS - 1 do
		local p = Instance.new("Part")
		p.Name = "Rope"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(30, 30, 34)
		p.Size = Vector3.new(0.07, 0.07, 1)
		p.Parent = ropeFolder
		parts[i] = p
	end
	local connection = RunService.RenderStepped:Connect(function()
		local right = model:FindFirstChild("Right Arm") :: BasePart?
		local left = model:FindFirstChild("Left Arm") :: BasePart?
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local track = clipTrack()
		if not right or not left or not root or not track or not track.IsPlaying then
			for _, p in parts do
				p.Transparency = 1
			end
			return
		end
		local a = (right.CFrame * CFrame.new(0, -1.05, 0)).Position
		local b = (left.CFrame * CFrame.new(0, -1.05, 0)).Position
		local up = Vector3.yAxis
		local forward = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		local floorY = root.Position.Y - 3.05
		local theta = math.pi * 2 * (track.TimePosition / 0.5)
		local c, sn = math.cos(theta), math.sin(theta)
		local mid = (a + b) / 2
		local vertical = if c > 0 then 3.7 else math.max(mid.Y - floorY - 0.04, 0.5)
		local swing = up * c * vertical + forward * sn * 1.7
		local last: Vector3? = nil
		for i = 0, ROPE_POINTS - 1 do
			local u = i / (ROPE_POINTS - 1)
			local point = a:Lerp(b, u) + swing * math.sin(math.pi * u) ^ 0.7
			if last then
				local part = parts[i]
				local length = (point - last).Magnitude
				part.Size = Vector3.new(0.07, 0.07, length + 0.04)
				part.CFrame = CFrame.lookAt((point + last) / 2, point)
				part.Transparency = 0
			end
			last = point
		end
	end)
	return function()
		connection:Disconnect()
		for _, p in parts do
			p:Destroy()
		end
	end
end

local function watch(instance: Instance)
	local model = instance :: Model
	local playing: { [string]: AnimationTrack? } = {}
	local function set(slot: string, wanted: string?)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local old = playing[slot]
		if old then
			old:Stop(FADE)
			playing[slot] = nil
		end
		if not wanted or wanted == "" or model:GetAttribute("Ragdolled") then
			return
		end
		local sequence = animations:FindFirstChild(wanted)
		local track = MoveTracks.get(humanoid, wanted)
		if not track or not sequence then
			return
		end
		track.Priority = Enum.AnimationPriority.Action2
		track.Looped = (sequence :: KeyframeSequence).Loop
		if track.IsPlaying then
			track:Stop(0)
		end
		track:Play(FADE)
		playing[slot] = track
	end
	local function clip()
		local value = model:GetAttribute("Clip")
		local name = if type(value) == "string" then string.match(value, "^([^:]+)") else nil
		set("clip", name)
	end
	local function arms()
		local value = model:GetAttribute("Arms")
		set("arms", if type(value) == "string" then value else nil)
	end
	local stopRope: (() -> ())? = nil
	local function rope()
		local wanted = model:GetAttribute("Rope") == true and model.Parent ~= nil
		if wanted and not stopRope then
			stopRope = makeRope(model, function()
				return playing.clip
			end)
		elseif not wanted and stopRope then
			stopRope()
			stopRope = nil
		end
	end
	model:GetAttributeChangedSignal("Rope"):Connect(rope)
	model.AncestryChanged:Connect(rope)
	task.defer(rope)
	model:GetAttributeChangedSignal("Clip"):Connect(clip)
	model:GetAttributeChangedSignal("Arms"):Connect(arms)
	model:GetAttributeChangedSignal("Ragdolled"):Connect(function()
		clip()
		arms()
	end)
	task.defer(clip)
	task.defer(arms)
end

CollectionService:GetInstanceAddedSignal("Citizen"):Connect(watch)
for _, model in CollectionService:GetTagged("Citizen") do
	watch(model)
end
