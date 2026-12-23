--!nonstrict
-- The hero profile's mask, as a solid low-poly head made of wedges, for a
-- ViewportFrame. Half the face is written down; the other half is its mirror.
-- Units are the mockup's (100 across, y down); 10 of them to a stud.
-- Mockup: mockups/hero-profile.html. Used by ProfileScreen.

local Mask = {}

Mask.LEVELS = {
	{ name = "Lifeline", line = "When it goes wrong, they look for you.", a = { 255, 226, 138 }, b = { 255, 226, 138 }, eye = { 255, 253, 242 }, gap = 0, tilt = 0, rays = 1, gone = {} },
	{ name = "Guardian", line = "The Row sleeps a little better.", a = { 134, 196, 240 }, b = { 134, 196, 240 }, eye = { 238, 248, 255 }, gap = 0, tilt = 0, rays = 0, gone = {} },
	{ name = "Wildcard", line = "Nobody is sure about you.", a = { 226, 222, 212 }, b = { 120, 118, 128 }, eye = { 27, 28, 34 }, gap = 0.4, tilt = 0, rays = 0, gone = {} },
	{ name = "Menace", line = "They cross the street now.", a = { 214, 72, 56 }, b = { 190, 54, 48 }, eye = { 255, 217, 160 }, gap = 2.2, tilt = 4, rays = 0, gone = {} },
	{ name = "Too Far Gone", line = "There's no way back.", a = { 112, 106, 124 }, b = { 92, 84, 102 }, eye = { 255, 59, 42 }, gap = 3.6, tilt = 5, rays = 0, gone = { 14, 17, 19, 22, 26 } },
}

-- Corners of the left half: x, y, how far it sticks out.
local POINTS = {
	top = { 50, 18, 12 }, brow = { 30, 14, 9 }, temple = { 12, 26, -4 }, side = { 10, 46, -14 }, cheek = { 20, 66, -4 }, jaw = { 36, 80, 6 }, chin = { 50, 88, 12 },
	bridge = { 50, 44, 20 }, tip = { 50, 60, 30 }, e1 = { 22, 42, -2 }, e2 = { 32, 37, 9 }, e3 = { 43, 45, 14 }, e4 = { 33, 50, 10 },
}
-- Three corners and how light that piece is.
local PIECES = {
	{ "top", "brow", "e2", 1 }, { "top", "e2", "e3", 0.86 }, { "top", "e3", "bridge", 0.94 }, { "brow", "temple", "e2", 0.92 }, { "temple", "e1", "e2", 0.78 },
	{ "temple", "side", "e1", 0.7 }, { "side", "cheek", "e1", 0.62 }, { "e1", "cheek", "e4", 0.74 }, { "e4", "cheek", "jaw", 0.6 }, { "e4", "jaw", "tip", 0.7 },
	{ "e3", "e4", "tip", 0.84 }, { "e3", "tip", "bridge", 0.98 }, { "jaw", "chin", "tip", 0.56 },
}
Mask.COUNT = #PIECES * 2

-- The same loose numbers for each piece every time.
Mask.seeds = {}
for i = 0, Mask.COUNT - 1 do
	Mask.seeds[i + 1] = (math.sin(i * 91.7) * 43758.5) % 1
end

local function lerp(a, b, x)
	return a + (b - a) * x
end

local function wedge(parent, color)
	local part = Instance.new("WedgePart")
	part.Anchored, part.CastShadow = true, false
	part.Material, part.Color = Enum.Material.SmoothPlastic, color
	part.Parent = parent
	return part
end

-- A triangle from two wedges. Returns { { part, cframe }, { part, cframe } }.
local function triangle(parent, a, b, c, color)
	local ab, ac, bc = b - a, c - a, c - b
	local one, two, three = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if one > two and one > three then
		c, a = a, c
	elseif two > three and two > one then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local height = math.abs(ab:Dot(up))
	local first, second = wedge(parent, color), wedge(parent, color)
	first.Size = Vector3.new(0.05, height + 0.02, math.abs(ab:Dot(back)) + 0.02) -- a hair over, so no light shows through the seams
	second.Size = Vector3.new(0.05, height + 0.02, math.abs(ac:Dot(back)) + 0.02)
	return { { first, CFrame.fromMatrix((a + b) / 2, right, up, back) }, { second, CFrame.fromMatrix((a + c) / 2, -right, up, -back) } }
end

local function stud(x, y, z)
	return Vector3.new((x - 50) / 10, (50 - y) / 10, z / 10)
end

