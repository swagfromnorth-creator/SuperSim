--!strict
-- FLOWFIGHT TEST (live in the published game too): the enemies and rules for the new combat style.
-- Apart from the real combat (Server.Combat), and doesn't touch it. Remove
-- this script, StarterPlayerScripts.FlowFight and ReplicatedStorage.FlowFight
-- to remove the test.
--
-- The server owns the enemies: where they stand, who attacks, and what hurts.
-- The player's client shows every clip, so its own hits feel instant.

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local folder = ReplicatedStorage:WaitForChild("FlowFight")
local event = folder:WaitForChild("Event") :: RemoteEvent
local C = require(folder:WaitForChild("Config")) :: any
local Tags = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Tags"))
local parts = script.Parent:WaitForChild("Server")
local Ragdoll = require(parts:WaitForChild("Ragdoll")) :: any
local Stats = require(parts:WaitForChild("Stats")) :: any
local InCombat = require(parts:WaitForChild("InCombat")) :: any
local smash = require(parts:WaitForChild("Smash")) :: any
local Unlocks = require(parts:WaitForChild("Unlocks")) :: any
local Walls = require(ReplicatedStorage:WaitForChild("Walls")) :: any
local FLAT = Vector3.new(1, 0, 1)

type Enemy = any
local fights: { [Player]: any } = {}

local function flat(v: Vector3): Vector3
	v *= FLAT
	return if v.Magnitude > 0.01 then v.Unit else Vector3.zAxis
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local wallParams = RaycastParams.new()
wallParams.RespectCanCollide = true
wallParams.FilterType = Enum.RaycastFilterType.Exclude

-- Do punches bounce off right now? Blockers only while they wait; the heavy
-- one always, until something opens him up.
local function guardUp(enemy: Enemy)
	local waiting = enemy.state == "circle" or enemy.state == "attack"
	local up = os.clock() > enemy.openUntil and ((enemy.kind == "Blocker" and waiting) or (enemy.kind == "Heavy" and (waiting or enemy.state == "swing")))
	if enemy.guarded ~= up then
		enemy.guarded = up
		enemy.model:SetAttribute("FlowGuarded", up)
	end
end

local function setState(enemy: Enemy, state: string)
	enemy.state = state
	enemy.since = os.clock()
	enemy.model:SetAttribute("FlowState", state)
	guardUp(enemy)
end

local function makeEnemy(look: Model, at: CFrame, number: number, kind: string): Enemy
	local about = C.KINDS[kind]
	local model = look:Clone()
	model:ScaleTo(model:GetScale() * about.scale)
	model:SetAttribute("FlowKind", kind)
	model:SetAttribute("FlowHealth", about.health)
	model.Name = "FlowEnemy" .. number
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = false
			item.CollisionGroup = "Citizens" -- people pass through each other
			if item:FindFirstAncestorOfClass("Accessory") then
				item.CanCollide, item.CanQuery, item.CanTouch, item.Massless = false, false, false, true
			end
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath, humanoid.RequiresNeck, humanoid.AutoRotate = false, false, false
	for _, state in { "Climbing", "Swimming", "FallingDown", "Ragdoll", "Seated", "Flying", "Jumping" } do
		humanoid:SetStateEnabled((Enum.HumanoidStateType :: any)[state], false)
	end
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	model:PivotTo(at * CFrame.new(0, 3 * model:GetScale(), 0))
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 1e6
	align.Responsiveness = 25
	align.CFrame = root.CFrame.Rotation
	align.Parent = root
	model:AddTag("FlowEnemy") -- how the client finds them, whenever they stream in
	model.Parent = workspace
	root:SetNetworkOwner(nil)
	local enemy = {
		model = model, root = root, humanoid = humanoid, align = align, health = about.health,
		kind = kind, about = about, openUntil = 0, tauntUntil = 0, nextTaunt = os.clock() + math.random() * C.TAUNT[2] + 1,
		token = 0, drift = if number % 2 == 0 then 1 else -1, driftUntil = 0, radius = 8 + number % 3,
	}
	setState(enemy, "circle")
	return enemy
end

local function face(enemy: Enemy, toward: Vector3, snap: boolean?)
	local at = enemy.root.Position
	local look = CFrame.lookAt(Vector3.zero, flat(toward - at))
	enemy.align.CFrame = look
	if snap then
		enemy.root.CFrame = look + at
	end
end

local function stop(enemy: Enemy)
	enemy.humanoid:MoveTo(enemy.root.Position)
	enemy.humanoid.WalkSpeed = 0
end

-- Slides someone along the ground, easing off. Stops at walls.
local function slide(enemy: Enemy, way: Vector3, distance: number, time: number, thrown: boolean?): ()
	enemy.slide = { way = way, distance = distance, time = time, started = os.clock(), moved = 0, thrown = thrown, hit = { [enemy] = true } }
end

local function send(fight: any, ...: any)
	event:FireClient(fight.player, ...)
end

-- Every hit goes through here. token: anything newer that happens to them
-- (another hit, a catch) cancels what was planned for the old one.
local function hurt(fight: any, enemy: Enemy, damage: number)
	enemy.health = math.max(0, enemy.health - damage)
	enemy.model:SetAttribute("FlowHealth", enemy.health)
	if enemy.about.heavy and not enemy.worn and enemy.health <= enemy.about.health * C.WORN.share then
		enemy.worn = true
		enemy.model:SetAttribute("FlowWorn", true)
	end
end

-- Nobody else left on their feet?
local function lastOne(fight: any, enemy: Enemy): boolean
	for _, other in fight.enemies do
		if other ~= enemy and other.state ~= "out" and other.health > 0 then
			return false
		end
	end
	return true
end

local function putDown(fight: any, enemy: Enemy, floorTime: number, front: boolean?)
	setState(enemy, "down")
	enemy.onFront = front == true
	Tags.add(enemy.model, "Downed", if enemy.health <= 0 then 60 else floorTime + 1.25)
	enemy.token += 1
	local token = enemy.token
	if enemy.health <= 0 then
		setState(enemy, "out")
		return
	end
	task.delay(floorTime, function()
		if fight.over or enemy.token ~= token then
			return
		end
		send(fight, "GetUp", enemy.model, front)
		task.wait(1.25)
		if not fight.over and enemy.token == token then
			setState(enemy, "circle")
		end
	end)
end

local function stagger(fight: any, enemy: Enemy, way: Vector3, push: number, pushTime: number, stun: number)
	setState(enemy, "stunned")
	Tags.add(enemy.model, "Staggered", stun)
	Tags.add(enemy.model, "Slow", stun + 0.7, 0.55) -- still shaking it off
	enemy.token += 1
	local token = enemy.token
	stop(enemy)
	slide(enemy, way, push, pushTime)
	task.delay(stun, function()
		if not fight.over and enemy.token == token then
			setState(enemy, "circle")
		end
	end)
end

local function canHit(enemy: Enemy): boolean
	return enemy.state ~= "down" and enemy.state ~= "out" and enemy.state ~= "caught"
end

-- Wide open: dazed on their feet, guard gone. wait: until the daze shows.
local function open(fight: any, enemy: Enemy, seconds: number, wait: number)
	enemy.openUntil = os.clock() + seconds
	guardUp(enemy)
	local token = enemy.token
	task.delay(wait, function()
		if not fight.over and enemy.token == token then
			send(fight, "Daze", enemy.model)
		end
	end)
	task.delay(seconds, function()
		if not fight.over and enemy.token == token then
			send(fight, "Calm", enemy.model)
		end
	end)
end

-- Through a wall that can't hold them. The player's screen hears of it first,
-- while the wall is still there to take its colour from.
local function through(fight: any, wall: RaycastResult, way: Vector3, strength: number)
	send(fight, "Smash", { at = wall.Position, way = way, part = wall.Instance, strength = strength })
	smash(wall.Position, way, C.WALL.hole, wallParams.FilterDescendantsInstances)
end

