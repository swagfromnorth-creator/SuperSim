--!strict
-- Decides what attacks hit and what happens to whoever was hit, citizen or
-- player. Players only say "I threw this attack"; everything else is worked
-- out here. What citizens choose to do about it is in Brains.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)
local Pins = require(script.Parent.Pins)
local Ragdoll = require(script.Parent.Ragdoll)
local Stats = require(script.Parent.Stats)
local shared = ReplicatedStorage:WaitForChild("Combat")
local Attacks = require(shared.Attacks)
local Moves = require(shared.Moves)
local Reactions = require(shared.Reactions)
local impactEvent = shared.Impact :: RemoteEvent -- bends the body where it was hit (StarterPlayerScripts.BodyHits)
local Tags = require(shared.Tags) -- staggered, slowed: how a hit weighs on someone
local attackEvent = shared.Attack :: RemoteEvent
local playEvent = shared.Play :: RemoteEvent
local hurtEvent = shared.Hurt :: RemoteEvent
local landedEvent = shared.Landed :: RemoteEvent -- tells the attacker their hit connected
local guardEvent = shared.Guard :: RemoteEvent -- a player raises or lowers their guard
local dodgeEvent = shared.Dodge :: RemoteEvent -- a player starts a dodge
local noticeEvent = ReplicatedStorage:WaitForChild("Life"):WaitForChild("Notice") :: RemoteEvent

local Cooldowns = require(game:GetService("ReplicatedStorage"):WaitForChild("Cooldowns"))

local FULL_HEALTH = 100
local HEALTH_AFTER_KNOCKDOWN = 35
local KO_RECOVER = 12 -- seconds before an unconscious citizen starts to get up
local DOWN_KILL_DAMAGE = 50 -- damage on the floor, with no health left, that kills them
local ITEM_BITE_SERVINGS = 3
local FACING = 0.5 -- attacks land within 60 degrees of straight ahead
local CHASE = 1.5 -- extra studs for someone who was in front when the swing began
local LATE = 0.1 -- the fist stays dangerous this long after landing
local HEAD = Vector3.new(0, 1.5, 0)
local KERB_TRIP = 0.35 -- how often stumbling into a kerb puts a citizen down
local FALL_ROOM = 5 -- studs a falling body needs behind it
local DOWN_TIME = 2.5 -- on the floor, after landing
local GET_UP_TIME = 1.5
local PLAYER_STUN_GAP = 0.8 -- players can't be staggered more often than this
local PLAYER_SAFE_TIME = 1.5 -- after getting up
local DIVE_TIME = 0.5 -- in the air
local SETTLE = 0.35
local DIVE_REACH = 3.4
local DIVE_GRACE = 0.35 -- extra time for a player's report of a hit to arrive
local DIVE_CLAIM = 11 -- furthest apart, as seen from here, that a reported hit is believed
-- Stagger: a hidden meter that fills with every hit and drains when left alone.
-- Full, and they're Dazed: they can't act, and finishers (Moves.finisher) land.
local STAGGER_MAX = 60 -- fills after roughly 50-70 damage on a citizen, so a finisher comes before the KO
local STAGGER_HOLD = 1.2 -- seconds after a hit before it starts to drain
local STAGGER_DRAIN = 15 -- per second
local STAGGER_DEFAULT = 8 -- for moves without a stagger number (the old punches)
local DAZE_CITIZEN, DAZE_PLAYER = 3, 1.6 -- seconds
-- Knockdowns that aren't a KO: a chance on each hit (knockChance).
local KNOCK_MIN, KNOCK_MAX = 2.5, 4 -- citizens: seconds on the floor
local NO_REDOWN = 3 -- seconds after getting up before they can be knocked down again
-- Blocking: hits from the front do a quarter of the damage and wear the guard
-- down (guardCost). At 0 the guard breaks: a stun and a big stagger. Raised
-- just before the hit (a perfect block), it takes nothing and opens a counter.
local GUARD_MAX, GUARD_REFILL, GUARD_HOLD = 100, 20, 1 -- refills per second after GUARD_HOLD
local BLOCK_TAKES = 0.25
local CITIZEN_BLOCKS = 0.6 -- how often a citizen with their fists up gets them in the way. Never while staggered or swinging.
local PERFECT_BLOCK = 0.2 -- seconds
local GUARD_BREAK_STUN, GUARD_BREAK_STAGGER = 0.8, 40
-- Dodging: safe from hits for a moment (a little longer than the client's
-- 0.05-0.25 s, for uneven internet). Dodging through a hit opens a counter too.
local DODGE_SAFE, DODGE_EVERY = 0.35, 0.6
-- A counter: the next attack within the window does 1.5x and can't be blocked.
local COUNTER_WINDOW, COUNTER_BOOST = 0.7, 1.5

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances = { workspace:WaitForChild("City") }

local Combat = {}
Combat.__index = Combat

local function flat(v: Vector3): Vector3
	local level = Vector3.new(v.X, 0, v.Z)
	return if level.Magnitude > 0.01 then level.Unit else Vector3.zAxis
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- hooks: citizenHurt(player, citizen, event), playerHurt(attacker, player, event),
-- wasHit(body, player). attacker is a Player or a citizen's body.
local show: (Model, string, Player?) -> ()

function Combat.new(population: any, hooks: any)
	local self = setmetatable({
		population = population,
		hooks = hooks,
		readyAt = {} :: { [Player]: number },
		states = {} :: { [Player]: any },
	}, Combat)
	self.pins = Pins.new(self, show, shared.Pin, shared.Struggle)
	self.dives = {} :: { [Player]: any }
	attackEvent.OnServerEvent:Connect(function(player, name, model)
		if name == "DiveHit" then
			self:_diveHit(player, model)
		elseif name == "Dive" then
			self:_dive(player)
		else
			self:_attack(player, name, model) -- model: who they're locked on to, if anyone
		end
	end)
	guardEvent.OnServerEvent:Connect(function(player, up)
		local state = self:_state(player)
		state.blocking = up == true and not state.down
		if state.blocking then
			state.blockAt = os.clock()
		end
	end)
	dodgeEvent.OnServerEvent:Connect(function(player)
		local state = self:_state(player)
		local now = os.clock()
		if state.down or Combat.dazed(state) or now < (state.dodgeReady or 0) or self.pins.of[player] then
			return
		end
		state.blocking = false
		state.dodgeUntil = now + DODGE_SAFE
		state.dodgeReady = now + DODGE_EVERY
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.readyAt[player] = nil
		self.states[player] = nil
	end)
	return self
