--!nonstrict
-- The hero profile on screen (rules: Server.Profile; the mask: ProfileMask).
--   Your mask changes when your level does. While the HUD is showing that
--   happens right there, beside the health bar, even in a fight. If the HUD has
--   faded, it's a pop-up at the top, once you're out of danger:
--     worse: your old face falls off and shows what was under it (Shed)
--     better: pieces fly up and build a new one
--     Too Far Gone and Lifeline have their own, longer ones
--     Menace's mask strains and cracks before it locks (three warnings)
--   The page, while you hold D-pad left / P.
-- Mockup: mockups/hero-profile.html

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Art = require(ReplicatedStorage:WaitForChild("HudArt"))
local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local Mask = require(ReplicatedStorage:WaitForChild("ProfileMask"))
local Rumble = require(ReplicatedStorage:WaitForChild("Rumble"))
local UI = require(ReplicatedStorage:WaitForChild("MaskUI"))
local make = Art.make
local LEVELS, seeds = Mask.LEVELS, Mask.seeds

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local CREAM, DIM = UI.WHITE, UI.DIM
local BOOK, BOLD = UI.TEXT, UI.HEAVY
local WAIT_AFTER = 0.8 -- seconds of calm before the pop-up
local TOO_FAST = 40 -- studs a second in the air

local FEEL = {
	worse = { { 0, 0.5 }, { 40, 0.1 }, { 130, 0.4 }, { 170, 0.05 }, { 290, 0.5 }, { 330, 0.1 }, { 430, 0.35 }, { 470, 0.05 }, { 600, 0.4 }, { 640, 0.05 }, { 1380, 0 }, { 1400, 0.9 }, { 1540, 0.5 }, { 1800, 0 } },
	better = { { 0, 0.05 }, { 700, 0.15 }, { 760, 0.35 }, { 800, 0.1 }, { 920, 0.4 }, { 960, 0.1 }, { 1080, 0.45 }, { 1120, 0.1 }, { 1240, 0.5 }, { 1280, 0.1 }, { 1390, 0.15 }, { 1400, 0.7 }, { 1650, 0 } },
	gone = { { 0, 0.55 }, { 90, 0.2 }, { 1200, 0.04 }, { 1210, 0 }, { 1890, 0 }, { 1900, 0.25 }, { 2210, 0.8 }, { 2220, 1 }, { 2400, 0.65 }, { 2520, 0.1 }, { 2640, 0.5 }, { 2690, 0.05 }, { 2800, 0.4 }, { 2850, 0.05 }, { 2960, 0.3 }, { 3010, 0 } },
	life = { { 0, 0.05 }, { 450, 0.1 }, { 1200, 0.3 }, { 2000, 0.5 }, { 2300, 0.55 }, { 2310, 0.03 }, { 2400, 0.03 }, { 2410, 0.85 }, { 2600, 0.45 }, { 2900, 0.1 }, { 3050, 0.3 }, { 3300, 0 } },
	warning = { { 0, 0.1 }, { 150, 0.4 }, { 250, 0.1 }, { 420, 0.6 }, { 520, 0.15 }, { 760, 0.8 }, { 900, 0.2 }, { 1300, 0 } },
}

local function lerp(a, b, x)
	return a + (b - a) * x
end
local function clamp(x)
	return math.clamp(x, 0, 1)
end
local function smooth(x)
	x = clamp(x)
	return x * x * (3 - 2 * x)
end

---------------------------------------------------------------- the pop-up
local pop = make("ScreenGui", playerGui, { Name = "ProfilePop", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 30, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local edges = {}
for i, about in { { 0, 0, 0.3, 1, 0 }, { 0.7, 0, 0.3, 1, 180 }, { 0, 0, 1, 0.35, 90 }, { 0, 0.65, 1, 0.35, 270 } } do
	edges[i] = make("Frame", pop, { Name = "Edge", Position = UDim2.fromScale(about[1], about[2]), Size = UDim2.fromScale(about[3], about[4]), BorderSizePixel = 0, BackgroundTransparency = 1 })
	make("UIGradient", edges[i], { Rotation = about[5], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 1) }) })
