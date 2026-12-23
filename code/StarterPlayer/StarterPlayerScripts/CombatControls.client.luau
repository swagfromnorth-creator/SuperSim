--!strict
-- Plays the local player's attacks. You keep walking while you punch: a tag
-- (Combat.Tags) slows you by how heavy the punch is (Combat.Moves), and the
-- clip's "<name>Move" version swings the arms over your walking legs. Kicks and
-- finishers still plant the feet. A button pressed during a move is remembered
-- and thrown as soon as it can be.
-- This only handles movement and animation: Server/Combat decides what is hit.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local shared = ReplicatedStorage:WaitForChild("Combat")
local Attacks = require(shared:WaitForChild("Attacks"))
local Moves = require(shared:WaitForChild("Moves"))
local MoveTracks = require(shared:WaitForChild("MoveTracks"))
local MovePlayer = require(shared:WaitForChild("MovePlayer"))
local Tags = require(shared:WaitForChild("Tags"))
local Reactions = require(shared:WaitForChild("Reactions"))
local attackEvent = shared:WaitForChild("Attack") :: RemoteEvent
local pinEvent = shared:WaitForChild("Pin") :: RemoteEvent
local struggleEvent = shared:WaitForChild("Struggle") :: RemoteEvent
local Cooldowns = require(ReplicatedStorage:WaitForChild("Cooldowns"))
local Fight = require(shared:WaitForChild("Fight"))
local Controls = require(ReplicatedStorage:WaitForChild("Controls")) -- which button does what

-- The punch button throws the "Punch" chain from Combat.Moves in turn,
-- skipping any move this player can't use yet.
local COMBO_RESET = 1 -- seconds before the combo starts over
local REMEMBER = 0.7 -- a press this long ago still counts once you're free
local APART = 3.1 -- studs from someone where a punch lands properly
local TURN = 5 -- how sharply you turn into a punch
local MOVING = 1 -- studs per second: faster than this, your legs walk under the punch
local AIM_REACH, AIM_FACING = 7, 0.3 -- turns towards someone this close and roughly ahead

local STUN = 0.3 -- seconds after being hit before the player can act
local GET_UP_TIME = 1.5
local WALK_SPEED, RUN_SPEED = game:GetService("StarterPlayer").CharacterWalkSpeed, 24
local FITTEST_RUN = 6 -- extra running speed with full stamina
local DIVE_SPEED, DIVE_TIME = 30, 0.5
local DIVE_REACH = 3.4

local player = Players.LocalPlayer
local attacking, down = false, false
local stunnedUntil = 0
local combo, lastPunch = 0, 0
local running = false
local pinned: string? = nil -- "Top" or "Under" while in a fight on the floor
local dive: string? = nil -- "Flying", "Missed"
local restUntil, grabUntil = 0, 0 -- cooldowns (ReplicatedStorage.Cooldowns)

---------------------------------------------------------------- cooldown timers
-- Small ones above the health bar (Hud) while an action is cooling down: its
-- key, darkened from the top as long as it has to wait.
local MaskUI = require(ReplicatedStorage:WaitForChild("MaskUI")) :: any
local function makeTimer(action: string, order: number): (Frame, Frame, TextLabel)
	while not MaskUI.rest do
		task.wait()
	end
	local chip = MaskUI.row(MaskUI.rest, { Name = action, LayoutOrder = order, Visible = false }, 10)
	local key = MaskUI.key(chip, action, { LayoutOrder = 1, ClipsDescendants = true })
	local fill = MaskUI.make("Frame", key, { Position = UDim2.fromOffset(-8, 0), Size = UDim2.new(1, 16, 1, 0), BackgroundColor3 = MaskUI.DARK, BackgroundTransparency = 0.4, ZIndex = 3 })
	MaskUI.make("UICorner", fill, { CornerRadius = UDim.new(0, 18) })
	local text = MaskUI.label(chip, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), TextSize = 24 })
	return chip, fill, text
end
local punchChip, punchFill, punchText = makeTimer("Punch", 1)
local grabChip, grabFill, grabText = makeTimer("Grab", 2)
local windChip, windFill, windText = makeTimer("Punch", 3)

local function showTimer(chip: Frame, fill: Frame, text: TextLabel, label: string, untilTime: number, length: number)
	local left = untilTime - os.clock()
	chip.Visible = left > 0
	if left > 0 then
		fill.Size = UDim2.new(1, 16, math.clamp(left / length, 0, 1), 0)
		text.Text = label
	end
end

-- Holds the character in place. Returns a function that lets go. Can be held
-- for several reasons at once; they move again when the last one ends.
local holds: { [Humanoid]: any } = setmetatable({}, { __mode = "k" }) :: any
local function plant(humanoid: Humanoid, root: BasePart): () -> ()
	local hold = holds[humanoid]
	if not hold then
		hold = {
			count = 0,
			speed = humanoid.WalkSpeed,
			jumpHeight = humanoid.JumpHeight,
			jumpPower = humanoid.JumpPower,
			autoRotate = humanoid.AutoRotate,
		}
		holds[humanoid] = hold
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		humanoid.JumpPower = 0
		humanoid.AutoRotate = false
	end
	hold.count += 1
	root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	return function()
		hold.count -= 1
		if hold.count == 0 then
			holds[humanoid] = nil
			humanoid.WalkSpeed = hold.speed
			humanoid.JumpHeight = hold.jumpHeight
			humanoid.JumpPower = hold.jumpPower
			humanoid.AutoRotate = hold.autoRotate
		end
	end
end

local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character, humanoid, humanoid and humanoid.RootPart
end

-- Whether your body turns by itself with the stick. While something holds you
-- still, it's kept for when they let go.
local function autoRotate(humanoid: Humanoid, on: boolean)
	if holds[humanoid] then
		holds[humanoid].autoRotate = on
	else
		humanoid.AutoRotate = on
	end
