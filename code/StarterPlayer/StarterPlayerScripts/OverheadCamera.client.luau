--!strict
-- The game's camera. It works like a camera operator: it picks a "shot" for
-- what you're doing and glides smoothly between shots.
--   explore  the everyday shot: a little overhead, over the right shoulder
--   idle     standing still a while: eases in, lower and closer
--   run      running: pulls out, rises and widens
--   fight    swinging or being hit: drops low and swings to the side so you
--            and whoever you're fighting are both in frame
--   talk     focusing on someone (hold right mouse): close over the shoulder
--   lock     locked on in a fight (L2 / right mouse while fighting): low,
--            behind you and a little to the side, both of you in frame;
--            tighter the hotter the fight (Combat.Fight heat)
--   gym      training: a side-on shot of the lift
--   air      jumping or falling: lifts up and out
--   fly      flying: low behind you so you can look up, wider the faster you go
-- Shift-lock style: the cursor is locked and you face where the camera looks.
-- Press Left Alt to unlock the camera (free cursor, camera stays put); press
-- it again to lock. Scroll zooms; controllers look with the right stick and
-- click it (R3) to step through three zoom distances.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Controls = require(ReplicatedStorage:WaitForChild("Controls")) -- which button does what
local settings = UserSettings():GetService("UserGameSettings")

---------------------------------------------------------------- shots
-- far: times your zoom. tilt: degrees added to the look-down angle (positive
-- = lower, flatter). side: studs over the shoulder. lift: studs the aim point
-- rises. fov: field of view. speed: how fast the camera settles into it.
type Shot = { far: number, tilt: number, side: number, lift: number, fov: number, speed: number }
local SHOTS: { [string]: Shot } = {
	explore = { far = 1.00, tilt = 0, side = 1.6, lift = 2.2, fov = 70, speed = 2.2 },
	idle = { far = 0.82, tilt = 7, side = 1.9, lift = 2.0, fov = 64, speed = 0.6 },
	run = { far = 1.38, tilt = -5, side = 1.0, lift = 2.6, fov = 82, speed = 1.8 },
	fight = { far = 0.88, tilt = 16, side = 3.4, lift = 1.7, fov = 74, speed = 3.0 },
	talk = { far = 0.52, tilt = 20, side = 2.3, lift = 2.5, fov = 58, speed = 2.6 },
	lock = { far = 0.78, tilt = 14, side = 2.6, lift = 1.9, fov = 74, speed = 3.5 },
	gym = { far = 0.80, tilt = 15, side = 0.0, lift = 1.9, fov = 62, speed = 1.6 },
	air = { far = 1.22, tilt = -6, side = 1.3, lift = 2.8, fov = 76, speed = 2.0 },
	fly = { far = 1.05, tilt = 0, side = 0.8, lift = 2.0, fov = 72, speed = 2.5 },
}
local IDLE_AFTER = 5 -- seconds standing still before the idle shot
local CollectionService = game:GetService("CollectionService")
local GYM_TAGS = { "Barbell", "Treadmill", "HeavyBag", "Bed" }
local GYM_ANGLE = 60 -- degrees round from straight behind you
local FIGHT_FOR = 3.5 -- seconds after the last swing or hit
local FIGHT_REACH = 18 -- studs: who counts as your opponent
local SIDE_ANGLE = math.rad(55) -- how far round to the side the fight shot swings
local HANDS_OFF = 1.2 -- seconds after you turn the camera before a shot steers it
local LOCK_ANGLE = math.rad(18) -- how far round from straight behind you the lock shot sits
local Fight = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Fight"))

---------------------------------------------------------------- tuning
local PITCH = math.rad(-28)
local PITCH_MIN, PITCH_MAX = math.rad(-72), math.rad(-6)
-- In the air you can look right up and down.
local FLY_PITCH, FLY_PITCH_MIN, FLY_PITCH_MAX = math.rad(-8), math.rad(-70), math.rad(65)
local FLY_FAST = 110 -- speed that gives the full pull-back
local wasFlying = false
local DISTANCE, DISTANCE_MIN, DISTANCE_MAX = 16, 8, 32
local ZOOM_STEP = 2.5
local MOUSE_SPEED = 0.0035
local STICK_SPEED = 3.2
local TOUCH_SPEED = 0.006
local FOLLOW = 9 -- how tightly the aim point follows
local LEAD = 0.08 -- seconds of movement it looks ahead
local LEAN = math.rad(2.5) -- roll when strafing
local LOCKED_ICON = "rbxasset://textures/MouseLockedCursor.png"

