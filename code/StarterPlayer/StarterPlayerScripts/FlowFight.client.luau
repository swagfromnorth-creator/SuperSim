--!nonstrict
-- FLOWFIGHT TEST (live in the published game too): the controls and feel of the new combat style.
--   J / D-pad up          start or end the test fight
--   Punch button          strike: leaps to whoever you push towards. Pressed once, just as
--                         the last one lands, it comes out faster and harder (clean)
--   G / Circle            grab; then Square + stick hits, R1 finishes, Circle throws
--                         (held: overhead). Their friends come to get them out
--   C / L1                kick that breaks a guard and leaves them open (not over and over)
--   R / R1                knockout, once you have enough hits in a row
--   Right mouse/Triangle  catch a swing; keep holding to slam them
--   Space / Cross         dodge the way you're pushing
-- While the test is on, the normal fight buttons are switched off. The rules
-- and enemies are in ServerScriptService.FlowFightServer, the numbers in
-- ReplicatedStorage.FlowFight.Config.

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")

local folder = ReplicatedStorage:WaitForChild("FlowFight")
local event = folder:WaitForChild("Event")
local C = require(folder:WaitForChild("Config"))
local combat = ReplicatedStorage:WaitForChild("Combat")
local MoveTracks = require(combat:WaitForChild("MoveTracks"))
local MovePlayer = require(combat:WaitForChild("MovePlayer"))
local Tags = require(combat:WaitForChild("Tags"))
local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local Art = require(ReplicatedStorage:WaitForChild("HudArt"))
local Effects = require(ReplicatedStorage:WaitForChild("Effects"))
local Concussion = require(ReplicatedStorage:WaitForChild("Concussion"))
local Walls = require(ReplicatedStorage:WaitForChild("Walls"))
local SlowMo = require(ReplicatedStorage:WaitForChild("SlowMo"))
local settings = UserSettings():GetService("UserGameSettings")

local player = Players.LocalPlayer
local FLAT = Vector3.new(1, 0, 1)
local WALK = "rbxassetid://180426354" -- Roblox's standard R6 walk
local Priority = Enum.AnimationPriority

local on = false
local enemies = {} -- [model] = { swingAt, walk, last }
local action = 0 -- goes up with every new thing you do; older ones stop
local busy = false -- mid-strike or catch: only the buffer listens
local pressedAt, holding = -math.huge, false
local chain, lastStrike = 0, 0
local wanted = nil -- what the last press was for: nil (strike), "Break" or "Knockout"
local presses, landedAt, cleanFor = 0, -math.huge, 0 -- for clean strikes
local lastIndex = 0
local caught, answered = nil, {} -- who you have hold of, and who is waiting their turn
local held = nil -- who you have grabbed
local kickRest, grabRest = 0, 0
local streakAt, spent = 0, 0 -- spent: hits in a row already used on a knockout
local going = nil -- who the current leap is for
local stunnedUntil, catchRest = 0, 0
local current = nil -- the clip you're playing
local shake, punch = 0, 0
local kick, kickSpeed = Vector3.zero, Vector3.zero -- the camera, knocked by hits
local roll, rollSpeed = 0, 0
local zoom, zoomGoal, zoomRate = 0, 0, 12 -- degrees in (field of view)
local lean, leanTo = Vector3.zero, nil -- the camera drifts towards who you're on
local streak = 0

local function parts()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	return character, humanoid, root
end

local function flat(v)
	v *= FLAT
	return if v.Magnitude > 0.01 then v.Unit else nil
end

---------------------------------------------------------------- clips
local REACTIONS = { "PairTurned", "PairOops", "FlowSlapped", "FlowCaught", "FlowElbowed", "BodySlammed", "FlowSwing", "Haymaker", "GetUp", "GetUpFront", "BlockHitMove", "Dazed", "Point", "Laugh",
	"HeavySwipe", "HeavySlam", "HeavyCombo", "HeavyCharge", "HeavyRam", "HeavyRoar", "HeavyShrug", "HeavyReel", "HeavyFall",
	"HeavyToss", "Held", "GrabBrokenTaken", "GrabThrowTaken", "GrabHurlTaken", "FlowBarge", "HelpUp", "HelpedUp" }
local MINE = { "PairTurn", "FlowSlapL", "FlowSlapR", "FlowDash", "PushKick", "FlowCatch", "FlowElbow", "BodySlam", "FlowHitB", "FightStance", "DodgeBack", "DodgeLeft", "DodgeRight",
	"Grab", "GrabHold", "GrabBroken", "GrabThrow", "GrabHurl", "HeavyTossed", "FlowHitC", "GetUp" }
for name in C.GRABS do
	if name ~= "BodySlam" then
		table.insert(REACTIONS, name .. "Taken")
		table.insert(MINE, name)
	end
end
for _, move in C.STRIKES do
	table.insert(REACTIONS, move.react)
	table.insert(MINE, move.clip)
end
for _, list in { C.KNOCKOUTS, C.WALL_KNOCKOUTS } do
	for _, move in list do
		table.insert(REACTIONS, move.react)
		table.insert(MINE, move.clip)
	end
end
local watched = {}
local crash -- further down

local function track(model, name)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local t = humanoid and MoveTracks.get(humanoid, name)
	if t and not watched[t] then
		watched[t] = true
		t.Priority = if name == "FightStance" or name == "HeavyStance" or name == "HeavyWorn" then Priority.Idle else Priority.Action3
		-- Moves that end on the floor stay there until GetUp.
		t:GetMarkerReachedSignal("Down"):Connect(function()
			t:AdjustSpeed(0)
		end)
		for _, marker in { "Land", "Slam" } do
			t:GetMarkerReachedSignal(marker):Connect(function()
				if model.Parent then
					MovePlayer.sound(model, "BodyFall")
					local torso = model:FindFirstChild("Torso")
					if torso and marker == "Land" then -- slams have their own (crash)
						Effects.body(torso.Position)
					elseif name:find("^Knocked") or name == "HeavyFall" or name == "HeavyTossed" then
						crash(model)
					end
				end
			end)
		end
	end
	return t
end

local function playMine(name, fade, speed)
	local character = player.Character
	local t = track(character, name)
	if not t then
		return nil
	end
	if current and current ~= t then
		current:Stop(fade)
	end
	current = t
	t:Play(fade, 1, speed or 1)
	return t
end

local function react(model, name, fade, speed)
	for _, other in REACTIONS do
		if other ~= name then
			local t = track(model, other)
			if t and t.IsPlaying then
				t:Stop(fade)
			end
		end
	end
	local t = track(model, name)
	if t then
		t:Play(fade, 1, speed or 1)
	end
	return t
end

-- Both people freeze for a blink as a hit lands, and the one who was hit
-- shudders. (Their root is the server's, so it's the joint that moves.)
local joints = setmetatable({}, { __mode = "k" })
local function hitstop(models, seconds, victim, strength)
	local saved = {}
	for _, model in models do
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		for _, t in if animator then animator:GetPlayingAnimationTracks() else {} do
			if t.Speed ~= 0 then
				saved[t] = t.Speed
				t:AdjustSpeed(0.02)
			end
		end
	end
	local root = victim and victim:FindFirstChild("HumanoidRootPart")
	local joint = root and root:FindFirstChild("RootJoint")
	if joint then
		joints[joint] = joints[joint] or joint.C0
	end
	local started = os.clock()
	local side = 1
	while os.clock() - started < seconds do
		if joint then
			side = -side
			local left = 1 - (os.clock() - started) / seconds
			joint.C0 = CFrame.new(side * 0.13 * (strength or 0.5) * left, 0, 0) * joints[joint]
		end
		RunService.Heartbeat:Wait()
	end
	if joint then
		joint.C0 = joints[joint]
	end
	for t, speed in saved do
		if t.IsPlaying and math.abs(t.Speed - 0.02) < 1e-3 then
			t:AdjustSpeed(speed)
		end
	end
end

-- Reads a curve of { time, value } points.
local function along(points, t)
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if t <= b[1] then
			return a[2] + (b[2] - a[2]) * math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
		end
	end
	return points[#points][2]
end

-- After the freeze, the follow-through drags before it runs free.
local function settle(t, me)
	task.spawn(function()
		local started = os.clock()
		while t.IsPlaying and me == action and current == t do
			local x = math.min((os.clock() - started) / 0.22, 1)
			t:AdjustSpeed(0.4 + 0.6 * x)
			if x >= 1 then
				return
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

---------------------------------------------------------------- impact

local function rumble(strength, seconds)
	if not Controls.onPad() or player:GetAttribute("NoRumble") then
		return
	end
	local effect = Instance.new("HapticEffect")
	effect.Type = Enum.HapticEffectType.Custom
	effect:SetWaveformKeys({
		FloatCurveKey.new(0, math.min(strength, 1), Enum.KeyInterpolationMode.Constant),
		FloatCurveKey.new(seconds * 1000, 0, Enum.KeyInterpolationMode.Constant),
	})
	effect.Parent = workspace
	effect:Play()
	task.delay(seconds + 0.1, effect.Destroy, effect)
end

-- way: which way the blow goes; the camera is knocked along with it.
local function impact(model, part, strength, way, pitch, tilt)
	local at = model:FindFirstChild(part)
	if at then
		-- Blood only from blows to the head or heavy ones; not from a caught arm.
		Effects.hit(at.Position - (way or Vector3.zero) * 0.5, way or Vector3.yAxis, strength, part ~= "Right Arm" and way ~= nil)
	end
	MovePlayer.sound(model, if part == "Torso" then "GutHit" else "Smack", pitch, 0.8 + 0.5 * strength)
	if way then
		MovePlayer.grunt(model, strength * 2)
	end
	if strength > 0.7 then -- something under the slap
		MovePlayer.sound(model, "HeavyHit", 1, 0.7)
	end
	shake = math.max(shake, strength * 0.6)
	punch = math.max(punch, strength)
	kickSpeed += (way or Vector3.zero) * strength * 22
	rollSpeed += (tilt or 0) * strength * 0.9
	rumble(0.35 + 0.6 * strength, 0.07 + 0.12 * strength)
end

crash = function(model)
	local at = model:FindFirstChild("Torso")
	if at then
		Effects.body(at.Position, true)
	end
	MovePlayer.sound(model, "Crush")
	kickSpeed += Vector3.new(0, -26, 0) -- the camera drops with them
end

---------------------------------------------------------------- the test's own text
-- Plain working labels, not the real HUD.
local gui = Art.make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "FlowFightTest", ResetOnSpawn = false, Enabled = false })
local help = Art.worldText(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(900, 22) },
	{ FontFace = require(ReplicatedStorage:WaitForChild("MaskUI")).BOLD, TextSize = 20, Text = "" })
-- Hits in a row, on the right (ReplicatedStorage.ComboCounter).
local counter = require(ReplicatedStorage:WaitForChild("ComboCounter")).new(gui, C.KNOCKOUT_AT)

local helpSince = 0
local function knockoutReady()
	return streak - spent >= C.KNOCKOUT_AT
end
local function setStreak(n, clean)
	streak = n
	streakAt = os.clock()
	if n == 0 then
		spent = 0
	end
	counter.set(n, n - spent, clean)
end

