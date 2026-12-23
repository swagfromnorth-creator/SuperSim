--!strict
-- Studio tool: the poses for the FlowFight test (matched attacker/victim pairs).
-- The game never runs this. Same units as GrabMoves (see MoveBuilder.act).
--   FlowA / FlowHitA     driving right straight  / head snaps back
--   FlowB / FlowHitB     left hook, unwinding A  / whipped round and folded
--   FlowC / FlowHitC     boot to the middle      / folded, thrown onto their back
--   FlowDash             the leap that covers a long gap before a strike
--   FlowSwing            an enemy's big, readable right hook (lands at 0.70)
--   FlowCatch / FlowCaught      the arm is caught and turned into a collar grab
--   FlowElbow / FlowElbowed     tap: elbow across the jaw
--   (hold: BodySlam / BodySlammed, which start from the same grab)
-- Pairs face each other: strikes with the roots D apart, grabs GAP apart.

return function(B: any, rig: Model, saved: any): any
	local D, GAP = 3.1, 2.2
	local guard, feet = B.Guard, B.Feet
	local down = B.read(saved.Knockdown, true, rig)
	local made: any, parts: any = {}, {}
	local function make(name: string, info: any)
		made[name], parts[name] = B.act(name, info, rig)
	end
	local function partner(name: string, gap: number): (number) -> CFrame
		local across = CFrame.new(0, 0, -gap) * CFrame.Angles(0, math.pi, 0)
		return function(t) return across * parts[name](t).Torso end
	end
	local standing = CFrame.new(0, 0, -D) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, -0.08, 0) * CFrame.Angles(math.rad(-4), math.rad(-18), 0)
	local function still() return standing end

	local function P(torso, head, right, left): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left }
	end
	local function F(rx, rz, rl, lx, lz, ll): any
		return { ["Right Leg"] = { rx, rz, rl }, ["Left Leg"] = { lx, lz, ll } }
	end

	---------------------------------------------------------------- strikes
	make("FlowA", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = { ["Right Arm"] = { 0, 1.35, -0.55 }, ["Left Arm"] = { 0.5, 1.35, -0.5 } } },
		{ t = 0.09, pose = P({ -6, -44, 0, 0, -0.25, 0.2 }, { 4, 38 }, { 56, 40, 0, 0.1, 0, 0.45 }, { 88, 10, 0, 0, 0, -0.1 }), feet = F(0.7, 1.35, 0.15, -0.7, -0.9, 0.5) },
		{ t = 0.2, marker = "Hit", grip = { ["Right Arm"] = 1, ["Left Arm"] = 0 }, pose = P({ -17, 38, 0, 0, -0.35, -0.55 }, { 11, -34 }, { 98, -34, 0 }, { 46, -20, -12, 0, 0, 0.25 }), feet = F(0.75, 1.45, 0.05, -0.55, -1.3, 0) },
		{ t = 0.28, grip = 0, pose = P({ -21, 54, 0, 0, -0.4, -0.62 }, { 14, -46 }, { 84, 6, 0, -0.1, 0, -0.3 }, { 40, -14, -16, 0, 0, 0.3 }) },
		{ t = 0.4, pose = P({ -10, 32, 0, 0, -0.28, -0.3 }, { 6, -26 }, { 66, 6, 0 }, { 66, 24, -4, 0, 0, 0.15 }), feet = F(0.8, 1.2, 0, -0.6, -1.1, 0) },
		{ t = 0.66, pose = guard, feet = feet },
	} })
	make("FlowB", { partner = still, frames = {
		{ t = 0, pose = P({ -10, 32, 0, 0, -0.28, -0.3 }, { 6, -26 }, { 66, 6, 0 }, { 66, 24, -4, 0, 0, 0.15 }), stand = 1, grip = 0, feet = F(0.8, 1.2, 0, -0.6, -1.1, 0), hands = { ["Right Arm"] = { 0, 1.35, -0.55 }, ["Left Arm"] = { 0.5, 1.3, -0.45 } } },
		{ t = 0.09, pose = P({ -4, 52, 0, 0, -0.4, 0.05 }, { 2, -44 }, { 74, -4, 0 }, { 74, 78, 0, 0.1, 0, 0.2 }), feet = F(0.75, -0.7, 0.5, -0.7, 0.9, 0.1) },
		{ t = 0.2, marker = "Hit", grip = { ["Right Arm"] = 0, ["Left Arm"] = 1 }, pose = P({ -13, -46, 0, 0.1, -0.3, -0.5 }, { 9, 40 }, { 60, 30, 10 }, { 94, -4, 0 }), feet = F(0.7, -1.25, 0, -0.7, 1.2, 0.05) },
		{ t = 0.29, grip = 0, pose = P({ -16, -66, 0, 0.12, -0.36, -0.55 }, { 11, 54 }, { 44, 34, 16, 0, 0, 0.25 }, { 88, -42, 0 }) },
		{ t = 0.42, pose = P({ -8, -36, 0, 0, -0.25, -0.2 }, { 4, 30 }, { 54, 26, 4, 0, 0, 0.15 }, { 74, -20, 0 }), feet = F(0.8, 0.2, 0.3, -0.7, 0.3, 0) },
		{ t = 0.68, pose = guard, feet = feet },
	} })
	local function legs(p: any, right: any, left: any): any
		p["Right Leg"], p["Left Leg"] = right, left
		return p
	end
	make("FlowC", { frames = {
		{ t = 0, stand = 0, pose = legs(P({ -8, -36, 0, 0, -0.2, -0.1 }, { 4, 30 }, { 54, 26, 4, 0, 0, 0.15 }, { 74, -20, 0 }), { -24, 10, 4 }, { 20, 20, -4 }) },
		{ t = 0.12, pose = legs(P({ 0, -22, 0, 0, 0.05, 0 }, { 2, 20 }, { 30, 10, 22 }, { 84, 0, -10 }), { 84, 4, 0, 0, 0.7, -0.1 }, { -6, 14, -2 }) },
		{ t = 0.24, marker = "Hit", pose = legs(P({ 24, 10, 0, 0, -0.08, -0.1 }, { -18, -8 }, { -28, 0, 30 }, { 46, -10, -34 }), { 82, -6, 0, 0, 0.15, -0.35 }, { -24, 2, -3 }) },
		{ t = 0.33, pose = legs(P({ 26, 12, 0, 0, -0.08, -0.16 }, { -20, -8 }, { -32, 0, 36 }, { 42, -10, -40 }), { 80, -6, 0, 0, 0.15, -0.35 }, { -26, 2, -3 }) },
		{ t = 0.5, pose = legs(P({ -14, 14, 0, 0, -0.35, -0.35 }, { 10, -10 }, { 34, 10, 14 }, { 60, -16, -10 }), { 46, 0, 4 }, { -26, 4, -4 }) },
		{ t = 0.8, stand = 1, pose = guard, feet = feet },
	} })
	-- Off both feet, reaching for them: held while a long gap closes.
	make("FlowDash", { frames = {
		{ t = 0, stand = 0, pose = guard },
		{ t = 0.08, pose = legs(P({ -30, -20, 0, 0, -0.25, 0 }, { 24, 16 }, { -30, 10, 14 }, { 70, -6, -6 }), { -46, 0, 4 }, { 62, 0, -4, 0, 0.35, 0 }) },
		{ t = 0.24, pose = legs(P({ -26, -34, 0, 0, 0.25, 0 }, { 22, 28 }, { 30, 36, 10, 0, 0, 0.3 }, { 88, 6, 0 }), { -52, 0, 6 }, { 58, 0, -4, 0, 0.3, 0 }) },
		{ t = 0.5, pose = legs(P({ -26, -38, 0, 0, 0.25, 0 }, { 22, 30 }, { 36, 40, 10, 0, 0, 0.35 }, { 90, 8, 0 }), { -50, 0, 6 }, { 56, 0, -4, 0, 0.3, 0 }) },
	} })

	---------------------------------------------------------------- being hit
	make("FlowHitA", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.05, pose = P({ 13, -4, 0, 0, -0.08, 0.32 }, { 34, 4 }, { 36, 16, 18 }, { 44, -16, -22 }) },
		{ t = 0.15, pose = P({ 20, 10, 0, 0, -0.14, 0.5 }, { 20, -4 }, { 14, 10, 34 }, { 28, -10, -36 }), feet = F(0.7, 1.4, 0.3, -0.6, -0.3, 0) },
		{ t = 0.3, pose = P({ -10, 4, 0, 0, -0.4, 0.35 }, { -16, 4 }, { 34, 16, 12 }, { 48, -14, -14 }), feet = F(0.85, 1.5, 0, -0.6, 0, 0.1) },
		{ t = 0.62, pose = guard, feet = feet },
	} })
	make("FlowHitB", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.05, pose = P({ 2, 26, -10, -0.15, -0.12, 0.12 }, { 4, 52, -16 }, { 42, 20, 10 }, { 40, -20, -18 }) },
		{ t = 0.16, pose = P({ -16, 58, -14, -0.35, -0.4, 0.2 }, { -12, 34, -8 }, { 24, 0, 20 }, { 10, -10, -38 }), feet = F(0.4, -0.7, 0.2, -1.1, 0.5, 0) },
		{ t = 0.34, pose = P({ -30, 40, -6, -0.25, -0.55, 0.15 }, { -18, 14 }, { 28, 6, 8 }, { 34, -6, -10 }), feet = F(0.5, -0.6, 0, -1.1, 0.6, 0) },
		{ t = 0.7, pose = guard, feet = feet },
	} })
	make("FlowHitC", { frames = {
		{ t = 0, stand = 0, pose = guard },
		{ t = 0.05, pose = legs(P({ -44, 0, 0, 0, 0, 0.5 }, { -22, 0 }, { 104, 6, 0 }, { 108, -6, 0 }), { 66, 0, 6 }, { 58, 0, -8 }) },
		{ t = 0.18, pose = legs(P({ 6, -6, 4, 0, 0.55, 0.8 }, { -26, 0 }, { 118, 0, 16 }, { 112, 0, -22 }), { 74, 0, 10 }, { 60, 0, -12 }) },
		{ t = 0.34, pose = legs(P({ 62, -4, 0, 0, -0.9, 1.3 }, { -20, 0 }, { 96, 0, 40 }, { 80, 0, -50 }), { 50, 0, 12 }, { 38, 0, -14 }) },
		{ t = 0.42, marker = "Land", pose = legs(P({ 90, 2, 0, 0, -2.4, 1.6 }, { -14, 0 }, { 30, 0, 78 }, { 34, 0, -84 }), { 46, 0, 10 }, { 34, 0, -12 }) },
		{ t = 0.54, pose = legs(P({ 84, 0, 0, 0, -2.1, 1.6 }, { 10, 6 }, { 24, 0, 60 }, { 26, 0, -70 }), { 20, 0, 10 }, { 34, 4, -12 }) },
		{ t = 0.74, pose = down, marker = "Down" },
		{ t = 1.2, pose = down },
	} })

	---------------------------------------------------------------- their attack
	make("FlowSwing", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = { ["Right Arm"] = { -0.3, 1.35, -0.5 }, ["Left Arm"] = { 0, 0, 0 } } },
		{ t = 0.2, pose = P({ 6, -48, 0, 0, -0.12, 0.3 }, { -4, 44 }, { 118, 66, 0, 0.1, 0.25, 0.3 }, { 80, 6, 0 }), feet = F(0.9, 1.0, 0, -0.7, -0.5, 0) },
		{ t = 0.54, pose = P({ 10, -60, 0, 0, -0.2, 0.42 }, { -6, 54 }, { 128, 76, 0, 0.1, 0.3, 0.4 }, { 86, 10, 0 }) },
		{ t = 0.7, marker = "Hit", grip = { ["Right Arm"] = 0.8, ["Left Arm"] = 0 }, pose = P({ -20, 44, 0, 0, -0.4, -0.55 }, { 13, -38 }, { 94, -18, 0 }, { 42, -20, -14, 0, 0, 0.25 }), feet = F(0.8, 1.4, 0.05, -0.6, -1.3, 0) },
		{ t = 0.8, grip = 0, pose = P({ -24, 62, 0, 0, -0.45, -0.55 }, { 16, -50 }, { 78, 24, 0 }, { 36, -14, -16, 0, 0, 0.3 }) },
		{ t = 1.15, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- the counter
	local HOLD_FEET = { ["Right Leg"] = { 0.85, 0.75, 0 }, ["Left Leg"] = { -0.8, -0.45, 0 } }
	local COLLAR = { ["Right Arm"] = { -0.55, 0.45, -0.6 }, ["Left Arm"] = { 0.55, 0.45, -0.6 } }
	local hold = P({ -5, -6, 0, 0, -0.15, -0.15 }, { 4, 6 }, { 92, 8 }, { 92, -8 })
	local held = legs(P({ 8, 0, 0, 0, 0.35, 0.05 }, { -14, 0 }, { 74, 26, 0 }, { 80, -26, 0 }), { -14, 0, 5 }, { 8, 0, -6 })
	make("FlowCaught", { frames = {
		{ t = 0, stand = 0, pose = legs(P({ -12, -6, 0, 0, -0.2, 0.05 }, { 8, 4 }, { 98, 34, 0 }, { 60, -10, -6 }), { -20, 4, 4 }, { 22, 6, -4 }) },
		{ t = 0.09, pose = P({ -14, 12, 0, 0, -0.25, -0.05 }, { 10, -10 }, { 96, 14, 0 }, { 50, -14, -12 }) },
		{ t = 0.17, pose = legs(P({ 4, 16, 0, 0, 0, 0.1 }, { 16, -8 }, { 84, 20, 8 }, { 56, -20, -14 }), { -16, 0, 5 }, { 14, 0, -6 }) },
		{ t = 0.3, pose = held },
	} })
	make("FlowCatch", { partner = partner("FlowCaught", GAP), frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = { ["Right Arm"] = COLLAR["Right Arm"], ["Left Arm"] = { 1.1, 0.6, -1.15 } } },
		{ t = 0.09, marker = "Hit", grip = { ["Right Arm"] = 0, ["Left Arm"] = 1 }, pose = P({ -4, 16, 0, 0, -0.35, 0.1 }, { 4, -12 }, { 52, 30, 0, 0, 0, 0.3 }, { 100, 20, 0 }), feet = F(0.8, 1.0, 0, -0.85, -0.3, 0.15) },
		{ t = 0.19, grip = 1, pose = P({ -14, -4, 0, 0, -0.35, -0.3 }, { 10, 4 }, { 92, 8 }, { 92, -8 }), feet = HOLD_FEET },
		{ t = 0.3, pose = hold, hands = COLLAR },
	} })
	make("FlowElbowed", { frames = {
		{ t = 0, stand = 0, pose = held },
		{ t = 0.13, pose = P({ 4, -6, 0, 0, 0.2, 0 }, { -6, 0 }, { 70, 24, 0 }, { 74, -24, 0 }) },
		{ t = 0.17, pose = legs(P({ 10, 30, -8, -0.1, 0.1, 0.25 }, { 14, 52, -14 }, { 40, 10, 24 }, { 40, -10, -30 }), { -14, 0, 8 }, { 14, 0, -8 }) },
		{ t = 0.34, pose = legs(P({ 34, 34, -10, -0.2, -0.3, 0.8 }, { 18, 34, -8 }, { 60, 0, 50 }, { 44, 0, -60 }), { 30, 0, 12 }, { 10, 0, -14 }) },
		{ t = 0.52, marker = "Land", pose = legs(P({ 88, 12, 0, 0, -2.35, 1.5 }, { -12, 8 }, { 30, 0, 78 }, { 30, 0, -84 }), { 36, 0, 10 }, { 26, 0, -12 }) },
		{ t = 0.64, pose = legs(P({ 84, 4, 0, 0, -2.1, 1.5 }, { 10, 6 }, { 24, 0, 60 }, { 26, 0, -70 }), { 18, 0, 10 }, { 28, 4, -12 }) },
		{ t = 0.82, pose = down, marker = "Down" },
		{ t = 1.2, pose = down },
	} })
	make("FlowElbow", { partner = partner("FlowElbowed", GAP), frames = {
		{ t = 0, pose = hold, stand = 1, grip = 1, feet = HOLD_FEET, hands = COLLAR },
		{ t = 0.07, grip = { ["Right Arm"] = 0, ["Left Arm"] = 1 }, pose = P({ -2, -42, 0, 0, -0.2, 0.1 }, { 2, 36 }, { 92, 52, 0, 0.2, 0.2, 0.25 }, { 92, -8 }) },
		{ t = 0.15, marker = "Hit", grip = { ["Right Arm"] = 0, ["Left Arm"] = 0.6 }, pose = P({ -12, 44, 0, 0, -0.2, -0.4 }, { 8, -38 }, { 96, 74, 0, -0.2, 0.3, -0.25 }, { 70, -20 }), feet = F(0.85, 0.9, 0, -0.75, -0.8, 0) },
		{ t = 0.24, grip = 0, pose = P({ -15, 60, 0, 0, -0.25, -0.45 }, { 10, -50 }, { 94, 80, 0, -0.2, 0.3, -0.2 }, { 46, -20, -14, 0, 0, 0.2 }) },
		{ t = 0.38, pose = P({ -8, 28, 0, 0, -0.2, -0.2 }, { 4, -22 }, { 76, 30, 0 }, { 62, 4, -4 }) },
		{ t = 0.6, pose = guard, feet = feet },
	} })
	return made, parts
end
