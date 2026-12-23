--!nonstrict
-- The Mask look, shared by every screen (mockup: mockups/ui-mask.html): fonts,
-- colours, key caps, slanted panels and bars, triangles, and the strip of news
-- at the top. Sizes everywhere are for a screen 900 high; UI.fit scales them.
-- The accent colour is your hero level's, and changes once the mask has changed.
-- Client only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local Mask = require(ReplicatedStorage:WaitForChild("ProfileMask"))
local player = Players.LocalPlayer

local UI = {}
local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
UI.TEXT = Font.new(FAMILY, Enum.FontWeight.Medium)
UI.BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
UI.HEAVY = Font.new(FAMILY, Enum.FontWeight.ExtraBold)
UI.WHITE, UI.DIM, UI.INK = Color3.new(1, 1, 1), Color3.fromRGB(201, 201, 198), Color3.fromRGB(17, 17, 17)
UI.DARK, UI.DARK_SEEN = Color3.fromRGB(10, 11, 14), 0.4
UI.PANEL, UI.PANEL_SEEN = Color3.fromRGB(14, 15, 19), 0.18
UI.START = Color3.fromRGB(134, 196, 240) -- before anyone has an opinion of you: the menu and the creator
UI.RED, UI.GOLD, UI.GREEN = Color3.fromRGB(255, 74, 58), Color3.fromRGB(255, 207, 56), Color3.fromRGB(159, 230, 174)

function UI.make(class, parent, props)
	local item = Instance.new(class)
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	for key, value in props or {} do
		item[key] = value
	end
	item.Parent = parent
	return item
end
local make = UI.make

function UI.go(item, time, goal, style)
	local tween = TweenService:Create(item, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

-- A ScreenGui and a UIScale that keeps sizes right on any screen.
function UI.screen(name, order)
	return make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = name, IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = order or 0, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
end
function UI.size()
	return math.clamp((workspace.CurrentCamera).ViewportSize.Y / 900, 0.6, 2.4)
end
function UI.fit(parent)
	local scale = make("UIScale", parent, { Scale = UI.size() })
	local link = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		scale.Scale = UI.size()
	end)
	scale.Destroying:Once(function()
		link:Disconnect()
	end)
	return scale
end

---------------------------------------------------------------- the accent
-- ShownLevel is the level the mask on screen shows (ProfileScreen sets it when a
-- change has finished); ProfileLevel is the real one.
function UI.level()
	return player:GetAttribute("ShownLevel") or player:GetAttribute("ProfileLevel") or 3
end
function UI.accent()
	local a, more = Mask.LEVELS[UI.level()].a, if UI.level() == 5 then 60 else 0
	return Color3.fromRGB(math.min(a[1] + more, 255), math.min(a[2] + more, 255), math.min(a[3] + more, 255))
end
-- Runs now and at every change. Returns a function that stops it.
function UI.onAccent(run)
	run(UI.accent())
	local a = player:GetAttributeChangedSignal("ShownLevel"):Connect(function() run(UI.accent()) end)
	local b = player:GetAttributeChangedSignal("ProfileLevel"):Connect(function() run(UI.accent()) end)
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

---------------------------------------------------------------- pieces
-- White text that reads over anything.
function UI.label(parent, props)
	local text = make("TextLabel", parent, { BackgroundTransparency = 1, FontFace = UI.BOLD, TextColor3 = UI.WHITE, TextSize = 26, Text = "", TextXAlignment = Enum.TextXAlignment.Left })
	local plain = props.Plain
	props.Plain = nil
	for key, value in props do
		text[key] = value
	end
	if not plain then
		local line = make("UIStroke", text, { Color = Color3.new(0, 0, 0), Transparency = 0.55 + 0.45 * text.TextTransparency, Thickness = 1.5 })
		text:GetPropertyChangedSignal("TextTransparency"):Connect(function()
			line.Transparency = 0.55 + 0.45 * text.TextTransparency
		end)
	end
	return text
end

