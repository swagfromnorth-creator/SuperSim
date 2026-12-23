-- DEV TEST ONLY. Click to blast a hole where you point. R changes the blast size.
-- X launches you forward and smashes through what you hit, like flying into a building.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local tool = script.Parent
local event = ReplicatedStorage:WaitForChild("DevDemolish")
local player = Players.LocalPlayer
local mouse = player:GetMouse()
local sizes = { 6, 10, 16, 24 }
local pick = 2
local equipped = false

local function hint()
	tool.ToolTip = `Blast size {sizes[pick]} (R). Click: blast. X: ram`
	print(`[Demolisher] blast size {sizes[pick]}`)
end

tool.Equipped:Connect(function() equipped = true hint() end)
tool.Unequipped:Connect(function() equipped = false end)

tool.Activated:Connect(function()
	if mouse.Target then
		event:FireServer("blast", mouse.Hit.Position, sizes[pick])
	end
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if typing or not equipped then return end
	if input.KeyCode == Enum.KeyCode.R then
		pick = pick % #sizes + 1
		hint()
	elseif input.KeyCode == Enum.KeyCode.X then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local look = workspace.CurrentCamera.CFrame.LookVector
		event:FireServer("ram")
		local stop = os.clock() + 1
		while os.clock() < stop and root.Parent do
			root.AssemblyLinearVelocity = look * 140
			task.wait()
		end
	end
end)
