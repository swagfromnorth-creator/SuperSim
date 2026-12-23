--!nonstrict
-- The main menu, in the Mask style (mockups/ui-mask.html): your mask and the
-- title, a plain list, and what it leads to on the right, over the city. Your
-- character stands in the middle and strikes a different pose for each page (flight and fight frames from
-- ReplicatedStorage.Animations). The creator waits until we set MenuDone.
-- To playtest without it, set ReplicatedStorage attribute SkipMainMenu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
if ReplicatedStorage:GetAttribute("SkipMainMenu") then
	player:SetAttribute("MenuDone", true)
	return
end
player:SetAttribute("InMenu", true) -- the game's buttons are off and the mouse is free (Controls.inMenu)

local UI = require(ReplicatedStorage:WaitForChild("MaskUI"))
local Mask = require(ReplicatedStorage:WaitForChild("ProfileMask"))
local Art = UI.skin
local LookKit = require(ReplicatedStorage:WaitForChild("LookKit"))
local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local animations = ReplicatedStorage:WaitForChild("Animations")
local make, C, F = Art.make, Art.color, Art.font
local ACCENT = if UI.level() == 3 then UI.START else UI.accent() -- (3 is where everyone starts)
local W, H = 1600, 900

local camera = workspace.CurrentCamera
local playerGui = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- poses
local function A(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Each page's pose: a clip and time, or parts set by hand.
local PAGE_POSES = {
	{ "FlyHover", 0.6 },
	{ "FlyLandHard", 0.3 },
	{ yaw = -30, torso = A(0, 0, 5), head = A(-2, 18, -10), ra = A(128, 0, -34), la = A(-6, 0, -42), rl = A(4, 0, 5), ll = A(-6, 0, -16) },
	{ "FightStance", 0 },
	{ "FlyBurst", 0.4 },
}

local JOINTS = { -- name, parent, C0, C1 (standard R6)
	{ "Torso", "HumanoidRootPart", CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ "Head", "Torso", CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) },
	{ "Right Arm", "Torso", CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ "Left Arm", "Torso", CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
	{ "Right Leg", "Torso", CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0) },
	{ "Left Leg", "Torso", CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0) },
}

-- Where every limb sits (relative to the unturned root) for a page.
local function solve(spec): { [string]: CFrame }
	local out = {}
	if spec[1] then
		out.HumanoidRootPart = A(0, -22, 0)
		local poses = {}
		local seq = animations:FindFirstChild(spec[1], true)
		if seq and seq:IsA("KeyframeSequence") then
			local best, gap
			for _, key in seq:GetKeyframes() do
				local d = math.abs(key.Time - spec[2])
				if not gap or d < gap then
					best, gap = key, d
				end
			end
			for _, p in best:GetDescendants() do
				if p:IsA("Pose") then
					poses[p.Name] = p.CFrame
				end
			end
		end
		for _, j in JOINTS do
			out[j[1]] = out[j[2]] * j[3] * (poses[j[1]] or CFrame.identity) * j[4]:Inverse()
		end
	else
		local base = A(0, spec.yaw, 0)
		local torso = base * spec.torso
		out.HumanoidRootPart = torso
		out.Torso = torso
		out.Head = torso * CFrame.new(0, 1, 0) * spec.head * CFrame.new(0, 0.5, 0)
		out["Right Arm"] = torso * CFrame.new(1.5, 0.5, 0) * spec.ra * CFrame.new(0, -0.5, 0)
		out["Left Arm"] = torso * CFrame.new(-1.5, 0.5, 0) * spec.la * CFrame.new(0, -0.5, 0)
		out["Right Leg"] = CFrame.new(torso:PointToWorldSpace(Vector3.new(0.5, -1, 0))) * base * spec.rl * CFrame.new(0, -1, 0)
		out["Left Leg"] = CFrame.new(torso:PointToWorldSpace(Vector3.new(-0.5, -1, 0))) * base * spec.ll * CFrame.new(0, -1, 0)
	end
	return out
end

---------------------------------------------------------------- the screen
local gui = make("ScreenGui", nil, { Name = "MainMenu", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 60 })
-- Takes every click behind the menu.
make("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Modal = true, Selectable = false, ZIndex = 0 })

for i, side in { { 0, 0.58, 0.06, 0.28 }, { 0.56, 0.44, 0.4, 0.12 } } do -- darker behind the list and the details
	local shade = make("Frame", gui, { Name = "Shade", Position = UDim2.fromScale(side[1], 0), Size = UDim2.fromScale(side[2], 1), BackgroundColor3 = Color3.fromRGB(12, 13, 17) })
	make("UIGradient", shade, { Transparency = NumberSequence.new(if i == 1
		then { NumberSequenceKeypoint.new(0, 0.06), NumberSequenceKeypoint.new(0.52, 0.3), NumberSequenceKeypoint.new(1, 1) }
		else { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.46, 0.4), NumberSequenceKeypoint.new(1, 0.12) }) })
