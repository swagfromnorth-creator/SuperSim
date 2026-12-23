--!strict
-- Flying: take off, hover, fly where you look, land. The buttons are in
-- ReplicatedStorage.Controls, the handling in ReplicatedStorage.Flight and the
-- clips in ServerStorage.FlightMoves.
-- Anyone can fly for now, published game too. It becomes a real power later.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")


local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local Flight = require(ReplicatedStorage:WaitForChild("Flight"))
local Combat = ReplicatedStorage:WaitForChild("Combat")
local MoveTracks = require(Combat:WaitForChild("MoveTracks"))
local Art = require(ReplicatedStorage:WaitForChild("HudArt"))
local Effects = require(ReplicatedStorage:WaitForChild("Effects"))
local FlightEffects = require(ReplicatedStorage:WaitForChild("FlightEffects"))
require(ReplicatedStorage:WaitForChild("Clouds")).start()
local Sounds = require(ReplicatedStorage:WaitForChild("Sounds"))
local Concussion = require(ReplicatedStorage:WaitForChild("Concussion"))

local player = Players.LocalPlayer

local LAUNCH_AT, TAKEOFF_TIME, LAUNCH_SPEED = 0.4, 0.9, 30
-- Off a run: hold Cross / Space this long to leap into flight.
local LEAP_SPEED, LEAP_HOLD = 18, 0.15 -- LEAP_SPEED: faster than walking (16)
local STAND = 3 -- studs from the root down to the soles
local LEVEL = math.rad(10) -- looking this close to level flies level
-- What can't be done in the air.
local BLOCKED = { "Punch", "Heavy", "Grab", "Kick", "Run", "Pockets", "Interact", "Focus" }

type Trip = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	push: LinearVelocity,
	turn: AlignOrientation,
	attachment: Attachment,
	velocity: Vector3,
	began: number,
	dropping: boolean,
	yaw: number,
	lean: number,
	bank: number,
	clip: string,
	brakeUntil: number,
	boost: number, -- 0 to 1, how hard Boost is held
	burstUntil: number,
	bumpUntil: number,
	run: Vector3, -- speed along the ground at takeoff, zero from standing
}

local trip: Trip? = nil
local blow: ((number, Vector3, number) -> ())? = nil -- the wind while flying (Effects)
local calm: (() -> ())? = nil
local stir: ((number, Vector3, number) -> ())? = nil -- cone, sky trail and street wake (FlightEffects)
local settle: (() -> ())? = nil
local gust: ((number, number) -> ())? = nil -- the sound of it (Sounds)
local hush: (() -> ())? = nil
local lastTurn = 0
local boomed, launched = false, false
local landingUntil = 0

---------------------------------------------------------------- hint
local lastDown = 0 -- when Descend was last tapped on a pad
local MaskUI = require(ReplicatedStorage:WaitForChild("MaskUI")) :: any
local gui = MaskUI.screen("FlightHint")
gui.Enabled = false
local hintRow = MaskUI.row(gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.94, 0) }, 10)
MaskUI.fit(hintRow)
local hintWords: { [string]: any } = {}
for i, one in { { "Boost", "Boost" }, { "Rise", "Up" }, { "Descend", "Down" }, { "Fly", "Land" } } do
	local key = MaskUI.key(hintRow, one[1], { LayoutOrder = i * 2 })
	local text = MaskUI.label(hintRow, { LayoutOrder = i * 2 + 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), TextSize = 26, Text = one[2] })
	MaskUI.make("UIPadding", text, { PaddingRight = UDim.new(0, 24) })
	hintWords[one[1]] = { key = key, text = text }
end

local function writeHint() -- on a pad, Down twice drops you
	local pad = Controls.onPad()
	hintWords.Descend.text.Text = if pad then "Down, twice to drop" else "Down"
	hintWords.Fly.key.Visible, hintWords.Fly.text.Visible = not pad, not pad
end

-- Only the first few flights of a visit, and only for a moment.
local HINT_FOR, HINT_FLIGHTS = 7, 3
local flights = 0
local function showHint(on: boolean)
	gui.Enabled = false
	if on then
		flights += 1
		local mine = flights
		if mine <= HINT_FLIGHTS then
			gui.Enabled = true
			task.delay(HINT_FOR, function()
				if flights == mine then
					gui.Enabled = false
				end
			end)
		end
	end
