--!strict
-- Controller rumble for hits and grabs. It only listens to what the server
-- already says happened; nothing here affects the fight.
-- (Roblox has no adaptive-trigger control, so this is rumble only.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local combat = ReplicatedStorage:WaitForChild("Combat")
local Moves = require(combat:WaitForChild("Moves"))

-- { strength 0-1, seconds }
local FEEL = {
	landLight = { 0.35, 0.08 },
	landHeavy = { 0.6, 0.12 },
	finisher = { 0.9, 0.2 },
	hit = { 0.6, 0.14 },
	blocked = { 0.3, 0.07 },
	parried = { 0.5, 0.05 },
	guardBreak = { 0.8, 0.25 },
	dazed = { 0.7, 0.35 },
	knockdown = { 1, 0.4 },
	grab = { 0.85, 0.3 }, -- taken to the floor, either side of it
	release = { 0.3, 0.1 },
}
local QUIET = { GetUp = true, GetUpFast = true, Dodged = true, Smack = false }

local function rumble(name: string)
	if not Controls.onPad() or game:GetService("Players").LocalPlayer:GetAttribute("NoRumble") then
		return
	end
	local strength, seconds = FEEL[name][1], FEEL[name][2]
	local effect = Instance.new("HapticEffect")
	effect.Type = Enum.HapticEffectType.Custom
	local ms = seconds * 1000
	effect:SetWaveformKeys({
		FloatCurveKey.new(0, strength, Enum.KeyInterpolationMode.Constant),
		FloatCurveKey.new(ms, 0, Enum.KeyInterpolationMode.Constant),
	})
	effect.Parent = workspace
	effect:Play()
	task.delay(seconds + 0.1, function()
		effect:Destroy()
	end)
end

-- Your hit landed.
local landed = combat:WaitForChild("Landed") :: RemoteEvent
local hurt = combat:WaitForChild("Hurt") :: RemoteEvent
local pin = combat:WaitForChild("Pin") :: RemoteEvent

landed.OnClientEvent:Connect(function(name: any)
	local used = if type(name) == "string" then (Moves.all[name] :: any) else nil
	if used and used.quiet then
		return
	end
	local first = used and used.input and used.input[1]
	local heavy = type(first) == "string" and (string.find(first, "^Heavy") ~= nil or string.find(first, "^Kick") ~= nil)
	rumble(if used and used.finisher then "finisher" elseif heavy then "landHeavy" else "landLight")
end)

-- You were hit (the same words CombatControls gets).
local BY_MOVE = { Knockdown = "knockdown", Dazed = "dazed", GuardBreak = "guardBreak", BlockHit = "blocked", PerfectBlock = "parried" }
hurt.OnClientEvent:Connect(function(move: string)
	if not (QUIET :: any)[move] then
		rumble((BY_MOVE :: any)[move] or "hit")
	end
end)

-- Grabs: the start and end of a fight on the floor.
pin.OnClientEvent:Connect(function(what: string)
	if what == "Start" then
		rumble("grab")
	elseif what == "End" then
		rumble("release")
	end
end)