-- Someone standing where another person lands or flies past is knocked back.
local function knockInto(fight: any, enemy: Enemy, way: Vector3, damage: number)
	hurt(fight, enemy, damage)
	if enemy.guarded and enemy.about.heavy and enemy.health > 0 then
		return -- doesn't budge
	end
	face(enemy, enemy.root.Position - way, true)
	if enemy.health <= 0 then
		stop(enemy)
		send(fight, "Play", enemy.model, if enemy.about.heavy then "HeavyFall" else "FlowHitC")
		slide(enemy, way, if enemy.about.heavy then 0.6 else 5, 0.4)
		putDown(fight, enemy, 0)
	else
		send(fight, "Play", enemy.model, "FlowHitA")
		stagger(fight, enemy, way, 2.5, 0.25, 0.9)
	end
end

---------------------------------------------------------------- limp bodies
-- Where every part is at one moment of a clip, so a body goes limp in the pose
-- it was thrown in. (Clips only play on the player's screen.)
local animations = game:GetService("ServerStorage"):WaitForChild("Animations") -- the full clips; players only get light copies (ServerStorage.ClipStore)
local poses: { [string]: { [string]: CFrame } } = {}
local function poseAt(clip: string, time: number): { [string]: CFrame }
	local key = clip .. time
	local found = poses[key]
	if not found then
		found = {}
		local frames = (animations:WaitForChild(clip) :: KeyframeSequence):GetKeyframes() :: { any }
		table.sort(frames, function(a, b) return a.Time < b.Time end)
		for i, frame in frames do
			if i > 1 and frame.Time > time + 0.01 then
				break
			end
			for _, pose in frame:GetDescendants() do
				if pose:IsA("Pose") then
					found[pose.Name] = pose.CFrame
				end
			end
		end
		poses[key] = found
	end
	return found
end

local function strikePose(enemy: Enemy, pose: { [string]: CFrame })
	local at: { [BasePart]: CFrame } = { [enemy.root] = enemy.root.CFrame }
	local torso = enemy.model:FindFirstChild("Torso") :: BasePart
	local function put(motor: any)
		if motor:IsA("Motor6D") and motor.Part0 and at[motor.Part0] and motor.Part1 then
			local cf = at[motor.Part0] * motor.C0 * (pose[motor.Part1.Name] or CFrame.identity) * motor.C1:Inverse()
			at[motor.Part1] = cf
			motor.Part1.CFrame = cf
		end
	end
	for _, item in enemy.root:GetChildren() do
		put(item)
	end
	for _, item in torso:GetChildren() do
		put(item)
	end
end

-- Back on their feet from wherever they ended up: the root goes where the first
-- moment of the get-up clip has their body lying as it does now.
local function standUp(enemy: Enemy): boolean
	local torso = enemy.model:FindFirstChild("Torso") :: BasePart
	local front = torso.CFrame.LookVector.Y < 0
	local joint = enemy.root:FindFirstChild("RootJoint") :: Motor6D
	local lying = joint.C0 * (poseAt(if front then "GetUpFront" else "GetUp", 0).Torso or CFrame.identity) * joint.C1:Inverse()
	local function yaw(v: Vector3): number
		return math.atan2(-v.X, -v.Z)
	end
	local turn = CFrame.Angles(0, yaw(torso.CFrame.UpVector) - yaw(lying.UpVector), 0)
	local here = torso.Position
	local spot = here - turn:VectorToWorldSpace(lying.Position)
	-- never through a wall
	local wall = workspace:Raycast(here + Vector3.yAxis, (spot - here) * FLAT, wallParams)
	if wall then
		spot = here
	end
	local floor = workspace:Raycast(Vector3.new(spot.X, here.Y + 3, spot.Z), Vector3.new(0, -20, 0), wallParams)
	local y = (if floor then floor.Position.Y else here.Y - 1) + 3 * enemy.model:GetScale()
	Ragdoll.off(enemy)
	for _, part in enemy.model:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end
	end
	enemy.root.CFrame = CFrame.new(spot.X, y, spot.Z) * turn
	enemy.humanoid.AutoRotate = false
	enemy.align.CFrame = turn
	enemy.align.Enabled = true
	return front
end

-- Thrown: limp, at a speed. Watches them all the way: whoever they hit is
-- knocked back, walls hurt, and once they've stopped they lie there a moment.
local throwBody
function throwBody(fight: any, enemy: Enemy, way: Vector3, throw: any, speed: number, rise: number)
	setState(enemy, "down")
	enemy.token += 1
	local token = enemy.token
	Tags.add(enemy.model, "Downed", 8)
	enemy.slide = nil
	enemy.align.Enabled = false
	local torso = enemy.model:FindFirstChild("Torso") :: BasePart
	enemy.root.Anchored = false
	Ragdoll.on(enemy)
	for _, part in enemy.model:GetChildren() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = way * speed + Vector3.yAxis * rise
		end
	end
	torso.AssemblyAngularVelocity = Vector3.yAxis:Cross(way) * (if throw.up > 25 then 9 else -5) + Vector3.yAxis * (fight.random:NextNumber() - 0.5) * 6
	send(fight, "Thrown", enemy.model)
	local hit: { [Enemy]: boolean } = throw.hit or { [enemy] = true }
	hit[enemy] = true
	local bowl: any = if enemy.about.heavy then C.BOWL.big else C.BOWL
	local reach = C.KNOCK_INTO + 0.4 + (bowl.reach or 0)
	local started, last, still, thudded, walled = os.clock(), torso.AssemblyLinearVelocity, 0, false, false
	while not fight.over and enemy.token == token and torso.Parent and os.clock() - started < 3.2 and still < 0.35 do
		local dt = RunService.Heartbeat:Wait()
		local now = torso.AssemblyLinearVelocity
		local fast = last * FLAT
		if fast.Magnitude > 8 and (throw.through or 0) < 2 then
			local along = fast.Unit
			local weak = workspace:Raycast(torso.Position, along * (fast.Magnitude * 0.05 + 2.4), wallParams)
			if weak and math.abs(weak.Normal.Y) < 0.5 and Walls.breaks(weak.Instance, fast.Magnitude * (if enemy.about.heavy then 1.7 else 1)) then
				throw.through = (throw.through or 0) + 1
				through(fight, weak, along, math.clamp(fast.Magnitude / 50, 0.6, 1.2))
				hurt(fight, enemy, throw.into * 0.7)
				for _, part in enemy.model:GetChildren() do
					if part:IsA("BasePart") then
						part.AssemblyLinearVelocity = along * fast.Magnitude * 0.7 + Vector3.yAxis * part.AssemblyLinearVelocity.Y
					end
				end
				now = torso.AssemblyLinearVelocity
				last = now
			end
		end
		local before, after = (last * FLAT).Magnitude, (now * FLAT).Magnitude
		if before > throw.wallSpeed and after < before * 0.55 and not walled then
			local along = (last * FLAT).Unit
			local wall = workspace:Raycast(torso.Position - along, along * 5, wallParams)
			if wall and math.abs(wall.Normal.Y) < 0.5 then
				walled = true
				hurt(fight, enemy, throw.into)
				send(fight, "Wall", enemy.model, { at = wall.Position, normal = wall.Normal, part = wall.Instance,
					size = math.clamp(before / 40, 0.8, 1.6) * (if enemy.about.heavy then 1.3 else 1) })
			end
		end
		if after > 9 then
			for _, other in fight.enemies do
				if not hit[other] and canHit(other) and ((other.root.Position - torso.Position) * FLAT).Magnitude < reach and math.abs(other.root.Position.Y - torso.Position.Y) < 5 then
					hit[other] = true
					local off = flat(way + flat(other.root.Position - torso.Position) * 0.6)
					local damage = throw.into * (bowl.damage or 1)
					-- A Heavy on his feet only goes down to a Heavy.
					local solid = other.about.heavy and not enemy.about.heavy and other.health > damage
					if after < C.BOWL.least or solid then
						knockInto(fight, other, off, damage)
						if solid then
							send(fight, "Bowled", other.model, 0.8)
						end
					else
						hurt(fight, other, damage)
						stop(other)
						send(fight, "Bowled", other.model, if enemy.about.heavy then 1.3 else 1, throw.credit)
						task.spawn(throwBody, fight, other, off, { up = C.BOWL.up, into = throw.into * C.BOWL.relay, wallSpeed = throw.wallSpeed, hit = hit, credit = throw.credit },
							after * bowl.pass * (if other.about.heavy then 0.6 else 1), C.BOWL.up)
					end
					for _, part in enemy.model:GetChildren() do
						if part:IsA("BasePart") then
							part.AssemblyLinearVelocity *= Vector3.new(bowl.keep, 1, bowl.keep)
						end
					end
					now = torso.AssemblyLinearVelocity -- or losing speed here looks like a wall
					after = (now * FLAT).Magnitude
				end
			end
		end
		if not thudded and os.clock() - started > 0.08 then
			local floor = workspace:Raycast(torso.Position, Vector3.new(0, -2, 0), wallParams)
			if floor then
				thudded = true
				for _, part in enemy.model:GetChildren() do -- the ground takes the speed out of them
					if part:IsA("BasePart") then
						part.AssemblyLinearVelocity *= Vector3.new(0.5, 1, 0.5)
					end
				end
				send(fight, "Thud", enemy.model, throw.up > 25)
			end
		end
		still = if now.Magnitude < 2.5 then still + dt else 0
		last = now
	end
	if fight.over or enemy.token ~= token or not torso.Parent then
		return
	end
	if enemy.health <= 0 then
		setState(enemy, "out")
		return
	end
	task.wait(0.7)
	if fight.over or enemy.token ~= token then
		return
	end
	local front = standUp(enemy)
	send(fight, "GetUp", enemy.model, front)
	task.wait(1.25)
	if not fight.over and enemy.token == token then
		Tags.clear(enemy.model, "Downed")
		setState(enemy, "circle")
	end
end

---------------------------------------------------------------- hurting the player
-- hit: { damage, push, down }. Nobody dies: out of health, you're on the floor
-- and the test is over.
local finish: (Player) -> ()
local function harm(fight: any, enemy: Enemy, hit: any, quiet: boolean?)
	local humanoid = fight.character:FindFirstChildOfClass("Humanoid") :: Humanoid?
	if not humanoid or fight.lost then
		return
	end
	local now = os.clock()
	local also = now < (fight.pileUntil or 0) -- someone else's fist, in the same moment
	if not quiet and not also then
		fight.pileUntil = now + 0.25
	end
	local damage = if fight.character:FindFirstChildOfClass("ForceField") then 0 else hit.damage
	local lost = humanoid.Health - damage < 1
	humanoid.Health = math.max(humanoid.Health - damage, 1)
	local down = hit.down or lost
	if hit.down and not quiet then
		fight.wallUntil = os.clock() + 1.2
		fight.flungUntil, fight.flungBy = os.clock() + 1.2, enemy
	end
	if also and not quiet and not down then
		send(fight, "Also", enemy.model)
	elseif not quiet then
		send(fight, "Hurt", enemy.model, { damage = damage, push = hit.push, down = down, lost = lost })
	elseif lost then
		send(fight, "Lost")
	end
	local safe = if down then 2.4 else 0.8
	fight.safeUntil = os.clock() + safe
	fight.untouchable = os.clock() + safe -- except fists landing together (pileUntil, see swing)
	if not down then
		Tags.add(fight.character, "Staggered", C.PLAYER_STUN)
	end
	if lost then
		fight.lost = true
		fight.safeUntil, fight.showUntil = math.huge, math.huge
		task.delay(C.LOSE_TIME, function()
			if not fight.over then
				humanoid.Health = math.max(humanoid.Health, C.HEALTH_AFTER)
				finish(fight.player)
			end
		end)
	end
end

---------------------------------------------------------------- what the player does
local function find(fight: any, model: any): Enemy?
	for _, enemy in fight.enemies do
		if enemy.model == model then
			return enemy
		end
	end
	return nil
end

local actions: { [string]: (any, ...any) -> () } = {}

-- The leap has started: hold them still, then hurt them when it lands.
function actions.Strike(fight: any, model: any, index: any, delay: any, how: any)
	local enemy = find(fight, model)
	local strike = if index == "Break" then C.BREAK else C.STRIKES[index]
	how = if type(how) == "table" then how else {}
	local root = rootOf(fight.player)
	if not enemy or not strike or not root or type(delay) ~= "number" or not canHit(enemy)
		or (root.Position - enemy.root.Position).Magnitude > C.REACH + 6 then
		return
	end
	if how.guarded then
		return -- bounces off; they carry on with what they were doing
	end
	how.sharp = how.sharp and os.clock() < (fight.sharpUntil or 0)
	if how.sharp then
		fight.sharpUntil = 0
	end
	enemy.token += 1
	local token = enemy.token
	local way = flat(enemy.root.Position - root.Position)
	setState(enemy, "stunned")
	stop(enemy)
	face(enemy, root.Position, true)
	task.delay(math.clamp(delay, 0, 0.6), function()
		if fight.over or enemy.token ~= token then
			return
		end
		hurt(fight, enemy, C.damage(strike, enemy.kind, how))
		if strike.open and enemy.health > 0 then
			stagger(fight, enemy, way, strike.push * (if enemy.about.heavy then 0.5 else 1), strike.pushTime, strike.open)
			open(fight, enemy, strike.open, 0.8)
		elseif enemy.about.heavy and enemy.health <= 0 then
			slide(enemy, way, 0.6, 0.4) -- topples where he stands (HeavyFall, shown by the client)
			putDown(fight, enemy, 0)
		elseif C.falls(strike, enemy.kind, enemy.health) then
			if not strike.down then
				send(fight, "Play", enemy.model, "FlowHitC") -- that one finished them
			end
			slide(enemy, way, if strike.down then strike.push else 5, 0.42 * (if enemy.health <= 0 and lastOne(fight, enemy) and fight.slowLast then C.LAST.slide else 1), true)
			putDown(fight, enemy, 1.5, strike.front)
		elseif enemy.about.heavy then
			stagger(fight, enemy, way, math.min(strike.push, 1.5) * 0.5, strike.pushTime, strike.stun or 1.2)
		else
			stagger(fight, enemy, way, strike.push, strike.pushTime, strike.stun)
		end
	end)
end

local function letGo(enemy: Enemy)
	enemy.token += 1
	enemy.root.Anchored = false
	if enemy.held then
		enemy.held()
		enemy.held = nil
	end
	setState(enemy, "circle")
end

-- The player was stopped mid-leap: let whoever they were going for go.
function actions.Dropped(fight: any, model: any)
	local enemy = find(fight, model)
	if enemy and (enemy.state == "stunned" or enemy.state == "caught") then
		letGo(enemy)
	end
	if enemy and fight.grabbed == enemy then
		fight.grabbed = nil
	end
end

-- A dodge: nothing lands on them for a moment.
-- close: at the last moment. Only if that's unlocked and someone is swinging.
function actions.Dodge(fight: any, close: any)
	if os.clock() - (fight.dodgedAt or 0) > C.DODGE.time + C.DODGE.cooldown * 0.85 then
		fight.dodgedAt = os.clock()
		fight.safeUntil = math.max(fight.safeUntil, os.clock() + C.DODGE.safe)
		fight.untouchable = os.clock() + C.DODGE.safe
		if close and Unlocks.has(fight.player, "CloseDodge") then
			local swinging = false
			for _, enemy in fight.enemies do
				swinging = swinging or enemy.state == "swing"
			end
			if swinging then
				local now = os.clock()
				fight.sharpUntil = now + C.CLOSE.lasts + 0.6 -- (the strike has to get there)
				fight.untouchable, fight.safeUntil = now + C.CLOSE.safe, math.max(fight.safeUntil, now + C.CLOSE.safe + 0.3)
				for _, enemy in fight.enemies do
					Tags.add(enemy.model, "Slow", C.CLOSE.crowd[1], C.CLOSE.crowd[2])
				end
			end
		end
	end
end

-- Holds someone still in the player's grip, or waiting their turn.
local function seize(enemy: Enemy, toward: Vector3, seconds: number)
	enemy.token += 1
	setState(enemy, "caught")
	enemy.slide = nil
	stop(enemy)
	face(enemy, toward, true)
	enemy.root.Anchored = true
	enemy.held = Tags.add(enemy.model, "Held", seconds)
	local token = enemy.token
	task.delay(seconds, function() -- never left hanging
		if enemy.token == token and enemy.root.Parent then
			letGo(enemy)
		end
	end)
end

-- Grabs. The player's screen picks the moves and says when they land.
local function holding(fight: any, model: any): Enemy?
	local enemy = find(fight, model)
	return if enemy and enemy.state == "caught" and fight.grabbed == enemy then enemy else nil
end
local function unhold(fight: any, enemy: Enemy)
	enemy.token += 1
	enemy.root.Anchored = false
	enemy.root:SetNetworkOwner(nil)
	if enemy.held then
		enemy.held()
		enemy.held = nil
	end
	fight.grabbed = nil
end

function actions.Grab(fight: any, model: any, behind: any)
	local enemy = find(fight, model)
	local root = rootOf(fight.player)
	if not enemy or not root or fight.grabbed or not canHit(enemy) or (root.Position - enemy.root.Position).Magnitude > C.GRAB.reach + 5 then
		send(fight, "NoCatch", model)
		return
	end
	if enemy.about.heavy and enemy.guarded then
		-- Too strong to hold straight away.
		local tries = (enemy.model:GetAttribute("FlowGrabs") or 0) + 1
		enemy.model:SetAttribute("FlowGrabs", if tries >= C.GRAB.heavy then 0 else tries)
		if tries < C.GRAB.heavy then
			return
		end
	end
	seize(enemy, if behind then enemy.root.Position * 2 - root.Position else root.Position, 9)
	fight.grabbed = enemy
	fight.bargeAt = os.clock() + fight.random:NextNumber(C.BARGE_EVERY[1], C.BARGE_EVERY[2])
end

function actions.GrabHit(fight: any, model: any, name: any)
	local enemy, move = holding(fight, model), C.GRABS[name]
	if enemy and move and move.keep then
		hurt(fight, enemy, math.min(move.damage, enemy.health - 1)) -- the one that finishes them puts them down
	end
end

-- A move that ends the hold is under way: nobody gets in the middle of it.
function actions.GrabSafe(fight: any, model: any, seconds: any)
	if holding(fight, model) and type(seconds) == "number" then
		fight.untouchable = math.max(fight.untouchable, os.clock() + math.clamp(seconds, 0, 1.6))
	end
end

function actions.GrabEnd(fight: any, model: any, name: any)
	local enemy, move = holding(fight, model), C.GRABS[name]
	if not enemy or not move then
		return
	end
	unhold(fight, enemy)
	hurt(fight, enemy, move.damage)
	putDown(fight, enemy, 1.5, move.front)
	if move.splash then
		for _, other in fight.enemies do
			local offset = other.root.Position - enemy.root.Position
			if other ~= enemy and canHit(other) and offset.Magnitude < move.splash then
				knockInto(fight, other, flat(offset), 10)
			end
		end
	end
	fight.safeUntil = math.max(fight.safeUntil, os.clock() + move.after)
end

-- Held too long: they break loose and you're the one off balance.
function actions.GrabLoose(fight: any, model: any)
	local enemy = holding(fight, model)
	local root = rootOf(fight.player)
	if enemy and root then
		unhold(fight, enemy)
		stagger(fight, enemy, flat(enemy.root.Position - root.Position), 1, 0.3, 0.95)
	end
end

function actions.Throw(fight: any, model: any, way: any, name: any)
	local enemy, throw = holding(fight, model), C.THROWS[name]
	local root = rootOf(fight.player)
	if not enemy or not root or type(throw) ~= "table" or typeof(way) ~= "Vector3" or way ~= way then
		return
	end
	way = flat(way)
	unhold(fight, enemy)
	hurt(fight, enemy, throw.damage)
	local at = root.Position + way * C.GRAB_APART
	enemy.root.CFrame = CFrame.lookAt(Vector3.new(at.X, enemy.root.Position.Y, at.Z), Vector3.new(at.X, enemy.root.Position.Y, at.Z) - way)
	strikePose(enemy, poseAt(name .. "Taken", throw.hit))
	-- The harder you can throw, the further they leave the ground.
	local power = (1 + (Stats.force(fight.player) - 1) * C.THROWS.strength) * (if enemy.about.heavy then C.THROWS.heavy else 1)
	fight.safeUntil = math.max(fight.safeUntil, os.clock() + 0.5)
	throwBody(fight, enemy, way, { up = throw.up, into = throw.into, wallSpeed = C.THROWS.wall, credit = true }, throw.speed * power, throw.up * power)
end

-- Several swung at once and the player pressed again: this one is answered too.
-- both: he keeps swinging, into the friend you're about to put in the way (Pair).
-- Otherwise his punch is slapped aside and he stumbles on past, on that side.
function actions.Answer(fight: any, model: any, both: any, side: any)
	local enemy = find(fight, model)
	local root = rootOf(fight.player)
	if enemy and root and enemy.state == "swing" and not enemy.about.heavy then
		local from, to = enemy.root.Position, root.Position
		seize(enemy, to, 4)
		fight.safeUntil = os.clock() + 2.5
		if both ~= true then
			local ahead = flat(to - from)
			local spot = to + ahead * C.PAST.beyond + ahead:Cross(Vector3.yAxis) * C.PAST.wide * (if side == -1 then -1 else 1)
			face(enemy, spot, true)
			slide(enemy, flat(spot - from), ((spot - from) * FLAT).Magnitude, C.PAST.time)
			local token = enemy.token
			task.delay(C.PAST.turns, function()
				if enemy.token == token and root.Parent then
					face(enemy, root.Position, true)
				end
			end)
		end
	else
		send(fight, "NoAnswer", model)
	end
end

-- One move for two: `first` is swung round in front of `second`, whose punch he
-- takes; then `second` is hit. stand: where the player ends up. way: from there
-- to `second`. time: until the punch lands.
function actions.Pair(fight: any, first: any, second: any, stand: any, way: any, time: any)
	local a, b = find(fight, first), find(fight, second)
	local root = rootOf(fight.player)
	if not a or not b or a == b or a.state ~= "caught" or b.state ~= "caught" or not root
		or typeof(stand) ~= "Vector3" or stand ~= stand or typeof(way) ~= "Vector3" or way ~= way or type(time) ~= "number"
		or (stand - root.Position).Magnitude > 12 then
		return
	end
	way = flat(way)
	time = math.clamp(time, 0.1, 0.6)
	a.token += 1
	b.token += 1
	local tokenA, tokenB = a.token, b.token
	a.slide, b.slide = nil, nil
	fight.safeUntil = os.clock() + time + C.PAIR.step + C.PAIR.after + 0.35
	local function free(enemy: Enemy)
		enemy.root.Anchored = false
		enemy.root:SetNetworkOwner(nil)
		if enemy.held then
			enemy.held()
			enemy.held = nil
		end
	end
	local from, started = root.Position, os.clock()
	local out = flat(a.root.Position - from)
	local was = math.atan2(-out.X, -out.Z)
	local turn = (math.atan2(-way.X, -way.Z) - was + math.pi) % (2 * math.pi) - math.pi
	local bFrom, bTo = b.root.Position, stand + way * C.PAIR.far
	repeat
		local x = math.min((os.clock() - started) / time, 1)
		local eased = x * x * (3 - 2 * x)
		local center = from:Lerp(stand, eased)
		local look = CFrame.Angles(0, was + turn * eased, 0)
		if a.token == tokenA and a.root.Parent then
			local at = center + look.LookVector * C.GRAB_APART
			a.align.CFrame = look * CFrame.Angles(0, math.pi, 0)
			a.root.CFrame = a.align.CFrame + Vector3.new(at.X, a.root.Position.Y, at.Z)
		end
		if b.token == tokenB and b.root.Parent then
			local at = bFrom:Lerp(bTo, eased)
			b.align.CFrame = CFrame.lookAt(Vector3.zero, -way)
			b.root.CFrame = b.align.CFrame + Vector3.new(at.X, b.root.Position.Y, at.Z)
		end
		if x < 1 then
			RunService.Heartbeat:Wait()
		end
	until x >= 1 or fight.over
	if fight.over then
		return
	end
	if a.token == tokenA then
		hurt(fight, a, C.PAIR.damage[1])
		free(a)
		-- Out from under your feet, to whichever side has room.
		local aside = way:Cross(Vector3.yAxis)
		if workspace:Raycast(a.root.Position, aside * (C.PAIR.aside + 1.5), wallParams) then
			aside = -aside
		end
		slide(a, aside, C.PAIR.aside, 0.45)
		putDown(fight, a, 1.7, true)
	end
	task.wait(C.PAIR.step)
	if not fight.over and b.token == tokenB then
		hurt(fight, b, C.PAIR.damage[2])
		free(b)
		slide(b, way, C.PAIR.push, 0.4 * (if b.health <= 0 and lastOne(fight, b) and fight.slowLast then C.LAST.slide else 1), true)
		putDown(fight, b, 1.6)
	end
end

function actions.Catch(fight: any, model: any)
	local enemy = find(fight, model)
	local root = rootOf(fight.player)
	if not enemy or not root or enemy.state ~= "swing" or enemy.about.heavy or os.clock() - enemy.since > (enemy.lands or C.SWING) + C.GRACE + 0.05
		or (root.Position - enemy.root.Position).Magnitude > C.COUNTER_REACH + 4 then
		send(fight, "NoCatch", model)
		return
	end
	seize(enemy, root.Position, 2.5)
	fight.safeUntil = os.clock() + 2
	for _, other in fight.enemies do
		if other ~= enemy then
			Tags.add(other.model, "Slow", C.SLOW_CROWD[1], C.SLOW_CROWD[2])
		end
	end
end

-- A knockout has started: they're yours, nobody interrupts, and the others
-- step back to give you room.
function actions.Knockout(fight: any, model: any, seenFrom: any)
	local enemy = find(fight, model)
	local root = rootOf(fight.player)
	if not enemy or not root or not canHit(enemy) or (root.Position - enemy.root.Position).Magnitude > C.REACH + 6 then
		send(fight, "NoCatch", model)
		return
	end
	fight.seenFrom = if typeof(seenFrom) == "Vector3" and seenFrom == seenFrom then math.atan2(seenFrom.Z, seenFrom.X) else nil
	seize(enemy, root.Position, 5)
	local untilThen = os.clock() + 5
	fight.showUntil, fight.safeUntil, fight.untouchable, fight.group = untilThen, untilThen, untilThen, {}
	for _, other in fight.enemies do
		if other ~= enemy and (other.state == "attack" or other.state == "swing") then
			other.token += 1
			other.slide = nil
			setState(other, "circle")
		end
	end
end

-- A wall finisher: they're shoved back to the spot in front of the wall that
-- both clips are made for.
function actions.ToWall(fight: any, model: any, stand: any, time: any)
	local enemy = find(fight, model)
	if not enemy or enemy.state ~= "caught" or typeof(stand) ~= "CFrame" or type(time) ~= "number" or stand ~= stand
		or (stand.Position - enemy.root.Position).Magnitude > C.WALL_NEAR + 3 then
		return
	end
	local token = enemy.token
	task.wait(math.clamp(time, 0, 0.4))
	if not fight.over and enemy.token == token then
		enemy.align.CFrame = stand.Rotation
		enemy.root.CFrame = stand
	end
end

function actions.Finish(fight: any, model: any, how: any, way: any)
	local enemy = find(fight, model)
	local root = rootOf(fight.player)
	if not enemy or enemy.state ~= "caught" or not root then
		return
	end
	local through = how == "Through" and typeof(way) == "Vector3" and way == way and way.Magnitude > 0.5
	if how == "Knockout" or through then
		hurt(fight, enemy, 1000)
		enemy.finished = true -- nobody gets him up from that
		enemy.token += 1
		enemy.root.Anchored = false
		enemy.root:SetNetworkOwner(nil)
		if enemy.held then
			enemy.held()
			enemy.held = nil
		end
		if through then -- kicked out the other side of the wall (throwBody breaks it)
			strikePose(enemy, poseAt("KnockedWallC", 1.05))
			task.spawn(throwBody, fight, enemy, flat(way), { up = C.WALL_THROUGH.up, into = 18, wallSpeed = C.THROWS.wall, credit = true }, C.WALL_THROUGH.speed, C.WALL_THROUGH.up)
		else
			putDown(fight, enemy, 0)
		end
		local now = os.clock()
		fight.showUntil, fight.safeUntil, fight.untouchable = now + 1.1, now + 1.4, now + 0.9
		return
	end
	enemy.token += 1
	local token = enemy.token
	local way = flat(enemy.root.Position - root.Position)
	local slam = how == "Slam"
	local move = if slam then C.SLAM elseif how == "Next" then C.NEXT else C.ELBOW
	if how == "Next" then -- he may still be stumbling past
		enemy.slide = nil
		face(enemy, root.Position, true)
	end
	fight.safeUntil = os.clock() + move.time + move.after + 0.25
	task.wait(move.time)
	if fight.over or enemy.token ~= token then
		return
	end
	hurt(fight, enemy, move.damage)
	enemy.root.Anchored = false
	enemy.root:SetNetworkOwner(nil)
	if enemy.held then
		enemy.held()
	end
	if slam then
		for _, other in fight.enemies do
			local offset = other.root.Position - enemy.root.Position
			if other ~= enemy and canHit(other) and offset.Magnitude < C.SLAM.splash then
				knockInto(fight, other, flat(offset), 10)
			end
		end
	else
		slide(enemy, way, move.push, move.pushTime * (if enemy.health <= 0 and lastOne(fight, enemy) and fight.slowLast then C.LAST.slide else 1), true)
	end
	putDown(fight, enemy, if slam then 2 else 1.5)
end

-- The player's screen says when a Heavy's hit put them into a wall. short: how
-- many studs of the flight the wall cut off. Once per hit.
-- point, way: only if it gave way and they went through.
function actions.IntoWall(fight: any, short: any, point: any, way: any)
	local root = rootOf(fight.player)
	if root and typeof(point) == "Vector3" and typeof(way) == "Vector3" and way.Magnitude > 0.5
		and (point - root.Position).Magnitude < 14 and os.clock() < (fight.wallUntil or 0) then
		smash(point, way, C.WALL.hole, wallParams.FilterDescendantsInstances)
	end
	if type(short) == "number" and short >= C.WALL.least and os.clock() < (fight.wallUntil or 0) then
		fight.wallUntil = 0
		harm(fight, nil :: any, { damage = math.min(C.WALL.damage + short * C.WALL.each, C.WALL.most), down = true }, true)
	end
end

-- Sent flying by a Heavy, straight into someone.
function actions.Flung(fight: any, model: any, way: any)
	local enemy = find(fight, model)
	local root = rootOf(fight.player)
	if not enemy or not root or typeof(way) ~= "Vector3" or way ~= way or os.clock() > (fight.flungUntil or 0) or enemy == fight.flungBy
		or not canHit(enemy) or (enemy.root.Position - root.Position).Magnitude > 10 then
		return
	end
	way = flat(way + flat(enemy.root.Position - root.Position) * 0.6)
	send(fight, "Bowled", enemy.model, 0.8, true)
	if enemy.about.heavy then
		knockInto(fight, enemy, way, C.FLUNG.damage)
	else
		hurt(fight, enemy, C.FLUNG.damage)
		stop(enemy)
		throwBody(fight, enemy, way, { up = C.FLUNG.up, into = C.FLUNG.damage, wallSpeed = C.THROWS.wall, credit = true }, C.FLUNG.speed, C.FLUNG.up)
	end
end

---------------------------------------------------------------- the crowd
local function clear(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, wallParams) == nil
end

-- Charged, missed, and can't stop: on into the wall behind you, if there is one.
local function overrun(fight: any, enemy: Enemy): boolean
	local way = flat(enemy.root.CFrame.LookVector)
	local wall = workspace:Raycast(enemy.root.Position, way * C.CRASH.run, wallParams)
	if not wall or math.abs(wall.Normal.Y) > 0.5 then
		return false
	end
	local token = enemy.token
	local distance = math.max(wall.Distance - 1.6, 0)
	local time = math.max(distance / C.CRASH.speed, 0.05)
	slide(enemy, way, distance, time)
	task.wait(time)
	if fight.over or enemy.token ~= token then
		return true
	end
	local gives = Walls.breaks(wall.Instance, C.CRASH.force)
	if gives then
		through(fight, wall, way, 1.2)
	end
	hurt(fight, enemy, math.min(C.CRASH.damage, enemy.health - 1))
	send(fight, "Play", enemy.model, "HeavyReel")
	if not gives then
		send(fight, "Wall", enemy.model, { at = wall.Position, normal = wall.Normal, part = wall.Instance, size = 1.8 })
	end
	stagger(fight, enemy, if gives then way else -way, if gives then 5 else 1.5, 0.3, C.CRASH.dazed)
	open(fight, enemy, C.CRASH.dazed, 0.7)
	return true
end

-- Pulls a friend who is out back to his feet. Hitting the one who helps stops it.
local function helpUp(fight: any, friend: Enemy, fallen: Enemy)
	fight.helper = friend
	friend.token += 1
	local token = friend.token
	setState(friend, "help")
	local function going(): boolean
		return not fight.over and friend.token == token and friend.state == "help" and fallen.state == "out"
	end
	local function done(rest: number)
		fight.helper = nil
		fight.helpAt = os.clock() + rest
		if not fight.over and friend.token == token then
			setState(friend, "circle")
		end
	end
	local giveUp = os.clock() + 4.5
	local torso = fallen.model:FindFirstChild("Torso") :: BasePart
	while true do
		local goal = if fallen.ragdoll then torso.Position else fallen.root.Position + fallen.root.CFrame.LookVector * C.HELP.apart
		if ((goal - friend.root.Position) * FLAT).Magnitude < (if fallen.ragdoll then 4 else 1) then
			break
		end
		if not going() or os.clock() > giveUp then
			done(2)
			return
		end
		face(friend, goal)
		friend.humanoid.WalkSpeed = 15 * Tags.speed(friend.model)
		friend.humanoid:MoveTo(goal)
		task.wait(0.1)
	end
	if not going() then
		done(2)
		return
	end
	stop(friend)
	if fallen.ragdoll then
		standUp(fallen)
	end
	local spot = fallen.root.Position + fallen.root.CFrame.LookVector * C.HELP.apart
	local offset = (spot - friend.root.Position) * FLAT
	if offset.Magnitude > 0.1 then
		slide(friend, offset.Unit, offset.Magnitude, 0.2)
	end
	send(fight, "Help", friend.model, fallen.model, C.HELP.speed)
	local ends = os.clock() + C.HELP.clip / C.HELP.speed
	while os.clock() < ends do
		face(friend, fallen.root.Position)
		task.wait(0.05)
		if not going() then
			if not fight.over then
				send(fight, "HelpStopped", fallen.model)
			end
			done(C.HELP.rest)
			return
		end
	end
	fallen.helped = true
	fallen.health = C.HELP.health
	fallen.model:SetAttribute("FlowHealth", fallen.health)
	fallen.token += 1
	Tags.clear(fallen.model, "Downed")
	setState(fallen, "circle")
	done(C.HELP.rest)
end

local function lookForHelp(fight: any, center: Vector3, standing: number, now: number)
	if fight.lost or fight.helper or standing < 2 or now < (fight.helpAt or 0) or now < (fight.showUntil or 0) then
		return
	end
	for _, fallen in fight.enemies do
		local torso = fallen.model:FindFirstChild("Torso") :: BasePart?
		if torso and fallen.state == "out" and not fallen.helped and not fallen.finished and not fallen.about.heavy and not fallen.onFront
			and now - fallen.since > C.HELP.after and not (fallen.ragdoll and torso.CFrame.LookVector.Y < 0)
			and ((torso.Position - center) * FLAT).Magnitude > C.HELP.room then
			local friend: Enemy?, nearest = nil, 24
			for _, enemy in fight.enemies do
				local gap = ((enemy.root.Position - torso.Position) * FLAT).Magnitude
				if enemy.state == "circle" and not enemy.about.heavy and gap < nearest and clear(enemy.root.Position, torso.Position + Vector3.yAxis * 1.5) then
					friend, nearest = enemy, gap
				end
			end
			if friend then
				task.spawn(helpUp, fight, friend, fallen)
				return
			end
		end
	end
end

-- The player got out from between them and the swing keeps going: whoever is
-- in front of it takes it instead.
local function friendly(fight: any, enemy: Enemy, reach: number): boolean
	if os.clock() - (fight.dodgedAt or 0) > C.FRIENDLY.since then
		return false
	end
	local look = flat(enemy.root.CFrame.LookVector)
	local victim: Enemy?, nearest = nil, reach
	for _, other in fight.enemies do
		local offset = (other.root.Position - enemy.root.Position) * FLAT
		if other ~= enemy and canHit(other) and offset.Magnitude < nearest and offset.Magnitude > 0.05 and offset.Unit:Dot(look) > 0.6 then
			victim, nearest = other, offset.Magnitude
		end
	end
	if not victim then
		return false
	end
	local way = flat(look + flat(victim.root.Position - enemy.root.Position))
	if nearest > C.APART + 0.4 then -- stumbles on after his own fist
		face(enemy, victim.root.Position, true)
		slide(enemy, flat(victim.root.Position - enemy.root.Position), nearest - C.APART, 0.1)
	end
	send(fight, "Bowled", victim.model, if enemy.about.heavy then 1.2 else 0.7, true)
	if enemy.about.heavy and not victim.about.heavy then
		hurt(fight, victim, C.FRIENDLY.heavy)
		stop(victim)
		task.spawn(throwBody, fight, victim, way, { up = C.FRIENDLY.up, into = 12, wallSpeed = C.THROWS.wall, credit = true }, C.FRIENDLY.speed, C.FRIENDLY.up)
	else
		knockInto(fight, victim, way, C.FRIENDLY.damage)
	end
	return true
end

-- One swing: a big wind-up you can read, a step in, and it lands at C.SWING.
-- A Heavy picks from C.HEAVY; rush: the charge, started from further away.
local function swing(fight: any, enemy: Enemy, others: number, rush: any?)
	local attack = rush or (enemy.about.heavy and C.HEAVY[folder:GetAttribute("TestHeavy") or fight.random:NextInteger(1, #C.HEAVY)]) or nil
	setState(enemy, "swing")
	enemy.token += 1
	local token = enemy.token
	stop(enemy)
	local lands = (if attack then attack.lands else enemy.about.swing or C.SWING) * (if enemy.worn then C.WORN.swing else 1) + C.GROUP_EXTRA * others
	enemy.lands = lands
	send(fight, "Swing", enemy.model, lands, attack)
	local function mine(): boolean
		return not fight.over and enemy.token == token
	end
	local root = rootOf(fight.player)
	local reach = attack and attack.reach or C.SWING_REACH
	-- Steps in and lands it. nil: something else happened to them meanwhile.
	local function blow(wait: number, step: number, most: number): boolean?
		task.wait(wait - step)
		root = rootOf(fight.player)
		if not mine() or not root then
			return nil
		end
		local offset = (root.Position - enemy.root.Position) * FLAT
		face(enemy, root.Position, true)
		slide(enemy, flat(offset), math.clamp(offset.Magnitude - C.APART, 0, most), step)
		task.wait(step + C.GRACE)
		if not mine() or not root.Parent then
			return nil
		end
		-- Swinging together, everyone you didn't answer hits you, not just the first.
		return ((root.Position - enemy.root.Position) * FLAT).Magnitude < reach
			and (os.clock() > fight.untouchable or (not attack and os.clock() < (fight.pileUntil or 0)))
	end
	local hit = attack or C.HITS[enemy.kind]
	local landed = blow(lands, if attack and attack.runs then attack.runs else 0.18, if attack and attack.most then attack.most else 4)
	if attack and attack.again and landed ~= nil then
		if landed then -- the first of two: you still have the second coming
			harm(fight, enemy, hit)
			fight.untouchable = 0
		end
		hit = attack.second
		reach = hit.reach or reach
		landed = blow(attack.again - C.GRACE, 0.18, 6)
	end
	if landed == nil then
		return
	end
	if landed then
		local friend = fight.grabbed
		if attack and attack.barge and friend then -- they got their friend out
			unhold(fight, friend)
			stagger(fight, friend, -friend.root.CFrame.LookVector, 2, 0.3, 0.6)
		end
		if attack and attack.toss then
			-- A hand round your neck: both clips run together from here.
			send(fight, "Tossed", enemy.model)
			fight.wallUntil = os.clock() + 3
			fight.flungUntil, fight.flungBy = os.clock() + 3, enemy
			fight.safeUntil, fight.untouchable = os.clock() + 3.4, os.clock() + 3.4
			task.wait(C.TOSS.slam - attack.hit)
			if not fight.over then
				harm(fight, enemy, hit, true)
			end
		else
			harm(fight, enemy, hit)
		end
	end
	if not landed then
		friendly(fight, enemy, C.FRIENDLY.reach + (if attack and attack.rush then 3 else 0))
	end
	if landed then
		-- (done above)
	elseif attack and attack.rush and overrun(fight, enemy) then
		return
	elseif enemy.about.open then
		-- Threw everything into it and hit nothing.
		stagger(fight, enemy, enemy.root.CFrame.LookVector, 1, 0.3, enemy.about.open)
		open(fight, enemy, enemy.about.open, 0.3)
		return
	end
	task.wait(0.35)
	if mine() then
		setState(enemy, "circle")
	end
end

local function think(fight: any, root: BasePart)
	local now = os.clock()
	local center = root.Position
	local attacking, standing = false, 0
	for _, enemy in fight.enemies do
		guardUp(enemy)
		attacking = attacking or enemy.state == "attack" or enemy.state == "swing"
		standing += if enemy.state ~= "out" then 1 else 0
	end

	-- Got hold of one of them? The others come to get him out, one at a time.
	if fight.grabbed and fight.grabbed.state ~= "caught" then
		fight.grabbed = nil
	end
	if fight.grabbed and not fight.lost then
		fight.nextAttack = math.max(fight.nextAttack, now + 0.6)
		for _, enemy in fight.group do
			if enemy.state == "attack" then
				setState(enemy, "circle")
			end
		end
		fight.group = {}
		if now > fight.bargeAt and now > fight.untouchable then
			local friend: Enemy?, nearest = nil, 15
			for _, enemy in fight.enemies do
				local gap = ((enemy.root.Position - center) * FLAT).Magnitude
				if enemy.state == "circle" and not enemy.about.heavy and gap < nearest and clear(enemy.root.Position, center) then
					friend, nearest = enemy, gap
				end
			end
			if friend then
				fight.bargeAt = now + C.BARGE.lands + fight.random:NextNumber(C.BARGE_EVERY[1], C.BARGE_EVERY[2])
				task.spawn(swing, fight, friend, 0, C.BARGE)
			end
		end
	-- One at a time, with a breath in between.
	elseif attacking then
		fight.nextAttack = now + fight.random:NextNumber(C.REST[1], C.REST[2])
	elseif now > fight.nextAttack and now > fight.safeUntil then
		local ready = {}
		for _, enemy in fight.enemies do
			if enemy.state == "circle" and enemy ~= fight.lastAttacker or (standing == 1 and enemy.state == "circle") then
				if now > enemy.tauntUntil and (enemy.root.Position - center).Magnitude < 16 and clear(enemy.root.Position, center) then
					table.insert(ready, enemy)
				end
			end
		end
		if #ready > 0 then
			local enemy = table.remove(ready, fight.random:NextInteger(1, #ready))
			fight.lastAttacker = enemy
			local roll = fight.random:NextNumber()
			local wantedNow = if enemy.about.heavy or roll < C.GROUP[1] then 1 elseif roll < C.GROUP[1] + C.GROUP[2] then 2 else 3
			fight.group = { enemy }
			fight.groupAt = now
			setState(enemy, "attack")
			while #fight.group < wantedNow and #ready > 0 do
				local other = table.remove(ready, fight.random:NextInteger(1, #ready))
				if not other.about.heavy then
					table.insert(fight.group, other)
					setState(other, "attack")
				end
			end
		end
	end

	-- A Heavy with room to run may just charge.
	for _, enemy in fight.group do
		if enemy.state == "attack" and enemy.about.heavy and not enemy.worn and now - enemy.since < 0.15
			and ((enemy.root.Position - center) * FLAT).Magnitude > C.HEAVY_RUSH.from and fight.random:NextNumber() < 0.6 then
			fight.group = {}
			task.spawn(swing, fight, enemy, 0, C.HEAVY_RUSH)
			break
		end
	end

	-- They close in together, wait for each other, and swing at the same moment.
	local near, coming = {}, 0
	for _, enemy in fight.group do
		if enemy.state == "attack" then
			coming += 1
			if ((enemy.root.Position - center) * FLAT).Magnitude < C.NEAR then
				table.insert(near, enemy)
			end
		end
	end
	if #near > 0 and (#near == coming or now - fight.groupAt > 1.4) then
		for _, enemy in near do
			task.spawn(swing, fight, enemy, #near - 1)
		end
		for _, enemy in fight.group do
			if enemy.state == "attack" then
				setState(enemy, "circle") -- too slow, sits this one out
			end
		end
		fight.group = {}
	end

	for _, enemy in fight.enemies do
		local at = enemy.root.Position
		local offset = (at - center) * FLAT
		local away = offset.Magnitude
		if enemy.state == "circle" or enemy.state == "attack" then
			face(enemy, center)
		end
		if enemy.state == "attack" then
			enemy.humanoid.WalkSpeed = 17 * Tags.speed(enemy.model) * (if enemy.worn then C.WORN.pace else 1)
			enemy.humanoid:MoveTo(if away < 5 then at else center)
			if now - enemy.since > (if enemy.worn then 3.4 else 2) then
				setState(enemy, "circle")
			end
		elseif enemy.state == "circle" then
			-- Prowl round the player, spreading out from each other.
			local watching = now < (fight.showUntil or 0) -- a knockout: back off and stare
			if now > enemy.nextTaunt and not watching then
				enemy.nextTaunt = now + fight.random:NextNumber(C.TAUNT[1], C.TAUNT[2])
				if away > 5 and away < 14 and (enemy.about.heavy or not enemy.guarded) then
					enemy.tauntUntil = now + 1.5
					send(fight, "Taunt", enemy.model, if enemy.about.heavy then "HeavyRoar" elseif fight.random:NextNumber() < 0.5 then "Point" else "Laugh")
				end
			end
			if now < enemy.tauntUntil and not watching then
				stop(enemy)
				continue
			end
			if now > enemy.driftUntil then
				enemy.driftUntil = now + fight.random:NextNumber(1.2, 3)
				enemy.drift = fight.random:NextInteger(-1, 1)
				enemy.radius = fight.random:NextNumber(7, 10)
			end
			local angle = math.atan2(offset.Z, offset.X)
			local turn = enemy.drift * 0.25
			for _, other in fight.enemies do
				if other ~= enemy and other.state ~= "out" then
					local o = (other.root.Position - center) * FLAT
					local gap = (angle - math.atan2(o.Z, o.X) + math.pi) % (2 * math.pi) - math.pi
					if math.abs(gap) < 1 then
						turn += (if gap >= 0 then 1 else -1) * (1 - math.abs(gap)) * 0.6
					end
				end
			end
			if watching and fight.seenFrom then -- out from in front of the camera
				local gap = (angle - fight.seenFrom + math.pi) % (2 * math.pi) - math.pi
				if math.abs(gap) < 1.1 then
					turn = (if gap >= 0 then 1 else -1) * (1.2 - math.abs(gap))
				end
			end
			local goal = center + Vector3.new(math.cos(angle + turn), 0, math.sin(angle + turn)) * (if watching then C.KNOCKOUT_ROOM else enemy.radius)
			local far = ((goal - at) * FLAT).Magnitude
			enemy.humanoid.WalkSpeed = (if away > 14 then 16 elseif watching and far > 1 then 11 elseif far > 1 then 7 else 0) * Tags.speed(enemy.model) * (if enemy.worn then C.WORN.pace else 1)
			enemy.humanoid:MoveTo(if far > 1 then goal else at)
		end
	end
	lookForHelp(fight, center, standing, now)
	return standing
end

local function moveSlides(fight: any)
	for _, enemy in fight.enemies do
		local s = enemy.slide
		if s and enemy.root.Parent then
			local t = math.clamp((os.clock() - s.started) / s.time, 0, 1)
			local step = s.distance * (1 - (1 - t) ^ 2) - s.moved
			if step > 0 then
				local wall = workspace:Raycast(enemy.root.Position, s.way * (step + 1.2), wallParams)
				if wall then
					enemy.slide = nil
					if s.thrown and s.distance - s.moved > 2 then
						hurt(fight, enemy, 10)
						send(fight, "Wall", enemy.model, { at = wall.Position, normal = wall.Normal, part = wall.Instance, size = 0.8 })
					end
					continue
				end
				enemy.root.CFrame += s.way * step
				s.moved += step
			end
			if s.thrown then
				for _, other in fight.enemies do
					if not s.hit[other] and canHit(other) and (other.root.Position - enemy.root.Position).Magnitude < C.KNOCK_INTO then
						s.hit[other] = true
						knockInto(fight, other, flat(s.way + flat(other.root.Position - enemy.root.Position) * 0.6), 8)
					end
				end
			end
			if t >= 1 then
				enemy.slide = nil
			end
		end
	end
end

---------------------------------------------------------------- starting and ending
-- Old Town's own walls only crack, so the test yard gets three that break
-- (glass, wood, brick), put up fresh for every wave.
local function clearWalls()
	for _, item in workspace:GetChildren() do -- broken pieces end up here
		if item:GetAttribute("FlowTestWall") then
			item:Destroy()
		end
	end
end
local function putWalls(center: Vector3, y: number)
	clearWalls()
	for i, about in { { Enum.Material.Glass, Color3.fromRGB(170, 205, 215), 0.4 }, { Enum.Material.WoodPlanks, Color3.fromRGB(130, 96, 62), 0.6 }, { Enum.Material.Brick, Color3.fromRGB(140, 74, 58), 1 } } do
		local a = C.TEST_WALLS.turn + (i - 2) * 0.95
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local at = CFrame.lookAt(Vector3.new(center.X, y, center.Z) + out * C.TEST_WALLS.away, Vector3.new(center.X, y, center.Z))
		local function piece(size: Vector3, height: number, ground: boolean)
			local part = Instance.new("Part")
			part.Name = "TestWall"
			part.Size, part.Anchored = size, true
			part.Material, part.Color = if ground then Enum.Material.Concrete else about[1] :: any, if ground then Color3.fromRGB(110, 110, 110) else about[2] :: any
			part.Transparency = if not ground and i == 1 then 0.45 else 0
			part.CFrame = at * CFrame.new(0, height, 0)
			part:SetAttribute("FlowTestWall", true)
			part:AddTag("Destroyable")
			if ground then
				part:AddTag("Ground")
			end
			part.Parent = workspace
		end
		piece(Vector3.new(11, 0.4, 1.6), 0.2, true)
		piece(Vector3.new(11, 9, about[3] :: number), 4.9, false)
	end
end

local function wave(fight: any)
	for _, enemy in fight.enemies do
		enemy.model:Destroy()
	end
	table.clear(fight.enemies)
	local root = rootOf(fight.player)
	local looks = ServerStorage.CitizenLooks:GetChildren()
	local center = if root then root.Position else C.ARENA
	local floor = workspace:Raycast(center, Vector3.new(0, -20, 0), wallParams)
	local y = if floor then floor.Position.Y else C.ARENA.Y
	fight.wave = math.min((fight.wave or (folder:GetAttribute("TestWave") or 1) - 1) + 1, #C.WAVES) -- TestWave: start there
	local kinds = C.WAVES[fight.wave]
	-- Will this wave end in slow motion? Decided here so both sides agree.
	fight.slowLast = fight.slowLast == false or fight.random:NextNumber() < C.LAST.chance
	fight.player:SetAttribute("SlowLast", fight.slowLast)
	for i, kind in kinds do
		local a = (i - 0.5) / #kinds * 2 * math.pi
		local at = Vector3.new(center.X + math.cos(a) * 11, y, center.Z + math.sin(a) * 11)
		local look = looks[fight.random:NextInteger(1, #looks)]
		table.insert(fight.enemies, makeEnemy(look, CFrame.lookAt(at, Vector3.new(center.X, y, center.Z)), i, kind))
	end
	putWalls(C.ARENA, y)
	fight.nextAttack = os.clock() + 2.2
	local ignore: { Instance } = {}
	for _, enemy in fight.enemies do
		table.insert(ignore, enemy.model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	wallParams.FilterDescendantsInstances = ignore
	send(fight, "Wave")
end

function finish(player: Player)
	local fight = fights[player]
	if not fight then
		return
	end
	fights[player] = nil
	fight.over = true
	InCombat.stop(player)
	clearWalls()
	for _, enemy in fight.enemies do
		enemy.model:Destroy()
	end
	local character = fight.character
	if character.Parent then
		for part, group in fight.groups do
			part.CollisionGroup = group
		end
		character:PivotTo(fight.from)
	end
	event:FireClient(player, "End")
end

local function start(player: Player)
	local character = player.Character
	local root = rootOf(player)
	if not character or not root or player:GetAttribute("Creating") then
		return
	end
	local fight: any = {
		player = player, character = character, from = character:GetPivot(), enemies = {}, random = Random.new(),
		nextAttack = 0, safeUntil = 0, untouchable = 0, group = {}, groupAt = 0, groups = {}, over = false,
	}
	fights[player] = fight
	pcall(function()
		player:RequestStreamAroundAsync(C.ARENA, 5)
	end)
	if fight.over or not character.Parent then
		return
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			fight.groups[part] = part.CollisionGroup
			part.CollisionGroup = "Citizens"
		end
	end
	character:PivotTo(CFrame.new(C.ARENA + Vector3.new(0, 3.2, 0)))
	event:FireClient(player, "Start")
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid?
	if humanoid then
		humanoid.Health = humanoid.MaxHealth -- a fair start: the hits are real
	end
	task.wait(0.4)
	if fight.over then
		return
	end
	wave(fight)
	local clearedAt: number? = nil
	while not fight.over do
		local now = rootOf(player)
		if not now or player.Character ~= character then
			finish(player)
			return
		end
		InCombat.touch(player) -- the whole fight counts: no healing
		local standing = think(fight, now)
		if standing == 0 and not fight.lost then
			clearedAt = clearedAt or os.clock()
			if os.clock() - (clearedAt :: number) > 4.8 then -- room to catch your breath
				clearedAt = nil
				wave(fight)
			end
		end
		task.wait(0.1)
	end
end

RunService.Heartbeat:Connect(function()
	for _, fight in fights do
		moveSlides(fight)
	end
end)

event.OnServerEvent:Connect(function(player: Player, action: any, ...)
	if action == "Toggle" then
		if fights[player] then
			finish(player)
		else
			start(player)
		end
		return
	end
	local fight = fights[player]
	local run = type(action) == "string" and actions[action]
	if fight and run then
		run(fight, ...)
	end
end)
Players.PlayerRemoving:Connect(finish)
