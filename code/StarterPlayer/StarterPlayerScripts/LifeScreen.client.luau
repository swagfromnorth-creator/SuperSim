--!nonstrict
-- The player's own numbers on screen, the timing bar while training, and the
-- fade to black when they sleep.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Controls = require(ReplicatedStorage:WaitForChild("Controls")) -- which button does what
local life = ReplicatedStorage:WaitForChild("Life")
local showRep = require(life:WaitForChild("Reps")) :: any
local trainEvent = life:WaitForChild("Train") :: RemoteEvent
local noticeEvent = life:WaitForChild("Notice") :: RemoteEvent

local player = Players.LocalPlayer

local UI = require(ReplicatedStorage:WaitForChild("MaskUI"))
local Mask = require(ReplicatedStorage:WaitForChild("ProfileMask"))
local make, label = UI.make, UI.label

local gui = UI.screen("LifeScreen")

------------------------------------------------------------------- your numbers
-- What you're training, top right, only while you're at it.
local FULL = 100
local card = make("CanvasGroup", gui, { Name = "Stats", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(450, 260), BackgroundTransparency = 1, GroupTransparency = 1, Visible = false })
UI.fit(card)
local rows = {}
for i, name in { "Strength", "Stamina", "Toughness" } do
	local y = 60 + (i - 1) * 58
	local title = label(card, { Position = UDim2.fromOffset(60, y), Size = UDim2.fromOffset(330, 30), TextSize = 26, Text = name })
	local bar = UI.track(card, 330, 9, { Position = UDim2.fromOffset(60, y + 36) })
	bar.set((player:GetAttribute(name) or 0) / FULL)
	player:GetAttributeChangedSignal(name):Connect(function()
		bar.set((player:GetAttribute(name) or 0) / FULL)
	end)
	rows[name] = { title = title, bar = bar }
end

local logShown = 0
local function showLog(stat: string?)
	logShown += 1
	for name, row in rows do
		local color = if name == stat then UI.accent() else UI.WHITE
		row.title.TextColor3, row.bar.fill.BackgroundColor3 = color, color
	end
	card.Visible = true
	TweenService:Create(card, TweenInfo.new(0.25), { GroupTransparency = 0 }):Play()
end
local function hideLog(after: number)
	local mine = logShown
	task.delay(after, function()
		if logShown ~= mine then
			return
		end
		local tween = TweenService:Create(card, TweenInfo.new(0.6), { GroupTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		if logShown == mine then
			card.Visible = false
		end
	end)
end

------------------------------------------------------------------------ notices

noticeEvent.OnClientEvent:Connect(function(message)
	UI.news(message)
end)

----------------------------------------------------------------------- training

local panel = make("Frame", gui, { Name = "Training", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(640, 214), BackgroundTransparency = 1, Visible = false })
UI.fit(panel)
local title = label(panel, { Size = UDim2.fromOffset(300, 34), FontFace = UI.HEAVY, TextSize = 32 })
local reps -- the triangles, one per rep
local lane = make("CanvasGroup", panel, { Position = UDim2.fromOffset(0, 54), Size = UDim2.fromOffset(640, 26), BackgroundColor3 = UI.DARK, BackgroundTransparency = UI.DARK_SEEN })
UI.slant(lane, 11)
local zone = make("Frame", lane, { AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 0.45 })
local core = make("Frame", zone, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.34, 1) })
UI.onAccent(function(color)
	zone.BackgroundColor3, core.BackgroundColor3 = color, color
end)
local pinLane = make("Frame", panel, { Position = lane.Position, Size = lane.Size, BackgroundTransparency = 1 })
local marker = make("Frame", pinLane, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7, 42), BackgroundColor3 = UI.WHITE, ZIndex = 3 })
local hints = UI.row(panel, { Position = UDim2.fromOffset(0, 100) }, 10)
local repWord
for i, one in { { "Rep", "Lift" }, { "StopTraining", "Stop" } } do
	UI.key(hints, one[1], { LayoutOrder = i * 2 })
	local words = label(hints, { LayoutOrder = i * 2 + 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), TextSize = 24, Text = one[2] })
	make("UIPadding", words, { PaddingRight = UDim.new(0, 22) })
	repWord = repWord or words
end

local SWEEP = { Strength = 1.35, Stamina = 1.1, Toughness = 1.2 } -- seconds from one end to the other
local WIDTH, NARROWEST = 0.24, 0.15
local TITLES = { Strength = "Lift", Stamina = "Keep the pace", Toughness = "Hit the bag" }

local set: any = nil
local random = Random.new()

