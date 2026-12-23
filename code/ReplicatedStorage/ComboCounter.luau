--!strict
-- Hits in a row, on the right of the screen: a big number, a line that runs out
-- (land another hit before it's empty), and eight triangles filling up to a
-- knockout. White, gold once the knockout is ready. Calm on purpose: a hit only
-- nudges the number up into place, and a lost combo fades away.
-- Sizes are for a screen 900 high (mockups\ui-mask.html).
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Controls = require(ReplicatedStorage:WaitForChild("Controls")) :: any
local Art = require(ReplicatedStorage:WaitForChild("HudArt")) :: any

local BIG = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local WHITE, GOLD, LATE = Color3.new(1, 1, 1), Color3.fromRGB(255, 207, 56), Color3.fromRGB(255, 122, 94)
local DARK, DARK_SEEN = Color3.fromRGB(10, 11, 14), 0.4
local CLEAN = Color3.fromRGB(120, 226, 255) -- a well-timed hit
local NUMBER = 190 -- how tall the number is
local LATE_AT = 0.28 -- the line turns orange with this share of the time left
local NUDGE, CLEAN_FOR = 12, 0.26
local WIDE, TALL = 64, 32 -- one triangle

local Counter = {}

function Counter.new(gui: ScreenGui, needed: number)
	local self = {}
	local HOME = UDim2.new(1, -60, 0.262, 0)
	local group = Art.make("CanvasGroup", gui, { Name = "Counter", AnchorPoint = Vector2.new(1, 0), Position = HOME, Size = UDim2.fromOffset(420, 350), BackgroundTransparency = 1, GroupTransparency = 1, Visible = false })
	local scale = Art.make("UIScale", group, {})

	-- Text stops growing at size 100, so the number is scaled up instead.
	local holder = Art.make("Frame", group, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(420 / (NUMBER / 100), 105), BackgroundTransparency = 1 })
	Art.make("UIScale", holder, { Scale = NUMBER / 100 })
	local function number(offset: number, color: Color3, transparency: number)
		return Art.make("TextLabel", holder, { BackgroundTransparency = 1, Position = UDim2.fromOffset(offset - 5, offset), Size = UDim2.fromScale(1, 1), FontFace = BIG, Text = "", TextSize = 100, TextColor3 = color, TextTransparency = transparency, TextXAlignment = Enum.TextXAlignment.Right })
	end
	local under, over = number(2, Color3.new(0, 0, 0), 0.6), number(0, WHITE, 0)

	local track = Art.make("Frame", group, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 212), Size = UDim2.fromOffset(298, 7), BackgroundColor3 = DARK, BackgroundTransparency = DARK_SEEN, BorderSizePixel = 0 })
	local left = Art.make("Frame", track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 })

	-- A triangle is a square standing on its corner, with half of it cut off.
	local strip = Art.make("Frame", group, { Name = "Strip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 232), Size = UDim2.fromOffset(298, TALL), BackgroundTransparency = 1 })
	local shapes = {}
	local step = (298 - WIDE) / (needed - 1)
	for i = 1, needed do
		local up = i % 2 == 1
		local window = Art.make("Frame", strip, { Position = UDim2.fromOffset((i - 1) * step, 0), Size = UDim2.fromOffset(WIDE, TALL), BackgroundTransparency = 1, ClipsDescendants = true })
		shapes[i] = Art.make("Frame", window, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, if up then 1 else 0), Size = UDim2.fromOffset(TALL * math.sqrt(2) - 4, TALL * math.sqrt(2) - 4), Rotation = 45, BackgroundColor3 = DARK, BackgroundTransparency = DARK_SEEN, BorderSizePixel = 0 })
	end

	local ready = Art.make("Frame", group, { Name = "Ready", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 286), Size = UDim2.fromOffset(300, 38), BackgroundTransparency = 1, Visible = false })
	Art.make("UIListLayout", ready, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder })
	local key = Art.make("TextLabel", ready, { LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), BackgroundColor3 = WHITE, FontFace = BOLD, Text = "", TextSize = 20, TextColor3 = Color3.fromRGB(17, 17, 17) })
	Art.make("UICorner", key, { CornerRadius = UDim.new(0.5, 0) })
	Art.make("UIPadding", key, { PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 11) })
	local word = Art.make("TextLabel", ready, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), BackgroundTransparency = 1, FontFace = BOLD, Text = "Knockout", TextSize = 32, TextColor3 = WHITE })
	Art.make("UIStroke", word, { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1.5 })

	task.spawn(function() -- the fonts, or the first number of the game is blank
		game:GetService("ContentProvider"):PreloadAsync({ over, word })
	end)

	local shown, was, gold, cleanUntil, turn = false, 0, false, 0, 0
	local function go(item: Instance, time: number, goal: any)
		TweenService:Create(item, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	end

	-- value: hits in a row. since: how many of them count towards the next
	-- knockout. clean: this one was well timed.
	function self.set(value: number, since: number, clean: boolean?)
		gold = since >= needed
		if value >= 2 then
			under.Text, over.Text = tostring(value), tostring(value)
			for i, shape in shapes do
				local on = i <= since
				shape.BackgroundColor3 = if not on then DARK elseif gold then GOLD else WHITE
				shape.BackgroundTransparency = if on then 0 else DARK_SEEN
			end
			ready.Visible = gold
			key.Text = if gold then Controls.hint("Heavy") else ""
			if value > was then
				if clean then
					cleanUntil = os.clock() + CLEAN_FOR
				end
				holder.Position = UDim2.new(1, 0, 0, NUDGE)
				go(holder, 0.1, { Position = UDim2.fromScale(1, 0) })
			end
		end
		was = value
		if (value >= 2) ~= shown then
			shown = value >= 2
			turn += 1
			if shown then
				group.Position, group.Visible = HOME, true
				go(group, 0.1, { GroupTransparency = 0 })
			else
				local mine = turn
				go(group, 0.25, { GroupTransparency = 1, Position = HOME + UDim2.fromOffset(0, 14) })
				task.delay(0.3, function()
					if mine == turn then
						group.Visible = false
					end
				end)
			end
		end
	end

	-- Every frame: the share of the time that's left.
	function self.time(share: number)
		if not shown and was < 2 and group.Visible then
			return -- lost: fades as it was, with the line empty
		end
		share = math.clamp(share, 0, 1)
		left.Size = UDim2.fromScale(share, 1)
		left.BackgroundColor3 = if gold then GOLD elseif share < LATE_AT then LATE else WHITE
		over.TextColor3 = if gold then GOLD elseif os.clock() < cleanUntil then CLEAN else WHITE
		scale.Scale = math.clamp((workspace.CurrentCamera :: Camera).ViewportSize.Y / 900, 0.6, 1.6)
	end

	return self
end

return Counter
