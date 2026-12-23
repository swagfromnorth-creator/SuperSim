--!strict
-- Map markers: invisible parts that say what a place or spot is for. NPC
-- routines, jobs, the minimap and story scripts all read these, so a building
-- that carries its markers works anywhere it's copied to.
--
-- A marker is a Part tagged "Marker" (invisible, no collisions) with a "Kind"
-- attribute, usually kept in a "Markers" folder inside its building:
--
--   Area     a box of the map. Attributes: Name (shown on the minimap), Type
--            (Street, Shop, Diner, Gym, Home, Alley, Park, Lot, Block...),
--            Inside (true for interiors), Hours ("6-22"), Owner (cast id),
--            Icon (minimap icon). Areas nest: the smallest one around a point
--            is where you are, bigger ones are the block and district.
--   Spot     something to do: Activity, Capacity (default 1), Hours, Anim,
--            Seat (sit on the furniture under it), OnMachine (stand on it),
--            PlayerFirst (gym kit that yields to players).
--   Work     a job station: Role, Activity, Hours, Pay (per shift).
--   Home     part of a home: Activity (sleep, fridge, sofa, cook, eat).
--   Safe     somewhere scared people run to. Capacity.
--   Story    a named spot scripts look up: Anchor ("alley_fight").
--   Lookout  a spot with a view (windows, rooftops): Range.
--   Hazard   where trouble starts: Type ("fire", "gas", "collapse"). Fire
--            rescues light these and trap people near them.
--   Slot     a place an item sits (on the pass, a table, the rack). Holds
--            (plate, dirty, clean, pot, patty, box). Its position is the item's spot.
--
-- The part's front face (LookVector) is the way to face, and its bottom is
-- where to stand (an Area is a box around the place).
--
-- Studio: Markers.show(true) shows them all, coloured by kind with labels.
-- In a playtest, set workspace attribute ShowMarkers = true.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local TAG = "Marker"

local Markers = {}

Markers.KINDS = { "Area", "Spot", "Work", "Home", "Safe", "Story", "Lookout", "Hazard", "Slot" }
Markers.COLORS = {
	Area = Color3.fromRGB(120, 120, 255),
	Spot = Color3.fromRGB(40, 200, 140),
	Work = Color3.fromRGB(240, 170, 40),
	Home = Color3.fromRGB(230, 110, 170),
	Safe = Color3.fromRGB(80, 200, 255),
	Story = Color3.fromRGB(230, 70, 60),
	Lookout = Color3.fromRGB(200, 200, 200),
	Hazard = Color3.fromRGB(255, 120, 0),
	Slot = Color3.fromRGB(255, 255, 120),
}

local byKind: { [string]: { BasePart } } = {}
local dirty = true

local function rebuild()
	byKind = {}
	for _, part in CollectionService:GetTagged(TAG) do
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
			local kind = part:GetAttribute("Kind")
			if type(kind) == "string" then
				byKind[kind] = byKind[kind] or {}
				table.insert(byKind[kind], part)
			end
		end
	end
	dirty = false
end

local function markDirty()
	dirty = true
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(markDirty)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(markDirty)