end

---------------------------------------------------------------- clips
local function track(humanoid: Humanoid, name: string): AnimationTrack?
	return MoveTracks.get(humanoid, name)
end

local function show(t: Trip, clip: string, fade: number?)
	if t.clip == clip then
		return
	end
	local old = if t.clip ~= "" then track(t.humanoid, t.clip) else nil
	if old then
		old:Stop(fade or 0.3)
	end
	t.clip = clip
	local new = track(t.humanoid, clip)
	if new then
		new:Play(fade or 0.3)
	end
end

local function held(action: string): boolean
	if UserInputService:GetFocusedTextBox() or Controls.inMenu() then
		return false
	end
	for _, key in Controls.keys(action) do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	for _, button in Controls.pads(action) do
		if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, button) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- start and stop
local function bind(on: boolean)
	if on then
		local inputs = Controls.inputs("Rise", "Descend", table.unpack(BLOCKED))
		ContextActionService:BindActionAtPriority("FlightHold", function(_, state, input)
			-- Down twice on a pad: stop flying and drop (V does it on a keyboard).
			if state == Enum.UserInputState.Begin and Controls.isPadInput("Descend", input) then
				local t = trip
				if t and os.clock() - lastDown < Controls.TWICE and os.clock() - t.began > TAKEOFF_TIME then
					t.dropping = not t.dropping
					t.brakeUntil = 0
					lastDown = 0
				else
					lastDown = os.clock()
				end
			end
			return Enum.ContextActionResult.Sink
		end, false, 4000, table.unpack(inputs))
	else
		ContextActionService:UnbindAction("FlightHold")
	end
	ProximityPromptService.Enabled = not on
	showHint(on)
	writeHint()
end

-- Lets go of the body. Does not play a landing.
-- Roblox's own footsteps keep playing in the air, so they're silent during a flight.
local steps: Sound?, stepVolume = nil, 0
local function footsteps(on: boolean, root: BasePart?)
	if steps then
		steps.Volume = stepVolume
		steps = nil
	end
	local sound = if not on and root then root:FindFirstChild("Running") else nil
	if sound and sound:IsA("Sound") then
		steps, stepVolume = sound, sound.Volume
		sound.Volume = 0
	end
end

local function finish()
	local t = trip
	if not t then
		return
	end
	trip = nil
	if calm then
		calm()
		calm, blow = nil, nil
	end
	if settle then
		settle()
		settle, stir = nil, nil
	end
	if hush then
		hush()
		hush, gust = nil, nil
	end
	if t.clip ~= "" then
		local playing = track(t.humanoid, t.clip)
		if playing then
			playing:Stop(0.15)
		end
	end
	t.push:Destroy()
	t.turn:Destroy()
	t.attachment:Destroy()
	t.humanoid.PlatformStand = false
	t.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	t.character:SetAttribute("Flying", nil)
	footsteps(true)
	bind(false)
end

local function land(hard: boolean, floor: number, speed: number)
	local t = trip
	if not t then
		return
	end
	local humanoid, root = t.humanoid, t.root
	local facing = CFrame.Angles(0, t.yaw, 0)
	finish()
	root.CFrame = facing + Vector3.new(root.Position.X, floor + STAND, root.Position.Z)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	local clip = track(humanoid, if hard then "FlyLandHard" else "FlyLandSoft")
	local length = if hard then 1.35 else 0.65
	if clip then
		clip:Play(0.1)
	end
	-- The floor gives as the fist comes down, more the faster you fell.
	local at = Vector3.new(root.Position.X, floor + 0.5, root.Position.Z)
	local size = if not hard then 0 elseif speed < 62 then 1 elseif speed < 88 then 2 else 3
	task.delay(if hard then 0.09 else 0, Effects.landing, at, size)
	-- Feet stay planted through the landing.
	local speed = humanoid.WalkSpeed
	humanoid.WalkSpeed = 0
	landingUntil = os.clock() + length
	task.delay(length, function()
		if humanoid.WalkSpeed == 0 then
			humanoid.WalkSpeed = speed
		end
	end)
