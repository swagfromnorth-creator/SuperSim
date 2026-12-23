--!strict
-- Breaks the wall a flyer is about to go through, with workspace.demolishion.
-- Live in the published game, like flight itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")


local Flight = require(ReplicatedStorage:WaitForChild("Flight"))
local smash = require(script.Parent:WaitForChild("Server"):WaitForChild("Smash")) :: any

local REACH = 45 -- studs: a wall further than this from the flyer is refused

local event = Instance.new("RemoteEvent")
event.Name = "FlightSmash"
event.Parent = ReplicatedStorage

local last: { [Player]: number } = {}

event.OnServerEvent:Connect(function(player, position: unknown, way: unknown)
	if typeof(position) ~= "Vector3" or typeof(way) ~= "Vector3" or way.Magnitude < 0.5 then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root or not ((position - root.Position).Magnitude <= REACH) then
		return
	end
	local now = os.clock()
	if now - (last[player] or 0) < 0.08 then
		return
	end
	last[player] = now

	smash(position, way, Flight.SMASH_RADIUS, { character })
end)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	last[player] = nil
end)
