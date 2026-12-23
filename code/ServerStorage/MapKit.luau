-- Studio tool for finishing the map: shared furniture, street and outside pieces.
-- The game never runs this. Load it fresh every time:
--   local K = require(game.ServerStorage.MapKit:Clone())
--
-- HOW PLACING WORKS
--   K.put(parent, "Sofa", cframe, { main = "aa5533" })  -> Model
--   Every piece has an Anchor:
--     "back"   the cframe is the middle of its BACK edge on the floor and looks out
--              into the room. So it goes straight onto a wall point.
--     "centre" the cframe is the middle of its footprint on the floor.
--   LookVector is always the piece's front.
--   Options every piece knows: main, accent, wood (hex colours). Many take w (width).
--   K.list() prints every piece with its size.
--
-- ROOMS
--   local R = K.room(building, floor)      floor 0 is the ground floor
--   R:wall("N", offset, up)                a point on the inside of a wall, looking in.
--                                          offset is +X on N/S walls and +Z on E/W walls,
--                                          measured from the middle of the building.
--   R:at(dx, dz, degrees, up)              a point on the floor from the middle.
--                                          0 looks north (-Z), 90 west, 180 south, -90 east.
--   R:put("Sofa", R:wall("E", 3), opts)    places into building.Fitout
--   R:marker(kind, cframe, attributes)     extra marker
--   K.door(building, "E", { style = "single" })   door pieces in a doorway, standing open
--   K.outside(building, "E", offset, up)   a point on the outside of a wall, looking out
--   K.audit(building)                      clipping, blocked doors, stairs, walking paths
--
-- Markers get the tag MarkerDraft (not Marker), so the running game ignores them.

local Kit = {}
Kit.items = {}
Kit.DRAFT = "MarkerDraft"

local WALL, BASE_DEFAULT = 1, 1 -- wall thickness, top of a building's foundation
-- A building that starts higher (flats over a shop) has the attribute Base = its lowest floor's y.
local function baseOf(b) return b:GetAttribute("Base") or BASE_DEFAULT end

local COLORS = {
	Area = "7878ff", Spot = "28c88c", Work = "f0aa28", Home = "e66eaa", Safe = "50c8ff",
	Story = "e6463c", Lookout = "c8c8c8", Hazard = "ff7800", Slot = "ffff78",
}

---------------------------------------------------------------- builder
local B = {}
B.__index = B

function B:part(name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	local small = math.max(size.X, size.Y, size.Z) < 1.2 or math.min(size.X, size.Y, size.Z) < 0.12
	p.CanCollide = not small
	p.CanTouch = false
	p.CastShadow = not small
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = self.into
	return p
end

-- y is the BOTTOM of the piece. props.rot = CFrame.Angles(...)
function B:box(name, w, h, d, x, y, z, color, material, props)
	local rot
	if props and props.rot then
		props = table.clone(props)
		rot, props.rot = props.rot, nil
	end
	local cf = self.origin * CFrame.new(x, y + h / 2, z)
	if rot then cf *= rot end
	return self:part(name, Vector3.new(w, h, d), cf, color, material, props)
end

-- upright cylinder
function B:cyl(name, dia, h, x, y, z, color, material, props)
	props = table.clone(props or {})
	props.Shape = Enum.PartType.Cylinder
	return self:part(name, Vector3.new(h, dia, dia), self.origin * CFrame.new(x, y + h / 2, z) * CFrame.Angles(0, 0, math.pi / 2), color, material, props)
end

-- cylinder lying along the front-back line (dir "z") or side to side (dir "x"); y is its middle
function B:rod(name, dia, len, x, y, z, dir, color, material, props)
	props = table.clone(props or {})
	props.Shape = Enum.PartType.Cylinder
	local rot = if dir == "z" then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new()
	return self:part(name, Vector3.new(len, dia, dia), self.origin * CFrame.new(x, y, z) * rot, color, material, props)
end

function B:ball(name, dia, x, y, z, color, material, props)
	props = table.clone(props or {})
	props.Shape = Enum.PartType.Ball
	return self:part(name, Vector3.new(dia, dia, dia), self.origin * CFrame.new(x, y, z), color, material, props)
end

-- A piece that will move one day (door, drawer, fridge door). It is its own model
-- with its pivot on the hinge at (x, y, z). angle = degrees it stands open now.
function B:moving(name, x, y, z, angle, attributes, make)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = self.into
	local before, origin = self.into, self.origin
	self.into = model
	self.origin = origin * CFrame.new(x, y, z)
	make()
	model.WorldPivot = self.origin
	self.into, self.origin = before, origin
	if angle ~= 0 then
		model:PivotTo(model.WorldPivot * CFrame.Angles(0, math.rad(angle), 0))
	end
	model:SetAttribute("Moves", true)
	model:SetAttribute("OpenNow", angle)
	for k, v in attributes or {} do model:SetAttribute(k, v) end
	return model
end

-- Lights are placed but off. LightNight = true tells the later lighting script about them.
function B:light(part, range, brightness, color)
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color = range, brightness, Color3.fromHex(color or "ffe2b4")
	l.Shadows = false
	l.Enabled = false
	l.Parent = part
	part:SetAttribute("LightNight", true)
	return l
end

function B:text(part, face, text, color, font)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	gui.MaxDistance = 250
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.8)
	label.Position = UDim2.fromScale(0.04, 0.1)
	label.BackgroundTransparency = 1
	label.Font = font or Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex(color)
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function marker(parent, kind, cf, attributes, size)
	local folder = parent:FindFirstChild("Markers")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Markers"
		folder.Parent = parent
	end
	size = size or Vector3.new(2, 1, 2)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Material = Enum.Material.SmoothPlastic
	p.Color = Color3.fromHex(COLORS[kind] or "ffffff")
	p.Size = size
	p.CFrame = cf * CFrame.new(0, size.Y / 2, 0)
	p:SetAttribute("Kind", kind)
	for k, v in attributes or {} do p:SetAttribute(k, v) end
	local a = attributes or {}
	p.Name = kind .. "_" .. tostring(a.Activity or a.Role or a.Anchor or a.Name or a.Holds or kind):gsub("%W", "")
	p:AddTag(Kit.DRAFT)
	p.Parent = folder
	return p