---------------------------------------------------------------- state
local yaw, pitch = 0, PITCH
local zoom, wantZoom = DISTANCE, DISTANCE
local aim: Vector3? = nil
local cur = table.clone(SHOTS.explore) :: any -- the blend actually on screen
local shotName = "explore"
local lean, shake = 0, 0
local stick = Vector2.zero
local unlocked = false
local lockedAt = math.huge
local turnedAt = -math.huge -- last time the player turned the camera themselves
local stillSince = os.clock()
local walkSpeed = game:GetService("StarterPlayer").CharacterWalkSpeed

local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character, humanoid, humanoid and humanoid.RootPart
end

local function yawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

local function turnTowards(from: number, to: number, alpha: number): number
	local d = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + d * alpha
end

local function freeCursor(): boolean
	return unlocked or Controls.inMenu() or UserInputService:GetFocusedTextBox() ~= nil
end

local function spawned(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if root then
		yaw, pitch, aim = yawOf(root.CFrame.LookVector), PITCH, nil
		cur = table.clone(SHOTS.explore)
	end
end
player.CharacterAdded:Connect(spawned)
if player.Character then
	task.spawn(spawned, player.Character)
end

---------------------------------------------------------------- unlock hint
-- A small note bottom right while the camera is unlocked.
local Art = require(ReplicatedStorage:WaitForChild("HudArt"))
local hintGui = Art.make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "CameraHint", ResetOnSpawn = false })
local hint = Art.worldText(hintGui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(320, 22) },
	{ FontFace = (require(ReplicatedStorage:WaitForChild("MaskUI")) :: any).BOLD, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Text = "Camera unlocked. Alt locks it", TextTransparency = 1 })

local function setUnlocked(value: boolean)
	unlocked = value
	TweenService:Create(hint, TweenInfo.new(0.25), { TextTransparency = if value then 0 else 1 }):Play()
end

-- Out of the menu, the camera always starts locked.
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	setUnlocked(false)
end)

---------------------------------------------------------------- input
UserInputService.InputBegan:Connect(function(input, processed)
	if Controls.inMenu() then
		return
	elseif Controls.isKeyInput("UnlockCamera", input) and not UserInputService:GetFocusedTextBox() then
		setUnlocked(not unlocked)
	elseif Controls.isPadInput("Zoom", input) and not processed then
		local nextZoom = Controls.ZOOMS[1]
		for _, distance in Controls.ZOOMS do
			if distance > wantZoom + 0.1 then
				nextZoom = distance
				break
			end
		end
		wantZoom = nextZoom
	end
end)

UserInputService.InputChanged:Connect(function(input, processed)
	local kind = input.UserInputType
	if Controls.inMenu() then
		stick = Vector2.zero
	elseif kind == Enum.UserInputType.MouseWheel and not processed then
		wantZoom = math.clamp(wantZoom - input.Position.Z * ZOOM_STEP, DISTANCE_MIN, DISTANCE_MAX)
	elseif Controls.isPadInput("Look", input) then
		local p = Vector2.new(input.Position.X, input.Position.Y)
		stick = if p.Magnitude > Controls.DEADZONE then p else Vector2.zero
	elseif kind == Enum.UserInputType.Touch and not processed then
		yaw -= input.Delta.X * TOUCH_SPEED
		pitch = math.clamp(pitch - input.Delta.Y * TOUCH_SPEED, PITCH_MIN, PITCH_MAX)
		turnedAt = os.clock()
	end
end)

local hurt = ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Hurt") :: RemoteEvent
-- Landings, takeoffs and boosts shake it too.
require(ReplicatedStorage:WaitForChild("Effects")).jolt:Connect(function(amount: number)
	shake = math.max(shake, amount)
end)
-- Your own hits land: a smaller jolt (bigger for heavies and finishers), and a
-- knockout punches the field of view in for a moment.
local Moves = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Moves"))
local KO_PUNCH, KO_PUNCH_TIME = 10, 0.6 -- degrees narrower, seconds to ease back
local punchUntil = 0
ReplicatedStorage.Combat:WaitForChild("Landed").OnClientEvent:Connect(function(name: any, victim: any)
	local used = if type(name) == "string" then (Moves.all[name] :: any) else nil
	local first = used and used.input and used.input[1]
	local heavy = type(first) == "string" and (string.find(first, "^Heavy") ~= nil or string.find(first, "^Kick") ~= nil)
	shake = math.max(shake, if used and used.shake then used.shake elseif used and used.finisher then 1.0 elseif heavy then 0.6 else 0.35)
end)
-- CombatControls marks a knockout you caused (KOAt) when its slow motion starts.
player:GetAttributeChangedSignal("KOAt"):Connect(function()
	punchUntil = os.clock() + KO_PUNCH_TIME
end)