end

function Combat.livingRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid.RootPart else nil
end
local livingRoot = Combat.livingRoot

-- A player's fight state. Starts over with every new character.
function Combat._state(self: any, player: Player): any
	local state = self.states[player]
	if not state or state.character ~= player.Character then
		state = { character = player.Character, down = false, stunned = 0, safeUntil = 0 }
		self.states[player] = state
	end
	return state
end

function Combat.isDown(self: any, player: Player): boolean
	return self:_state(player).down
end

function Combat.setDown(self: any, player: Player, down: boolean, safe: boolean?)
	local state = self:_state(player)
	state.down = down
	if safe then
		state.safeUntil = os.clock() + PLAYER_SAFE_TIME
	end
end

function Combat.canBeHit(self: any, player: Player): boolean
	local state = self:_state(player)
	local character = player.Character
	return character ~= nil and not state.down and os.clock() >= state.safeUntil and not character:FindFirstChildOfClass("ForceField")
end

-- Adds to a stagger meter (a citizen's fight, or a player's state). True when it fills.
local function addStagger(holder: any, amount: number): boolean
	local now = os.clock()
	local current = holder.stagger or 0
	local idle = now - (holder.staggerAt or now) - STAGGER_HOLD
	if idle > 0 then
		current = math.max(0, current - STAGGER_DRAIN * idle)
	end
	holder.staggerAt = now
	current += amount
	if current >= STAGGER_MAX then
		holder.stagger = 0
		return true
	end
	holder.stagger = current
	return false
end

local function dazed(holder: any): boolean
	return holder ~= nil and os.clock() < (holder.dazedUntil or 0)
end
Combat.dazed = dazed

-- The chance a hit puts someone on the floor without knocking them out:
-- the move's own chance, more for a full stagger meter, low health, or a daze.
local function knockChance(holder: any, used: any, healthLeft: number): number
	if os.clock() < (holder.noDownUntil or 0) then
		return 0
	end
	local chance = (if used and type(used.down) == "number" then used.down else 0) + (holder.stagger or 0) / STAGGER_MAX * 0.3
	if healthLeft < 0.3 then
		chance += 0.15
	end
	if dazed(holder) then
		chance += 0.25
	end
	-- Fresh and steady people mostly keep their feet; hurt ones don't. A sweep
	-- or a haymaker doesn't care.
	if not (used and type(used.down) == "number" and used.down >= 0.8) then
		chance *= math.clamp(1.25 - healthLeft * 0.8, 0.45, 1.1)
	end
	return chance
end
Combat.knockChance = knockChance

-- How much of the guard a blocked move takes.
local function guardCost(moveName: string?, used: any): number
	local first = used and used.input and used.input[1]
	local cost = if type(first) ~= "string" then 12
		elseif string.find(first, "^Heavy") then 25
		elseif string.find(first, "^Kick") then 22
		else 12
	return if moveName == "BodyShot" then cost * 1.5 else cost
end

-- Spends guard (a citizen's fight or a player's state). True when it breaks.
local function spendGuard(holder: any, cost: number): boolean
	local now = os.clock()
	local idle = now - (holder.guardAt or now) - GUARD_HOLD
	local guard = math.min(GUARD_MAX, (holder.guard or GUARD_MAX) + math.max(0, idle) * GUARD_REFILL)
	guard -= cost
	holder.guardAt = now
	if guard <= 0 then
		holder.guard = GUARD_MAX * 0.5 -- comes back half full
		return true
	end
	holder.guard = guard
	return false
end

-- The stagger number and finisher rules for a move by name.
local function staggerOf(moveName: string?): (number, any)
	local used = moveName and (Moves.all[moveName] :: any)
	return if used and type(used.stagger) == "number" then used.stagger else STAGGER_DEFAULT, used
end

function Combat.isHere(self: any, body: any): boolean
	return self.population.bodies[body.citizen.id] == body and body.root.Parent ~= nil
end

-- Shows a move to everyone, except the player who is already showing it.
function show(model: Model, move: string, except: Player?)
	for _, player in Players:GetPlayers() do
		if player ~= except then
			playEvent:FireClient(player, model, move)
		end
	end
end

------------------------------------------------------------------------ citizens

local function setPrompts(body: any, enabled: boolean)
	for _, item in body.model:GetDescendants() do
		if item:IsA("ProximityPrompt") then
			item.Enabled = enabled
		end
	end
end

-- Feet planted or free to walk. They stop at once, but the root is only anchored
-- after SETTLE: anchoring straight away leaves them a few studs behind on
-- players' screens, where they would seem to punch from a distance.
function Combat.plant(_self: any, body: any, planted: boolean)
	local root = body.root
	if planted then
		if body.settling or root.Anchored then
			return
		end
		local settling = {}
		body.settling = settling
		body.humanoid:MoveTo(root.Position)
		body.humanoid.WalkSpeed = 0
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		body.gait(0)
		task.delay(SETTLE, function()
			if body.settling == settling then
				body.settling = nil
				root.Anchored = true
			end
		end)
	else
		if not body.settling and not root.Anchored then
			return
		end
		body.settling = nil
		if body.tween then
			body.tween:Cancel()
			body.tween = nil
		end
		root.Anchored = false
		root:SetNetworkOwner(nil)
	end
end

-- Slides or turns a planted citizen.
function Combat.shift(_self: any, body: any, target: CFrame, seconds: number)
	body.settling = nil
	body.root.Anchored = true -- moving it keeps players' screens up to date
	local tween = TweenService:Create(body.root, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = target })
	body.tween = tween
	tween:Play()
end

-- Pulls a citizen out of their day. Population leaves them alone until calm().
function Combat.engage(self: any, body: any): any
	if not body.fight then
		local health = if type(body.citizen.health) == "number" then body.citizen.health else FULL_HEALTH
		body.citizen.health = health
		body.fight = {
			health = health,
			down = body.citizen.status == "Knocked" or body.citizen.status == "Dead",
			dead = body.citizen.status == "Dead",
			downDamage = 0,
			hits = 0,
			home = body.root.CFrame,
			busyUntil = 0,
			nextPunch = 0,
			last = os.clock(),
		}
		if body.lootPrompt and not body.lootConnected then
			body.lootConnected = true
			body.lootPrompt.Triggered:Connect(function(player)
				self:_loot(player, body)
			end)
		end
		setPrompts(body, false)
		if body.lootPrompt then
			body.lootPrompt.Enabled = body.fight.down and not (body.citizen.looted == true)
		end
	end
	return body.fight
