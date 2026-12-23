--!nonstrict
-- Interact prompts in the Mask style: a dark slip in the world with the key in
-- a white cap, what it does, and what it's for beside it. Holding fills a line
-- along the bottom; using it gives a pop.
-- Every ProximityPrompt in the game is drawn this way automatically.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Controls = require(game:GetService("ReplicatedStorage"):WaitForChild("Controls"))
local UI = require(game:GetService("ReplicatedStorage"):WaitForChild("MaskUI"))

local function make(class: string, parent: Instance?, props: any): any
	local item = Instance.new(class)
	for key, value in props do
		(item :: any)[key] = value
	end
	item.Parent = parent
	return item
end

-- Take over every prompt, now and later. On a controller every prompt is Triangle
-- (Controls: Interact), so nothing lands on Square (punch), Circle (grab) or Cross.
local function claim(item: Instance)
	if item:IsA("ProximityPrompt") then
		item.Style = Enum.ProximityPromptStyle.Custom
		item.GamepadKeyCode = Controls.pads("Interact")[1]
	end
end
for _, item in workspace:GetDescendants() do
	claim(item)
end
workspace.DescendantAdded:Connect(claim)

local function keyFor(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): (string?, string?)
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return Controls.glyph(prompt.GamepadKeyCode), nil
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		return "TAP", nil
	end
	return Controls.keyName(prompt.KeyboardKeyCode), nil
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	-- Laid out in studs, not screen pixels: billboards on high-DPI screens
	-- draw text bigger than pixel-sized boxes, so everything here is a
	-- fraction of a box measured in studs, and the text scales to fit it.
	local PX = 26 -- design pixels per stud
	local H = 52 -- tile height, design pixels
	local board = make("BillboardGui", playerGui, {
		Name = "Prompt", AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false,
		Size = UDim2.new(200 / PX, 0, H / PX, 0), Adornee = prompt.Parent, Active = true,
		StudsOffsetWorldSpace = Vector3.new(0, 0.5, 0), -- no MaxDistance: it's measured from the camera, which sits well back
	})
	local group = make("CanvasGroup", board, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1 })
	local tile = make("CanvasGroup", group, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.88),
		BackgroundColor3 = UI.PANEL, BackgroundTransparency = UI.PANEL_SEEN, BorderSizePixel = 0,
	})
	UI.slant(tile, 0, 0.28)
	local scale = make("UIScale", tile, { Scale = 0.85 })
	local LEFT = Enum.TextXAlignment.Left
	local object = make("TextLabel", tile, { BackgroundTransparency = 1, FontFace = UI.TEXT, TextSize = 21, TextScaled = true, TextColor3 = UI.DIM, TextXAlignment = LEFT, ZIndex = 2 })
	local action = make("TextLabel", tile, { BackgroundTransparency = 1, FontFace = UI.BOLD, TextSize = 26, TextScaled = true, TextColor3 = UI.WHITE, TextXAlignment = LEFT, ZIndex = 2 })

	-- The button, in a white cap.
	local badge = make("Frame", tile, { AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = UI.WHITE, BorderSizePixel = 0, ZIndex = 2 })
	make("UICorner", badge, { CornerRadius = UDim.new(0.5, 0) })
	local text, image = keyFor(prompt, inputType)
	local long = text and utf8.len(text) or 1
	local KEY = if long > 1 then 22 + long * 9 else 34 -- how wide the cap is
	local letters = make("TextLabel", badge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, if long > 1 then 0.5 else 0.66), BackgroundTransparency = 1, FontFace = UI.HEAVY, TextColor3 = UI.INK, TextScaled = true, Text = text or "", ZIndex = 3 })
	UI.glyphs(letters, badge)
	if image then
		make("ImageLabel", badge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.75, 0.75), BackgroundTransparency = 1, Image = image, ImageColor3 = UI.INK, ZIndex = 3 })
	end

	-- Holding fills this.
	local LINE = 4 / H
	local lineMax = 1
	local line = make("Frame", tile, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(0, LINE), BackgroundColor3 = UI.accent(), BorderSizePixel = 0, ZIndex = 2 })

	-- Measured with TextService, which waits for the font to load.
	local function measure(label: TextLabel): number
		if not label.Visible or label.Text == "" then
			return 0
		end
		local params = Instance.new("GetTextBoundsParams")
		params.Text, params.Font, params.Size, params.Width = label.Text, label.FontFace, label.TextSize, 1000
		local ok, size = pcall(TextService.GetTextBoundsAsync, TextService, params)
		return if ok then size.X else #label.Text * label.TextSize * 0.5
	end
	-- Lay it all out from the texts' widths (design pixels → fractions).
	local function place(first: number, second: number)
		local W = 10 + KEY + 12 + first + (if second > 0 then 12 + second else 0) + 26
		board.Size = UDim2.new(W / PX / 0.94, 0, H / PX, 0)
		badge.Position, badge.Size = UDim2.fromScale(10 / W, 0.5), UDim2.fromScale(KEY / W, 34 / (H * 0.88))
		local x = 10 + KEY + 12
		action.Position, action.Size = UDim2.fromScale(x / W, 0.2), UDim2.fromScale(first / W, 0.6)
		object.Position, object.Size = UDim2.fromScale((x + first + 12) / W, 0.26), UDim2.fromScale(second / W, 0.5)
	end
	local function fit()
		place(math.max(#action.Text * 13, 40), #object.Text * 10) -- a guess until the measurement comes back
		task.spawn(function()
			local first, second = measure(action), measure(object)
			place(math.ceil(first) + 4, if second > 0 then math.ceil(second) + 4 else 0)
		end)
	end
	local function words_()
		object.Text = prompt.ObjectText
		object.Visible = prompt.ObjectText ~= ""
		action.Text = prompt.ActionText
		fit()
	end
	words_()

	local connections = {
		prompt:GetPropertyChangedSignal("ActionText"):Connect(words_),
		prompt:GetPropertyChangedSignal("ObjectText"):Connect(words_),
		prompt.PromptButtonHoldBegan:Connect(function()
			TweenService:Create(line, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(lineMax, LINE) }):Play()
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			TweenService:Create(line, TweenInfo.new(0.15), { Size = UDim2.fromScale(0, LINE) }):Play()
		end),
		prompt.Triggered:Connect(function()
			-- Pop: the cap flashes your colour and the slip bumps.
			badge.BackgroundColor3 = UI.accent()
			TweenService:Create(badge, TweenInfo.new(0.3), { BackgroundColor3 = UI.WHITE }):Play()
			scale.Scale = 1.1
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			line.Size = UDim2.fromScale(0, LINE)
		end),
	}

	-- Phones: tap the tile.
	if inputType == Enum.ProximityPromptInputType.Touch or prompt.ClickablePrompt then
		local button = make("TextButton", tile, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5 })
		table.insert(connections, button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end))
		table.insert(connections, button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end))
	end

	-- In.
	TweenService:Create(group, TweenInfo.new(0.18), { GroupTransparency = 0 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()

	-- Out, when it goes away.
	prompt.PromptHidden:Wait()
	for _, c in connections do
		c:Disconnect()
	end
	TweenService:Create(group, TweenInfo.new(0.15), { GroupTransparency = 1 }):Play()
	TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0.9 }):Play()
	task.wait(0.16)
	board:Destroy()
end

ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style == Enum.ProximityPromptStyle.Custom then
		build(prompt, inputType)
	end
end)