-- Flying through a wall (FlightControls marks it).
player:GetAttributeChangedSignal("SmashAt"):Connect(function()
	shake = math.max(shake, 1.3)
end)

hurt.OnClientEvent:Connect(function(move: string)
	if move == "Knockdown" then
		shake = math.max(shake, 1.4)
	elseif move ~= "GetUp" and move ~= "GetUpFast" and move ~= "Dazed" then
		shake = math.max(shake, 0.7)
	end
end)

---------------------------------------------------------------- picking the shot
-- The nearest other person in a fight with you: closest within reach,
-- favouring whoever is in front.
local function opponent(root: BasePart, character: Model): BasePart?
	local best, bestScore = nil, math.huge
	for _, model in workspace:GetChildren() do
		if model ~= character and model:IsA("Model") then
			local h = model:FindFirstChildOfClass("Humanoid")
			local r = h and h.Health > 0 and h.RootPart
			if r then
				local offset = r.Position - root.Position
				local d = offset.Magnitude
				if d < FIGHT_REACH then
					local ahead = offset.Unit:Dot(root.CFrame.LookVector)
					local score = d - ahead * 6
					if score < bestScore then
						best, bestScore = r, score
					end
				end
			end
		end
	end
	return best
end

local function pickShot(humanoid: Humanoid, root: BasePart, character: Model, flatSpeed: number): (string, BasePart?)
	local now = os.clock()
	if flatSpeed > 1 then
		stillSince = now
	end
	if character:GetAttribute("Flying") then
		return "fly", nil
	end
	if player:GetAttribute("Focusing") then
		return "talk", nil
	end
	local locked = Fight.locked and Fight.target and Fight.target.PrimaryPart
	if locked then
		return "lock", locked
	end
	if player:GetAttribute("Busy") or character:GetAttribute("Pose") == "Run" then
		return "gym", nil
	end
	local fightAt = player:GetAttribute("FightAt")
	if typeof(fightAt) == "number" and now - fightAt < FIGHT_FOR then
		return "fight", opponent(root, character)
	end
	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Flying or (state == Enum.HumanoidStateType.Jumping) then
		return "air", nil
	end
	if (player:GetAttribute("Running") and flatSpeed > 4) or flatSpeed > walkSpeed + 6 then
		return "run", nil
	end
	if flatSpeed > 1 then
		return "explore", nil
	end
	if now - stillSince > IDLE_AFTER then
		return "idle", nil
	end
	return "explore", nil
end

---------------------------------------------------------------- the camera
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- How far the camera can go before something solid is in the way. People
-- don't block it; walls and buildings do.
local function room(from: Vector3, toward: Vector3, character: Model): number
	if toward.Magnitude < 0.01 then
		return 0
	end
	local ignore: { Instance } = { character }
	if shotName == "gym" then
		-- The machine you're on doesn't push the camera into your head.
		for _, tag in GYM_TAGS do
			for _, machine in CollectionService:GetTagged(tag) do
				table.insert(ignore, machine)
			end
		end
	end
	for _ = 1, 4 do
		params.FilterDescendantsInstances = ignore
		local hit = workspace:Spherecast(from, 0.5, toward, params)
		if not hit then
			return toward.Magnitude
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, model)
		else
			return math.max(hit.Distance - 0.2, 0.5)
		end
	end
	return toward.Magnitude
end

local function ease(dt: number, rate: number): number
	return 1 - math.exp(-dt * rate)
end

local foeNow: BasePart? = nil -- who the fight shot is framing
local TIGHT, TIGHT_LIFT, TIGHT_WIDE = 7, 1.4, 12 -- studs of room, studs up, degrees wider
local SEE_FROM, SEE_GONE = 3.6, 1.8 -- you fade out as the camera gets this close to your head
local seeThrough, wasSeeThrough = 0, 0
local wallPull = math.huge -- eases back out after a wall pulls the camera in

