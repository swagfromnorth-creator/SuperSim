-- Studio tool: stands a citizen somewhere, frozen at a moment of a Living clip,
-- with props in hand, so clips can be checked against the real furniture.
local Pose = {}
local function folder()
	local f = workspace:FindFirstChild("LivingPreview")
	if not f then f = Instance.new("Folder") f.Name = "LivingPreview" f.Parent = workspace end
	return f
end
function Pose.clear() local f = workspace:FindFirstChild("LivingPreview") if f then f:Destroy() end end
-- root: where the HumanoidRootPart goes.
function Pose.rig(look: string, root: CFrame)
	local model = game.ServerStorage.CitizenLooks[look]:Clone()
	for _, p in model:GetDescendants() do if p:IsA("BasePart") then p.Anchored = false end if p:IsA("LuaSourceContainer") then p:Destroy() end end
	model.PrimaryPart = model.HumanoidRootPart
	model.HumanoidRootPart.Anchored = true
	model:PivotTo(root)
	model.Parent = folder()
	return model
end
function Pose.apply(model: Model, clip: string, t: number)
	local seq = game.ServerStorage.Animations[clip]
	local best, bestT = nil, math.huge
	for _, k in seq:GetKeyframes() do if math.abs(k.Time - t) < bestT then best, bestT = k, math.abs(k.Time - t) end end
	local motors = {}
	for _, m in model:GetDescendants() do if m:IsA("Motor6D") and m.Part1 then motors[m.Part1.Name] = m end end
	for _, p in best:GetDescendants() do
		if p:IsA("Pose") and motors[p.Name] and p.Weight > 0 then local mo = motors[p.Name] if not mo:GetAttribute('C0') then mo:SetAttribute('C0', mo.C0) end mo.C0 = (mo:GetAttribute('C0') :: CFrame) * p.CFrame end
	end
end
function Pose.hold(model: Model, prop: string, arm: string?)
	local Holds = require(game.ServerScriptService.Server.Living.Holds:Clone())
	local info = Holds[prop]
	local copy = game.ServerStorage.Props[prop]:Clone()
	local handle = copy.PrimaryPart
	local grip = handle:FindFirstChild("Grip")
	for _, p in copy:GetDescendants() do if p:IsA("BasePart") then p.Anchored = false p.CanCollide = false p.Massless = true end end
	local part = model[arm or info.arm]
	local weld = Instance.new("Weld")
	weld.Part0 = part weld.Part1 = handle
	weld.C0 = info.at
	weld.C1 = CFrame.new(grip and grip.Position or Vector3.zero)
	weld.Parent = handle
	copy.Parent = model
	return copy
end
return Pose