end

local stage = make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 2 })
local stageScale = make("UIScale", stage, {})

local function box(parent, x, y, w, h, z, props)
	local f = make("Frame", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = z or 1 })
	for k, v in props or {} do
		f[k] = v
	end
	return f
end
local function text(parent, x, y, w, h, value, font, size, color, props)
	local t = make("TextLabel", parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Text = value, FontFace = font, TextSize = size,
		TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	for k, v in props or {} do
		t[k] = v
	end
	return t
end
---------------------------------------------------------------- hero
local heroBox = box(stage, 551, 71, 797, 797, 2)
local heroScale = make("UIScale", heroBox, {})
local LAYERS = { -- offset x, y, outline colour, transparency
	{ 16, 14, Color3.new(0, 0, 0), 0.45 },
	{ 0, 0 },
}
local views = {}
for i, layer in LAYERS do
	local vp = make("ViewportFrame", heroBox, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(layer[1], layer[2]), BackgroundTransparency = 1, ZIndex = i,
		Ambient = Color3.fromRGB(175, 160, 160), LightColor = Color3.fromRGB(255, 240, 225), LightDirection = Vector3.new(0.7, -0.6, 0.5) })
	if layer[3] then
		vp.ImageColor3 = layer[3]
		vp.ImageTransparency = layer[4]
		vp.Ambient, vp.LightColor = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	end
	local cam = make("Camera", vp, { FieldOfView = 30 })
	vp.CurrentCamera = cam
	views[i] = { vp = vp, camera = cam, flat = layer[3] ~= nil, parts = {}, extras = {} }
end

local function dressHero(source: Model)
	for _, view in views do
		if view.model then
			view.model:Destroy()
		end
		source.Archivable = true
		local model = source:Clone()
		view.model, view.parts, view.extras = model, {}, {}
		local head = model:FindFirstChild("Head")
		for _, child in model:GetChildren() do
			if child:IsA("Accessory") and head then
				local handle = child:FindFirstChild("Handle")
				if handle then
					local mine = handle:FindFirstChildOfClass("Attachment")
					local theirs = mine and head:FindFirstChild(mine.Name)
					local offset = if theirs then theirs.CFrame * mine.CFrame:Inverse() else head.CFrame:ToObjectSpace(handle.CFrame)
					table.insert(view.extras, { handle, offset })
				end
			end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") then
				d:Destroy()
			end
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if view.flat then -- a plain silhouette, for the outline
					d.Color, d.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
					if d:IsA("MeshPart") then
						d.TextureID = ""
					end
				end
			end
		end
		if view.flat then
			for _, d in model:GetDescendants() do
				if d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") or d:IsA("Decal") or d:IsA("SurfaceAppearance") then
					d:Destroy()
				elseif d:IsA("SpecialMesh") then
					d.TextureId = ""
				end
			end
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if root then
			root.Transparency = 1
		end
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				view.parts[part.Name] = part
			end
		end
		model.Parent = view.vp
	end
end

local goal = solve(PAGE_POSES[1])
local shown = table.clone(goal)
local function drawHero(alpha: number)
	for name, cf in goal do
		shown[name] = shown[name]:Lerp(cf, alpha)
	end
	local mid = shown.Torso.Position
	for _, view in views do
		for name, part in view.parts do
			if shown[name] then
				part.CFrame = shown[name]
			end
		end
		local head = view.parts.Head
		if head then
			for _, extra in view.extras do
				extra[1].CFrame = head.CFrame * extra[2]
			end
		end
		view.camera.CFrame = CFrame.lookAt(mid + Vector3.new(-1.2, -2.2, -15.8), mid)
	end
end

---------------------------------------------------------------- title
local maskView = Mask.view(stage, 78)
maskView.AnchorPoint, maskView.Position, maskView.Size, maskView.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromOffset(154, 150), UDim2.fromOffset(206, 206), 3
local menuMask = Mask.new(maskView, UI.level())
text(stage, 238, 100, 620, 96, "SuperSim", F.serif, 88, C.ink)

---------------------------------------------------------------- menu
local ITEMS = { "Play", "New story", "Your look", "Settings", "Credits" }
local at, row, ready, leaving = 0, nil, false, false
local select, press, render

