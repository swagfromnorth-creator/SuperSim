--!strict
-- Studio tool: rough-draft buildings that work with workspace.demolishion.
-- The game never runs this; agents and builders call it from the command bar.
--
-- Rules the demolition module needs (keep them when changing this file):
--  * Every breakable piece is a plain Part (not a MeshPart, Union or Wedge),
--    anchored, tagged "Destroyable".
--  * Pieces never overlap, they only touch. After a hit the module welds
--    touching pieces together, so a wall stays up if it still touches the rest.
--  * Each building stands on a Foundation tagged "Destroyable" and "Ground":
--    the module never unanchors Ground, so it holds the damaged building up.
--  * No Decals or SurfaceGuis on breakable pieces: every broken bit would get
--    a copy. Signs go on separate props.
--  * Buildings never touch each other (keep at least 1 stud apart), or a hit
--    on one would weld its neighbour in.

local Kit = {}

Kit.GROUND = 0.6 -- top of the lot sidewalks
Kit.WALL = 1 -- wall thickness
Kit.TAG = "Destroyable"
Kit.LOT_HALF = 98 -- citizens walk 103-108 studs from a lot centre; stay inside this

local function color(c: any): Color3
	return if typeof(c) == "Color3" then c else Color3.fromHex(c)
end

function Kit.part(parent: Instance, name: string, size: Vector3, at: any, c: any, material: Enum.Material?, props: any?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = if typeof(at) == "CFrame" then at else CFrame.new(at)
	p.Color = color(c)
	p.Material = material or Enum.Material.Concrete
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	p:AddTag(Kit.TAG)
	p.Parent = parent
	return p
end

-- Something that does not break: trees, lamps, benches, signs, ground tiles.
function Kit.prop(parent: Instance, name: string, size: Vector3, at: any, c: any, material: Enum.Material?, props: any?): Part
	local p = Kit.part(parent, name, size, at, c, material, props)
	p:RemoveTag(Kit.TAG)
	return p
end

function Kit.sign(parent: Instance, text: string, at: CFrame, width: number, bg: any, fg: any): Part
	local p = Kit.prop(parent, "Sign", Vector3.new(width, 2.4, 0.4), at, bg, Enum.Material.SmoothPlastic)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 25
		gui.MaxDistance = 300
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.94, 0.8)
		label.Position = UDim2.fromScale(0.03, 0.1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = color(fg)
		label.Text = text
		label.Parent = gui
		gui.Parent = p
	end
	return p
end

export type Spec = {
	name: string,
	x: number, z: number, -- centre of the footprint
	width: number, depth: number, -- along X and along Z
	floors: number,
	storey: number?, -- floor to floor height, default 12
	doors: { string }?, -- sides with a door on the ground floor: "N" (-Z), "S" (+Z), "E" (+X), "W" (-X)
	blank: { string }?, -- sides with no windows at all
	style: string?, -- "punched" (default), "curtain" (glass towers), "warehouse" (high strip windows)
	shopfront: boolean?, -- big ground-floor windows
	bay: number?, -- target width of one window bay, default 10
	wall: any?, trim: any?, glass: any?, material: Enum.Material?,
	enterable: boolean?, -- default true: door openings and a stair core
	stairFloors: number?, -- how many storeys get stairs up (default all)
	use: string?, -- what it is for: "apartments", "office", "shop", "warehouse", "police"...
	sign: string?, -- shown over the first door
	parapet: number?, -- height of the roof wall, default 2.5
}

local function frameFor(pos: Vector3, along: Vector3): CFrame
	return CFrame.fromMatrix(pos, along, Vector3.yAxis)
end

-- One wall of one storey, cut into bays with a pier on each side of every opening.
local function wallRun(model: Model, s: any, side: string, mid: Vector3, along: Vector3, length: number, y0: number, storeyIndex: number, door: boolean)
	local H, T, J = s.storey, Kit.WALL, 1
	local blank = table.find(s.blank, side) ~= nil
	local n = math.max(1, math.round((length - J) / s.bay))
	local bayLen = (length - J) / n
	local doorBay = if door then math.floor(n / 2) else -1
	local function panel(name: string, a: number, b: number, lo: number, hi: number, c: any, mat: Enum.Material?, thick: number?, props: any?)
		if b - a < 0.05 or hi - lo < 0.05 then return end
		local centre = mid + along * ((a + b) / 2) + Vector3.new(0, y0 + (lo + hi) / 2, 0)
		Kit.part(model, name, Vector3.new(b - a, hi - lo, thick or T), frameFor(centre, along), c, mat or s.material, props)
	end
	local glassProps = { Transparency = 0.45, Reflectance = 0.1, CastShadow = false }
	for i = 0, n - 1 do
		local a = -length / 2 + i * bayLen
		panel("Pier", a, a + J, 0, H, s.wall)
		local o0, o1 = a + J, a + bayLen
		local open = o1 - o0
		if i == doorBay then
			local w = math.min(open, 8)
			local d0 = (o0 + o1) / 2 - w / 2
			panel("Wall", o0, d0, 0, H, s.wall)
			panel("Wall", d0 + w, o1, 0, H, s.wall)
			panel("Lintel", d0, d0 + w, 9, H, s.trim)
		elseif blank or open < 3 then
			panel("Wall", o0, o1, 0, H, s.wall)
		else
			local sill, top
			if storeyIndex == 0 and s.shopfront then
				sill, top = 1, H - 2.5
			elseif s.style == "curtain" then
				sill, top = 1, H - 1.5
			elseif s.style == "warehouse" then
				sill, top = H - 4, H - 1
			else
				sill, top = 3, math.min(H - 3, 8.5)
			end
			panel("Wall", o0, o1, 0, sill, s.wall)
			panel("Glass", o0, o1, sill, top, s.glass, Enum.Material.Glass, 0.4, glassProps)
			panel("Lintel", o0, o1, top, H, s.trim)
		end
	end
	local e = length / 2
	panel("Pier", e - J, e, 0, H, s.wall)
end

function Kit.building(parent: Instance, spec: Spec): Model
	local s: any = table.clone(spec)
	s.storey = s.storey or 12
	s.doors = s.doors or { "S" }
	s.blank = s.blank or {}
	s.bay = s.bay or 10
	s.wall = s.wall or "b8b2a7"
	s.trim = s.trim or "8c8579"
	s.glass = s.glass or "6f8fa6"
	s.material = s.material or Enum.Material.Concrete
	if s.enterable == nil then s.enterable = true end
	if not s.enterable then s.doors = {} end
	local H, T, F = s.storey, Kit.WALL, s.floors
	local x, z, W, D = s.x, s.z, s.width, s.depth
	assert(W >= 8 and D >= 8 and F >= 1, s.name .. ": too small")

	local model = Instance.new("Model")
	model.Name = s.name
	local base = Kit.GROUND + 0.4
	local foundation = Kit.part(model, "Foundation", Vector3.new(W, 0.4, D), Vector3.new(x, Kit.GROUND + 0.2, z), s.trim)
	foundation:AddTag("Ground")
	model.PrimaryPart = foundation

	local walls = {
		N = { mid = Vector3.new(x, 0, z - D / 2 + T / 2), along = Vector3.xAxis, length = W },
		S = { mid = Vector3.new(x, 0, z + D / 2 - T / 2), along = Vector3.xAxis, length = W },
		W = { mid = Vector3.new(x - W / 2 + T / 2, 0, z), along = Vector3.zAxis, length = D - 2 * T },
		E = { mid = Vector3.new(x + W / 2 - T / 2, 0, z), along = Vector3.zAxis, length = D - 2 * T },
	}
	for k = 0, F - 1 do
		local y0 = base + k * H
		for side, w in walls do
			wallRun(model, s, side, w.mid, w.along, w.length, y0, k, k == 0 and table.find(s.doors, side) ~= nil)
		end
	end

	-- floors, roof and a stair core in the north-west corner
	local ix0, ix1 = x - W / 2 + T, x + W / 2 - T
	local iz0, iz1 = z - D / 2 + T, z + D / 2 - T
	local SW, SL = 5, H + 2
	local canStair = s.enterable and F > 1 and (ix1 - ix0) >= SW + 6 and (iz1 - iz0) >= SL + 5
	local stairUp = math.min(s.stairFloors or (F - 1), F - 1)
	local function slab(name: string, a0: number, a1: number, b0: number, b1: number, yTop: number)
		if a1 - a0 < 0.05 or b1 - b0 < 0.05 then return end
		Kit.part(model, name, Vector3.new(a1 - a0, 1, b1 - b0), Vector3.new((a0 + a1) / 2, yTop - 0.5, (b0 + b1) / 2), s.trim)
	end
	for i = 1, F do
		local yTop = base + i * H
		if i < F and canStair and i - 1 < stairUp then
			slab("Floor", ix0 + SW, ix1, iz0, iz1, yTop)
			slab("Floor", ix0, ix0 + SW, iz0 + SL, iz1, yTop)
		else
			slab(if i == F then "Roof" else "Floor", ix0, ix1, iz0, iz1, yTop)
		end
	end
	if canStair then
		local steps = math.round(H)
		local rise, run = H / steps, SL / steps
		for k = 0, stairUp - 1 do
			local y0 = base + k * H
			for t = 1, steps do
				local cz = iz0 + SL - (t - 0.5) * run
				Kit.part(model, "Step", Vector3.new(SW, rise, run), Vector3.new(ix0 + SW / 2, y0 + (t - 0.5) * rise, cz), s.trim)
			end
		end
	end
	local top = base + F * H
	local ph = s.parapet or 2.5
	if ph > 0 then
		for _, w in walls do
			Kit.part(model, "Parapet", Vector3.new(w.length, ph, T), frameFor(w.mid + Vector3.new(0, top + ph / 2, 0), w.along), s.trim)
		end
	end

	-- Invisible marker part: spots for NPCs later. Not breakable.
	local spots = Kit.prop(model, "Spots", Vector3.new(1, 1, 1), Vector3.new(x, base + 0.5, z), "ffffff", Enum.Material.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local outward = { N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), E = Vector3.new(1, 0, 0), W = Vector3.new(-1, 0, 0) }
	for _, side in s.doors do
		local w = walls[side]
		local n = math.max(1, math.round((w.length - 1) / s.bay))
		local bayLen = (w.length - 1) / n
		local a = -w.length / 2 + math.floor(n / 2) * bayLen
		local doorMid = w.mid + w.along * (a + 1 + (bayLen - 1) / 2)
		local att = Instance.new("Attachment")
		att.Name = "Entrance" .. side
		att.Parent = spots
		att.WorldCFrame = CFrame.lookAt(doorMid + outward[side] * 3 + Vector3.new(0, base, 0), doorMid + Vector3.new(0, base, 0))
		if s.sign and side == s.doors[1] then
			Kit.sign(model, s.sign, CFrame.lookAt(doorMid + outward[side] * 0.8 + Vector3.new(0, base + 10.5, 0), doorMid + outward[side] * 2 + Vector3.new(0, base + 10.5, 0)), math.min(bayLen + 4, 16), s.trim, "ffffff")
		end
	end
	for i = 0, F - 1 do
		local att = Instance.new("Attachment")
		att.Name = "Floor" .. i
		att.Parent = spots
		att.WorldPosition = Vector3.new((ix0 + SW + ix1) / 2, base + i * H, (iz0 + iz1) / 2)
	end

	model:SetAttribute("Use", s.use or "building")
	model:SetAttribute("Floors", F)
	model:SetAttribute("Storey", H)
	model:SetAttribute("Enterable", s.enterable)
	model:SetAttribute("Doors", table.concat(s.doors, ","))
	model:SetAttribute("Kit", "DestructibleKit v1")
	model.Parent = parent
	return model
end

-- The lot model for grid cell (column 1-8 west to east, row 1-8 north to south).
function Kit.lot(col: number, row: number): (Model, Vector3)
	local lot = workspace:WaitForChild("City"):FindFirstChild(`Lot_{col}_{row}`) :: Model
	assert(lot, `no Lot_{col}_{row}`)
	return lot, Vector3.new((col - 4.5) * 250, 0, (row - 4.5) * 250)
end

-- Removes everything in a lot except its Sidewalk (originals are backed up in
-- ServerStorage.MapBackup_2026_12_16).
function Kit.clearLot(lot: Model)
	for _, c in lot:GetChildren() do
		if c.Name ~= "Sidewalk" then c:Destroy() end
	end
end

-- Checks a lot or building. Returns a short report string.
function Kit.audit(container: Instance, centre: Vector3?): string
	local parts, untagged, overlaps, outside = 0, 0, 0, 0
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { container }
	for _, p in container:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Sidewalk" then
			parts += 1
			local breakable = p:HasTag(Kit.TAG)
			if not breakable and p.Name ~= "Spots" then untagged += 1 end
			if breakable then
				if not p:IsA("Part") then overlaps += 1000 end
				local inner = p.Size - Vector3.new(0.1, 0.1, 0.1)
				if inner.X > 0 and inner.Y > 0 and inner.Z > 0 then
					for _, o in workspace:GetPartBoundsInBox(p.CFrame, inner, params) do
						if o ~= p and o:HasTag(Kit.TAG) then overlaps += 1 end
					end
				end
			end
			if centre then
				local d = p.Position - centre
				local cf, hs = p.CFrame, p.Size / 2
				local ex = math.abs(cf.RightVector.X) * hs.X + math.abs(cf.UpVector.X) * hs.Y + math.abs(cf.LookVector.X) * hs.Z
				local ez = math.abs(cf.RightVector.Z) * hs.X + math.abs(cf.UpVector.Z) * hs.Y + math.abs(cf.LookVector.Z) * hs.Z
				if math.abs(d.X) + ex > Kit.LOT_HALF + 0.5 or math.abs(d.Z) + ez > Kit.LOT_HALF + 0.5 then
					if p:HasTag(Kit.TAG) then outside += 1 end
				end
			end
		end
	end
	return `parts={parts} props={untagged} overlappingPairs={overlaps // 2} breakableOutsideLot={outside}`
end

return Kit
