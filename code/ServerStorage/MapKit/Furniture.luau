-- Inside pieces. Heights match the diner, shop and your flat so the existing clips fit:
-- chair seat 2.1, stool 2.0, bar stool 2.8, sofa 1.6, bed 2.0, table 3.2, counter 3.4.
local M = Enum.Material
local WOOD, METAL, FABRIC, SMOOTH, GLASS, PLANKS = M.Wood, M.Metal, M.Fabric, M.SmoothPlastic, M.Glass, M.WoodPlanks
local CLEAR = { Transparency = 0.55, CastShadow = false }
local GOODS = { "c8452f", "e0a93a", "4a7f9c", "5f8f4e", "d9d2c0", "8a5a9a", "d97b3d" }

return function(Kit)
	local def = Kit.define
	local function pick(o, i) return (o.goods or GOODS)[(i - 1) % #(o.goods or GOODS) + 1] end
	local function legs(b, w, d, h, z, t, color, material)
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
			b:box("Leg", t, h, t, sx * (w / 2 - t), 0, z + sz * (d / 2 - t), color, material, { CanCollide = false })
		end end
	end

	------------------------------------------------------------ living room
	def("Sofa", "back", function(b, o)
		local w, c = o.w or 7, o.main or "3f5a52"
		b:box("Base", w, 0.9, 3.2, 0, 0.3, -1.7, c, FABRIC)
		local n = if w > 5 then 2 else 1
		for i = 1, n do
			local cw = (w - 1.6) / n
			b:box("Cushion", cw - 0.1, 0.5, 2.4, -w / 2 + 0.8 + cw * (i - 0.5), 1.1, -2.05, o.accent or c, FABRIC)
			b:mark("Home", -w / 2 + 0.8 + cw * (i - 0.5), -2.3, 0, { Activity = "sofa", Seat = true, Anim = "sofa", Capacity = 1 })
		end
		b:box("Back", w, 2.4, 0.9, 0, 1.2, -0.5, c, FABRIC)
		for _, s in { -1, 1 } do b:box("Arm", 0.8, 2.3, 3.2, s * (w / 2 - 0.4), 0, -1.75, c, FABRIC) end
	end)
	def("Armchair", "back", function(b, o)
		local c = o.main or "8a5a3a"
		b:box("Base", 3.4, 0.9, 3, 0, 0.3, -1.6, c, FABRIC)
		b:box("Cushion", 1.9, 0.5, 2.2, 0, 1.1, -1.95, o.accent or c, FABRIC)
		b:box("Back", 3.4, 2.6, 0.9, 0, 1.2, -0.5, c, FABRIC)
		for _, s in { -1, 1 } do b:box("Arm", 0.7, 2.1, 3, s * 1.35, 0, -1.65, c, FABRIC) end
		b:mark("Home", 0, -2.1, 0, { Activity = "sofa", Seat = true, Anim = "sofa" })
	end)
	def("CoffeeTable", "centre", function(b, o)
		b:box("Top", o.w or 4, 0.25, 2, 0, 1.35, 0, o.wood or "6b4a31", WOOD)
		legs(b, o.w or 4, 2, 1.35, 0, 0.25, o.wood or "6b4a31", WOOD)
		b:box("Magazine", 0.9, 0.08, 0.7, -0.7, 1.6, 0.2, o.accent or "b8452f", SMOOTH)
	end)
	def("SideTable", "back", function(b, o)
		b:box("Top", 1.6, 0.2, 1.6, 0, 2, -0.9, o.wood or "6b4a31", WOOD)
		b:box("Body", 1.3, 1.4, 1.3, 0, 0.6, -0.9, o.wood or "6b4a31", WOOD)
		legs(b, 1.4, 1.4, 0.6, -0.9, 0.2, "33251b", WOOD)
	end)
	def("TVStand", "back", function(b, o)
		b:box("Cabinet", 5.4, 1.5, 1.6, 0, 0.2, -0.9, o.wood or "4a3426", WOOD)
		b:box("Plinth", 5, 0.2, 1.3, 0, 0, -0.9, "201a16", WOOD)
		for _, s in { -1, 1 } do b:box("CabinetDoor", 2.5, 1.2, 0.08, s * 1.32, 0.35, -1.73, o.accent or "5e4431", WOOD) end
		b:box("Foot", 1.6, 0.15, 0.7, 0, 1.7, -0.9, "18181a", SMOOTH)
		b:box("TV", 4.4, 2.5, 0.25, 0, 1.85, -0.9, "18181a", SMOOTH)
		b:box("Screen", 4.1, 2.2, 0.06, 0, 2, -1.05, "0d1216", GLASS)
	end)
	def("Bookshelf", "back", function(b, o)
		local w, h, c = o.w or 4, o.h or 7, o.wood or "6b4a31"
		b:box("Back", w, h, 0.15, 0, 0, -0.1, c, WOOD)
		for _, s in { -1, 1 } do b:box("Side", 0.2, h, 1.3, s * (w / 2 - 0.1), 0, -0.82, c, WOOD) end
		local rows = math.floor(h / 1.65)
		for i = 0, rows do b:box("Board", w - 0.4, 0.15, 1.25, 0, math.min(i * (h - 0.15) / rows, h - 0.15), -0.82, c, WOOD) end
		for i = 0, rows - 1 do
			local y, inner = i * (h - 0.15) / rows + 0.15, w - 0.6
			local a = inner * (0.45 + 0.12 * (i % 3))
			b:box("Books", a, 1.05, 0.85, -inner / 2 + a / 2, y, -0.8, pick(o, i + 1), SMOOTH)
			if i % 2 == 0 then b:box("Books", inner * 0.22, 0.85, 0.85, inner / 2 - inner * 0.14, y, -0.8, pick(o, i + 4), SMOOTH) end
		end
	end)
	def("Rug", "centre", function(b, o)
		b:box("Rug", o.w or 8, 0.05, o.d or 6, 0, 0.06, 0, o.main or "7d3b36", FABRIC, { CanCollide = false })
		b:box("RugMiddle", (o.w or 8) - 1.4, 0.05, (o.d or 6) - 1.4, 0, 0.09, 0, o.accent or "c9b48f", FABRIC, { CanCollide = false })
	end, { flat = true })
	def("FloorLamp", "centre", function(b, o)
		b:cyl("Foot", 1.3, 0.15, 0, 0, 0, "26262a", METAL)
		b:cyl("Post", 0.18, 5.2, 0, 0.15, 0, "26262a", METAL)
		b:light(b:cyl("Shade", 1.6, 1.2, 0, 5.1, 0, o.main or "f0dcb0", FABRIC), 16, 0.9)
	end)
	def("TableLamp", "centre", function(b, o)
		b:cyl("Foot", 0.5, 0.7, 0, 0, 0, o.accent or "8a5a3a", SMOOTH)
		b:light(b:cyl("Shade", 0.95, 0.8, 0, 0.7, 0, o.main or "f0dcb0", FABRIC), 12, 0.7)
	end)
	def("Plant", "centre", function(b, o)
		b:cyl("Pot", 1.3, 1.1, 0, 0, 0, o.main or "a65a3a", M.Slate)
		b:cyl("Stem", 0.2, 1, 0, 1.1, 0, "5b4a2f", WOOD)
		b:ball("Leaves", 1.9, 0, 2.7, 0, "4c7a3f", M.Grass, { CanCollide = false })
		b:ball("Leaves", 1.3, 0.5, 3.5, 0.2, "5d8c4a", M.Grass, { CanCollide = false })
	end)
	def("Painting", "back", function(b, o)
		local w, h = o.w or 2.6, o.h or 2
		b:box("Frame", w, h, 0.15, 0, 5, -0.08, o.wood or "3a2a1e", WOOD)
		b:box("Picture", w - 0.4, h - 0.4, 0.06, 0, 5.2, -0.18, o.main or "5b86a0", SMOOTH)
		b:box("Shape", (w - 0.4) * 0.6, (h - 0.4) * 0.45, 0.05, -(w - 0.4) * 0.12, 5.25, -0.22, o.accent or "d9a65a", SMOOTH)
	end, { hung = true })
	def("WallMirror", "back", function(b, o)
		local w, h, y = o.w or 2.4, o.h or 3.4, o.y or 4.4
		b:box("Frame", w, h, 0.15, 0, y, -0.08, o.wood or "8c6a3a", o.metal and METAL or WOOD)
		b:box("Glass", w - 0.3, h - 0.3, 0.05, 0, y + 0.15, -0.18, "b9cdd4", GLASS, { Reflectance = 0.35 })
	end, { hung = true })
	def("Radiator", "back", function(b, o)
		b:box("Pipe", 3.4, 0.2, 0.3, 0, 0.35, -0.45, "b9b4a8", METAL)
		b:box("Pipe", 3.4, 0.2, 0.3, 0, 2.35, -0.45, "b9b4a8", METAL)
		for i = 0, 5 do b:box("Fin", 0.4, 2.3, 0.6, -1.5 + i * 0.6, 0.3, -0.45, o.main or "d8d3c6", METAL) end
		for _, s in { -1, 1 } do b:box("Foot", 0.25, 0.3, 0.5, s * 1.5, 0, -0.45, "b9b4a8", METAL) end
	end)
	def("Curtains", "back", function(b, o)
		local w = o.w or 7
		b:rod("Rail", 0.15, w + 0.8, 0, 9.2, -0.4, "x", "3a2a1e", WOOD)
		for _, s in { -1, 1 } do for i = 0, 2 do
			b:box("Curtain", 0.42, 6.6, if i % 2 == 0 then 0.3 else 0.18, s * (w / 2 - 0.1 - i * 0.42), 2.55, -0.4, o.main or "8a3f3a", FABRIC, { CanCollide = false })
		end end
	end, { hung = true })
	def("CoatRack", "back", function(b, o)
		b:box("Board", 3, 0.5, 0.15, 0, 5.6, -0.08, o.wood or "6b4a31", WOOD)
		for i = -1, 1 do b:box("Hook", 0.12, 0.12, 0.35, i, 5.7, -0.3, "b9bcc0", METAL) end
		b:box("Coat", 1.1, 2.6, 0.4, -1, 3.1, -0.36, o.main or "3a4a5e", FABRIC, { CanCollide = false })
	end, { hung = true })
	def("ToyBox", "back", function(b, o)
		b:box("Box", 2.6, 1.3, 1.6, 0, 0, -0.9, o.main or "4a7f9c", WOOD)
		b:ball("Ball", 0.9, -0.6, 1.55, -0.9, "c8452f", SMOOTH)
		b:box("Block", 0.6, 0.6, 0.6, 0.5, 1.3, -0.8, "e0a93a", SMOOTH)
	end)

	------------------------------------------------------------ eating
	def("Table", "centre", function(b, o)
		local w, d, c = o.w or 4.4, o.d or 4.4, o.wood or "6b4a31"
		b:box("Top", w, 0.3, d, 0, 2.9, 0, c, WOOD)
		legs(b, w - 0.3, d - 0.3, 2.9, 0, 0.35, c, WOOD)
	end)
	def("CafeTable", "centre", function(b, o)
		b:cyl("Foot", 1.8, 0.15, 0, 0, 0, "2c2d30", METAL)
		b:cyl("Post", 0.3, 2.85, 0, 0.15, 0, "2c2d30", METAL)
		b:cyl("Top", 3.4, 0.2, 0, 3, 0, o.main or "d9d2c0", M.Marble)
	end)
	-- centre = the middle of the seat; the back is behind it. Put it 2.1 from a table's edge or less.
	def("Chair", "centre", function(b, o)
		local c = o.wood or "6b4a31"
		b:box("Seat", 1.8, 0.25, 1.8, 0, 1.87, 0, o.main or c, o.main and FABRIC or WOOD)
		legs(b, 1.9, 1.9, 1.87, 0, 0.2, c, WOOD)
		b:box("Back", 1.8, 1.6, 0.2, 0, 2.6, 0.8, o.main or c, o.main and FABRIC or WOOD)
		for _, s in { -1, 1 } do b:box("Post", 0.15, 0.5, 0.15, s * 0.7, 2.12, 0.8, c, WOOD) end
		b:mark(o.kind or "Home", 0, 0, 0, { Activity = o.activity or "eat", Seat = true, Anim = "chair" })
	end)
	def("Stool", "centre", function(b, o)
		local h = o.bar and 2.8 or 2
		b:cyl("Foot", 1.3, 0.12, 0, 0, 0, "55585e", METAL)
		b:cyl("Post", 0.25, h - 0.42, 0, 0.12, 0, "b9bcc0", METAL)
		b:cyl("Seat", 1.6, 0.3, 0, h - 0.3, 0, o.main or "962823", FABRIC)
		b:mark(o.kind or "Spot", 0, 0, 0, { Activity = o.activity or "eat", Seat = true, Anim = "stool" })
	end)
	def("Booth", "centre", function(b, o) -- table in the middle, a bench on each side (front and back)
		local c = o.main or "8f2f2a"
		b:box("Top", 4, 0.2, 2.6, 0, 3, 0, o.accent or "d9d2c0", M.Marble)
		b:box("Post", 0.5, 3, 0.5, 0, 0, 0, "55585e", METAL)
		for _, s in { -1, 1 } do
			b:box("BenchBase", 4, 1.6, 1.7, 0, 0, s * 2.6, o.wood or "4a3426", WOOD)
			b:box("BenchSeat", 4, 0.4, 1.7, 0, 1.6, s * 2.6, c, FABRIC)
			b:box("BenchBack", 4, 4, 0.5, 0, 0, s * 3.7, c, FABRIC)
			b:mark("Spot", 0, s * 2.5, if s > 0 then 0 else 180, { Activity = "eat", Seat = true, Anim = "chair", Capacity = 1 })
		end
	end)

	------------------------------------------------------------ bedroom
	def("Bed", "back", function(b, o)
		local w, c = o.w or 5.6, o.wood or "5b3d28"
		b:box("Headboard", w + 0.4, 3.8, 0.4, 0, 0, -0.25, c, WOOD)
		b:box("Frame", w + 0.4, 1, 8, 0, 0.2, -4.45, c, WOOD)
		b:box("Mattress", w, 0.8, 7.8, 0, 1.2, -4.45, "e8e3d8", FABRIC)
		b:box("Blanket", w + 0.15, 0.14, 5, 0, 2, -5.9, o.main or "8a3f3a", FABRIC)
		b:box("BlanketFold", w + 0.15, 0.16, 0.8, 0, 2, -3, o.accent or "f0ebdc", FABRIC)
		local n = if w > 4 then 2 else 1
		for i = 1, n do b:box("Pillow", 2.1, 0.4, 1.3, (i - (n + 1) / 2) * 2.6, 2, -1.4, "ffffff", FABRIC) end
		-- beside the bed, looking at it. side = "L" or "R" (seen lying down, feet forward)
		local s = if o.side == "L" then -1 else 1
		b:mark("Home", s * (w / 2 + 1.6), -4, s * 90, { Activity = "sleep" })
	end)
	def("Nightstand", "back", function(b, o)
		b:box("Body", 1.7, 1.9, 1.5, 0, 0.2, -0.85, o.wood or "6b4a31", WOOD)
		b:box("Plinth", 1.5, 0.2, 1.3, 0, 0, -0.85, "201a16", WOOD)
		for i = 0, 1 do b:box("Drawer", 1.4, 0.7, 0.08, 0, 0.4 + i * 0.85, -1.63, o.accent or "7d5a3e", WOOD) end
	end)
	def("Dresser", "back", function(b, o)
		b:box("Body", 4.4, 3, 1.7, 0, 0.2, -0.95, o.wood or "6b4a31", WOOD)
		b:box("Plinth", 4.1, 0.2, 1.5, 0, 0, -0.95, "201a16", WOOD)
		for i = 0, 2 do for _, s in { -1, 1 } do
			b:box("Drawer", 2, 0.8, 0.08, s * 1.07, 0.35 + i * 0.95, -1.83, o.accent or "7d5a3e", WOOD)
			b:box("Knob", 0.35, 0.1, 0.1, s * 1.07, 0.7 + i * 0.95, -1.92, "c9b48f", METAL)
		end end
		b:mark("Home", 0, -3.2, 180, { Activity = "dress" })
	end)
	def("Wardrobe", "back", function(b, o)
		local c = o.wood or "6b4a31"
		b:box("Body", 4.2, 7.2, 1.9, 0, 0.2, -1.05, c, WOOD)
		b:box("Plinth", 4, 0.2, 1.7, 0, 0, -1.05, "201a16", WOOD)
		for _, s in { -1, 1 } do
			b:moving("WardrobeDoor", s * 2, 0.4, -2, 0, { OpenAngle = -s * 95 }, function()
				b:box("Panel", 1.96, 6.8, 0.12, -s * 1, 0, -0.07, o.accent or "7d5a3e", WOOD)
				b:box("Handle", 0.1, 1, 0.12, -s * 1.75, 3, -0.2, "c9b48f", METAL)
			end)
		end
		b:mark("Home", 0, -3.4, 180, { Activity = "dress" })
	end)
	def("Desk", "back", function(b, o)
		local w, c = o.w or 4.6, o.wood or "7d5a3e"
		b:box("Top", w, 0.25, 2.3, 0, 2.95, -1.25, c, WOOD)
		b:box("Drawers", 1.3, 2.95, 2, w / 2 - 0.75, 0, -1.25, c, WOOD)
		b:box("Side", 0.2, 2.95, 2, -w / 2 + 0.15, 0, -1.25, c, WOOD)
		for i = 0, 2 do b:box("Drawer", 1.1, 0.75, 0.07, w / 2 - 0.75, 0.3 + i * 0.88, -2.28, o.accent or "5e4431", WOOD) end
		if o.computer then
			b:box("Foot", 0.8, 0.08, 0.6, -0.4, 3.2, -0.7, "26262a", SMOOTH)
			b:box("Monitor", 2, 1.3, 0.15, -0.4, 3.35, -0.7, "26262a", SMOOTH)
			b:box("Screen", 1.8, 1.1, 0.05, -0.4, 3.45, -0.8, "1d3442", GLASS)
			b:box("Keyboard", 1.4, 0.08, 0.5, -0.4, 3.2, -1.6, "3a3a3e", SMOOTH)
		else
			b:box("Books", 0.8, 0.45, 1.1, w / 2 - 0.9, 3.2, -0.9, o.goods and o.goods[1] or "4a7f9c", SMOOTH)
		end
	end)

	------------------------------------------------------------ kitchen and bathroom
	-- A counter with cupboards. sink = true puts one in the middle.
	def("KitchenRun", "back", function(b, o)
		local w, c = o.w or 6, o.main or "dcd6c8"
		b:box("Kick", w, 0.3, 2, 0, 0, -1.05, "26262a", SMOOTH)
		b:box("Cupboards", w, 3.05, 2.4, 0, 0.3, -1.25, c, SMOOTH)
		b:box("Worktop", w, 0.25, 2.7, 0, 3.35, -1.35, o.accent or "4b4b4f", M.Granite)
		local n = math.max(1, math.round(w / 2))
		for i = 1, n do
			local x = -w / 2 + w / n * (i - 0.5)
			b:box("CupboardDoor", w / n - 0.15, 2.7, 0.08, x, 0.5, -2.49, o.front or c, SMOOTH)
			b:box("Handle", 0.1, 0.6, 0.12, x + w / n / 2 - 0.35, 2.3, -2.58, "b9bcc0", METAL)
		end
		if o.sink then
			b:box("Basin", 2, 0.05, 1.5, 0, 3.6, -1.35, "8f949a", METAL)
			b:box("Tap", 0.15, 0.9, 0.15, 0, 3.6, -0.5, "b9bcc0", METAL)
			b:box("Spout", 0.15, 0.12, 0.7, 0, 4.4, -0.8, "b9bcc0", METAL)
			b:mark(o.kind or "Home", 0, -4, 180, { Activity = "wash" })
		end
	end)
	def("Stove", "back", function(b, o)
		b:box("Body", 3, 3.5, 2.5, 0, 0.1, -1.3, o.main or "d4dade", METAL)
		b:box("Foot", 2.8, 0.1, 2.2, 0, 0, -1.3, "18181a", SMOOTH)
		b:box("Hob", 2.8, 0.06, 2.2, 0, 3.6, -1.3, "1c1c1f", GLASS)
		for _, x in { -0.7, 0.7 } do for _, z in { -0.8, -1.8 } do b:cyl("Ring", 0.8, 0.06, x, 3.65, z, "3c3c40", METAL) end end
		b:box("Panel", 3, 0.7, 0.2, 0, 3.6, -0.15, o.main or "d4dade", METAL)
		b:moving("OvenDoor", 0, 0.5, -2.55, 0, { OpenAngle = 90, Axis = "x" }, function()
			b:box("Panel", 2.7, 2.2, 0.1, 0, 0, -0.05, "26262a", GLASS)
			b:box("Handle", 2.2, 0.12, 0.15, 0, 2.3, -0.12, "b9bcc0", METAL)
		end)
		b:mark(o.kind or "Home", 0, -4.1, 180, { Activity = "cook" })
		b:mark("Hazard", 0, -3.6, 180, { Type = "fire" })
	end)
	def("Fridge", "back", function(b, o)
		local c = o.main or "d4dade"
		b:box("Body", 2.9, 6.7, 2.4, 0, 0.1, -1.25, c, METAL)
		b:box("Foot", 2.7, 0.1, 2.2, 0, 0, -1.25, "18181a", SMOOTH)
		for _, r in { { 0.2, 4.3 }, { 4.6, 2.1 } } do
			b:moving("FridgeDoor", -1.4, r[1], -2.46, 0, { OpenAngle = 100 }, function()
				b:box("Panel", 2.8, r[2], 0.25, 1.4, 0, -0.14, c, METAL)
				b:box("Handle", 0.12, math.min(1.4, r[2] - 0.6), 0.15, 2.5, r[2] / 2 - 0.5, -0.33, "8f949a", METAL)
			end)
		end
		b:mark(o.kind or "Home", 0, -4.3, 180, { Activity = "fridge" })
	end)
	def("WallCabinet", "back", function(b, o)
		local w = o.w or 6
		b:box("Body", w, 2.4, 1.2, 0, 6, -0.65, o.main or "dcd6c8", SMOOTH)
		local n = math.max(1, math.round(w / 2))
		for i = 1, n do b:box("CupboardDoor", w / n - 0.15, 2.2, 0.07, -w / 2 + w / n * (i - 0.5), 6.1, -1.29, o.front or o.main or "dcd6c8", SMOOTH) end
	end, { hung = true })
	def("Microwave", "centre", function(b, o)
		b:box("Body", 1.7, 1, 1.1, 0, 0, 0, "3a3a3e", METAL)
		b:box("Window", 1.1, 0.7, 0.05, -0.2, 0.15, -0.58, "0d1216", GLASS)
	end)
	def("KitchenBin", "centre", function(b, o)
		b:cyl("Bin", 1.4, 2.1, 0, 0, 0, o.main or "6e7278", METAL)
		b:cyl("Lid", 1.5, 0.15, 0, 2.1, 0, "26262a", SMOOTH)
	end)
	def("Toilet", "back", function(b, o)
		b:box("Tank", 1.7, 1.5, 0.8, 0, 1.6, -0.45, "f0f0ee", SMOOTH)
		b:box("Base", 1.1, 1.4, 1.7, 0, 0, -1.4, "f0f0ee", SMOOTH)
		b:box("Tank2", 1.1, 1.6, 0.5, 0, 0, -0.3, "f0f0ee", SMOOTH)
		b:box("Seat", 1.6, 0.25, 2, 0, 1.4, -1.85, "fafafa", SMOOTH)
		b:mark("Home", 0, -1.9, 0, { Activity = "toilet", Seat = true, Anim = "chair" })
	end)
	def("Basin", "back", function(b, o)
		b:box("Cabinet", 2.4, 2.8, 1.6, 0, 0, -0.85, o.main or "dcd6c8", SMOOTH)
		b:box("Bowl", 2.6, 0.4, 1.8, 0, 2.8, -0.95, "f4f4f2", SMOOTH)
		b:box("Tap", 0.15, 0.6, 0.15, 0, 3.2, -0.35, "b9bcc0", METAL)
		b:box("Spout", 0.15, 0.1, 0.5, 0, 3.7, -0.55, "b9bcc0", METAL)
		b:mark(o.kind or "Home", 0, -2.9, 180, { Activity = "wash" })
	end)
	def("Bathtub", "back", function(b, o) -- its long side is against the wall
		b:box("Bottom", 5.8, 0.6, 2.8, 0, 0, -1.45, "f0f0ee", SMOOTH)
		for _, z in { -0.2, -2.7 } do b:box("Side", 5.8, 1.4, 0.3, 0, 0.6, z, "f0f0ee", SMOOTH) end
		for _, x in { -2.75, 2.75 } do b:box("End", 0.3, 1.4, 2.2, x, 0.6, -1.45, "f0f0ee", SMOOTH) end
		b:box("Tap", 0.2, 0.7, 0.2, 2.5, 2.05, -0.6, "b9bcc0", METAL)
	end)
	def("Shower", "back", function(b, o)
		b:box("Tray", 3, 0.3, 3, 0, 0, -1.55, "f0f0ee", SMOOTH)
		b:box("Screen", 0.1, 6.6, 3, -1.45, 0.3, -1.55, "c8dce1", GLASS, CLEAR)
		b:box("Pipe", 0.12, 4, 0.12, 0.6, 3.2, -0.15, "b9bcc0", METAL)
		b:cyl("Head", 0.7, 0.12, 0.6, 7.05, -0.7, "b9bcc0", METAL)
		b:box("Arm", 0.1, 0.1, 0.8, 0.6, 7.17, -0.5, "b9bcc0", METAL)
	end)

	------------------------------------------------------------ shops
	-- Front = the customers' side. staff stands behind it.
	def("Counter", "centre", function(b, o)
		local w = o.w or 7
		b:box("Kick", w - 0.2, 0.3, 1.8, 0, 0, 0, "201a16", WOOD)
		b:box("Body", w, 2.85, 2, 0, 0.3, 0, o.main or "6b4a31", o.material or WOOD)
		b:box("Top", w + 0.3, 0.25, 2.3, 0, 3.15, 0, o.accent or "3a2a1e", o.top or WOOD)
		local n = math.max(1, math.round(w / 2.4))
		for i = 1, n do b:box("Panel", w / n - 0.4, 2, 0.08, -w / 2 + w / n * (i - 0.5), 0.7, -1.04, o.panel or "7d5a3e", WOOD) end
	end)
	def("Register", "centre", function(b, o) -- stands on a counter; front = the customers' side
		b:box("Body", 1.5, 0.4, 1.4, 0, 0, 0, "303236", METAL)
		b:moving("Drawer", 0, 0.05, 0.7, 0, { Slide = 0.9 }, function()
			b:box("DrawerFront", 1.4, 0.3, 0.06, 0, 0, 0.03, "46484e", METAL)
		end)
		b:box("Keys", 1.1, 0.12, 0.8, 0, 0.4, 0.2, "1e1e20", SMOOTH)
		b:box("Pole", 0.1, 0.6, 0.1, 0, 0.4, -0.5, "303236", METAL)
		b:box("Display", 0.9, 0.4, 0.1, 0, 0.95, -0.5, "19191c", SMOOTH)
		local y = -(o.up or 3.4)
		b:mark("Work", o.staffX or 0, 2.5, 0, { Role = o.role or "cashier", Activity = "till" }, y)
		b:mark("Spot", 0, -2.7, 180, { Activity = "pay", Capacity = 1 }, y)
	end)
	def("ShopShelf", "back", function(b, o)
		local w, h, c = o.w or 6, o.h or 6.4, o.wood or "8c7a62"
		b:box("Back", w, h, 0.12, 0, 0, -0.08, c, WOOD)
		for _, s in { -1, 1 } do b:box("Side", 0.15, h, 1.6, s * (w / 2 - 0.08), 0, -0.95, c, WOOD) end
		local rows = o.rows or 4
		for r = 0, rows - 1 do
			local y = 0.3 + r * (h - 0.4) / rows
			b:box("Board", w - 0.35, 0.12, 1.55, 0, y, -0.95, c, WOOD)
			local n = math.max(2, math.floor(w / 1.5))
			for i = 1, n do
				local step = (w - 0.6) / n
				if (r * 5 + i * 3) % 7 ~= 0 then
					b:box("Goods", step - 0.18, 0.65 + ((r + i) % 3) * 0.17, 0.95, -w / 2 + 0.3 + step * (i - 0.5), y + 0.12, -1, pick(o, r * 2 + i), SMOOTH)
				end
			end
		end
		b:mark("Spot", 0, -3.4, 180, { Activity = o.activity or "browse", Capacity = 1 })
	end)
	def("Gondola", "centre", function(b, o) -- double-sided shop shelf, long side = width
		local w = o.w or 7
		b:box("Base", w, 0.4, 2.8, 0, 0, 0, "55585e", METAL)
		b:box("Middle", w, 4.2, 0.2, 0, 0.4, 0, "b9b4a8", METAL)
		for r = 0, 2 do for _, s in { -1, 1 } do
			local y = 0.4 + r * 1.35
			if r > 0 then b:box("Board", w, 0.1, 1.2, 0, y, s * 0.72, "b9b4a8", METAL) end
			local n = math.floor(w / 1.6)
			for i = 1, n do
				local step = w / n
				b:box("Goods", step - 0.2, 0.7 + ((r + i) % 2) * 0.2, 0.8, -w / 2 + step * (i - 0.5), y + (r > 0 and 0.1 or 0), s * 0.72, pick(o, r * 3 + i + s), SMOOTH)
			end
		end end
		for _, s in { -1, 1 } do b:mark("Spot", 0, s * 3, if s < 0 then 180 else 0, { Activity = "browse", Capacity = 1 }) end
	end)
	def("DisplayCase", "centre", function(b, o)
		local w = o.w or 4
		b:box("Base", w, 2, 2, 0, 0, 0, o.wood or "3e281c", WOOD)
		b:box("Felt", w - 0.2, 0.06, 1.8, 0, 2, 0, o.accent or "1e3250", FABRIC)
		b:box("Glass", w, 1.2, 2, 0, 2, 0, "c8dce1", GLASS, CLEAR)
		for i = 1, 3 do b:box("Goods", 0.5, 0.35, 0.5, (i - 2) * w * 0.28, 2.06, 0, pick(o, i), METAL) end
		b:mark("Spot", 0, -2.7, 180, { Activity = "browse", Capacity = 1 })
	end)
	def("DrinksFridge", "back", function(b, o)
		b:box("Body", 3.4, 7, 0.3, 0, 0.2, -0.2, "e6e6e2", METAL)
		b:box("Base", 3.4, 0.6, 2.3, 0, 0, -1.2, "3c3e44", METAL)
		b:box("Top", 3.4, 0.9, 2.3, 0, 6.3, -1.2, o.main or "4a7f9c", METAL)
		for _, s in { -1, 1 } do b:box("Side", 0.15, 5.7, 2, s * 1.62, 0.6, -1.35, "e6e6e2", METAL) end
		for r = 0, 3 do
			b:box("Rack", 3, 0.08, 1.7, 0, 0.75 + r * 1.35, -1.25, "b9bcc0", METAL)
			b:box("Drinks", 2.7, 0.85, 1.1, 0, 0.83 + r * 1.35, -1.25, pick(o, r + 1), SMOOTH)
		end
		b:moving("FridgeDoor", -1.6, 0.6, -2.38, 0, { OpenAngle = 95 }, function()
			b:box("Panel", 3.2, 5.7, 0.1, 1.6, 0, -0.06, "c8dce1", GLASS, CLEAR)
			b:box("Handle", 0.12, 1.4, 0.15, 2.95, 2.2, -0.18, "b4b4b9", METAL)
		end)
		b:mark("Spot", 0, -4.2, 180, { Activity = "fridge" })
	end)
	def("ClothesRack", "centre", function(b, o)
		b:rod("Rail", 0.15, 5, 0, 4.6, 0, "x", "b9bcc0", METAL)
		for _, s in { -1, 1 } do
			b:box("Post", 0.15, 4.6, 0.15, s * 2.4, 0, 0, "b9bcc0", METAL)
			b:box("Foot", 0.2, 0.15, 1.8, s * 2.4, 0, 0, "b9bcc0", METAL)
		end
		for i = 1, 7 do b:box("Clothes", 0.35, 2.4 + (i % 3) * 0.3, 1.3, -2.1 + i * 0.52, 1.6, 0, pick(o, i), FABRIC, { CanCollide = false }) end
		b:mark("Spot", 0, -2.4, 180, { Activity = "browse", Capacity = 1 })
	end)
	def("Mannequin", "centre", function(b, o)
		b:cyl("Foot", 1.5, 0.15, 0, 0, 0, "b9bcc0", METAL)
		b:cyl("Post", 0.15, 2.4, 0, 0.15, 0, "b9bcc0", METAL)
		b:box("Body", 1.7, 2.2, 0.9, 0, 2.5, 0, o.main or "3a4a5e", FABRIC)
		b:ball("Head", 0.95, 0, 5.2, 0, "e4d6bf", SMOOTH)
	end)
	def("BarberChair", "centre", function(b, o)
		local c = o.main or "8f2f2a"
		b:cyl("Foot", 2.2, 0.2, 0, 0, 0, "b9bcc0", METAL)
		b:cyl("Post", 0.6, 1.5, 0, 0.2, 0, "8f949a", METAL)
		b:box("Seat", 2, 0.4, 2, 0, 1.7, 0, c, M.Leather)
		b:box("Back", 2, 2.3, 0.4, 0, 2.1, 1, c, M.Leather)
		b:box("HeadRest", 1.1, 0.7, 0.4, 0, 4.5, 1, c, M.Leather)
		for _, s in { -1, 1 } do
			b:box("ArmPost", 0.2, 0.8, 0.2, s * 1.1, 2, 0.3, "b9bcc0", METAL)
			b:box("Arm", 0.35, 0.25, 1.7, s * 1.1, 2.8, 0, c, M.Leather)
		end
		b:box("FootRest", 1.5, 0.15, 0.8, 0, 0.7, -1.7, "b9bcc0", METAL)
		b:box("FootBar", 0.2, 0.2, 1, 0, 0.8, -1, "b9bcc0", METAL)
		b:mark("Spot", 0, 0, 0, { Activity = "haircut", Seat = true, Anim = "chair" })
		b:mark("Work", 0, 3, 0, { Role = "barber", Activity = "cut" })
	end)
	-- Mirror, shelf and bottles for one barber chair.
	def("BarberStation", "back", function(b, o)
		b:box("Cabinet", 4, 2.9, 1.3, 0, 0, -0.7, o.wood or "4a3426", WOOD)
		b:box("Top", 4.2, 0.2, 1.5, 0, 2.9, -0.8, "e4e0d6", M.Marble)
		for i = -1, 1 do b:box("Drawer", 1.15, 1, 0.07, i * 1.28, 1.6, -1.38, o.accent or "6b4a31", WOOD) end
		b:box("Frame", 3.4, 3.8, 0.15, 0, 3.7, -0.08, o.metalColor or "b8923e", METAL)
		b:box("Glass", 3, 3.4, 0.05, 0, 3.9, -0.18, "b9cdd4", GLASS, { Reflectance = 0.35 })
		for i = 0, 3 do b:cyl("Bottle", 0.28, 0.6 + (i % 2) * 0.2, -1.6 + i * 0.35, 3.1, -0.6, pick(o, i + 1), GLASS) end
		b:box("Towels", 1, 0.45, 0.8, 1.3, 3.1, -0.8, "f4f1e8", FABRIC)
	end)
	def("Washer", "back", function(b, o)
		b:box("Body", 2.7, 3.4, 2.4, 0, 0, -1.25, o.main or "e6e6e2", METAL)
		b:rod("Rim", 1.8, 0.1, 0, 1.6, -2.48, "z", "8f949a", METAL)
		b:rod("Window", 1.4, 0.14, 0, 1.6, -2.5, "z", "24323c", GLASS)
		b:box("Panel", 2.4, 0.5, 0.06, 0, 2.75, -2.48, o.accent or "4a7f9c", SMOOTH)
		b:mark("Spot", 0, -4, 180, { Activity = "laundry" })
	end)
	def("ProduceStand", "centre", function(b, o)
		b:box("Base", 5, 1.8, 2.4, 0, 0, 0, o.wood or "8a6242", PLANKS)
		for i = 0, 3 do
			b:box("Crate", 1.1, 0.4, 2.2, -1.85 + i * 1.23, 1.8, 0, "a67c4e", PLANKS)
			b:box("Produce", 0.95, 0.3, 2, -1.85 + i * 1.23, 2.15, 0, ({ "c8452f", "5f8f4e", "e0a93a", "d97b3d" })[i + 1], M.Grass)
		end
		b:mark("Spot", 0, -3, 180, { Activity = "browse", Capacity = 1 })
	end)
	def("BreadRack", "back", function(b, o)
		b:box("Back", 5, 6, 0.15, 0, 0, -0.1, "6b4a31", WOOD)
		for r = 0, 3 do
			b:box("Board", 5, 0.12, 1.5, 0, 0.5 + r * 1.5, -0.9, "8a6242", WOOD)
			for i = 1, 4 do b:box("Bread", 0.9, 0.5, 1.1, -2.6 + i * 1.05, 0.62 + r * 1.5, -0.9, if (r + i) % 2 == 0 then "c58a4a" else "a86a32", SMOOTH) end
		end
		b:box("Kick", 5, 0.5, 1.3, 0, 0, -0.85, "4a3426", WOOD)
		b:mark("Spot", 0, -3, 180, { Activity = "browse", Capacity = 1 })
	end)
	def("SewingTable", "back", function(b, o)
		b:box("Top", 4, 0.2, 2, 0, 2.9, -1.1, "8a6242", WOOD)
		legs(b, 3.8, 1.8, 2.9, -1.1, 0.2, "26262a", METAL)
		b:box("Machine", 1.6, 0.3, 0.7, 0, 3.1, -1.1, "26262a", METAL)
		b:box("Arm", 1.6, 0.3, 0.4, 0, 3.95, -1.1, "26262a", METAL)
		b:box("Post", 0.4, 0.6, 0.5, 0.6, 3.4, -1.1, "26262a", METAL)
		b:box("Cloth", 1.2, 0.06, 1.6, -0.9, 3.1, -1.1, o.main or "8a3f3a", FABRIC)
		b:mark("Work", 0, -3, 180, { Role = "tailor", Activity = "sew" })
	end)

	------------------------------------------------------------ bar
	def("BackBar", "back", function(b, o)
		local w = o.w or 7
		b:box("Cabinet", w, 3, 1.4, 0, 0, -0.75, o.wood or "4a2c1e", WOOD)
		b:box("Mirror", w - 0.6, 3.6, 0.1, 0, 3.4, -0.08, "9fb4ba", GLASS, { Reflectance = 0.25 })
		for r = 0, 1 do
			b:box("Board", w, 0.12, 0.9, 0, 3 + r * 1.7, -0.6, "3a2217", WOOD)
			for i = 1, math.floor(w) do b:cyl("Bottle", 0.32, 0.8 + (i % 3) * 0.15, -w / 2 + i * w / (math.floor(w) + 1), 3.12 + r * 1.7, -0.6, ({ "4c7a3f", "8a5a2a", "c9b48f", "6a2f2a" })[(i + r) % 4 + 1], GLASS) end
		end
	end)
	def("PoolTable", "centre", function(b, o)
		b:box("Body", 5, 0.9, 9, 0, 2, 0, o.wood or "5b3322", WOOD)
		b:box("Felt", 4.2, 0.06, 8.2, 0, 2.9, 0, o.main or "2f6b4a", FABRIC)
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do b:box("Leg", 0.8, 2, 0.8, sx * 1.9, 0, sz * 3.8, "3a2217", WOOD) end end
		for i = 1, 5 do b:ball("Ball", 0.28, -1.4 + i * 0.5, 3.1, (i % 3) * 0.8 - 2, pick(o, i), SMOOTH) end
		b:mark("Spot", 0, -6.2, 180, { Activity = "pool" })
	end)
	def("DartBoard", "back", function(b, o)
		b:rod("Board", 2, 0.25, 0, 5.8, -0.15, "z", "26262a", WOOD)
		b:rod("Ring", 1.5, 0.28, 0, 5.8, -0.15, "z", "d9c89a", FABRIC)
		b:rod("Bull", 0.35, 0.3, 0, 5.8, -0.17, "z", "c8452f", FABRIC)
		b:mark("Spot", 0, -7, 180, { Activity = "darts" })
	end, { hung = true })
	def("Jukebox", "back", function(b, o)
		b:box("Body", 2.8, 4.6, 1.8, 0, 0, -1, "6a2f2a", WOOD)
		b:box("Arch", 2.2, 0.6, 1.6, 0, 4.6, -1, "b8923e", METAL)
		b:box("Window", 2.2, 1.6, 0.06, 0, 2.7, -1.93, "e0a93a", GLASS)
		b:box("Speaker", 2.2, 1.7, 0.06, 0, 0.5, -1.93, "26262a", FABRIC)
	end)

	------------------------------------------------------------ offices
	def("OfficeDesk", "centre", function(b, o) -- the worker sits behind it (+Z), visitors in front
		local w, c = o.w or 5.4, o.wood or "8c7a62"
		b:box("Top", w, 0.2, 2.6, 0, 2.95, 0, c, WOOD)
		b:box("Modesty", w - 0.4, 2.2, 0.15, 0, 0.7, -1, c, WOOD)
		for _, s in { -1, 1 } do b:box("Side", 0.2, 2.95, 2.4, s * (w / 2 - 0.15), 0, 0, c, WOOD) end
		b:box("Foot", 0.8, 0.08, 0.6, -0.8, 3.15, -0.5, "26262a", SMOOTH)
		b:box("Monitor", 2, 1.3, 0.15, -0.8, 3.3, -0.5, "26262a", SMOOTH)
		b:box("Screen", 1.8, 1.1, 0.05, -0.8, 3.4, -0.4, "1d3442", GLASS)
		b:box("Keyboard", 1.4, 0.08, 0.5, -0.8, 3.15, 0.5, "3a3a3e", SMOOTH)
		b:box("Papers", 0.9, 0.12, 1.1, 1.4, 3.15, 0.1, "f0eee6", SMOOTH)
	end)
	def("OfficeChair", "centre", function(b, o)
		b:cyl("Foot", 1.7, 0.2, 0, 0, 0, "26262a", SMOOTH)
		b:cyl("Post", 0.25, 1.6, 0, 0.2, 0, "8f949a", METAL)
		b:box("Seat", 1.8, 0.3, 1.8, 0, 1.8, 0, o.main or "3a4a5e", FABRIC)
		b:box("Back", 1.7, 2, 0.25, 0, 2.4, 0.85, o.main or "3a4a5e", FABRIC)
		b:box("BackPost", 0.3, 0.6, 0.15, 0, 1.95, 1, "26262a", METAL)
		b:mark(o.kind or "Work", 0, 0, 0, { Role = o.role or "clerk", Activity = o.activity or "type", Seat = true, Anim = "chair" })
	end)
	def("FilingCabinet", "back", function(b, o)
		b:box("Body", 1.7, 4.4, 2, 0, 0, -1.05, o.main or "7d8288", METAL)
		for i = 0, 3 do
			b:box("Drawer", 1.5, 0.95, 0.06, 0, 0.15 + i * 1.06, -2.08, o.accent or "8f949a", METAL)
			b:box("Handle", 0.5, 0.1, 0.1, 0, 0.75 + i * 1.06, -2.14, "303236", METAL)
		end
		b:mark("Work", 0, -3.5, 180, { Role = "clerk", Activity = "file" })
	end)
	def("MeetingTable", "centre", function(b, o)
		local w = o.w or 9
		b:box("Top", w, 0.25, 4, 0, 2.95, 0, o.wood or "5b3d28", WOOD)
		for _, s in { -1, 1 } do b:box("Base", 0.6, 2.95, 2.4, s * (w / 2 - 1.5), 0, 0, "26262a", METAL) end
	end)
	def("OfficeScreen", "centre", function(b, o) b:box("Screen", o.w or 6, 4.6, 0.25, 0, 0, 0, o.main or "7a8a8c", FABRIC) end)
	def("WaterCooler", "back", function(b, o)
		b:box("Body", 1.3, 3.2, 1.3, 0, 0, -0.75, "e6e6e2", SMOOTH)
		b:cyl("Bottle", 1.1, 1.5, 0, 3.2, -0.75, "9fc4d8", GLASS, { Transparency = 0.4 })
		b:mark("Spot", 0, -2.6, 180, { Activity = "drink" })
	end)
	def("Whiteboard", "back", function(b, o)
		b:box("Frame", o.w or 7, 3.6, 0.12, 0, 3.6, -0.08, "b9bcc0", METAL)
		b:box("Board", (o.w or 7) - 0.3, 3.3, 0.05, 0, 3.75, -0.16, o.main or "f7f7f5", SMOOTH)
		b:mark(o.kind or "Work", 0, -2.3, 180, { Role = o.role or "clerk", Activity = "write" })
	end, { hung = true })
	def("Copier", "back", function(b, o)
		b:box("Body", 3, 3, 2.1, 0, 0, -1.1, "d8d8d4", SMOOTH)
		b:box("Lid", 3, 0.4, 2.1, 0, 3, -1.1, "3a3a3e", SMOOTH)
		b:box("Tray", 0.8, 0.1, 1.4, 1.9, 1.9, -1.1, "b9bcc0", SMOOTH)
		b:mark("Work", 0, -3.6, 180, { Role = "clerk", Activity = "copy" })
	end)
	def("ReceptionDesk", "centre", function(b, o)
		local w = o.w or 8
		b:box("Front", w, 3.6, 0.5, 0, 0, -1, o.main or "8c7a62", WOOD)
		b:box("Ledge", w + 0.2, 0.2, 1.1, 0, 3.6, -0.9, o.accent or "e4e0d6", M.Marble)
		b:box("Top", w, 0.2, 2, 0, 2.8, 0.25, o.main or "8c7a62", WOOD)
		for _, s in { -1, 1 } do b:box("Side", 0.3, 2.8, 2, s * (w / 2 - 0.15), 0, 0.25, o.main or "8c7a62", WOOD) end
		b:box("Monitor", 1.8, 1.2, 0.15, 1.2, 3.05, -0.3, "26262a", SMOOTH)
		b:box("MonitorFoot", 0.6, 0.08, 0.4, 1.2, 3, -0.3, "26262a", SMOOTH)
		b:mark("Spot", 0, -2.9, 180, { Activity = "desk", Capacity = 2 })
	end)
	def("WaitingBench", "back", function(b, o)
		local n, c = o.seats or 3, o.main or "4a7f9c"
		b:box("Rail", n * 2.1, 0.2, 0.3, 0, 1.55, -1.1, "55585e", METAL)
		for _, s in { -1, 1 } do b:box("Leg", 0.2, 1.55, 1.6, s * (n * 1.05 - 0.5), 0, -1.1, "55585e", METAL) end
		for i = 1, n do
			local x = (i - (n + 1) / 2) * 2.1
			b:box("Seat", 1.9, 0.3, 1.8, x, 1.8, -1.2, c, SMOOTH)
			b:box("Back", 1.9, 1.8, 0.25, x, 2.1, -0.25, c, SMOOTH)
			b:mark("Spot", x, -1.4, 0, { Activity = "wait", Seat = true, Anim = "chair" })
		end
	end)
	def("NoticeBoard", "back", function(b, o)
		b:box("Frame", o.w or 4.4, 3, 0.12, 0, 3.9, -0.08, "6b4a31", WOOD)
		b:box("Cork", (o.w or 4.4) - 0.3, 2.7, 0.05, 0, 4.05, -0.16, "b88a5a", M.Fabric)
		for i = 0, 4 do b:box("Paper", 0.7, 0.9, 0.03, -1.5 + (i % 3) * 1.4 + (i // 3) * 0.6, 4.3 + (i // 3) * 1.15, -0.2, ({ "f0eee6", "f2d97a", "bcd8e0" })[i % 3 + 1], SMOOTH) end
		b:mark("Spot", 0, -2.2, 180, { Activity = "read" })
	end, { hung = true })

	------------------------------------------------------------ clinic, school, station, church
	def("HospitalBed", "back", function(b, o)
		b:box("Frame", 3.4, 0.4, 7.4, 0, 1.2, -3.9, "b9bcc0", METAL)
		for _, sx in { -1, 1 } do for _, z in { -0.8, -7 } do b:box("Leg", 0.2, 1.2, 0.2, sx * 1.4, 0, z, "8f949a", METAL) end end
		b:box("Mattress", 3.2, 0.5, 7, 0, 1.6, -3.9, "eef2f2", FABRIC)
		b:box("Sheet", 3.3, 0.1, 4, 0, 2.1, -5.3, o.main or "8fb8b4", FABRIC)
		b:box("Pillow", 2, 0.35, 1.2, 0, 2.1, -1.3, "ffffff", FABRIC)
		b:box("Head", 3.4, 1.8, 0.2, 0, 1.6, -0.2, "d8dcdc", SMOOTH)
		b:mark("Spot", 0, -4, 0, { Activity = "patient", Anim = "lie" }, 2.1)
		b:mark("Work", 3.3, -3, 90, { Role = "nurse", Activity = "checkup" })
	end)
	def("IVStand", "centre", function(b, o)
		b:cyl("Foot", 1.2, 0.12, 0, 0, 0, "8f949a", METAL)
		b:cyl("Post", 0.12, 6, 0, 0.12, 0, "b9bcc0", METAL)
		b:box("Bar", 0.9, 0.1, 0.1, 0, 6.1, 0, "b9bcc0", METAL)
		b:box("Bag", 0.5, 0.9, 0.15, 0.4, 5.1, 0, "cfe4ea", GLASS, { Transparency = 0.3 })
	end)
	def("MedCabinet", "back", function(b, o)
		b:box("Body", 3.4, 6.4, 1.3, 0, 0, -0.7, "e6eaea", METAL)
		for _, s in { -1, 1 } do b:box("Window", 1.5, 3.4, 0.06, s * 0.82, 2.7, -1.38, "a9c6cc", GLASS) end
		b:box("Cross", 0.9, 0.25, 0.06, 0, 1.3, -1.38, "c8452f", SMOOTH)
		b:box("Cross", 0.25, 0.9, 0.05, 0, 0.98, -1.38, "c8452f", SMOOTH)
		b:mark("Work", 0, -2.9, 180, { Role = "nurse", Activity = "medicine" })
	end)
	def("ScreenCurtain", "centre", function(b, o)
		local w = o.w or 7
		b:rod("Rail", 0.12, w, 0, 7.4, 0, "x", "b9bcc0", METAL)
		for i = 0, 7 do b:box("Curtain", w / 8, 6.4, if i % 2 == 0 then 0.25 else 0.14, -w / 2 + w / 8 * (i + 0.5), 0.95, 0, o.main or "a9d0cc", FABRIC, { CanCollide = false }) end
		for _, s in { -1, 1 } do b:box("Post", 0.12, 7.4, 0.12, s * w / 2, 0, 0, "b9bcc0", METAL) end
	end)
	def("SchoolDesk", "centre", function(b, o)
		b:box("Top", 2.6, 0.2, 1.7, 0, 2.9, -1.5, o.wood or "c49a62", WOOD)
		for _, s in { -1, 1 } do b:box("Leg", 0.15, 2.9, 1.4, s * 1.1, 0, -1.5, "55585e", METAL) end
		b:box("Seat", 1.7, 0.2, 1.7, 0, 1.9, 0.4, o.main or "4a7f9c", SMOOTH)
		b:box("Back", 1.7, 1.6, 0.2, 0, 2.5, 1.2, o.main or "4a7f9c", SMOOTH)
		for _, s in { -1, 1 } do b:box("ChairLeg", 0.15, 1.9, 1.5, s * 0.7, 0, 0.4, "55585e", METAL) b:box("BackPost", 0.12, 0.5, 0.12, s * 0.6, 2.05, 1.2, "55585e", METAL) end
		b:mark("Spot", 0, 0.4, 0, { Activity = "study", Seat = true, Anim = "chair" })
	end)
	def("LabBench", "centre", function(b, o)
		local w = o.w or 8
		b:box("Body", w, 3.1, 2.4, 0, 0, 0, "d8dcdc", SMOOTH)
		b:box("Top", w + 0.2, 0.2, 2.7, 0, 3.1, 0, "2c3034", M.Slate)
		b:box("Microscope", 0.6, 1.1, 0.8, -w / 4, 3.3, 0, "26262a", METAL)
		for i = 0, 2 do b:cyl("Flask", 0.4, 0.6, w / 5 + i * 0.6, 3.3, 0.3, ({ "6fc0a8", "d9a04a", "8f7fd0" })[i + 1], GLASS, { Transparency = 0.25 }) end
		b:mark("Work", -w / 4, 2.7, 0, { Role = "scientist", Activity = "lab" })
	end)
	def("Lectern", "centre", function(b, o)
		b:box("Body", 2, 3.4, 1.3, 0, 0, 0, o.wood or "5b3d28", WOOD)
		b:box("Top", 2.3, 0.2, 1.7, 0, 3.45, 0, o.wood or "5b3d28", WOOD, { rot = CFrame.Angles(math.rad(-12), 0, 0) })
		b:mark("Work", 0, 2.1, 0, { Role = o.role or "speaker", Activity = "speech" })
	end)
	def("Pew", "back", function(b, o)
		local w = o.w or 9
		b:box("Seat", w, 0.3, 1.7, 0, 1.8, -1.1, o.wood or "6b4527", WOOD)
		b:box("Back", w, 3.8, 0.3, 0, 0, -0.2, o.wood or "6b4527", WOOD)
		for _, s in { -1, 1 } do b:box("End", 0.3, 3, 2, s * (w / 2 - 0.15), 0, -1.35, "4a2f1b", WOOD) end
		for i = 1, math.floor(w / 3) do b:mark("Spot", -w / 2 + w / math.floor(w / 3) * (i - 0.5), -1.3, 0, { Activity = "pray", Seat = true, Anim = "bench" }) end
	end)
	def("CellBars", "centre", function(b, o) -- a barred front with a sliding gate standing open
		local w = o.w or 8
		b:box("RailTop", w, 0.3, 0.3, 0, 8, 0, "55585e", METAL)
		b:box("RailFloor", w / 2, 0.15, 0.3, -w / 4, 0, 0, "55585e", METAL)
		local n = math.floor(w / 2 / 0.6)
		for i = 0, n do b:box("Bar", 0.18, 8, 0.18, -w / 2 + 0.1 + i * (w / 2 - 0.2) / n, 0, 0, "6e7278", METAL) end
		b:box("Block", w / 2, 8, 0.2, -w / 4, 0, 0, "ffffff", SMOOTH, { Transparency = 1, CastShadow = false })
		b:moving("CellGate", w / 2, 0, 0.3, 0, { Slide = -w / 2 }, function()
			for i = 0, n do b:box("Bar", 0.18, 7.8, 0.18, -w + 0.1 + i * (w / 2 - 0.2) / n, 0.1, 0, "8f949a", METAL) end
		end)
	end)
	def("Bunk", "back", function(b, o) -- long side on the wall
		for i = 0, (o.single and 0 or 1) do
			b:box("Slab", 7, 0.3, 3, 0, 1.4 + i * 3.6, -1.55, "7d8288", METAL)
			b:box("Mattress", 6.8, 0.4, 2.8, 0, 1.7 + i * 3.6, -1.55, o.main or "8a8f7a", FABRIC)
			b:box("Pillow", 1.1, 0.3, 2, -2.7, 2.1 + i * 3.6, -1.55, "e8e3d8", FABRIC)
		end
		for _, x in { -3.4, 3.4 } do for _, z in { -0.2, -2.9 } do b:box("Post", 0.2, if o.single then 1.4 else 6.6, 0.2, x, 0, z, "55585e", METAL) end end
		b:mark("Home", 0, -4.4, 180, { Activity = "sleep" })
	end)
	def("StairRail", "centre", function(b, o)
		local w, c = o.w or 8, o.main or "4a3426"
		b:box("Rail", w, 0.2, 0.22, 0, 3, 0, c, WOOD)
		local n = math.max(1, math.round(w / 1.6))
		for i = 0, n do b:box("Post", 0.16, 3, 0.16, -w / 2 + 0.1 + i * (w - 0.2) / n, 0, 0, c, WOOD) end
		b:box("Block", w, 3, 0.12, 0, 0, 0, "ffffff", SMOOTH, { Transparency = 1, CastShadow = false, CanCollide = true })
	end)
	def("Locker", "back", function(b, o)
		local n = o.count or 4
		for i = 1, n do
			local x = (i - (n + 1) / 2) * 1.5
			b:box("Body", 1.5, 6.4, 1.5, x, 0, -0.8, o.main or "4f6b7a", METAL)
			b:box("LockerDoor", 1.36, 6.1, 0.06, x, 0.15, -1.59, o.accent or "5d7d8e", METAL)
			b:box("Vent", 0.8, 0.5, 0.04, x, 5.2, -1.64, "2c3a42", METAL)
		end
		b:mark("Spot", 0, -3.2, 180, { Activity = "locker" })
	end)

	------------------------------------------------------------ warehouses and workshops
	def("PalletRack", "back", function(b, o)
		local w = o.w or 9
		for _, x in { -w / 2 + 0.15, w / 2 - 0.15 } do for _, z in { -0.2, -3 } do b:box("Post", 0.3, 9, 0.3, x, 0, z, "3a5f8a", METAL) end end
		for r = 0, 2 do
			local y = 0.4 + r * 3.1
			b:box("Beam", w - 0.6, 0.3, 3, 0, y, -1.6, "d9772f", METAL)
			for i = 1, 3 do
				if (r + i) % 4 ~= 0 then b:box("Box", w / 3 - 0.7, 1.6 + (i + r) % 2 * 0.6, 2.4, -w / 2 + w / 3 * (i - 0.5), y + 0.3, -1.6, ({ "b08a5a", "9a7648", "c0a070" })[(i + r) % 3 + 1], SMOOTH) end
			end
		end
		b:mark("Work", 0, -4.8, 180, { Role = "loader", Activity = "stock" })
	end)
	def("Pallet", "centre", function(b, o)
		b:box("Pallet", 4, 0.4, 4, 0, 0, 0, "8a6a42", PLANKS)
		for i = 1, o.boxes or 3 do
			local x, z, y = if i % 2 == 1 then -0.95 else 0.95, if (i - 1) % 4 < 2 then -0.95 else 0.95, 0.4 + ((i - 1) // 4) * 1.8
			b:box("Box", 1.8, 1.8, 1.8, x, y, z, ({ "b08a5a", "9a7648", "c0a070" })[i % 3 + 1], SMOOTH)
		end
		b:mark("Work", 0, -3.6, 180, { Role = "loader", Activity = "carry" })
	end)
	def("Crate", "centre", function(b, o)
		local s = o.size or 2.6
		b:box("Crate", s, s, s, 0, 0, 0, o.main or "9a7648", PLANKS)
		for _, y in { 0.05, s - 0.4 } do b:box("Band", s + 0.12, 0.35, s + 0.12, 0, y, 0, "6b4a31", WOOD) end
	end)
	def("Barrel", "centre", function(b, o)
		b:cyl("Barrel", 2, 3, 0, 0, 0, o.main or "3a5f8a", METAL)
		for _, y in { 0.7, 2 } do b:cyl("Ring", 2.1, 0.15, 0, y, 0, "2c3a42", METAL) end
	end)
	def("Workbench", "back", function(b, o)
		b:box("Top", 6.4, 0.35, 2.4, 0, 2.95, -1.3, "8a6242", WOOD)
		legs(b, 6.2, 2.2, 2.95, -1.3, 0.35, "55585e", METAL)
		b:box("Shelf", 6, 0.15, 2, 0, 0.7, -1.3, "7d5a3e", WOOD)
		b:box("ToolBoard", 6, 2.8, 0.12, 0, 4, -0.08, "c49a62", WOOD)
		for i = 1, 5 do b:box("Tool", 0.2, 1.1 + (i % 3) * 0.3, 0.1, -2.9 + i * 0.95, 4.7, -0.2, ({ "c8452f", "b9bcc0", "e0a93a" })[i % 3 + 1], METAL) end
		b:box("Vice", 0.8, 0.6, 0.9, 2.3, 3.3, -1.9, "3a5f8a", METAL)
		b:mark("Work", 0, -4, 180, { Role = o.role or "mechanic", Activity = "repair" })
	end)
	def("ToolChest", "back", function(b, o)
		b:box("Body", 2.8, 3.4, 1.7, 0, 0.3, -0.95, o.main or "b0392c", METAL)
		b:box("Wheels", 2.5, 0.3, 1.4, 0, 0, -0.95, "18181a", M.Rubber)
		for i = 0, 3 do b:box("Drawer", 2.6, 0.65, 0.06, 0, 0.45 + i * 0.8, -1.83, "c9483a", METAL) end
	end)
	def("Machine", "centre", function(b, o)
		b:box("Base", 6, 1, 4, 0, 0, 0, "3c4046", METAL)
		b:box("Body", 5, 3.2, 3.2, 0, 1, 0, o.main or "5f7a5a", METAL)
		b:box("Head", 2.4, 1.6, 2.4, 0.9, 4.2, 0, o.main or "5f7a5a", METAL)
		b:box("Panel", 1.2, 1.3, 0.15, -1.5, 2.4, -1.68, "26262a", METAL)
		b:cyl("Button", 0.3, 0.12, -1.5, 4.2, -1, "c8452f", SMOOTH)
		b:rod("Pipe", 0.6, 1.2, -3.1, 2.6, 0, "x", "8f949a", METAL)
		b:mark("Work", -1.5, -3.4, 180, { Role = "machinist", Activity = "machine" })
	end)
	def("Conveyor", "centre", function(b, o)
		local w = o.w or 12
		b:box("Belt", w, 0.3, 2.4, 0, 2.5, 0, "26262a", M.Rubber)
		for _, s in { -1, 1 } do b:box("Rail", w, 0.5, 0.2, 0, 2.4, s * 1.3, "d9772f", METAL) end
		for i = 0, math.floor(w / 4) do b:box("Leg", 0.3, 2.5, 2.2, -w / 2 + 0.3 + i * (w - 0.6) / math.floor(w / 4), 0, 0, "55585e", METAL) end
		for i = 1, math.floor(w / 4) do b:box("Box", 1.4, 1.1, 1.4, -w / 2 + i * w / (math.floor(w / 4) + 1), 2.8, 0, "b08a5a", SMOOTH) end
		b:mark("Work", 0, -2.9, 180, { Role = "packer", Activity = "sort" })
	end)
	def("Forklift", "centre", function(b, o)
		b:box("Body", 2.8, 1.8, 3.6, 0, 0.7, 0.8, o.main or "e0a93a", METAL)
		b:box("Seat", 1.6, 0.4, 1.4, 0, 2.5, 0.5, "26262a", M.Leather)
		b:box("SeatBack", 1.6, 1.4, 0.3, 0, 2.9, 1.2, "26262a", M.Leather)
		for _, s in { -1, 1 } do
			b:box("Mast", 0.25, 6, 0.3, s * 1, 0.3, -1.3, "303236", METAL)
			b:box("Fork", 0.4, 0.15, 3, s * 0.7, 0.2, -2.9, "303236", METAL)
			b:box("RoofPost", 0.15, 3.4, 0.15, s * 1.2, 2.5, 2.2, "303236", METAL)
			b:rod("Wheel", 1.4, 0.5, s * 1.45, 0.7, -0.5, "x", "18181a", M.Rubber)
			b:rod("Wheel", 1.4, 0.5, s * 1.45, 0.7, 2, "x", "18181a", M.Rubber)
		end
		b:box("Roof", 2.8, 0.15, 3.8, 0, 5.9, 0.6, "303236", METAL)
	end)
	def("Ladder", "back", function(b, o)
		for _, s in { -1, 1 } do b:box("Rail", 0.2, o.h or 8, 0.25, s * 0.8, 0, -0.5, "b9bcc0", METAL) end
		for i = 1, math.floor((o.h or 8) - 0.5) do b:box("Rung", 1.4, 0.15, 0.15, 0, i - 0.4, -0.5, "b9bcc0", METAL) end
	end)
	def("Boiler", "back", function(b, o)
		b:cyl("Tank", 3, 6, 0, 0.4, -1.7, o.main or "8a5a3a", METAL)
		b:cyl("Foot", 2.4, 0.4, 0, 0, -1.7, "303236", METAL)
		b:cyl("Pipe", 0.5, 2, 0, 6.4, -1.7, "8f949a", METAL)
		b:rod("Gauge", 0.8, 0.15, 0, 4.4, -3.2, "z", "f0eee6", SMOOTH)
	end)

	------------------------------------------------------------ lights (off until the lighting step)
	-- up = the height of the ceiling over the floor (R.height)
	def("Pendant", "centre", function(b, o)
		local up = o.up or 11
		local drop = o.drop or 2
		b:cyl("Cord", 0.08, drop, 0, up - drop, 0, "141414", FABRIC)
		b:cyl("Shade", 1.7, 0.7, 0, up - drop - 0.6, 0, o.main or "284637", METAL)
		b:light(b:ball("Bulb", 0.55, 0, up - drop - 0.7, 0, "fff0cf", SMOOTH), 26, 1)
	end, { hung = true })
	def("CeilingPanel", "centre", function(b, o)
		b:light(b:box("Panel", o.w or 5, 0.2, 1.8, 0, (o.up or 11) - 0.2, 0, "f4f1e6", SMOOTH), 28, 1, "f2f4ff")
	end, { hung = true })
	def("WallLamp", "back", function(b, o)
		b:box("Plate", 0.6, 0.9, 0.12, 0, 6.2, -0.08, "b8923e", METAL)
		b:light(b:ball("Bulb", 0.8, 0, 6.9, -0.65, "fff0cf", SMOOTH), 14, 0.8)
		b:box("Arm", 0.12, 0.12, 0.6, 0, 6.4, -0.4, "b8923e", METAL)
	end, { hung = true })
end
