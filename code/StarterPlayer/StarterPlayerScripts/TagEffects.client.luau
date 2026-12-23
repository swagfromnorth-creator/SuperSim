--!strict
-- While a combat tag says you can't act (ReplicatedStorage.Combat.Tags), your
-- fighting, flying and walk-up buttons do nothing. Moving the stick, the camera
-- and the menus still work. One place, so no move has to be told about tags.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local Tags = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Tags"))

local BLOCKED = Controls.inputs("Punch", "Heavy", "Block", "Grab", "Kick", "Dodge", "Run", "Focus",
	"Fly", "Rise", "Descend", "Boost", "Interact", "Compliment", "Insult", "Pockets")
local PRIORITY = 4500 -- over every game button, under the main menu

local blocked = false
RunService.Heartbeat:Connect(function()
	local want = not Tags.can(Players.LocalPlayer.Character)
	if want == blocked then
		return
	end
	blocked = want
	if want then
		ContextActionService:BindActionAtPriority("TagBlock", function()
			return Enum.ContextActionResult.Sink
		end, false, PRIORITY, table.unpack(BLOCKED))
	else
		ContextActionService:UnbindAction("TagBlock")
	end
end)