end
Kit.marker = marker

-- Where someone stands to use the piece. degrees 0 = looks the way the piece looks,
-- 180 = looks at the piece from the front.
function B:mark(kind, x, z, degrees, attributes, y)
	if self.nomark then return end
	local a = table.clone(attributes)
	for k, v in self.markAttributes or {} do a[k] = v end
	marker(self.model, kind, self.origin * CFrame.new(x, y or 0, z) * CFrame.Angles(0, math.rad(degrees), 0), a)
end

---------------------------------------------------------------- placing
-- def = { anchor = "back"|"centre", hung = true (not on the floor), flat = true (walk over it),
--         make = function(b, o) end }
function Kit.define(name, anchor, make, extra)
	assert(not Kit.items[name], name .. " exists")
	local def = extra or {}
	def.anchor, def.make = anchor, make
	Kit.items[name] = def
end

function Kit.put(parent, name, cf, o)
	local def = Kit.items[name]
	assert(def, "no piece called " .. tostring(name))
	o = o or {}
	local model = Instance.new("Model")
	model.Name = o.name or name
	model:SetAttribute("Piece", name)
	if def.hung or o.hung then model:SetAttribute("Hung", true) end
	if def.flat then model:SetAttribute("Flat", true) end
	if o.on then model:SetAttribute("OnTop", true) end -- stands on another piece
	local b = setmetatable({ model = model, into = model, origin = cf, nomark = o.nomark, markAttributes = o.mark }, B)
	def.make(b, o)
	model.WorldPivot = cf
	model.Parent = parent
	return model
end

function Kit.list()
	local names, out = {}, {}
	for n in Kit.items do table.insert(names, n) end
	table.sort(names)
	for _, n in names do
		local m = Kit.put(nil, n, CFrame.new(), { nomark = true })
		local count, lo, hi = 0, Vector3.one * 1e9, Vector3.one * -1e9
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				count += 1
				local r, s = p.CFrame, p.Size / 2
				local e = Vector3.new(
					math.abs(r.RightVector.X) * s.X + math.abs(r.UpVector.X) * s.Y + math.abs(r.LookVector.X) * s.Z,
					math.abs(r.RightVector.Y) * s.X + math.abs(r.UpVector.Y) * s.Y + math.abs(r.LookVector.Y) * s.Z,
					math.abs(r.RightVector.Z) * s.X + math.abs(r.UpVector.Z) * s.Y + math.abs(r.LookVector.Z) * s.Z)
				lo, hi = lo:Min(p.Position - e), hi:Max(p.Position + e)
			end
		end
		m:Destroy()
		local s = hi - lo
		table.insert(out, string.format("%s  %s  %.1fw %.1fd %.1fh  bottom %.1f  parts %d", n, Kit.items[n].anchor, s.X, s.Z, s.Y, lo.Y, count))
	end
	return table.concat(out, "\n")
end

---------------------------------------------------------------- rooms
local function fitout(building)
	local f = building:FindFirstChild("Fitout")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Fitout"
		f.Parent = building
	end
	return f
end
Kit.fitout = fitout

local Room = {}
Room.__index = Room