RunService:BindToRenderStep("OverheadCamera", Enum.RenderPriority.Camera.Value, function(dt)
	local character, humanoid, root = parts()
	if not character or not humanoid or not root then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local now = os.clock()

	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local flatSpeed = flat.Magnitude

	-- Which shot, and blend everything towards it.
	local foe: BasePart?
	shotName, foe = pickShot(humanoid, root, character, flatSpeed)
	foeNow = if shotName == "fight" then foe else nil
	local shot = SHOTS[shotName]
	local a = ease(dt, shot.speed)
	for key, value in shot do
		if key ~= "speed" then
			if shotName == "lock" then
				-- Hotter fight, tighter shot.
				if key == "fov" then
					value -= 8 * Fight.heat
				elseif key == "far" then
					value -= 0.1 * Fight.heat
				end
			end
			if shotName == "fly" then
				-- Faster flight, further back and wider.
				local rush = math.clamp(velocity.Magnitude / FLY_FAST, 0, 1)
				if key == "fov" then
					value += 22 * rush
				elseif key == "far" then
					value += 0.45 * rush
				end
			end
			cur[key] += (value - cur[key]) * a
		end
	end

	-- Turning: yours first. A shot only steers when you've left it alone.
	-- Locked on, the stick flicks between targets (Focus), so only tilt is yours.
	if shotName == "lock" then
		pitch += stick.Y * STICK_SPEED * dt * 0.6
		if not freeCursor() then
			pitch -= UserInputService:GetMouseDelta().Y * MOUSE_SPEED * settings.MouseSensitivity
		end
	elseif not freeCursor() and shotName ~= "talk" then
		local sensitivity = settings.MouseSensitivity
		local delta = if now - lockedAt > 0.1 then UserInputService:GetMouseDelta() else Vector2.zero
		if delta.Magnitude > 0.5 or stick.Magnitude > 0 then
			turnedAt = now
		end
		yaw -= delta.X * MOUSE_SPEED * sensitivity
		pitch -= delta.Y * MOUSE_SPEED * sensitivity
		yaw -= stick.X * STICK_SPEED * dt
		pitch += stick.Y * STICK_SPEED * dt * 0.6
	end
	local flying = shotName == "fly"
	if flying ~= wasFlying then
		wasFlying = flying
		pitch = if flying then FLY_PITCH else PITCH
	end
	local lowest = if flying then FLY_PITCH_MIN else PITCH_MIN
	pitch = math.clamp(pitch, lowest, if flying then FLY_PITCH_MAX else PITCH_MAX)

	local steer = now - turnedAt > HANDS_OFF
	if shotName == "talk" then
		-- Behind you, looking at who you're talking to.
		yaw = turnTowards(yaw, yawOf(root.CFrame.LookVector), ease(dt, 5))
	elseif shotName == "lock" and foe then
		-- Behind you, a little to the side, looking past you at them.
		local across = (foe.Position - root.Position) * Vector3.new(1, 0, 1)
		if across.Magnitude > 0.5 then
			yaw = turnTowards(yaw, yawOf(across.Unit) + LOCK_ANGLE, ease(dt, 4))
		end
	elseif shotName == "fight" and foe and steer then
		-- Swing round to the side of the fight so both of you are in frame.
		local across = (foe.Position - root.Position) * Vector3.new(1, 0, 1)
		if across.Magnitude > 0.5 then
			local side = yawOf(across.Unit) + SIDE_ANGLE
			yaw = turnTowards(yaw, side, ease(dt, 2.2))
		end
	elseif shotName == "gym" and steer then
		-- Side on, three-quarters in front, and it settles there.
		yaw = turnTowards(yaw, yawOf(root.CFrame.LookVector) + math.rad(GYM_ANGLE), ease(dt, 3))
	end

	-- The aim point: you (and in a fight, a bit of your opponent), leaning a
	-- little towards where you're going.
	local wanted = root.Position + Vector3.new(0, cur.lift, 0) + flat * LEAD
	if (shotName == "fight" or shotName == "lock") and foe then
		wanted = wanted:Lerp(foe.Position + Vector3.new(0, cur.lift, 0), 0.35)
	end
	aim = if aim and (aim - wanted).Magnitude < 40 then aim:Lerp(wanted, ease(dt, FOLLOW)) else wanted
	local center = aim :: Vector3

	-- Place the camera: your zoom times the shot's, pulled in by walls.
	zoom += (wantZoom - zoom) * ease(dt, 8)
	local distance = zoom * cur.far
	local turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.clamp(pitch + math.rad(cur.tilt), lowest, if flying then FLY_PITCH_MAX else math.rad(-3)), 0, 0)
	local side = turn.RightVector * cur.side
	local shoulder = center + turn.RightVector * math.min(cur.side, room(center, side, character))
	local back = -turn.LookVector * distance
	local reach = room(shoulder, back, character)
	-- Walls pull in at once; it eases back out when they're gone.
	wallPull = if reach < wallPull then reach else wallPull + (reach - wallPull) * ease(dt, 4)
	local eye = shoulder + back.Unit * math.min(distance, wallPull)
	-- Squeezed against a wall: look over you instead of through you, a bit wider.
	local tight = 1 - math.clamp(math.min(distance, wallPull) / TIGHT, 0, 1)
	if tight > 0 then
		local up = Vector3.yAxis * TIGHT_LIFT * tight
		eye += up.Unit * math.min(up.Magnitude, room(eye, up, character))
	end
	local head = character:FindFirstChild("Head") :: BasePart?
	seeThrough = if head then math.clamp((SEE_FROM - (eye - head.Position).Magnitude) / (SEE_FROM - SEE_GONE), 0, 1) else 0

	-- Feel: a lean when strafing, a shake when hit, a bob when running.
	local sideways = flat:Dot(turn.RightVector) / math.max(walkSpeed * 1.5, 1)
	lean += (-math.clamp(sideways, -1, 1) * LEAN - lean) * ease(dt, 4)
	shake *= math.exp(-dt * 7)
	if player:GetAttribute("NoShake") then
		shake = 0
	end
	local t = now
	local jolt = CFrame.Angles(
		math.noise(t * 18, 1.3) * shake * 0.03,
		math.noise(t * 18, 7.1) * shake * 0.03,
		math.noise(t * 18, 4.7) * shake * 0.02
	)
	local running = shotName == "run" and humanoid.FloorMaterial ~= Enum.Material.Air
	local bob = if running then math.sin(t * flatSpeed * 0.55) * 0.07 else 0
	-- Standing still, the camera breathes very slightly, like it's handheld.
	local breathe = if shotName == "idle" then CFrame.Angles(math.noise(t * 0.4, 2.2) * 0.006, math.noise(t * 0.4, 5.5) * 0.008, 0) else CFrame.identity

	local punchLeft = punchUntil - os.clock()
	camera.FieldOfView = cur.fov + TIGHT_WIDE * tight - (if punchLeft > 0 then KO_PUNCH * punchLeft / KO_PUNCH_TIME else 0)
	camera.CFrame = CFrame.new(eye + Vector3.new(0, bob, 0)) * turn * CFrame.Angles(0, 0, lean) * breathe * jolt
	camera.Focus = CFrame.new(center)
