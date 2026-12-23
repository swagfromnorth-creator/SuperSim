--!nonstrict
-- What a fight does to your own body, everywhere (test fight and city):
--   badly hurt (under 30% health): colours drain, the edges pulse with your
--     heart, and you hold your ribs while you stand still
--   after a fight: hands on your knees, a few deep breaths. Walking off, or
--     anything else you do, ends it.
-- Only show; the rules never read anything here.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MoveTracks = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("MoveTracks"))
local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local Sounds = require(ReplicatedStorage:WaitForChild("Sounds"))

local LOW = 0.3 -- share of your health
local FIGHT_LEAST = 4 -- seconds a fight has to last before you're out of breath
local QUIET = 2.5 -- seconds after the last blow
local player = Players.LocalPlayer
local Priority = Enum.AnimationPriority

---------------------------------------------------------------- the look
local color = Instance.new("ColorCorrectionEffect")
color.Name = "LowHealthColor"
color.Enabled = false
color.Parent = Lighting
local gui = Instance.new("ScreenGui")
gui.Name = "LowHealthEdges"
gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = true, false, -11, false
local edges = {}
for i, about in { { 0, 0, 0.26, 1, 0 }, { 0.74, 0, 0.26, 1, 180 }, { 0, 0, 1, 0.3, 90 }, { 0, 0.7, 1, 0.3, 270 } } do
	local edge = Instance.new("Frame")
	edge.Position, edge.Size = UDim2.fromScale(about[1], about[2]), UDim2.fromScale(about[3], about[4])
	edge.BackgroundColor3, edge.BorderSizePixel, edge.BackgroundTransparency = Color3.fromRGB(58, 6, 10), 0, 1
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = about[5]
	gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
	gradient.Parent = edge
	edge.Parent = gui
	edges[i] = edge
end
gui.Parent = player:WaitForChild("PlayerGui")

local function rumble(strength, seconds)
	if not Controls.onPad() or player:GetAttribute("NoRumble") then
		return
	end
	local effect = Instance.new("HapticEffect")
	effect.Type = Enum.HapticEffectType.Custom
	effect:SetWaveformKeys({
		FloatCurveKey.new(0, strength, Enum.KeyInterpolationMode.Constant),
		FloatCurveKey.new(seconds * 1000, 0, Enum.KeyInterpolationMode.Constant),
	})
	effect.Parent = workspace
	effect:Play()
	task.delay(seconds + 0.1, effect.Destroy, effect)
end

---------------------------------------------------------------- state
local level, pulse, wait = 0, 0, 0
local second = nil -- when the heart's second, softer beat is due
local stillFor = 0
local ribs = nil
local breath, due, giveUp = nil, nil, 0
local firstBlow, lastBlow = nil, nil

player:GetAttributeChangedSignal("LastBlow"):Connect(function() -- Server.InCombat
	local now = os.clock()
	if player:GetAttribute("LastBlow") then
		if not lastBlow or now - lastBlow > 8 then
			firstBlow = now
		end
		lastBlow = now
	end
end)
player:GetAttributeChangedSignal("WaveCleared"):Connect(function() -- FlowFight
	due, giveUp = os.clock() + 0.7, os.clock() + 2.2
end)

-- Anyone close by with their fists still up?
local function threatened(root)
	for _, model in CollectionService:GetTagged("Citizen") do
		local other = model:GetAttribute("Guard") and model.PrimaryPart
		if other and (other.Position - root.Position).Magnitude < 22 then
			return true
		end
	end
	return false
end

-- Is some other move playing on you?
local function busy(humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	for _, t in if animator then animator:GetPlayingAnimationTracks() else {} do
		if t ~= breath and t.Priority ~= Priority.Core and t.Priority.Value >= Priority.Action.Value and t.Speed ~= 0 then
			return true
		end
	end
	return false
end

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	local share = if root and humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else 1
	local low = root ~= nil and share > 0 and share < LOW and not player:GetAttribute("InMenu") and not player:GetAttribute("Creating")
	local depth = if low then 1 - share / LOW else 0

	-- heart
	level += ((if low then 0.5 + 0.5 * depth else 0) - level) * (1 - math.exp(-dt * 2.2))
	pulse *= math.exp(-dt * 5.5)
	wait -= dt
	if low and wait <= 0 then
		wait, second, pulse = 1.1 - 0.42 * depth, now + 0.31, 1
		Sounds.play("Heartbeat", gui, { volume = 0.6 + 0.4 * depth }) -- both beats are in the recording
		rumble(0.22 + 0.2 * depth, 0.06)
	elseif second and now >= second then
		second = nil
		if low then
			pulse = math.max(pulse, 0.6)
		end
	end
	local showing = level > 0.01
	if showing or color.Enabled then
		color.Enabled, gui.Enabled = showing, showing
		color.Saturation = -0.62 * level
		color.Contrast = 0.08 * level + 0.04 * pulse * level
		color.Brightness = -0.04 * level
		for _, edge in edges do
			edge.BackgroundTransparency = 1 - math.min(level * (0.5 + 0.4 * pulse), 1)
		end
	end

	if not root then
		ribs, breath, due = nil, nil, nil
		return
	end
	local still = humanoid.MoveDirection.Magnitude < 0.1 and root.AssemblyLinearVelocity.Magnitude < 2
		and humanoid.FloorMaterial ~= Enum.Material.Air and not character:GetAttribute("Flying") and humanoid.Health > 0 and not player:GetAttribute("InMenu")
	stillFor = if still then stillFor + dt else 0

	-- ribs
	local hurting = low and stillFor > 0.35
	if hurting and not (ribs and ribs.IsPlaying) then
		ribs = MoveTracks.get(humanoid, "InjuredIdle")
		if ribs then
			ribs.Priority, ribs.Looped = Priority.Movement, true -- over a stance, under every move
			ribs:Play(0.35)
		end
	elseif not hurting and ribs then
		ribs:Stop(0.2)
		ribs = nil
	end

	-- breath
	if lastBlow and now - lastBlow > QUIET then
		if lastBlow - firstBlow < FIGHT_LEAST or now - lastBlow > 9 then
			lastBlow = nil
		elseif not threatened(root) then
			lastBlow = nil
			due, giveUp = now, now + 1
		end
	end
	if breath then
		if not breath.IsPlaying then
			breath = nil
		elseif not still or busy(humanoid) then
			breath:Stop(0.2)
			breath = nil
		end
	elseif due and now >= due then
		if now > giveUp then
			due = nil
		elseif stillFor > 0.2 and not busy(humanoid) then
			due = nil
			breath = MoveTracks.get(humanoid, "CatchBreath")
			if breath then
				breath.Priority, breath.Looped = Priority.Action, false
				breath:Play(0.3)
			end
		end
	end
end)