function Kit.room(building, floor)
	local f = building.PrimaryPart
	local H = building:GetAttribute("Storey")
	local steps = 0
	local stairs -- {x0,x1,z0,z1} of the stairs that touch this floor
	for _, p in building:GetChildren() do
		if p.Name == "Step" then
			local k = math.floor((p.Position.Y - baseOf(building)) / H)
			if k == floor or k == floor - 1 then
				steps += 1
				local x, z, sx, sz = p.Position.X, p.Position.Z, p.Size.X / 2, p.Size.Z / 2
				stairs = stairs or { x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9 }
				stairs.x0, stairs.x1 = math.min(stairs.x0, x - sx), math.max(stairs.x1, x + sx)
				stairs.z0, stairs.z1 = math.min(stairs.z0, z - sz), math.max(stairs.z1, z + sz)
			end
		end
	end
	return setmetatable({
		building = building, floor = floor, height = H - 1, stairs = stairs,
		cx = f.Position.X, cz = f.Position.Z, y = baseOf(building) + floor * H,
		x0 = f.Position.X - f.Size.X / 2 + WALL, x1 = f.Position.X + f.Size.X / 2 - WALL,
		z0 = f.Position.Z - f.Size.Z / 2 + WALL, z1 = f.Position.Z + f.Size.Z / 2 - WALL,
	}, Room)
end

function Room:wall(side, offset, up)
	offset, up = offset or 0, up or 0
	local y = self.y + up
	if side == "N" then return CFrame.new(self.cx + offset, y, self.z0) * CFrame.Angles(0, math.pi, 0) end
	if side == "S" then return CFrame.new(self.cx + offset, y, self.z1) end
	if side == "W" then return CFrame.new(self.x0, y, self.cz + offset) * CFrame.Angles(0, -math.pi / 2, 0) end
	return CFrame.new(self.x1, y, self.cz + offset) * CFrame.Angles(0, math.pi / 2, 0)
end

function Room:at(dx, dz, degrees, up)
	return CFrame.new(self.cx + dx, self.y + (up or 0), self.cz + dz) * CFrame.Angles(0, math.rad(degrees or 0), 0)
end

function Room:put(name, cf, o)
	local folder = fitout(self.building)
	local floorName = "Floor" .. self.floor
	local f = folder:FindFirstChild(floorName)
	if not f then
		f = Instance.new("Folder")
		f.Name = floorName
		f.Parent = folder
	end
	return Kit.put(f, name, cf, o)
end

function Room:marker(kind, cf, attributes, size)
	return marker(fitout(self.building), kind, cf, attributes, size)
end

-- An Area marker over the whole floor.
function Room:area(name, areaType, attributes)
	local a = table.clone(attributes or {})
	a.Name, a.Type, a.Inside = name, areaType, true
	return self:marker("Area", CFrame.new(self.cx, self.y, self.cz), a, Vector3.new(self.x1 - self.x0, self.height, self.z1 - self.z0))
end

-- Breakable inside wall. along = "x" or "z"; at = where it stands on the other axis (offset
-- from the middle); from/to = its ends (offsets). gaps = { {centre, width}, ... } doorways, 8 high.
function Room:partition(along, at, from, to, gaps, color, material)
	local folder = fitout(self.building)
	gaps = table.clone(gaps or {})
	table.sort(gaps, function(a, b) return a[1] < b[1] end)
	local low = if along == "x" then self.x0 - self.cx else self.z0 - self.cz
	local high = if along == "x" then self.x1 - self.cx else self.z1 - self.cz
	from, to = math.max(from, low + 0.05), math.min(to, high - 0.05) -- leaves room for paint
	local function piece(a, b, lo, hi)
		if b - a < 0.05 then return end
		local mid, len = (a + b) / 2, b - a
		local p = Instance.new("Part")
		p.Name = "InnerWall"
		p.Anchored = true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Color = Color3.fromHex(color or "d6cbb8")
		p.Material = material or Enum.Material.SmoothPlastic
		local y = self.y + (lo + hi) / 2
		if along == "x" then
			p.Size = Vector3.new(len, hi - lo, 0.6)
			p.Position = Vector3.new(self.cx + mid, y, self.cz + at)
		else
			p.Size = Vector3.new(0.6, hi - lo, len)
			p.Position = Vector3.new(self.cx + at, y, self.cz + mid)
		end
		p:AddTag("Destroyable")
		p.Parent = folder
	end
	local a = from
	for _, g in gaps do
		piece(a, g[1] - g[2] / 2, 0, self.height)
		piece(g[1] - g[2] / 2, g[1] + g[2] / 2, 8, self.height)
		a = g[1] + g[2] / 2
	end
	piece(a, to, 0, self.height)
end

