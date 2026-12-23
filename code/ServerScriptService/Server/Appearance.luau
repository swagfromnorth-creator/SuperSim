--!strict
-- Everyone's look: the character creator's server side.
--
-- * Copies what the citizens wear (ServerStorage.CitizenLooks) into
--   ReplicatedStorage.Looks, so the creator screen can show every option.
-- * Players don't wear their Roblox avatar: each character is dressed from the
--   player's saved "Look" (LookKit), or from a stand-in look until they make one.
-- * A player with no saved look is "Creating": held still at spawn while the
--   creator screen runs, then let go once they send a look (Looks.SetLook).
-- * Names are checked by Roblox's text filter before they are kept.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")

local Saves = require(script.Parent.Saves)

local CHANGE_EVERY = 2 -- seconds between looks from one player

local Appearance = {}

local LookKit: any = nil
local lastChange: { [Player]: number } = {}

local function meshOf(handle: Instance): string
	if handle:IsA("MeshPart") then
		return handle.MeshId
	end
	local mesh = handle:FindFirstChildOfClass("SpecialMesh")
	return if mesh then mesh.MeshId .. mesh.TextureId else handle.Name
end

-- ReplicatedStorage.Looks, from the citizens' wardrobes. Same order every time
-- (looks sorted by name), so saved numbers keep meaning the same thing.
local function buildCatalogue(): Folder
	local old = ReplicatedStorage:FindFirstChild("Looks")
	if old then
		old:Destroy()
	end
	local looks = (ServerStorage:WaitForChild("CitizenLooks") :: Folder):GetChildren()
	table.sort(looks, function(a, b)
		return a.Name < b.Name
	end)
	local root = Instance.new("Folder")
	root.Name = "Looks"
	local lists: { [string]: Folder } = {}
	for _, name in { "Hair", "Hat", "Glasses", "Tops", "Bottoms", "Skins" } do
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = root
		lists[name] = folder
	end
	local seen: { [string]: Instance } = {}
	local skins: { Color3 } = {}
	local function add(list: string, item: Instance)
		local folder = lists[list]
		item.Name = string.format("%03d", #folder:GetChildren() + 1)
		item.Parent = folder
	end
	for _, look in looks do
		local gender = look:GetAttribute("Gender") or "Male"
		for _, child in look:GetChildren() do
			if child:IsA("Accessory") then
				local handle = child:FindFirstChild("Handle")
				local attachment = handle and handle:FindFirstChildOfClass("Attachment")
				local list = if not attachment then nil
					elseif attachment.Name == "HairAttachment" then "Hair"
					elseif attachment.Name == "HatAttachment" then "Hat"
					elseif attachment.Name:find("Face") then "Glasses"
					else nil
				local id = list and handle and list .. meshOf(handle)
				if list and id then
					if not seen[id] then
						seen[id] = child:Clone()
						add(list, seen[id])
					end
					seen[id]:SetAttribute(gender, true)
				end
			elseif child:IsA("Shirt") then
				if not seen[child.ShirtTemplate] then
					local value = Instance.new("StringValue")
					value.Value = child.ShirtTemplate
					seen[child.ShirtTemplate] = value
					add("Tops", value)
				end
				seen[child.ShirtTemplate]:SetAttribute(gender, true)
			elseif child:IsA("Pants") then
				if not seen[child.PantsTemplate] then
					local value = Instance.new("StringValue")
					value.Value = child.PantsTemplate
					seen[child.PantsTemplate] = value
					add("Bottoms", value)
				end
				seen[child.PantsTemplate]:SetAttribute(gender, true)
			end
		end
		local colors = look:FindFirstChildOfClass("BodyColors")
		if colors then
			table.insert(skins, colors.HeadColor3)
		end
	end
	-- Sixteen tones, light to dark, spread evenly over everyone's skin.
	table.sort(skins, function(a, b)
		local _, _, va = a:ToHSV()
		local _, _, vb = b:ToHSV()
		return va > vb
	end)
	for i = 1, 16 do
		local value = Instance.new("Color3Value")
		value.Name = string.format("%02d", i)
		value.Value = if #skins > 0 then skins[math.clamp(math.floor((i - 0.5) / 16 * #skins) + 1, 1, #skins)] else Color3.fromRGB(198, 143, 102)
		value.Parent = lists.Skins
	end
	-- A plain body for the creator's previews.
	local rig = looks[1]:Clone()
	rig.Name = "Rig"
	for _, child in rig:GetChildren() do
		if child:IsA("Accessory") or child:IsA("Shirt") or child:IsA("Pants") or child:IsA("Script") or child:IsA("LocalScript") then
			child:Destroy()
		end
	end
	rig.Parent = root
	local setLook = Instance.new("RemoteFunction")
	setLook.Name = "SetLook"
	setLook.Parent = root
	root.Parent = ReplicatedStorage
	return root
end

-- The look a player wears: theirs, or a stand-in from their user id.
local function lookOf(player: Player): any
	return LookKit.decode(player:GetAttribute("Look")) or LookKit.random(Random.new(player.UserId))
end

local function hold(character: Model, still: boolean)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = still
	end
end

local function dress(player: Player, character: Model)
	if not character:FindFirstChild("Head") then
		character:WaitForChild("Head", 5)
	end
	if character.Parent then
		local look = lookOf(player)
		player:SetAttribute("Gender", look.gender)
		LookKit.apply(character, look)
		hold(character, player:GetAttribute("Creating") == true)
	end
end

-- Roblox's filter, for text everyone will see. False if it hid anything.
local function filtered(player: Player, text: string): boolean
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
	end)
	return ok and result == text