local LINE = 74
local arrow = text(stage, 90, 0, 36, LINE, "▶", F.serif, 26, ACCENT)
local rows = {}
for i, name in ITEMS do
	local hit = make("TextButton", stage, { Position = UDim2.fromOffset(96, 330 + (i - 1) * LINE), Size = UDim2.fromOffset(460, LINE), BackgroundTransparency = 1, Text = "", ZIndex = 8, Selectable = false })
	local head = text(stage, 96, 330 + (i - 1) * LINE, 460, LINE, name, F.serif, 46, C.ink, { TextTransparency = 0.45 })
	hit.MouseEnter:Connect(function()
		row = nil
		select(i)
	end)
	hit.Activated:Connect(function()
		select(i)
		press()
	end)
	rows[i] = head
end

---------------------------------------------------------------- what it leads to
local body = box(stage, 1174, 290, 390, 460, 2)
local function heading(_, headline)
	body:ClearAllChildren()
	text(body, 26, 36, 340, 46, headline, F.serif, 38, C.ink)
end
local function copy(y, h, value, color, _, size)
	return text(body, 26, y, 340, h, value, F.type, size or 25, color or C.ink, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, RichText = true })
end

local function savedLook()
	return LookKit.decode(player:GetAttribute("Look"))
end
local function name()
	local look = savedLook()
	return if look then `{look.first} {look.last}` else "A stranger"
end

local SETTINGS = { { "Camera shake", "NoShake" }, { "Controller rumble", "NoRumble" }, { "Rumours", "NoTicker" }, { "Blood", "NoBlood" } }
local function toggle(n)
	local key = SETTINGS[n][2]
	player:SetAttribute(key, if player:GetAttribute(key) then nil else true)
	render()
end

local function bar(y, label, value, color)
	text(body, 26, y, 90, 26, label, F.label, 24, C.ink)
	local track = UI.track(body, 220, 12, { Position = UDim2.fromOffset(126, y + 8), ZIndex = 3 })
	track.fill.BackgroundColor3 = color
	track.fill.Size, track.group.Lost.Visible = UDim2.fromScale(math.clamp(value / 100, 0, 1), 1), false
end

function render()
	if at == 1 then
		if not ready then
			heading("", "One moment")
		elseif not savedLook() then
			heading("", "Your first day")
			copy(100, 120, "Make yourself, then step out into Old Town.")
		else
			heading("LAST SEEN · OLD TOWN", name())
			copy(100, 60, `Day {player:GetAttribute("Day") or 1} in town.`)
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			bar(152, "Health", if humanoid then humanoid.Health / humanoid.MaxHealth * 100 else 100, C.ink)
			bar(188, "Energy", player:GetAttribute("Energy") or 100, ACCENT)
			text(body, 26, 232, 304, 40, `${player:GetAttribute("Money") or 0}`, F.serif, 36, C.ink)
		end
	elseif at == 2 then
		heading("FRONT PAGE", "Who will you be?")
		copy(100, 150, "Everyone starts as nobody. What happens to you decides whether the city calls you <b>hero</b>, <b>villain</b>, or nothing at all.")
		if ready and savedLook() then
			copy(280, 70, "Starting over isn't ready yet. Your story stays.", C.inkSoft)
		end
	elseif at == 3 then
		heading("BY-LINE", name())
		copy(100, 150, "Face, hair, clothes and name. Man or woman sets your name list, your wardrobe and what the city calls you.")
		if ready and savedLook() then
			copy(280, 40, "Opens the mirror.", C.inkSoft)
		end
	elseif at == 4 then
		heading("CLASSIFIEDS", "Set it your way")
		for n, setting in SETTINGS do
			local y = 92 + (n - 1) * 50
			local on = not player:GetAttribute(setting[2])
			text(body, 26, y, 250, 46, setting[1], F.label, 25, if row and row ~= n then C.inkSoft else C.ink)
			local track = make("CanvasGroup", body, { Position = UDim2.fromOffset(304, y + 9), Size = UDim2.fromOffset(62, 28), BackgroundColor3 = UI.DARK, BackgroundTransparency = UI.DARK_SEEN, ZIndex = 3 })
			UI.slant(track, 7)
			make("Frame", track, { Position = UDim2.fromOffset(if on then 30 else 4, 4), Size = UDim2.fromOffset(26, 20), BackgroundColor3 = if on then ACCENT else Color3.fromRGB(154, 154, 152) })
			local b = make("TextButton", body, { Position = UDim2.fromOffset(20, y), Size = UDim2.fromOffset(350, 46), Text = "", BackgroundTransparency = 1, ZIndex = 9, Selectable = false })
			b.Activated:Connect(function()
				toggle(n)
			end)
		end
		copy(304, 50, "Kept until you leave the game.", C.inkSoft, F.type, 20)
	else
		heading("COLOPHON", "SuperSim")
		copy(100, 130, "A city you can live in, wreck, and get talked about in.")
	end