-- Thin floor covering (wood, tiles, carpet). It never blocks anything. Cut round the stairs.
function Room:floorCover(color, material)
	local folder = fitout(self.building)
	local function lay(x0, x1, z0, z1)
		if x1 - x0 < 0.1 or z1 - z0 < 0.1 then return end
		local p = Instance.new("Part")
		p.Name = "FloorCover"
		p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, false, false, false
		p.Size = Vector3.new(x1 - x0, 0.06, z1 - z0)
		p.Position = Vector3.new((x0 + x1) / 2, self.y + 0.03, (z0 + z1) / 2)
		p.Color, p.Material = Color3.fromHex(color), material
		p.Parent = folder
	end
	local s = self.stairs
	if s and self.floor > 0 then
		lay(s.x1, self.x1, self.z0, self.z1)
		lay(self.x0, s.x1, s.z1, self.z1)
	else
		lay(self.x0, self.x1, self.z0, self.z1)
	end
end

---------------------------------------------------------------- outside of a building
local OUT = { N = 0, S = math.pi, W = math.pi / 2, E = -math.pi / 2 }

-- A point on the outside of a wall, looking out. Same offsets as Room:wall.
-- up is measured from the foundation's top.
function Kit.outside(building, side, offset, up)
	local f = building.PrimaryPart
	offset = offset or 0
	local at = f.Position
	local x, z = at.X, at.Z
	if side == "N" then x, z = x + offset, z - f.Size.Z / 2
	elseif side == "S" then x, z = x + offset, z + f.Size.Z / 2
	elseif side == "W" then x, z = x - f.Size.X / 2, z + offset
	else x, z = x + f.Size.X / 2, z + offset end
	return CFrame.new(x, baseOf(building) + (up or 0), z) * CFrame.Angles(0, OUT[side], 0)
end

-- Middle of a doorway at the floor, in the middle of the wall, looking out.
function Kit.doorway(building, side)
	local spots = building:FindFirstChild("Spots")
	local att = spots and spots:FindFirstChild("Entrance" .. side)
	assert(att, building.Name .. " has no door on " .. side)
	local out = CFrame.Angles(0, OUT[side], 0)
	local p = att.WorldPosition - out.LookVector * 3
	return CFrame.new(p.X, baseOf(building), p.Z) * out
end

function Kit.door(building, side, o)
	return Kit.put(fitout(building), "Door", Kit.doorway(building, side), o)
end

-- Adds the missing stairs from floor `from` to the one above (same corner as the others).
function Kit.addStairs(building, from)
	local f = building.PrimaryPart
	local H = building:GetAttribute("Storey")
	local R = Kit.room(building, from)
	local yTop = baseOf(building) + (from + 1) * H
	local slab
	for _, p in building:GetChildren() do
		if p.Name == "Floor" and math.abs(p.Position.Y + 0.5 - yTop) < 0.1 then
			assert(not slab, "floor above already has a hole")
			slab = p
		end
	end
	assert(slab, "no floor above")
	local SW, SL = 5, H + 2
	local function piece(name, size, at)
		local p = slab:Clone()
		p.Name, p.Size, p.Position = name, size, at
		p.Parent = building
	end
	piece("Floor", Vector3.new(R.x1 - R.x0 - SW, 1, R.z1 - R.z0), Vector3.new((R.x0 + SW + R.x1) / 2, yTop - 0.5, (R.z0 + R.z1) / 2))
	piece("Floor", Vector3.new(SW, 1, R.z1 - R.z0 - SL), Vector3.new(R.x0 + SW / 2, yTop - 0.5, (R.z0 + SL + R.z1) / 2))
	local steps = math.round(H)
	local rise, run = H / steps, SL / steps
	for t = 1, steps do
		piece("Step", Vector3.new(SW, rise, run), Vector3.new(R.x0 + SW / 2, baseOf(building) + from * H + (t - 0.5) * rise, R.z0 + SL - (t - 0.5) * run))
	end
	slab:Destroy()
end

---------------------------------------------------------------- windows
-- The rough city has one huge window per bay. These cut the wall into something real.
local function wallPart(building, side, floor, offset, names)
	local f, H = building.PrimaryPart, building:GetAttribute("Storey")
	local onX = side == "N" or side == "S"
	local face = if side == "N" then f.Position.Z - f.Size.Z / 2 + WALL / 2 elseif side == "S" then f.Position.Z + f.Size.Z / 2 - WALL / 2
		elseif side == "W" then f.Position.X - f.Size.X / 2 + WALL / 2 else f.Position.X + f.Size.X / 2 - WALL / 2
	local y0 = baseOf(building) + floor * H
	for _, p in building:GetChildren() do
		if p:IsA("BasePart") and table.find(names, p.Name) then
			local across = if onX then p.Position.Z else p.Position.X
			local along = if onX then p.Position.X - f.Position.X else p.Position.Z - f.Position.Z
			if math.abs(across - face) < 0.3 and p.Position.Y > y0 and p.Position.Y < y0 + H and math.abs(along - offset) < p.Size.X / 2 then
				return p, along, onX, face, y0
			end
		end
	end
	error(string.format("%s: nothing on %s, floor %d, offset %.1f", building.Name, side, floor, offset))
