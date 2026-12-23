--!nonstrict
-- The character creator: the first scene of the game.
--
-- First visit (the server marks you "Creating"): the camera goes up to the roof
-- of the Halloway in Old Town at sunset (Workspace.CreatorSet) and you make
-- yourself there. No boxes, as in mockups/ui-mask.html: your name and the parts
-- of you on the left, tiles for the part you're on at the right, and one row of
-- buttons at the bottom. Sizes are for a screen 900 high (MaskUI).
--
-- Every option is something the city's people wear (LookKit). What you pick
-- shows on a preview of you standing on the roof; Done sends it to the
-- server (Looks.SetLook), which checks it, saves it and dresses you.
--
-- On a pad the creator has its own highlight (Roblox's jumps between panels):
-- the D-pad or left stick moves over the open page, pushing past the end of a
-- row turns that list's page, down from the bottom row is Done. Cross
-- picks, Circle goes back a page, L1 / R1 turn the pages.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")

local UI = require(ReplicatedStorage:WaitForChild("MaskUI"))
local LookKit = require(ReplicatedStorage:WaitForChild("LookKit"))
local Controls = require(ReplicatedStorage:WaitForChild("Controls")) -- which button does what
local make = UI.make
local player = Players.LocalPlayer

local HIGHLIGHT = if UI.level() == 3 then UI.START else UI.accent() -- (3 is where everyone starts)
local LIT = Color3.fromRGB(44, 47, 56) -- the tile the pad is on
local WIDE, GAP = 540, 12 -- the tiles' side of the screen
local TILE = (WIDE - GAP * 3) / 4
local PER = 12 -- tiles on a page (4 x 3)
local PER_EXTRA = 3 -- hats or glasses in a row, after "None"
local TURN_SPEED = 0.012 -- radians per pixel of drag
local STICK_TURN = 3 -- radians per second at full stick

local PAGES = {
	{ key = "gender", title = "Gender", headline = "Man or woman", close = false },
	{ key = "face", title = "Face", headline = "Face", close = true },
	{ key = "skin", title = "Skin", headline = "Skin", close = true },
	{ key = "hair", title = "Hair", headline = "Hair", close = true },
	{ key = "top", title = "Top", headline = "Top", close = false },
	{ key = "bottoms", title = "Bottoms", headline = "Bottoms", close = false },
	{ key = "extras", title = "Extras", headline = "Hats and glasses", close = true },
}

-- Sunset on the roof, for you only (the server's clock is left alone).
local SUNSET = {
	ClockTime = 17.8, Brightness = 3,
	Ambient = Color3.fromRGB(90, 72, 80), OutdoorAmbient = Color3.fromRGB(150, 110, 110),
}
local SUNSET_AIR = { Density = 0.28, Haze = 2, Glare = 1.2, Color = Color3.fromRGB(240, 160, 120), Decay = Color3.fromRGB(110, 70, 110) }

local REPEAT_FIRST, REPEAT = 0.32, 0.11 -- seconds: holding a direction keeps moving

local session = nil -- everything about the open creator
-- What each invisible button does. Not a weak table: Lua would forget the buttons
-- still on screen, and picking one would do nothing. render() clears the old ones.
local runs = {}

-- The page of a list that shows what's picked.
local function pageOf(look: any, field: string, per: number): number
	return math.ceil((table.find(LookKit.choices(field, look.gender), look[field]) or 1) / per)
end

local function turnToPicked(s: any)
	for _, field in { "hair", "top", "bottoms" } do
		s.lists[field] = pageOf(s.look, field, PER)
	end
	s.lists.face = math.ceil(s.look.face / PER)
	s.lists.hat = pageOf(s.look, "hat", PER_EXTRA)
	s.lists.glasses = pageOf(s.look, "glasses", PER_EXTRA)
end

---------------------------------------------------------------- pieces
local function press(parent: Instance, props: any, onPress: () -> ()): TextButton
	local button = make("TextButton", parent, { Name = "Hit", BackgroundTransparency = 1, Text = "", ZIndex = 8, AutoButtonColor = false, Selectable = true })
	for k, v in props do
		button[k] = v
	end
	button.Activated:Connect(onPress)
	runs[button] = onPress
	return button
end

-- A square with its corner cut off. Its picture goes in view (nil for a plain
-- colour, which then keeps that colour and gets an edge when picked).
local function tile(parent: Instance, x: number, y: number, size: number, cut: number, color: Color3?): any
	local middle = UDim2.fromOffset(x + size / 2, y + size / 2)
	local self = { x = x, y = y, size = size, cut = cut, out = if color then 8 else 5 }
	local edge = nil
	if color then
		edge = make("Frame", parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Size = UDim2.fromOffset(size, size), BackgroundColor3 = HIGHLIGHT, ZIndex = 2 })
		if cut > 0 then
			UI.corner(edge, cut / size)
		end
	end
	local box = make("Frame", parent, { Name = "Tile", AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Size = UDim2.fromOffset(size, size), BackgroundColor3 = color or UI.DARK, BackgroundTransparency = if color then 0 else 0.5, ZIndex = 3 })
	if cut > 0 then
		UI.corner(box, cut / size)
	end
	self.box = box
	local grow = make("UIScale", box, {})
	if not color then
		self.view = make("ViewportFrame", box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1, ZIndex = 4,
			Ambient = Color3.fromRGB(165, 155, 148), LightColor = Color3.fromRGB(255, 232, 205), LightDirection = Vector3.new(-0.6, -0.5, 0.6) })
		self.cam = make("Camera", self.view, {})
		self.view.CurrentCamera = self.cam
	end
	local picked, focused, over = false, false, false
	local function paint(time: number)
		if edge then
			UI.go(edge, time, { Size = UDim2.fromOffset(size + (if picked then 8 else 0), size + (if picked then 8 else 0)) })
		else
			UI.go(box, time, { BackgroundColor3 = if picked then HIGHLIGHT elseif focused then LIT else UI.DARK, BackgroundTransparency = if picked or focused then 0 elseif over then 0.25 else 0.5 })
		end
	end
	function self.pick(on: boolean, now: boolean?)
		if on == picked then
			return
		end
		picked = on
		paint(if now then 0 else 0.12)
		if on and not now then -- a pop
			grow.Scale = 0.88
			UI.go(grow, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
	function self.focus(on: boolean)
		focused = on
		paint(0.08)
	end
	function self.over(on: boolean)
		over = on
		paint(0.1)
	end
	function self.arrive(after: number) -- pops in, one after another
		grow.Scale = 0.6
		box.Visible = false
		task.delay(after, function()
			box.Visible = true
			UI.go(grow, 0.26, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
	end
	return self
end

---------------------------------------------------------------- previews
local function headShot(vp: ViewportFrame, cam: Camera, look: any)
	LookKit.head(look).Parent = vp
	cam.FieldOfView = 34
	cam.CFrame = CFrame.lookAt(Vector3.new(-1.5, 0.6, -3.6), Vector3.new(0, 0.3, 0))
end

local function bodyShot(vp: ViewportFrame, cam: Camera, look: any, part: string)
	local body = LookKit.body(look)
	body.Parent = vp
	local torso = body:FindFirstChild("Torso") :: BasePart
	local t = torso.Position
	cam.FieldOfView = 36
	if part == "top" then
		cam.CFrame = CFrame.lookAt(t + Vector3.new(-1.6, 0.6, -4.6), t + Vector3.new(0, 0.1, 0))
	else
		cam.CFrame = CFrame.lookAt(t + Vector3.new(-1.6, -1.8, -4.8), t + Vector3.new(0, -2.1, 0))
	end
end

local function with(look: any, field: string, value: any): any
	local copy = table.clone(look)
	copy[field] = value
	return copy
end

---------------------------------------------------------------- the creator
local function open()
	if session then
		return
	end
	session = true -- claimed before anything waits, so it only ever opens once
	player:SetAttribute("InMenu", true) -- the game's buttons are off (Controls.inMenu)
	local set = workspace:WaitForChild("CreatorSet")
	local stand = (set:WaitForChild("Stand") :: BasePart).CFrame
	pcall(function()
		player:RequestStreamAroundAsync(stand.Position, 5)
	end)

	local s = {
		look = LookKit.decode(player:GetAttribute("Look")) or LookKit.random(),
		page = 1,
		lists = {},
		yaw = 0,
		busy = false,
		hidden = {},
		core = {},
		connections = {},
		binds = {},
		nudge = 0, -- extra turn, dies away
		tiles = {}, tileOf = {}, shownList = {}, -- what's on the page
		rowTurn = {}, -- Extras has two lists on one page: which one a button belongs to
	}
	session = s
	turnToPicked(s)

	-- Everything else steps aside: other screens, Roblox's own buttons.
	local playerGui = player:WaitForChild("PlayerGui")
	local function hide(gui: Instance)
		if gui:IsA("ScreenGui") and gui.Name ~= "Creator" and gui.Enabled then
			gui.Enabled = false
			table.insert(s.hidden, gui)
		end
	end
	for _, gui in playerGui:GetChildren() do
		hide(gui)
	end
	table.insert(s.connections, playerGui.ChildAdded:Connect(hide))
	for _, kind in Enum.CoreGuiType:GetEnumItems() do
		if kind ~= Enum.CoreGuiType.All then
			s.core[kind] = StarterGui:GetCoreGuiEnabled(kind)
		end
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)

	-- The light: sunset, held every frame so the city's clock can't undo it.
	s.light = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient }
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		s.air = { Density = air.Density, Haze = air.Haze, Glare = air.Glare, Color = air.Color, Decay = air.Decay }
	end
	local blur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if blur then
		s.blur = blur.Enabled
		blur.Enabled = false
	end

	-- The camera.
	local camera = workspace.CurrentCamera
	s.cameraType = camera.CameraType
	s.fov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 40
	local function shot(instant: boolean?)
		local mark = set:FindFirstChild(if PAGES[s.page].close then "CameraClose" else "CameraWide") :: BasePart
		s.shotGoal = mark.CFrame
		if instant or not s.shotAt then
			s.shotAt = mark.CFrame
		end
	end
	shot(true)

	-- You, on the roof (only you see this one).
	local function rebuildPreview()
		if s.preview then
			s.preview:Destroy()
		end
		s.preview = LookKit.body(s.look)
		s.preview.Name = "CreatorPreview"
		s.preview:PivotTo(stand * CFrame.Angles(0, s.yaw, 0))
		s.preview.Parent = workspace
	end
	rebuildPreview()

	---------------------------------------------------------------- screen
	local gui = make("ScreenGui", nil, { Name = "Creator", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50 })
	s.gui = gui
	for i, side in { { 0, 0.32 }, { 0.46, 0.54 } } do -- darker behind the words, clear over you
		local shade = make("Frame", gui, { Name = "Shade", Position = UDim2.fromScale(side[1], 0), Size = UDim2.fromScale(side[2], 1), BackgroundColor3 = Color3.fromRGB(12, 13, 17), ZIndex = 0 })
		make("UIGradient", shade, { Transparency = NumberSequence.new(if i == 1
			then { NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }
			else { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.36, 0.42), NumberSequenceKeypoint.new(1, 0.15) }) })
	end
	local stage = make("Frame", gui, { Name = "Stage", BackgroundTransparency = 1 })
	local stageScale = make("UIScale", stage, {})
	local function fitStage()
		stageScale.Scale = UI.size()
		stage.Size = UDim2.fromOffset(camera.ViewportSize.X / stageScale.Scale, camera.ViewportSize.Y / stageScale.Scale)
	end
	fitStage()

	-- Your name, large; the parts of you under it.
	local nameBox = make("TextBox", stage, { Name = "FullName", Position = UDim2.fromOffset(96, 74), Size = UDim2.fromOffset(700, 70), BackgroundTransparency = 1, FontFace = UI.HEAVY, TextSize = 58, TextColor3 = UI.WHITE,
		TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, PlaceholderText = "Your name", PlaceholderColor3 = UI.DIM, ZIndex = 4, Text = "" })
	make("UIStroke", nameBox, { Color = Color3.new(0, 0, 0), Transparency = 0.7, Thickness = 1.5 })
	local LINE, FIRST = 58, 186
	local pointer = UI.label(stage, { Name = "Pointer", Position = UDim2.fromOffset(96, FIRST), Size = UDim2.fromOffset(26, LINE), FontFace = UI.HEAVY, TextSize = 27, TextColor3 = HIGHLIGHT, Text = "▶" })
	local parts = {}

	-- What you can pick. Everything slides in together when the part changes.
	local slider = make("Frame", stage, { Name = "Page", Position = UDim2.new(1, -(WIDE + 60), 0, FIRST), Size = UDim2.fromOffset(WIDE, 600), BackgroundTransparency = 1 })
	local cursor = make("Frame", slider, { Name = "Cursor", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = UI.WHITE, Visible = false, ZIndex = 1 })
	local pageBody = make("Frame", slider, { Name = "Body", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 })

	-- One row of buttons at the bottom.
	local footer = UI.row(stage, { Name = "Footer", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 96, 1, -54) }, 30)
	local function foot(order: number, keys: { string }, words: string, onPress: () -> ()): (TextButton, TextLabel)
		local item = press(footer, { LayoutOrder = order, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40) }, onPress)
		make("UIListLayout", item, { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder })
		for i, key in keys do
			UI.key(item, key, { LayoutOrder = i })
		end
		return item, UI.label(item, { LayoutOrder = 9, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), TextSize = 24, Text = words })
	end
	local problem = UI.label(stage, { Name = "Problem", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 96, 1, -112), Size = UDim2.fromOffset(700, 34), TextSize = 26, TextColor3 = UI.RED, Text = "" })
	local help = UI.label(stage, { Name = "Help", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -60, 1, -56), Size = UDim2.fromOffset(360, 36), FontFace = UI.TEXT, TextSize = 22, TextColor3 = UI.DIM, TextXAlignment = Enum.TextXAlignment.Right, Text = "" })

	local flash = make("Frame", gui, { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 })

	---------------------------------------------------------------- state -> screen
	local render -- forward
	local function showName()
		nameBox.Text = `{s.look.first} {s.look.last}`
	end
	local function change(field: string, value: any)
		s.look[field] = value
		problem.Text = ""
		rebuildPreview()
		s.nudge = 0.4 -- you turn into it a little
		if field == "gender" or field == "hairColor" then
			render() -- (every picture changes)
		else
			for _, one in s.tiles do
				one.tile.pick(s.look[one.field] == one.value)
			end
		end
	end
	local function setPage(n: number)
		s.page = (n - 1) % #PAGES + 1
		shot()
		render()
	end
	local function roll()
		s.look.first, s.look.last = LookKit.rollName(nil, s.look.gender)
		showName()
	end
	local function randomise()
		local keepName = { s.look.first, s.look.last }
		s.look = LookKit.random(nil, s.look.gender)
		s.look.first, s.look.last = keepName[1], keepName[2]
		turnToPicked(s)
		problem.Text = ""
		rebuildPreview()
		render()
	end

	local function heading(text: string, y: number)
		UI.label(pageBody, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(WIDE, 44), FontFace = UI.HEAVY, TextSize = 38, Text = text })
	end

	-- "L2 1 of 3 R2". Returns what turns that list's page.
	local function pager(field: string, per: number, props: any, right: boolean?): (number) -> ()
		local pages = math.max(1, math.ceil(#LookKit.choices(field, s.look.gender) / per))
		local function turn(by: number)
			s.lists[field] = (s.lists[field] - 1 + by) % pages + 1
			render()
		end
		if pages > 1 then
			local line = UI.row(pageBody, props, 12, right)
			for i, key in { "PrevList", "NextList" } do
				local cap = UI.key(line, key, { LayoutOrder = i * 2 })
				press(cap, { Position = UDim2.fromOffset(-12, -4), Size = UDim2.new(1, 24, 1, 8) }, function()
					turn(if i == 1 then -1 else 1)
				end)
			end
			UI.label(line, { LayoutOrder = 3, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), TextSize = 24, Text = `{s.lists[field]} of {pages}` })
		end
		return turn
	end

	-- One thing to pick: a tile and the button over it.
	local function option(field: string, value: any, x: number, y: number, size: number, cut: number, color: Color3?, onPress: (() -> ())?): (any, TextButton)
		local one = tile(pageBody, x, y, size, cut, color)
		one.pick(s.look[field] == value, true)
		table.insert(s.tiles, { tile = one, field = field, value = value })
		local button = press(pageBody, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size) }, onPress or function()
			change(field, value)
		end)
		button.MouseEnter:Connect(function() one.over(true) end)
		button.MouseLeave:Connect(function() one.over(false) end)
		s.tileOf[button] = one
		if s.look[field] == value and not s.picked then
			s.picked = button
		end
		return one, button
	end
	-- Did this list turn to another page? (Then its tiles pop in.)
	local function turned(field: string): boolean
		local new = s.shownList[field] ~= s.lists[field]
		s.shownList[field] = s.lists[field]
		return new
	end

	-- Tiles for one field, 4 in a row.
	local function grid(field: string, draw: (any, any, number) -> ())
		local choices = LookKit.choices(field, s.look.gender)
		local new = turned(field)
		for slot = 1, PER do
			local i = choices[(s.lists[field] - 1) * PER + slot]
			if not i then
				break
			end
			local one = option(field, i, ((slot - 1) % 4) * (TILE + GAP), 60 + math.floor((slot - 1) / 4) * (TILE + GAP), TILE, 16)
			draw(one.view, one.cam, i)
			if new then
				one.arrive(slot * 0.012)
			end
		end
	end
	local UNDER = 60 + 3 * (TILE + GAP) + 10 -- below three rows

	-- Changing gender swaps anything the other one doesn't wear, and the name
	-- if it was one off the list.
	local function setGender(gender: string)
		if s.look.gender == gender then
			return
		end
		local rolled = table.find(LookKit.FIRST[s.look.gender], s.look.first) ~= nil
		local fresh = LookKit.random(nil, gender)
		for _, field in { "hair", "top", "bottoms", "hat", "glasses" } do
			if s.look[field] > 0 and not table.find(LookKit.choices(field, gender), s.look[field]) then
				s.look[field] = fresh[field]
			end
		end
		s.look.gender = gender
		if rolled then
			s.look.first = fresh.first
			showName()
		end
		turnToPicked(s)
		change("gender", gender)
	end

	local DRAW = {}
	DRAW.gender = function()
		local size = (WIDE - GAP) / 2
		local new = turned("gender")
		for n, gender in LookKit.GENDERS do
			local x = (n - 1) * (size + GAP)
			local one = option("gender", gender, x, 60, size, 26, nil, function()
				setGender(gender)
			end)
			LookKit.body(if s.look.gender == gender then s.look else LookKit.random(Random.new(n * 11), gender)).Parent = one.view
			one.cam.FieldOfView = 36
			one.cam.CFrame = CFrame.lookAt(Vector3.new(-2.2, 0.4, -9.4), Vector3.new(0, -0.3, 0))
			UI.label(pageBody, { Position = UDim2.fromOffset(x, 60 + size + 8), Size = UDim2.fromOffset(size, 36), TextSize = 28, Text = if gender == "Male" then "Man" else "Woman" })
			if new then
				one.arrive(n * 0.04)
			end
		end
		UI.label(pageBody, { Position = UDim2.fromOffset(0, 60 + size + 56), Size = UDim2.fromOffset(WIDE, 60), FontFace = UI.TEXT, TextSize = 24, TextColor3 = UI.DIM, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
			Text = "Decides your names, your clothes and what people call you." })
	end
	DRAW.face = function()
		grid("face", function(vp, cam, i)
			headShot(vp, cam, with(s.look, "face", i))
			cam.FieldOfView = 26
			cam.CFrame = CFrame.lookAt(Vector3.new(-1.3, 0.3, -3.6), Vector3.zero)
			for _, worn in vp:GetDescendants() do -- nothing over the face
				if worn:IsA("Accessory") then
					worn:Destroy()
				end
			end
		end)
		s.turnPage = pager("face", PER, { Position = UDim2.fromOffset(0, UNDER) })
	end
	DRAW.skin = function()
		local size = (WIDE - GAP * 7) / 8
		local new = turned("skin")
		for i = 1, LookKit.count("skin") do
			local one = option("skin", i, ((i - 1) % 8) * (size + GAP), 60 + math.floor((i - 1) / 8) * (size + GAP + 4), size, 12, LookKit.skin(with(s.look, "skin", i)))
			if new then
				one.arrive(i * 0.01)
			end
		end
	end
	DRAW.hair = function()
		grid("hair", function(vp, cam, i)
			headShot(vp, cam, with(s.look, "hair", i))
		end)
		s.turnPage = pager("hair", PER, { Position = UDim2.fromOffset(0, UNDER) })
		for i = 0, #LookKit.HAIR_COLORS do
			local dye = LookKit.HAIR_COLORS[i]
			local one, button = option("hairColor", i, i * 45, UNDER + 54, 34, 0, if dye then dye.color else Color3.new(1, 1, 1))
			button:SetAttribute("NoTurn", true)
			if not dye then -- as worn: a little of every natural colour
				make("UIGradient", one.box, { Rotation = 45, Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, LookKit.HAIR_COLORS[1].color),
					ColorSequenceKeypoint.new(0.5, LookKit.HAIR_COLORS[3].color),
					ColorSequenceKeypoint.new(1, LookKit.HAIR_COLORS[6].color),
				}) })
			end
		end
	end
	for _, field in { "top", "bottoms" } do
		DRAW[field] = function()
			grid(field, function(vp, cam, i)
				bodyShot(vp, cam, with(s.look, field, i), field)
			end)
			s.turnPage = pager(field, PER, { Position = UDim2.fromOffset(0, UNDER) })
		end
	end
	DRAW.extras = function()
		for n, about in { { "hat", "Hats", "glasses" }, { "glasses", "Glasses", "hat" } } do
			local field, y = about[1], (n - 1) * (TILE + 96)
			if n > 1 then
				heading(about[2], y)
			end
			local choices = LookKit.choices(field, s.look.gender)
			local turn = pager(field, PER_EXTRA, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(WIDE, y + 2) }, true)
			if n == 1 then
				s.turnPage = turn
			end
			local new = turned(field)
			for slot = 0, PER_EXTRA do
				local i = if slot == 0 then 0 else choices[(s.lists[field] - 1) * PER_EXTRA + slot]
				if i then
					local one, button = option(field, i, slot * (TILE + GAP), y + 60, TILE, 16)
					s.rowTurn[button] = turn
					headShot(one.view, one.cam, with(with(s.look, field, i), about[3], 0))
					if new then
						one.arrive(slot * 0.02)
					end
				end
			end
		end
	end

	-- The pad's highlight: a white edge that glides from tile to tile.
	local shownPage = 0
	local at = nil -- the button it's on
	local pressButton, pressWords = nil, nil -- Done
	local function place(button)
		local was = at and s.tileOf[at]
		at = button
		if was then
			was.focus(false)
		end
		local pad = Controls.onPad()
		local one = if pad and button then s.tileOf[button] else nil
		pressWords.TextColor3 = if pad and button == pressButton then HIGHLIGHT else UI.WHITE
		if not one then
			cursor.Visible = false
			return
		end
		one.focus(true)
		local size = one.size + one.out * 2
		local goal = { Position = UDim2.fromOffset(one.x + one.size / 2, one.y + one.size / 2), Size = UDim2.fromOffset(size, size) }
		cursor:ClearAllChildren()
		if one.cut > 0 then
			UI.corner(cursor, (one.cut + one.out * 0.586) / size)
		end
		if cursor.Visible then
			UI.go(cursor, 0.1, goal)
		else
			cursor.Position, cursor.Size, cursor.Visible = goal.Position, goal.Size, true
		end
	end
	local function highlightDefault()
		place(s.picked or pageBody:FindFirstChild("Hit"))
	end
	local function middle(button): Vector2
		return Vector2.new(button.Position.X.Offset + button.Size.X.Offset / 2, button.Position.Y.Offset + button.Size.Y.Offset / 2)
	end
	local function spots()
		local list = {}
		for _, child in pageBody:GetChildren() do
			if child.Name == "Hit" and not child:GetAttribute("Arrow") then
				table.insert(list, child)
			end
		end
		return list
	end
	local beforePress = nil -- where you were on the page before going down to Done
	local function step(x: number, y: number)
		if not at or not at.Parent then
			highlightDefault()
			return
		end
		if at == pressButton then
			if y < 0 then
				if beforePress and beforePress.Parent then
					place(beforePress)
				else
					highlightDefault()
				end
			end
			return
		end
		local from = middle(at)
		local best, least = nil, math.huge
		for _, button in spots() do
			local d = middle(button) - from
			local along, across = d.X * x + d.Y * y, math.abs(d.X * y) + math.abs(d.Y * x)
			if along > 6 and (y ~= 0 or across < 20) and along + across * 0.6 < least then
				best, least = button, along + across * 0.6
			end
		end
		local turn = s.rowTurn[at] or s.turnPage
		if best then
			place(best)
		elseif x ~= 0 and turn and not at:GetAttribute("NoTurn") then
			-- Off the end of the row: its next page, in at the other side.
			turn(x)
			local target, far = nil, math.huge
			for _, button in spots() do
				local m = middle(button)
				local score = math.abs(m.Y - from.Y) * 10 + m.X * x
				if score < far then
					target, far = button, score
				end
			end
			place(target)
		elseif y > 0 then
			beforePress = at
			place(pressButton)
		end
	end

	render = function()
		local wasAt = if at and at.Parent == pageBody then at.Position else nil
		local fresh = shownPage ~= s.page
		for i, label in parts do
			UI.go(label, 0.14, { TextTransparency = if i == s.page then 0 else 0.45, Position = UDim2.fromOffset(if i == s.page then 128 else 96, FIRST + (i - 1) * LINE) })
		end
		UI.go(pointer, 0.16, { Position = UDim2.fromOffset(96, FIRST + (s.page - 1) * LINE) }, Enum.EasingStyle.Quint)
		-- the page
		pageBody:ClearAllChildren()
		for button in runs do
			if not button.Parent then
				runs[button] = nil
			end
		end
		if fresh then
			s.shownList = {}
			cursor.Visible = false
			slider.Position = UDim2.new(1, -(WIDE + 60) + 46, 0, FIRST)
			UI.go(slider, 0.3, { Position = UDim2.new(1, -(WIDE + 60), 0, FIRST) }, Enum.EasingStyle.Quint)
		end
		local p = PAGES[s.page]
		s.turnPage, s.picked = nil, nil
		s.rowTurn, s.tiles, s.tileOf = {}, {}, {}
		heading(if p.key == "extras" then "Hats" else p.headline, 0)
		DRAW[p.key]()
		-- Same page: stay on the same spot. New page: start on what's picked.
		local again = nil
		if wasAt and not fresh then
			for _, child in spots() do
				if child.Position == wasAt then
					again = child
				end
			end
		end
		shownPage = s.page
		if again then
			place(again)
		elseif fresh or at ~= pressButton then
			highlightDefault()
		end
	end

	for i, p in PAGES do
		parts[i] = UI.label(stage, { Name = p.title, Position = UDim2.fromOffset(96, FIRST + (i - 1) * LINE), Size = UDim2.fromOffset(260, LINE), TextSize = 34, Text = p.title, TextTransparency = 0.45 })
		press(stage, { Position = UDim2.fromOffset(90, FIRST + (i - 1) * LINE), Size = UDim2.fromOffset(280, LINE) }, function()
			setPage(i)
		end)
	end
	foot(1, { "PrevPage", "NextPage" }, "Next", function() setPage(s.page + 1) end)
	foot(2, { "WriteName" }, "Name", function() nameBox:CaptureFocus() end)
	foot(3, { "Roll" }, "Random name", roll)
	foot(4, { "Randomise" }, "Surprise me", randomise)

	nameBox.FocusLost:Connect(function()
		local text = nameBox.Text:gsub("^%s+", ""):gsub("%s+$", "")
		local first, last = text:match("^(%S+)%s+(.+)$")
		first = first or text
		if first ~= "" then
			s.look.first = first:sub(1, LookKit.NAME_MAX)
			s.look.last = if last then last:sub(1, LookKit.NAME_MAX) else s.look.last
		end
		problem.Text = ""
		showName()
		highlightDefault()
	end)

	---------------------------------------------------------------- finishing
	local function close()
		for _, c in s.connections do
			c:Disconnect()
		end
		for _, name in s.binds do
			ContextActionService:UnbindAction(name)
		end
		for _, g in s.hidden do
			if g.Parent then
				g.Enabled = true
			end
		end
		for kind, enabled in s.core do
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, enabled)
		end
		for k, v in s.light do
			Lighting[k] = v
		end
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmosphere and s.air then
			for k, v in s.air do
				atmosphere[k] = v
			end
		end
		local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
		if dof and s.blur ~= nil then
			dof.Enabled = s.blur
		end
		if s.preview then
			s.preview:Destroy()
		end
		RunService:UnbindFromRenderStep("CreatorCamera")
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = s.fov
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		GuiService.SelectedObject = nil
		GuiService.GuiNavigationEnabled = s.guiNavigation
		gui:Destroy()
		table.clear(runs)
		session = nil
		player:SetAttribute("InMenu", false) -- buttons back on, camera locked
	end

	local function goToPress()
		if s.busy then
			return
		end
		s.busy = true
		problem.Text = "One moment"
		local ok, result, message = pcall(function()
			return (LookKit.folder():WaitForChild("SetLook") :: RemoteFunction):InvokeServer(s.look)
		end)
		s.busy = false
		if not ok or not result then
			problem.Text = if ok and message then message else "That didn't work. Try again."
			return
		end
		-- Flash, then back to the street.
		flash.BackgroundTransparency = 0
		TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		task.wait(0.15)
		close()
	end
	pressButton, pressWords = foot(5, { "Done" }, "Done", goToPress)

	---------------------------------------------------------------- input
	-- Everything the game listens for is swallowed; the creator's own buttons
	-- sit on top.
	ContextActionService:BindActionAtPriority("CreatorSink", function()
		return Enum.ContextActionResult.Sink
	end, false, 5500, table.unpack(Controls.everything()))
	table.insert(s.binds, "CreatorSink")
	local function bind(name: string, run: () -> (), ...: any)
		local action = "Creator" .. name
		ContextActionService:BindActionAtPriority(action, function(_, state)
			if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() then
				run()
			end
			return Enum.ContextActionResult.Sink
		end, false, 5600, ...)
		table.insert(s.binds, action)
	end
	bind("Prev", function() setPage(s.page - 1) end, table.unpack(Controls.inputs("PrevPage")))
	bind("Next", function() setPage(s.page + 1) end, table.unpack(Controls.inputs("NextPage")))
	bind("PagePrev", function() local turn = s.rowTurn[at] or s.turnPage if turn then turn(-1) end end, table.unpack(Controls.inputs("PrevList")))
	bind("PageNext", function() local turn = s.rowTurn[at] or s.turnPage if turn then turn(1) end end, table.unpack(Controls.inputs("NextList")))
	bind("Random", randomise, table.unpack(Controls.inputs("Randomise")))
	bind("Roll", roll, table.unpack(Controls.inputs("Roll")))
	bind("Name", function() nameBox:CaptureFocus() end, table.unpack(Controls.inputs("WriteName")))
	bind("Done", function() task.spawn(goToPress) end, table.unpack(Controls.inputs("Done")))
	-- Options may open Roblox's own menu, so L3 also jumps to Done.
	bind("Jump", function()
		if at ~= pressButton then
			beforePress = at
			place(pressButton)
		end
	end, table.unpack(Controls.inputs("JumpToDone")))
	bind("Pick", function()
		if at and at.Parent and runs[at] then
			task.spawn(runs[at])
		end
	end, table.unpack(Controls.inputs("Confirm")))
	-- Circle leaves the name box, or goes back a page.
	local leftName = 0
	table.insert(s.connections, UserInputService.InputBegan:Connect(function(input)
		if Controls.isPadInput("Back", input) and nameBox:IsFocused() then
			leftName = os.clock()
			nameBox:ReleaseFocus()
		end
	end))
	bind("Back", function()
		if s.page > 1 and os.clock() - leftName > 0.3 then
			setPage(s.page - 1)
		end
	end, table.unpack(Controls.inputs("Back")))

	-- The D-pad and the left stick move the highlight; held, it keeps going.
	local K = Enum.KeyCode
	local WAYS = { [K.DPadUp] = Vector2.new(0, -1), [K.DPadDown] = Vector2.new(0, 1), [K.DPadLeft] = Vector2.new(-1, 0), [K.DPadRight] = Vector2.new(1, 0) }
	local going, goAgainAt = nil, 0
	local function go4(way: Vector2?)
		if way == going then
			return
		end
		going = way
		if way and not UserInputService:GetFocusedTextBox() then
			goAgainAt = os.clock() + REPEAT_FIRST
			step(way.X, way.Y)
		end
	end
	ContextActionService:BindActionAtPriority("CreatorMove", function(_, state, input)
		local way = WAYS[input.KeyCode]
		if way then
			if state == Enum.UserInputState.Begin then
				go4(way)
			elseif going == way then
				go4(nil)
			end
		else
			local x, y = input.Position.X, -input.Position.Y
			local most = math.max(math.abs(x), math.abs(y))
			if most < 0.35 then
				go4(nil)
			elseif most > 0.6 then
				go4(if math.abs(x) > math.abs(y) then Vector2.new(math.sign(x), 0) else Vector2.new(0, math.sign(y)))
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 5600, K.DPadUp, K.DPadDown, K.DPadLeft, K.DPadRight, K.Thumbstick1)
	table.insert(s.binds, "CreatorMove")
	s.guiNavigation = GuiService.GuiNavigationEnabled
	GuiService.GuiNavigationEnabled = false
	GuiService.SelectedObject = nil

	-- Drag (mouse or touch) or the right stick turns you round.
	local dragging = false
	local stick = 0
	ContextActionService:BindActionAtPriority("CreatorDrag", function(_, state)
		if state == Enum.UserInputState.Begin then
			dragging = true
		end
		return Enum.ContextActionResult.Sink
	end, false, 5600, Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.UserInputType.Touch)
	table.insert(s.binds, "CreatorDrag")
	table.insert(s.connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
	table.insert(s.connections, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			s.yaw += input.Delta.X * TURN_SPEED
		elseif Controls.isPadInput("Look", input) then
			stick = if math.abs(input.Position.X) > Controls.TURN_DEADZONE then input.Position.X else 0
		end
	end))
	-- Key letters follow the device in hand.
	table.insert(s.connections, Controls.watchDevice(function()
		help.Text = if Controls.onPad() then "Right stick turns you" else "Drag to turn"
		place(at) -- shown on a pad, gone with a mouse
	end))
	table.insert(s.connections, RunService.RenderStepped:Connect(function(dt)
		s.yaw += stick * STICK_TURN * dt
		if going and os.clock() > goAgainAt and not UserInputService:GetFocusedTextBox() then
			goAgainAt = os.clock() + REPEAT
			step(going.X, going.Y)
		end
		if s.preview and s.preview.Parent then
			s.nudge *= math.exp(-dt * 7)
			s.preview:PivotTo(stand * CFrame.Angles(0, s.yaw + s.nudge + math.sin(os.clock() * 0.7) * 0.04, 0))
		end
		for k, v in SUNSET do
			Lighting[k] = v
		end
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmosphere then
			for k, v in SUNSET_AIR do
				atmosphere[k] = v
			end
		end
	end))
	-- The shot, held after every other camera script has run (they'd pull it
	-- back to the street otherwise).
	RunService:BindToRenderStep("CreatorCamera", Enum.RenderPriority.Last.Value, function(dt)
		camera.CameraType = Enum.CameraType.Scriptable
		s.shotAt = s.shotAt:Lerp(s.shotGoal, 1 - math.exp(-dt * 6))
		camera.CFrame = s.shotAt
		camera.FieldOfView = 40
	end)
	table.insert(s.connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		fitStage()
	end))

	showName()
	render()
	gui.Parent = playerGui
	highlightDefault()
end

---------------------------------------------------------------- when to open
local function check()
	-- The main menu goes first (MenuDone); it can also ask for us (OpenCreator).
	if player:GetAttribute("LookReady") and player:GetAttribute("MenuDone") and (player:GetAttribute("Creating") or player:GetAttribute("OpenCreator")) then
		player:SetAttribute("OpenCreator", nil)
		task.spawn(open)
	end
end
player:GetAttributeChangedSignal("LookReady"):Connect(check)
player:GetAttributeChangedSignal("Creating"):Connect(check)
player:GetAttributeChangedSignal("MenuDone"):Connect(check)
player:GetAttributeChangedSignal("OpenCreator"):Connect(check)
check()