end
-- 340 units tall, so pieces have room to fly; the mask is 100 of them.
local view = Mask.view(pop, 170)
view.AnchorPoint = Vector2.new(0.5, 0.5)
local ring = make("Frame", pop, { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1 })
make("UICorner", ring, { CornerRadius = UDim.new(1, 0) })
local ringLine = make("UIStroke", ring, { Color = Color3.new(1, 1, 1), Thickness = 2, Transparency = 1 })
local word = make("TextLabel", pop, { Name = "Title", AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, FontFace = BOLD, TextTransparency = 1, Text = "" })
local wordLine = make("UIStroke", word, { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 1 })
local tone = Instance.new("ColorCorrectionEffect")
tone.Name, tone.Enabled = "ProfileTone", false
tone.Parent = Lighting

local function tint(level)
	local a, more = LEVELS[level].a, if level == 5 then 120 else 20
	return Color3.fromRGB(math.min(255, a[1] + more), math.min(255, a[2] + more), math.min(255, a[3] + more))
end

-- Each: how long it takes, when the title swaps, how long it stays, and what
-- it looks like t seconds in. Returns how strong the edges are, and may move
-- things: { ring, x, scale, grey, bright }.
local function shed(s, t)
	local D, worse = 1.4, s.worse
	local top, low = if worse then s.old else s.new, if worse then s.new else s.old
	local d = clamp(t / D)
	local lowSeen = if worse then clamp(t / 0.15) else 1 - smooth((t - D + 0.3) / 0.3)
	low:pose({
		head = Mask.head(0, 0, 0, if worse then lerp(2.8, 0, smooth(d)) else lerp(0.3, 2.8, smooth(d))),
		piece = function(_, piece) return { seen = if piece.gone then 0 else lowSeen } end,
		eye = function(side)
			return if low.level == 5 and side == 2 then 0 elseif worse then smooth((t - D * 0.75) / 0.3) else lowSeen
		end,
		ray = function() return 0 end,
	})
	top:pose({
		piece = function(i, piece)
			local from = seeds[i] * 0.7
			local u = math.max(0, (if worse then t else D - t) - from)
			local since = if worse then -1 else t - (D - from)
			return { x = piece.way.X * u * 34, y = -26 * u + 230 * u * u, turn = (seeds[i] - 0.5) * 620 * u,
				seen = if piece.gone then 0 else 1 - smooth((u - 0.4) / 0.25), lit = if since > 0 then math.exp(-since * 7) * 110 else 0 }
		end,
		eye = function() return if worse then 1 - smooth(t / 0.25) else smooth((t - D + 0.1) / 0.3) end,
		ray = function() return if worse then 1 - smooth(t / 0.2) else smooth((t - D) / 0.3) end,
	})
	local land = t - D
	return clamp(1.4 - math.abs(t - D * 0.6) / D), {
		ring = if land > 0 then land / 0.5 else nil,
		scale = if land > 0 then 1 + 0.13 * math.exp(-land * 9) * math.cos(land * 22) else 1,
	}
end

