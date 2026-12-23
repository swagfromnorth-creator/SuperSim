--!strict
-- Client only. Gets a playable track for one of our moves on any R6 character.

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local animations = ReplicatedStorage:WaitForChild("Animations")
local ids: { [string]: string } = {}
local ours: { [string]: boolean } = {} -- every id in use
-- Not a weak table: Roblox empties those while the character is still around,
-- and then their moves can never be stopped.
local cache: { [Humanoid]: { [string]: AnimationTrack } } = {}

local Moves = require(script.Parent:WaitForChild("Moves"))

local MoveTracks = {}

-- Once a move is uploaded, Roblox shows a player's own moves to everyone else.
function MoveTracks.isUploaded(name: string): boolean
	local sequence = animations:FindFirstChild(name)
	return sequence ~= nil and type(sequence:GetAttribute("AssetId")) == "string"
end

-- Uploaded animations set an "AssetId" attribute ("rbxassetid://123").
-- Until then they can only play inside Studio.
local function animationId(name: string): string?
	if ids[name] then
		return ids[name]
	end
	local sequence = animations:WaitForChild(name)
	local id: any = sequence:GetAttribute("AssetId")
	if sequence:GetAttribute("UploadIsOld") and RunService:IsStudio() then
		id = nil -- redone since: Studio plays the new one, a published game the old one until it's uploaded
	end
	if type(id) ~= "string" then
		if not RunService:IsStudio() then
			warn(`[Combat] {name} has not been uploaded, so it can't play`)
			return nil
		end
		id = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
	end
	ids[name] = id :: string
	ours[id :: string] = true
	return ids[name]
end

function MoveTracks.get(humanoid: Humanoid, name: string): AnimationTrack?
	local tracks = cache[humanoid]
	if not tracks then
		tracks = {}
		cache[humanoid] = tracks
		local connection: RBXScriptConnection
		connection = humanoid.AncestryChanged:Connect(function()
			if not humanoid:IsDescendantOf(game) then
				connection:Disconnect()
				cache[humanoid] = nil
			end
		end)
	end
	if tracks[name] then
		return tracks[name]
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local id = animationId(name)
	if animator and not id then
		local fallback = Moves.all[name] and (Moves.all[name] :: any).fallback
		return if fallback then MoveTracks.get(humanoid, fallback) else nil
	end
	if not animator or not id then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Priority = Moves.priority(name) or Enum.AnimationPriority.Action
	tracks[name] = track
	return track
end

-- Stops every fight move on a character, however it was started.
function MoveTracks.stopAll(humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	for _, track in if animator then animator:GetPlayingAnimationTracks() else {} do
		if track.Animation and ours[track.Animation.AnimationId] then
			track:Stop(0)
		end
	end
end

return MoveTracks
