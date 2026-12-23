-- Street pieces, pieces for the outsides of buildings, and doors.
-- "back" pieces go on K.outside(building, side, offset, up): the wall is behind them.
-- Street heights: the sidewalk's top is y 0.6, a building's floor is y 1.
local M = Enum.Material
local WOOD, METAL, FABRIC, SMOOTH, GLASS, PLANKS = M.Wood, M.Metal, M.Fabric, M.SmoothPlastic, M.Glass, M.WoodPlanks
local CLEAR = { Transparency = 0.45, CastShadow = false }
local IRON = "26312f"

return function(Kit)
	local function def(name, anchor, make, extra)
		Kit.define(name, anchor, function(b, o)
			b.model:SetAttribute("Outside", true)
			make(b, o)
		end, extra)
	end

	------------------------------------------------------------ doors
	-- Fills the 8 x 9 doorway. style "double" (shops), "single" (homes: side panels), "roll" (garages).
	-- Leaves stand open, so nobody is blocked until doors are scripted.
	Kit.define("Door", "centre", function(b, o)
		local c, frame = o.main or "355c7d", o.accent or "e4dcc8"
		local style, w, h = o.style or "double", o.w or 8, 9
		b.model:SetAttribute("DoorStyle", style)
		for _, s in { -1, 1 } do b:box("Frame", 0.3, h, 1.1, s * (w / 2 - 0.15), 0, 0, frame, WOOD, { CanCollide = false }) end
		b:box("FrameTop", w - 0.6, 0.3, 1.1, 0, h - 0.3, 0, frame, WOOD, { CanCollide = false })
		if style == "roll" then
			b:box("Drum", w - 0.6, 1.2, 1.2, 0, h - 1.5, 0.5, "7d8288", METAL)
			return
		end
		local leafH = 7.4
		b:box("Transom", w - 0.6, 0.2, 0.5, 0, leafH + 0.05, 0, frame, WOOD)
		b:box("TransomGlass", w - 0.6, h - leafH - 0.55, 0.12, 0, leafH + 0.25, 0, "8fb0bd", GLASS, CLEAR)
		local half = w / 2 - 0.3
		local leaf = half
		if style == "single" then
			leaf = 4.6
			local side = (w - 0.6 - leaf) / 2
			for _, s in { -1, 1 } do
				b:box("SidePanel", side, leafH, 0.5, s * (leaf / 2 + side / 2), 0, 0, frame, WOOD)
			end
		end
		local function make(s, width) -- s = which side the hinge is on; it opens inward (+Z)
			b:moving("DoorLeaf", s * width.x, 0, 0.3, s * (o.angle or 92), { OpenAngle = s * (o.angle or 92) }, function()
				local lw = width.w - 0.06
				local dir = -s
				if o.glass or style == "double" then
					b:box("Bottom", lw, 1.1, 0.25, dir * lw / 2, 0.08, 0, c, WOOD)
					b:box("Top", lw, 0.6, 0.25, dir * lw / 2, leafH - 0.65, 0, c, WOOD)
					b:box("Stile", 0.4, leafH - 1.83, 0.25, dir * 0.2, 1.18, 0, c, WOOD)
					b:box("Stile", 0.4, leafH - 1.83, 0.25, dir * (lw - 0.2), 1.18, 0, c, WOOD)
					b:box("Glass", lw - 0.8, leafH - 1.83, 0.1, dir * lw / 2, 1.18, 0, "8fb0bd", GLASS, CLEAR)
				else
					b:box("Leaf", lw, leafH - 0.13, 0.25, dir * lw / 2, 0.08, 0, c, WOOD)
					for i = 0, 1 do b:box("Panel", lw - 1.2, 2.6, 0.31, dir * lw / 2, 0.8 + i * 3.2, 0, o.panel or c, WOOD, { CanCollide = false }) end
				end
				b:box("Handle", 0.15, 0.5, 0.6, dir * (lw - 0.35), 3.3, 0, "c9a24a", METAL)
			end)
		end
		if style == "single" then
			make(o.hinge == "L" and -1 or 1, { x = leaf / 2, w = leaf })
		else
			make(-1, { x = half, w = leaf })
			make(1, { x = half, w = leaf })
		end
	end, { hung = true })

	------------------------------------------------------------ on buildings
	def("Awning", "back", function(b, o)
		local w, d = o.w or 9, o.d or 4
		local tilt = math.rad(18)
		local n = math.max(3, math.round(w / 1.5))
		for i = 1, n do
			b:box("Cloth", w / n, 0.15, d / math.cos(tilt), -w / 2 + w / n * (i - 0.5), -0.075, -d / 2, if i % 2 == 0 then (o.accent or "f0ebdc") else (o.main or "8f2f2a"), FABRIC, { rot = CFrame.Angles(-tilt, 0, 0), CanCollide = false })
			b:box("Edge", w / n, 0.6, 0.08, -w / 2 + w / n * (i - 0.5), -d / 2 * math.tan(tilt) - 0.6, -d, if i % 2 == 0 then (o.accent or "f0ebdc") else (o.main or "8f2f2a"), FABRIC, { CanCollide = false })
		end
		for _, s in { -1, 1 } do b:box("Arm", 0.12, 0.12, d - 0.2, s * (w / 2 - 0.1), -d / 2 * math.tan(tilt) - 0.15, -d / 2, "303236", METAL) end
	end, { hung = true })
	def("WallSign", "back", function(b, o)
		local w, h = o.w or 10, o.h or 1.8
		b:box("Board", w, h, 0.3, 0, 0, -0.2, o.main or "2b3a3a", WOOD)
		b:box("Trim", w + 0.3, 0.15, 0.4, 0, h, -0.22, o.accent or "c9a24a", METAL)
		b:box("Trim", w + 0.3, 0.15, 0.4, 0, -0.15, -0.22, o.accent or "c9a24a", METAL)
		b:text(b:box("Face", w - 0.3, h - 0.2, 0.05, 0, 0.1, -0.37, o.main or "2b3a3a", SMOOTH), Enum.NormalId.Front, o.text or "SIGN", o.color or "f4e6c0", o.font)
	end, { hung = true })
	def("HangingSign", "back", function(b, o)
		b:box("Arm", 0.15, 0.15, 3, 0, 2.4, -1.5, "303236", METAL)
		local board = b:box("Board", 0.2, 2, 2.3, 0, 0.3, -1.7, o.main or "2b3a3a", WOOD)
		b:text(board, Enum.NormalId.Left, o.text or "OPEN", o.color or "f4e6c0", o.font)
		b:text(board, Enum.NormalId.Right, o.text or "OPEN", o.color or "f4e6c0", o.font)
		for _, z in { -0.9, -2.5 } do b:box("Chain", 0.06, 0.15, 0.06, 0, 2.3, z, "303236", METAL) end
	end, { hung = true })
	def("FireEscape", "back", function(b, o) -- put it at up = the first floor's height; storeys above that
		local n, H = o.storeys or 2, o.storey or 12
		for i = 0, n - 1 do
			local y = i * H
			b:box("Deck", 10, 0.2, 4, 0, y - 0.2, -2.05, "3c4046", M.DiamondPlate)
			b:box("Rail", 10, 0.15, 0.15, 0, y + 3, -4, IRON, METAL)
			for _, s in { -1, 1 } do b:box("Rail", 0.15, 0.15, 3.9, s * 4.9, y + 3, -2, IRON, METAL) end
			for k = 0, 4 do b:box("Post", 0.12, 3, 0.12, -4.9 + k * 2.45, y, -4, IRON, METAL) end
			if i < n - 1 then
				local run = 7
				b:box("Stair", 1.6, 0.2, math.sqrt(run ^ 2 + H ^ 2), 0, y + H / 2 - 0.3, -3, "3c4046", M.DiamondPlate, { rot = CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.atan2(H, run), 0, 0) })
			end
		end
		b:box("DropLadder", 1.4, 6, 0.15, 4, -6.2, -3.4, IRON, METAL)
	end, { hung = true })
	def("Balcony", "back", function(b, o)
		local w = o.w or 8
		b:box("Deck", w, 0.4, 3.4, 0, -0.4, -1.7, o.main or "b8b2a7", M.Concrete)
		b:box("Rail", w, 0.15, 0.2, 0, 2.8, -3.3, IRON, METAL)
		for _, s in { -1, 1 } do b:box("Rail", 0.2, 0.15, 3.3, s * (w / 2 - 0.1), 2.8, -1.7, IRON, METAL) end
		for i = 0, math.floor(w / 1.2) do b:box("Bar", 0.1, 2.8, 0.1, -w / 2 + 0.1 + i * (w - 0.2) / math.floor(w / 1.2), 0, -3.3, IRON, METAL) end
	end, { hung = true })
	def("Cornice", "back", function(b, o) -- a ledge along a wall
		b:box("Ledge", o.w or 20, o.h or 0.8, 0.8, 0, 0, -0.4, o.main or "d8ccb6", M.Concrete)
		b:box("Lip", (o.w or 20) + 0.2, 0.3, 1.1, 0, o.h or 0.8, -0.5, o.main or "d8ccb6", M.Concrete)
	end, { hung = true })
	def("Shutters", "back", function(b, o) -- beside a window: w = the window's width
		for _, s in { -1, 1 } do b:box("Shutter", 1.1, o.h or 5.5, 0.15, s * ((o.w or 6) / 2 + 0.6), 0, -0.1, o.main or "355c4a", PLANKS, { CanCollide = false }) end
	end, { hung = true })
	def("WindowBox", "back", function(b, o)
		local w = o.w or 4
		b:box("Box", w, 0.8, 0.9, 0, 0, -0.5, o.wood or "6b4a31", WOOD)
		for i = 1, 4 do b:ball("Flowers", 0.75, -w / 2 + w / 4 * (i - 0.5), 1, -0.5, if i % 2 == 0 then (o.main or "c8452f") else "5d8c4a", M.Grass, { CanCollide = false }) end
	end, { hung = true })
	def("ACUnit", "back", function(b, o)
		b:box("Body", 2.2, 1.6, 1.4, 0, 0, -0.7, "c9c9c2", METAL)
		b:box("Grille", 1.9, 1.3, 0.06, 0, 0.15, -1.43, "7d8288", METAL)
		b:box("Bracket", 2, 0.12, 1.2, 0, -0.12, -0.6, "303236", METAL)
	end, { hung = true })
	def("DrainPipe", "back", function(b, o)
		b:cyl("Pipe", 0.4, o.h or 20, 0, 0, -0.3, o.main or "55585e", METAL, { CanCollide = false })
	end, { hung = true })
	def("OutsideLamp", "back", function(b, o)
		b:box("Plate", 0.5, 0.8, 0.12, 0, 0, -0.06, IRON, METAL)
		b:box("Arm", 0.12, 0.12, 0.7, 0, 0.6, -0.4, IRON, METAL)
		b:light(b:box("Lantern", 0.7, 0.9, 0.7, 0, -0.2, -0.85, "ffe2a8", GLASS), 16, 1)
	end, { hung = true })
	def("BarberPole", "back", function(b, o)
		b:box("Plate", 0.8, 4, 0.15, 0, 0, -0.08, "b9bcc0", METAL)
		for _, y in { 0.2, 3.4 } do b:cyl("Cap", 0.9, 0.4, 0, y, -0.65, "c9a24a", METAL) end
		for i = 0, 6 do b:cyl("Stripe", 0.65, 0.4, 0, 0.6 + i * 0.4, -0.65, ({ "c23b2e", "f4f1e8", "2f5f9a" })[i % 3 + 1], SMOOTH) end
	end, { hung = true })
	-- Three steps up are not needed (floors are 0.4 over the sidewalk): a porch is a slab, posts and a roof.
	def("Porch", "back", function(b, o)
		local w, d = o.w or 9, o.d or 4
		local c = o.main or "e4dcc8"
		b:box("Slab", w, 0.35, d, 0, -0.4, -d / 2 - 0.02, "a8a094", M.Concrete)
		for _, s in { -1, 1 } do b:box("Post", 0.5, 9.6, 0.5, s * (w / 2 - 0.5), -0.05, -d + 0.5, c, WOOD) end
		b:box("Beam", w, 0.6, 0.6, 0, 9.55, -d + 0.5, c, WOOD)
		b:box("Roof", w + 0.8, 0.3, d + 0.8, 0, 10.4, -d / 2 - 0.5, o.accent or "4a4f57", M.Slate, { rot = CFrame.Angles(math.rad(-8), 0, 0) })
	end)
	-- A pitched roof to stand on a flat one. w along the ridge, d across it. centre anchor, up = roof top.
	def("GableRoof", "centre", function(b, o)
		local w, d, h = o.w or 20, o.d or 22, o.h or 7
		for _, s in { -1, 1 } do
			local p = Instance.new("WedgePart")
			p.Name = "Pitch"
			p.Anchored = true
			p.Size = Vector3.new(w, h, d / 2)
			p.CFrame = b.origin * CFrame.new(0, h / 2, s * d / 4) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0)
			p.Color = Color3.fromHex(o.main or "5b3d34")
			p.Material = o.material or M.Slate
			p.Parent = b.model
		end
		b:box("Ridge", w + 0.4, 0.4, 0.8, 0, h - 0.2, 0, o.accent or "3a2822", M.Slate)
	end)
	def("Chimney", "centre", function(b, o)
		b:box("Stack", 2, o.h or 6, 2, 0, 0, 0, o.main or "8a5242", M.Brick)
		b:box("Cap", 2.5, 0.4, 2.5, 0, o.h or 6, 0, "a8a094", M.Concrete)
		for _, s in { -1, 1 } do b:cyl("Pot", 0.6, 0.9, s * 0.5, (o.h or 6) + 0.4, 0, "a65a3a", M.Slate) end
	end)
	def("RoofUnit", "centre", function(b, o)
		b:box("Body", 5, 2.6, 3.6, 0, 0.3, 0, "b9bcb8", METAL)
		b:box("Feet", 4.6, 0.3, 3, 0, 0, 0, "303236", METAL)
		b:cyl("Fan", 2.4, 0.2, -1, 2.9, 0, "3c4046", METAL)
		b:box("Duct", 1.4, 1.2, 1.4, 1.5, 2.9, 0, "9a9e9a", METAL)
	end)
	def("WaterTank", "centre", function(b, o)
		for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do b:box("Leg", 0.4, 5, 0.4, sx * 2, 0, sz * 2, "3c4046", METAL) end end
		b:box("Deck", 5.4, 0.3, 5.4, 0, 5, 0, "4a3426", WOOD)
		b:cyl("Tank", 5, 5.4, 0, 5.3, 0, o.main or "7d5a3e", PLANKS)
		b:cyl("Lid", 5.4, 0.4, 0, 10.7, 0, "3c4046", METAL)
		b:cyl("LidTop", 3, 0.7, 0, 11.1, 0, "3c4046", METAL)
	end)
	def("RoofVent", "centre", function(b, o)
		b:cyl("Pipe", 0.8, 1.8, 0, 0, 0, "8f949a", METAL)
		b:cyl("Hat", 1.4, 0.3, 0, 1.8, 0, "8f949a", METAL)
	end)
	def("RoofHatch", "centre", function(b, o)
		b:box("Hut", 6, 7.5, 6, 0, 0, 0, o.main or "a8a094", M.Concrete)
		b:box("Lid", 6.6, 0.4, 6.6, 0, 7.5, 0, "4a4f57", M.Slate)
		b:box("RoofDoor", 3, 6.4, 0.2, 0, 0.1, -3.1, "55585e", METAL)
	end)
	def("Antenna", "centre", function(b, o)
		b:cyl("Mast", 0.2, 7, 0, 0, 0, "8f949a", METAL)
		for i = 0, 2 do b:box("Bar", 2.6 - i * 0.6, 0.1, 0.1, 0, 5 + i * 0.7, 0, "8f949a", METAL) end
	end)
	def("Dish", "centre", function(b, o)
		b:cyl("Post", 0.25, 1.4, 0, 0, 0, "8f949a", METAL)
		b:cyl("Plate", 2, 0.2, 0, 1.6, -0.3, "e6e6e2", METAL)
	end)

	------------------------------------------------------------ street (stand on the sidewalk, y 0.6)
	def("StreetLight", "back", function(b, o) -- back = the building side, the arm reaches forward over the road
		b:box("Foot", 1.1, 1, 1.1, 0, 0, -0.6, IRON, METAL)
		b:box("Post", 0.5, 12, 0.5, 0, 1, -0.6, IRON, METAL)
		b:box("Arm", 0.35, 0.35, 3, 0, 12.6, -2.1, IRON, METAL)
		b:light(b:box("Lantern", 1.1, 1, 1.4, 0, 11.7, -3.2, "ffe2a8", GLASS), 34, 1.4, "ffd9a0")
	end)
	def("TrafficLight", "back", function(b, o) -- front = the cars that look at it
		b:cyl("Foot", 1.1, 0.5, 0, 0, -0.6, "303236", METAL)
		b:cyl("Post", 0.45, 13, 0, 0.5, -0.6, "303236", METAL)
		local dir = if o.flip then 1 else -1 -- which side the arm reaches to
		b:rod("Arm", 0.35, o.reach or 9, dir * (o.reach or 9) / 2, 13, -0.6, "x", "303236", METAL)
		for _, at in { { 0, 6.5 }, { dir * ((o.reach or 9) - 0.8), 9.7 } } do
			local x, y = at[1], at[2]
			b:box("Box", 1, 3, 0.8, x, y, -1.3, "1e2022", METAL)
			for i, c in { "5f8f4e", "e0a93a", "c8452f" } do
				local lamp = b:rod("Lamp" .. ({ "Green", "Amber", "Red" })[i], 0.7, 0.12, x, y + 0.5 + (i - 1), -1.75, "z", c, GLASS)
				lamp:SetAttribute("TrafficLamp", ({ "green", "amber", "red" })[i])
			end
		end
	end)
	def("Hydrant", "centre", function(b, o)
		local c = o.main or "c23b2e"
		b:cyl("Foot", 1.1, 0.2, 0, 0, 0, c, METAL)
		b:cyl("Body", 0.8, 1.7, 0, 0.2, 0, c, METAL)
		b:ball("Cap", 0.85, 0, 2, 0, c, METAL)
		b:rod("Nozzle", 0.45, 1.3, 0, 1.3, 0, "x", "b9bcc0", METAL)
	end)
	def("StreetBin", "centre", function(b, o)
		b:cyl("Bin", 1.7, 2.7, 0, 0, 0, o.main or "35503f", METAL)
		b:cyl("Rim", 1.9, 0.25, 0, 2.7, 0, "26262a", METAL)
	end)
	def("Dumpster", "back", function(b, o)
		b:box("Body", 7, 3.2, 3.8, 0, 0.4, -2, o.main or "35503f", METAL)
		for _, x in { -2.8, 2.8 } do b:box("Wheels", 0.5, 0.4, 3, x, 0, -2, "18181a", M.Rubber) end
		for _, s in { -1, 1 } do b:box("Lid", 3.4, 0.2, 3.9, s * 1.75, 3.65, -2, "26262a", SMOOTH, { rot = CFrame.Angles(math.rad(-4), 0, 0) }) end
	end)
	def("Mailbox", "back", function(b, o)
		b:box("Body", 1.7, 2.6, 1.6, 0, 0.6, -0.9, o.main or "2f5f9a", METAL)
		b:rod("Top", 1.6, 1.7, 0, 3.2, -0.9, "x", o.main or "2f5f9a", METAL)
		for _, s in { -1, 1 } do b:box("Leg", 0.2, 0.6, 1.4, s * 0.7, 0, -0.9, "303236", METAL) end
		b:box("Slot", 1.1, 0.12, 0.06, 0, 2.8, -1.73, "18181a", METAL)
	end)
	def("NewsBox", "back", function(b, o)
		b:box("Body", 1.5, 2, 1.3, 0, 1, -0.8, o.main or "d9772f", METAL)
		b:box("Window", 1.1, 0.9, 0.05, 0, 1.8, -1.47, "f0eee6", SMOOTH)
		b:box("Leg", 0.4, 1, 0.4, 0, 0, -0.8, "303236", METAL)
	end)
	def("StreetBench", "back", function(b, o)
		for _, s in { -1, 1 } do b:box("Leg", 0.3, 1.7, 1.7, s * 2.5, 0, -1.1, IRON, METAL) b:box("BackPost", 0.3, 1.9, 0.2, s * 2.5, 1.7, -0.35, IRON, METAL) end
		for i = 0, 2 do b:box("Slat", 6, 0.2, 0.55, 0, 1.7, -0.6 - i * 0.62, o.wood or "7d5a3e", WOOD) end
		for i = 0, 1 do b:box("BackSlat", 6, 0.6, 0.15, 0, 2.3 + i * 0.75, -0.5, o.wood or "7d5a3e", WOOD) end
		for _, x in { -1.4, 1.4 } do b:mark("Spot", x, -1.4, 0, { Activity = "bench", Seat = true, Anim = "bench" }) end
	end)
	def("BusStop", "back", function(b, o)
		b:box("Roof", 11, 0.3, 4.6, 0, 8.2, -2.4, "303236", METAL)
		b:box("BackGlass", 10.4, 6.6, 0.15, 0, 1, -0.4, "9fc0c8", GLASS, CLEAR)
		for _, x in { -5.2, 5.2 } do for _, z in { -0.4, -4.2 } do b:box("Post", 0.3, 8.2, 0.3, x, 0, z, "303236", METAL) end end
		b:box("Bench", 6, 0.3, 1.6, -1.6, 1.8, -1.5, "7d5a3e", WOOD)
		for _, x in { -4.2, 1 } do b:box("BenchLeg", 0.3, 1.8, 1.4, x, 0, -1.5, "303236", METAL) end
		b:text(b:box("Map", 2.4, 3.4, 0.12, 3.4, 3, -0.55, "f0eee6", SMOOTH), Enum.NormalId.Front, o.text or "BUS", "2f5f9a")
		for _, x in { -3.2, 0 } do b:mark("Spot", x, -1.7, 0, { Activity = "bus", Seat = true, Anim = "bench" }) end
	end)
	def("Planter", "centre", function(b, o)
		b:box("Box", o.w or 5, 1.6, 2.2, 0, 0, 0, o.main or "8c8579", M.Concrete)
		for i = 1, 3 do b:ball("Bush", 2, -(o.w or 5) / 2 + (o.w or 5) / 3 * (i - 0.5), 2, 0, if i == 2 then "5d8c4a" else "4c7a3f", M.Grass, { CanCollide = false }) end
	end)
	-- kind: "maple" (round, forked), "birch" (slim, pale), "locust" (flat, wide), "young" (staked),
	-- "scraggly" (half bare), "pine" (parks). seed changes the shape a little. Leaves are ReplicatedStorage.Lump.
	def("StreetTree", "centre", function(b, o)
		local s, kind = o.size or 1, o.kind or "maple"
		local rng = Random.new(o.seed or 1)
		local bark = o.wood or (if kind == "birch" then "cfc8ba" elseif kind == "scraggly" then "54483d" else "5a4231")
		local function limb(name, dia, from, to)
			from, to = from * s, to * s
			local cf = CFrame.lookAt((from + to) / 2, to, if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis) * CFrame.Angles(0, math.pi / 2, 0)
			b:part(name, Vector3.new((to - from).Magnitude, dia * s, dia * s), b.origin * cf, bark, WOOD, { Shape = Enum.PartType.Cylinder, CanCollide = name == "Trunk" })
		end
		local function leaves(x, y, z, w, h, color)
			local p = game.ReplicatedStorage.Lump:Clone()
			for _, c in p:GetChildren() do c:Destroy() end
			for _, t in p:GetTags() do p:RemoveTag(t) end
			p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow, p.Transparency = "Leaves", true, false, false, true, 0
			p.Color, p.Material = Color3.fromHex(color), SMOOTH
			p.Size = Vector3.new(w * rng:NextNumber(0.92, 1.08), h, w * rng:NextNumber(0.92, 1.08)) * s
			p.CFrame = b.origin * CFrame.new(Vector3.new(x + rng:NextNumber(-0.3, 0.3), y, z + rng:NextNumber(-0.3, 0.3)) * s) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2))
			p.Parent = b.into
		end
		local v = Vector3.new
		if kind ~= "pine" and not o.nograte then
			b:box("Soil", 3, 0.05, 3, 0, 0, 0, "3b2f26", M.Ground, { CanCollide = false })
			for _, e in { -1, 1 } do
				b:box("Edge", 4, 0.12, 0.5, 0, 0, e * 1.75, "4a4e52", METAL, { CanCollide = false })
				b:box("Edge", 0.5, 0.12, 3, e * 1.75, 0, 0, "4a4e52", METAL, { CanCollide = false })
			end
		end
		if kind == "maple" then
			local a, c, d = o.main or "4c6b34", o.accent or "5f8040", o.dark or "3c5729"
			limb("Trunk", 1.1, v(0, 0, 0), v(0.1, 5.6, 0))
			limb("Branch", 0.65, v(0, 5, 0), v(-2, 8.6, 0.6)) limb("Branch", 0.65, v(0.1, 5.2, 0), v(1.9, 8.8, -0.7)) limb("Branch", 0.5, v(0, 5.4, 0), v(0.3, 9.5, 1.4))
			leaves(-2.3, 9.4, 0.8, 5.2, 4, d) leaves(2.2, 9.6, -0.9, 5.4, 4.2, a) leaves(0.4, 9.8, 2, 4.8, 3.8, a) leaves(-0.4, 10, -2.1, 4.8, 3.8, d)
			leaves(0, 11.8, 0.1, 5.8, 4.4, c) leaves(-1.2, 12.9, 0.6, 3.6, 2.8, c)
		elseif kind == "birch" then
			local a, c = o.main or "7c9148", o.accent or "93a557"
			limb("Trunk", 0.65, v(0, 0, 0), v(0.25, 7, 0.1)) limb("Branch", 0.45, v(0.25, 6.9, 0.1), v(-0.1, 14, 0))
			limb("Branch", 0.3, v(0.2, 6.6, 0), v(1.6, 9.6, 0.4)) limb("Branch", 0.3, v(0.2, 7.6, 0), v(-1.5, 10.8, -0.5))
			for _, y in { 1.6, 3.1, 4.9 } do b:cyl("Mark", 0.68 * s, 0.14 * s, 0.03 * y * s, y * s, 0.01 * y * s, "4a453f", WOOD, { CanCollide = false }) end
			leaves(1.3, 9.6, 0.4, 3.2, 3, a) leaves(-1.2, 10.8, -0.4, 3.4, 3.2, a) leaves(0.4, 12.4, 0.3, 3.4, 3.4, c) leaves(-0.1, 14.7, 0, 2.5, 3.2, c)
		elseif kind == "locust" then
			local a, c = o.main or "6b8a3c", o.accent or "7f9c4a"
			limb("Trunk", 0.8, v(0, 0, 0), v(-0.3, 6, 0.1))
			limb("Branch", 0.5, v(-0.3, 5.8, 0.1), v(-3, 9.6, 0.8)) limb("Branch", 0.5, v(-0.3, 5.8, 0.1), v(2.8, 10.2, -0.6)) limb("Branch", 0.42, v(-0.3, 5.9, 0.1), v(0.2, 11.4, 0.2)) 
			leaves(-2.4, 10, 0.8, 5, 3.2, a) leaves(2.4, 10.5, -0.6, 5.2, 3.3, a) leaves(0.2, 9.9, 2.2, 4.6, 2.9, a) leaves(-0.2, 10.4, -2.2, 4.6, 3, a) leaves(0, 12, 0, 5.8, 3.4, c)
		elseif kind == "young" then
			local a, c = o.main or "6c8f45", o.accent or "82a455"
			limb("Trunk", 0.42, v(0, 0, 0), v(0.1, 7.4, 0)) limb("Branch", 0.25, v(0.05, 5.8, 0), v(-0.9, 7.8, 0.3))
			for _, e in { -1, 1 } do b:box("Stake", 0.22, 4.2, 0.22, e * 0.95, 0, 0, "8a6c48", WOOD, { CanCollide = false }) end
			b:box("Strap", 1.9, 0.16, 0.12, 0, 3.7, 0.24, "2b2b2b", FABRIC, { CanCollide = false })
			leaves(-0.7, 8, 0.3, 2.6, 2.4, a) leaves(0.7, 8.4, -0.3, 2.7, 2.6, a) leaves(0, 9.9, 0, 2.4, 2.6, c)
		elseif kind == "scraggly" then
			local a, c = o.main or "8a6a34", o.accent or "a07c3c"
			limb("Trunk", 0.85, v(0, 0, 0), v(0.4, 5.2, 0.1)) limb("Trunk", 0.65, v(0.4, 5.1, 0.1), v(-0.1, 8.6, 0))
			limb("Branch", 0.4, v(0.4, 5, 0.1), v(2.7, 8.2, 0.7)) limb("Branch", 0.25, v(2.2, 7.5, 0.55), v(3.5, 10, -0.2)) limb("Branch", 0.38, v(0.1, 7, 0), v(-2.4, 9.6, -0.6)) limb("Branch", 0.22, v(-1.6, 8.8, -0.4), v(-2.4, 11.6, 0.4))
			limb("Branch", 0.32, v(-0.1, 8.4, 0), v(0.7, 11.8, 0.4)) limb("Branch", 0.2, v(0.35, 10.2, 0.2), v(-0.7, 12.4, -0.3))
			leaves(3, 9.2, 0.2, 3.2, 2.2, a) leaves(1.9, 10.4, 0.5, 2.8, 2, c) leaves(-2.2, 9.7, -0.5, 3.4, 2.3, a) leaves(-1.1, 10.9, 0, 2.6, 1.9, c) leaves(0.5, 11.9, 0.3, 2.9, 2.1, c)
		else
			local a, c = o.main or "2f4a35", o.accent or "3a5a40"
			limb("Trunk", 0.9, v(0, 0, 0), v(0, 5, 0)) limb("Branch", 0.5, v(0, 5, 0), v(0, 13, 0))
			-- square pyramids, turned a little on each layer
			for n, l in { { 3.2, 7, 4.6 }, { 5.7, 5.8, 4.4 }, { 8.2, 4.5, 4.2 }, { 10.6, 3.1, 4.4 } } do
				local base = b.origin * CFrame.new(0, l[1] * s, 0) * CFrame.Angles(0, n * 0.65 + rng:NextNumber(0, 0.4), 0)
				for q = 0, 3 do
					local p = Instance.new("CornerWedgePart")
					p.Name, p.Anchored, p.CanCollide, p.CanTouch = "Leaves", true, false, false
					p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
					p.Color, p.Material = Color3.fromHex(if n % 2 == 0 then c else a), SMOOTH
					p.Size = Vector3.new(l[2] / 2, l[3], l[2] / 2) * s
					-- the tall corner of a corner wedge is at +X, -Z: put it on the trunk
					p.CFrame = base * CFrame.Angles(0, q * math.pi / 2, 0) * CFrame.new(-l[2] / 4 * s, l[3] / 2 * s, l[2] / 4 * s)
					p.Parent = b.into
				end
			end
		end
	end)

	def("PowerPole", "centre", function(b, o)
		b:cyl("Pole", 0.9, 24, 0, 0, 0, "5b4330", WOOD)
		for i = 0, 1 do b:box("Arm", 7, 0.4, 0.4, 0, 19.5 + i * 2.4, -0.5, "4a3426", WOOD) end
		b:cyl("Transformer", 1.6, 2.6, 1.4, 15.6, 0, "8f949a", METAL)
	end)
	def("ChainFence", "centre", function(b, o)
		local w, h = o.w or 12, o.h or 7
		local n = math.max(1, math.round(w / 8))
		for i = 0, n do b:cyl("Post", 0.3, h, -w / 2 + i * w / n, 0, 0, "8f949a", METAL) end
		b:rod("Rail", 0.2, w, 0, h - 0.1, 0, "x", "8f949a", METAL)
		b:box("Mesh", w, h - 0.4, 0.12, 0, 0.2, 0, "9aa0a4", M.DiamondPlate, { Transparency = 0.55, CastShadow = false, CanCollide = true })
	end)
	def("WoodFence", "centre", function(b, o)
		local w = o.w or 12
		b:box("Boards", w, o.h or 5.5, 0.25, 0, 0.2, 0, o.main or "6b4a31", PLANKS)
		for i = 0, math.max(1, math.round(w / 8)) do b:box("Post", 0.5, (o.h or 5.5) + 0.6, 0.5, -w / 2 + 0.25 + i * (w - 0.5) / math.max(1, math.round(w / 8)), 0, 0.35, "4a3426", WOOD) end
	end)
	def("Bollard", "centre", function(b, o) b:cyl("Bollard", 0.7, 3, 0, 0, 0, o.main or IRON, METAL) end)
	def("BikeRack", "centre", function(b, o)
		for i = -1, 1 do
			for _, s in { -1, 1 } do b:box("Leg", 0.15, 2.6, 0.15, i * 1.8, 0, s * 0.9, "8f949a", METAL) end
			b:box("Bar", 0.15, 0.15, 1.95, i * 1.8, 2.6, 0, "8f949a", METAL)
		end
	end)
	def("SandwichBoard", "centre", function(b, o)
		for _, s in { -1, 1 } do
			local board = b:box("Board", 2, 3, 0.12, 0, 0, s * 0.5, "26302c", WOOD, { rot = CFrame.Angles(math.rad(s * -14), 0, 0) })
			b:text(board, if s < 0 then Enum.NormalId.Front else Enum.NormalId.Back, o.text or "OPEN", o.color or "f4e6c0", Enum.Font.PatrickHand)
		end
	end)
	def("StreetSign", "centre", function(b, o) -- text = this road, text2 = the crossing road
		b:cyl("Post", 0.25, 10, 0, 0, 0, "55585e", METAL)
		for i, t in { o.text or "STREET", o.text2 } do
			local sign = b:box("Name", 4.6, 0.9, 0.12, 0, 7.9 + i, 0, "2f6b4a", METAL, { rot = CFrame.Angles(0, if i == 2 then math.pi / 2 else 0, 0) })
			b:text(sign, Enum.NormalId.Front, t, "f4f4f0")
			b:text(sign, Enum.NormalId.Back, t, "f4f4f0")
		end
	end)
	-- Painted lines beside the kerb. A car fits between them, its nose along the front.
	def("ParkingBay", "centre", function(b, o)
		for _, s in { -1, 1 } do b:box("Line", 8, 0.05, 0.4, 0, 0, s * 9, "e6e2d6", SMOOTH, { CanCollide = false }) end
		b.model:SetAttribute("ParkingBay", true)
		b:mark("Slot", 0, 0, 0, { Holds = "car" })
	end, { flat = true })
	def("Crosswalk", "centre", function(b, o) -- w = across the road, stripes run along the road (front)
		local w = o.w or 28
		local n = math.floor(w / 3)
		for i = 1, n do b:box("Stripe", 1.5, 0.05, 6, -w / 2 + w / n * (i - 0.5), 0, 0, "e6e2d6", SMOOTH, { CanCollide = false }) end
	end, { flat = true })
	def("Manhole", "centre", function(b, o) b:cyl("Cover", 3, 0.06, 0, 0, 0, "3c4046", M.DiamondPlate, { CanCollide = false }) end, { flat = true })
	def("TrashBags", "centre", function(b, o)
		for i = 1, 3 do b:ball("Bag", 1.7 - i * 0.15, (i - 2) * 1.1, 0.8, (i % 2) * 0.7, "1e1e22", SMOOTH, { CanCollide = false }) end
	end)
end