end

local function takeOff()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not humanoid or not root then
		return
	end
	-- Not while dead, sat, busy, carrying something, or held still by a move.
	if humanoid.Health <= 0 or humanoid.Sit or humanoid.WalkSpeed <= 0 or humanoid.RigType ~= Enum.HumanoidRigType.R6
		or player:GetAttribute("Busy") or character:GetAttribute("Carrying") or player:GetAttribute("Creating") or os.clock() < landingUntil then
		return
	end
	local going = root.AssemblyLinearVelocity
	local run = Vector3.new(going.X, 0, going.Z)
	local leap = run.Magnitude >= LEAP_SPEED
	MoveTracks.stopAll(humanoid)

	local attachment = Instance.new("Attachment")
	attachment.Name = "FlightAttachment"
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.MaxForce = 1e6
	push.VectorVelocity = if leap then going else Vector3.zero
	push.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.MaxTorque = 1e6
	turn.Responsiveness = 30
	turn.CFrame = root.CFrame.Rotation
	turn.Parent = root
	humanoid.PlatformStand = true

	local look = root.CFrame.LookVector
	local t: Trip = {
		character = character, humanoid = humanoid, root = root,
		push = push, turn = turn, attachment = attachment,
		velocity = if leap then going else Vector3.zero, began = os.clock(), dropping = false,
		yaw = math.atan2(-look.X, -look.Z), lean = 0, bank = 0, clip = "", brakeUntil = 0,
		boost = 0, burstUntil = 0, bumpUntil = 0,
		run = if leap then run else Vector3.zero,
	}
	trip = t
	character:SetAttribute("Flying", true)
	footsteps(false, root)
	blow, calm = Effects.wind(character)
	stir, settle = FlightEffects.start(character)
	gust, hush = Sounds.wind(root)
	boomed, launched = false, false
	bind(true)
	show(t, "FlyTakeoff", 0.1)
	if leap or humanoid.FloorMaterial == Enum.Material.Air then
		-- Running, or already off the ground (the first tap jumps): no crouch.
		t.began -= LAUNCH_AT
		local clip = track(humanoid, "FlyTakeoff")
		if clip then
			clip.TimePosition = LAUNCH_AT
		end
	end
end

---------------------------------------------------------------- flying
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
ground.RespectCanCollide = true

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- The stick or WASD: x right, z back. Read directly, since walking is off
-- while you're in the air.
local function moveVector(): Vector3
	if UserInputService:GetFocusedTextBox() then
		return Vector3.zero
	end
	local function down(...: Enum.KeyCode): number
		for _, key in { ... } do
			if UserInputService:IsKeyDown(key) then
				return 1
			end
		end
		return 0
	end
	local x = down(Enum.KeyCode.D, Enum.KeyCode.Right) - down(Enum.KeyCode.A, Enum.KeyCode.Left)
	local z = down(Enum.KeyCode.S, Enum.KeyCode.Down) - down(Enum.KeyCode.W, Enum.KeyCode.Up)
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if table.find(Controls.pads("Move"), input.KeyCode) and input.Position.Magnitude > Controls.DEADZONE then
			x += input.Position.X
			z -= input.Position.Y
		end
	end
	return Vector3.new(x, 0, z)
end

-- How hard Boost is held: the trigger's travel, or all the way for Shift.
local function boosting(): number
	if UserInputService:GetFocusedTextBox() then
		return 0
	end
	for _, key in Controls.keys("Boost") do
		if UserInputService:IsKeyDown(key) then
			return 1
		end
	end
	local amount = 0
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if table.find(Controls.pads("Boost"), input.KeyCode) and input.Position.Z > 0.1 then
			amount = math.max(amount, input.Position.Z)
		end
	end
	return amount
end

---------------------------------------------------------------- walls
local smashEvent = ReplicatedStorage:WaitForChild("FlightSmash") :: RemoteEvent

local function breakable(part: BasePart): boolean
	return CollectionService:HasTag(part, "Destroyable") and not CollectionService:HasTag(part, "Ground")