end
-- Focus turns you while you're focused on someone, so it stays off then.
local function turnFreely(humanoid: Humanoid)
	if not (Fight.target or player:GetAttribute("Focusing")) then
		autoRotate(humanoid, true)
	end
end

-- Clips that come in two: the whole body for standing still, and "<name>Move"
-- (no legs) for walking. Both play in step; whichever suits shows.
type Pair = { full: AnimationTrack, upper: AnimationTrack?, walking: boolean, humanoid: Humanoid, root: BasePart }
local pairsUp: { [string]: Pair } = {}
local function isWalking(humanoid: Humanoid, root: BasePart): boolean
	return humanoid.MoveDirection.Magnitude > 0.1 and humanoid.WalkSpeed > 0.5
		and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > MOVING
end
local function stopPair(name: string, fade: number)
	local pair = pairsUp[name]
	if pair then
		pairsUp[name] = nil
		pair.full:Stop(fade)
		if pair.upper then
			pair.upper:Stop(fade)
		end
	end
end
local function playPair(name: string, fade: number): Pair?
	local _, humanoid, root = parts()
	local full = humanoid and MoveTracks.get(humanoid, name)
	if not humanoid or not root or not full then
		return nil
	end
	local upper = if ReplicatedStorage.Animations:FindFirstChild(name .. "Move") then MoveTracks.get(humanoid, name .. "Move") else nil
	local walking = upper ~= nil and isWalking(humanoid, root)
	full:Play(fade, if walking then 0.001 else 1)
	if upper then
		upper.Priority = full.Priority
		upper:Play(fade, if walking then 1 else 0.001)
	end
	local pair = { full = full, upper = upper, walking = walking, humanoid = humanoid, root = root }
	pairsUp[name] = pair
	return pair
end
RunService.Heartbeat:Connect(function()
	for name, pair in pairsUp do
		if not pair.root.Parent or not pair.full.IsPlaying then
			pairsUp[name] = nil
		elseif pair.upper and pair.upper.IsPlaying then
			local walking = isWalking(pair.humanoid, pair.root)
			if walking ~= pair.walking then
				pair.walking = walking
				pair.full:AdjustWeight(if walking then 0.001 else 1, 0.12)
				pair.upper:AdjustWeight(if walking then 1 else 0.001, 0.12)
			end
		end
	end
end)

-- Carries you some way over some time, quick at first. Stops at walls.
local pushRay = RaycastParams.new()
pushRay.FilterType = Enum.RaycastFilterType.Exclude
pushRay.RespectCanCollide = true
local function carry(root: BasePart, way: Vector3, far: number, seconds: number)
	pushRay.FilterDescendantsInstances = { root.Parent :: Instance }
	local moved, started = 0, os.clock()
	while moved < far - 0.01 and root.Parent do
		RunService.Heartbeat:Wait()
		local x = math.min((os.clock() - started) / seconds, 1)
		local step = far * (1 - (1 - x) ^ 2) - moved
		if step > 0 then
			if workspace:Raycast(root.Position, way * (step + 1.2), pushRay) then
				return
			end
			root.CFrame += way * step
			moved += step
		end
		if x >= 1 then
			return
		end
	end
end

-- Pace: 0 walk, 1 jog, 2 run. Shift held (keyboard) or the Run button
-- (touch toggle) runs; on a controller, how far R2 is held sets the pace.
-- Running uses up wind (the RunStamina attribute); walking or standing refills it.
local JOG_SPEED = (WALK_SPEED + RUN_SPEED) / 2
local JOG_PULL, RUN_PULL = 0.1, 0.6 -- how far the trigger is held for a jog, a run
local WIND_MAX = 100
local DRAIN = { 6, 14 } -- wind per second while moving at a jog, a run
local REFILL = 18 -- per second while walking or standing
local SECOND_WIND = 25 -- after running out, walk until this much is back
local pace = 0
local shiftHeld, touchRun = false, false
local wind, winded = WIND_MAX, false
player:SetAttribute("RunStamina", WIND_MAX)

-- Speed for the pace, slowed by fight heat (Combat.Fight). Checked every frame
-- so it eases back as the fight cools, but only written when it changes, so
-- other scripts that set WalkSpeed (gym, walk-up actions) aren't overruled.
local lastSpeed = -1
local function applySpeed(force: boolean?)
	local _, humanoid = parts()
	if humanoid then
		local fit = ((player:GetAttribute("Stamina") or 10) - 10) / 90
		local speed = if pace == 2 then RUN_SPEED + FITTEST_RUN * fit elseif pace == 1 then JOG_SPEED else WALK_SPEED
		speed *= Fight.pace()
		if not force and (speed == lastSpeed or (Fight.heat > 0 and math.abs(speed - lastSpeed) < 0.02)) then
			return
		end
		lastSpeed = speed
		if holds[humanoid] then
			holds[humanoid].speed = speed
		else
			humanoid.WalkSpeed = speed
		end
	end
end

local function setPace(value: number)
	pace = value
	running = value > 0
	player:SetAttribute("Running", running) -- the camera pulls out
	applySpeed(true)
end

-- How far Run is held on the pad, 0 to 1. Read directly, so a button that was
-- blocked for a moment (a tag, a walk-up action) carries on when it's over.
local function runPull(): number
	if player:GetAttribute("Busy") or GuiService.SelectedObject ~= nil then
		return 0 -- the gym counts reps with it; menus are menus
	end
	local pull = 0
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if Controls.isPadInput("Run", input) then
			pull = math.max(pull, input.Position.Z)
		end
	end
	return pull
end

local blocking = false -- guard up (Block: L1 / LeftCtrl held)
local function canAct(humanoid: Humanoid?, root: BasePart?): boolean
	return humanoid ~= nil and root ~= nil and humanoid.Health > 0
		and not (attacking or down or pinned or blocking or os.clock() < stunnedUntil)
		and not player:GetAttribute("Busy") -- training or asleep
		and not (player.Character and player.Character:GetAttribute("Carrying"))
		and not (player.Character and player.Character:GetAttribute("Flying"))
		-- The moves are made for R6, and need the ground under both feet.
		and humanoid.RigType == Enum.HumanoidRigType.R6
		and humanoid.FloorMaterial ~= Enum.Material.Air
		and not humanoid.Sit