end

local function wallBuilder(building, onX, face)
	local f = building.PrimaryPart
	local pier = building:FindFirstChild("Pier")
	return function(name, a, b, lo, hi, like)
		if b - a < 0.05 or hi - lo < 0.05 then return end
		local src = like or pier
		local p = Instance.new("Part")
		p.Name, p.Anchored = name, true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Color, p.Material, p.Transparency, p.Reflectance, p.CastShadow = src.Color, src.Material, src.Transparency, src.Reflectance, src.CastShadow
		p.Size = Vector3.new(b - a, hi - lo, if name == "Glass" then 0.4 else WALL)
		local m = (a + b) / 2
		p.CFrame = if onX then CFrame.new(f.Position.X + m, (lo + hi) / 2, face) else CFrame.fromMatrix(Vector3.new(face, (lo + hi) / 2, f.Position.Z + m), Vector3.zAxis, Vector3.yAxis)
		p:AddTag("Destroyable")
		p.Parent = building
	end
end

-- Replaces the window at `offset` with smaller ones. windows = { {centre, width}, ... } in wall
-- offsets (same as Room:wall). An empty list bricks it up.
function Kit.recut(building, side, floor, offset, windows)
	local glass, along, onX, face = wallPart(building, side, floor, offset, { "Glass" })
	local make = wallBuilder(building, onX, face)
	local a, stop = along - glass.Size.X / 2, along + glass.Size.X / 2
	local lo, hi = glass.Position.Y - glass.Size.Y / 2, glass.Position.Y + glass.Size.Y / 2
	windows = table.clone(windows)
	table.sort(windows, function(p, q) return p[1] < q[1] end)
	for _, w in windows do
		local l, r = w[1] - w[2] / 2, w[1] + w[2] / 2
		assert(l >= a - 0.01 and r <= stop + 0.01, "window does not fit in the old one")
		make("Wall", a, l, lo, hi)
		make("Glass", l, r, lo, hi, glass)
		a = r
	end
	make("Wall", a, stop, lo, hi)
	glass:Destroy()
end

-- Cuts a new window into a solid full-height wall.
function Kit.cutWindow(building, side, floor, offset, width, sill, top)
	local wall, along, onX, face, y0 = wallPart(building, side, floor, offset, { "Wall" })
	local like
	for _, p in building:GetChildren() do if p.Name == "Glass" then like = p break end end
	local make = wallBuilder(building, onX, face)
	local a, b = along - wall.Size.X / 2, along + wall.Size.X / 2
	local l, r = offset - width / 2, offset + width / 2
	local lo, hi = wall.Position.Y - wall.Size.Y / 2, wall.Position.Y + wall.Size.Y / 2
	local s, t = y0 + (sill or 3), y0 + (top or 8.5)
	assert(l >= a and r <= b and lo <= s and hi >= t, "no room for that window")
	make("Wall", a, l, lo, hi, wall)
	make("Wall", r, b, lo, hi, wall)
	make("Wall", l, r, lo, s, wall)
	make("Glass", l, r, s, t, like)
	make("Wall", l, r, t, hi, wall)
	wall:Destroy()
end

-- Makes the light blocks over windows and doors match the wall (or any colour you give).
function Kit.trim(building, color, material)
	local pier = building:FindFirstChild("Pier")
	for _, p in building:GetChildren() do
		if p.Name == "Lintel" then
			p.Color = if color then Color3.fromHex(color) else pier.Color
			p.Material = material or pier.Material
		end
	end
end

