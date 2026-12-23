--!nonstrict
-- What you just did to someone, on your screen:
--   knocked out   a yellow flash. They'll get up again.
--   killed        the colour and the sound drain away for a moment, and the edges
--                 close in. The body doesn't move again (Server.Combat).
-- The server says so for people in the city (Combat.Outcome); the test fight's
-- enemies (FlowEnemy) are only ever knocked out.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UI = require(ReplicatedStorage:WaitForChild("MaskUI"))
local Rumble = require(ReplicatedStorage:WaitForChild("Rumble"))
local player = Players.LocalPlayer

local YELLOW, FLASH, FLASH_TIME = Color3.fromRGB(255, 205, 40), 0.42, 0.4 -- how strong, how long
local FLASH_GAP = 0.25 -- several at once are one flash
local DEAD_IN, DEAD_HOLD, DEAD_OUT = 0.12, 1.3, 1.6 -- seconds

local gui = UI.screen("Outcome", -5) -- under everything else
local sheet = UI.make("Frame", gui, { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
local edges = {}
for i, at in { { 0, 0, 0.36, 1, 0 }, { 0.64, 0, 0.36, 1, 180 }, { 0, 0, 1, 0.42, 90 }, { 0, 0.58, 1, 0.42, 270 } } do
	edges[i] = UI.make("Frame", gui, { Name = "Edge", Position = UDim2.fromScale(at[1], at[2]), Size = UDim2.fromScale(at[3], at[4]), BackgroundTransparency = 1 })
	UI.make("UIGradient", edges[i], { Rotation = at[5], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.6), NumberSequenceKeypoint.new(1, 1) }) })
end
local tone = Instance.new("ColorCorrectionEffect")
tone.Name, tone.Enabled = "OutcomeTone", false
tone.Parent = Lighting
local muffle = Instance.new("EqualizerSoundEffect")
muffle.Name, muffle.Enabled = "OutcomeMuffle", false
muffle.LowGain, muffle.MidGain, muffle.HighGain = 0, 0, 0
muffle.Parent = SoundService:FindFirstChild("World") or SoundService

local deadAt, flashAt = -math.huge, -math.huge
local link
local function step()
	local now = os.clock()
	local flash = math.clamp(1 - (now - flashAt) / FLASH_TIME, 0, 1) ^ 2
	local t = now - deadAt
	local dead = if t < DEAD_IN then t / DEAD_IN elseif t < DEAD_IN + DEAD_HOLD then 1 else math.clamp(1 - (t - DEAD_IN - DEAD_HOLD) / DEAD_OUT, 0, 1)
	dead = dead * dead * (3 - 2 * dead)
	sheet.BackgroundColor3, sheet.BackgroundTransparency = YELLOW, 1 - FLASH * flash
	for _, edge in edges do
		edge.BackgroundColor3 = if dead > 0 then Color3.fromRGB(9, 5, 6) else YELLOW
		edge.BackgroundTransparency = 1 - math.max(0.95 * dead, 0.7 * flash)
	end
	tone.Enabled, muffle.Enabled = dead > 0.01, dead > 0.01
	tone.Saturation, tone.Brightness, tone.Contrast = -0.95 * dead, -0.09 * dead, 0.18 * dead
	muffle.HighGain, muffle.MidGain = -34 * dead, -12 * dead
	if flash <= 0 and dead <= 0 and t > DEAD_IN then
		link:Disconnect()
		link = nil
	end
end
local function run()
	link = link or RunService.RenderStepped:Connect(step)
end
local function knockedOut()
	if os.clock() - flashAt > FLASH_GAP then
		flashAt = os.clock()
		run()
	end
end
local function killed()
	deadAt, flashAt = os.clock(), -math.huge
	run()
	Rumble.play({ { 0, 0.9 }, { 90, 0.3 }, { 260, 0 }, { 620, 0 }, { 640, 0.5 }, { 760, 0 } })
end

ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Outcome").OnClientEvent:Connect(function(what)
	if what == "Dead" then
		killed()
	else
		knockedOut()
	end
end)
local function watch(model)
	model:GetAttributeChangedSignal("FlowState"):Connect(function()
		if model:GetAttribute("FlowState") == "out" then
			knockedOut()
		end
	end)
end
CollectionService:GetInstanceAddedSignal("FlowEnemy"):Connect(watch)
for _, model in CollectionService:GetTagged("FlowEnemy") do
	watch(model)
end