-- A white key cap. what: an action's name in Controls, or the letters themselves.
-- Returns the cap; UI.setKey changes it.
function UI.setKey(cap, what)
	cap.Text = if Controls.map[what] then Controls.hint(what) else what
	local long = utf8.len(cap.Text) or #cap.Text
	cap.TextSize = if long > 2 then 18 elseif long == 1 and #cap.Text > 1 then 24 else 20
	-- One or two signs: always round (what lies over the cap would stretch it).
	local tall = cap.Size.Y.Offset
	cap.AutomaticSize = if long <= 2 then Enum.AutomaticSize.None else Enum.AutomaticSize.X
	cap.Size = UDim2.fromOffset(if long == 2 and #cap.Text > 2 then tall * 1.9 else tall, tall) -- (wider for a double tap's two shapes)
end

-- The PlayStation shapes are drawn, not typed: the font's own are thin and of
-- different sizes (its circle is tiny). Watches a label's text; when that is
-- only shapes, hides the letters and draws them in cap (or the label itself).
local SHAPES = { ["✖"] = "cross", ["✕"] = "cross", ["○"] = "circle", ["□"] = "square", ["△"] = "triangle" }
local LINES = { -- corners in a box of 24
	cross = { { 4.5, 4.5, 19.5, 19.5 }, { 19.5, 4.5, 4.5, 19.5 } },
	square = { { 4.5, 4.5, 19.5, 4.5 }, { 19.5, 4.5, 19.5, 19.5 }, { 19.5, 19.5, 4.5, 19.5 }, { 4.5, 19.5, 4.5, 4.5 } },
	triangle = { { 12, 3.5, 21.5, 19.5 }, { 21.5, 19.5, 2.5, 19.5 }, { 2.5, 19.5, 12, 3.5 } },
}
local THICK = 3.2
function UI.glyphs(label, cap)
	cap = cap or label
	local box
	local function draw()
		if box then
			box:Destroy()
			box = nil
		end
		local list = {}
		for _, code in utf8.codes(label.Text) do
			local shape = SHAPES[utf8.char(code)]
			if not shape then
				label.MaxVisibleGraphemes = -1
				return
			end
			table.insert(list, shape)
		end
		label.MaxVisibleGraphemes = if #list > 0 then 0 else -1
		if #list == 0 then
			return
		end
		box = make("Frame", cap, { Name = "Shapes", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = label.ZIndex })
		make("UIListLayout", box, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 3) })
		for _, shape in list do
			local sign = make("Frame", box, { Name = shape, Size = UDim2.fromScale(0.56, 0.56), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1 })
			local function piece(x, y, w, h, turn, color)
				local part = make("Frame", sign, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x / 24, y / 24), Size = UDim2.fromScale(w / 24, h / 24), Rotation = turn, BackgroundColor3 = color or UI.INK, BackgroundTransparency = label.TextTransparency })
				make("UICorner", part, { CornerRadius = UDim.new(0.5, 0) })
				return part
			end
			if shape == "circle" then
				piece(12, 12, 20.4, 20.4, 0)
				piece(12, 12, 14, 14, 0, cap.BackgroundColor3).Name = "Hole"
			else
				for _, l in LINES[shape] do
					local dx, dy = l[3] - l[1], l[4] - l[2]
					piece((l[1] + l[3]) / 2, (l[2] + l[4]) / 2, math.sqrt(dx * dx + dy * dy) + THICK, THICK, math.deg(math.atan2(dy, dx)))
				end
			end
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(draw)
	label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		for _, part in if box then box:GetDescendants() else {} do
			if part:IsA("Frame") and part.Parent ~= box then
				part.BackgroundTransparency = label.TextTransparency
			end
		end
	end)
	cap:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		local hole = box and box:FindFirstChild("Hole", true)
		if hole then
			hole.BackgroundColor3 = cap.BackgroundColor3
		end
	end)
	draw()
end

-- Cuts the bottom right corner off a square, in one piece. share: how much of
-- the side is cut.
function UI.corner(square, share)
	local at = 1 - share / 2
	make("UIGradient", square, { Rotation = 45, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(at - 0.004, 0), NumberSequenceKeypoint.new(at + 0.004, 1), NumberSequenceKeypoint.new(1, 1) }) })
end
function UI.key(parent, what, props)
	local cap = make("TextLabel", parent, { Name = "Key", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(36, 36), BackgroundColor3 = UI.WHITE, FontFace = UI.HEAVY, TextColor3 = UI.INK, Text = "" })
	make("UICorner", cap, { CornerRadius = UDim.new(0.5, 0) })
	make("UIPadding", cap, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) })
	for key, value in props or {} do
		cap[key] = value
	end
	UI.glyphs(cap)
	UI.setKey(cap, what)
	if Controls.map[what] then
		local link = Controls.watchDevice(function()
			UI.setKey(cap, what)
		end)
		cap.Destroying:Once(function()
			link:Disconnect()
		end)
	end
	return cap
end