function Markers.all(kind: string?): { BasePart }
	if dirty then
		rebuild()
	end
	if kind then
		return byKind[kind] or {}
	end
	local list = {}
	for _, parts in byKind do
		table.move(parts, 1, #parts, #list + 1, list)
	end
	return list
end

local function inside(part: BasePart, position: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Z) <= half.Z and math.abs(offset.Y) <= half.Y + 4
end
Markers.inside = inside

local function volume(part: BasePart): number
	return part.Size.X * part.Size.Y * part.Size.Z
end

-- Every area around a point, smallest (most exact) first.
function Markers.areasAt(position: Vector3): { BasePart }
	local found = {}
	for _, area in Markers.all("Area") do
		if inside(area, position) then
			table.insert(found, area)
		end
	end
	table.sort(found, function(a, b)
		return volume(a) < volume(b)
	end)
	return found
end

function Markers.areaAt(position: Vector3): BasePart?
	return Markers.areasAt(position)[1]
end

function Markers.areaOf(marker: BasePart): BasePart?
	for _, area in Markers.areasAt(marker.Position) do
		if area ~= marker then
			return area
		end
	end
	return nil
end

-- "Calder Row · Copper Kettle": every named area around the point, biggest first.
function Markers.describe(position: Vector3): string
	local names = {}
	local areas = Markers.areasAt(position)
	for i = #areas, 1, -1 do
		local name = areas[i]:GetAttribute("Name")
		if type(name) == "string" and name ~= "" then
			table.insert(names, name)
		end
	end
	return table.concat(names, " · ")
end

function Markers.hour(): number
	return Lighting.ClockTime
end

-- Hours "6-22" (or "22-4" past midnight). No Hours = always open. A marker
-- with no hours of its own follows its area's.
function Markers.isOpen(marker: BasePart, hour: number?): boolean
	local now = hour or Markers.hour()
	local hours = marker:GetAttribute("Hours")
	if hours == nil and marker:GetAttribute("Kind") ~= "Area" then
		local area = Markers.areaOf(marker)
		hours = area and area:GetAttribute("Hours")
	end
	if type(hours) ~= "string" then
		return true
	end
	local from, to = string.match(hours, "^(%d+%.?%d*)%-(%d+%.?%d*)$")
	if not from then
		return true
	end
	local a, b = tonumber(from) :: number, tonumber(to) :: number
	if a <= b then
		return now >= a and now < b
	end
	return now >= a or now < b
end

local users: { [BasePart]: { [any]: boolean } } = {}

local function count(marker: BasePart): number
	local n = 0
	for _ in users[marker] or {} do
		n += 1
	end
	return n
end

function Markers.capacity(marker: BasePart): number
	local value = marker:GetAttribute("Capacity")
	return if type(value) == "number" then value else 1
end

function Markers.isFree(marker: BasePart, who: any?): boolean
	local list = users[marker]
	if who and list and list[who] then
		return true
	end
	return count(marker) < Markers.capacity(marker)
end

function Markers.claim(marker: BasePart, who: any): boolean
	if not Markers.isFree(marker, who) then
		return false
	end
	users[marker] = users[marker] or {}
	users[marker][who] = true
	return true
end

function Markers.release(marker: BasePart, who: any)
	local list = users[marker]
	if list then
		list[who] = nil
		if next(list) == nil then
			users[marker] = nil
		end
	end
end

function Markers.releaseAll(who: any)
	for marker, list in users do
		if list[who] then
			Markers.release(marker, who)
		end
	end
end

function Markers.usersOf(marker: BasePart): { any }
	local list = {}
	for who in users[marker] or {} do
		table.insert(list, who)
	end
	return list
end

export type Query = {
	kind: string?, activity: string?, role: string?, areaType: string?, area: BasePart?,
	near: Vector3?, within: number?, open: boolean?, free: boolean?, who: any?,
}

-- Markers matching a query (kind defaults to "Spot"; open and free default to true).
function Markers.find(query: Query): { BasePart }
	local found = {}
	for _, marker in Markers.all(query.kind or "Spot") do
		if query.activity and marker:GetAttribute("Activity") ~= query.activity then
			continue
		end
		if query.role and marker:GetAttribute("Role") ~= query.role then
			continue
		end
		if query.area and not inside(query.area, marker.Position) then
			continue
		end
		if query.areaType then
			local area = Markers.areaOf(marker)
			if not area or area:GetAttribute("Type") ~= query.areaType then
				continue
			end
		end
		if query.near and query.within and (marker.Position - query.near).Magnitude > query.within then
			continue
		end
		if query.open ~= false and not Markers.isOpen(marker) then
			continue
		end
		if query.free ~= false and not Markers.isFree(marker, query.who) then
			continue
		end
		table.insert(found, marker)
	end
	if query.near then
		local near = query.near
		table.sort(found, function(a, b)
			return (a.Position - near).Magnitude < (b.Position - near).Magnitude
		end)
	end
	return found
end

function Markers.nearest(query: Query): BasePart?
	return Markers.find(query)[1]
end

function Markers.story(anchor: string): BasePart?
	for _, marker in Markers.all("Story") do
		if marker:GetAttribute("Anchor") == anchor then
			return marker
		end
	end
	return nil
end

-- Where a character's root goes to use this spot: on the floor, facing the
-- way the marker faces (roots are 3 studs up).
function Markers.standAt(marker: BasePart): CFrame
	local bottom = marker.Position - Vector3.new(0, marker.Size.Y / 2, 0)
	local look = marker.CFrame.LookVector * Vector3.new(1, 0, 1)
	local position = bottom + Vector3.new(0, 3, 0)
	if look.Magnitude < 0.01 then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, position + look.Unit)
end

local function label(part: BasePart, show: boolean)
	local old = part:FindFirstChild("MarkerLabel")
	if not show then
		if old then
			old:Destroy()
		end
		return
	end
	if old then
		return
	end
	local kind = part:GetAttribute("Kind")
	local bits = { tostring(kind) }
	for _, key in { "Name", "Activity", "Role", "Anchor", "Holds", "Hours" } do
		local value = part:GetAttribute(key)
		if value ~= nil then
			table.insert(bits, tostring(value))
		end
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "MarkerLabel"
	gui.Size = UDim2.fromOffset(170, 34)
	gui.StudsOffset = Vector3.new(0, part.Size.Y / 2 + 1.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = if kind == "Area" then 400 else 90
	gui.Archivable = false
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 0.35
	text.BackgroundColor3 = Color3.new(0, 0, 0)
	text.TextColor3 = Markers.COLORS[kind] or Color3.new(1, 1, 1)
	text.TextScaled = true
	text.Font = Enum.Font.GothamMedium
	text.Text = table.concat(bits, " · ")
	text.Parent = gui
	gui.Parent = part
end

-- Makes a marker invisible and harmless (call on any new one).
function Markers.tidy(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Markers.COLORS[part:GetAttribute("Kind")] or Color3.new(1, 1, 1)
	part.Transparency = 1
end

function Markers.show(show: boolean)
	for _, part in Markers.all() do
		local area = part:GetAttribute("Kind") == "Area"
		part.Transparency = if show then (if area then 0.9 else 0.35) else 1
		label(part, show)
	end
end

if RunService:IsRunning() then
	local function follow()
		Markers.show(workspace:GetAttribute("ShowMarkers") == true)
	end
	workspace:GetAttributeChangedSignal("ShowMarkers"):Connect(follow)
	if workspace:GetAttribute("ShowMarkers") then
		task.defer(follow)
	end
end

return Markers