end

-- Lets your own body through while the server is still breaking the wall.
local function passThrough(point: Vector3)
	for _, part in workspace:GetPartBoundsInRadius(point, Flight.SMASH_RADIUS + 1) do
		if part.CanCollide and breakable(part) then
			part.CanCollide = false
			task.delay(1.2, function()
				if part.Parent then
					part.CanCollide = true
				end
			end)
		end
	end
end

local ahead = RaycastParams.new()
ahead.FilterType = Enum.RaycastFilterType.Exclude
ahead.RespectCanCollide = true

-- Looks along the way you're going and breaks through, or bounces off.
local function walls(t: Trip, real: Vector3)
	local speed = math.max(real.Magnitude, t.velocity.Magnitude)
	if speed < Flight.BUMP_SPEED or os.clock() < t.bumpUntil then
		return
	end
	local way = t.velocity.Unit
	local ignore: { Instance } = { t.character }
	local hit: RaycastResult? = nil
	for _ = 1, 4 do
		ahead.FilterDescendantsInstances = ignore
		hit = workspace:Spherecast(t.root.Position, 1.5, way * (speed * 0.12 + 3), ahead)
		local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, model) -- people aren't walls
			hit = nil
		else
			break
		end
	end
	if not hit then
		return
	end
	local part = hit.Instance :: BasePart
	if speed >= Flight.SMASH_SPEED and breakable(part) then
		smashEvent:FireServer(hit.Position, way)
		Effects.wall(hit.Position, way, part, math.clamp(speed / Flight.BOOST, 0.6, 1.2))
		passThrough(hit.Position + way)
		t.velocity *= Flight.SMASH_KEEPS
		t.burstUntil = os.clock() + 0.6
		player:SetAttribute("SmashAt", os.clock())
		if part.Material ~= Enum.Material.Glass then
			Concussion.hit(0.35) -- through it, but you feel it
		end
	elseif hit.Distance < speed * 0.04 + 1.5 and -way:Dot(hit.Normal) > 0.6 and hit.Normal.Y < 0.5 then
		-- Head on into something that won't break.
		Effects.bump(hit.Position, hit.Normal, part)
		Concussion.hit(math.clamp(0.4 + (speed - Flight.BUMP_SPEED) / 60, 0.45, 1))
		t.velocity = hit.Normal * math.min(speed * 0.35, 25)
		t.bumpUntil = os.clock() + 0.8
		t.burstUntil = 0
	end
end

-- Where the stick and buttons are asking you to go.
local function wanted(t: Trip): Vector3
	local camera = workspace.CurrentCamera
	local move = moveVector()
	local x, y, z = camera.CFrame:ToEulerAnglesYXZ()
	local pitch = math.sign(x) * math.max(math.abs(x) - LEVEL, 0) * 1.2
	local aim = CFrame.Angles(0, y, 0) * CFrame.Angles(math.clamp(pitch, -1.3, 1.3), 0, 0)
	local way = aim:VectorToWorldSpace(Vector3.new(move.X, 0, move.Z))
	if way.Magnitude > 1 then
		way = way.Unit
	end
	local target = way * Flight.CRUISE
	if t.boost > 0 then
		-- Boost goes where you look, unless the stick says otherwise.
		local forward = if way.Magnitude > 0.1 then way.Unit else aim.LookVector
		target = forward * (Flight.CRUISE + (Flight.BOOST - Flight.CRUISE) * t.boost)
	end
	if held("Rise") then
		target += Vector3.yAxis * Flight.CLIMB
	end
	if held("Descend") then
		target -= Vector3.yAxis * Flight.CLIMB
	end
	if t.root.Position.Y > Flight.CEILING then
		target = Vector3.new(target.X, math.min(target.Y, 0), target.Z)
	end
	return target
end