-- Paints the inside of the outer walls (homes, offices, clinics). Thin and breakable.
-- Call it after recut, cutWindow, addStairs and partition.
function Room:paint(color, material)
	local folder = fitout(self.building)
	local list = {}
	for _, p in self.building:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Wall" or p.Name == "Pier" or p.Name == "Lintel") then table.insert(list, p) end
	end
	-- stairs and inner walls must stop at the paint: breakable parts never overlap
	local cut = self.building:GetDescendants()
	for _, p in cut do
		if p:IsA("BasePart") and (p.Name == "Step" or p.Name == "InnerWall") and p.Position.Y > self.y and p.Position.Y < self.y + self.height + 1 then
			local ax, bx = math.max(p.Position.X - p.Size.X / 2, self.x0 + 0.05), math.min(p.Position.X + p.Size.X / 2, self.x1 - 0.05)
			local az, bz = math.max(p.Position.Z - p.Size.Z / 2, self.z0 + 0.05), math.min(p.Position.Z + p.Size.Z / 2, self.z1 - 0.05)
			p.Size = Vector3.new(bx - ax, p.Size.Y, bz - az)
			p.Position = Vector3.new((ax + bx) / 2, p.Position.Y, (az + bz) / 2)
		end
	end
	-- the edge of the floor above shows in a stairwell: carry the paint up past it
	local s, up = self.stairs, false
	for _, p in cut do
		if p.Name == "Step" and p.Position.Y > self.y and p.Position.Y < self.y + self.height + 1 then up = true break end
	end
	if s and up then
		for _, side in { "N", "W" } do
			local q = Instance.new("Part")
			q.Name, q.Anchored, q.CanCollide, q.CanTouch, q.CastShadow = "Paint", true, false, false, false
			q.Color, q.Material = Color3.fromHex(color), material or Enum.Material.SmoothPlastic
			local y = self.y + self.height + 0.5
			if side == "N" then
				q.Size = Vector3.new(5, 1, 0.05)
				q.Position = Vector3.new(self.x0 + 2.5, y, self.z0 + 0.025)
			else
				q.Size = Vector3.new(0.05, 1, s.z1 - self.z0 - 0.05)
				q.Position = Vector3.new(self.x0 + 0.025, y, (self.z0 + 0.05 + s.z1) / 2)
			end
			q:AddTag("Destroyable")
			q.Parent = folder
		end
	end
	local f = self.building.PrimaryPart
	for _, p in list do
		local lo, hi = math.max(p.Position.Y - p.Size.Y / 2, self.y), math.min(p.Position.Y + p.Size.Y / 2, self.y + self.height)
		if hi - lo < 0.1 then continue end
		local r = p.CFrame.RightVector
		local onX = math.abs(r.X) > 0.5
		local mid, half = if onX then p.Position.X else p.Position.Z, p.Size.X / 2
		local a = math.max(mid - half, if onX then self.x0 else self.z0 + 0.05)
		local b = math.min(mid + half, if onX then self.x1 else self.z1 - 0.05)
		if b - a < 0.05 then continue end
		local q = Instance.new("Part")
		q.Name, q.Anchored, q.CanCollide, q.CanTouch, q.CastShadow = "Paint", true, false, false, false
		q.Color, q.Material = Color3.fromHex(color), material or Enum.Material.SmoothPlastic
		if onX then
			q.Size = Vector3.new(b - a, hi - lo, 0.05)
			q.Position = Vector3.new((a + b) / 2, (lo + hi) / 2, if p.Position.Z < f.Position.Z then self.z0 + 0.025 else self.z1 - 0.025)
		else
			q.Size = Vector3.new(0.05, hi - lo, b - a)
			q.Position = Vector3.new(if p.Position.X < f.Position.X then self.x0 + 0.025 else self.x1 - 0.025, (lo + hi) / 2, (a + b) / 2)
		end
		q:AddTag("Destroyable")
		q.Parent = folder
	end
end

-- The rough city's stairs end in a step one stud deep against the wall, which NPC paths can't
-- get off. This gives every flight a top landing 3 deep. Safe to call twice.
function Kit.fixStairs(building)
	local H = building:GetAttribute("Storey")
	local f = building.PrimaryPart
	local z0 = f.Position.Z - f.Size.Z / 2 + WALL
	local flights = {}
	for _, p in building:GetChildren() do
		if p.Name == "Step" then
			local k = math.floor((p.Position.Y - baseOf(building)) / H)
			flights[k] = flights[k] or {}
			table.insert(flights[k], p)
		end
	end
	for _, steps in flights do
		table.sort(steps, function(a, b) return a.Position.Y < b.Position.Y end)
		local n = #steps
		local foot = z0 + H + 2
		local run = (H + 2 - 3) / (n - 1)
		local pad = if steps[n].Position.Z - steps[n].Size.Z / 2 > z0 + 0.02 then 0.05 else 0
		for t, p in steps do
			local south = foot - (t - 1) * run
			local north = if t == n then z0 + pad else south - run
			p.Size = Vector3.new(p.Size.X, p.Size.Y, south - north)
			p.Position = Vector3.new(p.Position.X, p.Position.Y, (south + north) / 2)
		end
	end
end