local function nextZone()
	local width = math.max(WIDTH - set.reps * 0.012, NARROWEST)
	set.width, set.center, set.began = width, random:NextNumber(0.25, 0.75), os.clock()
	zone.Position, zone.Size = UDim2.fromScale(set.center, 0), UDim2.fromScale(width, 1)
	title.Text, title.TextColor3 = TITLES[set.stat], UI.WHITE
	repWord.Text = if set.stat == "Strength" then "Lift" elseif set.stat == "Stamina" then "Step" else "Hit"
	set.open = true
end

local function position(): number
	local t = ((os.clock() - set.began) / SWEEP[set.stat]) % 2
	return if t < 1 then t else 2 - t
end

local RESULT = { [0] = "Missed", [1] = "Good", [2] = "Perfect" }
local RESULT_COLOR = { [0] = UI.RED, [1] = UI.WHITE, [2] = UI.GOLD }

local function press()
	local mine = set
	if not mine or not mine.open or os.clock() - mine.started < 0.45 then
		return
	end
	mine.open = false
	local off = math.abs(position() - mine.center)
	local quality = if off <= mine.width * 0.17 then 2 elseif off <= mine.width / 2 + 0.008 then 1 else 0
	marker.Position = UDim2.fromScale(position(), 0.5)
	mine.reps += 1
	reps.set(mine.reps, UI.accent())
	title.Text, title.TextColor3 = RESULT[quality], RESULT_COLOR[quality]
	trainEvent:FireServer("Rep", quality)
	if player.Character then
		task.spawn(showRep, player.Character, mine.stat, quality, mine.machine)
	end
	task.wait(mine.time)
	if set == mine and mine.reps < mine.total then
		nextZone()
	end
end

-- (No jump toggle here any more: jumping is off everywhere, see CombatControls.)

local function stop()
	set = nil
	panel.Visible = false
	ProximityPromptService.Enabled = true
end

UserInputService.InputBegan:Connect(function(input, handled)
	if not set or UserInputService:GetFocusedTextBox() or Controls.inMenu() then
		return
	end
	if Controls.is("StopTraining", input) and os.clock() - set.started > 0.6 and not set.leaving then
		set.leaving = true
		trainEvent:FireServer("Stop") -- they step off the machine
	elseif Controls.is("Rep", input) or (input.UserInputType == Enum.UserInputType.Touch and not handled) then
		press()
	end
end)

RunService.RenderStepped:Connect(function()
	if not set then
		return
	end
	if set.open then
		marker.Position = UDim2.fromScale(position(), 0.5)
	end
end)

-------------------------------------------------------------------------- sleep

local dark = make("ScreenGui", player.PlayerGui, { Name = "SleepScreen", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50 })
local cover = make("Frame", dark, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 9, 11), BackgroundTransparency = 1, BorderSizePixel = 0 })
local morning = label(cover, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(1, 0.1), FontFace = UI.HEAVY, TextSize = 58, TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1 })
UI.fit(morning)
local sleepView = Mask.view(cover, 60)
sleepView.AnchorPoint, sleepView.Position, sleepView.Size, sleepView.ImageTransparency = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.41), UDim2.fromScale(0.19, 0.19), 1
make("UIAspectRatioConstraint", sleepView, { DominantAxis = Enum.DominantAxis.Height })
local sleepMask

local function fade(item: Instance, goal: any, seconds: number)
	TweenService:Create(item, TweenInfo.new(seconds), goal):Play()
end

trainEvent.OnClientEvent:Connect(function(what, stat, total, time, machine)
	if what == "Start" then
		set = { stat = stat, total = total, time = time, machine = machine, reps = 0, started = os.clock() }
		if reps then
			reps.strip:Destroy()
		end
		reps = UI.triangles(panel, total, 300, 32, { Position = UDim2.fromOffset(340, 4) })
		ProximityPromptService.Enabled = false
		panel.Visible = true
		showLog(stat)
		nextZone()
	elseif what == "Stop" then
		stop()
		hideLog(2.5)
		if cover.BackgroundTransparency < 1 then
			fade(cover, { BackgroundTransparency = 1 }, 0.8)
			fade(morning, { TextTransparency = 1 }, 0.5)
			fade(sleepView, { ImageTransparency = 1 }, 0.5)
		end
	elseif what == "Sleep" then
		task.wait(1.1)
		fade(cover, { BackgroundTransparency = 0 }, 1.2)
		task.wait(1.7)
		morning.Text = `Day {player:GetAttribute("Day")}`
		if sleepMask then
			sleepMask:destroy()
		end
		sleepMask = Mask.new(sleepView, UI.level())
		fade(morning, { TextTransparency = 0 }, 0.4)
		fade(sleepView, { ImageTransparency = 0 }, 0.4)
	end
end)
