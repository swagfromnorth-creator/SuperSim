--!strict
-- Keeps every player's everyday pose going: holding a bar, running on a
-- treadmill, carrying a box, sleeping. The server sets "Pose" on characters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MoveTracks = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("MoveTracks"))
local life = ReplicatedStorage:WaitForChild("Life")
local showRep = require(life:WaitForChild("Reps")) :: any

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or not humanoid:WaitForChild("Animator", 10) then
		return
	end
	local playing: AnimationTrack? = nil
	local function update()
		if playing then
			playing:Stop(0.2)
			playing = nil
		end
		local pose = character:GetAttribute("Pose")
		local track = if type(pose) == "string" then MoveTracks.get(humanoid, pose) else nil
		if track then
			track.Looped = true
			track:Play(if pose == "Sleep" then 0 else 0.2)
			playing = track
		end
	end
	character:GetAttributeChangedSignal("Pose"):Connect(update)
	update()
end

local function join(player: Player)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end
Players.PlayerAdded:Connect(join)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end

life:WaitForChild("Train").OnClientEvent:Connect(function(what, stat, quality, character, machine)
	if what == "Rep" and character then
		showRep(character, stat, quality, machine)
	end
end)