-- The warning over someone about to hit you.
-- The mark slams in and shakes, spikes burst out of it, and a ring closes on it:
-- when the ring meets the mark, the swing lands.
local TweenService = game:GetService("TweenService")
local function warnOver(model, state, lands)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	if state.warning then
		state.warning:Destroy()
	end
	-- Red: can't be caught, only dodged.
	local red = model:GetAttribute("FlowKind") == "Heavy"
	local color = if red then Color3.fromRGB(255, 52, 38) else Color3.fromRGB(255, 208, 56)
	local pale = color:Lerp(Color3.new(1, 1, 1), 0.65)
	local function tween(item, time, goal, style, way)
		TweenService:Create(item, TweenInfo.new(time, style or Enum.EasingStyle.Quad, way or Enum.EasingDirection.Out), goal):Play()
	end
	local board = Instance.new("BillboardGui")
	board.Name = "FlowWarning"
	board.Size = UDim2.fromOffset(150, 150)
	board.StudsOffsetWorldSpace = Vector3.new(0, if red then 2.9 else 2.4, 0)
	board.AlwaysOnTop = true
	board.Adornee = head
	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.fromScale(1, 1)
	mark.BackgroundTransparency = 1
	mark.FontFace = require(ReplicatedStorage.MaskUI).HEAVY
	mark.Text = "!"
	mark.AnchorPoint, mark.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	mark.TextSize = if red then 66 else 56
	mark.TextColor3 = Color3.new(1, 1, 1)
	mark.ZIndex = 3
	local edge = Instance.new("UIStroke")
	edge.Thickness, edge.Color = 4, Color3.fromRGB(20, 12, 8)
	edge.Parent = mark
	local fill = Instance.new("UIGradient")
	fill.Color, fill.Rotation = ColorSequence.new(pale, color), 90
	fill.Parent = mark
	local size = Instance.new("UIScale")
	size.Scale = 2.6
	size.Parent = mark
	mark.Parent = board
	tween(size, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)

	-- the spikes
	local spikes = if red then 10 else 7
	for i = 1, spikes do
		local turn = i / spikes * 360 + math.random(-10, 10)
		local a = math.rad(turn)
		local out = Vector2.new(math.sin(a), -math.cos(a))
		local spike = Instance.new("Frame")
		spike.AnchorPoint = Vector2.new(0.5, 0.5)
		spike.BorderSizePixel, spike.BackgroundColor3, spike.Rotation = 0, pale, turn
		spike.Size = UDim2.fromOffset(5, 26)
		spike.Position = UDim2.new(0.5, out.X * 24, 0.5, out.Y * 24)
		spike.Parent = board
		tween(spike, 0.26, { Position = UDim2.new(0.5, out.X * 62, 0.5, out.Y * 62), Size = UDim2.fromOffset(1, 8), BackgroundTransparency = 0.6 })
		task.delay(0.26, spike.Destroy, spike)
	end

	-- the ring
	local ring = Instance.new("Frame")
	ring.AnchorPoint, ring.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Size = UDim2.fromOffset(140, 140)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = ring
	local line = Instance.new("UIStroke")
	line.Thickness, line.Color, line.Transparency = 2, color, 0.7
	line.Parent = ring
	ring.Parent = board
	tween(ring, lands, { Size = UDim2.fromOffset(52, 52) }, Enum.EasingStyle.Linear)
	tween(line, lands * 0.7, { Transparency = 0, Thickness = 5 })

	board.Parent = gui
	state.warning = board
	task.spawn(function()
		local started = os.clock()
		while board.Parent and os.clock() - started < lands do
			-- trembles harder the closer it gets
			local x = (os.clock() - started) / lands
			local far = 1 + 4 * x * x
			mark.Position = UDim2.new(0.5, math.random(-10, 10) / 10 * far, 0.5, math.random(-10, 10) / 10 * far)
			mark.Rotation = math.random(-10, 10) / 10 * (2 + 5 * x)
			RunService.RenderStepped:Wait()
		end
		if board.Parent then
			tween(size, 0.12, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			tween(line, 0.12, { Transparency = 1 })
			task.wait(0.13)
			board:Destroy()
			if state.warning == board then
				state.warning = nil
			end
		end
	end)
end

local function endSwing(state)
	state.swingAt = nil
	if state.warning then
		state.warning:Destroy()
		state.warning = nil
	end
end

---------------------------------------------------------------- picking someone
local ray = RaycastParams.new()
ray.RespectCanCollide = true
ray.FilterType = Enum.RaycastFilterType.Exclude

local function up(model)
	local state = model:GetAttribute("FlowState")
	return model.Parent and state ~= "down" and state ~= "out" and state ~= "caught"
end

-- Whoever you're pushing towards; with the stick at rest, whoever is closest
-- and in front.
local function pick(root, humanoid)
	local push = flat(humanoid.MoveDirection)
	local way = push or flat(root.CFrame.LookVector)
	local best, bestScore
	for model in enemies do
		local other = model.PrimaryPart
		if other and up(model) then
			local offset = (other.Position - root.Position) * FLAT
			local away = offset.Magnitude
			if away < C.REACH and away > 0.05 then
				local ahead = offset.Unit:Dot(way)
				if (not push or ahead > 0.35 or away < 4 and ahead > -0.2) and not workspace:Raycast(root.Position, offset, ray) then
					local score = away * (if push then 0.35 else 1) - ahead * (if push then 12 else 3)
					if not best or score < bestScore then
						best, bestScore = model, score
					end
				end
			end
		end
	end
	return best
end

---------------------------------------------------------------- moving during a move
local function hold(humanoid, root)
	humanoid.AutoRotate = false
	root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
end

-- Carries you to a spot (which can move) over some time, facing the way given.
-- False if something else took over first.
local function carry(me, root, humanoid, time, where, curve, each)
	local from, started = root.Position, os.clock()
	while true do
		local x = math.clamp((os.clock() - started) / time, 0, 1)
		local goal, look = where()
		local at = from:Lerp(goal, curve(x))
		at = Vector3.new(at.X, root.Position.Y, at.Z)
		hold(humanoid, root)
		root.CFrame = CFrame.lookAt(at, at + look)
		if each then
			each(x * time)
		end
		if x >= 1 then
			return true
		end
		RunService.Heartbeat:Wait()
		if me ~= action or not root.Parent then
			return false
		end
	end
end

-- Plays clips along a curve of { real seconds, place in the clip }, so a move
-- can strain, hang and drop. False if something else took over. enough: says
-- when to cut it short.
local function drive(me, root, humanoid, tracks, points, enough)
	local started, total = os.clock(), points[#points][1]
	local going = true
	while true do
		local t = math.min(os.clock() - started, total)
		for _, clip in tracks do
			if clip.IsPlaying then
				clip:AdjustSpeed(0)
				clip.TimePosition = along(points, t)
			end
		end
		if t >= total or enough and enough() then
			break
		end
		hold(humanoid, root)
		RunService.Heartbeat:Wait()
		if me ~= action or not root.Parent then
			going = false
			break
		end
	end
	for _, clip in tracks do
		if clip.IsPlaying then
			clip:AdjustSpeed(1)
		end
	end
	return going
end

-- Stays put for a while.
local function keep(me, root, humanoid, seconds)
	local started = os.clock()
	while os.clock() - started < seconds do
		hold(humanoid, root)
		RunService.Heartbeat:Wait()
		if me ~= action or not root.Parent then
			return false
		end
	end
	return true
end

-- Holds your feet for the length of a move: "Rooted" (a strike) or "Committed"
-- (a counter: nothing else works either). The next move, or release, ends it.
local letGo = nil
local function commit(character, tag)
	if letGo then
		letGo()
		letGo = nil
	end
	if tag and character then
		letGo = Tags.add(character, tag, 5)
	end
end

local function release(humanoid)
	commit(nil, nil)
	busy = false
	going = nil
	leanTo, zoomGoal = nil, 0
	if humanoid then
		humanoid.AutoRotate = true
	end
end

---------------------------------------------------------------- strikes
-- Quick, solid, big, and round again; never the same one twice in a row.
local function choose(size)
	local list = {}
	for i, move in C.STRIKES do
		if move.size == size and i ~= lastIndex then
			table.insert(list, i)
		end
	end
	return list[math.random(#list)]
end

local strike
local letGoOf -- further down

---------------------------------------------------------------- the last one, walls, close dodges
local feel = { sharpUntil = 0, lastWall = 0 }

-- Is this the only one left standing?
function feel.alone(target)
	for model in enemies do
		if model ~= target and model:GetAttribute("FlowState") ~= "out" and (model:GetAttribute("FlowHealth") or 0) > 0 then
			return false
		end
	end
	return true
end
function feel.lastBlow(target, damage)
	return (target:GetAttribute("FlowHealth") or 100) <= damage and feel.alone(target)
end

-- Slows these people's clips to `speed` for a while, easing back to normal.
function feel.slow(models, speed, seconds, going)
	local saved = {}
	for _, model in models do
		local humanoid = model.Parent and model:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		for _, t in if animator then animator:GetPlayingAnimationTracks() else {} do
			if t.Speed > 0.03 then
				saved[t] = t.Speed
			end
		end
	end
	local started = os.clock()
	local fine = true
	while fine do
		local x = math.min((os.clock() - started) / seconds, 1)
		local share = SlowMo.curve(x, speed)
		for t, was in saved do
			if t.IsPlaying and t.Speed > 0.001 then -- (0: lying on the floor already)
				t:AdjustSpeed(was * share)
			end
		end
		if x >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
		fine = not going or going()
	end
	for t, was in saved do
		if t.IsPlaying and t.Speed > 0.001 then
			t:AdjustSpeed(was)
		end
	end
	return fine
end

-- The finishing hit has landed. Some of the time (the server picks for the last
-- one standing, knockouts pick for themselves) time drags and the camera leans in.
function feel.finale(me, target, character, humanoid, root, slow)
	if not slow then
		if not player:GetAttribute("SlowLast") then
			feel.plain = (feel.plain or 0) + 1
			return me == action and root.Parent ~= nil
		end
		slow = C.LAST
	end
	leanTo, zoomGoal, zoomRate = target.PrimaryPart, 16, 11
	SlowMo.begin(slow.speed, slow.time)
	MovePlayer.sound(target, "HeavyHit", 0.55, 0.9)
	rumble(0.7, 0.25)
	feel.finales = (feel.finales or 0) + 1
	local fine = feel.slow({ character, target }, slow.speed, slow.time, function()
		if me ~= action or not root.Parent then
			return false
		end
		hold(humanoid, root)
		return true
	end)
	if not fine then
		SlowMo.stop()
	end
	zoomGoal, zoomRate = 0, 5
	return fine
end

-- A wall close behind (or beside) them that both of you fit in front of.
function feel.wallNear(target, root, apart)
	local from = target.PrimaryPart.Position
	local toward = flat(from - root.Position) or root.CFrame.LookVector
	local best, least
	for i = -3, 3 do
		local hit = workspace:Raycast(from, CFrame.Angles(0, math.rad(i * 30), 0):VectorToWorldSpace(toward) * C.WALL_NEAR, ray)
		if hit and hit.Instance.Anchored and math.abs(hit.Normal.Y) < 0.15 then
			local normal = flat(hit.Normal)
			local across = normal:Cross(Vector3.yAxis)
			local fits = true
			for _, o in { { 1.3, 0 }, { -1.3, 0 }, { 0, 1.6 }, { 0, -1.8 } } do -- wide and tall enough
				local flush = workspace:Raycast(hit.Position + across * o[1] + Vector3.yAxis * o[2] + normal, -normal * 1.5, ray)
				fits = fits and flush ~= nil and flush.Normal:Dot(normal) > 0.95
			end
			local base = Vector3.new(hit.Position.X, from.Y, hit.Position.Z)
			local mine = base + normal * (C.WALL_STAND + apart)
			fits = fits and not workspace:Raycast(base + normal * 0.3, normal * (C.WALL_STAND + apart + 0.8), ray)
				and workspace:Raycast(mine, Vector3.new(0, -5, 0), ray) ~= nil
			local spot = base + normal * C.WALL_STAND
			local score = ((spot - from) * FLAT).Magnitude + math.abs(i) * 0.7
			if fits and (not best or score < least) then
				best, least = { part = hit.Instance, normal = normal, spot = spot, mine = mine }, score
			end
		end
	end
	return best
end

-- Which knockout: with a wall there, one that uses it.
function feel.wallMove(target, root)
	local wall = feel.wallNear(target, root, 3.1)
	if not wall then
		return nil
	end
	local list = {}
	for i, move in C.WALL_KNOCKOUTS do
		local weak = Walls.breaks(wall.part, C.WALL_THROUGH.force)
		-- (A head against glass would go through it.)
		if i ~= feel.lastWall and (if move.through then weak else wall.part.Material ~= Enum.Material.Glass) or feel.forceWall == i then
			table.insert(list, i)
		end
	end
	if #list == 0 then
		list = { if wall.part.Material == Enum.Material.Glass then 3 else 1 }
	end
	feel.lastWall = feel.forceWall or list[math.random(#list)]
	return C.WALL_KNOCKOUTS[feel.lastWall], wall
end

-- Shoves them back to the wall and goes with them.
function feel.toWall(me, target, move, wall, humanoid, root)
	local other = target.PrimaryPart
	local from, stand = other.Position, CFrame.lookAt(wall.spot, wall.spot + wall.normal)
	local far = ((wall.spot - from) * FLAT).Magnitude
	local time = math.clamp(far * 0.045, 0.08, 0.28)
	event:FireServer("ToWall", target, stand, time)
	if far > 1 then
		react(target, "FlowHitGut", 0.04)
		impact(target, "Torso", 0.35, -wall.normal)
	end
	local turn = other.CFrame.Rotation
	return carry(me, root, humanoid, time, function()
		return wall.spot + wall.normal * move.apart, -wall.normal
	end, function(x) return x * (2 - x) end, function(t)
		local x = math.min(t / time, 1)
		other.CFrame = turn:Lerp(stand.Rotation, x) + from:Lerp(wall.spot, x * (2 - x))
	end)
end

-- They hit the wall: cracks where they touch it.
function feel.intoWall(target, part, wall, size)
	local at = target:FindFirstChild(part)
	local hit = at and workspace:Raycast(at.Position + wall.normal * 0.5, -wall.normal * 5, ray)
	if hit then
		Effects.bump(hit.Position, hit.Normal, hit.Instance, size)
	end
end

-- Someone whose blow is about to land: seconds left, or nil.
function feel.closeCall(root)
	local soonest
	for model, state in enemies do
		local other = model.PrimaryPart
		if state.swingAt and other and (other.Position - root.Position).Magnitude < C.CLOSE.reach then
			for _, lands in { state.lands, state.lands + (state.again or 0) } do
				local left = state.swingAt + lands - os.clock()
				if left < C.CLOSE.window and left > -C.GRACE * 0.7 and (not soonest or left < soonest) then
					soonest = left
				end
			end
		end
	end
	return soonest
end
function feel.closeDodge(character)
	feel.sharpUntil = os.clock() + C.CLOSE.lasts
	feel.closes = (feel.closes or 0) + 1
	zoomGoal, zoomRate = 9, 14
	MovePlayer.sound(character, "Swing", 0.5, 1.6)
	rumble(0.4, 0.1)
	local slowed = {}
	for model in enemies do
		table.insert(slowed, model)
	end
	task.spawn(function()
		feel.slow(slowed, C.CLOSE.speed, C.CLOSE.slow)
		zoomGoal, zoomRate = 0, 8
	end)
end

---------------------------------------------------------------- grabbing
-- See C.GRAB for how it plays. They stand still in your hands (the server holds
-- them) until you've finished, thrown them, been hit, or waited too long.
local forceWay = nil -- for testing: "forward", "back", "left", "right", "neutral"
local function stickWay(humanoid, toward)
	if forceWay then
		return forceWay
	end
	local move = flat(humanoid.MoveDirection)
	if not move then
		return "neutral"
	end
	local ahead, side = move:Dot(toward), move:Dot(toward:Cross(Vector3.yAxis))
	if math.abs(ahead) >= math.abs(side) then
		return if ahead > 0 then "forward" else "back"
	end
	return if side > 0 then "right" else "left"
end

-- Which way a throw goes: where you push (or ahead), bent towards anyone there.
local function throwWay(root, humanoid, target)
	local way = flat(humanoid.MoveDirection) or flat(root.CFrame.LookVector) or -Vector3.zAxis
	local best, bestScore = way, 0.8
	for model in enemies do
		local other = model.PrimaryPart
		if model ~= target and other and up(model) then
			local offset = (other.Position - root.Position) * FLAT
			if offset.Magnitude > 1 and offset.Magnitude < C.THROWS.aim and offset.Unit:Dot(way) > bestScore then
				best, bestScore = offset.Unit, offset.Unit:Dot(way)
			end
		end
	end
	return best
end

local function circleDown()
	return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonB) or UserInputService:IsKeyDown(Enum.KeyCode.G)
end

-- Done with them: free again, or straight into whatever was pressed.
local function afterGrab(me, humanoid, seconds)
	local _, _, root = parts()
	if not root or not keep(me, root, humanoid, seconds) then
		return
	end
	local last = current
	release(humanoid)
	chain, lastStrike = 0, os.clock()
	if os.clock() - pressedAt < C.BUFFER then
		strike(wanted)
	else
		while me == action and last and last.IsPlaying do
			if humanoid.MoveDirection.Magnitude > 0.1 then
				last:Stop(0.2)
				break
			end
			RunService.Heartbeat:Wait()
		end
	end
end

local function throwHeld(me, target, character, humanoid, root, big)
	local other = target.PrimaryPart
	local pressed = os.clock()
	while big == nil and os.clock() - pressed < C.GRAB.charge do -- still down: overhead
		hold(humanoid, root)
		if not circleDown() then
			big = false
		end
		RunService.Heartbeat:Wait()
		if me ~= action then
			return
		end
	end
	big = (big == nil or big) and target:GetAttribute("FlowKind") ~= "Heavy"
	local name = if big then "GrabHurl" else "GrabThrow"
	local throw = C.THROWS[name]
	local mine, theirs = playMine(name, 0.06, 0), react(target, name .. "Taken", 0.06, 0)
	event:FireServer("GrabSafe", target, throw.time + 0.2)
	local from = flat(root.CFrame.LookVector) or -Vector3.zAxis
	local way = throwWay(root, humanoid, target)
	local function angle(v)
		return math.atan2(-v.X, -v.Z)
	end
	local a = angle(from)
	local turn = (angle(way) - a + math.pi) % (2 * math.pi) - math.pi
	local apart, height = ((other.Position - root.Position) * FLAT).Magnitude, other.Position.Y
	local started = os.clock()
	if big then
		zoomGoal, zoomRate = 5, 6
	end
	while true do
		local x = math.min((os.clock() - started) / throw.time, 1)
		-- round to face it first, then let go
		local dir = CFrame.Angles(0, a + turn * math.min(x / 0.7, 1) ^ 2, 0).LookVector
		hold(humanoid, root)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
		local spot = root.Position + dir * (apart + (C.GRAB_APART - apart) * x)
		spot = Vector3.new(spot.X, height, spot.Z)
		other.CFrame = CFrame.lookAt(spot, spot - dir)
		for _, clip in { mine, theirs } do
			clip.TimePosition = throw.hit * (if big then x else along({ { 0, 0 }, { 0.55, 0.62 }, { 1, 1 } }, x))
		end
		if x >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
		if me ~= action or held ~= target then
			return
		end
	end
	held = nil
	event:FireServer("Throw", target, way, name)
	if mine then
		mine:AdjustSpeed(1)
	end
	if theirs then
		theirs:AdjustSpeed(1)
	end
	MovePlayer.sound(character, "Swing", if big then 0.75 else 0.85)
	MovePlayer.grunt(target, 1)
	kickSpeed += way * (if big then 26 else 16)
	shake = math.max(shake, if big then 0.6 else 0.35)
	rumble(if big then 0.9 else 0.6, 0.14)
	zoomGoal, zoomRate = 0, 10
	leanTo = nil
	setStreak(streak + 1)
	afterGrab(me, humanoid, throw.after)
end

-- One hit on someone you hold. False if something else took over.
local function grabHit(me, target, name, character, humanoid, root)
	local move = C.GRABS[name]
	local theirName = if move.slam then "BodySlammed" else name .. "Taken"
	local mine, theirs = playMine(name, 0.05, 0), react(target, theirName, 0.05, 0)
	if not move.keep then
		event:FireServer("GrabSafe", target, move.time + 0.25)
		zoomGoal, zoomRate = 6, 7
	end
	MovePlayer.sound(character, "Swing", if move.keep then 1 else 0.85)
	local points = if move.slam then C.SLAM.curve
		elseif move.keep then { { 0, 0 }, { move.time * 0.6, move.hit * 0.55 }, { move.time, move.hit } }
		else { { 0, 0 }, { move.time * 0.7, move.hit * 0.72 }, { move.time, move.hit } }
	if not drive(me, root, humanoid, { mine, theirs }, points) or held ~= target then
		return false
	end
	if move.keep then
		event:FireServer("GrabHit", target, name)
	else
		held = nil
		event:FireServer("GrabEnd", target, name)
		zoomGoal, zoomRate = 0, 12
	end
	if move.kick then
		MovePlayer.sound(target, "KickHit")
	end
	if move.splash then
		crash(target)
	elseif not move.keep then
		MovePlayer.sound(target, "BoneCrack")
	end
	impact(target, move.part, move.strength, if move.splash then nil else root.CFrame.LookVector, if move.keep then 1 else 0.8, move.roll)
	setStreak(streak + 1)
	hitstop({ character, target }, 0.04 + 0.09 * move.strength, target, move.strength)
	return me == action
end

local function grab(target, character, humanoid, root)
	pressedAt, presses, landedAt, wanted = -math.huge, 0, -math.huge, nil
	busy, going = true, nil
	action += 1
	local me = action
	commit(character, "Rooted")
	local other = target and target.PrimaryPart
	if other and ((other.Position - root.Position) * FLAT).Magnitude > C.GRAB.reach then
		target, other = nil, nil
	end
	MovePlayer.sound(character, "Swing", 0.9)
	if not other then
		-- Hands full of nothing.
		local clip = playMine("Grab", 0.05)
		local start, way = root.Position, flat(humanoid.MoveDirection) or flat(root.CFrame.LookVector) or -Vector3.zAxis
		local wall = workspace:Raycast(start, way * 4, ray)
		local far = if wall then math.max(wall.Distance - 1.3, 0) else 2.6
		grabRest = os.clock() + 0.7
		if carry(me, root, humanoid, 0.24, function() return start + way * far, way end, function(x) return x * (2 - x) end)
			and keep(me, root, humanoid, C.GRAB.miss) then
			release(humanoid)
			if clip then
				clip:Stop(0.2)
			end
		end
		return
	end
	leanTo = other
	local heavy = target:GetAttribute("FlowKind") == "Heavy"
	local shrugs = heavy and target:GetAttribute("FlowGuarded") == true and (target:GetAttribute("FlowGrabs") or 0) + 1 < C.GRAB.heavy
	local toward = flat(other.Position - root.Position) or root.CFrame.LookVector
	local behind = not heavy and other.CFrame.LookVector:Dot(toward) > 0.5
	local apart = if behind then C.GRABS.GrabSuplex.behind else C.GRAB_APART + (if heavy then 0.35 else 0)
	if not shrugs then
		held = target
		if enemies[target] then
			endSwing(enemies[target])
		end
	end
	event:FireServer("Grab", target, behind)
	local time = math.clamp(0.15 + math.max(((other.Position - root.Position) * FLAT).Magnitude - apart, 0) * 0.016, 0.16, 0.3)
	local clip = playMine(if behind then "GrabSuplex" else "Grab", 0.05, 0)
	local at = if behind then 0.17 else 0.22
	if not carry(me, root, humanoid, time, function()
		local way = flat(other.Position - root.Position) or toward
		return other.Position - way * apart, way
	end, function(x) return x * (2 - x) end, function(t)
		if clip then
			clip.TimePosition = at * t / time
		end
	end) then
		return
	end
	MovePlayer.sound(target, "Grab")
	rumble(0.35, 0.07)
	kickSpeed += toward * 6

	if shrugs then
		-- He just throws your hands off. Again, and again, and he's yours.
		react(target, "HeavyShrug", 0.05)
		MovePlayer.sound(target, "BlockHit")
		shake = math.max(shake, 0.3)
		local broken = playMine("GrabBroken", 0.05)
		if broken then
			broken.TimePosition = 0.2
		end
		local start, back = root.Position, -toward
		local wall = workspace:Raycast(start, back * (C.GRAB.heavyPush + 1.3), ray)
		local far = if wall then math.max(wall.Distance - 1.3, 0) else C.GRAB.heavyPush
		if carry(me, root, humanoid, 0.4, function() return start + back * far, toward end, function(x) return 1 - (1 - x) ^ 3 end) then
			afterGrab(me, humanoid, 0.05)
		end
		return
	end

	if behind then
		local move = C.GRABS.GrabSuplex
		event:FireServer("GrabSafe", target, move.time + 0.3)
		local theirs = react(target, "GrabSuplexTaken", 0.05, 0)
		zoomGoal, zoomRate = 6, 7
		if not drive(me, root, humanoid, { clip, theirs }, { { 0, 0.17 }, { 0.42, 0.6 }, { 0.56, 0.72 }, { move.time, move.hit } }) or held ~= target then
			return
		end
		held = nil
		zoomGoal, zoomRate = 0, 12
		event:FireServer("GrabEnd", target, "GrabSuplex")
		crash(target)
		impact(target, move.part, move.strength, nil, 0.75, 0)
		setStreak(streak + 1)
		local last = feel.lastBlow(target, move.damage)
		hitstop({ character, target }, 0.16, target, 1)
		if me == action and (not last or feel.finale(me, target, character, humanoid, root)) then
			afterGrab(me, humanoid, move.after)
		end
		return
	end

	react(target, "Held", 0.1)
	playMine("GrabHold", 0.12)
	local hits, lets, resting = 0, os.clock() + C.GRAB.hold, 0
	local holdingClip = true
	while true do
		hold(humanoid, root)
		RunService.Heartbeat:Wait()
		if me ~= action or not root.Parent or held ~= target or not target.Parent then
			return
		end
		local now = os.clock()
		if now >= resting and now - pressedAt < C.BUFFER then
			local kind = wanted
			pressedAt, wanted = -math.huge, nil
			toward = flat(other.Position - root.Position) or toward
			local way = stickWay(humanoid, toward)
			if kind == "Grab" then
				throwHeld(me, target, character, humanoid, root)
				return
			end
			local name = if kind == "Break" or way == "forward" then "GrabKnee" elseif way == "left" or way == "right" then "GrabHook" else "GrabGut"
			if kind == "Knockout" or way == "back" or hits >= C.GRAB.hits or (target:GetAttribute("FlowHealth") or 100) <= C.GRABS[name].damage then
				name = if way == "back" then (if kind == "Knockout" then "BodySlam" else "GrabElbow")
					elseif way == "forward" then "GrabButt"
					elseif way ~= "neutral" then "GrabHip"
					else ({ "GrabButt", "GrabElbow", "GrabHip" })[math.random(3)]
			end
			local move = C.GRABS[name]
			local last = not move.keep and feel.lastBlow(target, move.damage)
			if not grabHit(me, target, name, character, humanoid, root) or last and not feel.finale(me, target, character, humanoid, root) then
				return
			end
			if not move.keep then
				afterGrab(me, humanoid, move.after)
				return
			end
			hits += 1
			lets = math.max(lets, os.clock() + C.GRAB.longer + 0.6)
			resting = os.clock() + move.rest
			holdingClip = false
		elseif not holdingClip and current and not current.IsPlaying then
			holdingClip = true
			react(target, "Held", 0.1)
			playMine("GrabHold", 0.1)
		elseif now > lets then
			-- Too slow: they get their arms inside yours.
			held = nil
			event:FireServer("GrabLoose", target)
			react(target, "GrabBrokenTaken", 0.06)
			playMine("GrabBroken", 0.06)
			MovePlayer.sound(target, "BlockHit")
			shake = math.max(shake, 0.3)
			grabRest = now + 0.8
			afterGrab(me, humanoid, 0.6)
			return
		end
	end
end

---------------------------------------------------------------- knockouts
-- Several blows on one person, both clips running together, while the rest back
-- off and watch. Nothing interrupts it.
local lastKnockout, forceKnockout = 0, nil -- forceKnockout: for testing
local function knockout(target, character, humanoid, root)
	local index
	repeat
		index = math.random(#C.KNOCKOUTS)
	until index ~= lastKnockout or #C.KNOCKOUTS == 1
	index = forceKnockout or index
	local move, wall = nil, nil
	if not forceKnockout then
		move, wall = feel.wallMove(target, root)
	end
	if not move then
		lastKnockout, move = index, C.KNOCKOUTS[index]
	end
	local other = target.PrimaryPart
	pressedAt, presses, landedAt, wanted = -math.huge, 0, -math.huge, nil
	busy, going = true, nil
	action += 1
	local me = action
	commit(character, "Committed")
	spent = streak
	event:FireServer("Knockout", target, flat(-workspace.CurrentCamera.CFrame.LookVector)) -- so nobody blocks the view
	for model, state in enemies do -- nobody else gets to finish their swing
		if state.swingAt and model ~= target then
			for _, name in { "FlowSwing", "Haymaker", "HeavySwipe", "HeavySlam", "HeavyCombo", "HeavyCharge" } do
				local t = track(model, name)
				if t and t.IsPlaying then
					t:Stop(0.25)
				end
			end
		end
		endSwing(state)
	end
	leanTo = other
	zoomGoal, zoomRate = 9, 8

	local apart = move.apart + (if target:GetAttribute("FlowKind") == "Heavy" then 0.4 else 0)
	local far = math.max(((other.Position - root.Position) * FLAT).Magnitude - apart, 0)
	playMine("FlowDash", 0.05)
	if not carry(me, root, humanoid, math.clamp(0.08 + far * 0.016, 0.1, 0.36), function()
		local toward = flat(other.Position - root.Position) or root.CFrame.LookVector
		return other.Position - toward * apart, toward
	end, function(x) return x * (2 - x) end) then
		return
	end
	if wall and not feel.toWall(me, target, move, wall, humanoid, root) then
		return
	end

	local mine = playMine(move.clip, 0.06, 0)
	local theirs = react(target, move.react, 0.06, 0)
	local from = 0
	for i, hit in move.hits do
		local at, part, strength, tilt, more = table.unpack(hit)
		local big = i == #move.hits
		MovePlayer.sound(character, "Swing", if big then 0.85 else 1)
		local points = { { 0, from } }
		local slow = C.KNOCKOUT_SLOW
		local last = big and feel.alone(target)
		local slowed = false
		if last then
			slowed = player:GetAttribute("SlowLast") == true
		elseif big then
			slowed = SlowMo.roll("Knockout", slow.chance)
		end
		if slowed then
			local edge = math.max(at - slow.before, from)
			table.insert(points, { edge - from, edge })
			-- winding down into the hit, a little slower each step
			local when = edge - from
			for k = 1, 4 do
				when += (at - edge) / 4 / (1 + (slow.into - 1) * k / 4)
				table.insert(points, { when, edge + (at - edge) * k / 4 })
			end
			zoomGoal, zoomRate = 13, 7
		else
			table.insert(points, { at - from, at })
		end
		if not drive(me, root, humanoid, { mine, theirs }, points) then
			return
		end
		from = at
		if more == "grab" then
			MovePlayer.sound(target, "Grab")
			rumble(0.3, 0.06)
			continue
		end
		if more == "kick" then
			MovePlayer.sound(target, "KickHit")
		elseif more == "slam" then
			crash(target)
		elseif more == "wall" then
			feel.intoWall(target, part, wall, if big then 1.7 else 0.9)
		end
		if big then
			if move.through then
				event:FireServer("Finish", target, "Through", -wall.normal)
			else
				event:FireServer("Finish", target, "Knockout")
			end
			zoomGoal, zoomRate = 0, 7
			MovePlayer.sound(target, "BoneCrack")
		end
		setStreak(streak + 1)
		impact(target, part, strength, if more == "slam" then nil else root.CFrame.LookVector, if big then 0.7 else 0.95, tilt)
		hitstop(if big and move.through then { character } else { character, target }, if slowed then slow.stop elseif big then slow.plainStop else 0.05 + 0.05 * strength, target, strength)
		if me ~= action or slowed and not feel.finale(me, target, character, humanoid, root, if last then C.LAST else slow) then
			return
		end
	end
	spent = streak -- its own hits don't count towards the next one
	setStreak(streak)
	if not keep(me, root, humanoid, move.after) then
		return
	end
	release(humanoid)
	chain, lastStrike = 0, os.clock()
	if os.clock() - pressedAt < C.BUFFER then
		strike(wanted)
		return
	end
	while me == action and mine and mine.IsPlaying do
		if humanoid.MoveDirection.Magnitude > 0.1 then
			mine:Stop(0.2)
			break
		end
		RunService.Heartbeat:Wait()
	end
end

strike = function(kind)
	local character, humanoid, root = parts()
	if not on or busy or not root or humanoid.Health <= 0 or os.clock() < stunnedUntil or not Tags.can(character) then
		return
	end
	if kind == "Knockout" and not knockoutReady() then
		kind = nil
	end
	if kind == "Grab" then
		if os.clock() >= grabRest then
			grab(pick(root, humanoid), character, humanoid, root)
		end
		return
	end
	if kind == "Break" then
		if os.clock() < kickRest then
			return -- (no kicking over and over)
		end
		kickRest = os.clock() + C.BREAK.rest
	end
	if kind == "Knockout" then
		-- (A Heavy in good health only gets a big hit out of it.)
		local target = pick(root, humanoid)
		if target and (target:GetAttribute("FlowKind") ~= "Heavy" or (target:GetAttribute("FlowHealth") or 0) <= 120) then
			knockout(target, character, humanoid, root)
			return
		end
	end
	local clean = kind == nil and presses == 1 and pressedAt > landedAt - C.CLEAN.early and pressedAt < landedAt + cleanFor
	pressedAt, presses, landedAt, wanted = -math.huge, 0, -math.huge, nil
	busy = true
	action += 1
	local me = action
	commit(character, "Rooted")
	if os.clock() - lastStrike > C.CHAIN_RESET or chain >= 3 then
		chain = 0
	end
	local target = pick(root, humanoid)
	local index, move
	if kind == "Break" then
		index, move = "Break", C.BREAK
	else
		chain = if kind == "Knockout" then 3 else chain + 1
		index = choose(chain)
		if kind == "Knockout" and not C.STRIKES[index].down then
			index = #C.STRIKES -- the launch
		end
		move, lastIndex = C.STRIKES[index], index
	end
	local who = target and target:GetAttribute("FlowKind") or "Regular"
	local guarded = target ~= nil and kind == nil and target:GetAttribute("FlowGuarded") == true
	local how = { clean = clean, knockout = kind == "Knockout", guarded = guarded, sharp = target ~= nil and not guarded and os.clock() < feel.sharpUntil }
	if how.sharp then
		feel.sharpUntil = 0
	end
	if kind == "Knockout" then
		spent = streak
	end
	local apart = (move.apart or C.APART) + (if who == "Heavy" then 0.4 else 0)
	local quick = (if clean then C.CLEAN.time else 1) * (1 - math.min(streak * C.QUICKEN, C.QUICKEN_MOST))
	local other = target and target.PrimaryPart
	going = target
	hold(humanoid, root)

	local way = if other then flat(other.Position - root.Position) else flat(humanoid.MoveDirection)
	way = way or flat(root.CFrame.LookVector) or -Vector3.zAxis
	local gap = if other then math.max(((other.Position - root.Position) * FLAT).Magnitude - apart, 0) else 0
	local windUp = move.time * quick
	local time = if other then math.clamp(windUp + math.max(gap - 1, 0) * 0.0135 * quick, windUp, 0.44) else windUp
	leanTo = other
	if other then
		event:FireServer("Strike", target, index, time, how)
	end
	MovePlayer.sound(character, "Swing")

	-- A long gap: leap first, and throw the strike on the way down.
	local leap = time - windUp
	local clip
	if leap > 0.05 then
		playMine("FlowDash", 0.05)
	else
		leap = 0
	end
	local function throw(t)
		if t < leap then
			return
		end
		if not clip then
			clip = playMine(move.clip, 0.06, 0)
		end
		if clip then
			clip.TimePosition = move.hit * along(C.WIND, (t - leap) / (time - leap))
		end
	end

	local start = root.Position
	local wall = if other then nil else workspace:Raycast(root.Position, way * 4.5, ray)
	local step = if wall then math.max(wall.Distance - 1.5, 0) else 3
	local arrived = carry(me, root, humanoid, time, function()
		if other and other.Parent then
			local toward = flat(other.Position - start) or way
			return other.Position - toward * apart, toward
		end
		return start + way * step, way
	end, function(x)
		-- Gathers speed, and the feet are down just before the blow lands.
		x = math.min(x / 0.86, 1)
		return 0.4 * x + 0.6 * x * x
	end, throw)
	if not arrived then
		return
	end
	lastStrike = os.clock()
	local swing = current
	if swing then
		swing.TimePosition = move.hit
		swing:AdjustSpeed(1)
	end

	landedAt, cleanFor = os.clock(), move.stop + move.chain + C.CLEAN.late
	if target and target.Parent and guarded then
		-- Bounced off: your arm stings, and it counts for nothing.
		if who ~= "Heavy" then
			react(target, "BlockHitMove", 0.03) -- no legs, so they keep walking
		elseif target:GetAttribute("FlowState") ~= "swing" then
			react(target, "HeavyShrug", 0.03)
		end
		MovePlayer.sound(target, "BlockHit")
		shake = math.max(shake, 0.2)
		kickSpeed -= root.CFrame.LookVector * 9
		hitstop({ character }, 0.07, target, 0.3)
		if me ~= action then
			return
		end
		chain, landedAt = 0, -math.huge
		streakAt = os.clock()
	elseif target and target.Parent then
		local state = enemies[target]
		if state then
			endSwing(state)
		end
		local left = (target:GetAttribute("FlowHealth") or 100) - C.damage(move, who, how)
		local ko = left <= 0
		local last = ko and feel.alone(target)
		react(target, if who == "Heavy" then (if ko then "HeavyFall" else "HeavyReel") else move.react, 0.03)
		local strength = move.shake * (if ko then 1.3 else 1) * (if clean then 1.25 else 1) * (if how.sharp then 1.4 else 1)
		if move.kick then
			MovePlayer.sound(target, "KickHit")
		end
		impact(target, move.part or "Head", strength, root.CFrame.LookVector, move.pitch * (if ko then 0.85 else 1), move.roll)
		setStreak(streak + 1, clean)
		hitstop({ character, target }, move.stop * (if ko then C.KO_STOP elseif how.sharp then 1.5 else 1), target, strength)
		if me ~= action or last and not feel.finale(me, target, character, humanoid, root) then
			return
		end
	else
		setStreak(0)
	end
	going = nil
	if swing then
		settle(swing, me)
	end

	-- Pressed again already? Straight into the next one. Otherwise you can walk
	-- off as soon as you're free, or let the follow-through play out.
	if not keep(me, root, humanoid, move.chain) then
		return
	end
	lastStrike = os.clock()
	if os.clock() - pressedAt < C.BUFFER then
		busy = false
		strike(wanted)
		return
	end
	busy = false -- a press from here on starts the next strike at once
	if not keep(me, root, humanoid, move.free - move.chain) then
		return
	end
	release(humanoid)
	local slow = if move.size == 3 then C.SLOW_BIG else C.SLOW_AFTER -- heavy feet for a moment
	Tags.add(character, "Slow", slow[1], slow[2])
	while me == action and swing and swing.IsPlaying do
		if humanoid.MoveDirection.Magnitude > 0.1 then
			swing:Stop(0.18)
			break
		end
		RunService.Heartbeat:Wait()
	end
end

---------------------------------------------------------------- catch, elbow, slam
-- Is the catch button still down? Read from the device: locking the buttons
-- during a counter (Combat.Tags) makes the bound action think it was let go.
local function stillHolding()
	return holding or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonY)
end

-- Whoever swung first, of those that can be caught now.
local function catchable(root)
	local target, state, soonest
	local now = os.clock()
	for model, s in enemies do
		local other = model.PrimaryPart
		if s.swingAt and model:GetAttribute("FlowKind") ~= "Heavy" and other and (other.Position - root.Position).Magnitude < C.COUNTER_REACH then
			local into = now - s.swingAt
			if into > C.COUNTER_FROM and into < s.lands + 0.06 and (not soonest or into > soonest) then
				target, state, soonest = model, s, into
			end
		end
	end
	return target, state
end

-- Two at once, one move: is there room to swing the one you have into this one?
-- (You step back to where his punch reaches your man and not you.)
function feel.pairRoom(root, first, second)
	local a, b = first.PrimaryPart, second.PrimaryPart
	local way = a and b and flat(b.Position - root.Position)
	if not way or math.abs(b.Position.Y - root.Position.Y) > 1.5 or math.abs(a.Position.Y - root.Position.Y) > 1.5 then
		return nil
	end
	local stand = b.Position - way * C.PAIR.far
	stand = Vector3.new(stand.X, root.Position.Y, stand.Z)
	local move = stand - root.Position
	if move.Magnitude > 9 or workspace:Raycast(b.Position, -way * (C.PAIR.far + 1.2), ray)
		or move.Magnitude > 0.05 and workspace:Raycast(root.Position, move + move.Unit * 1.2, ray)
		or not workspace:Raycast(stand, Vector3.new(0, -5, 0), ray) then
		return nil
	end
	return stand, way
end

-- One arm knocks a punch away while the rest of you carries on.
function feel.slap(root, character, target)
	local offset = target.PrimaryPart.Position - root.Position
	local right = offset:Dot(root.CFrame.RightVector) > 0
	local t = track(character, if right then "FlowSlapR" else "FlowSlapL")
	if t then
		t.Priority = Priority.Action4
		t:Play(0.03, 1, 1)
	end
	react(target, "FlowSlapped", 0.05)
	local arm = target:FindFirstChild("Right Arm")
	if arm then
		Effects.hit(arm.Position, Vector3.yAxis, 0.25, false)
	end
	MovePlayer.sound(target, "Smack", 1.25, 0.6)
	rumble(0.3, 0.06)
	-- Past you on the side the slap sends him.
	return if right then 1 else -1
end

function feel.pairMove(me, character, humanoid, root, first)
	local second = feel.pair
	feel.pair = nil
	local stand, way = feel.pairRoom(root, first, second)
	if not stand then -- the room went: he gets his own turn
		return true
	end
	local out = flat(root.CFrame.LookVector) or way
	local was = math.atan2(-out.X, -out.Z)
	local turn = (math.atan2(-way.X, -way.Z) - was + math.pi) % (2 * math.pi) - math.pi
	local time = C.PAIR.turn[1] + C.PAIR.turn[2] * math.abs(turn) / math.pi
	event:FireServer("Pair", first, second, stand, way, time)
	feel.pairs = (feel.pairs or 0) + 1
	local mine = playMine("PairTurn", 0.05, 0)
	local theirs = react(first, "PairTurned", 0.05, 0)
	local swing = track(second, "FlowSwing")
	local from = if swing and swing.IsPlaying then math.min(swing.TimePosition, 0.66) else 0.3
	if swing and not swing.IsPlaying then
		swing:Play(0.05, 1, 0)
	end
	leanTo, zoomGoal, zoomRate = second.PrimaryPart, 7, 9
	MovePlayer.sound(character, "Swing", 0.8)
	local function put(t, place)
		if t and t.IsPlaying then
			t:AdjustSpeed(0)
			t.TimePosition = place
		end
	end
	local x = 0
	local started = os.clock()
	local function ease(v)
		return v * v * (3 - 2 * v)
	end
	if not carry(me, root, humanoid, time, function()
		x = math.clamp((os.clock() - started) / time, 0, 1)
		return stand, CFrame.Angles(0, was + turn * ease(x), 0).LookVector
	end, ease, function(t)
		put(mine, C.PAIR.take * t / time)
		put(theirs, C.PAIR.take * t / time)
		put(swing, along({ { 0, from }, { 0.4, 0.45 }, { 1, 0.7 } }, t / time)) -- winds up again, and lands on his friend
	end) then
		return false
	end
	local i = table.find(answered, second)
	if i then
		table.remove(answered, i)
	end
	caught = second
	if theirs then
		theirs:AdjustSpeed(1)
	end
	impact(first, "Head", 0.85, -way, 0.9, -1)
	setStreak(streak + 1, true)
	local oops = react(second, "PairOops", 0.04, 0)
	hitstop({ character, first, second }, 0.06, first, 0.7)
	if me ~= action then
		return false
	end
	-- Over him and into the friend.
	local other = second.PrimaryPart
	MovePlayer.sound(character, "Swing")
	if not carry(me, root, humanoid, C.PAIR.step - 0.06, function()
		return other.Position - way * C.APART, way
	end, function(v) return v ^ 2 * (3 - 2 * v) end, function(t)
		local share = t / (C.PAIR.step - 0.06)
		put(mine, C.PAIR.take + (C.PAIR.hit - C.PAIR.take) * share)
		put(oops, 0.36 * share)
	end) then
		return false
	end
	for _, t in { mine, oops } do
		t:AdjustSpeed(1)
	end
	caught = nil
	zoomGoal, zoomRate = 0, 12
	impact(second, "Head", 1.1, way, 0.8, 1.3)
	MovePlayer.sound(second, "BoneCrack")
	setStreak(streak + 1, true)
	local last = feel.lastBlow(second, C.PAIR.damage[2])
	hitstop({ character, second }, 0.13, second, 1)
	if me ~= action or last and not feel.finale(me, second, character, humanoid, root) then
		return false
	end
	if mine then
		settle(mine, me)
	end
	return "done"
end

-- Hits the ones who were waiting, one straight after the other.
local function answerRest(me, character, humanoid, root)
	local turn = 0
	while #answered > 0 do
		local target = table.remove(answered, 1)
		local other = target.PrimaryPart
		if not other or not target.Parent then
			continue
		end
		caught = target
		turn += 1
		local move = C.NEXT.moves[(turn - 1) % #C.NEXT.moves + 1]
		leanTo = other
		event:FireServer("Finish", target, "Next")
		MovePlayer.sound(character, "Swing")
		local clip = playMine(move.clip, 0.05, 0)
		if not carry(me, root, humanoid, C.NEXT.time, function()
			local toward = flat(other.Position - root.Position) or root.CFrame.LookVector
			return other.Position - toward * C.APART, toward
		end, function(x) return 1 - (1 - x) ^ 2 end, function(t)
			if clip then
				clip.TimePosition = move.hit * along(C.WIND, t / C.NEXT.time)
			end
		end) then
			return false
		end
		caught = nil
		if clip then
			clip:AdjustSpeed(1)
		end
		react(target, move.react, 0.03)
		impact(target, "Head", 0.95, root.CFrame.LookVector, 0.85, move.roll)
		setStreak(streak + 1, true)
		local last = feel.lastBlow(target, C.NEXT.damage)
		hitstop({ character, target }, 0.1, target, 0.9)
		if me ~= action or last and not feel.finale(me, target, character, humanoid, root) or not keep(me, root, humanoid, C.NEXT.after) then
			return false
		end
	end
	return true
end

-- Your hands are needed elsewhere: whoever you had hold of is free.
function letGoOf()
	local model = held
	held = nil
	if model and model.Parent then
		event:FireServer("Dropped", model)
		for _, name in REACTIONS do
			local t = track(model, name)
			if t and t.IsPlaying then
				t:Stop(0.15)
			end
		end
	end
end

local function catch()
	local character, humanoid, root = parts()
	local now = os.clock()
	if on and root and caught then
		-- Already countering: another press answers another attacker.
		local target, state = catchable(root)
		if target then
			endSwing(state)
			-- The first one more: both in one move, if there's room. Anyone after
			-- that is slapped past you and gets hit on the way back.
			if feel.pairOpen and not feel.pair and feel.pairRoom(root, caught, target) then
				feel.pair = target
				table.insert(answered, target)
				event:FireServer("Answer", target, true)
				rumble(0.3, 0.06)
			else
				table.insert(answered, target)
				event:FireServer("Answer", target, false, feel.slap(root, character, target))
			end
		end
		return
	end
	if not on or not root or humanoid.Health <= 0 or now < stunnedUntil or now < catchRest or not Tags.can(character) then
		return
	end
	-- The swing that lands soonest.
	local target, state = catchable(root)
	if not target then
		catchRest = now + 0.35 -- no mashing it
		return
	end
	if going and going ~= target then
		event:FireServer("Dropped", going)
	end
	letGoOf()
	action += 1
	local me = action
	commit(character, "Committed")
	busy = true
	going = nil
	pressedAt = -math.huge
	endSwing(state)
	caught = target
	table.clear(answered)
	feel.pair, feel.pairOpen = nil, true
	event:FireServer("Catch", target)
	local other = target.PrimaryPart
	local function beside()
		local toward = flat(other.Position - root.Position) or root.CFrame.LookVector
		return other.Position - toward * C.GRAB_APART, toward
	end
	local mine = playMine("FlowCatch", 0.04, 1.5)
	local theirs = react(target, "FlowCaught", 0.04, 1.5)
	leanTo = other
	if not carry(me, root, humanoid, C.CATCH, beside, function(x) return x end) then
		return
	end
	impact(target, "Right Arm", 0.35, nil, 1.15)
	hitstop({ character, target }, 0.05, target, 0.4)
	if me ~= action then
		return
	end
	-- Time slows for the two of you while you decide.
	zoomGoal, zoomRate = 11, 11
	setStreak(streak + 1, true)
	local function both()
		return feel.pair ~= nil
	end
	if not drive(me, root, humanoid, { mine, theirs }, C.CATCH_SLOW, both) then
		return
	end
	feel.pairOpen = false
	local double = if feel.pair then feel.pairMove(me, character, humanoid, root, target) else true
	if not double then
		return
	end

	-- (With others waiting there's no time for a slam.)
	local move = if double == "done" then C.PAIR elseif stillHolding() and #answered == 0 then C.SLAM else C.ELBOW
	holding = false
	local last = move ~= C.PAIR and feel.lastBlow(target, move.damage)
	if move ~= C.PAIR then
		event:FireServer("Finish", target, if move == C.SLAM then "Slam" else "Elbow")
	end
	if move == C.PAIR then
		mine = nil -- all done in pairMove
	elseif move == C.SLAM then
		mine = playMine("BodySlam", 0.06, 0)
		theirs = react(target, "BodySlammed", 0.06, 0)
		zoomGoal, zoomRate = 5, 4 -- eases out as they go up
		if not drive(me, root, humanoid, { mine, theirs }, C.SLAM.curve) then
			return
		end
		zoomGoal, zoomRate = 0, 12
		crash(target)
		impact(target, "Torso", 1.3, nil, 0.7)
		hitstop({ character, target }, 0.16, target, 1)
	else
		mine = playMine("FlowElbow", 0.04, 0)
		theirs = react(target, "FlowElbowed", 0.04, 0)
		local points = {}
		for i, p in C.WIND do
			points[i] = { p[1] * move.time, p[2] * move.hit }
		end
		if not drive(me, root, humanoid, { mine, theirs }, points) then
			return
		end
		zoomGoal, zoomRate = 0, 14
		impact(target, "Head", 0.9, root.CFrame.LookVector, 0.85, 1.3)
		MovePlayer.sound(target, "BoneCrack")
		hitstop({ character, target }, 0.12, target, 0.9)
	end
	if me ~= action or last and not feel.finale(me, target, character, humanoid, root) then
		return
	end
	if mine then
		settle(mine, me)
	end
	if not keep(me, root, humanoid, if #answered > 0 then 0.1 else move.after) or not answerRest(me, character, humanoid, root) then
		return
	end
	caught = nil
	local last = current
	release(humanoid)
	chain, lastStrike = 0, os.clock()
	Tags.add(character, "Slow", C.SLOW_BIG[1], C.SLOW_BIG[2])
	if os.clock() - pressedAt < C.BUFFER then
		strike(wanted)
	elseif last then
		last:Stop(0.25)
	end
end

---------------------------------------------------------------- dodge
-- A quick step the way you're pushing (back, with the stick at rest). Gets you
-- out of a strike, but not out of a counter.
local dodgeRest = 0
local function dodge()
	local character, humanoid, root = parts()
	if not on or not root or humanoid.Health <= 0 or os.clock() < dodgeRest or not Tags.can(character) then
		return
	end
	if going then
		event:FireServer("Dropped", going)
	end
	letGoOf()
	action += 1
	local me = action
	commit(character, "Rooted")
	busy, going, leanTo = true, nil, nil
	pressedAt = -math.huge
	dodgeRest = os.clock() + C.DODGE.time + C.DODGE.cooldown -- from the start, or mashing gets round it
	local close = player:GetAttribute("CloseDodge") == true and feel.closeCall(root)
	event:FireServer("Dodge", close and true or nil)
	if close then
		feel.closeDodge(character)
	end
	local look = flat(root.CFrame.LookVector) or -Vector3.zAxis
	local way = flat(humanoid.MoveDirection) or -look
	local side = way:Dot(look:Cross(Vector3.yAxis))
	local ahead = way:Dot(look)
	local clip = if ahead > 0.7 then "FlowDash" elseif ahead < -0.7 then "DodgeBack" elseif side > 0 then "DodgeRight" else "DodgeLeft"
	playMine(clip, 0.04)
	MovePlayer.sound(character, "Swing", 0.85)
	local start = root.Position
	local wall = workspace:Raycast(start, way * (C.DODGE.distance + 1.3), ray)
	local distance = if wall then math.max(wall.Distance - 1.3, 0) else C.DODGE.distance
	if not carry(me, root, humanoid, C.DODGE.time, function()
		return start + way * distance, look
	end, function(x) return 1 - (1 - x) ^ 2 end) then
		return
	end
	release(humanoid)
	if current then
		current:Stop(0.15)
	end
	if os.clock() - pressedAt < C.BUFFER then
		strike(wanted)
	end
end

---------------------------------------------------------------- from the server
-- Lets go of everyone you were countering.
local function dropAll()
	letGoOf()
	if caught then
		table.insert(answered, caught)
	end
	for _, model in answered do
		event:FireServer("Dropped", model)
		for _, name in REACTIONS do
			local t = model.Parent and track(model, name)
			if t and t.IsPlaying then
				t:Stop(0.15)
			end
		end
	end
	caught = nil
	table.clear(answered)
end

-- Off your feet: slide, land, and up again as soon as you can.
local function floored(me, root, humanoid, away, distance, clipFrom, lost)
	local character = player.Character
	local start = root.Position
	local wall = workspace:Raycast(start, away * (distance + 1.3), ray)
	local far = if wall then math.max(wall.Distance - 1.3, 0) else distance
	local free = Tags.add(character, "Downed", 6)
	local time = if clipFrom then C.TOSS.slam - clipFrom else 0.44
	local slams = wall and distance - far >= C.WALL.least
	-- Into a wall: full speed until it stops you, not a gentle slide up to it.
	local short = distance - far
	local gives = slams and Walls.breaks(wall.Instance, short * C.WALL.force)
	local share = if slams then math.max(1 - math.sqrt(1 - far / distance), 0.12) else 1
	local whole = 1 - (1 - share) ^ 2
	-- Anyone in the way goes down with you.
	local bowled = {}
	local function bowl()
		for model in enemies do
			local other = model.PrimaryPart
			if other and not bowled[model] and up(model) then
				local offset = (other.Position - root.Position) * FLAT
				if offset.Magnitude < C.FLUNG.reach and offset:Dot(away) > 0 then
					bowled[model] = true
					event:FireServer("Flung", model, away)
				end
			end
		end
	end
	local going = carry(me, root, humanoid, time * share, function()
		return start + away * far, -away
	end, function(x) return (1 - (1 - x * share) ^ 2) / whole end, bowl)
	if going and slams then
		if gives then -- straight through
			Effects.wall(wall.Position, away, wall.Instance, 1.1)
			event:FireServer("IntoWall", short, wall.Position, away)
			Walls.letThrough(wall.Position + away, C.WALL.hole + 1)
		else
			event:FireServer("IntoWall", short)
			Effects.bump(wall.Position + Vector3.yAxis * 0.5, wall.Normal, wall.Instance, math.clamp(0.9 + short / 14, 1, 1.9))
		end
		Concussion.hit(if gives then 0.6 else math.clamp(0.5 + short / 14, 0.6, 1))
		impact(character, "Torso", 1.2, away, 0.9, 0)
		rumble(1, 0.2)
		shake = math.max(shake, 1.4)
		hitstop({ character }, 0.1, character, 1)
		if gives and me == action then
			local from = root.Position
			local again = workspace:Raycast(from, away * (short + 2.6), ray)
			local on = if again then math.max(again.Distance - 1.3, 0) else short + 1.3
			going = carry(me, root, humanoid, math.max(time * (1 - share), 0.18), function()
				return from + away * on, -away
			end, function(x) return 1 - (1 - x) ^ 2 end, bowl)
		else
			going = me == action and keep(me, root, humanoid, math.max(time * (1 - share), 0.05))
		end
	end
	if going then
		shake = math.max(shake, 1)
		rumble(0.8, 0.15)
		going = keep(me, root, humanoid, if lost then 60 else 0.55)
	end
	if going then
		playMine("GetUp", 0, 1.9)
		going = keep(me, root, humanoid, 0.72)
	end
	free()
	if me ~= action then
		return
	end
	stunnedUntil = 0
	release(humanoid)
	if current then
		current:Stop(0.25)
	end
end

-- hit: { damage, push, down, lost } from the server.
local function hurt(from, hit)
	hit = hit or { push = 2 }
	local character, humanoid, root = parts()
	local state = enemies[from]
	if state then
		endSwing(state)
	end
	if not root then
		return
	end
	if going then
		event:FireServer("Dropped", going)
	end
	action += 1
	local me = action
	dropAll()
	commit(nil, nil)
	busy, going = true, nil
	pressedAt = -math.huge
	stunnedUntil = os.clock() + (if hit.lost then 60 elseif hit.down then 2 else C.PLAYER_STUN)
	chain = 0
	setStreak(0)
	local source = from.PrimaryPart
	local away = source and flat(root.Position - source.Position) or -root.CFrame.LookVector
	playMine(if hit.down then "FlowHitC" else "FlowHitB", 0.03)
	impact(character, "Head", if hit.down then 1.3 else 0.9, away, if hit.down then 0.75 else 0.9, -1.4)
	if hit.down then
		leanTo, zoomGoal = nil, 0
		hitstop({ character, from }, 0.14, character, 1)
		if me == action then
			floored(me, root, humanoid, away, hit.push, nil, hit.lost)
		end
		return
	end
	Tags.add(character, "Staggered", C.PLAYER_STUN)
	Tags.add(character, "Slow", C.PLAYER_STUN + C.SLOW_HURT[1], C.SLOW_HURT[2])
	leanTo, zoomGoal = nil, 0
	local start = root.Position
	local wall = workspace:Raycast(start, away * (hit.push + 1.5), ray)
	local distance = if wall then math.max(wall.Distance - 1.3, 0) else hit.push
	hitstop({ character, from }, 0.09, character, 0.8)
	if me ~= action then
		return
	end
	if carry(me, root, humanoid, C.PLAYER_STUN - 0.06, function()
		return start + away * distance, -away
	end, function(x) return 1 - (1 - x) ^ 3 end) then
		release(humanoid)
		if current then
			current:Stop(0.2)
		end
	end
end

-- A Heavy has you by the neck: up, and away. Both clips run together.
local function tossed(from)
	local character, humanoid, root = parts()
	local state, source = enemies[from], from.PrimaryPart
	if state then
		endSwing(state)
	end
	if not root or not source then
		return
	end
	if going then
		event:FireServer("Dropped", going)
	end
	action += 1
	local me = action
	dropAll()
	commit(nil, nil)
	busy, going = true, nil
	pressedAt = -math.huge
	stunnedUntil = os.clock() + 4
	chain = 0
	setStreak(0)
	local grabAt = 0.57
	local theirs = track(from, "HeavyToss")
	if theirs then
		if not theirs.IsPlaying then
			react(from, "HeavyToss", 0.05)
		end
		theirs.TimePosition = grabAt
		theirs:AdjustSpeed(1)
	end
	local mine = playMine("HeavyTossed", 0.06)
	if mine then
		mine.TimePosition = grabAt
	end
	MovePlayer.sound(character, "Grab")
	MovePlayer.grunt(character, 1)
	rumble(0.6, 0.15)
	leanTo, zoomGoal, zoomRate = source, 7, 6
	local look = flat(source.CFrame.LookVector) or Vector3.zAxis
	local free = Tags.add(character, "Held", 3)
	local ok = carry(me, root, humanoid, C.TOSS.release - grabAt, function()
		return source.Position + look * C.TOSS.apart, -look
	end, function(x) return math.min(x * 5, 1) end)
	free()
	leanTo, zoomGoal = nil, 0
	if not ok then
		return
	end
	MovePlayer.sound(from, "Swing", 0.75)
	kickSpeed += look * 26
	floored(me, root, humanoid, look, 13, C.TOSS.release, false)
end

local function clearEnemies()
	for model, state in enemies do
		endSwing(state)
	end
	table.clear(enemies)
end

local handle = {}
function handle.Swing(model, lands, attack)
	local state = enemies[model]
	if state then
		state.swingAt, state.lands, state.again = os.clock(), lands, attack and attack.again
		warnOver(model, state, lands + (attack and attack.again or 0))
		if attack and attack.rush then
			react(model, "HeavyCharge", 0.15)
			local swingAt = state.swingAt
			task.delay(lands - attack.hit, function()
				if state.swingAt == swingAt and model.Parent then
					react(model, attack.finish, 0.06)
				end
			end)
		elseif attack then
			if attack.late then -- runs first, the clip only for the last moment
				local swingAt = state.swingAt
				task.delay(lands - attack.hit, function()
					if state.swingAt == swingAt and model.Parent then
						react(model, attack.clip, 0.08)
					end
				end)
				return
			end
			local t = react(model, attack.clip, 0.12, attack.hit / lands)
			if t and (attack.again or attack.slam or attack.toss) then
				local swingAt = state.swingAt
				task.delay(lands, function()
					if state.swingAt ~= swingAt or not model.Parent then
						return
					end
					t:AdjustSpeed(1)
					if attack.slam then -- both fists into the ground
						local root = model.PrimaryPart
						if root then
							Effects.body(root.Position + root.CFrame.LookVector * 3, true)
							shake = math.max(shake, 0.5)
							MovePlayer.sound(model, "Crush")
						end
					end
				end)
			end
		else
			react(model, "FlowSwing", 0.1, 0.69 / lands)
		end
	end
end
function handle.Daze(model)
	if enemies[model] then
		endSwing(enemies[model])
		react(model, "Dazed", 0.25)
	end
end
function handle.Calm(model)
	local t = enemies[model] and track(model, "Dazed")
	if t then
		t:Stop(0.25)
	end
end
function handle.Taunt(model, name)
	if enemies[model] then
		react(model, name, 0.2)
	end
end
function handle.Hurt(model, hit)
	task.spawn(hurt, model, hit)
end
function handle.Also(model) -- another fist in the same moment: more of the same, not a new stagger
	local character, _, root = parts()
	local source = model.PrimaryPart
	if enemies[model] then
		endSwing(enemies[model])
	end
	if root and source then
		impact(character, "Head", 0.8, flat(root.Position - source.Position) or -root.CFrame.LookVector, 1, 1.6)
	end
end
function handle.Smash(wall) -- someone went through one
	Effects.wall(wall.at, wall.way, wall.part, wall.strength)
	shake = math.max(shake, 0.6 * wall.strength)
	rumble(0.5, 0.15)
end
function handle.Help(friend, fallen, speed)
	if enemies[friend] and enemies[fallen] then
		react(friend, "HelpUp", 0.15, speed)
		react(fallen, "HelpedUp", 0, speed)
	end
end
function handle.HelpStopped(fallen) -- and back down he goes
	local t = enemies[fallen] and react(fallen, "FlowHitC", 0.25)
	if t then
		t.TimePosition = math.max(t.Length - 0.03, 0)
		t:AdjustSpeed(0)
		MovePlayer.sound(fallen, "BodyFall")
	end
end
function handle.Tossed(model)
	task.spawn(tossed, model)
end
function handle.Lost() -- the toss finished you: stay down
	action += 1
	busy, stunnedUntil = true, os.clock() + 60
	Tags.add(player.Character, "Downed", 6)
end
function handle.Thrown(model) -- limp from here
	if enemies[model] then
		endSwing(enemies[model])
		for _, name in REACTIONS do
			local t = track(model, name)
			if t and t.IsPlaying then
				t:Stop(0)
			end
		end
	end
end
function handle.Thud(model, hard)
	local torso = enemies[model] and model:FindFirstChild("Torso")
	if torso then
		MovePlayer.sound(model, "BodyFall")
		Effects.body(torso.Position, hard)
		shake = math.max(shake, if hard then 0.5 else 0.25)
	end
end
function handle.Play(model, name)
	if enemies[model] then
		endSwing(enemies[model])
		react(model, name, 0.04)
		impact(model, "Torso", 0.3)
	end
end
function handle.GetUp(model, front)
	if enemies[model] then
		react(model, if front then "GetUpFront" else "GetUp", 0, 1.25)
	end
end
function handle.Wall(model, wall)
	if enemies[model] then
		impact(model, "Torso", 0.9)
	end
	if wall then
		Effects.bump(wall.at, wall.normal, wall.part, wall.size)
	end
end
function handle.Bowled(model, strength, credit) -- someone thrown ran into them. credit: your doing
	if enemies[model] then
		if credit then
			setStreak(streak + 1)
		end
		MovePlayer.grunt(model, 1)
		impact(model, "Torso", strength)
	end
end
function handle.NoAnswer(model)
	local i = table.find(answered, model)
	if i then
		table.remove(answered, i)
	end
	if feel.pair == model then
		feel.pair = nil
	end
end
function handle.NoCatch(model)
	-- Too late after all: let go.
	if busy then
		if held == model then
			held = nil
		end
		caught = nil
		dropAll()
		action += 1
		local _, humanoid = parts()
		release(humanoid)
		if current then
			current:Stop(0.1)
		end
	end
end
local function refreshRay()
	local ignore = { player.Character }
	for model in enemies do
		table.insert(ignore, model)
	end
	ray.FilterDescendantsInstances = ignore
end
function handle.Wave()
	setStreak(0)
	chain, feel.cleared, feel.sharpUntil = 0, false, 0
end
local function join(model)
	if not on or enemies[model] then
		return
	end
	enemies[model] = {}
	refreshRay()
	task.spawn(function()
		local seen = {}
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") or item:IsA("Decal") then
				item.LocalTransparencyModifier = 1
				table.insert(seen, item)
			end
		end
		local ready = false
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, { model })
			ready = true
		end)
		local started = os.clock()
		while not ready and os.clock() - started < 1.6 do
			task.wait()
		end
		for i = 1, 6 do
			for _, item in seen do
				item.LocalTransparencyModifier = 1 - i / 6
			end
			task.wait(0.03)
		end
	end)
	for _, name in REACTIONS do
		track(model, name)
	end
end
CollectionService:GetInstanceAddedSignal("FlowEnemy"):Connect(join)
CollectionService:GetInstanceRemovedSignal("FlowEnemy"):Connect(function(model)
	if enemies[model] then
		endSwing(enemies[model])
		enemies[model] = nil
	end
end)

---------------------------------------------------------------- switching on and off
local SINK = {}
for _, name in { "Heavy", "Block", "Grab", "Kick", "Dodge", "Focus", "Compliment", "Insult", "Interact", "Fly", "Pockets", "SwitchTarget" } do
	for _, input in Controls.inputs(name) do
		if input ~= Enum.KeyCode.ButtonA and input ~= Enum.KeyCode.Thumbstick2 and not table.find(SINK, input) then
			table.insert(SINK, input)
		end
	end
end
local Sink, Begin = Enum.ContextActionResult.Sink, Enum.UserInputState.Begin

-- Every press: does it now, or remembers it for a moment.
local function press(kind)
	if kind == "Knockout" and not held and not knockoutReady() then
		return
	end
	if kind == "Break" and not held and os.clock() < kickRest then
		return
	end
	pressedAt, wanted = os.clock(), kind
	presses += 1
	if not busy then
		strike(kind)
	end
end

local function setOn(value)
	if value == on then
		return
	end
	on = value
	action += 1
	caught, held = nil, nil
	stunnedUntil, kickRest, grabRest, dodgeRest = 0, 0, 0, 0
	table.clear(answered)
	local character, humanoid = parts()
	release(humanoid)
	gui.Enabled = on
	ProximityPromptService.Enabled = not on
	if on then
		helpSince = os.clock()
		for _, name in MINE do
			track(character, name)
		end
		refreshRay()
		for _, model in CollectionService:GetTagged("FlowEnemy") do
			task.spawn(join, model)
		end
		ContextActionService:BindActionAtPriority("FlowSink", function()
			return Sink
		end, false, 5000, table.unpack(SINK))
		ContextActionService:BindActionAtPriority("FlowStrike", function(_, state, input)
			if state == Begin then
				task.spawn(function()
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						task.wait() -- so the trigger's position is in
					end
					if Controls.isTriggerClick(input) then
						return
					end
					press(nil)
				end)
			end
			return Sink
		end, false, 5001, table.unpack(Controls.inputs("Punch")))
		ContextActionService:BindActionAtPriority("FlowCatch", function(_, state)
			if state == Begin then
				holding = false
				task.spawn(catch)
			end
			return Sink
		end, false, 5001, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonY)
		for name, about in { FlowBreak = { "Break", Enum.KeyCode.C, Enum.KeyCode.ButtonL1 }, FlowGrab = { "Grab", table.unpack(Controls.inputs("Grab")) }, FlowKnockout = { "Knockout", table.unpack(Controls.inputs("Heavy")) } } do
			ContextActionService:BindActionAtPriority(name, function(_, state)
				if state == Begin then
					task.spawn(press, about[1])
				end
				return Sink
			end, false, 5001, table.unpack(about, 2))
		end
		ContextActionService:BindActionAtPriority("FlowDodge", function(_, state)
			if state == Begin then
				task.spawn(dodge)
			end
			return Sink
		end, false, 5001, table.unpack(Controls.inputs("Dodge")))
	else
		for _, name in { "FlowSink", "FlowStrike", "FlowCatch", "FlowDodge", "FlowBreak", "FlowGrab", "FlowKnockout" } do
			ContextActionService:UnbindAction(name)
		end
		clearEnemies()
		setStreak(0)
		holding = false
		for _, name in MINE do
			local t = track(character, name)
			if t then
				t:Stop(0.15)
			end
		end
	end
end
handle.Start = function()
	setOn(true)
end
handle.End = function()
	setOn(false)
end
player.CharacterAdded:Connect(function()
	setOn(false)
end)

event.OnClientEvent:Connect(function(what, ...)
	if handle[what] then
		handle[what](...)
	end
end)

-- Kick and dodge show above the health bar while they rest.
do
	local UI = require(ReplicatedStorage.MaskUI)
	task.spawn(function()
		while not UI.rest do
			task.wait()
		end
		local function icon(name, order, pad, key, left, long)
			local chip = UI.row(UI.rest, { Name = name, LayoutOrder = order, Visible = false }, 10)
			local cap = UI.key(chip, key, { LayoutOrder = 1, ClipsDescendants = true })
			local cover = UI.make("Frame", cap, { Position = UDim2.fromOffset(-8, 0), Size = UDim2.new(1, 16, 1, 0), BackgroundColor3 = UI.DARK, BackgroundTransparency = 0.4, ZIndex = 3 })
			UI.make("UICorner", cover, { CornerRadius = UDim.new(0, 18) })
			UI.label(chip, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), TextSize = 24, Text = name })
			Controls.watchDevice(function()
				UI.setKey(cap, if Controls.onPad() then pad else key)
			end)
			RunService.RenderStepped:Connect(function()
				local share = (left() - os.clock()) / long
				chip.Visible = on and share > 0
				if share > 0 then
					cover.Size = UDim2.new(1, 16, math.min(share, 1), 0)
				end
			end)
		end
		icon("Kick", 11, "L1", "C", function() return kickRest end, C.BREAK.rest)
		icon("Dodge", 12, Controls.glyph(Enum.KeyCode.ButtonA), "SPACE", function() return dodgeRest end, C.DODGE.time + C.DODGE.cooldown)
	end)
end

ContextActionService:BindActionAtPriority("FlowToggle", function(_, state)
	if state == Begin and not UserInputService:GetFocusedTextBox() and not player:GetAttribute("Creating") then
		event:FireServer("Toggle")
	end
	return Enum.ContextActionResult.Pass
end, false, 5002, Enum.KeyCode.J, Enum.KeyCode.DPadUp)

---------------------------------------------------------------- every frame
-- Their legs and fists, from how they're actually moving.
RunService.Heartbeat:Connect(function(dt)
	if not on then
		return
	end
	counter.time(if busy then 1 else 1 - (os.clock() - streakAt) / C.STREAK_LASTS)
	if streak > 0 and not busy and os.clock() - streakAt > C.STREAK_LASTS then
		setStreak(0)
	end
	-- Everyone is down: time to breathe (FightBody).
	if not feel.cleared and next(enemies) and feel.alone(nil) then
		feel.cleared = true
		player:SetAttribute("WaveCleared", os.clock())
	end
	for model, state in enemies do
		local root = model.PrimaryPart
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if root and animator then
			if not state.walk then
				local animation = Instance.new("Animation")
				animation.AnimationId = WALK
				state.walk = animator:LoadAnimation(animation)
				state.walk.Priority = Priority.Movement
				state.walk.Looped = true
				state.stance = track(model, if model:GetAttribute("FlowKind") == "Heavy" then "HeavyStance" else "FightStance")
			end
			if model:GetAttribute("FlowWorn") and not state.worn then
				-- Nearly done: bent over, holding himself, dragging a leg.
				state.worn = true
				if state.stance then
					state.stance:Stop(0.4)
				end
				state.stance = track(model, "HeavyWorn")
				local limp = track(model, "InjuredWalk")
				if limp then
					state.walk:Stop(0.3)
					state.walk, state.pace = limp, 9.6 -- made for 8 studs a second, and he's bigger
					limp.Priority, limp.Looped = Priority.Movement, true
				end
			end
			local moved = if state.last then (root.Position - state.last) * FLAT / math.max(dt, 1 / 240) else Vector3.zero
			state.last = root.Position
			state.speed = (state.speed or 0) + (math.min(moved.Magnitude, 20) - (state.speed or 0)) * math.min(dt * 10, 1)
			local forward = if moved:Dot(root.CFrame.LookVector) < -0.5 then -1 else 1
			if state.speed > 1.5 then
				if not state.walk.IsPlaying then
					state.walk:Play(0.15)
				end
				state.walk:AdjustSpeed(forward * state.speed / (state.pace or 14.5))
			elseif state.walk.IsPlaying then
				state.walk:Stop(0.2)
			end
			if state.stance and not state.stance.IsPlaying then
				state.stance:Play(0.2)
			end
			if model:GetAttribute("FlowKind") == "Blocker" then
				if not state.block then
					state.block = track(model, "BlockMove") -- no legs: the walk shows
					state.block.Priority = Priority.Action2 -- under the reactions
				end
				local guarding = model:GetAttribute("FlowGuarded") == true
				if guarding ~= state.block.IsPlaying then
					if guarding then
						state.block:Play(0.15)
					else
						state.block:Stop(0.1)
					end
				end
			end
		end
	end
	-- Fists up and facing the nearest of them while you stand still.
	local character, humanoid, root = parts()
	if root then
		local stance = track(character, "FightStance")
		local still = humanoid.MoveDirection.Magnitude < 0.1
		if stance and still and not stance.IsPlaying then
			stance:Play(0.2)
		elseif stance and not still and stance.IsPlaying then
			stance:Stop(0.15)
		end
		if still and not busy then
			local nearest, best
			for model in enemies do
				local other = model.PrimaryPart
				local away = other and up(model) and (other.Position - root.Position).Magnitude
				if away and away < 20 and (not best or away < best) then
					nearest, best = other, away
				end
			end
			local way = nearest and flat(nearest.Position - root.Position)
			if way then
				root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + way), 1 - math.exp(-dt * 8))
			end
		end
	end
	local function called(action) -- in a sentence the buttons have names, not shapes
		return if Controls.onPad() then Controls.padName(Controls.pads(action)[1]) else Controls.hint(action)
	end
	help.TextTransparency = math.clamp((os.clock() - helpSince - 9) / 1.5, 0, 1)
	help.Text = string.format("%s strike  ·  %s grab  ·  %s kick  ·  %s counter, once per attacker  ·  %s dodge  ·  %s end",
		called("Punch"), called("Grab"), if Controls.onPad() then "L1" else "C", if Controls.onPad() then "Triangle" else "RMB", called("Dodge"), if Controls.onPad() then "D-pad up" else "J")
end)

-- After the game's camera: a wider shot for a crowd, a kick when hits land,
-- and you face where you go rather than where the camera looks.
RunService:BindToRenderStep("FlowFightCamera", Enum.RenderPriority.Camera.Value + 3, function(dt)
	if not on then
		return
	end
	settings.RotationType = Enum.RotationType.MovementRelative
	local camera = workspace.CurrentCamera
	dt = math.min(dt, 1 / 30)
	local calm = if player:GetAttribute("NoShake") then 0 else 1
	shake *= math.exp(-dt * 8)
	punch *= math.exp(-dt * 9)
	zoom += (zoomGoal - zoom) * (1 - math.exp(-dt * zoomRate))
	-- Springs: knocked, then settling back.
	kickSpeed += (kick * -260 - kickSpeed * 21) * dt
	kick += kickSpeed * dt
	rollSpeed += (roll * -240 - rollSpeed * 17) * dt
	roll += rollSpeed * dt
	-- Drift towards whoever you're fighting.
	local _, _, root = parts()
	local goal = Vector3.zero
	if root and leanTo and leanTo.Parent then
		goal = (leanTo.Position - root.Position) * FLAT * 0.3
		if goal.Magnitude > 3 then
			goal = goal.Unit * 3
		end
	end
	lean = lean:Lerp(goal, 1 - math.exp(-dt * 5))

	local from = camera.CFrame.Position
	local move = lean + kick * calm - camera.CFrame.LookVector * C.CAMERA_BACK
	local wall = if move.Magnitude > 0.05 then workspace:Raycast(from, move + move.Unit * 0.5, ray) else nil
	if wall then
		move = move.Unit * math.max(wall.Distance - 0.5, 0)
	end
	local t = os.clock() * 20
	local s = shake * calm
	camera.CFrame = (camera.CFrame + move)
		* CFrame.Angles(math.noise(t, 1.7) * s * 0.035, math.noise(t, 9.2) * s * 0.035, math.noise(t, 5.4) * s * 0.03 + roll * calm)
	camera.FieldOfView -= zoom + 5 * punch
end)

-- For testing from the command bar.
local function holdingNow()
	return held and held.Name
end
local push = press
_G.FlowFight = function(press, held, way)
	forceWay = way
	if press == "strike" then
		task.spawn(push, nil)
	elseif press == "break" then
		task.spawn(push, "Break")
	elseif press == "knockout" then
		task.spawn(push, "Knockout")
	elseif press == "grab" then
		task.spawn(push, "Grab")
	elseif press == "dodge" then
		task.spawn(dodge)
	elseif press == "catch" then
		holding = held == true
		task.spawn(catch)
	end
	if press == "force" then
		forceKnockout = held
	elseif press == "forcewall" then
		feel.forceWall = held
	elseif press == "ready" then
		setStreak(math.max(streak, spent + C.KNOCKOUT_AT))
	end
	return { on = on, busy = busy, chain = chain, streak = streak, action = action, answered = #answered, caught = caught ~= nil, held = holdingNow(), last = lastIndex, landedAt = landedAt, finales = feel.finales, plain = feel.plain, closes = feel.closes, pairs = feel.pairs, sharp = os.clock() < feel.sharpUntil, wall = feel.lastWall }
end