end

---------------------------------------------------------------- key hints and ticker
local hints = box(stage, 96, 800, 700, 44, 5)
make("UIListLayout", hints, { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder })
local function drawHints()
	for _, child in hints:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local pad = Controls.onPad()
	for i, hint in { { if pad then "✖" else "ENTER", "Select" }, { if pad then "○" else "BACKSPACE", "Back" } } do
		UI.key(hints, hint[1], { LayoutOrder = i * 2 })
		local words = UI.label(hints, { LayoutOrder = i * 2 + 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), Text = hint[2], TextSize = 24 })
		make("UIPadding", words, { PaddingRight = UDim.new(0, 20) })
	end
end

---------------------------------------------------------------- a short message over it all
local extra = make("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 9, 11), BackgroundTransparency = 0.35, Text = "", AutoButtonColor = false, Visible = false, ZIndex = 10, Selectable = false })
local sheet = make("Frame", extra, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 170), BackgroundTransparency = 1 })
local sheetScale = make("UIScale", sheet, {})
Art.paper(sheet)
local shout = text(sheet, 30, 30, 560, 60, "", F.serif, 32, C.ink, { TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true })
local back = text(sheet, 0, 106, 620, 28, "", F.type, 22, C.inkSoft, { TextXAlignment = Enum.TextXAlignment.Center })
local function showExtra(headline)
	shout.Text = headline
	back.Text = (if Controls.onPad() then "Circle" else "Backspace") .. " or click to go back"
	extra.Visible = true
	sheetScale.Scale = 0.9 * math.max(stageScale.Scale, 0.6)
	TweenService:Create(sheetScale, TweenInfo.new(0.18), { Scale = math.max(stageScale.Scale, 0.6) }):Play()
end
extra.Activated:Connect(function()
	extra.Visible = false
end)

---------------------------------------------------------------- choosing
function select(i)
	i = (i - 1) % #ITEMS + 1
	if i == at or leaving then
		return
	end
	at = i
	for n, head in rows do
		TweenService:Create(head, TweenInfo.new(0.12), { TextTransparency = if n == i then 0 else 0.45, Position = UDim2.fromOffset(if n == i then 138 else 96, 330 + (n - 1) * LINE) }):Play()
	end
	UI.go(arrow, 0.14, { Position = UDim2.fromOffset(96, 330 + (i - 1) * LINE) })
	goal = solve(PAGE_POSES[i])
	heroScale.Scale = 0.9
	TweenService:Create(heroScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	render()
	body.Position = UDim2.fromOffset(1174 + 30, 290) -- the details slide in
	UI.go(body, 0.22, { Position = UDim2.fromOffset(1174, 290) }, Enum.EasingStyle.Quint)
end

---------------------------------------------------------------- the world behind
local hidden, core, connections = {}, {}, {}
local function hide(other)
	if other:IsA("ScreenGui") and other ~= gui and other.Name ~= "Creator" and other.Enabled then
		other.Enabled = false
		table.insert(hidden, other)
	end
end

local function close()
	leaving = true
	for _, c in connections do
		c:Disconnect()
	end
	ContextActionService:UnbindAction("MainMenu")
	RunService:UnbindFromRenderStep("MainMenuCamera")
	for _, other in hidden do
		if other.Parent then
			other.Enabled = true
		end
	end
	for kind, on in core do
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, on)
	end
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	gui:Destroy()
end