function Mask.new(parent, level)
	local L = Mask.LEVELS[level]
	local self = setmetatable({ level = level, pieces = {}, eyes = {}, rays = {} }, { __index = Mask })
	local model = Instance.new("Model")
	self.model = model
	local points = {}
	for name, p in POINTS do
		points[name] = { p[1], p[2], p[3] }
	end
	points.e2[2] += L.tilt * 0.4 -- worse levels frown
	points.e3[2] += L.tilt
	points.e1[2] -= L.tilt * 0.6

	for half = 0, 1 do
		for _, piece in PIECES do
			local corners, middle = {}, Vector3.zero
			for i = 1, 3 do
				local p = points[piece[i]]
				corners[i] = Vector3.new(if half == 1 then 100 - p[1] else p[1], p[2], p[3])
				middle += corners[i] / 3
			end
			local way = Vector3.new(middle.X - 50, middle.Y - 50, 0).Unit
			local shift = way * L.gap
			for i = 1, 3 do
				local at = corners[i] + shift
				corners[i] = stud(at.X, at.Y, at.Z)
			end
			local normal = (corners[2] - corners[1]):Cross(corners[3] - corners[1]).Unit
			if normal.Z < 0 then
				normal = -normal
			end
			local light = piece[4] * (if half == 1 then 0.9 else 1)
			local base = if half == 1 then L.b else L.a
			local color = { base[1] * light, base[2] * light, base[3] * light }
			table.insert(self.pieces, {
				parts = triangle(model, corners[1], corners[2], corners[3], Color3.fromRGB(color[1], color[2], color[3])),
				way = way, y = middle.Y, normal = normal, color = color,
				center = (corners[1] + corners[2] + corners[3]) / 3,
				gone = table.find(L.gone, #self.pieces + 1) ~= nil,
			})
		end
		local eye = {}
		local corners = {}
		for i, name in { "e1", "e2", "e3", "e4" } do
			local p = points[name]
			corners[i] = stud(if half == 1 then 100 - p[1] else p[1], p[2], p[3] - 1.5)
		end
		local color = Color3.fromRGB(L.eye[1], L.eye[2], L.eye[3])
		for _, set in { { 1, 2, 3 }, { 1, 3, 4 } } do
			for _, made in triangle(model, corners[set[1]], corners[set[2]], corners[set[3]], color) do
				table.insert(eye, made)
			end
		end
		self.eyes[half + 1] = eye
	end
	if L.rays > 0 then
		for i = 0, 11 do
			local angle = i / 12 * math.pi * 2
			local function at(turn, far)
				return stud(50 + math.sin(angle + turn) * far, 50 - math.cos(angle + turn) * far, -16)
			end
			table.insert(self.rays, { way = Vector3.new(math.sin(angle), math.cos(angle), 0),
				parts = triangle(model, at(-0.08, 52), at(0.08, 52), at(0, if i % 2 == 1 then 65 else 72), Color3.fromRGB(255, 226, 138)) })
		end
	end
	model.Parent = parent
	self:pose({})
	return self
end

-- Where the head is: turned (spin) and nodding, in radians, lifted by up (down is more), back in studs.
function Mask.head(spin, nod, up, back)
	return CFrame.new(0, -(up or 0) / 10, -(back or 0)) * CFrame.Angles(-(nod or 0), 0, 0) * CFrame.Angles(0, spin or 0, 0)
end

-- o.head: from Mask.head. o.piece(i, piece): how that piece differs, or nil:
-- { x, y, turn (degrees), seen (0-1), lit (added light), color }. o.eye(side):
-- how lit, 0-1. o.ray(i): how far out, 0-1. o.raysTurn: radians.
function Mask:pose(o)
	local head = o.head or CFrame.identity
	for i, piece in self.pieces do
		local m = if o.piece then o.piece(i, piece) else nil
		local seen = if m and m.seen then m.seen elseif piece.gone then 0 else 1
		local place = head
		if m and (m.x or m.turn) then
			local center = head * piece.center
			place = CFrame.new((m.x or 0) / 10, -(m.y or 0) / 10, 0) * CFrame.new(center) * CFrame.Angles(0, 0, -math.rad(m.turn or 0)) * CFrame.new(-center) * head
		end
		local facing = head:VectorToWorldSpace(piece.normal).Z / piece.normal.Z
		local shade = if facing < 0 then 0.28 else lerp(0.45, 1.15, math.clamp(facing / 1.2, 0, 1)) / lerp(0.45, 1.15, 1 / 1.2)
		local lit = if m and m.lit then m.lit else 0
		local from = if m and m.color then m.color else piece.color
		local color = Color3.fromRGB(math.clamp(from[1] * shade + lit, 0, 255), math.clamp(from[2] * shade + lit, 0, 255), math.clamp(from[3] * shade + lit, 0, 255))
		for _, made in piece.parts do
			made[1].Transparency = 1 - seen
			if seen > 0 then
				made[1].CFrame, made[1].Color = place * made[2], color
			end
		end
	end
	local broken = #Mask.LEVELS[self.level].gone > 0
	for side, eye in self.eyes do
		local seen = if o.eye then o.eye(side) elseif broken and side == 2 then 0 else 1
		for _, made in eye do
			made[1].Transparency, made[1].CFrame = 1 - seen, head * made[2]
		end
	end
	for i, ray in self.rays do
		local out = if o.ray then o.ray(i) else 1
		local place = CFrame.Angles(0, 0, -(o.raysTurn or 0)) * CFrame.new(ray.way * (out - 1) * 3)
		for _, made in ray.parts do
			made[1].Transparency, made[1].CFrame = if out <= 0.02 then 1 else 0, place * made[2]
		end
	end
end

function Mask:hide()
	self:pose({ piece = function() return { seen = 0 } end, eye = function() return 0 end, ray = function() return 0 end })
end

function Mask:destroy()
	self.model:Destroy()
end

-- A see-through viewport looking straight at a mask. reach: how many units it
-- shows from the middle to each edge (50 is the mask alone).
function Mask.view(parent, reach)
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency, view.BorderSizePixel = 1, 0
	view.Ambient, view.LightColor = Color3.new(1, 1, 1), Color3.new(0, 0, 0) -- flat colours: pose shades them
	local camera = Instance.new("Camera")
	camera.CFrame = CFrame.new(0, 0, 17)
	camera.FieldOfView = math.deg(2 * math.atan(reach / 170))
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

return Mask