end

function Combat.calm(self: any, body: any)
	self:guard(body, false)
	if body.corner then
		local speed = body.walkSpeed or Config.WalkSpeed
		if body.citizen.injured then
			speed *= 0.62
		end
		body.humanoid.WalkSpeed = speed
		self:plant(body, false)
		body.gait(speed)
	else
		self:plant(body, true)
		self:shift(body, body.fight.home, 0.4)
	end
	setPrompts(body, true)
	if body.lootPrompt then
		body.lootPrompt.Enabled = false
	end
	body.fight = nil
end

-- Fists up or down.
function Combat.guard(_self: any, body: any, up: boolean)
	body.model:SetAttribute("Guard", up or nil)
end

-- Which way to face so there is room to fall backwards. Straight back from the
-- attacker if possible, otherwise the closest direction that is clear.
local function roomToFall(position: Vector3, toAttacker: Vector3): Vector3
	local best, most = toAttacker, 0
	for _, degrees in { 0, 35, -35, 70, -70, 105, -105, 140, -140 } do
		local facing = CFrame.Angles(0, math.rad(degrees), 0) * toAttacker
		local side = facing:Cross(Vector3.yAxis)
		local room = FALL_ROOM
		for _, offset in { side, Vector3.zero, -side } do
			local from = position + offset - Vector3.yAxis * 2 -- low enough to notice counters
			local hit = workspace:Raycast(from, -facing * FALL_ROOM, walls)
			if hit then
				room = math.min(room, hit.Distance)
			end
		end
		if room > most then
			best, most = facing, room
		end
		if room >= FALL_ROOM then
			break
		end
	end
	return best
end

local ragdoll, unragdoll = Ragdoll.on, Ragdoll.off

-- A falling body keeps the speed of the hit: thrown the way it went, head and
-- shoulders first (or feet first, for a sweep), spun by a hook. The joints
-- start stiff and give way, like someone trying to stay up.
local function launch(body: any, way: Vector3, moveName: string?, hard: number)
	local weight = Moves.weight(moveName)
	local fall = if weight then weight.fall else { 5, 1, 0 }
	local back, up, spin = fall[1] * hard, fall[2] * hard, fall[3]
	local legsFirst = weight ~= nil and weight.legs == true
	for _, part in body.model:GetChildren() do
		if part:IsA("BasePart") then
			local leg = string.find(part.Name, "Leg") ~= nil
			local share = if legsFirst then (if leg then -4 else 1) elseif leg then 0.35 else 1
			part.AssemblyLinearVelocity = way * back * share + Vector3.yAxis * (if legsFirst and leg then 7 elseif leg then 0 else up)
		end
	end
	local torso = body.model:FindFirstChild("Torso") :: BasePart?
	if torso then
		torso.AssemblyAngularVelocity = Vector3.yAxis * spin + Vector3.yAxis:Cross(way) * back * (if legsFirst then 1.2 else 0.35)
	end
	local data = body.ragdoll
	task.spawn(function()
		for _, friction in { 90, 60, 35, 18, 6 } do
			for _, joint in data.joints do
				if joint.socket.Parent then
					joint.socket.MaxFrictionTorque = friction
				end
			end
			task.wait(0.09)
		end
	end)
end

-- A foot coming down on someone on the floor: the chest is shoved away from you
-- and everything loose jumps.
local function jolt(body: any, from: Vector3, hard: number)
	if not body.ragdoll then -- they were getting up
		body.model:SetAttribute("Stomped", true) -- no thud and dust as they drop back (BodyHits)
		body.root.Anchored = false
		ragdoll(body)
	end
	local torso = body.model:FindFirstChild("Torso") :: BasePart?
	if not torso then
		return
	end
	local away = flat(torso.Position - from)
	for _, part in body.model:GetChildren() do
		if part:IsA("BasePart") then
			local speed = if part == torso or part == body.root then away * 9 + Vector3.yAxis * 2
				elseif part.Name == "Head" then away * 2 + Vector3.yAxis * 22
				else away * math.random() * 3 + Vector3.yAxis * (20 + math.random() * 4)
			part.AssemblyLinearVelocity = speed * hard
		end
	end
	torso.AssemblyAngularVelocity = Vector3.yAxis * (math.random() - 0.5) * 6 * hard
end

-- What's in the way of someone being shoved: how far they really go, whether
-- they slam into it or go over it, and the height of the ground they end up on.
local function surroundings(root: BasePart, way: Vector3, push: number): (number, string?, number)
	local floor = root.Position.Y - 3
	local here = workspace:Raycast(root.Position, -Vector3.yAxis * 6, walls)
	if here then
		floor = here.Position.Y
	end
	local base = Vector3.new(root.Position.X, floor, root.Position.Z)
	local chest = workspace:Raycast(base + Vector3.yAxis * 3.6, way * (push + 0.9), walls)
	if chest then
		return math.clamp(chest.Distance - 0.9, 0, push), "Wall", 0
	end
	local shin = workspace:Raycast(base + Vector3.yAxis * 1, way * (push + 0.7), walls)
	if shin then
		return math.clamp(shin.Distance - 0.7, 0, push), "Low", 0
	end
	local there = workspace:Raycast(base + way * push + Vector3.yAxis * 3, -Vector3.yAxis * 9, walls)
	local rise = if there and here then there.Position.Y - floor else 0
	if here and (not there or rise < -1.3) then
		return push, "Edge", 0
	end
	return push, if rise > 0.3 then "Kerb" else nil, if math.abs(rise) < 1.3 then rise else 0
end

local function standOnFloor(body: any)
	local root = body.root
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { body.model }
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 4, 0), Vector3.new(0, -24, 0), params)
	if hit then
		local yaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
		root.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, yaw, 0)
	end
end