-- Cuts the bottom right corner off at a slant (px wide, or a share of the
-- height for things in the world), whatever the size.
-- The background becomes two pieces: a plain one, and a small box at the end cut
-- corner to corner. (One turned gradient over the lot doesn't work: on anything
-- wide Roblox can't put the cut near the end, and half the shape goes missing.)
function UI.slant(object, px, share)
	local seen = object.BackgroundTransparency
	object.BackgroundTransparency = 1
	local body = make("Frame", object, { Name = "Body", BackgroundTransparency = seen, ZIndex = -2 })
	local tip = make("Frame", object, { Name = "Tip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), BackgroundTransparency = seen, ZIndex = -2 })
	make("UIGradient", tip, {
		Rotation = math.deg(math.atan(if share then share else px / math.max(object.AbsoluteSize.Y, 1))),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.49, 0), NumberSequenceKeypoint.new(0.51, 1), NumberSequenceKeypoint.new(1, 1) }),
	})
	local function cut()
		local w, h = object.AbsoluteSize.X, object.AbsoluteSize.Y
		if h < 1 then
			return
		end
		if share then
			tip.Size, tip.SizeConstraint = UDim2.fromScale(share, 1), Enum.SizeConstraint.RelativeYY
			body.Size = UDim2.fromScale(math.max(1 - h * share / math.max(w, 1), 0), 1)
		else
			tip.Size, body.Size = UDim2.new(0, px, 1, 0), UDim2.new(1, -px, 1, 0)
			local wide = tip.AbsoluteSize.X
			if wide > 0 then
				tip.UIGradient.Rotation = math.deg(math.atan2(wide, h))
			end
			tip.Visible, body.Visible = w > 0.5, w > wide -- (nearly empty bars)
		end
	end
	local function paint()
		body.BackgroundColor3, tip.BackgroundColor3 = object.BackgroundColor3, object.BackgroundColor3
	end
	object:GetPropertyChangedSignal("AbsoluteSize"):Connect(cut)
	object:GetPropertyChangedSignal("BackgroundColor3"):Connect(paint)
	paint()
	cut()
	cut() -- the tip has its size now
	return tip
end

-- A bar with a slanted end. set(0 to 1); what was lost shows red for a moment.
function UI.track(parent, w, h, props)
	local group = make("CanvasGroup", parent, { Name = "Track", Size = UDim2.fromOffset(w, h), BackgroundColor3 = UI.DARK, BackgroundTransparency = UI.DARK_SEEN })
	for key, value in props or {} do
		group[key] = value
	end
	local tip = math.min(8, h * 0.45)
	UI.slant(group, tip)
	local lost = make("Frame", group, { Name = "Lost", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.RED })
	local fill = make("Frame", group, { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.WHITE, ZIndex = 2 })
	UI.slant(lost, tip)
	UI.slant(fill, tip)
	local self = { group = group, fill = fill, value = 1 }
	local turn = 0
	function self.set(value)
		value = math.clamp(value, 0, 1)
		if math.abs(value - self.value) < 0.0005 then
			return
		end
		local less = value < self.value
		self.value = value
		turn += 1
		local mine = turn
		UI.go(fill, 0.12, { Size = UDim2.fromScale(value, 1) })
		if less then
			task.delay(0.35, function()
				if turn == mine then
					UI.go(lost, 0.45, { Size = UDim2.fromScale(value, 1) })
				end
			end)
		else
			lost.Size = UDim2.fromScale(value, 1)
		end
	end
	return self
end

-- A row of triangles, up and down in turn. set(how many are lit, colour).
function UI.triangles(parent, count, w, h, props)
	local strip = make("Frame", parent, { Name = "Triangles", Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1 })
	for key, value in props or {} do
		strip[key] = value
	end
	local wide = h * 2
	local step = (w - wide) / math.max(count - 1, 1)
	local shapes = {}
	for i = 1, count do
		local window = make("Frame", strip, { Position = UDim2.fromOffset((i - 1) * step, 0), Size = UDim2.fromOffset(wide, h), BackgroundTransparency = 1, ClipsDescendants = true })
		local side = h * math.sqrt(2) - 4
		shapes[i] = make("Frame", window, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, if i % 2 == 1 then 1 else 0), Size = UDim2.fromOffset(side, side), Rotation = 45, BackgroundColor3 = UI.DARK, BackgroundTransparency = UI.DARK_SEEN })
	end
	return { strip = strip, set = function(on, color)
		for i, shape in shapes do
			shape.BackgroundColor3 = if i <= on then color or UI.WHITE else UI.DARK
			shape.BackgroundTransparency = if i <= on then 0 else UI.DARK_SEEN
		end
	end }
end

