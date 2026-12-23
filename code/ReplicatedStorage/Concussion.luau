--!strict
-- Your head rings: blurred, washed out, dark at the edges, swaying, and the
-- world sounds far away. Only on the player's own screen.
-- hit(strength): 0.2 a knock, 1 a proper slam into a wall. Fades by itself.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Concussion = {}

local FADE = { 1.1, 2.2 } -- seconds to clear: a knock, a proper slam
local player = Players.LocalPlayer
local level, fade = 0, 1
local running = false

local blur: BlurEffect, color: ColorCorrectionEffect, muffle: EqualizerSoundEffect, gui: ScreenGui
local edges: { Frame } = {}

local function build()
	blur = Instance.new("BlurEffect")
	blur.Name = "ConcussionBlur"
	blur.Size = 0
	blur.Parent = Lighting
	color = Instance.new("ColorCorrectionEffect")
	color.Name = "ConcussionColor"
	color.Parent = Lighting
	muffle = Instance.new("EqualizerSoundEffect")
	muffle.Name = "ConcussionMuffle"
	muffle.HighGain, muffle.MidGain, muffle.LowGain = 0, 0, 0
	muffle.Enabled = false
	muffle.Parent = SoundService:WaitForChild("World", 5) or SoundService
	gui = Instance.new("ScreenGui")
	gui.Name = "ConcussionEdges"
	gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = true, false, -10
	-- Dark from each side towards the middle.
	for i, about in { { 0, 0, 0.32, 1, 0 }, { 0.68, 0, 0.32, 1, 180 }, { 0, 0, 1, 0.36, 90 }, { 0, 0.64, 1, 0.36, 270 } } do
		local edge = Instance.new("Frame")
		edge.Position, edge.Size = UDim2.fromScale(about[1], about[2]), UDim2.fromScale(about[3], about[4])
		edge.BackgroundColor3, edge.BorderSizePixel = Color3.fromRGB(12, 6, 8), 0
		edge.BackgroundTransparency = 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = about[5]
		gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.65), NumberSequenceKeypoint.new(1, 1) })
		gradient.Parent = edge
		edge.Parent = gui
		edges[i] = edge
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function show(at: number, beat: number)
	blur.Size = 20 * at ^ 1.3 * (0.85 + 0.15 * beat)
	color.Saturation = -0.75 * math.min(at * 1.2, 1)
	color.Contrast = 0.12 * at
	color.Brightness = -0.05 * at + 0.35 * math.max(at - 0.88, 0)
	muffle.Enabled = at > 0.02
	muffle.HighGain, muffle.MidGain = -38 * math.min(at * 1.5, 1), -12 * at
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - math.min(at * (0.8 + 0.15 * beat), 1)
	end
end

local function step(dt: number)
	level = math.max(level - dt / fade, 0)
	local t = os.clock()
	local soft = level * level * (3 - 2 * level)
	show(soft, math.sin(t * 7))
	if level <= 0 then
		RunService:UnbindFromRenderStep("Concussion")
		running = false
		return
	end
	if not player:GetAttribute("NoShake") then
		-- Slow and drunk, not a rattle.
		local camera = workspace.CurrentCamera
		camera.CFrame *= CFrame.Angles(math.sin(t * 2.3) * 0.02 * soft, math.sin(t * 1.7 + 1) * 0.025 * soft, math.sin(t * 1.9) * 0.07 * soft)
	end
end

function Concussion.hit(strength: number)
	strength = math.clamp(strength, 0, 1)
	if not blur then
		build()
	end
	if strength <= level then
		return
	end
	level = strength
	fade = FADE[1] + (FADE[2] - FADE[1]) * strength
	if not running then
		running = true
		RunService:BindToRenderStep("Concussion", Enum.RenderPriority.Camera.Value + 5, step)
	end
end

-- For testing.
function Concussion.level(): number
	return level
end

return Concussion
