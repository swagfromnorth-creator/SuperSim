--!strict
-- Studio tool for placing map markers (see ReplicatedStorage.Markers).
-- The game never runs this.
--
--   local Kit = require(game.ServerStorage.MarkerKit)
--   Kit.area(building, "Copper Kettle", cframe, size, { Type = "Diner", Inside = true, Hours = "6-23" })
--   Kit.spot(building, "Spot", cframe, { Activity = "sit" })

local CollectionService = game:GetService("CollectionService")
local Markers = require(game:GetService("ReplicatedStorage"):WaitForChild("Markers"))

local Kit = {}

function Kit.folder(parent: Instance): Folder
	local folder = parent:FindFirstChild("Markers")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Markers"
		folder.Parent = parent
	end
	return folder :: Folder
end

local function make(parent: Instance, kind: string, name: string, cframe: CFrame, size: Vector3, attributes: { [string]: any }?): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part:SetAttribute("Kind", kind)
	for key, value in attributes or {} do
		part:SetAttribute(key, value)
	end
	Markers.tidy(part)
	CollectionService:AddTag(part, "Marker")
	part.Parent = Kit.folder(parent)
	return part
end

function Kit.area(parent: Instance, name: string, cframe: CFrame, size: Vector3, attributes: { [string]: any }?): BasePart
	local attrs = table.clone(attributes or {})
	attrs.Name = attrs.Name or name
	return make(parent, "Area", "Area_" .. name:gsub("%W", ""), cframe, size, attrs)
end

-- An Area covering a floor part, given height.
function Kit.areaOver(parent: Instance, name: string, floor: BasePart, height: number, attributes: { [string]: any }?): BasePart
	local cframe = floor.CFrame * CFrame.new(0, height / 2 - floor.Size.Y / 2, 0)
	return Kit.area(parent, name, cframe, Vector3.new(floor.Size.X, height, floor.Size.Z), attributes)
end

-- A marker standing at cframe (floor level, facing its LookVector).
function Kit.spot(parent: Instance, kind: string, cframe: CFrame, attributes: { [string]: any }?): BasePart
	local label = (attributes and (attributes.Activity or attributes.Role or attributes.Anchor)) or kind
	return make(parent, kind, kind .. "_" .. tostring(label), cframe * CFrame.new(0, 0.5, 0), Vector3.new(2, 1, 2), attributes)
end

-- A marker in front of a part, facing it; `out` studs from its face, on the
-- side toward `toward` (or its front face).
function Kit.facing(parent: Instance, kind: string, part: BasePart, floorY: number, toward: Vector3?, out: number?, attributes: { [string]: any }?): BasePart
	local center = part.Position
	local dir: Vector3
	if toward then
		dir = ((toward - center) * Vector3.new(1, 0, 1)).Unit
	else
		dir = -part.CFrame.LookVector
	end
	local localDir = part.CFrame:VectorToObjectSpace(dir)
	local reach = math.abs(localDir.X) * part.Size.X / 2 + math.abs(localDir.Z) * part.Size.Z / 2
	local at = Vector3.new(center.X, floorY, center.Z) + dir * (reach + (out or 1.8))
	return Kit.spot(parent, kind, CFrame.lookAt(at, Vector3.new(center.X, floorY, center.Z)), attributes)
end

function Kit.clear(parent: Instance)
	local folder = parent:FindFirstChild("Markers")
	if folder then
		folder:Destroy()
	end
end

return Kit