end

-- The closest person who is already roughly in front, and the way to them.
local function inFront(root: BasePart, reach: number, facing: number?): (Model?, Vector3?)
	local found, best, closest = nil, nil, reach
	local people = CollectionService:GetTagged("Citizen")
	for i = #people, 1, -1 do
		if (people[i]:GetAttribute("LifeState") or "Alive") ~= "Alive" then
			table.remove(people, i) -- on the floor: see onFloor
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			table.insert(people, other.Character)
		end
	end
	for _, model in people do
		local other = model:IsA("Model") and model.PrimaryPart
		if other then
			local offset = (other.Position - root.Position) * Vector3.new(1, 0, 1)
			local away = offset.Magnitude
			if away > 0.1 and away < closest and root.CFrame.LookVector:Dot(offset.Unit) > (facing or AIM_FACING) then
				found, best, closest = model, offset.Unit, away
			end
		end
	end
	return found, best
end

-- Whoever is on the floor by your feet, unless someone in front of you has their
-- fists up, or stands closer than the body. Someone who's only knocked down comes before a dead body.
local STOMP_REACH = 5.5
local function onFloor(root: BasePart): Model?
	local standing = inFront(root, 5)
	if (Fight.locked and Fight.target) or (standing and standing:GetAttribute("Guard")) then
		return nil
	end
	local found, closest, foundAway = nil, math.huge, 0
	for _, model in CollectionService:GetTagged("Citizen") do
		local state = model:GetAttribute("LifeState")
		local torso = model:FindFirstChild("Torso")
		if (state == "Knocked" or state == "Dead") and torso and torso:IsA("BasePart") then
			local offset = torso.Position - root.Position
			local flat = offset * Vector3.new(1, 0, 1)
			local away = flat.Magnitude
			if away < STOMP_REACH and math.abs(offset.Y) < 4 and (away < 2 or root.CFrame.LookVector:Dot(flat.Unit) > 0.2) then
				local score = away + (if state == "Dead" then 10 else 0)
				if score < closest then
					found, closest, foundAway = model, score, away
				end
			end
		end
	end
	-- A bystander further away than the body doesn't count.
	local other = standing and standing.PrimaryPart
	if found and other and ((other.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude < foundAway then
		return nil
	end
	return found
end

local function aim(root: BasePart, reach: number?, facing: number?)
	local locked = Fight.locked and Fight.target and Fight.target.PrimaryPart
	if locked then
		local offset = (locked.Position - root.Position) * Vector3.new(1, 0, 1)
		if offset.Magnitude > 0.1 and offset.Magnitude < (reach or AIM_REACH) * 1.5 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + offset.Unit)
			return
		end
	end
	local _, way = inFront(root, reach or AIM_REACH, facing)
	if way then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + way)
	end
end

-- Leaves the ground at whoever is ahead. The server says whether it connects.
local function tackle()
	local character, humanoid, root = parts()
	if not canAct(humanoid, root) or not character or not humanoid or not root then
		return
	end
	if not running or humanoid.MoveDirection.Magnitude < 0.1 or os.clock() < grabUntil then
		return
	end
	local track = MoveTracks.get(humanoid, "Dive")
	if not track then
		return
	end
	grabUntil = os.clock() + Cooldowns.Grab
	attacking, dive = true, "Flying"
	local letGo = plant(humanoid, root)
	aim(root, 14, 0.8)
	MovePlayer.play(character, "Dive")
	attackEvent:FireServer("Dive")
	player:SetAttribute("FightAt", os.clock()) -- the camera frames the fight
	local forward = root.CFrame.LookVector
	local started = os.clock()
	local caught: Model? = nil
	local reportAt = 0
	while dive == "Flying" and not pinned and not down and os.clock() - started < 1.2 do
		caught = caught or (os.clock() - started < DIVE_TIME and inFront(root, DIVE_REACH) or nil)
		if caught and os.clock() >= reportAt then
			reportAt = os.clock() + 0.08 -- again, in case the server hasn't caught up yet
			attackEvent:FireServer("DiveHit", caught)
		end
		if os.clock() - started < DIVE_TIME then
			root.AssemblyLinearVelocity = forward * (if caught then 10 else DIVE_SPEED) + Vector3.yAxis * root.AssemblyLinearVelocity.Y
		end
		RunService.Heartbeat:Wait()
	end
	if dive == "Missed" and not down then
		MovePlayer.play(character, "DiveMiss")
		local landed = os.clock()
		while os.clock() - landed < 0.35 do
			root.AssemblyLinearVelocity = forward * 14 * (1 - (os.clock() - landed) / 0.35) + Vector3.yAxis * root.AssemblyLinearVelocity.Y
			RunService.Heartbeat:Wait()
		end
		task.wait(0.9)
	end
	track:Stop(0.1)
	letGo()
	if player.Character == character then
		attacking, dive = false, nil
	end
end

local followEvent = shared:WaitForChild("Follow") :: BindableEvent -- your own body, after a hit or a miss (BodyHits)
local landedAt = -math.huge -- when the server last said you hit someone
local blockHeld = false -- the guard goes up as soon as it can while this is held
local again = false -- Punch was pressed twice while you were busy: throw two
local NEWS = 0.24 -- how long the server may take to say you hit someone
local punching, cutting = false, false -- mid-strike; a dodge is waiting for the end of it
local wanted: string?, wantedAt = nil, -math.huge -- the last button pressed: "Punch", "Heavy" or "Kick"
local swinging: string? = nil -- the clip of your last punch, until it's played out

