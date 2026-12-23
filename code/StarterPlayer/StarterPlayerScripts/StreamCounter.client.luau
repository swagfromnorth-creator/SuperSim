--!strict
-- Studio only: shows how much of the city this player has loaded.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local gui = Instance.new("ScreenGui")
gui.Name = "StreamCounter"
gui.ResetOnSpawn = false
local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(1, 0)
label.Position = UDim2.new(1, -12, 0, 12)
label.Size = UDim2.fromOffset(210, 32)
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.BackgroundTransparency = 0.4
label.TextColor3 = Color3.new(1, 1, 1)
label.TextSize = 16
label.Font = Enum.Font.GothamMedium
label.Parent = gui
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

while true do
	label.Text = `City lots loaded: {#CollectionService:GetTagged("CityLot")} / 64`
	task.wait(0.5)
end