end

local function setLook(player: Player, raw: any): (boolean, string?)
	local now = os.clock()
	if now - (lastChange[player] or -math.huge) < CHANGE_EVERY then
		return false, "Slow down a moment."
	end
	if type(raw) ~= "table" then
		return false, "That look didn't arrive."
	end
	lastChange[player] = now
	local look = LookKit.clean(raw)
	if not filtered(player, look.first) or not filtered(player, look.last) then
		return false, "That name won't print. Try another."
	end
	player:SetAttribute("Look", LookKit.encode(look))
	player:SetAttribute("Gender", look.gender)
	player:SetAttribute("Creating", nil)
	local character = player.Character
	if character then
		LookKit.apply(character, look)
		hold(character, false)
	end
	return true, nil
end

function Appearance.start()
	-- Everyone is dressed from their look, never their Roblox avatar.
	StarterPlayer.LoadCharacterAppearance = false
	local root = buildCatalogue()
	LookKit = require(ReplicatedStorage:WaitForChild("LookKit")) :: any
	Saves.keep("Look")

	local remote = root:WaitForChild("SetLook") :: RemoteFunction
	remote.OnServerInvoke = setLook

	local function join(player: Player)
		player.CharacterAdded:Connect(function(character)
			dress(player, character)
		end)
		if player.Character then
			task.spawn(dress, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastChange[player] = nil
	end)

	-- Once their save is in: no look yet means it's their first time, so the
	-- creator screen opens (it waits for LookReady).
	Saves.whenLoaded(function(player: Player)
		local has = LookKit.decode(player:GetAttribute("Look")) ~= nil
		-- Studio only: Workspace.CreatorSet's AlwaysInStudio attribute shows the
		-- creator on every playtest, even with a saved look.
		if has and require(game.ReplicatedStorage.GameModeSettings).testing() and workspace:FindFirstChild("CreatorSet")
			and workspace.CreatorSet:GetAttribute("AlwaysInStudio") then
			has = false
		end
		player:SetAttribute("Creating", if has then nil else true)
		player:SetAttribute("LookReady", true)
		if player.Character then
			dress(player, player.Character)
		end
	end)
	print(`[Looks] {#root.Hair:GetChildren()} hair, {#root.Hat:GetChildren()} hats, {#root.Glasses:GetChildren()} glasses, {#root.Tops:GetChildren()} tops, {#root.Bottoms:GetChildren()} bottoms`)
end

return Appearance