end)

-- After the default scripts: lock the mouse and face the camera, unless unlocked.
RunService:BindToRenderStep("OverheadCameraLock", Enum.RenderPriority.Camera.Value + 2, function()
	local free = freeCursor()
	if free then
		lockedAt = math.huge
	elseif lockedAt == math.huge then
		lockedAt = os.clock()
	end
	UserInputService.MouseBehavior = if free then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	UserInputService.MouseIcon = if free then "" else LOCKED_ICON
	-- Unlocked, you walk where you steer instead of facing the camera. In a
	-- fight the camera swings to the side, so you keep facing your opponent.
	local _, humanoid, root = parts()
	local standing = humanoid and not humanoid.PlatformStand and (humanoid:GetState() == Enum.HumanoidStateType.Running or humanoid:GetState() == Enum.HumanoidStateType.RunningNoPhysics)
	if root and root.Parent and root.Parent:GetAttribute("Flying") then
		settings.RotationType = Enum.RotationType.MovementRelative -- flight turns the body
	elseif Fight.locked then
		settings.RotationType = Enum.RotationType.MovementRelative -- Focus keeps you facing them
	elseif foeNow and root and humanoid and humanoid.Health > 0 and standing then
		settings.RotationType = Enum.RotationType.MovementRelative
		local dir = (foeNow.Position - root.Position) * Vector3.new(1, 0, 1)
		if dir.Magnitude > 0.5 then
			local goal = CFrame.lookAt(root.Position, root.Position + dir)
			root.CFrame = root.CFrame:Lerp(goal, 0.25)
		end
	else
		settings.RotationType = if unlocked then Enum.RotationType.MovementRelative else Enum.RotationType.CameraRelative
	end
end)

-- Fades you out when the camera has to be right on top of you.
RunService:BindToRenderStep("OverheadCameraFade", Enum.RenderPriority.Camera.Value + 3, function()
	local character = player.Character
	if not character or (seeThrough == 0 and wasSeeThrough == 0) then
		return
	end
	wasSeeThrough = seeThrough
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			(item :: any).LocalTransparencyModifier = seeThrough
		end
	end
end)

-- For testing: what shot is on.
_G.CameraShot = function()
	return shotName
end