-- Railing round the stairwell of an upper floor. The way off the stairs stays open.
function Room:stairRail(color)
	local s = self.stairs
	if not s or self.floor == 0 then return end
	local up = false
	for _, p in self.building:GetChildren() do
		if p.Name == "Step" and p.Position.Y > self.y and p.Position.Y < self.y + self.height then up = true break end
	end
	local from = s.z0 + 4.5
	self:put("StairRail", CFrame.new(s.x1 + 0.12, self.y, (from + s.z1) / 2) * CFrame.Angles(0, math.pi / 2, 0), { w = s.z1 - from, main = color })
	if not up then
		self:put("StairRail", CFrame.new((s.x0 + s.x1) / 2, self.y, s.z1 + 0.12), { w = s.x1 - s.x0, main = color })
	end
end

---------------------------------------------------------------- checking
local function pieceOf(p, root)
	local m = p
	while m and m ~= root do
		if m:IsA("Model") and m:GetAttribute("Piece") then return m end
		m = m.Parent
	end
	return nil
end
Kit.pieceOf = pieceOf

-- Lists clipping between pieces, pieces in walls, things floating, tall things in front of
-- windows, and markers nobody can walk to. An empty report is what you want.
function Kit.audit(building)
	local out = {}
	local fit = building:FindFirstChild("Fitout")
	if not fit then return building.Name .. ": no Fitout" end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { building }
	local count, seen, pieces = 0, {}, {}
	for _, p in fit:GetDescendants() do
		if p:IsA("BasePart") and not p:HasTag(Kit.DRAFT) then
			count += 1
			local m = pieceOf(p, fit)
			if m then pieces[m] = pieces[m] or {} table.insert(pieces[m], p) end
			local inner = p.Size - Vector3.one * 0.12
			inner = inner:Max(Vector3.one * 0.02)
			if p.Name ~= "FloorCover" and p.Name ~= "Paint" then
				for _, q in workspace:GetPartBoundsInBox(p.CFrame, inner, params) do
					if q ~= p and not q:HasTag(Kit.DRAFT) and q.Name ~= "FloorCover" and q.Name ~= "Paint" and q.Name ~= "Spots" then
						local n = pieceOf(q, fit)
						if n ~= m or m == nil then
							local a, b = m and m.Name or p.Name, n and n.Name or q.Name
							if m and n and (m:GetAttribute("Flat") or n:GetAttribute("Flat") or (m:GetAttribute("Outside") and n:GetAttribute("Outside"))) then continue end
							local key = if a < b then a .. " x " .. b else b .. " x " .. a
							if not seen[key] then
								seen[key] = true
								table.insert(out, string.format("CLIP %s (%s / %s at %.1f,%.1f,%.1f)", key, p.Name, q.Name, p.Position.X, p.Position.Y, p.Position.Z))
							end
						end
					end
				end
			end
		end
	end
	for _, p in fit:GetChildren() do
		if p.Name == "Paint" then
			for _, q in workspace:GetPartBoundsInBox(p.CFrame, p.Size - Vector3.one * 0.02, params) do
				if q ~= p and q:HasTag("Destroyable") and not seen.paint then
					seen.paint = true
					table.insert(out, "PAINT overlaps " .. q.Name .. " at " .. tostring(p.Position))
				end
			end
		end
	end
	-- floating, and tall pieces in front of glass
	for m, parts in pieces do
		local low, high, lowPart = 1e9, -1e9, nil
		for _, p in parts do
			local r, s = p.CFrame, p.Size / 2
			local e = math.abs(r.RightVector.Y) * s.X + math.abs(r.UpVector.Y) * s.Y + math.abs(r.LookVector.Y) * s.Z
			if p.Position.Y - e < low then low, lowPart = p.Position.Y - e, p end
			high = math.max(high, p.Position.Y + e)
		end
		if not m:GetAttribute("Hung") and not m:GetAttribute("Outside") then
			local under = false
			for _, q in workspace:GetPartBoundsInBox(CFrame.new(lowPart.Position.X, low - 0.1, lowPart.Position.Z), Vector3.new(0.2, 0.3, 0.2)) do
				if q ~= lowPart and pieceOf(q, fit) ~= m and not q:HasTag(Kit.DRAFT) then under = true end
			end
			if not under then table.insert(out, string.format("FLOATING %s bottom at %.2f (%.1f, %.1f)", m.Name, low, lowPart.Position.X, lowPart.Position.Z)) end
		end
		if Kit.items[m:GetAttribute("Piece")] and Kit.items[m:GetAttribute("Piece")].anchor == "back" and not m:GetAttribute("Outside") and high - low > 1.5 and m:GetAttribute("Piece") ~= "Curtains" then
			local back = m.WorldPivot
			for _, q in workspace:GetPartBoundsInBox(CFrame.new(back.Position.X, (low + high) / 2, back.Position.Z), Vector3.new(1.4, high - low - 0.2, 1.4), params) do
				if q.Name == "Glass" and q.Parent == building and high > math.max(q.Position.Y - q.Size.Y / 2 + 0.6, baseOf(building) + math.floor((low - baseOf(building) + 0.5) / building:GetAttribute("Storey")) * building:GetAttribute("Storey") + 4.7) then
					table.insert(out, "WINDOW blocked by " .. m.Name)
					break
				end
			end
		end
	end
	-- walking: flood each floor from its doors and stairs with a 2-wide body
	local reachable = {}
	for floor = 0, building:GetAttribute("Floors") - 1 do
		local R = Kit.room(building, floor)
		local marks = {}
		for _, p in fit:GetDescendants() do
			if p:IsA("BasePart") and p:HasTag(Kit.DRAFT) and not ({ Area = 1, Slot = 1, Hazard = 1 })[p:GetAttribute("Kind")] then
				local y = p.Position.Y - p.Size.Y / 2
				if y > R.y - 1 and y < R.y + R.height then table.insert(marks, p) end
			end
		end
		if #marks == 0 then continue end
		local nx, nz = math.floor(R.x1 - R.x0), math.floor(R.z1 - R.z0)
		local free, reached, queue = {}, {}, {}
		local solid = OverlapParams.new()
		solid.RespectCanCollide = true
		local function key(i, j) return i * 1000 + j end
		local function pos(i, j) return R.x0 + i + 0.5, R.z0 + j + 0.5 end
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local x, z = pos(i, j)
				local ok = true
				local s = R.stairs
				-- the open hole over the stairs below is not a floor
				if s and x < s.x1 and z < s.z1 then ok = false end
				if ok then
					for _, q in workspace:GetPartBoundsInBox(CFrame.new(x, R.y + 2.9, z), Vector3.new(1.9, 4.2, 1.9), solid) do
						ok = false
						break
					end
				end
				free[key(i, j)] = ok
			end
		end
		local function start(x, z)
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					local a, b = pos(i, j)
					if free[key(i, j)] and not reached[key(i, j)] and (a - x) ^ 2 + (b - z) ^ 2 < 7 then
						reached[key(i, j)] = true
						table.insert(queue, { i, j })
					end
				end
			end
		end
		if floor == 0 then
			for _, a in building.Spots:GetChildren() do
				local side = a.Name:match("^Entrance(%u)$")
				if side then
					local before = #queue
					local d = Kit.doorway(building, side) * CFrame.new(0, 0, 2.5)
					start(d.X, d.Z)
					if #queue == before then table.insert(out, "DOOR " .. side .. " blocked just inside") end
				end
			end
		elseif R.stairs then
			local s = R.stairs
			start(s.x1 + 1.2, s.z0 + 1.5)
			if #queue == 0 then table.insert(out, "STAIRS top blocked on floor " .. floor) end
		end
		local head = 1
		while queue[head] do
			local i, j = queue[head][1], queue[head][2]
			head += 1
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local k = key(i + d[1], j + d[2])
				if i + d[1] >= 0 and j + d[2] >= 0 and i + d[1] < nx and j + d[2] < nz and free[k] and not reached[k] then
					reached[k] = true
					table.insert(queue, { i + d[1], j + d[2] })
				end
			end
		end
		if R.stairs and building:FindFirstChild("Step") then
			-- the foot of the stairs that go up from here
			local up = false
			for _, p in building:GetChildren() do
				if p.Name == "Step" and math.floor((p.Position.Y - baseOf(building)) / building:GetAttribute("Storey")) == floor then up = true break end
			end
			if up then
				local ok = false
				for i = 0, nx - 1 do
					for j = 0, nz - 1 do
						local a, b = pos(i, j)
						if reached[key(i, j)] and (a - (R.stairs.x0 + 2.5)) ^ 2 + (b - (R.stairs.z1 + 1.5)) ^ 2 < 2.6 then ok = true end
					end
				end
				if not ok then table.insert(out, "STAIRS foot can't be reached on floor " .. floor) end
			end
		end
		for _, p in marks do
			local best = 1e9
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					if reached[key(i, j)] then
						local a, b = pos(i, j)
						best = math.min(best, math.sqrt((a - p.Position.X) ^ 2 + (b - p.Position.Z) ^ 2))
					end
				end
			end
			local limit = if p:GetAttribute("Seat") or p:GetAttribute("Activity") == "sleep" then 3.5 else 1.3
			if best > limit then
				table.insert(out, string.format("UNREACHABLE marker %s floor %d at %.1f, %.1f (nearest %.1f)", p.Name, floor, p.Position.X, p.Position.Z, best))
			end
		end
	end
	table.sort(out)
	table.insert(out, 1, string.format("%s: %d parts, %d problems", building.Name, count, #out))
	return table.concat(out, "\n")
end

for _, name in { "Furniture", "Outside" } do
	require(script:WaitForChild(name))(Kit)
end

return Kit