local function step(dt: number)
	local t = trip
	if not t then
		return
	end
	local humanoid, root = t.humanoid, t.root
	if not root.Parent or humanoid.Health <= 0 or player:GetAttribute("Busy") then
		finish()
		return
	end
	humanoid.PlatformStand = true

	ground.FilterDescendantsInstances = { t.character }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), ground)
	local height = if hit then root.Position.Y - hit.Position.Y - STAND else 57
	local age = os.clock() - t.began
	local previous = t.velocity
	-- What the body is really doing: a wall or ceiling may be stopping it.
	local real = root.AssemblyLinearVelocity
	if age >= TAKEOFF_TIME and os.clock() >= t.bumpUntil and (t.velocity - real).Magnitude > 18 then
		t.velocity = real
	end

	if age < LAUNCH_AT then
		t.velocity = Vector3.zero -- crouching, feet on the ground
	elseif age < TAKEOFF_TIME then
		t.velocity = t.velocity:Lerp(t.run * 1.5 + Vector3.yAxis * LAUNCH_SPEED, 1 - math.exp(-dt * 12))
	elseif t.dropping then
		t.velocity = t.velocity:Lerp(Vector3.new(0, -Flight.DROP, 0), 1 - math.exp(-dt * 2.5))
	elseif os.clock() < t.bumpUntil then
		t.velocity = t.velocity:Lerp(Vector3.zero, 1 - math.exp(-dt * 3)) -- reeling
	else
		t.boost = boosting()
		local target = wanted(t)
		local grip = if t.boost > 0 then Flight.BOOST_ACCEL elseif target.Magnitude > 1 then Flight.ACCEL else Flight.DRIFT
		t.velocity = t.velocity:Lerp(target, 1 - math.exp(-dt * grip))
		-- Hands off at speed: throw the legs forward.
		if target.Magnitude < 1 and previous.Magnitude > 26 and t.clip == "FlyCruise" then
			t.brakeUntil = os.clock() + 0.9
		end
	end

	if age >= TAKEOFF_TIME and not t.dropping and t.velocity.Magnitude > 1 then
		walls(t, real)
	end

	-- Touching down.
	local velocity = t.velocity
	if age >= TAKEOFF_TIME and hit and velocity.Y < -1 and height <= math.max(0.4, -velocity.Y * dt * 2) then
		land(-velocity.Y >= Flight.HARD_LANDING, hit.Position.Y, -velocity.Y)
		return
	end
	-- Ease gently onto the ground unless coming in fast.
	local out = velocity
	if not t.dropping and out.Y < 0 and hit and height < 6 then
		out = Vector3.new(out.X, math.max(out.Y, -(6 + height * 3)), out.Z)
	end
	t.push.VectorVelocity = out

	-- Body: face the way you're going, lean into it, bank into turns.
	local moving = if age < TAKEOFF_TIME then velocity else real
	local flat = Vector3.new(moving.X, 0, moving.Z)
	local look = workspace.CurrentCamera.CFrame.LookVector
	local heading = if flat.Magnitude > 6 then math.atan2(-flat.X, -flat.Z)
		elseif age >= TAKEOFF_TIME then math.atan2(-look.X, -look.Z)
		else t.yaw
	if os.clock() < t.bumpUntil then
		heading = t.yaw -- knocked back, still facing the wall
	end
	local turnBy = wrap(heading - t.yaw) * (1 - math.exp(-dt * 6))
	t.yaw += turnBy
	local pace = math.clamp(flat.Magnitude / Flight.CRUISE, 0, 1)
	local elevation = math.atan2(moving.Y, math.max(flat.Magnitude, 0.01))
	local rush = math.clamp((flat.Magnitude - Flight.CRUISE) / (Flight.BOOST - Flight.CRUISE), 0, 1)
	local lean = pace * math.clamp(math.rad(90) - elevation, 0, math.rad(130)) * (0.8 + 0.13 * rush)
	if os.clock() < t.bumpUntil then
		lean = math.rad(20)
	end
	if t.clip == "FlyBrake" then
		lean = math.rad(-12)
	end
	lean *= math.clamp(height / 6, 0, 1)
	local bank = math.clamp(turnBy / math.max(dt, 1e-3) * 0.25, -0.6, 0.6) * pace
	t.lean += (lean - t.lean) * (1 - math.exp(-dt * 5))
	t.bank += (bank - t.bank) * (1 - math.exp(-dt * 5))
	t.turn.CFrame = CFrame.Angles(0, t.yaw, 0) * CFrame.Angles(-t.lean, 0, t.bank)

	-- What the air and the ground do about it.
	if age >= LAUNCH_AT and not launched then
		launched = true
		Sounds.play("TakeOff", root)
		if height < 5 then
			Effects.takeoff(root.Position)
		end
	end
	if blow and age >= TAKEOFF_TIME then
		blow(dt, real, height)
	end
	if stir and age >= TAKEOFF_TIME then
		stir(dt, real, height)
	end
	if gust and age >= TAKEOFF_TIME then
		gust(dt, real.Magnitude)
	end
	-- A sharp turn at speed.
	if math.abs(turnBy) / math.max(dt, 1e-3) > 1.8 and flat.Magnitude > 30 and os.clock() - lastTurn > 1.2 then
		lastTurn = os.clock()
		Sounds.play("FlyTurn", root)
	end
	if t.boost > 0.5 and real.Magnitude > 62 then
		if not boomed then
			boomed = true
			Effects.boom(root.Position, real)
			Sounds.play("Boost", root)
		end
	elseif real.Magnitude < 48 then
		boomed = false
	end

	-- Which clip.
	if age >= TAKEOFF_TIME then
		if t.dropping then
			show(t, "FlyDescend")
		elseif os.clock() < t.bumpUntil then
			show(t, "FlyBump", 0.08)
		elseif os.clock() < t.burstUntil then
			show(t, "FlyBurst", 0.08)
		elseif moving.Magnitude > 65 then
			show(t, "FlyBoost", 0.2)
		elseif os.clock() < t.brakeUntil then
			show(t, "FlyBrake", 0.1)
		elseif flat.Magnitude > 16 then
			show(t, "FlyCruise")
		elseif moving.Y > 9 then
			show(t, "FlyRise")
		elseif moving.Y < -9 then
			show(t, "FlyDescend")
		else
			show(t, "FlyHover")
		end
	end
