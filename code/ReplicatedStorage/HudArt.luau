--!strict
-- Shared look for the street tabloid HUD: image IDs, colours, fonts, and
-- helpers that build paper scraps, tape, ink rings and ink bars.
-- Every helper falls back to plain shapes while an image ID is empty, so the
-- HUD works before the art is uploaded. Paste each uploaded ID below.

local Art = {}

Art.ids = {
	paper = "rbxassetid://133741197187915",    -- paper_torn.png  512x256, 9-slice
	tape = "rbxassetid://102425316523977",     -- tape.png        256x64
	pin = "rbxassetid://88128650326829",      -- pin.png         64x64
	ring = "rbxassetid://118736558114994",     -- ink_ring.png    128x128 (white, tinted)
	fill = "rbxassetid://109598420563810",     -- ink_fill.png    512x32  (white, tinted)
	track = "rbxassetid://96017656429311",    -- ink_track.png   512x32  (white, tinted)
	eye = "rbxassetid://111303500080785",      -- eye.png         64x32   (white, tinted)
	band = "rbxassetid://86462640174178",     -- ticker_band.png 1024x64, 9-slice
	card = "rbxassetid://118638115314244",     -- index_card.png  540x256
}

Art.color = {
	paper = Color3.fromRGB(239, 230, 209),
	news = Color3.fromRGB(232, 227, 214),
	ink = Color3.fromRGB(28, 26, 23),
	inkSoft = Color3.fromRGB(77, 70, 60),
	red = Color3.fromRGB(176, 40, 29),
	health = Color3.fromRGB(155, 35, 26),
	energy = Color3.fromRGB(47, 82, 51),
	cream = Color3.fromRGB(244, 239, 227),
	gain = Color3.fromRGB(143, 227, 154),
	loss = Color3.fromRGB(255, 140, 128),
	marker = Color3.fromRGB(35, 74, 125),
}

local function family(name: string, weight: Enum.FontWeight?): Font
	return Font.new(`rbxasset://fonts/families/{name}.json`, weight or Enum.FontWeight.Regular)
end
Art.font = {
	type = family("SpecialElite"),
	serif = family("Merriweather", Enum.FontWeight.Heavy),
	gothic = family("GrenzeGotisch", Enum.FontWeight.ExtraBold),
	marker = family("PermanentMarker"),
	label = family("Oswald", Enum.FontWeight.SemiBold),
	labelBold = family("Oswald", Enum.FontWeight.Bold),
}

local function asset(id: string): string
	if id == "" then
		return ""
	end
	return if id:find("://") then id else "rbxassetid://" .. id
end

function Art.make(class: string, parent: Instance?, props: any): any
	local item = Instance.new(class)
	for key, value in props do
		(item :: any)[key] = value
	end
	item.Parent = parent
	return item
end
local make = Art.make

-- A torn paper scrap filling its parent. Returns the background object.
function Art.paper(parent: GuiObject, tint: Color3?, z: number?): GuiObject
	local color = tint or Art.color.paper
	if Art.ids.paper ~= "" then
		return make("ImageLabel", parent, {
			Name = "Paper", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = z or 0,
			Image = asset(Art.ids.paper), ImageColor3 = color,
			ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(28, 28, 484, 228), SliceScale = 0.5,
		})
	end
	local frame = make("Frame", parent, { Name = "Paper", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z or 0 })
	make("UIStroke", frame, { Color = Color3.new(0, 0, 0), Transparency = 0.75, Thickness = 1 })
	return frame
end

-- A soft drop shadow under a paper piece (a blurred dark copy, offset down).
function Art.shadow(parent: GuiObject)
	if Art.ids.paper == "" then
		return
	end
	make("ImageLabel", parent, {
		Name = "Shadow", BackgroundTransparency = 1, Size = UDim2.new(1, 4, 1, 4), Position = UDim2.fromOffset(1, 5), ZIndex = -1,
		Image = asset(Art.ids.paper), ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.6,
		ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(28, 28, 484, 228), SliceScale = 0.5,
	})
end

-- A strip of tape centred at (x, y) in offset pixels on the parent.
function Art.tape(parent: GuiObject, x: number, y: number, rotation: number, width: number?)
	local w = width or 74
	if Art.ids.tape ~= "" then
		make("ImageLabel", parent, {
			Name = "Tape", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, w * 0.3), Rotation = rotation, ZIndex = 5, Image = asset(Art.ids.tape),
		})
	else
		make("Frame", parent, {
			Name = "Tape", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 20),
			Rotation = rotation, ZIndex = 5, BackgroundColor3 = Color3.fromRGB(232, 219, 166), BackgroundTransparency = 0.3, BorderSizePixel = 0,
		})
	end
end

