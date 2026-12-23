--!strict
-- Controller vibration with a shape: { { milliseconds, strength 0-1 }, ... }.
-- Does nothing without a pad, or with the player attribute NoRumble.
-- (Haptics, FlowFight and FightBody still have their own flat buzz: they move
-- here when the vibration step of the controller plan is built.)
local Controls = require(script.Parent:WaitForChild("Controls"))

local Rumble = {}

function Rumble.play(shape: { { number } })
	if not Controls.onPad() or game:GetService("Players").LocalPlayer:GetAttribute("NoRumble") then
		return
	end
	local keys = {}
	for _, point in shape do
		table.insert(keys, FloatCurveKey.new(point[1], point[2], Enum.KeyInterpolationMode.Linear))
	end
	local effect = Instance.new("HapticEffect")
	effect.Type = Enum.HapticEffectType.Custom
	effect:SetWaveformKeys(keys)
	effect.Parent = workspace
	effect:Play()
	task.delay(shape[#shape][1] / 1000 + 0.1, effect.Destroy, effect)
end

return Rumble
