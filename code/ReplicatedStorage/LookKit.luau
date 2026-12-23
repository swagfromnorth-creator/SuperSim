--!strict
-- What a person looks like. Shared by the server (Server.Appearance) and the
-- character creator screen (StarterPlayerScripts.Creator).
--
-- Every option is something a citizen already wears: Server.Appearance copies
-- ServerStorage.CitizenLooks into ReplicatedStorage.Looks when the server starts:
--   Looks.Hair / Hat / Glasses   Accessories named "001", "002", ...
--   Looks.Tops / Bottoms         StringValues holding Shirt / Pants templates
--   Looks.Skins                  Color3Values "01".."16", light to dark
--   Looks.Rig                    a plain R6 body to dress for previews
-- Faces are the mood faces (MoodsValue.Faces): you pick your resting face.
--
-- A look is a small table, saved as JSON in the player's "Look" attribute:
--   { v = 1, gender = "Male" | "Female", face = 1, mood = "neutral", skin = 9, hair = 6, top = 3, bottoms = 5,
--     hat = 0, glasses = 0, hairColor = 0, first = "Ray", last = "Okafor" }
-- Numbers index those lists; hat and glasses can be 0 for none, hairColor 0
-- keeps the hair as it was worn (its own texture). ("mood" is kept from the
-- first version but no longer used.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Faces = require(ReplicatedStorage:WaitForChild("MoodsValue"):WaitForChild("Faces")) :: any

local LookKit = {}

LookKit.VERSION = 1
LookKit.NAME_MAX = 16
LookKit.MOODS = { "neutral", "happy", "smug", "tired", "sad" }

LookKit.GENDERS = { "Male", "Female" }

-- Same lists the city's people are named from (Server.Citizens).
LookKit.FIRST = {
	Female = {
		"Ada", "Bea", "Carmen", "Dalia", "Edie", "Fern", "Greta", "Hana", "Imani", "Jo",
		"Kemi", "Lena", "Mei", "Nadia", "Opal", "Petra", "Quinn", "Rosa", "Suki", "Tess", "Uma",
	},
	Male = {
		"Amos", "Boris", "Cyrus", "Dev", "Emil", "Felix", "Gus", "Hugo", "Ivan", "Jonas",
		"Kurt", "Lou", "Milo", "Niko", "Omar", "Otis", "Rami", "Sol", "Theo", "Vic",
	},
}
LookKit.LAST = {
	"Abara", "Alder", "Barlow", "Bianchi", "Calloway", "Cho", "Danner", "Diaz", "Ekberg", "Farrow",
	"Fontaine", "Gallo", "Grady", "Haddad", "Holt", "Ibarra", "Ito", "Jansen", "Kaplan", "Keane",
	"Kowal", "Lund", "Maddox", "Mbeki", "Moreno", "Nair", "Novak", "Okafor", "Orlov", "Pace",
	"Pham", "Quill", "Ramos", "Reyes", "Sable", "Santos", "Tanaka", "Thorne", "Usman", "Vance",
	"Varga", "Weller", "Wu", "Yates", "Yilmaz", "Zeller", "Ziegler", "Zorn",
}

-- Hair dyes: index into this; 0 is the hair's own colour.
LookKit.HAIR_COLORS = {
	{ name = "Black", color = Color3.fromRGB(32, 28, 28) },
	{ name = "Dark brown", color = Color3.fromRGB(66, 44, 32) },
	{ name = "Brown", color = Color3.fromRGB(112, 74, 46) },
	{ name = "Auburn", color = Color3.fromRGB(128, 52, 34) },
	{ name = "Ginger", color = Color3.fromRGB(196, 98, 44) },
	{ name = "Blonde", color = Color3.fromRGB(222, 184, 110) },
	{ name = "Platinum", color = Color3.fromRGB(236, 226, 200) },
	{ name = "Grey", color = Color3.fromRGB(150, 150, 152) },
	{ name = "Red", color = Color3.fromRGB(186, 34, 42) },
	{ name = "Blue", color = Color3.fromRGB(46, 84, 170) },
	{ name = "Pink", color = Color3.fromRGB(226, 120, 170) },
}

-- Faces you can pick as your resting face: the mild faces of a few calm moods.
LookKit.faces = {} :: { any }
for _, mood in { "neutral", "happy", "smug", "tired" } do
	for _, face in Faces[mood][1] do
		table.insert(LookKit.faces, face)
	end
end

local LISTS = { hair = "Hair", hat = "Hat", glasses = "Glasses", top = "Tops", bottoms = "Bottoms", skin = "Skins" }

function LookKit.folder(): Folder
	return ReplicatedStorage:WaitForChild("Looks") :: Folder
end

local function key(list: string, index: number): string
	return if list == "Skins" then string.format("%02d", index) else string.format("%03d", index)
end

-- The item behind a number (nil for 0 / out of range).
function LookKit.item(field: string, index: number): Instance?
	local list = LISTS[field]
	if not list or index < 1 then
		return nil
	end
	local folder = LookKit.folder():FindFirstChild(list)
	return folder and folder:FindFirstChild(key(list, index))
end

function LookKit.count(field: string): number
	if field == "face" then
		return #LookKit.faces
	elseif field == "hairColor" then
		return #LookKit.HAIR_COLORS
	elseif field == "mood" then
		return #LookKit.MOODS
	end
	local folder = LookKit.folder():FindFirstChild(LISTS[field] or "")
	return if folder then #folder:GetChildren() else 0
end

function LookKit.skin(look: any): Color3
	local value = LookKit.item("skin", look.skin) :: Color3Value?
	return if value then value.Value else Color3.fromRGB(198, 143, 102)
end

-- The numbers in a list that this gender wears (all of them if none are marked).
-- Server.Appearance marks each item from the citizens who wear it.
function LookKit.choices(field: string, gender: string): { number }
	local marked, all = {}, {}
	for i = 1, LookKit.count(field) do
		table.insert(all, i)
		local item = LookKit.item(field, i)
		if item and item:GetAttribute(gender) then
			table.insert(marked, i)
		end
	end
	return if #marked > 0 then marked else all
end

function LookKit.rollName(random: Random?, gender: string?): (string, string)
	local r = random or Random.new()
	local firsts = LookKit.FIRST[gender or "Male"] or LookKit.FIRST.Male
	return firsts[r:NextInteger(1, #firsts)], LookKit.LAST[r:NextInteger(1, #LookKit.LAST)]
end

-- A whole random look. Glasses and hats are rarer, like on the street.
function LookKit.random(random: Random?, wanted: string?): any
	local r = random or Random.new()
	local gender = wanted or LookKit.GENDERS[r:NextInteger(1, 2)]
	local function worn(field: string): number
		local list = LookKit.choices(field, gender)
		return if #list > 0 then list[r:NextInteger(1, #list)] else 1
	end
	local function pick(field: string): number
		return r:NextInteger(1, math.max(1, LookKit.count(field)))
	end
	local first, last = LookKit.rollName(r, gender)
	return {
		v = LookKit.VERSION,
		gender = gender,
		face = pick("face"),
		mood = LookKit.MOODS[r:NextInteger(1, #LookKit.MOODS)],
		skin = pick("skin"),
		hair = worn("hair"),
		top = worn("top"),
		bottoms = worn("bottoms"),
		hat = if r:NextNumber() < 0.2 then worn("hat") else 0,
		glasses = if r:NextNumber() < 0.3 then worn("glasses") else 0,
		hairColor = if r:NextNumber() < 0.6 then 0 else pick("hairColor"),
		first = first,
		last = last,
	}
end

-- Any table in, a valid look out: anything unknown falls back to a safe value.
function LookKit.clean(raw: any): any
	local look = LookKit.random(Random.new(1))
	if type(raw) ~= "table" then
		return look
	end
	local function number(field: string, allowNone: boolean)
		local n = raw[field]
		if type(n) == "number" and n == math.floor(n) and n <= LookKit.count(field) and (n >= 1 or (allowNone and n == 0)) then
			look[field] = n
		end
	end
	number("face", false)
	number("skin", false)
	number("hair", false)
	number("top", false)
	number("bottoms", false)
	number("hat", true)
	number("glasses", true)
	number("hairColor", true)
	-- Looks saved before there was a gender: go by the name, then the hair.
	if table.find(LookKit.GENDERS, raw.gender) then
		look.gender = raw.gender
	elseif table.find(LookKit.FIRST.Female, raw.first) then
		look.gender = "Female"
	elseif table.find(LookKit.FIRST.Male, raw.first) then
		look.gender = "Male"
	else
		local hair = LookKit.item("hair", look.hair)
		look.gender = if hair and hair:GetAttribute("Female") and not hair:GetAttribute("Male") then "Female" else "Male"
	end
	if table.find(LookKit.MOODS, raw.mood) then
		look.mood = raw.mood
	end
	for _, field in { "first", "last" } do
		local s = raw[field]
		if type(s) == "string" then
			s = s:gsub("[%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
			if #s >= 1 and utf8.len(s) and (utf8.len(s) :: number) <= LookKit.NAME_MAX then
				look[field] = s
			end
		end
	end
	return look
end

function LookKit.encode(look: any): string
	return HttpService:JSONEncode(look)
end

function LookKit.decode(text: any): any?
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local ok, result = pcall(HttpService.JSONDecode, HttpService, text)
	return if ok then LookKit.clean(result) else nil
end

---------------------------------------------------------------- dressing

-- Mood faces are textured head meshes; tint the texture with the skin so the
-- skin shows (the head's own colour does not show through the texture).
function LookKit.face(head: BasePart, face: any, skin: Color3, scale: number?)
	local decal = head:FindFirstChild("face")
	if decal then
		decal:Destroy()
	end
	local mesh = head:FindFirstChildOfClass("SpecialMesh") or Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = face.mesh
	mesh.TextureId = face.texture
	mesh.Scale = Vector3.one * (scale or 1)
	mesh.VertexColor = Vector3.new(skin.R, skin.G, skin.B)
	mesh.Parent = head
	head.Color = Color3.new(1, 1, 1)
end

-- Puts an accessory's handle on a head by their matching attachments and
-- welds it there. Never collides, never blocks a hit.
function LookKit.wear(model: Instance, head: BasePart, accessory: Accessory): BasePart?
	local copy = accessory:Clone()
	local handle = copy:FindFirstChild("Handle") :: BasePart?
	if not handle then
		copy:Destroy()
		return nil
	end
	for _, joint in handle:GetChildren() do
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			joint:Destroy()
		end
	end
	local attachment = handle:FindFirstChildOfClass("Attachment")
	local onHead = attachment and head:FindFirstChild(attachment.Name) :: Attachment?
	if attachment and onHead then
		handle.CFrame = head.CFrame * onHead.CFrame * attachment.CFrame:Inverse()
	else
		handle.CFrame = head.CFrame
	end
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.Anchored = head.Anchored
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = head, handle
	weld.Parent = handle
	copy:SetAttribute("Look", true)
	copy.Parent = model
	return handle
end

local function accessories(look: any): { Accessory }
	local list = {}
	for _, field in { "hair", "hat", "glasses" } do
		local item = LookKit.item(field, look[field])
		if item and item:IsA("Accessory") then
			table.insert(list, item)
		end
	end
	return list
end
LookKit.accessories = accessories

-- Dyed hair loses its texture and takes a flat colour; 0 leaves it alone.
function LookKit.dye(handle: BasePart, index: number)
	local dye = LookKit.HAIR_COLORS[index]
	if not dye then
		return
	end
	local mesh = handle:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh.TextureId = ""
		mesh.VertexColor = Vector3.one
	elseif handle:IsA("MeshPart") then
		handle.TextureID = ""
	end
	handle.Color = dye.color
end

local function wearAll(model: Instance, head: BasePart, look: any)
	for _, field in { "hair", "hat", "glasses" } do
		local item = LookKit.item(field, look[field])
		if item and item:IsA("Accessory") then
			local handle = LookKit.wear(model, head, item)
			if handle and field == "hair" then
				LookKit.dye(handle, look.hairColor or 0)
			end
		end
	end
end

-- Dresses any R6 body: skin, face, clothes, hair, hat, glasses.
function LookKit.apply(model: Model, raw: any)
	local look = LookKit.clean(raw)
	local skin = LookKit.skin(look)
	for _, child in model:GetChildren() do
		if child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") or child:IsA("Accessory")
			or (child:IsA("BasePart") and child.Name == "Hair") then
			child:Destroy()
		end
	end
	local colors = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	colors.HeadColor3 = Color3.new(1, 1, 1)
	colors.TorsoColor3 = skin
	colors.LeftArmColor3 = skin
	colors.RightArmColor3 = skin
	colors.LeftLegColor3 = skin
	colors.RightLegColor3 = skin
	colors.Parent = model
	local head = model:FindFirstChild("Head") :: BasePart?
	if head then
		LookKit.face(head, LookKit.faces[look.face], skin, model:GetScale())
	end
	local top = LookKit.item("top", look.top) :: StringValue?
	if top then
		local shirt = Instance.new("Shirt")
		shirt.ShirtTemplate = top.Value
		shirt.Parent = model
	end
	local bottoms = LookKit.item("bottoms", look.bottoms) :: StringValue?
	if bottoms then
		local pants = Instance.new("Pants")
		pants.PantsTemplate = bottoms.Value
		pants.Parent = model
	end
	if head then
		wearAll(model, head, look)
	end
end

-- Preview pieces for the creator screen (all anchored, at the origin).
function LookKit.body(look: any): Model
	local rig = (LookKit.folder():WaitForChild("Rig") :: Model):Clone()
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
		end
	end
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		rig.PrimaryPart = root
	end
	rig:PivotTo(CFrame.new())
	LookKit.apply(rig, look)
	return rig
end

function LookKit.head(look: any): Model
	local model = Instance.new("Model")
	local rig = LookKit.folder():WaitForChild("Rig") :: Model
	local head = (rig:FindFirstChild("Head") :: BasePart):Clone()
	for _, child in head:GetChildren() do
		if child:IsA("JointInstance") then
			child:Destroy()
		end
	end
	head.Anchored = true
	head.CFrame = CFrame.new()
	head.Parent = model
	local clean = LookKit.clean(look)
	LookKit.face(head, LookKit.faces[clean.face], LookKit.skin(clean))
	wearAll(model, head, clean)
	return model
end

return LookKit