end

RunService.Heartbeat:Connect(step)

-- Is Cross / Space a dodge right now (locked on, or in the new fight)?
local function dodging(): boolean
	return player:GetAttribute("LockedOn") == true
		or next(ContextActionService:GetBoundActionInfo("Dodge")) ~= nil
		or next(ContextActionService:GetBoundActionInfo("FlowDodge")) ~= nil
end

-- Running: hold Cross (Space) and you leap straight into flight, keeping your
-- speed. There is no plain jump in the game. Only watches the button, so the
-- double tap still works as before.
UserInputService.InputBegan:Connect(function(input)
	if not Controls.is("Rise", input) or Controls.inMenu() or trip or GuiService.SelectedObject ~= nil or UserInputService:GetFocusedTextBox() or dodging() then
		return
	end
	local pressed = os.clock()
	while os.clock() - pressed < LEAP_HOLD do
		RunService.Heartbeat:Wait()
		if trip or not held("Rise") then
			return
		end
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if root and not dodging() and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude >= LEAP_SPEED then
		takeOff()
	end
end)

local lastTap = 0
ContextActionService:BindActionAtPriority("Fly", function(_, state, input)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	-- On a pad it takes two quick taps. The first still jumps.
	if Controls.isPadInput("Fly", input) then
		if GuiService.SelectedObject ~= nil then
			return Enum.ContextActionResult.Pass
		end
		if os.clock() - lastTap > Controls.TWICE then
			lastTap = os.clock()
			return Enum.ContextActionResult.Pass
		end
		lastTap = 0
	end
	local t = trip
	if not t then
		takeOff()
	elseif os.clock() - t.began > TAKEOFF_TIME then
		t.dropping = not t.dropping
		t.brakeUntil = 0
	end
	return Enum.ContextActionResult.Sink
end, false, 2500, table.unpack(Controls.inputs("Fly")))

Controls.watchDevice(writeHint)
-- Getting hit knocks you out of the air.
;(Combat:WaitForChild("Hurt") :: RemoteEvent).OnClientEvent:Connect(finish)
player.CharacterRemoving:Connect(finish)
