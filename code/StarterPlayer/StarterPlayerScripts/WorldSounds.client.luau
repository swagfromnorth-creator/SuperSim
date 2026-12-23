--!strict
-- Sounds of the place itself: doors, the shop's bell, tills, and feet. It only
-- watches; the recordings are in ReplicatedStorage.Sounds.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sounds = require(ReplicatedStorage:WaitForChild("Sounds"))
local player = Players.LocalPlayer

local function each(tag: string, run: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(run)
	for _, item in CollectionService:GetTagged(tag) do
		run(item)
	end
end

---------------------------------------------------------------- doors and tills
each("Door", function(item)
	local door = item :: BasePart
	door:GetAttributeChangedSignal("Open"):Connect(function()
		local at = door.Position
		if door:GetAttribute("Open") then
			Sounds.play("DoorOpen", at)
			if door.Parent and door.Parent.Name == "Shop" then
				Sounds.play("StoreBell", at + Vector3.new(0, 4, 0), { delay = 0.15 })
			end
		else
			Sounds.play("DoorShut", at, { delay = 0.2 })
		end
	end)
end)
each("CashRegister", function(item)
	local till = item :: Model
	till:GetAttributeChangedSignal("Open"):Connect(function()
		if till:GetAttribute("Open") then
			Sounds.play("Till", till:GetPivot().Position)
		end
	end)
end)

---------------------------------------------------------------- footsteps
-- A foot comes down each time the legs swing back the other way, so steps match
-- whatever walk or run is playing. Nobody steps in the air or on the floor.
local HEAR = 40 -- studs, for other people
local SWING, TURN = 0.35, 0.1 -- radians: how big a stride, how far back counts
type Walker = { hip: Motor6D, root: BasePart, far: number, way: number, from: number, last: Vector3, speed: number }
local walkers: { [Model]: Walker } = setmetatable({}, { __mode = "k" }) :: any

local function step(model: Model, dt: number, mine: boolean)
	local walker = walkers[model]
	if not walker or not walker.hip.Parent then
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local torso = model:FindFirstChild("Torso")
		local hip = torso and torso:FindFirstChild("Right Hip")
		if not root or not hip or not hip:IsA("Motor6D") then
			return
		end
		walker = { hip = hip, root = root, far = 0, way = 0, from = 0, last = root.Position, speed = 0 }
		walkers[model] = walker
	end
	local now = walker.root.Position
	local moved = ((now - walker.last) * Vector3.new(1, 0, 1)).Magnitude / math.max(dt, 1e-3)
	walker.last = now
	walker.speed += (math.min(moved, 60) - walker.speed) * 0.2
	local _, _, angle = walker.hip.Transform:ToEulerAnglesXYZ()
	if walker.way == 0 then
		walker.way, walker.far, walker.from = 1, angle, angle
	end
	if (angle - walker.far) * walker.way > 0 then
		walker.far = angle -- still swinging out
		return
	elseif math.abs(angle - walker.far) < TURN then
		return
	end
	local stride = math.abs(walker.far - walker.from)
	walker.from, walker.far, walker.way = walker.far, angle, -walker.way
	if stride < SWING or walker.speed < 3 or model:GetAttribute("Flying") or model:GetAttribute("Ragdolled") then
		return
	end
	if mine then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.FloorMaterial == Enum.Material.Air then
			return
		end
	end
	local run = walker.speed > 18
	Sounds.play("Step", walker.root, { volume = (if mine then 1 else 0.7) * (if run then 1.35 else 0.85), pitch = if run then 1.08 else 1 })
end

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root then
		return
	end
	step(character, dt, true)
	for _, item in CollectionService:GetTagged("Citizen") do
		local other = (item :: Model).PrimaryPart
		if other and (other.Position - root.Position).Magnitude < HEAR then
			step(item :: Model, dt, false)
		end
	end
end)

-- Ours replace Roblox's own footsteps.
local function quiet(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local running = root and root:WaitForChild("Running", 10)
	if running and running:IsA("Sound") then
		running.Volume = 0
		running:GetPropertyChangedSignal("Volume"):Connect(function()
			if running.Volume > 0 then
				running.Volume = 0
			end
		end)
	end
end
player.CharacterAdded:Connect(quiet)
if player.Character then
	task.spawn(quiet, player.Character)
end
