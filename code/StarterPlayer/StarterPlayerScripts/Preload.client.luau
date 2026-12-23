--!strict
-- Downloads animations and sounds in the background as the game starts, so a
-- move doesn't stall the first time it plays. Images and fonts are loaded by
-- HudArt, faces by MoodFacePreload.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BATCH = 20

if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- These two load their own art and sounds when first required.
require(ReplicatedStorage:WaitForChild("HudArt"))
require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("MovePlayer"))

local sequences = ReplicatedStorage:WaitForChild("Animations"):GetChildren()
-- Fighting and moving first; the job clips (names starting with "L" and a
-- capital) can come last.
local function isJob(name: string): boolean
	return name:match("^L%u") ~= nil and name ~= "LowKick"
end
table.sort(sequences, function(a, b)
	local first, second = isJob(a.Name), isJob(b.Name)
	if first ~= second then
		return second
	end
	return a.Name < b.Name
end)

local list: { Instance } = {}
for _, sequence in sequences do
	local id = sequence:GetAttribute("AssetId")
	if type(id) == "string" then
		local animation = Instance.new("Animation")
		animation.Name = sequence.Name
		animation.AnimationId = id
		table.insert(list, animation)
	end
end
table.insert(list, (function()
	local walk = Instance.new("Animation")
	walk.AnimationId = "rbxassetid://180426354" -- Roblox's R6 walk
	return walk
end)())

local started, failed = os.clock(), 0
for first = 1, #list, BATCH do
	local batch = table.move(list, first, math.min(first + BATCH - 1, #list), 1, {})
	pcall(function()
		ContentProvider:PreloadAsync(batch, function(_, status)
			if status ~= Enum.AssetFetchStatus.Success then
				failed += 1
			end
		end)
	end)
end
script:SetAttribute("Loaded", #list)
script:SetAttribute("Failed", failed)
script:SetAttribute("Seconds", os.clock() - started)

for _, animation in list do
	animation:Destroy()
end
