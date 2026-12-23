--!strict
-- Every move in the game, in one list. Shared by the server and the client.
--
-- To add a move:
--   1. Make its animation (same name), then run ServerStorage.ClipStore.sync().
--   2. Add one entry below. That's it for a strike: the controls, the server
--      checks and the animation priority all read from here.
--
-- Fields:
--   kind      "strike" a hit thrown with a button. Other kinds (grab, dive,
--             pin, reaction, life, talk, city) are played by their own code
--             and only need a priority here.
--   priority  Roblox animation priority: "Movement", "Action" .. "Action4"
--   combo     strikes only: which button chain it belongs to, and its place
--             in that chain ({ "Punch", 1 } = first punch of the Punch chain)
--   hit       seconds until it lands (matches the animation's Hit marker)
--   free      seconds until the attacker can move or attack again
--   damage    out of 100, against citizens
--   toPlayer  out of 100, against players
--   reach     studs
--   input     lock-on strikes: which button and stick direction throw it,
--             "Button:dir". Buttons Light (R2), Heavy (R1). Directions are the
--             left stick seen from you towards who you're locked on to:
--             neutral, forward, back, left, right. See Moves.pick.
--   stagger   how much it fills the target's stagger meter (step 10)
--   down      base chance it knocks them down (step 11)
--   react     the stun the target plays when hit from the front
--   finisher  only lands on someone Dazed (Heavy turns into "Finish" then)
--   redaze    finishers: seconds more Dazed instead of coming round
--   fallback  a move whose clip plays until this one is uploaded
--   How heavy it is (Combat.Tags does the slowing). Left out: Moves.weight.
--   pace      your walking speed while you throw it (1 = normal, 0 = feet planted)
--   after     { seconds, speed }: heavy feet once it's over
--   lunge     studs it carries you forward when there's nobody to stop at
--   step      studs you'll step in to reach someone
--   stop      seconds you both freeze as it lands
--   hurt      { staggered for, then slowed for, slowed to }: the one it hits
--   push      { studs, seconds }: how far it shoves them
--   power     how hard it hits: under 1.5 a flinch, under 3 a stumble, more and they reel (Combat.Reactions)
--   side      which way it also knocks them: 1 to your right (a left hand), -1 to your left
--   fall      { back, up, spin }: the speed it sends a falling body off with
--   low       true for the belly or legs
--   miss      seconds longer you're off balance when it hits nothing
--   apart     studs from them where it lands properly, if not an arm's length
--   chain     seconds until a remembered press may start the next one
--   floor     only reaches people on the floor (everything else only reaches the rest)
--   quiet     no sounds, effects, freeze or rumble when it lands
--   shake     how much the camera shakes when it lands
--   needs     optional, who can use it:
--               stats = { Strength = 40 }   minimum training
--               power = "Brute"             a power (see Server.Factions)
--               side  = "Hero"              "Hero", "Villain" or "Neutral"

export type Needs = { stats: { [string]: number }?, power: string?, side: string? }
export type Move = {
	name: string,
	kind: string,
	priority: string,
	combo: { any }?,
	hit: number?,
	free: number?,
	damage: number?,
	toPlayer: number?,
	reach: number?,
	needs: Needs?,
}

local LIST: { [string]: any } = {
	---------------------------------------------------------------- strikes
	RightPunch = { kind = "strike", priority = "Action2", combo = { "Punch", 1 },
		hit = 0.21, free = 0.4, damage = 20, toPlayer = 12, reach = 5 },
	LeftPunch = { kind = "strike", priority = "Action2", combo = { "Punch", 2 },
		hit = 0.15, free = 0.3, damage = 15, toPlayer = 9, reach = 5 },

	-- The street fight's own combination (ServerStorage.StreetMoves), locked on or not.
	StreetJab = { kind = "strike", priority = "Action2", combo = { "Street", 1 }, fallback = "Jab",
		hit = 0.16, chain = 0.3, free = 0.4, damage = 10, toPlayer = 7, reach = 5, stagger = 9, down = 0, react = "StreetHitJab",
		pace = 0.65, after = { 0.2, 0.8 }, lunge = 0.4, step = 1.6, stop = 0.045, hurt = { 0.5, 0.4, 0.7 }, push = { 0.4, 0.18 }, power = 0.8, miss = 0.05 },
	StreetCross = { kind = "strike", priority = "Action2", combo = { "Street", 2 }, fallback = "Cross",
		hit = 0.26, chain = 0.44, free = 0.58, damage = 18, toPlayer = 11, reach = 5, stagger = 13, down = 0.03, react = "StreetHitCross",
		pace = 0.45, after = { 0.3, 0.65 }, lunge = 0.9, step = 2.2, stop = 0.07, hurt = { 0.6, 0.8, 0.5 }, push = { 1, 0.3 }, power = 2, side = -0.3, fall = { 8, 1, -2 } },
	StreetHook = { kind = "strike", priority = "Action2", combo = { "Street", 3 }, fallback = "HookLeft",
		hit = 0.32, chain = 0.62, free = 0.74, damage = 22, toPlayer = 13, reach = 5, stagger = 18, down = 0.15, react = "StreetHitHook",
		pace = 0.3, after = { 0.5, 0.45 }, lunge = 1.2, step = 2.6, stop = 0.11, hurt = { 0.9, 1.2, 0.4 }, push = { 2.2, 0.5 }, power = 2.8, side = 1, fall = { 8, 2, 9 }, miss = 0.3 },

	-- Locked on (ServerStorage.FightMoves). Light: R2 / left mouse.
	Jab = { power = 0.9, kind = "strike", priority = "Action2", combo = { "Light", 1 }, input = { "Light:neutral", "Light:back" },
		hit = 0.11, free = 0.24, damage = 10, toPlayer = 6, reach = 5, stagger = 10, down = 0 },
	Cross = { power = 2, side = -0.3, kind = "strike", priority = "Action2", combo = { "Light", 3 },
		hit = 0.17, free = 0.34, damage = 18, toPlayer = 11, reach = 5, stagger = 12, down = 0, react = "HitFrontJaw" },
	BodyShot = { kind = "strike", power = 2.1, low = true, fall = { 4, 0, 0 }, priority = "Action2", input = { "Light:forward" },
		hit = 0.28, chain = 0.46, free = 0.58, damage = 16, toPlayer = 10, reach = 4.5, stagger = 18, down = 0.05, react = "HitFrontGut" },
	HookLeft = { kind = "strike", power = 2.4, side = 1, fall = { 7, 1.5, 8 }, priority = "Action2", input = { "Light:left" },
		hit = 0.3, chain = 0.5, free = 0.64, damage = 15, toPlayer = 9, reach = 4.5, stagger = 14, down = 0.1, react = "HitFrontJaw" },
	HookRight = { kind = "strike", side = -1, power = 2.4, fall = { 8, 2, -9 }, priority = "Action2", input = { "Light:right", "Heavy:left", "Heavy:right" },
		hit = 0.32, chain = 0.54, free = 0.68, damage = 20, toPlayer = 12, reach = 4.5, stagger = 18, down = 0.1, react = "HitFrontJaw" },
	-- Heavy: R1 / R.
	Overhand = { kind = "strike", side = -0.4, fall = { 7, -2, -3 }, priority = "Action2", input = { "Heavy:neutral" },
		hit = 0.42, chain = 0.7, free = 0.86, damage = 26, toPlayer = 16, reach = 5, stagger = 22, down = 0.3, react = "HitFrontReel" },
	Uppercut = { kind = "strike", fall = { 5, 9, 0 }, priority = "Action2", input = { "Heavy:forward" },
		hit = 0.36, chain = 0.6, free = 0.76, damage = 24, toPlayer = 15, reach = 4.5, stagger = 22, down = 0.3, react = "HitFrontJaw" },
	Elbow = { kind = "strike", side = -0.8, power = 2.2, fall = { 6, 1, -6 }, priority = "Action2", input = { "Heavy:back" },
		apart = 2.2, hit = 0.22, chain = 0.38, free = 0.5, damage = 20, toPlayer = 12, reach = 3.5, stagger = 16, down = 0.1, react = "HitFrontJaw" },
	-- Kick: Y while locked on / C. Hold it for the sweep.
	FrontKick = { kind = "strike", low = true, fall = { 12, 2, 0 }, priority = "Action2", input = { "Kick:neutral" },
		hit = 0.32, chain = 0.6, free = 0.72, damage = 20, toPlayer = 12, reach = 5.5, stagger = 16, down = 0.2, react = "HitFrontGut" },
	Knee = { kind = "strike", low = true, fall = { 5, 4, 0 }, priority = "Action2", input = { "Kick:forward" },
		apart = 2.2, hit = 0.28, chain = 0.5, free = 0.62, damage = 18, toPlayer = 11, reach = 3.5, stagger = 20, down = 0.15, react = "HitFrontGut" },
	LowKick = { kind = "strike", low = true, power = 1.6, side = -0.6, fall = { 4, 0, 0 }, priority = "Action2", input = { "Kick:left", "Kick:right" },
		hit = 0.28, chain = 0.5, free = 0.62, damage = 12, toPlayer = 7, reach = 4.5, stagger = 12, down = 0 },
	PushKick = { kind = "strike", low = true, power = 3.2, fall = { 15, 3, 0 }, priority = "Action2", input = { "Kick:back" },
		hit = 0.34, chain = 0.62, free = 0.76, damage = 14, toPlayer = 8, reach = 5.5, stagger = 14, down = 0.35, react = "HitFrontReel" },
	Sweep = { kind = "strike", low = true, legs = true, fall = { 3, 1, 0 }, priority = "Action2", input = { "Kick:hold" },
		hit = 0.4, chain = 0.85, free = 0.95, damage = 8, toPlayer = 5, reach = 4.5, stagger = 10, down = 1, unblockable = true },
	-- Finishers: Heavy on someone Dazed. They only land on a dazed target.
	Haymaker = { kind = "strike", side = -0.8, fall = { 14, 3, -12 }, priority = "Action2", input = { "Finish:neutral" }, finisher = true, unblockable = true,
		hit = 0.56, chain = 1, free = 1.15, damage = 45, toPlayer = 25, reach = 5, stagger = 0, down = 0.85, react = "HitFrontReel" },
	Headbutt = { kind = "strike", priority = "Action2", input = { "Finish:forward" }, finisher = true, unblockable = true,
		apart = 2.2, hit = 0.28, chain = 0.55, free = 0.7, damage = 30, toPlayer = 18, reach = 3.5, stagger = 0, down = 0.4, react = "HitFrontJaw", redaze = 1 },

	-- Any attack button while someone in front of you is on the floor, and nobody
	-- is standing there to hit instead (CombatControls).
	Stomp = { kind = "strike", floor = true, quiet = true, shake = 0.9, low = true, priority = "Action2", fallback = "FrontKick",
		hit = 0.34, chain = 0.62, free = 0.78, damage = 22, toPlayer = 0, reach = 5, stagger = 0, down = 0,
		pace = 0, after = { 0.3, 0.6 }, lunge = 0, step = 3, stop = 0, apart = 1.4, miss = 0.15 },

	------------------------------------------------------- fighting (code-driven)
	FightStance = { kind = "stance", priority = "Action" },
	Block = { kind = "guard", priority = "Action2" },
	BlockHit = { kind = "reaction", priority = "Action3" },
	-- Stuns: one is picked at random from the pool for the side they were hit on.
	HitFront = { kind = "reaction", priority = "Action3", stun = "Front" },
	HitFrontJaw = { kind = "reaction", priority = "Action3", stun = "Front" },
	HitFrontGut = { kind = "reaction", priority = "Action3", stun = "Front" },
	HitFrontReel = { kind = "reaction", priority = "Action3", stun = "Front" },
	HitBack = { kind = "reaction", priority = "Action3", stun = "Back" },
	HitBackLurch = { kind = "reaction", priority = "Action3", stun = "Back" },
	HitBackStumble = { kind = "reaction", priority = "Action3", stun = "Back" },
	-- Matched to the street punches, stepping back exactly as far as their push.
	StreetHitJab = { kind = "reaction", priority = "Action3", fallback = "HitFront" },
	StreetHitCross = { kind = "reaction", priority = "Action3", fallback = "HitFrontJaw" },
	StreetHitHook = { kind = "reaction", priority = "Action3", fallback = "HitFrontReel" },
	StreetHitHookR = { kind = "reaction", priority = "Action3", fallback = "HitFrontReel" },
	StreetHitGut = { kind = "reaction", priority = "Action3", fallback = "HitFrontGut" },
	StumbleLeft = { kind = "reaction", priority = "Action3", fallback = "HitFrontJaw" },
	StumbleRight = { kind = "reaction", priority = "Action3", fallback = "HitFrontJaw" },
	StumbleFore = { kind = "reaction", priority = "Action3", fallback = "HitBackStumble" },
	ReelLeft = { kind = "reaction", priority = "Action3", fallback = "HitFrontReel" },
	ReelRight = { kind = "reaction", priority = "Action3", fallback = "HitFrontReel" },
	ReelFore = { kind = "reaction", priority = "Action3", fallback = "HitBackStumble" },
	HitWall = { kind = "reaction", priority = "Action3", fallback = "HitBack" },
	Knockdown = { kind = "reaction", priority = "Action4" },
	Dazed = { kind = "reaction", priority = "Action3" }, -- loop while the stagger meter is spent
	GetUpFront = { kind = "reaction", priority = "Action4" }, -- from lying face down
	GetUpFast = { kind = "reaction", priority = "Action4" }, -- GetUp at double speed (high health)
	DodgeBack = { kind = "dodge", priority = "Action3" },
	DodgeLeft = { kind = "dodge", priority = "Action3" },
	DodgeRight = { kind = "dodge", priority = "Action3" },
	GetUp = { kind = "reaction", priority = "Action4" },
	Dive = { kind = "dive", priority = "Action2" },
	DiveMiss = { kind = "dive", priority = "Action3" },
	Tackle = { kind = "dive", priority = "Action3" },
	Tackled = { kind = "reaction", priority = "Action4" },
	TackledBack = { kind = "reaction", priority = "Action4" },
	Grab = { kind = "grab", priority = "Action2" },
	GrabHold = { kind = "grab", priority = "Action2" },
	GrabMiss = { kind = "grab", priority = "Action3" },
	Held = { kind = "reaction", priority = "Action3" },
	BodySlam = { kind = "grab", priority = "Action3" },
	BodySlammed = { kind = "reaction", priority = "Action4" },
	Lift = { kind = "grab", priority = "Action2" },
	LiftFail = { kind = "grab", priority = "Action2" },
	Carry = { kind = "grab", priority = "Action" },

	-------------------------------------------------------------- on the floor
	Pin = { kind = "pin", priority = "Action4" },
	PinHold = { kind = "pin", priority = "Action2" },
	PinPunchRight = { kind = "pin", priority = "Action3" },
	PinPunchLeft = { kind = "pin", priority = "Action3" },
	PinFinish = { kind = "pin", priority = "Action4" },
	PinThrown = { kind = "pin", priority = "Action4" },
	PinRockedRight = { kind = "pin", priority = "Action4" },
	PinRockedLeft = { kind = "pin", priority = "Action4" },
	Pinned = { kind = "pin", priority = "Action2" },
	PinnedHitRight = { kind = "pin", priority = "Action3" },
	PinnedHitLeft = { kind = "pin", priority = "Action3" },
	PinnedFinish = { kind = "pin", priority = "Action4" },
	PinnedPunchRight = { kind = "pin", priority = "Action4" },
	PinnedPunchLeft = { kind = "pin", priority = "Action4" },
	PinnedEscape = { kind = "pin", priority = "Action4" },
	PinnedTurn = { kind = "pin", priority = "Action4" },

	------------------------------------- walk-up actions (ReplicatedStorage.Actions)
	DoorPush = { kind = "action", priority = "Action2" },
	DoorShove = { kind = "action", priority = "Action2" }, -- arms only, over the run
	FridgeSnack = { kind = "action", priority = "Action2" },
	LiftGrip = { kind = "action", priority = "Action2" },
	StepUp = { kind = "action", priority = "Action2" },
	PickUp = { kind = "action", priority = "Action2" },
	PutAway = { kind = "action", priority = "Action2" },

	--------------------------------------------------------------------- life
	Run = { kind = "life", priority = "Movement" },
	InjuredWalk = { kind = "life", priority = "Movement" },
	InjuredIdle = { kind = "life", priority = "Movement" },
	LiftHold = { kind = "life", priority = "Action" },
	Sleep = { kind = "life", priority = "Action4" },

	------------------------------------------------- talking (ServerStorage.TalkMoves)
	Listen = { kind = "talk", priority = "Movement" },
	Flattered = { kind = "talk", priority = "Action2" },
	Offended = { kind = "talk", priority = "Action2" },
	Cower = { kind = "talk", priority = "Action2" },
	Dismiss = { kind = "talk", priority = "Action2" },

	---------------------------------- city life (ServerStorage.CivilianMoves)
	-- Loops sit under the one-offs.
	Phone = { kind = "city", priority = "Movement" },
	Window = { kind = "city", priority = "Movement" },
	Watch = { kind = "city", priority = "Movement" },
	Film = { kind = "city", priority = "Movement" },
	Talk = { kind = "city", priority = "Movement" },
	Whisper = { kind = "city", priority = "Movement" },
	Wave = { kind = "city", priority = "Action2" },
	Wary = { kind = "city", priority = "Action2" },
	Startled = { kind = "city", priority = "Action2" },
	DuckHat = { kind = "city", priority = "Action2", fallback = "Startled" }, -- someone flies low overhead (ServerStorage.CrowdMoves)
	WindBrace = { kind = "city", priority = "Action2", fallback = "Startled" },
	Point = { kind = "city", priority = "Action2" },
	Laugh = { kind = "city", priority = "Action2" },
	Nod = { kind = "city", priority = "Action2" },
	Shh = { kind = "city", priority = "Action2" },
}

local Moves = {}
local all: { [string]: Move } = {}
for name, move in LIST do
	move.name = name
	assert((Enum.AnimationPriority :: any)[move.priority], `[Moves] {name}: unknown priority {move.priority}`)
	if move.kind == "strike" then
		for _, field in { "hit", "free", "damage", "toPlayer", "reach" } do
			assert(type(move[field]) == "number", `[Moves] {name}: strikes need a number for {field}`)
		end
	end
	table.freeze(move)
	all[name] = move :: Move
end
table.freeze(all)

Moves.all = all

function Moves.get(name: any): Move?
	return if type(name) == "string" then all[name] else nil
end

function Moves.priority(name: string): Enum.AnimationPriority?
	local move = all[name]
	return if move then (Enum.AnimationPriority :: any)[move.priority] else nil
end

-- Can this player (or a citizen's attributes holder) use the move right now?
-- Returns false and the reason when they can't.
function Moves.canUse(who: Instance?, name: string): (boolean, string?)
	local move = all[name]
	if not move then
		return false, "no such move"
	end
	local needs = move.needs
	if not needs then
		return true
	end
	if not who then
		return false, "nobody"
	end
	for stat, least in needs.stats or {} do
		local value = who:GetAttribute(stat)
		if type(value) ~= "number" or value < least then
			return false, `needs {stat} {least}`
		end
	end
	if needs.power and who:GetAttribute("Power") ~= needs.power then
		return false, `needs the {needs.power} power`
	end
	if needs.side and who:GetAttribute("Side") ~= needs.side then
		return false, `only for {needs.side}s`
	end
	return true
end

-- How heavy a strike is, for you and for whoever it hits. Anything the move
-- doesn't say comes from which button throws it.
local LIGHT = { pace = 0.5, after = { 0.25, 0.7 }, lunge = 0.5, step = 2, stop = 0.06, hurt = { 0.5, 0.6, 0.6 }, push = { 0.7, 0.2 }, power = 1.6, side = 0, fall = { 6, 1, 0 }, miss = 0.12 }
local HEAVY = { pace = 0.3, after = { 0.5, 0.45 }, lunge = 1.2, step = 2.4, stop = 0.1, hurt = { 0.75, 1, 0.45 }, push = { 1.4, 0.3 }, power = 2.8, side = 0, fall = { 9, 2, 0 }, miss = 0.35 }
local KICK = { pace = 0, after = { 0.35, 0.55 }, lunge = 0, step = 2, stop = 0.09, hurt = { 0.65, 0.9, 0.5 }, push = { 1.4, 0.3 }, power = 2.4, side = 0, fall = { 9, 1.5, 0 }, miss = 0.25 } -- one foot is in the air: no walking
local FINISH = { pace = 0, after = { 0.7, 0.4 }, lunge = 0, step = 2.4, stop = 0.14, hurt = { 1, 1.4, 0.4 }, push = { 2.2, 0.4 }, power = 4, side = 0, fall = { 14, 3, 0 }, miss = 0.5 }
export type Weight = { pace: number, after: { number }, lunge: number, step: number, stop: number, hurt: { number }, push: { number }, chain: number,
	power: number, side: number, fall: { number }, miss: number, apart: number?, low: boolean?, legs: boolean? }
local weights: { [string]: Weight } = {}
for name, move: any in all do
	if move.kind == "strike" then
		local first = move.input and move.input[1] or ""
		local base = if move.finisher then FINISH
			elseif string.find(first, "^Kick") then KICK
			elseif string.find(first, "^Heavy") then HEAVY
			else LIGHT
		local weight: any = { chain = move.chain or move.free, low = move.low, legs = move.legs, apart = move.apart }
		for field, value in base do
			weight[field] = if move[field] ~= nil then move[field] else value
		end
		weights[name] = table.freeze(weight)
	end
end
function Moves.weight(name: string?): Weight?
	return if name then weights[name] else nil
end

-- A random stun reaction for a hit from the "Front" or the "Back".
local stuns: { [string]: { string } } = {}
for name, move in all do
	local side = (move :: any).stun
	if side then
		stuns[side] = stuns[side] or {}
		table.insert(stuns[side], name)
	end
end
for _, list in stuns do
	table.sort(list)
end
function Moves.stun(side: string): string
	local list = stuns[side] or stuns.Front
	return list[math.random(#list)]
end
Moves.stuns = stuns

-- Button chains that repeat a move. Pressing on throws the next one in turn.
Moves.chains = table.freeze({
	Light = { "Jab", "Jab", "Cross" },
})

-- Which strike a lock-on button throws for a stick direction ("neutral",
-- "forward", "back", "left", "right"). Returns nil when the button has
-- nothing there, or when this player can't use it yet.
local byInput: { [string]: string } = {}
for name, move in all do
	for _, key in (move :: any).input or {} do
		assert(not byInput[key], `[Moves] {key} is used by both {byInput[key]} and {name}`)
		byInput[key] = name
	end
end
function Moves.pick(button: string, dir: string, who: Instance?): string?
	local name = byInput[`{button}:{dir}`] or byInput[`{button}:neutral`]
	return if name and Moves.canUse(who, name) then name else nil
end

-- The strikes in one button chain, in order, that this player can use now.
function Moves.chain(chain: string, who: Instance?): { string }
	local found = {}
	for name, move in all do
		local combo = move.combo
		if move.kind == "strike" and combo and combo[1] == chain and Moves.canUse(who, name) then
			table.insert(found, { name = name, order = combo[2] or 0 })
		end
	end
	table.sort(found, function(a, b)
		return if a.order ~= b.order then a.order < b.order else a.name < b.name
	end)
	local names = {}
	for _, entry in found do
		table.insert(names, entry.name)
	end
	return names
end

return Moves
