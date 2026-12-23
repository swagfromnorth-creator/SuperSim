-- Where the game's clips live.
--   ServerStorage.Animations      the full clips. Build and change them here.
--   ReplicatedStorage.Animations  what players download: the same names and
--                                 attributes (AssetId...) with no keyframes in
--                                 them, since the uploaded clip has those. (Full
--                                 copies were 125,000 objects for every player.)
-- After making, changing or uploading a clip: require(ServerStorage.ClipStore).sync()
-- (Opening the Scene Viewer does it too.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Store = {}

-- The main menu poses your character from these keyframes (MainMenu: PAGE_POSES).
local WHOLE = { FlyHover = true, FlyLandHard = true, FightStance = true, FlyBurst = true }

function Store.full() return ServerStorage:WaitForChild("Animations") end

-- Clips that can't play from an ID yet have to be whole on the player's side.
local function whole(clip)
	return WHOLE[clip.Name] or type(clip:GetAttribute("AssetId")) ~= "string" or clip:GetAttribute("UploadIsOld")
end

function Store.sync()
	local full, light = Store.full(), ReplicatedStorage:WaitForChild("Animations")
	-- Anything here that isn't a copy was put here by a builder: take it in.
	for _, clip in light:GetChildren() do
		local own = full:FindFirstChild(clip.Name)
		if not clip:GetAttribute("Copy") then
			if #clip:GetChildren() == 0 then
				warn(`[ClipStore] {clip.Name} has no keyframes, left alone`)
				continue
			end
			if own then own:Destroy() end
			clip.Parent = full
		elseif own and not own:GetAttribute("AssetId") and clip:GetAttribute("AssetId") then
			own:SetAttribute("AssetId", clip:GetAttribute("AssetId")) -- the ID was put on the copy
		end
	end
	for _, copy in light:GetChildren() do
		if copy:GetAttribute("Copy") then copy:Destroy() end
	end
	local count, heavy = 0, 0
	for _, clip in full:GetChildren() do
		local copy
		if whole(clip) then
			copy = clip:Clone()
			heavy += 1
		else
			copy = Instance.new("KeyframeSequence")
			copy.Name, copy.Loop, copy.Priority, copy.AuthoredHipHeight = clip.Name, clip.Loop, clip.Priority, clip.AuthoredHipHeight
			for key, value in clip:GetAttributes() do copy:SetAttribute(key, value) end
		end
		copy:SetAttribute("Copy", true)
		copy.Parent = light
		count += 1
	end
	return count, heavy
end

-- Warns about copies that are missing or out of date (run when testing starts).
function Store.check()
	local light, wrong = ReplicatedStorage:WaitForChild("Animations"), {}
	for _, clip in Store.full():GetChildren() do
		local copy = light:FindFirstChild(clip.Name)
		if not copy or copy:GetAttribute("AssetId") ~= clip:GetAttribute("AssetId") or copy:GetAttribute("UploadIsOld") ~= clip:GetAttribute("UploadIsOld")
			or copy.Loop ~= clip.Loop or (whole(clip) and #copy:GetChildren() == 0) then
			table.insert(wrong, clip.Name)
		end
	end
	for _, copy in light:GetChildren() do
		if not copy:GetAttribute("Copy") then table.insert(wrong, copy.Name) end
	end
	if #wrong > 0 then
		warn(`[ClipStore] out of date, run ClipStore.sync() in Studio: {table.concat(wrong, ", ")}`)
	end
	return wrong
end

return Store