-- Back to the street, as the saved character.
local function resume()
	leaving = true
	if player:GetAttribute("Creating") then -- (Studio's always-show-creator switch)
		local ok = pcall(function()
			return (LookKit.folder():WaitForChild("SetLook")):InvokeServer(savedLook())
		end)
		if not ok then
			leaving = false
			showExtra("That didn't work. Try again.")
			return
		end
	end
	close()
	player:SetAttribute("MenuDone", true)
	player:SetAttribute("InMenu", false) -- buttons back on, camera locked
end

local function toCreator() -- (InMenu stays on: the creator turns it off)
	close()
	if not player:GetAttribute("Creating") then
		player:SetAttribute("OpenCreator", true)
	end
	player:SetAttribute("MenuDone", true)
end

function press()
	if not ready or leaving then
		return
	end
	if at == 1 then
		if savedLook() then
			resume()
		else
			toCreator() -- first time: make yourself, then straight into the game
		end
	elseif at == 2 then
		if savedLook() then
			showExtra("Starting over isn't ready yet")
		else
			toCreator()
		end
	elseif at == 3 then
		toCreator()
	elseif at == 4 then
		if row then
			toggle(row)
		else
			row = 1
			render()
		end
	else
		showExtra("Thanks for playing")
	end
end

local function goBack()
	if extra.Visible then
		extra.Visible = false
	elseif row then
		row = nil
		render()
	end
end

local function move(step)
	if extra.Visible then
		return
	end
	if row then
		row = (row - 1 + step) % #SETTINGS + 1
		render()
	else
		select(at + step)
	end
end

local K = Enum.KeyCode
local UP, DOWN = { [K.W] = true, [K.Up] = true, [K.DPadUp] = true }, { [K.S] = true, [K.Down] = true, [K.DPadDown] = true }
local OK = { [K.Return] = true, [K.KeypadEnter] = true, [K.Space] = true, [K.ButtonA] = true }
local NO = { [K.Backspace] = true, [K.ButtonB] = true }
local stickHeld = false
local function input(_, state, object)
	if object.KeyCode == K.Thumbstick1 then
		local y = object.Position.Y
		if math.abs(y) > 0.6 and not stickHeld then
			stickHeld = true
			move(if y > 0 then -1 else 1)
		elseif math.abs(y) < 0.3 then
			stickHeld = false
		end
	elseif state == Enum.UserInputState.Begin then
		local key = object.KeyCode
		if UP[key] then
			move(-1)
		elseif DOWN[key] then
			move(1)
		elseif OK[key] then
			if extra.Visible then
				goBack()
			else
				press()
			end
		elseif NO[key] then
			goBack()
		end
	end
	return Enum.ContextActionResult.Sink
end

-- Every key and button is swallowed while the menu is up.
local sunk = Controls.everything()
table.insert(sunk, Enum.UserInputType.MouseButton1)
table.insert(sunk, Enum.UserInputType.MouseButton2)
ContextActionService:BindActionAtPriority("MainMenu", input, false, 6000, table.unpack(sunk))

local function fit()
	local size = camera.ViewportSize
	stageScale.Scale = math.min(size.X / W, size.Y / H)
end
fit()
table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit))

for _, other in playerGui:GetChildren() do
	hide(other)
end
table.insert(connections, playerGui.ChildAdded:Connect(function(child)
	task.defer(hide, child)
end))
for _, kind in Enum.CoreGuiType:GetEnumItems() do
	if kind ~= Enum.CoreGuiType.All then
		core[kind] = StarterGui:GetCoreGuiEnabled(kind)
	end
end
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)

table.insert(connections, Controls.watchDevice(drawHints))
gui.Parent = playerGui
select(1)

-- A slow drift over the rooftops.
local set = workspace:WaitForChild("CreatorSet", 10)
-- The marker part may not have streamed in yet, so the shot is also kept as an
-- attribute on the folder (update WideShot if CameraWide moves).
local wide: CFrame? = set and set:GetAttribute("WideShot")
local clock = 0
RunService:BindToRenderStep("MainMenuCamera", Enum.RenderPriority.Last.Value + 1, function(dt)
	clock += dt
	if wide then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 50
		camera.CFrame = wide * CFrame.new(math.sin(clock * 0.07) * 6, 2 + math.sin(clock * 0.05) * 1.5, 0) * A(-4, math.sin(clock * 0.07) * 7, 0)
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	drawHero(1 - math.exp(-dt * 14))
	local mouse = UserInputService:GetMouseLocation() / camera.ViewportSize - Vector2.new(0.5, 0.5)
	heroBox.Position = UDim2.fromOffset(551 - mouse.X * 28, 71 - mouse.Y * 16 + math.sin(clock * 1.6) * 7)
	menuMask:pose({ head = Mask.head(math.sin(clock * 0.9) * 0.38, math.sin(clock * 0.6) * 0.08), raysTurn = clock * 0.16 })
end)
if wide then
	pcall(player.RequestStreamAroundAsync, player, wide.Position, 5)
end

-- Fill in the rest once the save is in.
while not player:GetAttribute("LookReady") do
	task.wait(0.1)
end
local character = player.Character or player.CharacterAdded:Wait()
local root = character:WaitForChild("HumanoidRootPart", 10)
task.wait(0.4) -- let the server finish dressing them
if root and not root.Anchored and player:GetAttribute("InMenu") then
	root.Anchored = true
	player:GetAttributeChangedSignal("InMenu"):Once(function() -- after Play, or after the creator
		root.Anchored = false
	end)
end
if savedLook() then
	dressHero(character)
else
	dressHero(LookKit.body(LookKit.random()))
end
ready = true
render()