local function gone(s, t)
	local back = t < 1.9
	local whip, after = clamp((t - 1.9) / 0.32), t - 2.22
	local jolt = if after > 0 then math.exp(-after * 7) * 7 else 0
	local cold = smooth(t / 1.4)
	local up, hidden = if back then s.old else s.new, if back then s.new else s.old
	hidden:hide()
	up:pose({
		head = Mask.head(if back then smooth(t / 1.25) * math.pi else math.pi * (1 + whip * whip), -0.45 * smooth(t / 1.2) * (1 - smooth(after / 0.12)), math.sin(t * 53) * jolt),
		eye = function(side)
			if back then
				return 1
			elseif side == 1 then
				return 0.82 + 0.18 * math.sin(t * 3.8)
			end
			return if after < 0.1 then 1 elseif after < 0.75 then (if math.sin(after * 55) > 0.1 then 0.9 else 0.08) else 0
		end,
		piece = function(i, piece)
			if back then
				local c = piece.color
				return { color = { lerp(c[1], 84, cold * 0.7), lerp(c[2], 78, cold * 0.7), lerp(c[3], 96, cold * 0.7) } }
			elseif not piece.gone then
				return nil
			end
			local u = math.max(0, after - 0.15 - (table.find(LEVELS[5].gone, i) - 1) * 0.14)
			return { x = piece.way.X * u * 22, y = -14 * u + 210 * u * u, turn = (seeds[i] - 0.5) * 520 * u, seen = 1 - smooth((u - 0.42) / 0.3) }
		end,
		ray = function() return 0 end,
	})
	return cold, { x = math.sin(t * 77) * jolt * 0.012, grey = cold, bright = -0.12 * cold }
end

local function life(s, t)
	local open = t - 2.4
	local head = Mask.head(-smooth(t / 2.3) * math.pi * 6, 0.3 * smooth(t / 0.8) * (1 - smooth((t - 2) / 0.4)), -11 * smooth(t / 1.2) * (1 - smooth((t - 2.1) / 0.35)))
	local function at(i)
		return 0.45 + (1 - s.new.pieces[i].y / 100) * 0.9 + seeds[i] * 0.6
	end
	if t < 2.2 then
		s.old:pose({ head = head * CFrame.new(0, 0, -0.1),
			piece = function(i, piece) return { seen = if piece.gone then 0 else 1 - smooth((t - at(i) + 0.02) / 0.12) } end,
			eye = function() return 1 - smooth((t - 0.2) / 0.4) end, ray = function() return 0 end })
	else
		s.old:hide()
	end
	s.new:pose({ head = head,
		piece = function(i)
			local u, since = clamp((at(i) - t) / 0.55), t - at(i)
			local angle = seeds[i] * math.pi * 2 + u * 2.6
			return { x = math.cos(angle) * u * 95, y = math.sin(angle) * u * 95, turn = u * 400 * (seeds[27 - i] - 0.5),
				seen = smooth((1 - u) / 0.35), lit = if since > 0 then math.exp(-since * 6) * 95 elseif u < 1 then 60 else 0 }
		end,
		eye = function() return smooth(open / 0.18) end,
		ray = function(i)
			local x = clamp((open - i * 0.03) / 0.4)
			return if x <= 0 then 0 else 1 + 0.55 * math.exp(-x * 5) * math.cos(x * 9) - math.exp(-x * 9)
		end,
		raysTurn = math.max(0, open) * 0.16 })
	local flash = if open > 0 then math.exp(-open * 3.5) else 0
	return smooth(t / 2.2), {
		ring = if open > 0 then open / 0.8 else nil, wide = true,
		scale = if open > 0 then 1 + 0.16 * math.exp(-open * 7) * math.cos(open * 18) else 1,
		grey = -0.25 * smooth(open / 0.4), bright = flash * 0.18,
	}
end

local KINDS = {
	shed = { run = shed, swap = 0.95, stay = 3.3 },
	gone = { run = gone, swap = 2.3, stay = 5.7 },
	life = { run = life, swap = 2.4, stay = 5.4 },
}
local HIT = 0.85 -- it shows and strains this long first

