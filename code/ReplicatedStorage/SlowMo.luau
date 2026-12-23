--!strict
-- Client only: slow motion on a finishing hit. Decides when one is worth it, and
-- slows and dresses everything that isn't a clip: debris and dust, colours,
-- sound. The fight scripts slow the clips themselves.
--   roll(name, chance)     is it slow this time? Never twice in a row, and
--                          likelier each time it isn't
--   begin(pace, seconds)   0.15 = 15% speed; holds, then eases back
--   stop()                 back to normal at once
--   curve(x, pace)         the speed at x (0 to 1) of the way through
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Effects = require(ReplicatedStorage:WaitForChild("Effects")) :: any

local SlowMo = {}

local HOLD = 0.5 -- this much of it at full slowness, the rest easing back
local LIKELIER = 0.15
local misses: { [string]: number } = {}
local random = Random.new()
local color: ColorCorrectionEffect, sound: EqualizerSoundEffect
local began, lasts, slowest, running = 0, 0, 1, false

function SlowMo.roll(name: string, chance: number): boolean
	local missed = misses[name]
	-- missed is -1 straight after a slow one
	local yes = missed ~= -1 and random:NextNumber() < chance + LIKELIER * (missed or 0)
	misses[name] = if yes then -1 elseif missed == -1 then 0 else (missed or 0) + 1
	return yes
end

function SlowMo.curve(x: number, pace: number): number
	if x <= HOLD then
		return pace
	end
	local back = math.clamp((x - HOLD) / (1 - HOLD), 0, 1)
	return pace + (1 - pace) * back * back * (3 - 2 * back)
end

local function show(depth: number) -- 0 normal, 1 fully in it
	color.Enabled, sound.Enabled = depth > 0.01, depth > 0.01
	color.Contrast = 0.16 * depth
	color.Saturation = -0.3 * depth
	color.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 240, 222), depth)
	sound.HighGain, sound.MidGain = -26 * depth, -7 * depth
end

local function step()
	local x = (os.clock() - began) / lasts
	if x >= 1 then
		SlowMo.stop()
		return
	end
	local pace = SlowMo.curve(x, slowest)
	Effects.pace(pace)
	show((1 - pace) / (1 - slowest) * math.min((os.clock() - began) / 0.06, 1))
end

function SlowMo.begin(pace: number, seconds: number)
	if not color then
		color = Instance.new("ColorCorrectionEffect")
		color.Name = "SlowMoColor"
		color.Parent = Lighting
		sound = Instance.new("EqualizerSoundEffect")
		sound.Name = "SlowMoMuffle"
		sound.LowGain, sound.MidGain, sound.HighGain = 0, 0, 0
		sound.Parent = SoundService:FindFirstChild("World") or SoundService
	end
	began, lasts, slowest = os.clock(), math.max(seconds, 0.05), math.clamp(pace, 0.02, 0.95)
	if not running then
		running = true
		RunService:BindToRenderStep("SlowMo", Enum.RenderPriority.Camera.Value + 5, step)
	end
end

function SlowMo.stop()
	if running then
		running = false
		RunService:UnbindFromRenderStep("SlowMo")
		Effects.pace(1)
		show(0)
	end
end

return SlowMo