function Art.pin(parent: GuiObject, x: number, y: number)
	if Art.ids.pin ~= "" then
		make("ImageLabel", parent, { Name = "Pin", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(22, 22), ZIndex = 6, Image = asset(Art.ids.pin) })
	else
		local dot = make("Frame", parent, { Name = "Pin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(14, 14), ZIndex = 6, BackgroundColor3 = Art.color.red })
		make("UICorner", dot, { CornerRadius = UDim.new(1, 0) })
	end
end

-- An inked key ring with a key letter in it. Returns ring, label.
function Art.ring(parent: Instance, size: number, color: Color3, key: string, font: Font?): (GuiObject, TextLabel)
	local ring: GuiObject
	if Art.ids.ring ~= "" then
		ring = make("ImageLabel", parent, { Name = "Key", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Image = asset(Art.ids.ring), ImageColor3 = color })
	else
		ring = make("Frame", parent, { Name = "Key", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size) })
		make("UICorner", ring, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", ring, { Color = color, Thickness = math.max(2, size * 0.08) })
	end
	local label = make("TextLabel", ring, {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = key, TextColor3 = color,
		FontFace = font or Art.font.labelBold, TextSize = math.floor(size * 0.48),
	})
	return ring, label
end

-- A rough ink bar. Returns { set = function(0..1), lost = Frame } with the
-- fill cropped live so the torn ink edge stays sharp at any value.
function Art.bar(parent: GuiObject, width: number, height: number, color: Color3)
	local holder = make("Frame", parent, { Name = "Bar", BackgroundTransparency = 1, Size = UDim2.fromOffset(width, height) })
	if Art.ids.track ~= "" then
		make("ImageLabel", holder, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = asset(Art.ids.track), ImageColor3 = Art.color.ink, ImageTransparency = 0.35,
			ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(8, 8, 504, 24), SliceScale = height / 32 })
	else
		make("UIStroke", make("Frame", holder, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }), { Color = Art.color.ink, Transparency = 0.45, Thickness = 1.5 })
	end
	local function strip(tint: Color3, transparency: number): Frame
		-- Resized, not clipped: Roblox ignores clipping inside rotated frames,
		-- and these bars sit on tilted paper.
		local clip = make("Frame", holder, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
		clip:GetPropertyChangedSignal("Size"):Connect(function()
			clip.Visible = clip.Size.X.Scale > 0.005
		end)
		if Art.ids.fill ~= "" then
			-- Solid ink underneath so the worn texture only roughens the edges.
			make("Frame", clip, { Position = UDim2.fromOffset(2, math.ceil(height * 0.18)), Size = UDim2.new(1, -4, 0, height - 2 * math.ceil(height * 0.18)), BackgroundColor3 = tint,
				BackgroundTransparency = math.min(1, transparency + 0.08), BorderSizePixel = 0 })
			make("ImageLabel", clip, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = asset(Art.ids.fill), ImageColor3 = tint, ImageTransparency = transparency,
				ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(8, 8, 504, 24), SliceScale = height / 32 })
		else
			make("Frame", clip, { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 0, height - 4), BackgroundColor3 = tint, BackgroundTransparency = transparency, BorderSizePixel = 0 })
		end
		return clip
	end
	local lost = strip(color, 0.65)
	local fill = strip(color, 0)
	return { holder = holder, fill = fill, lost = lost }
end

-- Light text printed straight on the world, with a soft dark copy behind it
-- so it reads over sky or street alike. `props` go on the holder frame
-- (Size, Position, AnchorPoint, LayoutOrder...); `text` on the label.
-- Returns the label; setting its Text/TextTransparency/TextColor3 keeps the
-- shadow in step.
function Art.worldText(parent: Instance, holderProps: any, textProps: any): TextLabel
	local holder = make("Frame", parent, { BackgroundTransparency = 1 })
	for key, value in holderProps do
		(holder :: any)[key] = value
	end
	local function label(): TextLabel
		local l = make("TextLabel", holder, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
		for key, value in textProps do
			(l :: any)[key] = value
		end
		return l
	end
	local back = label()
	back.Name = "Shadow"
	back.Position = UDim2.fromOffset(0, 2)
	back.TextColor3 = Color3.new(0, 0, 0)
	back.TextTransparency = 0.5 + 0.5 * (textProps.TextTransparency or 0)
	make("UIStroke", back, { Color = Color3.new(0, 0, 0), Transparency = 0.7 + 0.3 * (textProps.TextTransparency or 0), Thickness = 3 })
	local front = label()
	front.Name = "Text"
	if textProps.TextColor3 == nil then
		front.TextColor3 = Art.color.cream
	end
	make("UIStroke", front, { Color = Color3.new(0, 0, 0), Transparency = 0.55 + 0.45 * (textProps.TextTransparency or 0), Thickness = 1.2 })
	front:GetPropertyChangedSignal("Text"):Connect(function()
		back.Text = front.Text
	end)
	front:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		back.TextTransparency = 0.5 + 0.5 * front.TextTransparency
		back.UIStroke.Transparency = 0.7 + 0.3 * front.TextTransparency
		front.UIStroke.Transparency = 0.55 + 0.45 * front.TextTransparency
	end)
	return front
end

-- Load every image and font once when the game starts, so nothing has to
-- load in the middle of walking around the first time a slip or band shows.
if game:GetService("RunService"):IsClient() then
	task.spawn(function()
		local list: { any } = {}
		for _, id in Art.ids do
			if id ~= "" then
				local image = Instance.new("ImageLabel")
				image.Image = id
				table.insert(list, image)
			end
		end
		for _, font in Art.font do
			local label = Instance.new("TextLabel")
			label.FontFace = font
			label.Text = "Aa"
			table.insert(list, label)
		end
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list)
		end)
		for _, item in list do
			item:Destroy()
		end
	end)
end

return Art
