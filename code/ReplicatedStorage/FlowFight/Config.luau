--!strict
-- Every number for the FlowFight test (a prototype of the new combat style:
-- leap from person to person, heavy hits, catch a punch and slam them).
-- Used by ServerScriptService.FlowFightServer and StarterPlayerScripts.FlowFight.
-- The clips are "Flow*" in ReplicatedStorage.Animations (ServerStorage.FlowMoves).

local C = {
	ARENA = Vector3.new(-150, 0.7, -100), -- the open yard behind Old Town, west of the Halvard site

	-- The strikes. size: 1 quick, 2 solid, 3 big; a chain goes 1, 2, 3 and never
	-- repeats the last one. time: press to impact (longer = heavier). hit: where
	-- the clip lands. chain: seconds after landing until the next strike can
	-- start. free: until you can walk off. stop: how long both freeze. pitch:
	-- lower sounds heavier. roll: which way the camera is knocked. down: puts
	-- them on the floor (front: on their face). part: where it lands.
	STRIKES = {
		{ size = 1, clip = "FlowA", react = "FlowHitA", time = 0.18, hit = 0.2, chain = 0.09, free = 0.16, damage = 16, push = 1.2, pushTime = 0.16, stun = 0.75, stop = 0.06, shake = 0.35, pitch = 1.08, roll = 1 },
		{ size = 1, clip = "FlowJab", react = "FlowHitJab", time = 0.16, hit = 0.13, chain = 0.08, free = 0.16, damage = 14, push = 1, pushTime = 0.14, stun = 0.7, stop = 0.05, shake = 0.3, pitch = 1.12, roll = -0.8 },
		{ size = 1, clip = "FlowHook", react = "FlowHitHook", time = 0.2, hit = 0.24, chain = 0.1, free = 0.18, damage = 17, push = 1.3, pushTime = 0.18, stun = 0.8, stop = 0.07, shake = 0.45, pitch = 1, roll = 1.2 },
		{ size = 2, clip = "FlowB", react = "FlowHitB", time = 0.2, hit = 0.2, chain = 0.12, free = 0.2, damage = 18, push = 1.4, pushTime = 0.18, stun = 0.9, stop = 0.08, shake = 0.55, pitch = 0.95, roll = -1.2 },
		{ size = 2, clip = "FlowGut", react = "FlowHitGut", part = "Torso", time = 0.21, hit = 0.24, chain = 0.13, free = 0.22, damage = 19, push = 1, pushTime = 0.18, stun = 1, stop = 0.08, shake = 0.55, pitch = 0.95, roll = 0.6 },
		{ size = 2, clip = "FlowRib", react = "FlowHitRib", part = "Torso", time = 0.2, hit = 0.23, chain = 0.12, free = 0.2, damage = 18, push = 1.2, pushTime = 0.18, stun = 0.95, stop = 0.08, shake = 0.5, pitch = 1, roll = -1 },
		{ size = 2, clip = "FlowBackfist", react = "FlowHitBackfist", time = 0.26, hit = 0.33, chain = 0.15, free = 0.24, damage = 21, push = 1.6, pushTime = 0.22, stun = 1.05, stop = 0.09, shake = 0.65, pitch = 0.92, roll = 1.4 },
		{ size = 3, clip = "FlowC", react = "FlowHitC", part = "Torso", time = 0.3, hit = 0.24, chain = 0.26, free = 0.36, damage = 30, push = 9, pushTime = 0.42, down = true, stop = 0.15, shake = 1.1, pitch = 0.72, roll = 0 },
		{ size = 3, clip = "FlowUpper", react = "FlowHitUpper", time = 0.26, hit = 0.26, chain = 0.2, free = 0.3, damage = 26, push = 2.4, pushTime = 0.3, stun = 1.2, stop = 0.12, shake = 0.9, pitch = 0.82, roll = -0.6 },
		{ size = 3, clip = "FlowOver", react = "FlowHitOver", time = 0.27, hit = 0.27, chain = 0.22, free = 0.32, damage = 27, push = 0.8, pushTime = 0.2, stun = 1.4, stop = 0.13, shake = 0.95, pitch = 0.8, roll = 1 },
		{ size = 3, clip = "FlowHammer", react = "FlowHitHammer", time = 0.33, hit = 0.39, chain = 0.28, free = 0.4, damage = 34, push = 0.6, pushTime = 0.2, down = true, front = true, stop = 0.16, shake = 1.15, pitch = 0.7, roll = 0 },
		{ size = 3, clip = "FlowLaunch", react = "FlowHitLaunch", time = 0.34, hit = 0.4, chain = 0.28, free = 0.4, damage = 34, push = 5, pushTime = 0.55, down = true, stop = 0.16, shake = 1.15, pitch = 0.72, roll = 0 },
	},
	-- The kick that opens someone up: little damage, but their guard is gone.
	-- rest: seconds before you can do it again.
	BREAK = { size = 2, clip = "PushKick", react = "FlowHitGut", part = "Torso", kick = true, apart = 3.5, time = 0.24, hit = 0.33, chain = 0.14, free = 0.24, damage = 4, push = 2.2, pushTime = 0.25, open = 3, rest = 3, stop = 0.09, shake = 0.6, pitch = 0.9, roll = 0 },
	-- Press as a strike lands, once, and the next is "clean".
	CLEAN = { early = 0.03, late = 0.14, time = 0.8, damage = 1.5 }, -- late: seconds past the moment you could chain
	QUICKEN = 0.015, QUICKEN_MOST = 0.18, -- strikes get this much faster per hit in a row
	STREAK_LASTS = 3.5, -- seconds without landing anything before it's lost
	KNOCKOUT_AT = 8, -- hits in a row that buy a one-hit knockout

	-- The knockouts (ServerStorage.FlowMoves3): one matched pair each, both clips
	-- run together. hits: { place in the clip, part, strength, camera roll, more }.
	-- The last hit is the big one. after: from then until you're free.
	KNOCKOUTS = {
		{ clip = "KnockA", react = "KnockedA", apart = 2.8, after = 0.6, hits = { { 0.24, "Torso", 0.6, 0.8 }, { 0.52, "Head", 0.7, -1 }, { 0.9, "Head", 0.95, 0, "kick" }, { 1.36, "Head", 1.35, 1 } } },
		{ clip = "KnockB", react = "KnockedB", apart = 3.1, after = 0.55, hits = { { 0.25, "Torso", 0.6, 1, "kick" }, { 0.86, "Head", 1.35, -1.6, "kick" } } },
		{ clip = "KnockC", react = "KnockedC", apart = 2.2, after = 0.75, hits = { { 0.12, "Torso", 0.25, 0, "grab" }, { 1.2, "Torso", 1.4, 0, "crack" } } },
		{ clip = "KnockD", react = "KnockedD", apart = 2.8, after = 0.8, hits = { { 0.32, "Head", 0.95, 0.4 }, { 0.99, "Torso", 1.4, 0 } } },
		{ clip = "KnockE", react = "KnockedE", apart = 2.4, after = 0.65, hits = { { 0.13, "Torso", 0.25, 0, "grab" }, { 0.76, "Torso", 0.9, 0, "slam" }, { 1.22, "Head", 1.35, 0.8 } } },
		{ clip = "KnockF", react = "KnockedF", apart = 3.1, after = 0.7, hits = { { 0.38, "Head", 1.35, 1.2 } } },
	},
	-- With a wall close behind them (WALL_NEAR studs), one of these instead
	-- (ServerStorage.FlowMoves4). "wall": that blow puts them into it. through:
	-- only on a wall weak enough, and the last kick sends them out the other side.
	WALL_KNOCKOUTS = {
		{ clip = "KnockWallA", react = "KnockedWallA", apart = 2.6, after = 0.7, hits = { { 0.14, "Torso", 0.25, 0, "grab" }, { 0.6, "Head", 0.95, 0.6, "wall" }, { 1.1, "Head", 1.35, -0.8, "wall" } } },
		{ clip = "KnockWallB", react = "KnockedWallB", apart = 3.1, after = 0.7, hits = { { 0.3, "Torso", 0.7, 0, "kick" }, { 0.46, "Torso", 0.5, 0, "wall" }, { 0.76, "Head", 0.65, 1.2 }, { 0.96, "Head", 0.75, -1.2 }, { 1.34, "Head", 1.35, 1, "wall" } } },
		{ clip = "KnockWallC", react = "KnockedWallC", apart = 2.6, after = 0.6, through = true, hits = { { 0.14, "Torso", 0.25, 0, "grab" }, { 0.42, "Head", 0.85, 0, "kick" }, { 1, "Torso", 1.4, 0, "kick" } } },
	},
	WALL_NEAR = 6.5, WALL_STAND = 2.2, -- how far from the wall they stand for it
	WALL_THROUGH = { force = 56, speed = 58, up = 9 },
	-- Slow motion on finishing hits. Only some of them: chance is how often
	-- (knockouts: never two in a row; last: never two waves in a row without).
	-- The last one standing. slide: how much longer they fly.
	LAST = { chance = 0.5, speed = 0.13, time = 1.05, slide = 2.4 },
	-- A knockout. before: seconds of the clip that wind down into the hit, to
	-- `into` speed; then after the hit everything crawls at `speed` and eases back.
	KNOCKOUT_SLOW = { chance = 0.3, before = 0.16, into = 0.25, speed = 0.13, time = 0.8, stop = 0.13, plainStop = 0.12 },
	KNOCKOUT_ROOM = 13, -- everyone else backs off this far and watches

	-- Who turns up, wave by wave; the last one repeats.
	WAVES = {
		{ "Regular", "Regular", "Regular", "Regular" },
		{ "Regular", "Regular", "Regular", "Blocker", "Blocker" },
		{ "Regular", "Regular", "Regular", "Regular", "Heavy" },
		{ "Regular", "Regular", "Regular", "Blocker", "Blocker", "Heavy" },
	},
	-- Blocker: guards from the front until kicked, caught or thrown into.
	-- Heavy: punches do nothing and his swing can't be caught until he's opened up.
	KINDS = {
		Regular = { health = 100, scale = 1 },
		Blocker = { health = 110, scale = 1.04 },
		Heavy = { health = 240, scale = 1.2, heavy = true, swing = 0.95, open = 1.8 },  -- open: after he misses
	},
	-- What their hits do to you (Heavies: with each attack below). push: studs.
	-- down: off your feet. Out of health, the test ends (nobody dies).
	HITS = {
		Regular = { damage = 8, push = 2 },
		Blocker = { damage = 10, push = 2.6 },
	},
	LOSE_TIME = 1.9, -- on the floor before the test ends
	HEALTH_AFTER = 40, -- what you're left with

	-- What a Heavy throws. hit: where it lands in the clip. lands: seconds until
	-- it does. again: a second blow, that much later. rush: runs at you from afar.
	HEAVY = {
		{ clip = "Haymaker", hit = 0.567, lands = 0.95, damage = 24, push = 10, down = true },
		{ clip = "HeavySwipe", hit = 0.72, lands = 0.95, damage = 22, push = 12, down = true },
		{ clip = "HeavySlam", hit = 0.93, lands = 1.15, reach = 5, slam = true, damage = 30, push = 9, down = true },
		{ clip = "HeavyCombo", hit = 0.5, lands = 0.8, again = 0.54, damage = 14, push = 1.8, second = { damage = 24, push = 11, reach = 5.5, down = true } },
		{ clip = "HeavyToss", hit = 0.57, lands = 1, reach = 4.2, toss = true, damage = 30, push = 13, down = true }, -- by the neck, and away
	},
	TOSS = { apart = 2.6, release = 1.63, slam = 2 }, -- places in HeavyToss / HeavyTossed
	HEAVY_RUSH = { clip = "HeavyCharge", finish = "HeavyRam", hit = 0.1, lands = 1.25, runs = 0.75, most = 15, from = 8.5, rush = true, damage = 28, push = 16, down = true },
	-- How often one, two or three attack at once. They swing at the same moment:
	-- counter once for each of them. One you don't answer still hits you.
	GROUP = { 0.4, 0.35, 0.25 },
	GROUP_EXTRA = 0.1, -- seconds longer to answer, per extra attacker
	NEAR = 6.5, -- they wait here for each other before swinging
	-- What the second and third get, one after the other.
	NEXT = { time = 0.24, after = 0.16, damage = 35, push = 4, pushTime = 0.4, moves = {
		{ clip = "FlowBackfist", hit = 0.33, react = "FlowHitC", roll = 1.4 },
		{ clip = "FlowLaunch", hit = 0.4, react = "FlowHitLaunch", roll = -1 },
	} },
	-- Two at once, one move (ServerStorage.FlowMoves5): the one you caught is
	-- swung round into his friend's punch, then your right puts the friend down.
	-- far: studs from you to the friend while he swings. turn: seconds, plus up to
	-- this much more the further round. take, hit: places in the clip. step: from
	-- one to the other. needs: studs of clear ground behind you to do it in.
	PAIR = { far = 5.5, turn = { 0.24, 0.12 }, take = 0.3, hit = 0.66, step = 0.36, after = 0.26, damage = { 35, 42 }, aside = 3.5, push = 4 },
	-- Anyone else who swings meanwhile is slapped aside and stumbles past you.
	PAST = { time = 0.6, beyond = 2.6, wide = 2.4, turns = 0.8 },
	TAUNT = { 4, 11 }, -- seconds between one person's taunts
	-- How a strike's time is spent: { share of the time, share of the way to
	-- impact }. Pull back, hang there, then snap.
	WIND = { { 0, 0 }, { 0.36, 0.44 }, { 0.66, 0.54 }, { 1, 1 } },
	SLOW_AFTER = { 0.5, 0.4 }, -- after a strike: seconds, walking speed
	SLOW_BIG = { 1, 0.2 }, -- after a counter, a slam or the third strike
	DODGE = { time = 0.32, distance = 6.5, safe = 0.4, cooldown = 1.1 }, -- cooldown: after one ends, until the next
	-- Close dodge, a move you unlock (player attribute CloseDodge): get out in
	-- the last `window` seconds before a blow lands and everything slows for a
	-- moment; your next strike, within `lasts` seconds, does `damage` times more.
	CLOSE = { window = 0.24, reach = 10, slow = 0.7, speed = 0.25, crowd = { 1, 0.25 }, safe = 0.9, lasts = 2.5, damage = 1.75 },
	-- Dodged out from between them: whoever is in front of the swing gets it.
	FRIENDLY = { since = 1.1, reach = 7.5, damage = 16, heavy = 42, speed = 30, up = 12 },
	-- A Heavy who's nearly done: slower to swing, slower on his feet, no charging.
	WORN = { share = 0.35, swing = 1.35, pace = 0.6 },
	SLOW_HURT = { 0.9, 0.35 }, -- after being hit
	SLOW_CROWD = { 0.9, 0.3 }, -- everyone else, while you catch someone
	KO_STOP = 1.8, -- a hit that knocks them out freezes this much longer
	APART = 3.1, -- studs between the two when a strike lands (the clips are made for it)
	REACH = 18, -- how far a strike can leap
	CHAIN_RESET = 1.1, -- seconds without a strike before the chain starts over
	BUFFER = 0.4, -- a press this long before you're ready still counts

	-- Their attack: a swing lands SWING seconds after it starts.
	SWING = 0.7,
	SWING_REACH = 4.4,
	COUNTER_FROM = 0.08, -- seconds into the swing when it can first be caught
	GRACE = 0.1, -- the server waits this much longer for a catch, for lag
	COUNTER_REACH = 14,
	REST = { 0.9, 1.8 }, -- seconds between attacks
	PLAYER_STUN = 0.42,

	CATCH = 0.07, -- seconds to get hold of the arm
	-- Then time slows for the two of you: { real seconds, place in the clip }.
	-- Still holding the button at the end = slam.
	CATCH_SLOW = { { 0, 0.105 }, { 0.14, 0.15 }, { 0.26, 0.3 } },
	CAMERA_BACK = 1.5, -- studs further out than the normal camera
	GRAB_APART = 2.2,
	-- time: to impact. after: from impact until you're free.
	ELBOW = { time = 0.19, hit = 0.15, after = 0.3, damage = 35, push = 3.5, pushTime = 0.35 },
	SLAM = { time = 0.8, hit = 1.02, after = 0.55, damage = 60, splash = 6,
		-- dig in, strain up, hang at the top, drop: { real seconds, place in the clip }
		curve = { { 0, 0 }, { 0.17, 0.22 }, { 0.5, 0.7 }, { 0.66, 0.79 }, { 0.8, 1.02 } } },
	-- Grabbing (Circle). Holds you both still while you choose:
	--   Square + stick   a hit that keeps hold (forward knee, sides hook, else the
	--                    belly); after `hits` of those, or if it would finish
	--                    them, one that puts them down
	--   R1 + stick       puts them down at once (back: a full slam)
	--   Circle           throws them where you push; held, overhead and further
	-- Their friends rush in to get them out (BARGE): counter it, or be quicker.
	-- heavy: how many tries before a Heavy with his guard up is really held.
	GRAB = { reach = 9, hold = 2.6, longer = 0.45, hits = 3, heavy = 3, heavyPush = 3.5, miss = 0.4, charge = 0.17 },
	-- time: start to impact. hit: the same in the clip. keep: still held after.
	GRABS = {
		GrabGut = { keep = true, time = 0.21, hit = 0.23, rest = 0.12, damage = 12, part = "Torso", strength = 0.5, roll = 0.8 },
		GrabKnee = { keep = true, time = 0.29, hit = 0.33, rest = 0.16, damage = 17, part = "Head", strength = 0.75, roll = 0, kick = true },
		GrabHook = { keep = true, time = 0.25, hit = 0.27, rest = 0.14, damage = 15, part = "Head", strength = 0.65, roll = 1.2 },
		GrabButt = { time = 0.32, hit = 0.33, after = 0.4, damage = 42, part = "Head", strength = 1.1, roll = 0 },
		GrabElbow = { time = 0.42, hit = 0.47, after = 0.45, damage = 48, part = "Torso", strength = 1.2, roll = 0.6, front = true },
		GrabHip = { time = 0.7, hit = 0.77, after = 0.45, damage = 50, part = "Torso", strength = 1.25, roll = 1, splash = 5 },
		BodySlam = { time = 0.8, hit = 1.02, after = 0.55, damage = 65, part = "Torso", strength = 1.35, roll = 0, splash = 6, slam = true },
		GrabSuplex = { time = 0.72, hit = 0.9, after = 0.7, damage = 130, part = "Torso", strength = 1.35, roll = 0, splash = 5, behind = 1.6 }, -- if you get behind them
	},
	-- speed, up: studs per second as they leave your hands; both grow with
	-- Strength (up to 1 + strength times). hit: into someone or a wall.
	THROWS = {
		GrabThrow = { time = 0.4, hit = 0.46, after = 0.34, damage = 14, speed = 42, up = 15, into = 18 },
		GrabHurl = { time = 0.88, hit = 1.07, after = 0.5, damage = 22, speed = 60, up = 34, into = 30 },
		strength = 0.5, heavy = 0.6, aim = 26, wall = 16,
	},
	BARGE = { clip = "FlowBarge", hit = 0.33, lands = 0.95, runs = 0.5, most = 11, late = true, barge = true, damage = 7, push = 3.5 },
	BARGE_EVERY = { 0.9, 1.7 }, -- seconds between friends rushing in
	-- Knocked into a wall by a Heavy: it cracks, and hurts by how much of the
	-- flight (in studs) it cut short. Under `least` studs it's only a stop.
	-- force: how hard you hit it, per stud of knockback still to go (see
	-- ReplicatedStorage.Walls: weak walls give way and you go through).
	WALL = { least = 1.5, damage = 6, each = 1, most = 18, force = 6, hole = 3 },
	TEST_WALLS = { away = 19, turn = math.pi / 2 }, -- the three breakable walls in the test yard
	-- A Heavy who charged and missed runs on into a wall behind you.
	CRASH = { run = 14, speed = 34, force = 58, damage = 30, dazed = 3.6 },
	-- Sent flying by a Heavy, you knock over whoever is in the way.
	FLUNG = { reach = 3.4, speed = 26, up = 10, damage = 10 },
	-- Friends pull someone who is out back to his feet, once each, unless you
	-- knocked him out with a finisher or get to them first.
	HELP = { after = 2.5, rest = 7, health = 40, speed = 1.6, clip = 3.8, apart = 3, room = 7 },
	-- A thrown body hits people like a bowling ball: they go limp too, and can
	-- take others with them. keep: speed the thrower's body has left. pass: share
	-- of its speed they leave with. least: slower than this only staggers them.
	-- big: all of it when it's a Heavy you threw (and he hurts them more).
	BOWL = { pass = 0.6, keep = 0.75, least = 14, up = 13, relay = 0.6, big = { pass = 0.85, keep = 0.92, reach = 1.2, damage = 1.6 } },
	KNOCK_INTO = 2.8, -- someone thrown this close to another knocks them back too
}

-- how: { clean, knockout, guarded, sharp }, as the player's screen saw it.
function C.damage(strike: any, kind: string, how: any): number
	if how.knockout then
		return if kind == "Heavy" then 120 else 1000
	end
	return strike.damage * (if how.clean then C.CLEAN.damage else 1) * (if how.sharp then C.CLOSE.damage else 1)
end

-- Does it put them on the floor? Someone heavy only goes down for good.
function C.falls(strike: any, kind: string, left: number): boolean
	return left <= 0 or (strike.down == true and kind ~= "Heavy")
end

return C