local function attack(name: string, victim: Model?): boolean -- victim: someone on the floor, for a stomp
	local character, humanoid, root = parts()
	if not canAct(humanoid, root) or not character or not humanoid or not root then
		return false
	end
	local weight = Moves.weight(name)
	if not weight then
		return false
	end
	local last = swinging
	if last then
		stopPair(last, 0.08)
	end
	local pair = playPair(name, 0.06)
	if not pair then
		return false
	end
	attacking, punching, swinging = true, true, name
	local strike = Attacks[name]
	local planted = weight.pace <= 0
	local letGo = if planted then plant(humanoid, root) else nil
	if not planted then
		Tags.add(character, "Slow", strike.free, weight.pace)
	end

	-- Whoever it's meant for: the one you're locked on to, or the closest ahead.
	local target: Model? = victim or (if Fight.locked then Fight.target else nil)
	local other: BasePart? = if victim then victim:FindFirstChild("Torso") :: BasePart? else target and target.PrimaryPart
	if other and (other.Position - root.Position).Magnitude > AIM_REACH * 1.5 then
		target, other = nil, nil
	end
	if not target then
		target = inFront(root, AIM_REACH)
		other = target and target.PrimaryPart
	end
	local ahead = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	if not other and humanoid.MoveDirection.Magnitude > 0.1 then
		ahead = (humanoid.MoveDirection * Vector3.new(1, 0, 1)).Unit
	end
	local function wayTo(): (Vector3, number)
		local offset = if other and other.Parent then (other.Position - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		if offset.Magnitude < 0.1 then
			return ahead, math.huge
		end
		return offset.Unit, offset.Magnitude
	end

	local quiet = (strike :: any).quiet == true
	if not quiet then
		MovePlayer.sound(character, "Swing")
	end
	Fight.bump(Fight.BUMP.swing)
	attackEvent:FireServer(name, target) -- the server prefers who you're aiming at
	player:SetAttribute("FightAt", os.clock())

	-- Your weight goes in with it: a step to reach them, or a lunge into the air.
	local way, gap = wayTo()
	local far = if other then math.clamp(gap - (weight.apart or APART), 0, weight.step) else weight.lunge
	if far > 0.05 then
		task.spawn(carry, root, way, far, math.max(strike.hit, 0.12))
	elseif victim and gap < (weight.apart or APART) - 0.2 then
		task.spawn(carry, root, -way, math.min((weight.apart or APART) - gap, 1.5), strike.hit * 0.7) -- standing on them: half a step back
	end

	local started = os.clock()
	local free, missed = strike.free, false
	autoRotate(humanoid, false)
	while root.Parent and not down and not pinned do
		local dt = RunService.Heartbeat:Wait()
		local t = os.clock() - started
		if not missed and landedAt < started and t > strike.hit + NEWS then
			-- Nothing there to stop it: your weight carries on past, and you have
			-- to find your feet before you can do anything else.
			missed = true
			free = math.max(free, strike.hit + NEWS) + weight.miss
			followEvent:Fire(character, name, false)
			Tags.add(character, "Slow", free - t + 0.1, weight.pace * 0.5)
			if not planted and weight.power > 1 then
				task.spawn(carry, root, (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit, 0.25 * weight.power, 0.25)
			end
		end
		if missed and landedAt >= started then
			missed, free = false, strike.free -- it did land: the news was slow
		end
		if (t >= free and (missed or landedAt >= started or t > strike.hit + NEWS)) or os.clock() < stunnedUntil then
			break
		elseif landedAt >= started and t >= weight.chain and wanted and os.clock() - wantedAt < REMEMBER and os.clock() >= restUntil then
			break
		elseif not missed and landedAt >= started and t >= strike.hit + 0.12 and (blockHeld or cutting) then
			break -- guard or dodge cuts off the end of a punch, never the punch
		end
		if t < strike.hit + 0.05 then
			autoRotate(humanoid, false) -- Focus may have just given it back
			if not Fight.locked then
				way = wayTo()
				local goal = CFrame.lookAt(root.Position, root.Position + way)
				root.CFrame = root.CFrame:Lerp(goal, 1 - math.exp(-dt * TURN / strike.hit))
			end
		end
	end
	if letGo then
		letGo()
	end
	turnFreely(humanoid)
	punching = false
	if player.Character == character then
		attacking = false
		Tags.add(character, "Slow", weight.after[1], weight.after[2])
	end
	return true
end

-- The left stick as you see it on screen (the lock-on camera sits behind you,
-- looking at who you're locked on to): "neutral", "forward", "back", "left"
-- or "right" (Combat.Moves input). Whichever way it's pushed most wins.
local function stickDir(_root: BasePart): string
	local _, humanoid = parts()
	local move = if humanoid then humanoid.MoveDirection * Vector3.new(1, 0, 1) else Vector3.zero
	local camera = workspace.CurrentCamera.CFrame
	local ahead = camera.LookVector * Vector3.new(1, 0, 1)
	if move.Magnitude < 0.2 or ahead.Magnitude < 0.1 then
		return "neutral"
	end
	move, ahead = move.Unit, ahead.Unit
	local along = move:Dot(ahead)
	local side = move:Dot(ahead:Cross(Vector3.yAxis)) -- + is right on screen
	if math.abs(along) >= math.abs(side) then
		return if along > 0 then "forward" else "back"
	end
	return if side > 0 then "right" else "left"
end

-- What each button throws. Called through run(), below.
local function light()
	local now = os.clock()
	if now - lastPunch > COMBO_RESET then
		combo = 0
	end
	local _, _, root = parts()
	local single = if Fight.locked and root then Moves.pick("Light", stickDir(root), player) else nil
	local singleMove = single and Moves.get(single)
	if single and singleMove and singleMove.combo == nil then
		-- A body shot or hook: thrown on its own, not part of the chain.
		if attack(single) then
			lastPunch = os.clock()
		end
		return
	end
	local punches = Moves.chain("Street", player)
	if #punches == 0 then
		return
	end
	local index = combo % #punches + 1
	if index >= Cooldowns.ComboMax then
		restUntil = now + Attacks[punches[index]].free + Cooldowns.ComboRest -- a breather after a flurry
	end
	combo = index % Cooldowns.ComboMax
	if attack(punches[index]) then
		lastPunch = os.clock()
	else
		combo, restUntil = index - 1, 0
	end
end

-- Kick (Y while locked on, C on a keyboard): by direction, or held for the sweep.
local SWEEP_HOLD = 0.3
local kickHeld = false
local kicking, kickRest = false, 0 -- no kicking over and over: Cooldowns.Kick
local function kick()
	local pressed = os.clock()
	while kickHeld and os.clock() - pressed < SWEEP_HOLD do
		RunService.Heartbeat:Wait()
	end
	local _, _, root = parts()
	local name = if kickHeld then Moves.pick("Kick", "hold", player)
		else Moves.pick("Kick", if Fight.locked and root then stickDir(root) else "neutral", player)
	if name then
		combo = 0
		kicking = true
		if attack(name) then
			kickRest = os.clock() + Cooldowns.Kick
		end
		kicking = false
	end
end

-- Heavy (R1 / R): overhand, or by direction when locked on.
local function heavy()
	local _, _, root = parts()
	local dir = if Fight.locked and root then stickDir(root) else "neutral"
	-- On someone dazed, heavy is a finisher: Haymaker, or Headbutt with forward.
	local finish = Fight.locked and Fight.target and Fight.target:GetAttribute("Dazed") == true
	local name = (finish and Moves.pick("Finish", dir, player)) or Moves.pick("Heavy", dir, player)
	if name then
		combo = 0 -- a heavy ends the light chain
		attack(name)
	end
end

-- Throws the last button pressed, and the next one if it was pressed meanwhile.
local THROW: { [string]: () -> () } = { Punch = light, Heavy = heavy, Kick = kick }
local throwing = false
local function run()
	if throwing then
		return
	end
	throwing = true
	while wanted and os.clock() - wantedAt < REMEMBER do
		local _, humanoid, root = parts()
		if not canAct(humanoid, root) or os.clock() < restUntil then
			break -- the loop below tries again every frame until it's forgotten
		end
		local which = wanted :: string
		wanted = nil
		if again then
			again = false
			if which == "Punch" then
				wanted, wantedAt = which, os.clock() + 0.2 -- one more after this one
			end
		end
		local floored = root and onFloor(root)
		if floored then
			combo = 0
			attack("Stomp", floored)
		else
			THROW[which]()
		end
	end
	throwing = false
end
local function press(which: string)
	if pinned then
		if which ~= "Kick" then
			struggleEvent:FireServer("Punch")
		end
		return
	end
	if which == "Kick" and (kicking or os.clock() < kickRest) then
		local _, _, root = parts()
		if not root or not onFloor(root) then
			return
		end
	end
	again = which == "Punch" and wanted == "Punch" and os.clock() - wantedAt < REMEMBER
	wanted, wantedAt = which, os.clock()
	run()
end
RunService.Heartbeat:Connect(function()
	if wanted and not throwing then
		if os.clock() - wantedAt >= REMEMBER then
			wanted, again = nil, false
		else
			task.spawn(run)
		end
	end
end)

-- The server says this player was hit.
local letGoOfFloor: (() -> ())? = nil
------------------------------------------------------------- block and dodge
local guardEvent = shared:WaitForChild("Guard") :: RemoteEvent
local dodgeEvent = shared:WaitForChild("Dodge") :: RemoteEvent
local DODGE_TIME, DODGE_DIST, DODGE_WIND = 0.35, 5, 20
local COUNTER_WINDOW = 0.7
local BLOCK_PACE = 0.45 -- walking speed with your guard up
local letGoOfBlock: (() -> ())? = nil

-- Guard up or down. You can shuffle about behind it, still facing them; no swinging.
local function setBlock(on: boolean)
	if on == blocking then
		return
	end
	local _, humanoid, root = parts()
	if on and (not canAct(humanoid, root) or not humanoid or not root) then
		return
	end
	blocking = on
	guardEvent:FireServer(on)
	if on and humanoid and root then
		local free = Tags.add(player.Character :: Model, "Slow", 600, BLOCK_PACE)
		autoRotate(humanoid, false)
		letGoOfBlock = function()
			free()
			turnFreely(humanoid)
		end
		if swinging then
			stopPair(swinging, 0.1)
		end
		playPair("Block", 0.08)
	else
		stopPair("Block", 0.12)
		if letGoOfBlock then
			letGoOfBlock()
			letGoOfBlock = nil
		end
	end
end

-- A quick step out of the way, by the stick as seen on screen: left, right,
-- or back (neutral and forward hop back too). Costs wind.
local function dodge()
	if blocking then
		setBlock(false)
	end
	if punching then -- as soon as the punch has landed
		local asked = os.clock()
		cutting = true
		while punching and os.clock() - asked < 0.45 do
			RunService.Heartbeat:Wait()
		end
		cutting = false
		if punching then
			return
		end
	end
	local character, humanoid, root = parts()
	if not character or not humanoid or not root or not canAct(humanoid, root) or wind < DODGE_WIND then
		return
	end
	local dir = stickDir(root)
	if dir == "neutral" or dir == "forward" then
		dir = "back"
	end
	local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.1 then look.Unit else (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local way = if dir == "back" then -look elseif dir == "right" then look:Cross(Vector3.yAxis) else -look:Cross(Vector3.yAxis)
	wind -= DODGE_WIND
	attacking = true
	if swinging then
		stopPair(swinging, 0.08)
	end
	local letGo = plant(humanoid, root)
	local track = MoveTracks.get(humanoid, if dir == "back" then "DodgeBack" elseif dir == "right" then "DodgeRight" else "DodgeLeft")
	if track then
		track:Play(0.04)
	end
	MovePlayer.sound(character, "Swing")
	dodgeEvent:FireServer()
	player:SetAttribute("FightAt", os.clock())
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local moved, started = 0, os.clock()
	while os.clock() - started < DODGE_TIME and root.Parent and not down do
		RunService.Heartbeat:Wait()
		local t = math.clamp((os.clock() - started) / DODGE_TIME, 0, 1)
		local step = DODGE_DIST * (1 - (1 - t) ^ 2) - moved -- quick out, easing off
		if step > 0 then
			local wall = workspace:Raycast(root.Position, way * (step + 1), params)
			if wall then
				step = math.max(0, wall.Distance - 1)
			end
			root.CFrame += way * step
			moved += step
		end
	end
	letGo()
	if player.Character == character then
		attacking = false
	end
end

shared:WaitForChild("Hurt").OnClientEvent:Connect(function(move: string, facing: Vector3?, seconds: number?, size: number?)
	player:SetAttribute("FightAt", os.clock())
	if move ~= "GetUp" and move ~= "GetUpFast" then
		Fight.bump(Fight.BUMP.hurt)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not character or not humanoid or not root then
		return
	end
	-- Stop the interaction layer before a hit reaction takes over.
	for _, name in { "DoorPush", "FridgeSnack", "PickUp" } do
		local track = MoveTracks.get(humanoid, name)
		if track then track:Stop(0.05) end
	end
	if move == "Knockdown" or move == "Dazed" or move == "GuardBreak" then
		setBlock(false)
	end
	if move == "Knockdown" then
		down = true
		letGoOfFloor = plant(humanoid, root)
		if facing then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + facing)
			task.spawn(carry, root, -facing.Unit, 1.8, 0.45) -- you go down moving
		end
		MovePlayer.play(character, move)
	elseif move == "GetUp" or move == "GetUpFast" then
		MovePlayer.play(character, move)
		task.wait(if move == "GetUpFast" then GET_UP_TIME / 2 else GET_UP_TIME)
		if player.Character == character then
			down = false
			if letGoOfFloor then
				letGoOfFloor()
				letGoOfFloor = nil
			end
		end
	elseif move == "Dazed" then
		-- Stagger meter spent: out on your feet, nothing works until it wears off.
		local length = seconds or 1.6
		stunnedUntil = math.max(stunnedUntil, os.clock() + length)
		wanted = nil
		local free = Tags.add(character, "Staggered", length, 0.25) -- you can still stumble away
		playPair("Dazed", 0.1)
		task.wait(length)
		free()
		stopPair("Dazed", 0.25)
	elseif move == "BlockHit" then
		MovePlayer.sound(character, "BlockHit")
		playPair("BlockHit", 0.04)
	elseif move == "PerfectBlock" or move == "Dodged" then
		-- The next attack inside the window is a counter (the server checks).
		Fight.counterUntil = os.clock() + COUNTER_WINDOW
		player:SetAttribute("CounterAt", os.clock())
		if move == "PerfectBlock" then
			MovePlayer.play(character, "BlockHit")
		end
	elseif move == "GuardBreak" then
		stunnedUntil = math.max(stunnedUntil, os.clock() + (seconds or 0.8))
		MovePlayer.play(character, "HitFrontReel")
	elseif move == "Smack" or (attacking and (size or 2) < 3) then
		MovePlayer.sound(character, "Smack") -- a punch already thrown isn't stopped
		Tags.add(character, "Slow", 0.35, 0.4)
	else
		-- Knocked off your stride, not frozen: slowed by how hard it was, and
		-- shoved. A flinch doesn't stop you swinging; reeling ends your punch.
		local how = size or 2
		local hurt, push = Reactions.HURT[how], Reactions.PUSH[how]
		if how > 1 then
			stunnedUntil = math.max(stunnedUntil, os.clock() + (if how == 3 then STUN * 1.8 else STUN))
			Tags.add(character, "Slow", STUN, 0.3)
		end
		Tags.add(character, "Slow", hurt[1] * 0.6 + hurt[2], hurt[3])
		MovePlayer.sound(character, "Smack")
		if swinging then
			stopPair(swinging, 0.05)
		end
		playPair(move, 0.04)
		if facing then
			carry(root, facing, push[1], push[2])
		end
	end
end)

-- If Controls ever puts Punch and Interact on the same button, a prompt on
-- screen gets it first. In a fight prompts are hidden (mute, below).
local promptsUp: { [ProximityPrompt]: boolean } = {}
ProximityPromptService.PromptShown:Connect(function(prompt)
	promptsUp[prompt] = true
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	promptsUp[prompt] = nil
end)

ContextActionService:BindAction("Punch", function(_, state, input)
	if state == Enum.UserInputState.Begin and not (next(promptsUp) and Controls.isPadInput("Interact", input)) then
		task.spawn(function()
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				task.wait() -- so the trigger's position is in
			end
			if not Controls.isTriggerClick(input) then
				press("Punch")
			end
		end)
	end
	return Enum.ContextActionResult.Pass
end, true, table.unpack(Controls.inputs("Punch")))
ContextActionService:SetTitle("Punch", "Punch")

ContextActionService:BindAction("Heavy", function(_, state)
	if state == Enum.UserInputState.Begin then
		task.spawn(press, "Heavy")
	end
	return Enum.ContextActionResult.Pass
end, true, table.unpack(Controls.inputs("Heavy")))
ContextActionService:SetTitle("Heavy", "Heavy")

local function onKick(_, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		kickHeld = true
		task.spawn(press, "Kick")
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		kickHeld = false
	end
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindAction("Block", function(_, state)
	if state == Enum.UserInputState.Begin then
		blockHeld = true
		setBlock(true)
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		blockHeld = false
		setBlock(false)
	end
	return Enum.ContextActionResult.Sink
end, true, table.unpack(Controls.inputs("Block")))
ContextActionService:SetTitle("Block", "Block")
-- Dodge: Cross or Space, only while locked on (they jump otherwise).
local dodgeBound = false
local function bindDodge(on: boolean)
	if on == dodgeBound then
		return
	end
	dodgeBound = on
	if on then
		ContextActionService:BindActionAtPriority("Dodge", function(_, state)
			if state == Enum.UserInputState.Begin then
				task.spawn(dodge)
			end
			return Enum.ContextActionResult.Sink
		end, false, 3200, table.unpack(Controls.inputs("Dodge")))
	else
		ContextActionService:UnbindAction("Dodge")
	end
end

ContextActionService:BindAction("Kick", onKick, true, table.unpack(Controls.keys("Kick")))
ContextActionService:SetTitle("Kick", "Kick")
-- Triangle is interact, except while locked on (bound and unbound every frame below).
local kickPad = false
local function bindKickPad(on: boolean)
	if on == kickPad then
		return
	end
	kickPad = on
	if on then
		ContextActionService:BindActionAtPriority("KickPad", onKick, false, 3200, table.unpack(Controls.pads("Kick")))
	else
		ContextActionService:UnbindAction("KickPad")
		kickHeld = false
	end
end

-- Keyboard holds Shift; touch taps the button to toggle. The controller's R2 is
-- read every frame (runPull).
ContextActionService:BindAction("Run", function(_, state, input)
	if Controls.isKeyInput("Run", input) then
		shiftHeld = state == Enum.UserInputState.Begin
	elseif state == Enum.UserInputState.Begin then
		touchRun = not touchRun -- touch can tap to toggle
	end
	return Enum.ContextActionResult.Pass
end, true, table.unpack(Controls.keys("Run")))
ContextActionService:SetTitle("Run", "Run")

ContextActionService:BindAction("Grab", function(_, state, input)
	-- On a controller Circle also backs out of focus, pockets and the gym: no grab then.
	local pad = Controls.isPadInput("Grab", input)
	if pad and (player:GetAttribute("Focusing") or GuiService.SelectedObject ~= nil) then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin and not pinned then
		task.spawn(tackle)
	end
	return Enum.ContextActionResult.Pass
end, true, table.unpack(Controls.inputs("Grab")))
ContextActionService:SetTitle("Grab", "Grab")

-- On the floor, every other button is a struggle.
UserInputService.InputBegan:Connect(function(input)
	if not pinned or UserInputService:GetFocusedTextBox() or Controls.inMenu() then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton2
		or (string.find(kind.Name, "Gamepad") and not Controls.isPadInput("Punch", input) and not Controls.isPadInput("Heavy", input)) then
		struggleEvent:FireServer("Mash")
	end
end)

-- The server holds both people still for the whole pin.
local letGoOfPin: (() -> ())? = nil
pinEvent.OnClientEvent:Connect(function(what: string, role: string?)
	if what == "Miss" then
		dive = if dive then "Missed" else nil
	elseif what == "Start" then
		pinned = role
		ProximityPromptService.Enabled = false -- or mashing would insult people
		local _, humanoid, root = parts()
		if humanoid and root and not letGoOfPin then
			letGoOfPin = plant(humanoid, root)
		end
	elseif what == "End" then
		pinned = nil
		ProximityPromptService.Enabled = true
		if letGoOfPin then
			letGoOfPin()
			letGoOfPin = nil
		end
	end
end)

-- Your hits landing (the server says so).
-- Hit feel: a hitstop (both of you freeze for a blink, longer for heavier
-- hits), and a knockout plays out in slow motion on your screen.
local KO_CHANCE, KO_SLOW, KO_SLOW_TIME = 0.35, 0.15, 0.95 -- not every knockout (SlowMo.roll)
local SlowMo = require(ReplicatedStorage:WaitForChild("SlowMo"))

-- Every animation playing on these models runs at speedMul for a while, then
-- goes back (unless something else changed its speed meanwhile).
-- ease: comes back gradually (slow motion) instead of all at once (a freeze).
local function slowDown(models: { Model? }, speedMul: number, seconds: number, ease: boolean?)
	local saved: { [AnimationTrack]: number } = {}
	for _, model in models do
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				saved[track] = track.Speed
				track:AdjustSpeed(track.Speed * speedMul)
			end
		end
	end
	local share = speedMul
	if ease then
		local started = os.clock()
		while os.clock() - started < seconds do
			RunService.Heartbeat:Wait()
			local now = SlowMo.curve((os.clock() - started) / seconds, speedMul)
			for track, speed in saved do
				if track.IsPlaying and math.abs(track.Speed - speed * share) < 1e-3 then
					track:AdjustSpeed(speed * now)
				else
					saved[track] = nil -- something else runs it now
				end
			end
			share = now
		end
	else
		task.wait(seconds)
	end
	for track, speed in saved do
		if track.IsPlaying and math.abs(track.Speed - speed * share) < 1e-3 then
			track:AdjustSpeed(speed)
		end
	end
end

-- Your hits landing (the server says so).
shared:WaitForChild("Landed").OnClientEvent:Connect(function(name: any, victim: any)
	landedAt = os.clock()
	Fight.bump(Fight.BUMP.landed)
	player:SetAttribute("FightAt", os.clock())
	local weight = if type(name) == "string" then Moves.weight(name) else nil
	local stop = if weight then weight.stop else 0.05
	local other: Model? = if typeof(victim) == "Instance" and victim:IsA("Model") then victim else nil
	local character = player.Character
	if character and weight then
		followEvent:Fire(character, name, true)
		Tags.add(character, "Slow", stop + 0.1, weight.pace * 0.4) -- your fist stops, so do you
	end
	if type(name) == "string" and (Moves.all[name] :: any).quiet then
		return
	end
	task.spawn(function()
		slowDown({ character, other }, 0, stop)
		if other and other:GetAttribute("LifeState") ~= "Alive" and other:GetAttribute("Health") == 0 then -- out, not just down
			player:SetAttribute("KOAt", os.clock())
			if SlowMo.roll("Street", KO_CHANCE) then
				SlowMo.begin(KO_SLOW, KO_SLOW_TIME)
				slowDown({ character, other }, KO_SLOW, KO_SLOW_TIME, true)
			end
		end
	end)
end)

-- While fighting (any heat), Circle does nothing and Triangle only kicks: no
-- prompts, no talking, no grabs or tackles. The keyboard's E, Q and G too.
local muted = false
local promptsShown = ProximityPromptService.MaxPromptsVisible
local function mute(on: boolean)
	if on == muted then
		return
	end
	muted = on
	if on then
		promptsShown = ProximityPromptService.MaxPromptsVisible
		ProximityPromptService.MaxPromptsVisible = 0
		local silent: { any } = {}
		for _, input in Controls.inputs("Compliment", "Insult", "Grab") do
			if not table.find(Controls.inputs("Punch", "Kick"), input) then -- those still work
				table.insert(silent, input)
			end
		end
		ContextActionService:BindActionAtPriority("FightMute", function()
			return Enum.ContextActionResult.Sink
		end, false, 3500, table.unpack(silent))
	else
		ProximityPromptService.MaxPromptsVisible = promptsShown
		ContextActionService:UnbindAction("FightMute")
	end
end

-- Pace and wind, every frame.
RunService.Heartbeat:Connect(function(dt)
	local _, humanoid = parts()
	mute(Fight.fighting() and not pinned) -- on the floor every button is a struggle
	bindKickPad(Fight.locked and not pinned)
	bindDodge(Fight.locked and not pinned)
	if blocking and (down or pinned) then
		setBlock(false)
	elseif blockHeld and not blocking then
		local _, h, r = parts()
		if canAct(h, r) then
			setBlock(true) -- held through a stun or a swing: up as soon as it's over
		end
	end
	Fight.down = down or pinned ~= nil
	local pull = if pinned or Controls.inMenu() then 0 else runPull()
	local want = if shiftHeld or touchRun or pull >= RUN_PULL then 2 elseif pull >= JOG_PULL then 1 else 0
	if Fight.locked and want == 2 then
		want = 1 -- locked on, you can only jog
	end
	local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1 and humanoid.WalkSpeed > 0
	if winded then
		want = 0
	end
	if want > 0 and moving then
		wind = math.max(wind - DRAIN[want] * dt, 0)
		if wind <= 0 then
			winded, want = true, 0
		end
	else
		wind = math.min(wind + REFILL * dt, WIND_MAX)
		if winded and wind >= SECOND_WIND then
			winded = false
		end
	end
	local shown = math.floor(wind)
	if player:GetAttribute("RunStamina") ~= shown then
		player:SetAttribute("RunStamina", shown)
	end
	if want ~= pace then
		setPace(want)
	else
		applySpeed()
	end
end)

-- Running legs, only while actually running.
RunService.Heartbeat:Connect(function()
	local _, humanoid = parts()
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return
	end
	local track = MoveTracks.get(humanoid, "Run")
	if not track or humanoid.Parent:GetAttribute("Pose") == "Run" then -- on a treadmill
		return
	end
	local moving = running and humanoid.WalkSpeed > WALK_SPEED and humanoid.MoveDirection.Magnitude > 0.1
		and humanoid.FloorMaterial ~= Enum.Material.Air
	if moving and not track.IsPlaying then
		track:Play(0.15)
	elseif not moving and track.IsPlaying then
		track:Stop(0.15)
	end
	-- Fists up while locked on, walking or not.
	local guard = Fight.locked and not down and not pinned and not blocking and humanoid.FloorMaterial ~= Enum.Material.Air
	if guard and not pairsUp.FightStance then
		playPair("FightStance", 0.2)
	elseif not guard and pairsUp.FightStance then
		stopPair("FightStance", 0.15)
	end
end)

RunService.RenderStepped:Connect(function()
	showTimer(punchChip, punchFill, punchText, "Punch", restUntil, Cooldowns.ComboRest)
	showTimer(grabChip, grabFill, grabText, "Grab", grabUntil, Cooldowns.Grab)
	-- Wind: only while it's not full.
	local w = player:GetAttribute("RunStamina") or WIND_MAX
	windChip.Visible = w < WIND_MAX * 0.7
	windFill.Size = UDim2.new(1, 16, 1 - math.clamp(w / WIND_MAX, 0, 1), 0)
	windText.Text = if winded then "Winded" else "Breath"
end)

-- Load early so the first punch isn't missing its animation.
local function prepare(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:WaitForChild("Animator")
	attacking, down, stunnedUntil, letGoOfFloor = false, false, 0, nil
	blocking, letGoOfBlock = false, nil
	wanted, swinging, throwing = nil, nil, false
	punching, cutting = false, false
	table.clear(pairsUp)
	pinned, dive, letGoOfPin = nil, nil, nil
	ProximityPromptService.Enabled = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- no jumping in SuperSim
	setPace(pace)
	for _, name in { "RightPunch", "LeftPunch", "Knockdown", "GetUp", "Run", "Dive", "Tackle", "Tackled", "Pin", "PinHold", "Pinned",
		"FightStance", "StreetJab", "StreetCross", "StreetHook", "StreetHitJab", "StreetHitCross", "StreetHitHook",
		"StreetHitHookR", "StreetHitGut", "HitWall", "StumbleLeft", "StumbleRight", "StumbleFore", "ReelLeft", "ReelRight", "ReelFore", "Jab", "Cross", "BodyShot", "HookLeft", "HookRight", "Uppercut", "Overhand", "Elbow",
		"Stomp", "FrontKick", "Knee", "LowKick", "PushKick", "Sweep", "Dazed", "Haymaker", "Headbutt", "GetUpFront", "Block", "BlockHit", "DodgeBack", "DodgeLeft", "DodgeRight" } do
		MoveTracks.get(humanoid, name)
		if ReplicatedStorage.Animations:FindFirstChild(name .. "Move") then
			MoveTracks.get(humanoid, name .. "Move")
		end
	end
	for _, list in Moves.stuns do
		for _, name in list do
			MoveTracks.get(humanoid, name)
			MoveTracks.get(humanoid, name .. "Move")
		end
	end
end
player.CharacterAdded:Connect(prepare)
if player.Character then
	prepare(player.Character)
end