function Combat._loot(self: any, player: Player, body: any)
	local citizen = body.citizen
	if not self:isHere(body) or citizen.looted or (citizen.status ~= "Knocked" and citizen.status ~= "Dead") then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - body.root.Position).Magnitude > 9 then
		return
	end
	local pockets = citizen.pockets
	if not pockets then
		local number = tonumber(string.match(citizen.id, "%d+")) or 0
		local random = Random.new(number * 7919 + 421)
		local available = { "Transit Token", "Snack Bar", "Pocket Comb", "Old Receipt", "Lucky Coin" }
		random:Shuffle(available)
		local items = {}
		for i = 1, random:NextInteger(0, 2) do
			table.insert(items, available[i])
		end
		pockets = { money = random:NextInteger(4, 28), items = items }
		citizen.pockets = pockets
	end
	local money = math.max(0, pockets.money or 0)
	player:SetAttribute("Money", (player:GetAttribute("Money") or 0) + money)
	local inventory = player:FindFirstChild("Inventory")
	if not inventory then
		inventory = Instance.new("Folder")
		inventory.Name = "Inventory"
		inventory.Parent = player
	end
	local count = #pockets.items
	for _, itemName in pockets.items do
		local key = string.gsub(itemName, "[^%w]", "")
		local item = inventory:FindFirstChild(key) :: IntValue?
		if not item then
			item = Instance.new("IntValue")
			item.Name = key
			item:SetAttribute("DisplayName", itemName)
			item.Parent = inventory
		end
		item.Value += 1
		if itemName == "Snack Bar" then
			item:SetAttribute("ItemId", "SnackBar")
			item:SetAttribute("BitesRemaining", (item:GetAttribute("BitesRemaining") or 0) + ITEM_BITE_SERVINGS)
		end
	end
	playEvent:FireAllClients(character, "PickUp")
	citizen.looted = true
	body.model:SetAttribute("Looted", true)
	if body.lootPrompt then
		body.lootPrompt.Enabled = false
	end
	local details = {}
	if money > 0 then
		table.insert(details, "$" .. money)
	end
	for _, itemName in pockets.items do
		table.insert(details, itemName)
	end
	noticeEvent:FireClient(player, if #details > 0 then "Looted " .. table.concat(details, ", ") else "Nothing worth taking")
end

-- The three states a citizen can be in: "Alive", "Knocked" (on the floor, or
-- getting up from it) and "Dead". Being hurt, dazed or injured isn't a state.
local function setState(body: any, state: string)
	body.citizen.status = state
	body.model:SetAttribute("LifeState", state)
	if body.lootPrompt then
		body.lootPrompt.Enabled = state ~= "Alive" and not body.citizen.looted
	end
end

function Combat._die(self: any, body: any, fight: any)
	fight.dead, fight.down = true, true
	fight.health = 0
	fight.busyUntil = math.huge
	fight.knockToken = nil -- they won't be getting up
	body.citizen.wakeAt = nil
	body.citizen.health = 0
	body.model:SetAttribute("Health", 0)
	body.model:SetAttribute("Dazed", nil)
	setPrompts(body, false)
	setState(body, "Dead")
end

-- Hit while on the floor. First it takes what health they have left, then it can
-- kill them.
function Combat._hurtDowned(self: any, attackerActor: any, attacker: BasePart, body: any, fight: any, damage: number, moveName: string?)
	if body.citizen.status ~= "Knocked" then
		return -- held down in a grab (Pins)
	end
	local byPlayer = typeof(attackerActor) == "Instance" and attackerActor:IsA("Player")
	local event = "hit"
	if fight.health > 0 then
		fight.health = math.max(0, fight.health - damage)
		body.citizen.health = fight.health
		body.model:SetAttribute("Health", math.ceil(fight.health))
		if fight.health <= 0 then
			event = "knockout"
		end
	elseif byPlayer then
		fight.downDamage += damage
		if fight.downDamage >= DOWN_KILL_DAMAGE then
			event = "knockout"
			self:_die(body, fight)
		end
	end
	if moveName == "Stomp" then
		jolt(body, attacker.Position, math.clamp(math.sqrt(damage / Attacks.Stomp.damage), 0.8, 1.6))
	end
	if not fight.dead then
		self:_lieDown(body, fight)
	end
	if byPlayer then
		self.hooks.citizenHurt(attackerActor, body.citizen, event, "down")
		self.hooks.wasHit(body, attackerActor)
	elseif self.hooks.citizenVsCitizen then
		self.hooks.citizenVsCitizen(attackerActor, body, event)
	end
end

function Combat._hurtCitizen(self: any, attackerActor: any, attacker: BasePart, body: any, damage: number, moveName: string?)
	if typeof(attackerActor) == "Instance" and attackerActor:IsA("Player") and self.pins.of[body] then
		self.pins:struck(body, attackerActor, damage)
		return
	end
	local fight = self:engage(body)
	if fight.dead then
		return -- nothing moves them any more: that's how you can tell
	end
	if fight.down then
		self:_hurtDowned(attackerActor, attacker, body, fight, damage, moveName)
		return
	end

	-- Fists up (the Guard attribute) and facing the hit: it's blocked.
	local usedMove = moveName and (Moves.all[moveName] :: any)
	local byPlayer = typeof(attackerActor) == "Instance" and attackerActor:IsA("Player")
	local counterHit = byPlayer and self:_state(attackerActor).counterHit
	local open = Tags.has(body.model, "Staggered") or os.clock() < (fight.swingUntil or 0)
	if body.model:GetAttribute("Guard") and not open and not (usedMove and usedMove.unblockable) and not counterHit
		and math.random() < CITIZEN_BLOCKS
		and flat(body.root.CFrame.LookVector):Dot(flat(attacker.Position - body.root.Position)) > 0
	then
		local now = os.clock()
		local broken = spendGuard(fight, guardCost(moveName, usedMove))
		impactEvent:FireAllClients(body.model, flat(body.root.Position - attacker.Position), 0.5, "Blocked")
		fight.health = math.max(1, fight.health - damage * BLOCK_TAKES) -- a blocked hit never knocks anyone out
		body.citizen.health = fight.health
		body.model:SetAttribute("Health", math.ceil(fight.health))
		fight.last = now
		local amount = staggerOf(moveName)
		local full = addStagger(fight, amount / 3)
		if broken then
			self:guard(body, false)
			fight.busyUntil = math.max(fight.busyUntil, now + GUARD_BREAK_STUN)
			fight.hits += 1
			show(body.model, "HitFrontReel")
			full = full or addStagger(fight, GUARD_BREAK_STAGGER)
		else
			show(body.model, "BlockHit")
			Tags.add(body.model, "Slow", 0.4, 0.6)
		end
		if full and not dazed(fight) then
			self:_dazeCitizen(body, fight, DAZE_CITIZEN)
		end
		body.model:SetAttribute("Stagger", math.floor(fight.stagger or 0))
		if byPlayer then
			self.hooks.citizenHurt(attackerActor, body.citizen, "hit")
			self.hooks.wasHit(body, attackerActor)
		elseif self.hooks.citizenVsCitizen then
			self.hooks.citizenVsCitizen(attackerActor, body, "hit")
		end
		return
	end

	fight.health = math.max(0, fight.health - damage)
	body.citizen.health = fight.health
	body.model:SetAttribute("Health", math.ceil(fight.health))
	fight.last = os.clock()
	local root = body.root
	local toAttacker = flat(attacker.Position - root.Position)
	local way = Reactions.way(toAttacker, moveName)
	local strike = moveName and Attacks[moveName]
	local boost = if strike then damage / strike.damage else 1
	local swinging = os.clock() < (fight.swingUntil or 0)
	local power = Reactions.power(moveName, boost, (fight.stagger or 0) / STAGGER_MAX, fight.health / FULL_HEALTH, swinging)
	local size = Reactions.size(power)
	impactEvent:FireAllClients(body.model, way, power, moveName)

	if fight.health <= 0 then
		self:_knock(body, fight, way, moveName, math.clamp(math.sqrt(boost) * 1.15, 0.8, 2))
		if byPlayer then
			self.hooks.citizenHurt(attackerActor, body.citizen, "knockout")
			self.hooks.wasHit(body, attackerActor)
		elseif self.hooks.citizenVsCitizen then
			self.hooks.citizenVsCitizen(attackerActor, body, "knockout")
		end
		return
	end

	local hurt = Reactions.HURT[size]
	local tripped = false
	if size == 1 and swinging then
		Tags.add(body.model, "Slow", 0.4, hurt[3]) -- only a flinch: their punch still comes
	else
		self:plant(body, true)
		fight.hits += 1 -- also cancels any punch they were throwing
		fight.swingUntil = 0
		local hits = fight.hits
		local shove = Reactions.PUSH[size]
		local push, met, rise = surroundings(root, way, shove[1])
		local stun = hurt[1]
		local clip = Reactions.clip(flat(root.CFrame.LookVector), way, size, moveName)
		if size > 1 and met == "Wall" then
			stun += Reactions.WALL_STUN
			impactEvent:FireAllClients(body.model, way, power, "Wall")
			if flat(root.CFrame.LookVector):Dot(way) < -0.4 then
				clip = "HitWall"
			end
		end
		tripped = size > 1 and os.clock() >= (fight.noDownUntil or 0) and not dazed(fight)
			and (met == "Edge" or met == "Low" or (met == "Kerb" and math.random() < KERB_TRIP))
		fight.busyUntil = math.max(os.clock() + stun, fight.dazedUntil or 0)
		Tags.add(body.model, "Staggered", stun)
		Tags.add(body.model, "Slow", stun + hurt[2], hurt[3]) -- still shaking it off
		if clip then
			show(body.model, clip)
		end
		if not tripped then
			local position = root.Position + way * push + Vector3.yAxis * rise
			self:shift(body, root.CFrame.Rotation + position, shove[2])
			task.delay(math.max(shove[2], stun - 0.3), function()
				if body.fight == fight and fight.hits == hits and not fight.down and (root.Anchored or body.settling) then
					self:shift(body, CFrame.lookAt(position, position + toAttacker), 0.25) -- find them again
				end
			end)
		end
	end
	if typeof(attackerActor) == "Instance" and attackerActor:IsA("Player") then
		self.hooks.citizenHurt(attackerActor, body.citizen, "hit")
		self.hooks.wasHit(body, attackerActor)
	elseif self.hooks.citizenVsCitizen then
		self.hooks.citizenVsCitizen(attackerActor, body, "hit")
	end

	-- Stagger, after Brains has had its say, so a daze overrules what they chose.
	local amount, used = staggerOf(moveName)
	local wasDazed = dazed(fight)
	if used and used.redaze and wasDazed then
		self:_dazeCitizen(body, fight, fight.dazedUntil - os.clock() + used.redaze)
	elseif not wasDazed and addStagger(fight, amount) then
		self:_dazeCitizen(body, fight, DAZE_CITIZEN)
	end
	body.model:SetAttribute("Stagger", math.floor(fight.stagger or 0))

	-- Off their feet? (A headbutt keeps them up and dazed instead.) A flinch
	-- never does it unless they're nearly finished.
	local chance = if size == 1 and fight.health >= 30 then 0 else knockChance(fight, used, fight.health / 100)
	if tripped or (not (used and used.redaze) and math.random() < chance) then
		self:_knock(body, fight, way, moveName, math.clamp(math.sqrt(boost), 0.8, 2))
	end
end

-- Off their feet: Knocked. They fall, and lie there a while (_lieDown).
function Combat._knock(self: any, body: any, fight: any, way: Vector3, moveName: string?, hard: number)
	fight.down = true
	fight.downDamage = 0
	fight.busyUntil = math.huge
	fight.dazedUntil = 0
	fight.hits += 1
	body.model:SetAttribute("Dazed", nil)
	setPrompts(body, false)
	setState(body, "Knocked")
	if body.tween then
		body.tween:Cancel()
		body.tween = nil
	end
	body.settling = nil
	body.root.Anchored = false
	ragdoll(body)
	launch(body, way, moveName, hard)
	self:_lieDown(body, fight)
end

-- How long someone Knocked stays there: a few seconds with health left, then
-- back in the fight. With none, KO_RECOVER, and they get up injured and calm
-- down. Being hit on the floor starts the wait again.
function Combat._lieDown(self: any, body: any, fight: any, seconds: number?)
	local token = {}
	fight.knockToken = token
	local wait = seconds or (if fight.health > 0 then KNOCK_MIN + math.random() * (KNOCK_MAX - KNOCK_MIN) else KO_RECOVER)
	body.citizen.wakeAt = os.clock() + wait
	local function gone(): boolean
		return not self:isHere(body) or body.fight ~= fight or fight.dead or fight.knockToken ~= token
	end
	task.delay(wait, function()
		if gone() then
			return
		end
		if body.lootPrompt then
			body.lootPrompt.Enabled = false
		end
		-- GetUp from their back, GetUpFront from their front.
		local torso = body.model:FindFirstChild("Torso") :: BasePart?
		local faceDown = torso ~= nil and torso.CFrame.LookVector.Y < -0.4
		standOnFloor(body)
		unragdoll(body)
		show(body.model, if faceDown then "GetUpFront" else "GetUp")
		task.wait(GET_UP_TIME)
		if gone() then
			return
		end
		local out = fight.health <= 0
		fight.down = false
		fight.knockToken = nil
		fight.busyUntil = 0
		fight.last = os.clock()
		fight.noDownUntil = os.clock() + NO_REDOWN
		body.citizen.wakeAt = nil
		body.model:SetAttribute("Stomped", nil)
		if out then
			fight.health = HEALTH_AFTER_KNOCKDOWN
			body.citizen.health = HEALTH_AFTER_KNOCKDOWN
			body.citizen.injured = true
			body.model:SetAttribute("Health", HEALTH_AFTER_KNOCKDOWN)
			body.model:SetAttribute("Injured", true)
		end
		setState(body, "Alive")
		if out then
			self:calm(body)
		end
	end)
end

-- Out on their feet: they sway, can't act, and finishers land.
function Combat._dazeCitizen(self: any, body: any, fight: any, seconds: number)
	local untilTime = os.clock() + seconds
	fight.dazedUntil = untilTime
	fight.busyUntil = math.max(fight.busyUntil, untilTime)
	fight.hits += 1 -- stops any punch they were throwing
	self:guard(body, false)
	body.model:SetAttribute("Dazed", true)
	show(body.model, "Dazed")
	task.delay(seconds, function()
		if body.fight == fight and fight.dazedUntil == untilTime and self:isHere(body) then
			body.model:SetAttribute("Dazed", nil)
			if not fight.down then
				show(body.model, "DazedOff")
			end
		end
	end)
end

-- A citizen's punch that hit nothing: off balance, and open, for a moment.
local function whiffed(body: any, fight: any, hits: number, name: string)
	local weight = Moves.weight(name)
	if body.fight ~= fight or fight.hits ~= hits or fight.down or not weight then
		return
	end
	fight.busyUntil = math.max(fight.busyUntil, os.clock() + 0.6 + weight.miss)
	fight.swingUntil = fight.busyUntil
	Tags.add(body.model, "Slow", 0.7 + weight.miss, 0.4)
end

-- A citizen swings at another citizen. Both targets are checked again at the hit frame.
function Combat.citizenPunchBody(self: any, attacker: any, name: string, targetBody: any)
	local attack = Attacks[name]
	local fight = attacker.fight
	if not attack or not fight or fight.mode ~= "fight" or fight.foeBody ~= targetBody then return end
	local targetFight = targetBody.fight
	local hits = fight.hits
	fight.busyUntil = os.clock() + attack.free + 0.1
	fight.swingUntil = fight.busyUntil
	show(attacker.model, name)
	task.delay(attack.hit, function()
		local a, b = attacker.root, targetBody.root
		if self:isHere(attacker) and self:isHere(targetBody) and attacker.fight == fight and fight.hits == hits
			and fight.mode == "fight" and targetBody.fight == targetFight and targetFight.mode == "fight"
			and not targetFight.down and flatDistance(a.Position, b.Position) < attack.reach
			and math.abs(a.Position.Y - b.Position.Y) < 4
			and not workspace:Raycast(a.Position + Vector3.new(0, 1.5, 0), b.Position - a.Position, walls) then
			fight.last = os.clock()
			self:_hurtCitizen(attacker, a, targetBody, attack.damage, name)
		else
			whiffed(attacker, fight, hits, name)
		end
	end)
end

-- A citizen swings at a player.
function Combat.citizenPunch(self: any, body: any, name: string, player: Player)
	local attack = Attacks[name]
	local fight = body.fight
	local hits = fight.hits
	fight.busyUntil = os.clock() + attack.free + 0.1
	fight.swingUntil = fight.busyUntil
	show(body.model, name)
	task.delay(attack.hit, function()
		local root = livingRoot(player)
		if
			root
			and self:isHere(body)
			and body.fight == fight
			and fight.hits == hits -- being hit first stops the punch
			and flatDistance(root.Position, body.root.Position) < attack.reach
			and math.abs(root.Position.Y - body.root.Position.Y) < 4
		then
			fight.last = os.clock()
			self:_hurtPlayer(body, body.root, player, attack.toPlayer, name)
		else
			whiffed(body, fight, hits, name)
		end
	end)
end

------------------------------------------------------------------------- players

-- A player knocked off their feet but not out. The healthier they are, the
-- quicker they're back up: above 60% health almost at once (and a fast get-up),
-- 30-60% somewhere between, below 30% as long as a knockout.
function Combat._knockPlayer(self: any, player: Player, state: any, root: BasePart, toAttacker: Vector3, healthLeft: number)
	local character = player.Character
	if not character then
		return
	end
	state.down = true
	state.dazedUntil = 0
	state.blocking = false
	character:SetAttribute("Dazed", nil)
	hurtEvent:FireClient(player, "Knockdown", roomToFall(root.Position, toAttacker))
	show(character, "Knockdown", player)
	local fast = healthLeft > 0.6
	local onFloor = if fast then 0.3 elseif healthLeft >= 0.3 then 0.3 + (0.6 - healthLeft) / 0.3 * 2.2 else DOWN_TIME
	task.delay((if fast then 0.5 else 0.7) + onFloor, function() -- 0.7: the fall itself
		if player.Character ~= character or not player.Parent then
			return
		end
		local getUp = if fast then "GetUpFast" else "GetUp"
		hurtEvent:FireClient(player, getUp)
		show(character, getUp, player)
		task.wait(if fast then GET_UP_TIME / 2 else GET_UP_TIME)
		state.down = false
		state.safeUntil = os.clock() + PLAYER_SAFE_TIME
		state.noDownUntil = os.clock() + NO_REDOWN
	end)
end

-- A player out on their feet: their game plants them and plays Dazed.
function Combat._dazePlayer(self: any, player: Player, state: any, seconds: number)
	local character = player.Character
	if not character then
		return
	end
	local untilTime = os.clock() + seconds
	state.dazedUntil = untilTime
	state.blocking = false
	character:SetAttribute("Dazed", true)
	hurtEvent:FireClient(player, "Dazed", nil, seconds)
	show(character, "Dazed", player)
	task.delay(seconds, function()
		if state.dazedUntil == untilTime and player.Character == character then
			character:SetAttribute("Dazed", nil)
			if not state.down then
				show(character, "DazedOff", player)
			end
		end
	end)
end

function Combat._hurtPlayer(self: any, attacker: any, attackerRoot: BasePart, player: Player, damage: number, moveName: string?)
	if self.pins.of[player] then
		self.pins:struck(player, attacker, damage)
		return
	end
	local root = livingRoot(player)
	local character = player.Character
	local state = self:_state(player)
	local now = os.clock()
	if not root or not character or state.down or now < state.safeUntil or character:FindFirstChildOfClass("ForceField") then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local toAttacker = flat(attackerRoot.Position - root.Position)
	local usedMove = moveName and (Moves.all[moveName] :: any)
	local counterHit = typeof(attacker) == "Instance" and attacker:IsA("Player") and self:_state(attacker).counterHit

	-- Mid-dodge: it misses, and they get a counter.
	if now < (state.dodgeUntil or 0) then
		state.counterUntil = now + COUNTER_WINDOW
		hurtEvent:FireClient(player, "Dodged")
		return
	end

	-- Guard up, facing the hit, and not out on their feet: blocked.
	if state.blocking and not dazed(state) and not (usedMove and usedMove.unblockable) and not counterHit
		and flat(root.CFrame.LookVector):Dot(toAttacker) > 0
	then
		if now - (state.blockAt or 0) <= PERFECT_BLOCK then
			state.counterUntil = now + COUNTER_WINDOW
			hurtEvent:FireClient(player, "PerfectBlock")
			show(character, "BlockHit", player)
			return
		end
		local broken = spendGuard(state, guardCost(moveName, usedMove))
		humanoid.Health = math.max(1, humanoid.Health - damage * BLOCK_TAKES)
		local full = addStagger(state, staggerOf(moveName) / 3)
		if broken then
			state.blocking = false
			full = full or addStagger(state, GUARD_BREAK_STAGGER)
			hurtEvent:FireClient(player, "GuardBreak", nil, GUARD_BREAK_STUN)
			show(character, "HitFrontReel", player)
		else
			hurtEvent:FireClient(player, "BlockHit")
			show(character, "BlockHit", player)
		end
		if full and not dazed(state) then
			self:_dazePlayer(player, state, DAZE_PLAYER)
		end
		character:SetAttribute("Stagger", math.floor(state.stagger or 0))
		character:SetAttribute("GuardLeft", math.floor(state.guard or GUARD_MAX))
		self.hooks.playerHurt(attacker, player, "hit")
		return
	end

	-- Nobody dies in a fist fight. Running out of health means a knockdown.
	if humanoid.Health - damage > 1 then
		humanoid.Health -= damage
		local way = Reactions.way(toAttacker, moveName)
		local strike = moveName and Attacks[moveName]
		local boost = if strike then damage / strike.toPlayer else 1
		local healthNow = humanoid.Health / math.max(humanoid.MaxHealth, 1)
		local power = Reactions.power(moveName, boost, (state.stagger or 0) / STAGGER_MAX, healthNow, false)
		local size = Reactions.size(power)
		if size > 1 and now - state.stunned <= PLAYER_STUN_GAP then
			size = 1 -- not knocked about again straight away
		end
		impactEvent:FireAllClients(character, way, power, moveName)
		local move = Reactions.clip(flat(root.CFrame.LookVector), way, size, moveName) or "Smack" -- only the sound
		if size > 1 then
			state.stunned = now
			local _, met = surroundings(root, way, Reactions.PUSH[size][1])
			if met == "Wall" then
				impactEvent:FireAllClients(character, way, power, "Wall")
				if flat(root.CFrame.LookVector):Dot(way) < -0.4 then
					move = "HitWall"
				end
			end
			if size == 3 then
				state.reelUntil = now + 0.3 -- ends a punch they were throwing
			end
		end
		hurtEvent:FireClient(player, move, way, nil, size)
		show(character, move, player)
		self.hooks.playerHurt(attacker, player, "hit")
		local amount, used = staggerOf(moveName)
		local wasDazed = dazed(state)
		if used and used.redaze and wasDazed then
			self:_dazePlayer(player, state, state.dazedUntil - now + used.redaze)
		elseif not wasDazed and addStagger(state, amount) then
			self:_dazePlayer(player, state, DAZE_PLAYER)
		end
		character:SetAttribute("Stagger", math.floor(state.stagger or 0))
		local healthLeft = humanoid.Health / math.max(humanoid.MaxHealth, 1)
		if not (used and used.redaze) and (size > 1 or healthLeft < 0.3) and math.random() < knockChance(state, used, healthLeft) then
			self:_knockPlayer(player, state, root, toAttacker, healthLeft)
		end
		return
	end

	state.dazedUntil = 0
	state.blocking = false
	character:SetAttribute("Dazed", nil)
	state.down = true
	humanoid.Health = math.min(humanoid.Health, 5)
	hurtEvent:FireClient(player, "Knockdown", roomToFall(root.Position, toAttacker))
	show(character, "Knockdown", player)
	self.hooks.playerHurt(attacker, player, "knockout")
	task.delay(0.7 + DOWN_TIME, function()
		if player.Character ~= character or not player.Parent then
			return
		end
		hurtEvent:FireClient(player, "GetUp")
		show(character, "GetUp", player)
		task.wait(GET_UP_TIME)
		state.down = false
		state.safeUntil = os.clock() + PLAYER_SAFE_TIME
		state.noDownUntil = os.clock() + NO_REDOWN
		if humanoid.Health > 0 then
			humanoid.Health = math.max(humanoid.Health, HEALTH_AFTER_KNOCKDOWN)
		end
	end)
end

-- The player's own game says who they ran into. The server sees everyone a
-- little late, so on its own it would miss people who are walking away. It
-- still checks that they are in the air and the hit was possible.
function Combat._diveHit(self: any, player: Player, model: any)
	local root = livingRoot(player)
	if not self.dives[player] or not root or typeof(model) ~= "Instance" then
		return
	end
	local target: any, targetRoot: any = Players:GetPlayerFromCharacter(model), nil
	if target then
		targetRoot = target ~= player and not self:isDown(target) and livingRoot(target)
	else
		for _, body in self.population.bodies do
			if body.model == model and not (body.fight and body.fight.down) then
				target, targetRoot = body, body.root
				break
			end
		end
	end
	if not targetRoot then
		return
	end
	local offset = targetRoot.Position - root.Position
	if
		flatDistance(targetRoot.Position, root.Position) < DIVE_CLAIM
		and math.abs(offset.Y) < 5
		and not workspace:Raycast(root.Position + HEAD, offset, walls)
		and self.pins:begin(player, target)
	then
		self.dives[player] = nil
	end
end

-- A running tackle.
function Combat._dive(self: any, player: Player)
	local now = os.clock()
	local root = livingRoot(player)
	local state = self:_state(player)
	if not root or self:isDown(player) or self.pins.of[player] or now < (self.readyAt[player] or 0) or now < (state.grabReady or 0) then
		return
	end
	self.readyAt[player] = now + 1.6
	state.grabReady = now + Cooldowns.Grab * Cooldowns.Lenience
	show(player.Character :: Model, "Dive", player)
	local dive = {}
	self.dives[player] = dive
	task.wait(DIVE_TIME + DIVE_GRACE)
	if self.dives[player] ~= dive then
		return -- caught someone
	end
	self.dives[player] = nil
	if livingRoot(player) and not self:isDown(player) and not self.pins.of[player] then
		shared.Pin:FireClient(player, "Miss")
		show(player.Character :: Model, "DiveMiss", player)
	end
end

-- A citizen does the same to a player.
function Combat.citizenDive(self: any, body: any, player: Player)
	local fight = body.fight
	local target = livingRoot(player)
	if not target then
		return
	end
	local now = os.clock()
	local hits = fight.hits
	fight.busyUntil = now + 3
	local forward = flat(target.Position - body.root.Position)
	self:plant(body, false)
	self:guard(body, false)
	body.root.CFrame = CFrame.lookAt(body.root.Position, body.root.Position + forward)
	body.humanoid.WalkSpeed = 28
	body.gait(28)
	body.humanoid:MoveTo(body.root.Position + forward * 24)
	show(body.model, "Dive")
	repeat
		task.wait()
		local root = livingRoot(player)
		if not self:isHere(body) or body.fight ~= fight or fight.hits ~= hits then
			return -- hit out of the air
		end
		if root and flatDistance(root.Position, body.root.Position) < DIVE_REACH and math.abs(root.Position.Y - body.root.Position.Y) < 3 and self.pins:begin(body, player) then
			return
		end
	until os.clock() - now > DIVE_TIME
	self:plant(body, true)
	show(body.model, "DiveMiss")
	self:guard(body, true)
	fight.busyUntil = os.clock() + 1.4
end

function Combat._attack(self: any, player: Player, name: any, lockedOn: any)
	local attack = if type(name) == "string" then Attacks[name] else nil
	local hint: Model? = if typeof(lockedOn) == "Instance" and lockedOn:IsA("Model") then lockedOn else nil
	local now = os.clock()
	local root = livingRoot(player)
	if not attack or not root or self:isDown(player) or self.pins.of[player] or now < (self.readyAt[player] or 0) then
		return
	end
	if not Moves.canUse(player, name) then
		return -- not trained enough, wrong power or wrong side
	end
	if dazed(self:_state(player)) then
		return -- out on their feet
	end
	local finisher = (Moves.all[name] :: any).finisher == true
	local weight = Moves.weight(name) :: any
	self.readyAt[player] = now + weight.chain * 0.8 -- leaves room for uneven internet
	-- A counter (after a perfect block or a dodge): harder, and can't be blocked.
	local counter = now < (self:_state(player).counterUntil or 0)
	if counter then
		self:_state(player).counterUntil = 0
	end
	self:_state(player).blocking = false -- can't swing with the guard up
	local boost = if counter then COUNTER_BOOST else 1
	-- A few punches in a row, then a breather. Only chain moves count: a heavy
	-- or a hook on its own ends the chain instead.
	local state = self:_state(player)
	if now - (state.lastPunch or 0) > attack.free + 0.9 or not (Moves.all[name] :: any).combo then -- a bit sooner than the controls, never later
		state.combo = 0
	end
	if (Moves.all[name] :: any).combo then
		state.combo = (state.combo or 0) + 1
		state.lastPunch = now
		if state.combo >= Cooldowns.ComboMax then
			state.combo = 0
			self.readyAt[player] = now + (attack.free + Cooldowns.ComboRest) * Cooldowns.Lenience
		end
	end
	show(player.Character :: Model, name, player)

	-- Lock on to whoever is in front during the swing, so people walking past
	-- don't slip through in the moment before it lands.
	local target: any = nil
	repeat
		task.wait()
		root = livingRoot(player)
		if not root or self:isDown(player) or os.clock() < (state.reelUntil or 0) then
			return
		end
		target = self:_target(player, root, attack.reach, hint, (attack :: any).floor == true) or target
		if target and os.clock() - now >= attack.hit then
			if target.body then
				local body = target.body
				if
					self:isHere(body)
					and flatDistance(body.root.Position, root.Position) < attack.reach + CHASE
					and (not finisher or dazed(body.fight)) -- finishers only land on someone dazed
				then
					state.counterHit = counter
					self:_hurtCitizen(player, root, body, attack.damage * Stats.force(player) * boost, name)
					state.counterHit = nil
					landedEvent:FireClient(player, name, body.model)
					return
				end
			else
				local other = livingRoot(target.player)
				if other and flatDistance(other.Position, root.Position) < attack.reach + CHASE
					and (not finisher or dazed(self:_state(target.player))) then
					state.counterHit = counter
					self:_hurtPlayer(player, root, target.player, attack.toPlayer * Stats.force(player) * boost, name)
					state.counterHit = nil
					landedEvent:FireClient(player, name, target.player.Character)
					return
				end
			end
		end
	until os.clock() - now > attack.hit + LATE
end

-- The closest person in front, with no wall in between. Whoever the player
-- is locked on to (hint) wins if they're in reach and roughly in front: the
-- client turns to face them, but the server sees that a little late.
function Combat._target(self: any, player: Player, root: BasePart, reach: number, hint: Model?, floor: boolean): any
	local best, closest = nil :: any, reach
	local function consider(target: any, other: BasePart, model: Model?)
		local offset = other.Position - root.Position
		local away = Vector3.new(offset.X, 0, offset.Z).Magnitude
		local locked = hint ~= nil and model == hint
		if
			(away < closest or (locked and away < reach + 0.75)) -- they step in, and the server sees it late
			and math.abs(offset.Y) < 4
			and (away < 1 or flat(root.CFrame.LookVector):Dot(flat(offset)) > (if locked then 0 else FACING))
			and not workspace:Raycast(root.Position + HEAD, offset, walls) -- over tables, not through walls
		then
			best, closest = target, away
			if locked then
				closest = -1 -- nobody else can take it now
			end
		end
	end
	for _, body in self.population.bodies do
		-- Only a stomp reaches the floor, and that's all it reaches.
		if (body.citizen.status == "Knocked" or body.citizen.status == "Dead") == floor then
			consider({ body = body }, body.root, body.model)
		end
	end
	for _, other in Players:GetPlayers() do
		local otherRoot = other ~= player and livingRoot(other)
		if otherRoot and not floor and not self:isDown(other) then
			consider({ player = other }, otherRoot, other.Character)
		end
	end
	return best
end

return Combat
