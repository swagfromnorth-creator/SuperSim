--!strict
-- Studio tool: the poses for the lock-on strikes (Phase 3).
-- The game never runs this. MoveBuilder turns it into animations:
--   require(ServerStorage.FightMoves)(require(ServerStorage.MoveBuilder), rig)
-- Orthodox stance (left side forward), same guard as RightPunch / LeftPunch.
-- Every strike has a "Hit" marker on the frame it lands.
--   Jab, Cross              the light chain (lead left, rear right)
--   BodyShot                dips and digs the rear hand into the ribs
--   HookLeft, HookRight     round to the head
--   Uppercut                from low, straight up the middle
--   Overhand                loops the rear hand over the top, leaning in
--   Elbow                   short rear elbow across, for close range

return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local G = B.Guard
	local In, Out, InOut = Enum.PoseEasingDirection.In, Enum.PoseEasingDirection.Out, Enum.PoseEasingDirection.InOut
	local Linear = Enum.PoseEasingStyle.Linear
	local made: any = {}

	-- windUp, hit, follow: poses. times: { windUp, hit, follow, recover }. plant: the foot that stays put.
	local function strike(name: string, plant: string, times: { number }, windUp: any, hit: any, follow: any)
		made[name] = B.build(name, { frames = {
			{ name = "Guard", t = 0, dir = Out },
			{ name = "WindUp", t = times[1], pose = windUp, plant = plant, dir = In },
			{ name = "Hit", t = times[2], pose = hit, plant = plant, dir = Out, marker = "Hit" },
			{ name = "FollowThrough", t = times[3], pose = follow, plant = plant, dir = InOut },
			{ name = "Recover", t = times[4], style = Linear, dir = Out },
		} }, rig)
	end
	local function P(torso, head, right, left, rightLeg, leftLeg): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left,
			["Right Leg"] = rightLeg or G["Right Leg"], ["Left Leg"] = leftLeg or G["Left Leg"] }
	end

	-- Lead-hand jab: quick, little turn, straight back to guard.
	strike("Jab", "Right Leg", { 0.05, 0.11, 0.15, 0.34 },
		P({ -3, -12, 0, -0.05, -0.08, 0.15 }, { 1, 10 }, G["Right Arm"], { 64, -12, -6, 0, 0, 0.2 }),
		P({ -8, -34, 0, 0.35, -0.08, -0.6 }, { 5, 30 }, { 70, 30, 0, -0.1, 0, 0 }, { 97, 40, 0, 0.1, 0.05, -0.55 }, { -20, 28, 4 }, { 26, 32, -4 }),
		P({ -9, -38, 0, 0.4, -0.08, -0.65 }, { 5, 33 }, { 70, 30, 0, -0.1, 0, 0 }, { 94, 42, 0, 0.1, 0, -0.45 }, { -21, 30, 4 }, { 27, 34, -4 }))

	-- Rear cross: the hips turn through.
	strike("Cross", "Left Leg", { 0.09, 0.17, 0.23, 0.46 },
		P({ 4, -40, 0, 0, -0.18, 0.2 }, { -3, 36 }, { 40, 30, 10, 0.1, 0.1, 0.45 }, { 84, 20, 0, 0, 0, -0.15 }, { -24, 34, 5 }, { 16, 40, -4 }),
		P({ -11, 36, 0, 0, -0.42, -0.4 }, { 8, -32 }, { 99, -34, 0, -0.1, 0.05, -0.55 }, { 58, -26, -8, 0, 0, 0.25 }, { -30, -28, 4, 0, 0, 0.3 }, { 46, -30, -4 }),
		P({ -13, 43, 0, 0, -0.45, -0.48 }, { 8, -37 }, { 90, -26, 0, -0.1, 0, -0.4 }, { 52, -26, -8, 0, 0, 0.25 }, { -32, -34, 4, 0, 0, 0.3 }, { 48, -36, -4 }))

	-- Body shot: drops the level and digs in under the ribs.
	strike("BodyShot", "Left Leg", { 0.08, 0.17, 0.23, 0.5 },
		P({ -2, -30, 0, 0, -0.45, 0.1 }, { 0, 26 }, { 40, 30, 10, 0.1, 0, 0.3 }, { 80, -10, 0, 0.1, 0, -0.1 }, { -30, 30, 4 }, { 36, 32, -4 }),
		P({ -16, 30, 0, -0.1, -0.5, -0.45 }, { 14, -26 }, { 68, -20, 0, -0.1, -0.05, -0.6 }, { 84, -20, -8, 0, 0, 0.2 }, { -34, -26, 4, 0, 0, 0.3 }, { 40, -28, -4 }),
		P({ -18, 36, 0, -0.1, -0.5, -0.5 }, { 15, -30 }, { 64, -24, 0, -0.1, -0.05, -0.55 }, { 84, -22, -8, 0, 0, 0.2 }, { -35, -30, 4, 0, 0, 0.3 }, { 41, -32, -4 }))

	-- Lead hook: opens up, then the hips whip the arm round, level with the jaw.
	strike("HookLeft", "Right Leg", { 0.08, 0.16, 0.22, 0.48 },
		P({ -4, 12, 0, 0, -0.1, 0.1 }, { 2, -10 }, G["Right Arm"], { 88, 62, 0, 0.2, 0.1, 0.1 }, { -16, -4, 4 }, { 16, 2, -4 }),
		P({ -8, -50, 0, 0.3, -0.1, -0.4 }, { 6, 44 }, { 72, 34, 0, -0.1, 0, 0 }, { 92, 28, 0, 0.1, 0.1, -0.3 }, { -26, 40, 4 }, { 30, 44, -4 }),
		P({ -9, -60, 0, 0.32, -0.1, -0.42 }, { 7, 52 }, { 72, 36, 0, -0.1, 0, 0 }, { 90, 22, 0, 0.1, 0.1, -0.25 }, { -27, 46, 4 }, { 31, 50, -4 }))

	-- Rear hook: the mirror, heavier, the whole back side comes round.
	strike("HookRight", "Left Leg", { 0.1, 0.19, 0.25, 0.54 },
		P({ -2, -42, 0, 0, -0.15, 0.15 }, { 0, 38 }, { 88, -62, 0, -0.2, 0.1, 0.15 }, { 80, -10, 0, 0.1, 0, -0.1 }, { -22, 36, 4 }, { 18, 40, -4 }),
		P({ -10, 46, 0, -0.2, -0.3, -0.45 }, { 8, -40 }, { 92, -28, 0, -0.1, 0.1, -0.3 }, { 60, -26, -8, 0, 0, 0.25 }, { -30, -34, 4, 0, 0, 0.3 }, { 44, -36, -4 }),
		P({ -11, 56, 0, -0.22, -0.32, -0.5 }, { 9, -48 }, { 90, -22, 0, -0.1, 0.1, -0.25 }, { 56, -26, -8, 0, 0, 0.25 }, { -31, -40, 4, 0, 0, 0.3 }, { 45, -42, -4 }))

	-- Uppercut: sinks, then drives up through the middle and leans back.
	strike("Uppercut", "Left Leg", { 0.12, 0.22, 0.3, 0.62 },
		P({ -6, -35, 0, 0, -0.3, 0.1 }, { 0, 30 }, { 10, 30, 0, 0.1, -0.1, 0.3 }, { 80, -10, 0, 0.1, 0, -0.1 }, { -30, 30, 4 }, { 34, 32, -4 }),
		P({ 12, 25, 0, -0.1, 0.1, -0.4 }, { -14, -20 }, { 150, -20, 0, -0.1, 0.2, -0.4 }, { 70, -20, -8, 0, 0, 0.2 }, { -18, -20, 4 }, { 22, -22, -4 }),
		P({ 16, 30, 0, -0.1, 0.12, -0.42 }, { -18, -24 }, { 164, -20, 0, -0.1, 0.25, -0.35 }, { 66, -20, -8, 0, 0, 0.2 }, { -18, -24, 4 }, { 22, -26, -4 }))

	-- Overhand: loads up high and back, then falls in over the top.
	strike("Overhand", "Left Leg", { 0.14, 0.26, 0.34, 0.7 },
		P({ 10, -45, 0, 0, -0.15, 0.3 }, { -6, 40 }, { 150, 40, 0, 0.1, 0.2, 0.4 }, { 84, 10, 0, 0.1, 0, -0.1 }, { -26, 36, 4 }, { 18, 40, -4 }),
		P({ -24, 40, 0, 0, -0.45, -0.6 }, { 18, -34 }, { 76, -30, 0, -0.1, 0, -0.6 }, { 50, -20, -10, 0, 0, 0.2 }, { -34, -30, 4, 0, 0, 0.3 }, { 46, -34, -4 }),
		P({ -28, 46, 0, 0, -0.5, -0.65 }, { 20, -38 }, { 60, -30, 0, -0.1, 0, -0.55 }, { 48, -20, -10, 0, 0, 0.2 }, { -35, -34, 4, 0, 0, 0.3 }, { 47, -38, -4 }))

	-- Elbow: the rear arm comes up level and the shoulder turns it across, close in.
	strike("Elbow", "Left Leg", { 0.07, 0.14, 0.2, 0.45 },
		P({ -4, -40, 0, 0, -0.1, 0.1 }, { 2, 36 }, { 90, 50, 0, 0.2, 0.2, 0.2 }, { 80, -10, 0, 0.1, 0, -0.1 }, { -20, 30, 4 }, { 18, 34, -4 }),
		P({ -10, 45, 0, -0.1, -0.15, -0.35 }, { 6, -40 }, { 95, 75, 0, -0.2, 0.25, -0.2 }, { 70, -30, -8, 0, 0, 0.2 }, { -26, -30, 4 }, { 30, -34, -4 }),
		P({ -11, 52, 0, -0.1, -0.15, -0.38 }, { 7, -46 }, { 94, 78, 0, -0.2, 0.25, -0.15 }, { 68, -30, -8, 0, 0, 0.2 }, { -27, -36, 4 }, { 31, -40, -4 }))

	-------------------------------------------------------------------- kicks
	--   FrontKick   rear leg snaps straight out, leaning back
	--   Knee        hands pull the head down, rear knee drives up
	--   LowKick     rear shin chops round into the thigh
	--   PushKick    lead foot shoves them away
	--   Sweep       drops low and spins the rear leg along the floor
	strike("FrontKick", "Left Leg", { 0.13, 0.24, 0.31, 0.62 },
		P({ -6, -24, 0, 0.1, 0, 0.05 }, { 4, 22 }, { 50, 20, 10 }, { 80, 0, -6, 0.1, 0, -0.1 }, { 45, 10, 0 }, { -4, 20, -3 }),
		P({ 16, 10, 0, 0, 0, 0.2 }, { -14, -8 }, { -20, 0, 20 }, { 60, -10, -14 }, { 86, -6, 0, 0, 0.1, -0.2 }, { -10, 4, -3 }),
		P({ 18, 12, 0, 0, 0, 0.22 }, { -16, -10 }, { -22, 0, 22 }, { 58, -10, -14 }, { 80, -6, 0, 0, 0.1, -0.15 }, { -10, 6, -3 }))
	strike("Knee", "Left Leg", { 0.1, 0.2, 0.26, 0.52 },
		P({ -10, -10, 0, 0, 0, 0.2 }, { 8, 8 }, { 110, 10, 0, 0, 0, -0.3 }, { 110, -10, 0, 0, 0, -0.3 }, { -30, 0, 4 }, { 10, 10, -3 }),
		P({ -18, 6, 0, 0, 0.1, -0.3 }, { 14, -4 }, { 70, 15, 0, 0, 0, -0.3 }, { 70, -15, 0, 0, 0, -0.3 }, { 80, 0, 0, 0, 0.6, -0.3 }, { -8, 0, -3 }),
		P({ -20, 6, 0, 0, 0.1, -0.32 }, { 16, -4 }, { 66, 15, 0, 0, 0, -0.3 }, { 66, -15, 0, 0, 0, -0.3 }, { 76, 0, 0, 0, 0.6, -0.3 }, { -8, 0, -3 }))
	strike("LowKick", "Left Leg", { 0.1, 0.2, 0.26, 0.55 },
		P({ -4, -40, 0 }, { 2, 36 }, { 70, 30, 0 }, { 78, -12, 0, 0.1, 0, -0.1 }, { -10, 30, 25 }, { 12, 30, -4 }),
		P({ 6, 40, 0, 0, 0, -0.2 }, { -4, -36 }, { -20, 0, 30 }, { 80, -30, -10 }, { 35, -10, -55, 0, 0.2, -0.2 }, { -6, -30, -4 }),
		P({ 7, 46, 0, 0, 0, -0.22 }, { -5, -40 }, { -22, 0, 30 }, { 80, -32, -10 }, { 30, -10, -62, 0, 0.2, -0.2 }, { -6, -34, -4 }))
	strike("PushKick", "Right Leg", { 0.12, 0.24, 0.32, 0.62 },
		P({ -4, -10, 0 }, { 2, 8 }, { 62, 22, 0, -0.1, 0, 0 }, { 78, -12, 0, 0.1, 0, -0.1 }, { -10, 10, 4 }, { 50, 0, 0 }),
		P({ 18, 0, 0, 0, 0, 0.25 }, { -14, 0 }, { 50, 20, 10 }, { 40, -10, -16 }, { -12, 0, 4 }, { 88, 0, 0, 0, 0.1, -0.25 }),
		P({ 20, 0, 0, 0, 0, 0.28 }, { -16, 0 }, { 48, 20, 10 }, { 38, -10, -16 }, { -12, 0, 4 }, { 84, 0, 0, 0, 0.1, -0.2 }))
	strike("Sweep", "Left Leg", { 0.15, 0.3, 0.38, 0.8 },
		P({ -35, -40, 0, 0, 0, 0.2 }, { 30, 30 }, { 100, 20, -30 }, { 100, -20, 30 }, { -30, 40, 60 }, { 70, 30, -10 }),
		P({ -35, 40, 0 }, { 30, -30 }, { 100, 20, -30 }, { 100, -20, 30 }, { 10, -60, 80 }, { 70, -30, -10 }),
		P({ -35, 50, 0 }, { 30, -40 }, { 100, 20, -30 }, { 100, -20, 30 }, { 10, -80, 80 }, { 70, -36, -10 }))

	------------------------------------------------------- dazed and finishers
	--   Dazed      loop: hands low, swaying, head lolling (stagger meter full)
	--   Haymaker   a huge wild rear hand from way back, only on someone dazed
	--   Headbutt   hands on the collar, lean back, head straight in
	do
		local function sway(side: number): any
			return { Torso = { 6, 4 * side, 7 * side, 0.1 * side, -0.05, 0 }, Head = { 14, -10 * side, -12 * side },
				["Right Arm"] = { 8, 0, 6 + 4 * side }, ["Left Arm"] = { 10, 0, -6 + 4 * side },
				["Right Leg"] = { -4, 0, 4 + 3 * side }, ["Left Leg"] = { 4, 0, -4 + 3 * side } }
		end
		made.Dazed = B.build("Dazed", { loop = true, frames = {
			{ name = "Left", t = 0, pose = sway(-1) },
			{ name = "Right", t = 0.8, pose = sway(1) },
			{ name = "Back", t = 1.6, pose = sway(-1) },
		} }, rig)
	end
	strike("Haymaker", "Left Leg", { 0.3, 0.42, 0.52, 0.95 },
		P({ 12, -60, 0, 0, -0.1, 0.35 }, { -8, 50 }, { 120, 80, 0, 0.2, 0.3, 0.4 }, { 60, -30, -20 }, { -30, 40, 6 }, { 20, 46, -4 }),
		P({ -26, 50, 0, 0, -0.45, -0.7 }, { 20, -40 }, { 90, -50, 0, -0.1, 0.05, -0.6 }, { 40, -30, -20, 0, 0, 0.25 }, { -36, -36, 4, 0, 0, 0.35 }, { 48, -40, -4 }),
		P({ -30, 62, 0, 0, -0.48, -0.74 }, { 22, -48 }, { 80, -60, 0, -0.1, 0, -0.5 }, { 38, -30, -20, 0, 0, 0.25 }, { -37, -42, 4, 0, 0, 0.35 }, { 49, -46, -4 }))
	strike("Headbutt", "Left Leg", { 0.12, 0.2, 0.26, 0.55 },
		P({ 14, -10, 0, 0, 0, 0.25 }, { -20, 8 }, { 110, 10, 0, 0, 0, -0.3 }, { 110, -10, 0, 0, 0, -0.3 }, { -20, 10, 4 }, { 24, 14, -4 }),
		P({ -28, 0, 0, 0, -0.1, -0.5 }, { -10, 0 }, { 80, 15, 0, 0, 0, -0.2 }, { 80, -15, 0, 0, 0, -0.2 }, { -34, 0, 4, 0, 0, 0.3 }, { 36, 0, -4 }),
		P({ -30, 0, 0, 0, -0.1, -0.52 }, { -8, 0 }, { 78, 15, 0, 0, 0, -0.2 }, { 78, -15, 0, 0, 0, -0.2 }, { -35, 0, 4, 0, 0, 0.3 }, { 37, 0, -4 }))

	-- GetUpFront: face-down on the floor, push up, a knee, stand (citizens who land on their front)
	made.GetUpFront = B.build("GetUpFront", { frames = {
		{ name = "Down", t = 0, pose = { Torso = { -88, 0, 0 }, Head = { 30, 0 },
			["Right Arm"] = { 20, 0, 10 }, ["Left Arm"] = { 20, 0, -10 }, ["Right Leg"] = { 0, 0, 4 }, ["Left Leg"] = { 0, 0, -4 } } },
		{ name = "Push", t = 0.4, pose = { Torso = { -62, 0, 0 }, Head = { 26, 0 },
			["Right Arm"] = { 75, 0, 8 }, ["Left Arm"] = { 75, 0, -8 }, ["Right Leg"] = { 55, 0, 4 }, ["Left Leg"] = { -5, 0, -4 } } },
		{ name = "Knee", t = 0.85, pose = { Torso = { -22, 0, 0 }, Head = { 10, 0 },
			["Right Arm"] = { 30, 0, 10 }, ["Left Arm"] = { 35, 0, -10 }, ["Right Leg"] = { 80, 0, 2 }, ["Left Leg"] = { -20, 0, -2 } } },
		{ name = "Up", t = 1.4, pose = B.Guard },
	} }, rig)

	-- Dodges: a quick sidestep or hop back, guard kept up (0.35 s)
	do
		local function dodge(name: string, torso: any, rightLeg: any, leftLeg: any)
			local lean = { Torso = torso, Head = { -torso[1] * 0.5, 0 },
				["Right Arm"] = B.Guard["Right Arm"], ["Left Arm"] = B.Guard["Left Arm"],
				["Right Leg"] = rightLeg, ["Left Leg"] = leftLeg }
			made[name] = B.build(name, { frames = {
				{ name = "Start", t = 0, pose = B.Guard },
				{ name = "Lean", t = 0.12, pose = lean },
				{ name = "Settle", t = 0.35, pose = B.Guard },
			} }, rig)
		end
		dodge("DodgeBack", { 16, 0, 0, 0, -0.3, 0.4 }, { -26, 0, 4 }, { 10, 0, -4 })
		dodge("DodgeLeft", { 4, 8, -16, -0.5, -0.35, 0 }, { 0, 0, 22 }, { 0, 0, -6 })
		dodge("DodgeRight", { 4, -8, 16, 0.5, -0.35, 0 }, { 0, 0, 6 }, { 0, 0, -22 })
	end

	return made
end