-- A row laid out left to right (or from the right).
function UI.row(parent, props, gap, right)
	local row = make("Frame", parent, { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40) })
	for key, value in props or {} do
		row[key] = value
	end
	make("UIListLayout", row, { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = if right then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left, Padding = UDim.new(0, gap or 12), SortOrder = Enum.SortOrder.LayoutOrder })
	return row
end

-- The old paper helpers (HudArt), drawn the Mask way: for the creator, whose
-- layout was built on them.
UI.skin = {
	color = { ink = UI.WHITE, inkSoft = UI.DIM, news = UI.PANEL, paper = UI.PANEL, cream = UI.WHITE, red = UI.RED },
	font = { type = UI.TEXT, serif = UI.HEAVY, gothic = UI.HEAVY, marker = UI.BOLD, label = UI.BOLD, labelBold = UI.HEAVY },
	make = make,
	shadow = function() end,
	tape = function() end,
	pin = function() end,
	paper = function(parent)
		local back = make("CanvasGroup", parent, { Name = "Paper", Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.PANEL, BackgroundTransparency = UI.PANEL_SEEN, ZIndex = 0 })
		UI.slant(back, 20)
		return back
	end,
	-- Returns the cap and the label in it, like Art.ring.
	ring = function(parent, size, _, key)
		local cap = make("Frame", parent, { Name = "Key", Size = UDim2.fromOffset(size, size), BackgroundColor3 = UI.WHITE })
		make("UICorner", cap, { CornerRadius = UDim.new(0.5, 0) })
		local text = make("TextLabel", cap, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = UI.HEAVY, TextColor3 = UI.INK, Text = key })
		local function fitKey()
			local long = utf8.len(text.Text) or #text.Text
			text.TextSize = math.floor(size * (if long > 2 then 0.36 elseif long == 2 then 0.5 else 0.6))
		end
		text:GetPropertyChangedSignal("Text"):Connect(fitKey)
		fitKey()
		return cap, text
	end,
	worldText = function(parent, holder, props)
		for key, value in holder do
			props[key] = value
		end
		return UI.label(parent, props)
	end,
}

---------------------------------------------------------------- the news strip
-- UI.news("Too tired to train.") : short lines at the top, one after another.
local queue, running = {}, false
local strip, stripText
local function show()
	if running then
		return
	end
	running = true
	if not strip then
		local gui = UI.screen("News", 5)
		strip = make("CanvasGroup", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(200, 58), BackgroundColor3 = UI.PANEL, BackgroundTransparency = UI.PANEL_SEEN, GroupTransparency = 1, Visible = false })
		UI.fit(strip)
		UI.slant(strip, 14)
		stripText = UI.label(strip, { Plain = true, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -62, 1, 0), TextSize = 26, Text = "" })
	end
	while #queue > 0 do
		while player:GetAttribute("MaskPlaying") == "middle" do
			task.wait(0.2) -- the mask has the top of the screen to itself
		end
		local item = table.remove(queue, 1)
		stripText.Text = item.text
		-- measured, not AutomaticSize: that kept the last line's width and cut long ones
		local params = make("GetTextBoundsParams", nil, { Text = item.text, Font = stripText.FontFace, Size = 26, Width = 4000 })
		local ok, bounds = pcall(function() return game:GetService("TextService"):GetTextBoundsAsync(params) end)
		strip.Size = UDim2.fromOffset((if ok then math.ceil(bounds.X) else #item.text * 14) + 70, 58)
		strip.Position, strip.Visible = UDim2.new(0.5, 0, 0, 40 * UI.size()), true
		UI.go(strip, 0.2, { GroupTransparency = 0 })
		task.wait(item.long)
		UI.go(strip, 0.25, { GroupTransparency = 1 }).Completed:Wait()
		strip.Visible = false
	end
	running = false
end
function UI.news(text, long)
	if #queue < 4 then
		table.insert(queue, { text = text, long = long or 2.8 })
		task.spawn(show)
	end
end

---------------------------------------------------------------- the HUD (Hud fills these in)
-- Is the mask in the corner on screen right now?
UI.hudShown = function() return false end
UI.hudMask = nil -- where it is
UI.rest = nil -- the row cooldowns go in

task.spawn(pcall, function() -- the lettering, before it's first needed
	local list = {}
	for _, font in { UI.TEXT, UI.BOLD, UI.HEAVY } do
		table.insert(list, make("TextLabel", nil, { FontFace = font, Text = "Aa" }))
	end
	game:GetService("ContentProvider"):PreloadAsync(list)
	for _, item in list do item:Destroy() end
end)

return UI
