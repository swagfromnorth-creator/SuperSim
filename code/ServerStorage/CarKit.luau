--!strict
-- Studio tool: builds the city's cars into ServerStorage.Cars. The game never runs this.
--
-- A car is a Model on its wheels, y = 0 at the road, -Z is forward. PrimaryPart = Chassis.
-- Every piece that can come off is its own Model (Door_FL, Glass_Front, Hood, Wheel_FL...):
--   its parts are welded to its Main part, and Main is held on by ONE WeldConstraint
--   called "Hold". Destroy Hold (and unanchor) and the piece falls off.
--   Attribute Tough = how fast a hit has to be (studs/s) to knock it off or smash it.
-- Attachments on Chassis: Driver, Passenger, BackLeft, BackRight = where a seated person's
--   HumanoidRootPart goes (LSitChair pose); GripFront, GripBack, GripLeft, GripRight,
--   GripUnder = where a hero takes hold.
-- Attributes: Kind, Length, Width, Height, Paints (hex list; parts named Paint* take it).
local Kit = {}

local TRIM, DARK, CHROME, GLASS, SEAT = "24262b", "15161a", "c4c9ce", "86a6b8", "4a4038"
local M = Enum.Material
export type Spec = { [string]: any }

function Kit.build(name: string, s: Spec): Model
	local car = Instance.new("Model")
	car.Name = name
	local paint = s.paints[1]
	local W, L = s.width, s.length
	local zF, zB = -L / 2, L / 2
	local belt, roof = s.belt, s.roof
	local fa, ra, R, A = s.front, s.rear, s.wheel or 1.25, (s.wheel or 1.25) + 0.22
	local floor, sill = 1, 1.2
	local archTop = R + A * 0.85
	local group: Model = car
	local chassis: Part

	local function finish(p: BasePart, n: string, size: Vector3, cf: CFrame, c: string, mat: Enum.Material?, props: any?): any
		p.Name = n
		p.Size, p.CFrame, p.Color, p.Material = size, cf, Color3.fromHex(c), mat or M.SmoothPlastic
		p.Anchored = true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		for k, v in props or {} do (p :: any)[k] = v end
		p.Parent = group
		return p
	end
	local function box(n: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, c: string, mat: any?, props: any?): Part
		return finish(Instance.new("Part"), n, Vector3.new(math.abs(x1 - x0), y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), c, mat, props)
	end
	-- tall at the back; flip = tall at the front
	local function wedge(n: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, flip: boolean, c: string, mat: any?, props: any?): WedgePart
		return finish(Instance.new("WedgePart"), n, Vector3.new(math.abs(x1 - x0), y1 - y0, z1 - z0),
			CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) * CFrame.Angles(0, if flip then math.pi else 0, 0), c, mat, props)
	end
	-- a flat bar from one point of the side view to another
	local function slope(n: string, x0: number, x1: number, y0: number, z0: number, y1: number, z1: number, thick: number, c: string, mat: any?, props: any?): Part
		local a, b = Vector3.new((x0 + x1) / 2, y0, z0), Vector3.new((x0 + x1) / 2, y1, z1)
		return finish(Instance.new("Part"), n, Vector3.new(math.abs(x1 - x0), thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), c, mat, props)
	end
	local glass = { Transparency = 0.5, Reflectance = 0.12, CastShadow = false }
	local soft = { CanCollide = false, CastShadow = false }

	-- pieces that come off
	local function piece(n: string, tough: number, onto: BasePart?, make: () -> BasePart): BasePart
		local before = group
		group = Instance.new("Model")
		group.Name = n
		group:SetAttribute("Tough", tough)
		local main = make()
		group.PrimaryPart = main
		for _, p in group:GetDescendants() do
			if p:IsA("BasePart") and p ~= main then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = main, p, main
			end
		end
		local hold = Instance.new("WeldConstraint")
		hold.Name = "Hold"
		hold.Part0, hold.Part1, hold.Parent = onto or chassis, main, main
		group.Parent = car
		group = before
		return main
	end

	---------------------------------------------------------------- the frame everything hangs on
	chassis = box("Chassis", -W / 2 + 1.2, W / 2 - 1.2, 0.6, floor, zF + 0.3, zB - 0.3, DARK, M.Metal)
	car.PrimaryPart = chassis
	local body: { BasePart } = {}
	local function keep(p: BasePart) table.insert(body, p) end
	local inX = W / 2 - 0.3
	keep(box("Floor", -inX, inX, 0.75, floor, fa + A, ra - A, DARK, M.Metal))
	keep(box("Firewall", -inX, inX, floor, belt - 0.3, s.cowl - 0.25, s.cowl, DARK))
	keep(box("Engine", -W / 2 + 1.5, W / 2 - 1.5, floor, belt - 0.75, zF + 0.7, s.cowl - 0.4, "3a3d42", M.DiamondPlate))
	keep(box("Dash", -inX, inX, belt - 1.1, belt - 0.15, s.cowl, s.cowl + 0.7, TRIM))

	---------------------------------------------------------------- sides
	local doorA, doorB, mid = fa + A, ra - A, s.pillar
	local bevel = 0.8
	for _, side in { -1, 1 } do
		local x0, x1 = side * (W / 2 - 0.3), side * W / 2
		local tag = if side < 0 then "L" else "R"
		local function p(n: string, y0: number, y1: number, z0: number, z1: number) keep(box("Paint" .. n, x0, x1, y0, y1, z0, z1, paint)) end
		piece("Fender_" .. tag, 95, nil, function()
			local main = box("PaintFender", x0, x1, archTop, belt, fa - A, fa + A - 0.03, paint)
			box("PaintNose", x0, x1, 0.9, belt - 0.6, zF, zF + bevel, paint)
			wedge("PaintNoseTop", x0, x1, belt - 0.6, belt, zF, zF + bevel, false, paint)
			if fa - A > zF + bevel then box("PaintNoseBack", x0, x1, 0.9, belt, zF + bevel, fa - A, paint) end
			return main
		end)
		-- round off the wheel arches
		for _, axle in { fa, ra } do
			for _, d in { -1, 1 } do
				local z0, z1 = axle + d * A, axle + d * (A - 0.55)
				local w = wedge("PaintArch", x0, x1, archTop - 0.55, archTop, math.min(z0, z1), math.max(z0, z1), d > 0, paint)
				w.CFrame *= CFrame.Angles(math.pi, 0, 0) -- point down
				keep(w)
			end
			keep(box("Well", side * (W / 2 - 1.2), side * (W / 2 - 1.3), floor, archTop, axle - A, axle + A, DARK, nil, soft))
			keep(box("WellTop", side * (W / 2 - 1.3), side * (W / 2 - 0.3), archTop, archTop + 0.1, axle - A, axle + A, DARK, nil, soft))
		end
		keep(box("Sill", x0, x1, 0.75, sill, doorA, doorB, TRIM))
		p("QuarterTop", archTop, belt, ra - A + 0.03, ra + A)
		if zB - 0.5 > ra + A then p("QuarterBack", 0.9, belt, ra + A, zB - 0.5) end
		p("Tail", 0.9, belt - 0.4, zB - 0.5, zB)
		keep(wedge("PaintTailTop", x0, x1, belt - 0.4, belt, zB - 0.5, zB, true, paint))

		-- doors, with their windows riding on them
		local gx0, gx1 = side * (W / 2 - 0.42), side * (W / 2 - 0.3)
		local top = roof - 0.3
		local function door(n: string, z0: number, z1: number, handleBack: boolean): BasePart
			return piece(n, 80, nil, function()
				local main = box("PaintDoor", x0, x1, sill + 0.03, belt, z0 + 0.03, z1 - 0.03, s.doorPaint or paint)
				main:SetAttribute("FixedPaint", s.doorPaint ~= nil)
				local hz = if handleBack then z1 - 0.75 else z0 + 0.75
				box("Handle", x1, x1 + side * 0.08, belt - 0.62, belt - 0.47, hz - 0.35, hz + 0.35, CHROME, M.Metal, soft)
				box("Rub", x1, x1 + side * 0.05, 1.75, 1.95, z0 + 0.1, z1 - 0.1, TRIM, nil, soft)
				box("Card", x0 - side * 0.02, x0 - side * 0.12, sill + 0.1, belt - 0.05, z0 + 0.15, z1 - 0.15, SEAT, nil, soft)
				return main
			end)
		end
		local frontDoor = door("Door_F" .. tag, doorA, mid, true)
		piece("Glass_F" .. tag, 25, frontDoor, function()
			local main = box("Glass", gx0, gx1, belt, top, s.roofFront, mid - 0.1, GLASS, M.Glass, glass)
			wedge("Glass", gx0, gx1, belt, top, s.cowl, s.roofFront, false, GLASS, M.Glass, glass)
			return main
		end)
		piece("Mirror_" .. tag, 40, frontDoor, function()
			return box("PaintMirror", x1, x1 + side * 0.65, belt - 0.05, belt + 0.5, s.cowl + 0.75, s.cowl + 1.05, s.trimMirror and TRIM or paint, nil, soft)
		end)
		if doorB - mid > 1.5 then
			local backDoor = if s.cargo then nil else door("Door_B" .. tag, mid, doorB, true)
			if s.cargo then p("Cargo", sill, belt, mid + 0.03, doorB - 0.03) end
			if s.blind then
				p("CargoTop", belt, top, mid + 0.1, s.roofBack)
			elseif s.roofBack - mid > 1 then
				piece("Glass_B" .. tag, 25, backDoor, function()
					return box("Glass", gx0, gx1, belt, top, mid + 0.1, s.roofBack, GLASS, M.Glass, glass)
				end)
			end
		end
		if s.deck - s.roofBack > 0.3 then
			-- behind the last window: painted, it carries the roof
			keep(wedge("PaintSail", x0, side * (W / 2 - 0.45), belt, top, s.roofBack, s.deck, true, paint))
		end
		-- pillars
		local px0, px1 = side * (W / 2 - 0.55), side * (W / 2 - 0.25)
		keep(slope("PaintPillarA", px0, px1, belt, s.cowl, roof - 0.15, s.roofFront, 0.26, paint))
		keep(box("PillarB", px0, px1, belt, top, mid - 0.1, mid + 0.1, TRIM))
		if s.deck - s.roofBack > 0.05 then keep(slope("PaintPillarC", px0, px1, roof - 0.15, s.roofBack, belt, s.deck, 0.3, paint)) else keep(box("PaintPillarC", px0, px1, belt, top, s.roofBack - 0.3, s.roofBack, paint)) end
	end

	---------------------------------------------------------------- glass, roof, hood, tail
	local gw = W / 2 - 0.55
	piece("Glass_Front", 30, nil, function() return slope("Glass", -gw, gw, belt, s.cowl, roof - 0.15, s.roofFront, 0.12, GLASS, M.Glass, glass) end)
	if not s.blind then
		piece("Glass_Back", 30, nil, function() return slope("Glass", -gw, gw, roof - 0.15, s.roofBack, belt, s.deck, 0.12, GLASS, M.Glass, glass) end)
	end
	piece("Roof", 130, nil, function()
		local main = box("PaintRoof", -W / 2 + 0.25, W / 2 - 0.25, roof - 0.3, roof - 0.08, s.roofFront - 0.1, s.roofBack + 0.1, paint)
		box("PaintRoofTop", -W / 2 + 0.6, W / 2 - 0.6, roof - 0.08, roof + 0.06, s.roofFront + 0.25, s.roofBack - 0.25, paint)
		return main
	end)
	piece("Hood", 70, nil, function()
		local main = box("PaintHood", -inX + 0.03, inX - 0.03, belt - 0.25, belt, zF + bevel, s.cowl - 0.03, paint)
		wedge("PaintHoodNose", -inX + 0.03, inX - 0.03, belt - 0.6, belt, zF, zF + bevel, false, paint)
		box("PaintHoodRise", -W / 2 + 1.5, W / 2 - 1.5, belt, belt + 0.12, zF + bevel + 0.5, s.cowl - 0.35, paint)
		return main
	end)
	if s.bed then
		keep(box("PaintCabBack", -inX, inX, floor, belt, s.deck, s.deck + 0.25, paint))
		keep(box("BedFloor", -inX, inX, archTop + 0.1, archTop + 0.3, s.deck + 0.25, zB - 0.25, TRIM, M.DiamondPlate))
		for _, side in { -1, 1 } do keep(box("BedRail", side * (W / 2 - 0.4), side * (W / 2 + 0.02), belt, belt + 0.12, s.deck + 0.2, zB - 0.5, TRIM)) end
		piece("Trunk", 70, nil, function() return box("PaintTailgate", -inX + 0.03, inX - 0.03, 1.7, belt, zB - 0.25, zB, paint) end)
	elseif s.deck < zB - 1 then
		piece("Trunk", 70, nil, function()
			local main = box("PaintTrunk", -inX + 0.03, inX - 0.03, belt - 0.25, belt, s.deck + 0.03, zB - 0.5, paint)
			wedge("PaintTrunkEdge", -inX + 0.03, inX - 0.03, belt - 0.4, belt, zB - 0.5, zB, true, paint)
			box("PaintTrunkFace", -inX + 0.03, inX - 0.03, 1.7, belt - 0.4, zB - 0.3, zB, paint)
			return main
		end)
		keep(box("Shelf", -inX, inX, belt - 0.4, belt - 0.25, s.deck - 1.4, s.deck, TRIM))
	else
		piece("Trunk", 70, nil, function()
			local main = box("PaintHatch", -inX + 0.03, inX - 0.03, 1.7, belt - (if s.blind then 0 else 0.4), zB - 0.3, zB, paint)
			if s.blind then
				box("PaintBackDoorTop", -inX + 0.03, inX - 0.03, belt, roof - 0.35, zB - 0.3, zB, paint)
				box("Seam", -0.04, 0.04, 1.8, roof - 0.5, zB, zB + 0.03, DARK, nil, soft)
				box("Handle", 0.2, 0.35, 2.9, 3.7, zB, zB + 0.1, CHROME, M.Metal, soft)
			else
				wedge("PaintHatchEdge", -inX + 0.03, inX - 0.03, belt - 0.4, belt, zB - 0.5, zB, true, paint)
			end
			return main
		end)
	end

	---------------------------------------------------------------- front and back ends
	keep(box("Grille", -W / 2 + 2, W / 2 - 2, 1.65, belt - 0.7, zF + 0.02, zF + 0.3, DARK, M.DiamondPlate))
	for i = 1, 3 do local y = 1.65 + (belt - 0.7 - 1.65) * i / 4 keep(box("GrilleBar", -W / 2 + 2.05, W / 2 - 2.05, y - 0.04, y + 0.04, zF - 0.03, zF + 0.05, CHROME, M.Metal, soft)) end
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		piece("Headlight_" .. tag, 35, nil, function()
			local main = box("Headlight", side * (W / 2 - 1.95), side * (W / 2 - 0.35), 1.75, belt - 0.72, zF - 0.02, zF + 0.25, "fff3d6", M.Glass, { CastShadow = false })
			box("Blinker", side * (W / 2 - 0.35), side * (W / 2 + 0.02), 1.85, belt - 0.8, zF - 0.02, zF + 0.4, "e08a2c", M.Glass, soft)
			return main
		end)
		piece("Taillight_" .. tag, 35, nil, function()
			local h1 = belt - 0.5
			return box("Taillight", side * (W / 2 - 1.5), side * (W / 2 + 0.02), h1 - 0.6, h1, zB - 0.2, zB + 0.04, "a81e24", M.Glass, { CastShadow = false })
		end)
	end
	keep(box("PaintBack", -inX, inX, 0.95, 1.67, zB - 0.3, zB - 0.02, paint))
	for _, e in { { "Front", zF, -1 }, { "Back", zB, 1 } } do
		piece("Bumper_" .. e[1], 60, nil, function()
			local z: number, d: number = e[2], e[3]
			local a, b = z - d * 0.1, z + d * 0.42
			local main = box("Bumper", -W / 2 - 0.03, W / 2 + 0.03, 0.85, 1.6, math.min(a, b), math.max(a, b), s.chromeBumper and CHROME or TRIM, s.chromeBumper and M.Metal or nil)
			box("Plate", -0.8, 0.8, 1, 1.48, math.min(b, b + d * 0.05), math.max(b, b + d * 0.05), "e6e3d6", nil, soft)
			return main
		end)
	end
	keep(box("Exhaust", W / 2 - 2, W / 2 - 1.7, 0.55, 0.85, zB - 1.2, zB + 0.3, CHROME, M.Metal, soft))

	---------------------------------------------------------------- wheels
	for _, w in { { "FL", -1, fa }, { "FR", 1, fa }, { "BL", -1, ra }, { "BR", 1, ra } } do
		piece("Wheel_" .. w[1], 100, nil, function()
			local side: number = w[2]
			local at = CFrame.new(side * (W / 2 - 0.55), R, w[3])
			local function disc(n: string, d: number, thick: number, out: number, c: string, mat: any?, props: any?): Part
				local p = finish(Instance.new("Part"), n, Vector3.new(thick, d, d), at * CFrame.new(side * out, 0, 0), c, mat, props)
				p.Shape = Enum.PartType.Cylinder
				return p
			end
			local main = disc("Tire", R * 2, 0.95, 0, "1b1b1d", M.Rubber)
			disc("Rim", R * 1.3, 0.1, 0.45, s.rim or CHROME, M.Metal, soft)
			disc("Cap", R * 0.45, 0.1, 0.5, TRIM, nil, soft)
			for i = 0, 1 do
				finish(Instance.new("Part"), "Spoke", Vector3.new(0.06, R * 1.2, 0.2), at * CFrame.new(side * 0.5, 0, 0) * CFrame.Angles(math.rad(45 + 90 * i), 0, 0), DARK, M.Metal, soft)
			end
			return main
		end)
	end

	---------------------------------------------------------------- inside
	local seats = { Driver = { -1.65, s.seat }, Passenger = { 1.65, s.seat } }
	if s.backSeat then seats.BackLeft, seats.BackRight = { -1.65, s.backSeat }, { 1.65, s.backSeat } end
	local lift = s.seatLift or 0
	for n, at in seats do
		local x: number, z: number = at[1], at[2]
		keep(box("Seat", x - 1.25, x + 1.25, floor, 1.3 + lift, z - 1.3, z + 0.7, SEAT, M.Fabric, soft))
		keep(box("SeatBack", x - 1.25, x + 1.25, 1.3 + lift, 3.7 + lift, z + 0.55, z + 0.95, SEAT, M.Fabric, soft))
		keep(box("HeadRest", x - 0.55, x + 0.55, 3.75 + lift, 4.45 + lift, z + 0.62, z + 0.9, SEAT, M.Fabric, soft))
		local a = Instance.new("Attachment")
		a.Name = n
		a.Parent = chassis
		a.WorldCFrame = CFrame.new(x, 2.8 + lift, z)
	end
	do
		local at = CFrame.new(-1.65, 3 + lift * 0.6, s.seat - 1.75) * CFrame.Angles(math.rad(-25), 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		local rim = finish(Instance.new("Part"), "SteeringWheel", Vector3.new(0.14, 1.5, 1.5), at, DARK, nil, soft)
		rim.Shape = Enum.PartType.Cylinder
		keep(rim)
		local hub = finish(Instance.new("Part"), "SteeringHub", Vector3.new(0.18, 1.1, 1.1), at, "3b3e44", nil, soft)
		hub.Shape = Enum.PartType.Cylinder
		keep(hub)
	end
	if s.extra then s.extra(piece, box, keep) end

	for _, p in body do
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = chassis, p, chassis
	end
	for n, at in { GripFront = CFrame.new(0, 1.2, zF - 0.4), GripBack = CFrame.new(0, 1.2, zB + 0.4) * CFrame.Angles(0, math.pi, 0),
		GripLeft = CFrame.new(-W / 2, 1, 0) * CFrame.Angles(0, -math.pi / 2, 0), GripRight = CFrame.new(W / 2, 1, 0) * CFrame.Angles(0, math.pi / 2, 0), GripUnder = CFrame.new(0, 0.6, 0) } do
		local a = Instance.new("Attachment")
		a.Name = n
		a.Parent = chassis
		a.WorldCFrame = at
	end
	car:SetAttribute("Kind", name)
	car:SetAttribute("Length", L + 0.9)
	car:SetAttribute("Width", W)
	car:SetAttribute("Height", roof)
	car:SetAttribute("Paints", table.concat(s.paints, ","))
	return car
end

function Kit.paint(car: Model, hex: string)
	for _, p in car:GetDescendants() do
		if p:IsA("BasePart") and p.Name:find("^Paint") and not p:GetAttribute("FixedPaint") then p.Color = Color3.fromHex(hex) end
	end
end

local function sedan(over: Spec): Spec
	local s: Spec = { length = 17, width = 7.6, belt = 3.2, roof = 5.75, front = -5.3, rear = 5.3, cowl = -3.7, roofFront = -1.7, pillar = 0.35, roofBack = 3.5, deck = 5.4,
		seat = -0.6, backSeat = 2.65, paints = { "7d2b2b", "2f4a66", "d9d6cc", "3b3f45", "4e6650", "b7a27c" } }
	for k, v in over do s[k] = v end
	return s
end

Kit.specs = {
	Sedan = sedan({}),
	Taxi = sedan({ paints = { "e3a917" }, chromeBumper = true, trimMirror = true, extra = function(piece: any, box: any)
		piece("RoofSign", 45, nil, function()
			local p = box("Sign", -1.3, 1.3, 5.81, 6.5, 0.2, 0.9, "f4efdc", nil, { CastShadow = false })
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				local g = Instance.new("SurfaceGui")
				g.Face, g.SizingMode, g.PixelsPerStud, g.MaxDistance = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 150
				local l = Instance.new("TextLabel")
				l.Size, l.BackgroundTransparency, l.Text, l.TextScaled = UDim2.fromScale(1, 1), 1, "TAXI", true
				l.Font, l.TextColor3 = Enum.Font.GothamBold, Color3.fromHex("1d1f23")
				l.Parent, g.Parent = g, p
			end
			return p
		end)
	end }),
	Police = sedan({ paints = { "1f2937" }, doorPaint = "e9ebee", rim = "2c2f35", trimMirror = true, extra = function(piece: any, box: any)
		piece("LightBar", 50, nil, function()
			local p = box("Bar", -2.4, 2.4, 5.81, 6.0, 0, 0.9, "24262b")
			box("LightRed", -2.35, -0.35, 6.0, 6.4, 0.08, 0.82, "c02a2f", Enum.Material.Glass, { CastShadow = false })
			box("LightBlue", 0.35, 2.35, 6.0, 6.4, 0.08, 0.82, "2a55c0", Enum.Material.Glass, { CastShadow = false })
			return p
		end)
		piece("PushBar", 110, nil, function()
			local p = box("Bar", -1.9, 1.9, 2.1, 2.35, -9.25, -9, "24262b", Enum.Material.Metal)
			box("Bar", -1.9, -1.6, 0.9, 2.5, -9.25, -9, "24262b", Enum.Material.Metal)
			box("Bar", 1.6, 1.9, 0.9, 2.5, -9.25, -9, "24262b", Enum.Material.Metal)
			return p
		end)
	end }),
	Hatchback = { length = 14.4, width = 7.4, belt = 3.2, roof = 5.8, front = -4.5, rear = 4.7, cowl = -3.3, roofFront = -1.5, pillar = 0.8, roofBack = 5.4, deck = 7,
		seat = -0.4, backSeat = 3, paints = { "c8602f", "3f7f86", "e4e1d8", "8c3142", "6d7178" } },
	Pickup = { length = 18.6, width = 7.8, belt = 3.6, roof = 6.3, front = -5.9, rear = 5.6, wheel = 1.45, cowl = -3.9, roofFront = -2, pillar = 1.25, roofBack = 1.3, deck = 1.5,
		seat = -0.55, seatLift = 0.35, bed = true, cargo = true, chromeBumper = true, paints = { "35506b", "8a2f2a", "ded9cb", "3c4a3b", "6b4a32" } },
	Van = { length = 18, width = 7.8, belt = 3.6, roof = 7.8, front = -5.9, rear = 5.4, wheel = 1.35, cowl = -5.2, roofFront = -3, pillar = 0.6, roofBack = 9, deck = 9,
		seat = -1.5, seatLift = 0.35, cargo = true, blind = true, paints = { "e6e3da", "4b6b7a", "7a3b2e", "c9b26b" } },
}
return Kit