local playing = false
local function show(from, to, warning)
	playing = true
	-- Beside the bars if they're on screen, in the middle if not.
	local corner = UI.hudShown() and UI.hudMask or nil
	player:SetAttribute("MaskPlaying", if corner then "corner" else "middle")
	word.AnchorPoint = if corner then Vector2.zero else Vector2.new(0.5, 0)
	word.TextXAlignment = if corner then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	local worse = to > from or warning ~= nil
	local kind = KINDS[if to == 5 then "gone" elseif to == 1 then "life" else "shed"]
	local s = { old = Mask.new(view, from), new = if warning then nil else Mask.new(view, to), worse = worse }
	if s.new then
		s.new:hide()
	end
	word.Text, word.TextColor3 = LEVELS[from].name, tint(from)
	local color = if worse then Color3.fromRGB(110, 10, 8) else Color3.fromRGB(255, 226, 138)
	for _, edge in edges do
		edge.BackgroundColor3 = color
	end
	pop.Enabled, tone.Enabled = true, true
	local start, felt = os.clock(), false
	local finish = if warning then 3.6 else HIT + kind.stay
	while true do
		local t = os.clock() - start
		if t >= finish then
			break
		end
		local fade = smooth(t / 0.25) * (1 - smooth((t - finish + 0.45) / 0.45))
		local shown = if corner then 1 else fade
		local screen = pop.AbsoluteSize
		local size = if corner then corner.AbsoluteSize.X / 3.4 else screen.Y * 0.24
		local strong, more = 0, {}
		if warning then -- cracks, strains and just holds: worse each time
			local w = math.max(0, math.sin(clamp((t - 0.5) / 1.7) * math.pi))
			local loose, shake = w * (3 + warning * 2), w * (1.6 + warning)
			s.old:pose({ piece = function(i, piece)
				return { x = piece.way.X * loose + (seeds[i] - 0.5) * shake * math.sin(t * 45), y = piece.way.Y * loose + (seeds[27 - i] - 0.5) * shake * math.sin(t * 45 + i),
					turn = (seeds[i] - 0.5) * loose * 3 }
			end })
			strong = w
			if not felt and t > 0.45 then
				felt = true
				Rumble.play(FEEL.warning)
			end
		elseif t < HIT then
			local shake = clamp((t - 0.35) / 0.5) * 2.4 * math.sin(t * 59)
			s.old:pose({ piece = function(i)
				return { x = (seeds[i] - 0.5) * shake, y = (seeds[27 - i] - 0.5) * shake }
			end })
		else
			strong, more = kind.run(s, t - HIT)
			if not felt then
				felt = true
				Rumble.play(FEEL[if to == 5 then "gone" elseif to == 1 then "life" elseif worse then "worse" else "better"])
			end
		end
		local seen = 1
		if not warning then
			local new = t > HIT + kind.swap
			seen = if t < HIT then 1 elseif new then smooth((t - HIT - kind.swap) / 0.35) else clamp(1 - (t - HIT) / 0.2)
			word.Text, word.TextColor3 = LEVELS[if new then to else from].name, tint(if new then to else from)
		end
		local middle = UDim2.fromOffset(screen.X * (0.5 + (more.x or 0)), screen.Y * 0.05 + size / 2)
		if corner then
			local at = corner.AbsolutePosition - pop.AbsolutePosition + corner.AbsoluteSize / 2
			middle = UDim2.fromOffset(at.X + (more.x or 0) * screen.X * 0.4, at.Y)
		end
		view.Position = middle
		view.Size = UDim2.fromOffset(size * 3.4 * (more.scale or 1), size * 3.4 * (more.scale or 1))
		view.ImageTransparency = 1 - shown
		local gold = to == 1 or from == 1 -- (it has rays round it)
		word.Position = if corner
			then UDim2.fromOffset(middle.X.Offset - size / 2, middle.Y.Offset - size * (if gold then 1.02 else 0.86))
			else UDim2.fromOffset(screen.X / 2, screen.Y * 0.05 + size * (if gold then 1.16 else 1.02))
		word.Size = UDim2.fromOffset(size * 4, size * 0.26)
		word.TextSize = size * (if corner then 0.27 else 0.21)
		word.TextTransparency, wordLine.Transparency = 1 - fade * seen, 1 - fade * seen * 0.65
		local r = more.ring
		ringLine.Transparency = if r and r < 1 then 1 - (1 - r) * 0.9 * shown else 1
		if r then
			local wide = size * (0.95 + clamp(r) * (if more.wide then 1.4 else 0.7))
			ring.Position, ring.Size = middle, UDim2.fromOffset(wide, wide)
		end
		for _, edge in edges do
			edge.BackgroundTransparency = if corner then 1 else 1 - strong * shown * 0.85
		end
		local much = shown * (if corner then 0.5 else 1)
		tone.Saturation, tone.Brightness = -(more.grey or 0) * much, (more.bright or 0) * much
		RunService.RenderStepped:Wait()
	end
	player:SetAttribute("ShownLevel", to) -- the HUD's own mask and colour follow
	player:SetAttribute("MaskPlaying", nil)
	pop.Enabled, tone.Enabled = false, false
	s.old:destroy()
	if s.new then
		s.new:destroy()
	end
	playing = false
