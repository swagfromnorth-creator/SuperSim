--!strict
-- Studio tool: more punches and reactions for the new fight (matched attacker/victim pairs).
-- The game never runs this, and nothing plays these clips yet. Same units as FlowMoves.
--   FlowJab / FlowHitJab            quick left jab            / head pops back
--   FlowHook / FlowHitHook          big right hook            / whipped round the other way
--   FlowGut / FlowHitGut            right shovel to the belly / doubled over, winded
--   FlowRib / FlowHitRib            left hook under the arm   / folds over that side
--   FlowUpper / FlowHitUpper        right uppercut            / up off the feet, stumbles
--   FlowOver / FlowHitOver          overhand right            / dropped to one knee
--   FlowBackfist / FlowHitBackfist  spinning backfist         / spun all the way round
--   FlowHammer / FlowHitHammer      both fists, straight down / face first into the floor (GetUpFront)
--   FlowLaunch / FlowHitLaunch      rising finisher           / thrown up, lands on the back (GetUp)
-- Pairs face each other with the roots D apart. A reaction starts when the punch's "Hit" lands.
-- The strikes start and end in the guard.

return function(B: any, rig: Model, saved: any): any
	local D = 3.1
	local guard, feet = B.Guard, B.Feet
	local onBack, onFront = B.read(saved.GetUp, false, rig), B.read(saved.GetUpFront, false, rig)
	local made: any, parts: any = {}, {}
	local function make(name: string, info: any)
		made[name], parts[name] = B.act(name, info, rig)
	end
	local standing = CFrame.new(0, 0, -D) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, -0.08, 0) * CFrame.Angles(math.rad(-4), math.rad(-18), 0)
	local function still() return standing end

	local function P(torso, head, right, left, rightLeg, leftLeg): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left, ["Right Leg"] = rightLeg, ["Left Leg"] = leftLeg }
	end
	local function F(rx, rz, rl, lx, lz, ll): any
		return { ["Right Leg"] = { rx, rz, rl }, ["Left Leg"] = { lx, lz, ll } }
	end
	local function H(right, left): any
		return { ["Right Arm"] = right or { 0, 0, 0 }, ["Left Arm"] = left or { 0, 0, 0 } }
	end
	local R, L = { ["Right Arm"] = 1, ["Left Arm"] = 0 }, { ["Right Arm"] = 0, ["Left Arm"] = 1 }

	---------------------------------------------------------------- jab
	make("FlowJab", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H(nil, { 0.1, 1.4, -0.55 }) },
		{ t = 0.06, pose = P({ -3, 0, 0, 0, -0.16, 0.12 }, { 2, 0 }, { 66, 24, 0 }, { 70, -4, 0, 0.1, 0, 0.35 }) },
		{ t = 0.14, marker = "Hit", grip = L, pose = P({ -12, -42, 0, 0, -0.28, -0.5 }, { 8, 38 }, { 72, 34, 0, 0, 0, 0.1 }, { 96, 34, 0 }), feet = F(0.5, 1.05, 0.12, -0.6, -1.25, 0) },
		{ t = 0.2, grip = 0, pose = P({ -13, -48, 0, 0, -0.3, -0.52 }, { 9, 43 }, { 72, 34, 0, 0, 0, 0.1 }, { 88, 26, 0 }) },
		{ t = 0.3, pose = P({ -7, -26, 0, 0, -0.18, -0.22 }, { 4, 23 }, { 64, 24, 0 }, { 84, 0, 0 }) },
		{ t = 0.46, pose = guard, feet = feet },
	} })
	make("FlowHitJab", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.05, pose = P({ 6, -14, 0, 0, -0.08, 0.16 }, { 32, 12 }, { 54, 20, 6 }, { 68, -12, -6 }) },
		{ t = 0.14, pose = P({ 9, -8, 0, 0, -0.12, 0.26 }, { 18, 6 }, { 44, 18, 12 }, { 58, -12, -12 }), feet = F(0.55, 1.15, 0.1, -0.64, -0.5, 0) },
		{ t = 0.26, pose = P({ -8, -14, 0, 0, -0.2, 0.12 }, { -8, 12 }, { 58, 22, 2 }, { 74, -12, -2 }) },
		{ t = 0.46, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- right hook
	make("FlowHook", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H({ -0.55, 1.35, -0.4 }) },
		{ t = 0.12, pose = P({ -2, -58, 0, 0, -0.35, 0.25 }, { 2, 50 }, { 78, -66, 0, 0.1, 0.1, 0.25 }, { 82, 6, 0 }), feet = F(0.8, 1.2, 0, -0.7, -0.8, 0) },
		{ t = 0.24, marker = "Hit", grip = R, pose = P({ -14, 46, 0, 0, -0.35, -0.55 }, { 9, -40 }, { 94, 10, 0 }, { 58, -28, -10 }), feet = F(0.75, 1.35, 0.1, -0.65, -1.25, 0) },
		{ t = 0.33, grip = 0, pose = P({ -18, 74, 0, 0, -0.42, -0.6 }, { 11, -60 }, { 88, 46, 0 }, { 42, -30, -18, 0, 0, 0.25 }) },
		{ t = 0.48, pose = P({ -9, 38, 0, 0, -0.28, -0.25 }, { 5, -30 }, { 74, 26, 0 }, { 56, -20, -6, 0, 0, 0.15 }), feet = F(0.7, 1.15, 0, -0.62, -0.9, 0) },
		{ t = 0.74, pose = guard, feet = feet },
	} })
	make("FlowHitHook", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.05, pose = P({ 2, -40, 10, 0.18, -0.12, 0.12 }, { 4, -46, 16 }, { 40, 20, 18 }, { 44, -20, -10 }) },
		{ t = 0.17, pose = P({ -18, -78, 14, 0.42, -0.45, 0.2 }, { -14, -34, 8 }, { 8, 10, 42 }, { 26, 0, -22 }), feet = F(1.15, 0.55, 0, -0.35, -0.5, 0.2) },
		{ t = 0.36, pose = P({ -32, -56, 6, 0.3, -0.6, 0.15 }, { -20, -14 }, { 30, 6, 14 }, { 30, -6, -10 }), feet = F(1.15, 0.65, 0, -0.45, -0.55, 0) },
		{ t = 0.78, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- belly
	make("FlowGut", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H({ -0.1, -0.35, -0.45 }) },
		{ t = 0.12, pose = P({ -14, -46, 0, 0, -0.75, 0.15 }, { 12, 38 }, { 8, 6, 8, 0, 0, 0.35 }, { 92, 6, 0 }), feet = F(0.85, 1.15, 0, -0.75, -0.8, 0) },
		{ t = 0.23, marker = "Hit", grip = R, pose = P({ -16, 36, 0, 0, -0.62, -0.75 }, { 14, -30 }, { 84, -26, 0 }, { 70, -20, -8 }), feet = F(0.8, 1.3, 0.1, -0.7, -1.35, 0) },
		{ t = 0.33, grip = { ["Right Arm"] = 0.4, ["Left Arm"] = 0 }, pose = P({ -10, 48, 0, 0, -0.42, -0.85 }, { 8, -40 }, { 88, -30, 0 }, { 62, -22, -12 }) },
		{ t = 0.48, grip = 0, pose = P({ -8, 20, 0, 0, -0.32, -0.35 }, { 6, -14 }, { 56, 6, 0 }, { 72, -14, 0 }), feet = F(0.7, 1.15, 0, -0.65, -1, 0) },
		{ t = 0.74, pose = guard, feet = feet },
	} })
	make("FlowHitGut", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.06, pose = P({ -30, -8, 0, 0, -0.05, 0.5 }, { -14, 4 }, { 84, 10, 0 }, { 88, -10, 0 }) },
		{ t = 0.16, pose = P({ -52, 0, 0, 0, -0.35, 0.8 }, { -24, 0 }, { 82, 34, 0 }, { 84, -34, 0 }), feet = F(0.65, 1.35, 0.1, -0.7, 0.15, 0.05) },
		{ t = 0.42, pose = P({ -46, 6, 0, 0, -0.6, 0.65 }, { -28, -4 }, { 50, 46, 0 }, { 50, -46, 0 }), feet = F(0.7, 1.35, 0, -0.75, 0.2, 0) },
		{ t = 0.62, pose = P({ -40, 2, 0, 0, -0.52, 0.55 }, { -8, 0 }, { 48, 46, 0 }, { 50, -44, 0 }) },
		{ t = 1.0, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- ribs
	make("FlowRib", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H(nil, { 0.95, -0.1, -0.15 }) },
		{ t = 0.11, pose = P({ -12, 50, 0, -0.15, -0.6, 0.1 }, { 10, -42 }, { 80, 6, 0 }, { 44, 60, 0, 0, 0, 0.3 }), feet = F(0.8, 0.4, 0.2, -0.85, -0.5, 0) },
		{ t = 0.22, marker = "Hit", grip = L, pose = P({ -14, -40, 8, -0.2, -0.6, -0.7 }, { 12, 34 }, { 82, 24, 0 }, { 80, -6, 0 }), feet = F(0.65, 1.1, 0, -0.85, -1.2, 0.05) },
		{ t = 0.31, grip = 0, pose = P({ -15, -64, 8, -0.15, -0.62, -0.72 }, { 13, 54 }, { 78, 34, 0 }, { 74, -36, 0 }) },
		{ t = 0.46, pose = P({ -8, -36, 0, 0, -0.3, -0.25 }, { 5, 30 }, { 68, 26, 0 }, { 70, -20, 0 }), feet = F(0.55, 1, 0, -0.7, -0.9, 0) },
		{ t = 0.7, pose = guard, feet = feet },
	} })
	make("FlowHitRib", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.06, pose = P({ -6, -6, -16, -0.35, -0.12, 0.12 }, { 4, 6, -18 }, { 50, 0, 34 }, { 60, -10, -24 }) },
		{ t = 0.17, pose = P({ -20, 10, -26, -0.5, -0.45, 0.2 }, { -8, -6, -10 }, { 34, 34, 0 }, { 40, -8, -30 }), feet = F(0.35, 0.8, 0.1, -1.15, -0.3, 0) },
		{ t = 0.42, pose = P({ -30, 14, -20, -0.38, -0.62, 0.2 }, { -18, -4, -6 }, { 26, 30, 0 }, { 46, 44, 0 }), feet = F(0.4, 0.85, 0, -1.15, -0.3, 0) },
		{ t = 0.6, pose = P({ -24, 8, -14, -0.28, -0.5, 0.16 }, { -6, 0, -2 }, { 28, 28, 0 }, { 50, 40, 0 }) },
		{ t = 0.94, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- uppercut
	make("FlowUpper", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H({ -0.05, 0.98, -0.5 }) },
		{ t = 0.13, pose = P({ -20, -40, 0, 0, -0.95, -0.05 }, { 18, 32 }, { -4, 10, 10, 0, 0, 0.2 }, { 92, 4, 0 }), feet = F(0.85, 1.05, 0, -0.75, -0.8, 0) },
		{ t = 0.25, marker = "Hit", grip = R, pose = P({ 4, 34, 0, 0, -0.12, -0.75 }, { 8, -28 }, { 120, -20, 0 }, { 50, -14, -14 }), feet = F(0.65, 0.7, 0.25, -0.65, -1.25, 0) },
		{ t = 0.35, grip = 0, pose = P({ 14, 48, 0, 0, 0.12, -0.75 }, { 10, -38 }, { 166, -8, 0 }, { 30, -10, -24 }), feet = F(0.65, 0.55, 0.35, -0.65, -1.25, 0.1) },
		{ t = 0.54, pose = P({ -4, 24, 0, 0, -0.2, -0.35 }, { 4, -20 }, { 92, 14, 0 }, { 58, -14, -6 }), feet = F(0.7, 0.9, 0, -0.65, -1, 0) },
		{ t = 0.82, pose = guard, feet = feet },
	} })
	make("FlowHitUpper", { frames = {
		{ t = 0, stand = 0, pose = guard },
		{ t = 0.05, pose = P({ 18, -4, 0, 0, 0.15, 0.2 }, { 40, 2 }, { 40, 10, 20 }, { 44, -10, -22 }, { -10, 0, 6 }, { 4, 0, -8 }) },
		{ t = 0.17, pose = P({ 28, 6, 0, 0, 0.65, 0.6 }, { 34, -4 }, { 0, 0, 48 }, { 4, 0, -52 }, { 6, 0, 10 }, { 22, 0, -12 }) },
		{ t = 0.33, stand = 1, pose = P({ 4, 10, 0, 0, -0.45, 0.85 }, { 4, -6 }, { 24, 0, 44 }, { 20, 0, -48 }), feet = F(0.75, 1.75, 0, -0.75, 0.5, 0) },
		{ t = 0.5, pose = P({ -22, 4, 0, 0, -0.5, 0.7 }, { -20, 0 }, { 40, 6, 20 }, { 36, -6, -24 }), feet = F(0.75, 1.75, 0, -0.75, 0.5, 0) },
		{ t = 0.68, pose = P({ 2, -8, 4, 0.1, -0.2, 0.4 }, { 8, 6, 4 }, { 44, 14, 8 }, { 50, -12, -12 }), feet = F(0.6, 1.3, 0.2, -0.7, 0, 0) },
		{ t = 1.0, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- overhand
	make("FlowOver", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H({ -0.15, 1.9, -0.35 }) },
		{ t = 0.15, pose = P({ 12, -48, 0, 0, -0.1, 0.35 }, { -6, 42 }, { 176, -20, 0, 0, 0.15, 0.15 }, { 88, 4, 0 }), feet = F(0.85, 1.15, 0, -0.65, -0.7, 0.15) },
		{ t = 0.27, marker = "Hit", grip = R, pose = P({ -22, 36, 0, 0, -0.18, -0.7 }, { 12, -32 }, { 118, -20, 0 }, { 44, -18, -14 }), feet = F(0.75, 1.2, 0.2, -0.65, -1.35, 0) },
		{ t = 0.38, grip = 0, pose = P({ -32, 52, 0, 0, -0.5, -0.45 }, { 18, -40 }, { 62, 4, 0 }, { 26, -14, -22, 0, 0, 0.2 }), feet = F(0.75, 0.9, 0.1, -0.65, -1.35, 0) },
		{ t = 0.56, pose = P({ -20, 28, 0, 0, -0.4, -0.2 }, { 18, -22 }, { 42, 10, 0 }, { 52, -14, -8 }) },
		{ t = 0.88, pose = guard, feet = feet },
	} })
	-- Down on the right knee: R6 legs don't bend, so the shin lies back along the floor.
	local knee = P({ -20, 6, 0, 0, -1.1, 0.75 }, { -20, -4 }, { 24, 0, 14 }, { 50, 30, 0 }, { -72, 0, 4 }, { 62, 0, -6, 0, 0.75, -0.1 })
	make("FlowHitOver", { frames = {
		{ t = 0, stand = 0, pose = guard },
		{ t = 0.06, pose = P({ -20, -8, 0, 0, -0.3, 0.45 }, { -36, 4 }, { 46, 10, 16 }, { 52, -10, -18 }, { -26, 4, 5 }, { 30, 6, -5, 0, 0.25, 0 }) },
		{ t = 0.2, marker = "Land", pose = P({ -28, 2, 0, 0, -1.2, 0.85 }, { -34, 0 }, { 40, 0, 26 }, { 44, 0, -26 }, { -62, 0, 4 }, { 74, 0, -6, 0, 0.75, -0.1 }) },
		{ t = 0.34, pose = knee },
		{ t = 0.66, pose = P({ -26, 4, 0, 0, -1.12, 0.7 }, { -12, 0 }, { 26, 4, 12 }, { 54, 28, 0 }, { -68, 0, 4 }, { 66, 0, -6, 0, 0.75, -0.1 }) },
		{ t = 0.94, pose = P({ -24, -6, 0, 0, -0.5, 0.35 }, { 4, 6 }, { 44, 12, 6 }, { 60, 4, -2 }, { -26, 6, 4 }, { 40, 10, -5, 0, 0.35, 0 }) },
		{ t = 1.25, stand = 1, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- spinning backfist
	-- Turns right all the way round; the head gets there first.
	local around = P({ -4, -378, 0, 0, -0.08, 0 }, { 2, 16 }, { 62, 22, 0, -0.1, 0, 0 }, { 78, -12, 0, 0.1, 0, -0.1 }, { -14, 10, 4 }, { 14, 16, -4 })
	make("FlowBackfist", { partner = still, frames = {
		{ t = 0, stand = 1, pose = guard, grip = 0, feet = feet, hands = H({ 0.6, 1.35, -0.2 }) },
		{ t = 0.09, stand = 0, pose = P({ -8, 14, 0, 0, -0.3, 0 }, { 4, -10 }, { 70, 50, 0 }, { 70, 10, 0 }, { -12, 6, 5 }, { 16, 10, -5 }) },
		{ t = 0.22, pose = P({ -6, -140, 0, 0, -0.18, -0.2 }, { 2, -58 }, { 64, 62, 0 }, { 60, -30, 0 }, { -10, 0, 8 }, { 12, 0, -8 }) },
		{ t = 0.29, grip = 0, pose = P({ -5, -210, -2, 0, -0.16, -0.45 }, { 2, -72 }, { 84, -40, 0 }, { 52, -20, -12 }, { -4, 0, 11 }, { 5, 0, -11 }) },
		{ t = 0.34, marker = "Hit", grip = R, pose = P({ -4, -262, -4, 0, -0.15, -0.65 }, { 2, -72 }, { 90, -88, 0 }, { 46, -10, -22 }, { 0, 0, 14 }, { 0, 0, -14 }) },
		{ t = 0.43, grip = 0, pose = P({ -4, -318, 0, 0, -0.2, -0.55 }, { 2, -40 }, { 86, -84, 0 }, { 44, -10, -24 }, { -8, 0, 12 }, { 8, 0, -12 }) },
		{ t = 0.6, pose = P({ -6, -366, 0, 0, -0.2, -0.25 }, { 2, 4 }, { 66, -20, 0 }, { 62, -12, -8 }, { -14, 6, 6 }, { 14, 10, -6 }) },
		{ t = 0.86, stand = 1, pose = around, feet = feet },
	} })
	make("FlowHitBackfist", { frames = {
		{ t = 0, stand = 0, pose = guard },
		{ t = 0.05, pose = P({ 4, 34, -8, -0.1, -0.08, 0.15 }, { 6, 56, -14 }, { 44, 10, 24 }, { 50, -20, -20 }, { -12, 0, 6 }, { 10, 0, -6 }) },
		{ t = 0.2, pose = P({ -8, 170, -8, -0.25, -0.12, 0.5 }, { -8, 30, -6 }, { 20, 0, 58 }, { 16, 0, -62 }, { -14, 0, 9 }, { 16, 0, -9 }) },
		{ t = 0.38, pose = P({ -14, 300, 6, -0.15, -0.3, 0.75 }, { -12, 16, 4 }, { 26, 0, 46 }, { 22, 0, -50 }, { 16, 0, 10 }, { -18, 0, -10 }) },
		{ t = 0.56, stand = 1, pose = P({ -24, 366, 0, 0, -0.5, 0.6 }, { -20, -4 }, { 36, 4, 24 }, { 36, -4, -28 }), feet = F(0.8, 1.5, 0, -0.8, 0.2, 0) },
		{ t = 0.74, pose = P({ -8, 350, 4, 0.1, -0.24, 0.35 }, { 4, 6, 4 }, { 46, 14, 10 }, { 54, -12, -12 }), feet = F(0.6, 1.2, 0.15, -0.7, -0.1, 0) },
		{ t = 1.05, pose = P({ -4, 342, 0, 0, -0.08, 0 }, guard.Head, guard["Right Arm"], guard["Left Arm"]), feet = feet },
	} })

	---------------------------------------------------------------- double hammer
	make("FlowHammer", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H({ -0.3, 1.95, -0.35 }, { 0.3, 1.95, -0.35 }) },
		{ t = 0.16, pose = P({ 14, 0, 0, 0, 0.02, 0.2 }, { 4, 0 }, { 172, 16, 0, 0, 0.15, 0 }, { 172, -16, 0, 0, 0.15, 0 }), feet = F(0.7, 1, 0, -0.7, -0.75, 0) },
		{ t = 0.27, pose = P({ 22, 0, 0, 0, 0.1, 0.25 }, { 0, 0 }, { 194, 18, 0, 0, 0.2, 0 }, { 194, -18, 0, 0, 0.2, 0 }) },
		{ t = 0.38, marker = "Hit", grip = 1, pose = P({ -14, 0, 0, 0, 0.05, -0.95 }, { 4, 0 }, { 130, 14, 0 }, { 130, -14, 0 }), feet = F(0.75, 0.7, 0.2, -0.75, -1, 0) },
		{ t = 0.5, grip = 0, pose = P({ -34, 0, 0, 0, -0.6, 0.1 }, { 6, 0 }, { 40, 10, 0 }, { 40, -10, 0 }), feet = F(0.8, 0.9, 0, -0.8, -0.7, 0) },
		{ t = 0.74, pose = P({ -28, 0, 0, 0, -0.5, 0.15 }, { 0, 0 }, { 34, 8, 4 }, { 34, -8, -4 }) },
		{ t = 1.15, pose = guard, feet = feet },
	} })
	make("FlowHitHammer", { frames = {
		{ t = 0, stand = 0, pose = guard },
		{ t = 0.05, pose = P({ -26, -4, 0, 0, -0.35, 0.6 }, { -36, 0 }, { 50, 6, 16 }, { 54, -6, -18 }, { 6, 4, 6 }, { 20, 4, -6 }) },
		{ t = 0.13, pose = P({ -64, 0, 0, 0, -1.2, 0.8 }, { -26, 0 }, { 60, 0, 44 }, { 60, 0, -46 }, { 0, 0, 8 }, { 10, 0, -8 }) },
		{ t = 0.21, marker = "Land", pose = P({ -92, 0, 0, 0, -2.45, 0.45 }, { 10, 0 }, { 60, 0, 70 }, { 60, 0, -72 }, { -16, 0, 8 }, { -10, 0, -8 }) },
		{ t = 0.32, pose = P({ -84, 0, 0, 0, -2.0, 0.25 }, { 4, 0 }, { 40, 0, 50 }, { 40, 0, -52 }, { 4, 0, 8 }, { 8, 0, -8 }) },
		{ t = 0.5, pose = onFront, marker = "Down" },
		{ t = 1.1, pose = onFront },
	} })

	---------------------------------------------------------------- rising finisher
	make("FlowLaunch", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H({ -0.05, 0.98, -0.45 }) },
		{ t = 0.16, pose = P({ -28, -58, 0, 0, -1.1, 0.05 }, { 24, 48 }, { -30, 6, 14, 0, 0, 0.2 }, { 88, 10, 0 }), feet = F(0.95, 1.2, 0, -0.8, -0.8, 0) },
		{ t = 0.27, pose = P({ -30, -66, 0, 0, -1.18, 0.05 }, { 26, 54 }, { -40, 6, 16, 0, 0, 0.2 }, { 90, 12, 0 }) },
		{ t = 0.4, marker = "Hit", grip = R, stand = 0.6, pose = P({ 6, 34, 0, 0, 0, -0.8 }, { 10, -28 }, { 124, -20, 0 }, { 40, -10, -20 }, { -16, 0, 5 }, { 14, 0, -5 }), feet = F(0.6, 0.5, 0.2, -0.65, -1.2, 0) },
		{ t = 0.54, grip = 0, stand = 0, pose = P({ 18, 74, 0, 0, 0.95, -0.85 }, { 14, -56 }, { 176, 0, 0 }, { 4, 0, -34 }, { -24, 0, 6 }, { 44, 0, -4, 0, 0.45, 0 }) },
		{ t = 0.74, stand = 1, pose = P({ -18, 44, 0, 0, -0.6, -0.5 }, { 12, -34 }, { 84, 0, 22 }, { 40, -10, -20 }), feet = F(0.8, 0.8, 0, -0.75, -1.1, 0) },
		{ t = 0.9, pose = P({ -10, 24, 0, 0, -0.35, -0.3 }, { 6, -18 }, { 66, 12, 6 }, { 60, -12, -6 }) },
		{ t = 1.2, pose = guard, feet = feet },
	} })
	make("FlowHitLaunch", { frames = {
		{ t = 0, stand = 0, pose = guard },
		{ t = 0.05, pose = P({ 20, -4, 0, 0, 0.3, 0.2 }, { 42, 0 }, { 30, 6, 22 }, { 34, -6, -24 }, { -8, 0, 6 }, { 2, 0, -8 }) },
		{ t = 0.22, pose = P({ 46, 4, 6, 0, 2.0, 0.7 }, { 34, 0 }, { -10, 0, 40 }, { -6, 0, -46 }, { 6, 0, 10 }, { 24, 0, -12 }) },
		{ t = 0.38, pose = P({ 72, 4, 4, 0, 1.9, 1.2 }, { 10, 0 }, { 40, 0, 60 }, { 46, 0, -66 }, { 34, 0, 12 }, { 50, 0, -14 }) },
		{ t = 0.58, marker = "Land", pose = P({ 94, 2, 0, 0, -2.4, 1.6 }, { -16, 0 }, { 40, 0, 78 }, { 44, 0, -84 }, { 52, 0, 10 }, { 40, 0, -12 }) },
		{ t = 0.7, pose = P({ 84, 0, 0, 0, -1.95, 1.58 }, { 12, 6 }, { 20, 0, 60 }, { 22, 0, -70 }, { 16, 0, 10 }, { 30, 4, -12 }) },
		{ t = 0.92, pose = onBack, marker = "Down" },
		{ t = 1.4, pose = onBack },
	} })
	return made, parts
end
