-- DEV TEST ONLY: lets players test workspace.demolishion with the Demolisher tool.
-- Delete this script, ReplicatedStorage.DevDemolish and StarterPack.Demolisher to remove it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local demolishion = require(workspace:WaitForChild("demolishion"))
local event = ReplicatedStorage:WaitForChild("DevDemolish")

local VOXEL = 2

local function blast(position: Vector3, size: number)
	local hitbox = Instance.new("Part")
	hitbox.Shape = Enum.PartType.Ball
	hitbox.Size = Vector3.one * size
	hitbox.Anchored, hitbox.CanCollide, hitbox.CanQuery, hitbox.CanTouch = true, false, false, false
	hitbox.Transparency = 1
	hitbox.CFrame = CFrame.new(position)
	hitbox.Parent = workspace
	local ok, err = pcall(demolishion.Destroy, hitbox, VOXEL)
	hitbox:Destroy()
	if not ok then warn("[DevDemolish]", err) end
end

local ramming: { [Player]: boolean } = {}

event.OnServerEvent:Connect(function(player, kind, a, b)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	if kind == "blast" and typeof(a) == "Vector3" and typeof(b) == "number" then
		if (a - root.Position).Magnitude > 600 then return end
		blast(a, math.clamp(b, 4, 30))
	elseif kind == "ram" and not ramming[player] then
		-- Smash through whatever the body runs into for a short time.
		ramming[player] = true
		local stop = os.clock() + 1.2
		while os.clock() < stop and root.Parent do
			local ahead = root.AssemblyLinearVelocity
			local lead = if ahead.Magnitude > 1 then ahead.Unit * 4 else Vector3.zero
			blast(root.Position + lead, 9)
			task.wait(0.05)
		end
		ramming[player] = nil
	end
end)