end

---------------------------------------------------------------- the page
local SAID = {
	{ "“That's the one who got my mother out.”", "“If you see them, say thank you.”" },
	{ "“Glad you're around.”", "“My kid wants to be you.”" },
	{ "“Saved my cousin. Wrecked my shop. I don't know.”", "“Whose side are you on, anyway?”" },
	{ "“Don't look. Keep walking.”", "“Lock the door. Now.”" },
	{ "“Please. Take whatever you want.”", "“There's nothing left in there.”" },
}
local page = make("ScreenGui", playerGui, { Name = "ProfilePage", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 25, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local cover = make("Frame", page, { Name = "Cover", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(22, 23, 29), BackgroundTransparency = 1, BorderSizePixel = 0 })
-- Laid out for 1100 x 619 and scaled to the screen.
local stage = make("Frame", cover, { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1100, 619), BackgroundTransparency = 1 })
local fit = make("UIScale", stage, {})
local function label(name, x, y, w, h, size, font, color, props)
	local item = make("TextLabel", stage, { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, TextSize = size, FontFace = font, TextColor3 = color, Text = "", TextXAlignment = Enum.TextXAlignment.Left })
	for key, value in props or {} do
		item[key] = value
	end
	return item
end
local MIDDLE = { TextXAlignment = Enum.TextXAlignment.Center }
local bigView = Mask.view(stage, 78)
bigView.AnchorPoint, bigView.Position, bigView.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(235, 250), UDim2.fromOffset(410, 410)
local bigName = label("Level", 35, 402, 400, 46, 42, BOLD, CREAM, MIDDLE)
local bigLine = label("Line", 35, 450, 400, 24, 19, BOOK, DIM, MIDDLE)
local row = {}
for i, L in LEVELS do
	local x = 462 + (i - 1) * 124 + 47
	local small = Mask.view(stage, 78)
	small.AnchorPoint, small.Position, small.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(x, 130), UDim2.fromOffset(94, 94)
	Mask.new(small, i)
	row[i] = { view = small, name = label("Name" .. i, x - 62, 176, 124, 20, 16, BOOK, CREAM, { TextXAlignment = Enum.TextXAlignment.Center, Text = L.name }) }
end
label("LatelyTitle", 480, 240, 560, 22, 22, BOLD, CREAM, { Text = "Lately" })
local deeds = {}
for i = 1, 5 do
	deeds[i] = label("Deed" .. i, 480, 240 + i * 27, 580, 24, 19, BOOK, DIM, { TextTruncate = Enum.TextTruncate.AtEnd })
end
label("SaidTitle", 480, 424, 560, 22, 22, BOLD, CREAM, { Text = "What they say" })
local said = label("Said", 480, 451, 580, 24, 19, BOOK, DIM)

local big, opened = nil, 0
local function fill()
	local level = player:GetAttribute("ProfileLevel") or 3
	if not big or big.level ~= level then
		if big then
			big:destroy()
		end
		big = Mask.new(bigView, level)
	end
	bigName.Text, bigLine.Text = LEVELS[level].name, LEVELS[level].line
	for i, one in row do
		one.view.ImageTransparency = if i == level then 0 else 0.62
		one.name.TextTransparency, one.name.FontFace = if i == level then 0 else 0.55, if i == level then BOLD else BOOK
	end
	local raw = player:GetAttribute("ProfileLog")
	local ok, list = pcall(HttpService.JSONDecode, HttpService, if raw and raw ~= "" then raw else "[]")
	list = if ok and type(list) == "table" then list else {}
	for i, line in deeds do
		line.Text = if list[i] then list[i].text elseif i == 1 then "Nothing worth talking about yet" else ""
	end
	said.Text = SAID[level][math.random(#SAID[level])]
end
local function open(on)
	if on == (page:GetAttribute("Open") == true) then
		return
	end
	page:SetAttribute("Open", on)
	opened += 1
	local mine = opened
	if on then
		fit.Scale = math.min(workspace.CurrentCamera.ViewportSize.X / 1100, workspace.CurrentCamera.ViewportSize.Y / 619)
		fill()
		page.Enabled = true
		cover.BackgroundTransparency = 0.6
		TweenService:Create(cover, TweenInfo.new(0.2), { BackgroundTransparency = 0.05 }):Play()
		task.spawn(function() -- it looks around a little
			local start = os.clock()
			while opened == mine do
				local t = os.clock() - start
				local loose = (player:GetAttribute("ProfileWarnings") or 0) * 1.6 -- the closer to locking, the looser
				big:pose({ head = Mask.head(math.sin(t * 0.9) * 0.38, math.sin(t * 0.6) * 0.08), raysTurn = t * 0.16,
					piece = if loose > 0 and big.level == 4 then function(i, piece)
						return { x = piece.way.X * loose * seeds[i], y = piece.way.Y * loose * seeds[i] }
					end else nil })
				RunService.RenderStepped:Wait()
			end
		end)
	else
		page.Enabled = false
	end
end
UserInputService.InputBegan:Connect(function(input, handled)
	if not handled and Controls.is("Profile", input) and not Controls.inMenu() and not playing then
		open(true)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if Controls.is("Profile", input) then
		open(false)
	end
end)
UserInputService.WindowFocusReleased:Connect(function()
	open(false)
end)
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	open(false)
end)

-- Fetch the lettering now, so the first pop-up doesn't start in another font.
task.spawn(pcall, function()
	game:GetService("ContentProvider"):PreloadAsync({ word, bigLine })
end)

---------------------------------------------------------------- when to show it
local function busy(corner)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return Controls.inMenu() or page.Enabled or not root or not humanoid or humanoid.Health <= 0
		or (not corner and player:GetAttribute("InCombat")) or (not corner and character:GetAttribute("Flying") and root.AssemblyLinearVelocity.Magnitude > TOO_FAST)
end

while not (player:GetAttribute("Loaded") or player:GetAttribute("SaveFailed")) do
	task.wait(0.5)
end
task.wait(0.5)
local level, warnings = player:GetAttribute("ProfileLevel") or 3, player:GetAttribute("ProfileWarnings") or 0
player:SetAttribute("ShownLevel", level)
local calmSince = os.clock()
while true do
	task.wait(0.2)
	if busy(UI.hudShown()) then
		calmSince = os.clock()
	elseif os.clock() - calmSince > WAIT_AFTER then
		local now, warned = player:GetAttribute("ProfileLevel") or 3, player:GetAttribute("ProfileWarnings") or 0
		if now ~= level then
			local from = level
			level = now
			show(from, now)
		elseif warned > warnings and now == 4 then
			warnings = warned
			show(4, 4, warned)
		else
			warnings = warned
		end
	end
end
