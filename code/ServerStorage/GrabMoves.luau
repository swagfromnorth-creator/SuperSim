--!strict
-- Studio tool: the poses for running, blocking, grabbing, slams and tackles.
-- The game never runs this. MoveBuilder turns it into animations.
-- In a pair, the two roots stand GAP studs apart, facing each other.

return function(B: any, rig: Model, saved: any): any
	local GAP = 2.2
	local Pose = Enum.AnimationPriority
	local guard, feet = B.Guard, B.Feet
	local down = B.read(saved.Knockdown, true, rig) -- so GetUp follows on from a slam
	local block = {
		Torso = { -9, -10, 0, -0.09, -0.06, -0.28 }, Head = { -8, 8 },
		["Right Arm"] = { 122, 26, 0, -0.35, -0.1, -0.25 }, ["Left Arm"] = { 126, -26, 0, 0.35, -0.1, -0.1 },
		["Right Leg"] = { -18, 4, 6 }, ["Left Leg"] = { 24, 8, -6 },
	}
	local made: any, parts: any = {}, {}
	local function make(name: string, info: any)
		made[name], parts[name] = B.act(name, info, rig)
	end
	-- Another person's torso, seen from this root.
	local ACROSS = CFrame.new(0, 0, -GAP) * CFrame.Angles(0, math.pi, 0)
	local function partner(name: string): (number) -> CFrame
		return function(t) return ACROSS * parts[name](t).Torso end
	end

	---------------------------------------------------------------- run
	do
		local frames = {}
		local STEPS, TIME = 16, 0.56
		for i = 0, STEPS do
			local a = i / STEPS * 2 * math.pi
			local s, c = math.sin(a), math.cos(a)
			-- A leg coming forward is tucked up, so it passes the other like a bent knee.
			frames[i + 1] = { t = TIME * i / STEPS, stand = 0, pose = {
				Torso = { -16, 9 * s, 0, 0, -0.12 + 0.2 * s * s, -0.1 },
				Head = { 12, -8 * s },
				["Right Leg"] = { 12 + 54 * s, 0, 2, 0, 0.6 * math.max(c, 0), -0.25 * math.max(c, 0) },
				["Left Leg"] = { 12 - 54 * s, 0, -2, 0, 0.6 * math.max(-c, 0), -0.25 * math.max(-c, 0) },
				["Right Arm"] = { 22 - 62 * s, 14 - 8 * s, 4, 0, 0.1, 0 },
				["Left Arm"] = { 22 + 62 * s, -14 - 8 * s, -4, 0, 0.1, 0 },
			} }
		end
		make("Run", { loop = true, priority = Pose.Movement, frames = frames })
	end

	---------------------------------------------------------------- block being hit
	make("BlockHit", { frames = {
		{ t = 0, pose = block, stand = 1 },
		{ t = 0.07, pose = {
			Torso = { 9, -16, 0, -0.05, -0.12, 0.22 }, Head = { -16, 12 },
			["Right Arm"] = { 132, 30, 0, -0.35, -0.05, 0.05 }, ["Left Arm"] = { 137, -30, 0, 0.35, -0.05, 0.15 },
		} },
		{ t = 0.18, pose = {
			Torso = { -2, -12, 0, -0.08, -0.12, 0 }, Head = { -11, 9 },
			["Right Arm"] = { 125, 27, 0, -0.35, -0.1, -0.2 }, ["Left Arm"] = { 130, -27, 0, 0.35, -0.1, -0.05 },
		} },
		{ t = 0.35, pose = block },
	} })

	---------------------------------------------------------------- grab and hold
	local HOLD_FEET = { ["Right Leg"] = { 0.85, 0.75, 0 }, ["Left Leg"] = { -0.8, -0.45, 0 } }
	local COLLAR = { ["Right Arm"] = { -0.55, 0.45, -0.6 }, ["Left Arm"] = { 0.55, 0.45, -0.6 } }
	local hold = { Torso = { -5, -6, 0, 0, -0.15, -0.15 }, Head = { 4, 6 }, ["Right Arm"] = { 92, 8 }, ["Left Arm"] = { 92, -8 } }
	local held = {
		Torso = { 8, 0, 0, 0, 0.35, 0.05 }, Head = { -14, 0 },
		["Right Arm"] = { 74, 26, 0 }, ["Left Arm"] = { 80, -26, 0 },
		["Right Leg"] = { -14, 0, 5 }, ["Left Leg"] = { 8, 0, -6 },
	}
	-- Lifted by the collar, toes off the floor, pulling at the hands.
	make("Held", { loop = true, frames = {
		{ t = 0, pose = held },
		{ t = 0.3, pose = { Torso = { 10, 7, 3, 0.05, 0.4, 0.05 }, Head = { -10, -14 }, ["Right Arm"] = { 84, 30, 0 }, ["Left Arm"] = { 70, -22, 0 }, ["Right Leg"] = { 16, 0, 6 }, ["Left Leg"] = { -20, 0, -5 } } },
		{ t = 0.7, pose = { Torso = { 6, -7, -3, -0.05, 0.36, 0.05 }, Head = { -16, 14 }, ["Right Arm"] = { 68, 22, 0 }, ["Left Arm"] = { 88, -30, 0 }, ["Right Leg"] = { -24, 0, 4 }, ["Left Leg"] = { 20, 0, -8 } } },
		{ t = 1, pose = held },
	} })
	make("GrabHold", { loop = true, partner = partner("Held"), frames = {
		{ t = 0, pose = hold, stand = 1, grip = 1, feet = HOLD_FEET, hands = COLLAR },
		{ t = 0.5, pose = { Torso = { -2, -3, 0, 0, -0.1, -0.1 }, Head = { 2, 3 } } },
		{ t = 1, pose = hold },
	} })
	make("Grab", { partner = function() return partner("Held")(0) end, frames = {
		{ t = 0, pose = guard, stand = 0, grip = 0, feet = feet, hands = COLLAR },
		{ t = 0.1, stand = 1, pose = { Torso = { 4, -24, 0, 0, -0.15, 0.2 }, Head = { -2, 22 }, ["Right Arm"] = { 60, -48, 0 }, ["Left Arm"] = { 72, 40, 0 } }, feet = { ["Left Leg"] = { -0.75, -0.6, 0.25 } } },
		{ t = 0.24, marker = "Catch", grip = 1, pose = { Torso = { -20, 4, 0, 0, -0.3, -0.5 }, Head = { 14, -4 }, ["Right Arm"] = { 92, 8 }, ["Left Arm"] = { 92, -8 } }, feet = { ["Left Leg"] = { -0.8, -0.75, 0 }, ["Right Leg"] = { 0.7, 0.9, 0 } } },
		{ t = 0.45, pose = hold, feet = HOLD_FEET },
	} })

	---------------------------------------------------------------- body slam
	make("BodySlammed", { frames = {
		{ t = 0, pose = held },
		{ t = 0.2, pose = { Torso = { 14, 12, 0, 0, 0.02, 0.15 }, Head = { -18, 0 }, ["Right Arm"] = { 60, 10, 0 }, ["Left Arm"] = { 64, -10, 0 }, ["Right Leg"] = { 12, 0, 5 }, ["Left Leg"] = { 18, 0, -6 } } },
		-- Swung up and across the chest, face to the sky, head to the left.
		{ t = 0.5, pose = { Torso = { 82, 78, 0, 0, 1.35, -0.55 }, Head = { 12, 0 }, ["Right Arm"] = { 120, -20, 0 }, ["Left Arm"] = { 20, 20, -30 }, ["Right Leg"] = { 34, 0, 4 }, ["Left Leg"] = { 12, 0, -6 } } },
		{ t = 0.72, pose = { Torso = { 90, 88, 0, 0, 2.65, -1.1 }, Head = { 24, 0 }, ["Right Arm"] = { 150, -20, 0 }, ["Left Arm"] = { -10, 10, -40 }, ["Right Leg"] = { 6, 0, 6 }, ["Left Leg"] = { -14, 0, -6 } } },
		{ t = 0.82, pose = { Torso = { 90, 84, 0, 0, 2.7, -1.15 }, Head = { 22, 0 }, ["Right Arm"] = { 156, -20, 0 }, ["Left Arm"] = { -4, 10, -44 } } },
		{ t = 0.93, pose = { Torso = { 90, 62, 0, 0, 1.3, 0.95 }, Head = { 10, 0 }, ["Right Leg"] = { 44, 0, 8 }, ["Left Leg"] = { 34, 0, -10 } } },
		{ t = 1.02, marker = "Slam", pose = { Torso = { 90, 4, 0, 0, -2.4, 1.5 }, Head = { -16, 0 }, ["Right Arm"] = { 30, 0, 78 }, ["Left Arm"] = { 30, 0, -84 }, ["Right Leg"] = { 42, 0, 10 }, ["Left Leg"] = { 30, 0, -12 } } },
		{ t = 1.14, pose = { Torso = { 84, 0, 0, 0, -2.05, 1.5 }, Head = { 10, 6 }, ["Right Arm"] = { 24, 0, 60 }, ["Left Arm"] = { 26, 0, -70 }, ["Right Leg"] = { 20, 0, 10 }, ["Left Leg"] = { 34, 4, -12 } } },
		{ t = 1.34, pose = down, marker = "Down" },
		{ t = 1.7, pose = down },
	} })
	make("BodySlam", { partner = partner("BodySlammed"), frames = {
		{ t = 0, pose = hold, stand = 1, grip = 1, feet = HOLD_FEET, hands = COLLAR },
		-- Drop under them, hands going round to the back and legs.
		{ t = 0.2, pose = { Torso = { -22, 4, 0, 0, -0.65, -0.35 }, Head = { 16, 0 } }, hands = { ["Right Arm"] = { -1.1, -0.5, 0 }, ["Left Arm"] = { 1.1, 0.3, 0 } } },
		{ t = 0.5, pose = { Torso = { 4, 4, 0, 0, -0.12, 0.05 }, Head = { 14, 0 } }, hands = { ["Right Arm"] = { -0.2, -0.95, 0.55 }, ["Left Arm"] = { 0.2, 0.7, 0.55 } } },
		{ t = 0.72, pose = { Torso = { 12, 0, 0, 0, 0, 0.2 }, Head = { 18, 0 } }, hands = { ["Right Arm"] = { 0, -0.95, 0.5 }, ["Left Arm"] = { 0, 0.75, 0.5 } } },
		{ t = 0.82, pose = { Torso = { 14, 2, 0, 0, 0.02, 0.25 }, Head = { 8, 0 } } },
		{ t = 1.02, grip = 0.85, marker = "Slam", pose = { Torso = { -58, 0, 0, 0, -0.95, -0.75 }, Head = { 26, 0 }, ["Right Arm"] = { 76, 10, 0 }, ["Left Arm"] = { 76, -10, 0 } }, hands = { ["Right Arm"] = { -0.75, -0.3, -0.5 }, ["Left Arm"] = { 0.75, -0.3, -0.5 } } },
		{ t = 1.14, grip = 0, pose = { Torso = { -54, 0, 0, 0, -0.9, -0.7 }, Head = { 30, 0 }, ["Right Arm"] = { 58, 4, 10 }, ["Left Arm"] = { 58, -4, -10 } } },
		{ t = 1.4, pose = { Torso = { -22, -10, 0, 0, -0.3, -0.3 }, Head = { 8, 8 }, ["Right Arm"] = { 34, 0, 14 }, ["Left Arm"] = { 40, 0, -14 } } },
		{ t = 1.7, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- running tackle
	local dive = {
		Torso = { -68, 0, 0, 0, 0, -0.5 }, Head = { 48, 0 },
		["Right Arm"] = { 158, -16, 0 }, ["Left Arm"] = { 158, 16, 0 },
		["Right Leg"] = { -16, 0, 6 }, ["Left Leg"] = { 4, 0, -6 },
	}
	-- Off the run and into the air. Holds the last pose until something is hit.
	make("Dive", { frames = {
		{ t = 0, stand = 0, pose = { Torso = { -16, 0, 0, 0, -0.1, -0.1 }, Head = { 12, 0 }, ["Right Arm"] = { -40, 6, 4 }, ["Left Arm"] = { 84, -22, -4 }, ["Right Leg"] = { 62, 0, 2 }, ["Left Leg"] = { -40, 0, -2 } } },
		{ t = 0.1, pose = { Torso = { -34, 0, 0, 0, -0.45, -0.2 }, Head = { 28, 0 }, ["Right Arm"] = { -34, -14, 10 }, ["Left Arm"] = { -24, 14, -10 }, ["Right Leg"] = { 30, 0, 3 }, ["Left Leg"] = { 10, 0, -3 } } },
		{ t = 0.24, pose = { Torso = { -56, 0, 0, 0, 0.15, -0.4 }, Head = { 42, 0 }, ["Right Arm"] = { 120, -26, 0 }, ["Left Arm"] = { 120, 26, 0 }, ["Right Leg"] = { -24, 0, 4 }, ["Left Leg"] = { 14, 0, -4 } } },
		{ t = 0.36, marker = "Reach", pose = dive },
		{ t = 0.5, pose = dive },
	} })
	-- Nobody there: belly flop, then back up.
	make("DiveMiss", { frames = {
		{ t = 0, stand = 0, pose = dive },
		{ t = 0.16, marker = "Land", pose = { Torso = { -90, 0, 0, 0, -2.5, -0.9 }, Head = { 30, 0 }, ["Right Arm"] = { 168, -24, 0 }, ["Left Arm"] = { 168, 24, 0 }, ["Right Leg"] = { -18, 0, 7 }, ["Left Leg"] = { -26, 0, -7 } } },
		{ t = 0.34, pose = { Torso = { -90, 0, 0, 0, -2.5, -1 }, Head = { 8, 12 }, ["Right Arm"] = { 150, -30, 0 }, ["Left Arm"] = { 160, 30, 0 }, ["Right Leg"] = { 0, 0, 7 }, ["Left Leg"] = { 0, 0, -7 } } },
		{ t = 0.6, pose = { Torso = { -84, 0, 0, 0, -2.2, -0.9 }, Head = { 30, 8 }, ["Right Arm"] = { 60, 0, 22, 0, 0.5, 0 }, ["Left Arm"] = { 60, 0, -22, 0, 0.5, 0 }, ["Right Leg"] = { 4, 0, 7 }, ["Left Leg"] = { 10, 0, -7 } } },
		{ t = 0.85, stand = 0.6, pose = { Torso = { -52, 0, 0, 0, -1.2, -0.7 }, Head = { 34, 4 }, ["Right Arm"] = { 56, 0, 10 }, ["Left Arm"] = { 56, 0, -10 }, ["Right Leg"] = { 10, 0, 5 }, ["Left Leg"] = { 70, 0, -5, 0, 0.6, 0 } }, feet = { ["Right Leg"] = { 0.6, 1.1, 0 }, ["Left Leg"] = { -0.7, -0.6, 0 } } },
		{ t = 1.15, stand = 1, pose = { Torso = { -20, -10, 0, 0, -0.35, -0.2 }, Head = { 12, 8 }, ["Right Arm"] = { 40, 10, 6 }, ["Left Arm"] = { 50, -8, -6 } }, feet = feet },
		{ t = 1.4, pose = guard },
	} })
	make("Tackled", { frames = {
		{ t = 0, stand = 0, pose = { Torso = { 4, 0, 0, 0, 0, 0 }, Head = { -4, 0 }, ["Right Arm"] = { 20, 0, 8 }, ["Left Arm"] = { 24, 0, -8 }, ["Right Leg"] = { -6, 0, 3 }, ["Left Leg"] = { 4, 0, -3 } } },
		-- Folded over the shoulder.
		{ t = 0.1, pose = { Torso = { -14, 0, 0, 0, 0, 0.5 }, Head = { -22, 0 }, ["Right Arm"] = { 78, 6, 0 }, ["Left Arm"] = { 84, -6, 0 }, ["Right Leg"] = { 34, 0, 5 }, ["Left Leg"] = { 22, 0, -5 } } },
		{ t = 0.26, pose = { Torso = { 42, 0, 0, 0, -0.5, 1.15 }, Head = { -24, 0 }, ["Right Arm"] = { 96, -20, 0 }, ["Left Arm"] = { 88, 20, 0 }, ["Right Leg"] = { 40, 0, 8 }, ["Left Leg"] = { 52, 0, -8 } } },
		{ t = 0.42, marker = "Slam", pose = { Torso = { 90, 0, 0, 0, -2.4, 1.5 }, Head = { -14, 0 }, ["Right Arm"] = { 30, 0, 74 }, ["Left Arm"] = { 24, 0, -80 }, ["Right Leg"] = { 22, 0, 12 }, ["Left Leg"] = { 34, 0, -14 } } },
		{ t = 0.56, pose = { Torso = { 87, 0, 0, 0, -2.25, 1.5 }, Head = { 8, 6 }, ["Right Arm"] = { 16, 0, 56 }, ["Left Arm"] = { 18, 0, -66 }, ["Right Leg"] = { 10, 0, 11 }, ["Left Leg"] = { 12, 0, -13 } } },
		{ t = 0.78, pose = down, marker = "Down" },
		{ t = 1.6, pose = down },
	} })
	local WAIST = { ["Right Arm"] = { -1, -0.2, 0.35 }, ["Left Arm"] = { 1, -0.2, 0.35 } }
	make("Tackle", { partner = partner("Tackled"), frames = {
		{ t = 0, stand = 0, grip = 0.3, pose = dive, hands = WAIST },
		{ t = 0.1, grip = 1, pose = { Torso = { -66, 0, 0, 0, -0.45, -1 }, Head = { 30, 20 } } },
		{ t = 0.26, pose = { Torso = { -72, 0, 0, 0, -0.75, -2.1 }, Head = { 30, 20 }, ["Right Leg"] = { -20, 0, 9 }, ["Left Leg"] = { 0, 0, -9 } } },
		{ t = 0.42, marker = "Slam", grip = 1, pose = { Torso = { -84, 0, 0, 0, -1.35, -2.75 }, Head = { 36, 8 }, ["Right Arm"] = { 80, 10, 0 }, ["Left Arm"] = { 80, -10, 0 }, ["Right Leg"] = { -12, 0, 16 }, ["Left Leg"] = { -22, 0, -16 } } },
		{ t = 0.62, grip = 0.4, pose = { Torso = { -80, 0, 0, 0, -1.3, -2.7 }, Head = { 20, 0 }, ["Right Leg"] = { 6, 0, 18 }, ["Left Leg"] = { 4, 0, -18 } }, hands = { ["Right Arm"] = { -0.7, 0.3, -0.5 }, ["Left Arm"] = { 0.7, 0.3, -0.5 } } },
		-- Push off their chest and step back.
		{ t = 0.88, grip = 0.9, stand = 0.3, pose = { Torso = { -52, 0, 0, 0, -0.7, -1.9 }, Head = { 28, 0 }, ["Right Arm"] = { 60, 6, 0 }, ["Left Arm"] = { 60, -6, 0 }, ["Right Leg"] = { 30, 0, 14 }, ["Left Leg"] = { 40, 0, -14 } }, feet = { ["Right Leg"] = { 0.9, -0.2, 0 }, ["Left Leg"] = { -0.9, -0.9, 0 } } },
		{ t = 1.2, grip = 0, stand = 1, pose = { Torso = { -24, -8, 0, 0, -0.4, -0.7 }, Head = { 8, 6 }, ["Right Arm"] = { 34, 0, 12 }, ["Left Arm"] = { 44, 0, -12 } }, feet = { ["Right Leg"] = { 0.7, 0.6, 0.1 }, ["Left Leg"] = { -0.8, -0.8, 0 } } },
		{ t = 1.6, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- grab that catches nobody
	-- Takes over from Grab at its Catch marker.
	make("GrabMiss", { frames = {
		{ t = 0, stand = 1, grip = 0, pose = { Torso = { -20, 4, 0, 0, -0.3, -0.5 }, Head = { 14, -4 }, ["Right Arm"] = { 92, 8 }, ["Left Arm"] = { 92, -8 } }, feet = { ["Left Leg"] = { -0.8, -0.75, 0 }, ["Right Leg"] = { 0.7, 0.9, 0 } } },
		-- Arms close on thin air, front foot lunges further out.
		{ t = 0.12, pose = { Torso = { -26, 8, 0, 0, -0.42, -0.6 }, Head = { 18, -6 }, ["Right Arm"] = { 86, 50, 0, -0.1, 0, -0.1 }, ["Left Arm"] = { 74, -48, 0, 0.1, 0, 0 } }, feet = { ["Left Leg"] = { -0.95, -1.15, 0.12 }, ["Right Leg"] = { 0.85, 0.55, 0 } } },
		{ t = 0.26, pose = { Torso = { -28, 4, 0, 0, -0.5, -0.55 }, Head = { 10, 2 }, ["Right Arm"] = { 46, 40, 6 }, ["Left Arm"] = { 34, -36, -8 } }, feet = { ["Left Leg"] = { -1, -1.4, 0 }, ["Right Leg"] = { 0.95, 0.45, 0 } } },
		-- Arms out for balance.
		{ t = 0.42, pose = { Torso = { -18, -4, 0, 0, -0.42, -0.45 }, Head = { 6, 8 }, ["Right Arm"] = { 16, 0, 44 }, ["Left Arm"] = { 22, 0, -48 } } },
		{ t = 0.64, pose = { Torso = { -10, -12, 0, 0, -0.25, -0.3 }, Head = { 4, 12 }, ["Right Arm"] = { 36, 12, 14 }, ["Left Arm"] = { 46, -8, -16 } }, feet = { ["Left Leg"] = { -0.8, -0.95, 0.15 }, ["Right Leg"] = { 0.7, 0.7, 0 } } },
		{ t = 0.85, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- pinned down and punched
	-- Takes over from Tackle 0.62 seconds in, instead of getting up.
	local lying = {}
	for part, values in down do
		lying[part] = table.clone(values)
	end
	lying.Head = { -14, 0 }
	lying["Right Arm"], lying["Left Arm"] = { 96, 26, 0 }, { 104, -24, 0 }
	lying["Right Leg"], lying["Left Leg"] = { 6, 0, 8 }, { 0, 0, -10 }
	local function lie(head: any, right: any, left: any, jolt: number?): any
		return { Torso = { 90 - (jolt or 0), 0, 0, 0, -2.28 + (jolt or 0) * 0.015, 1.5 }, Head = head, ["Right Arm"] = right, ["Left Arm"] = left }
	end
	-- On their back, pushing up at whoever is on top.
	make("Pinned", { loop = true, frames = {
		{ t = 0, pose = lying },
		{ t = 0.35, pose = { Head = { -10, 16 }, ["Right Arm"] = { 108, 18, 0 }, ["Left Arm"] = { 92, -34, 0 }, ["Right Leg"] = { 24, 0, 8 }, ["Left Leg"] = { 2, 0, -10 } } },
		{ t = 0.75, pose = { Head = { -12, -18 }, ["Right Arm"] = { 88, 34, 0 }, ["Left Arm"] = { 112, -16, 0 }, ["Right Leg"] = { 2, 0, 8 }, ["Left Leg"] = { 26, 0, -10 } } },
		{ t = 1.1, pose = lying },
	} })
	for side, name in { [1] = "PinnedHitRight", [-1] = "PinnedHitLeft" } do -- named after the fist that lands
		make(name, { frames = {
			{ t = 0, pose = lying },
			{ t = 0.05, pose = lie({ -6, 46 * side, 10 * side }, { 70, 6, 22 }, { 76, -6, -24 }, -2) },
			{ t = 0.16, pose = lie({ -2, 38 * side, 6 * side }, { 60, 4, 34 }, { 66, -4, -36 }, 4) },
			{ t = 0.4, pose = lying },
		} })
	end
	make("PinnedFinish", { frames = {
		{ t = 0, pose = lying },
		{ t = 0.3, pose = lie({ -16, 0 }, { 128, 26, 0, -0.3, 0, -0.2 }, { 132, -26, 0, 0.3, 0, -0.2 }) }, -- covers up
		{ t = 0.44, pose = lie({ -18, 4 }, { 126, 26, 0, -0.3, 0, -0.2 }, { 130, -26, 0, 0.3, 0, -0.2 }) },
		{ t = 0.5, marker = "Slam", pose = { Torso = { 84, 0, 0, 0, -2.4, 1.5 }, Head = { -18, 10 }, ["Right Arm"] = { 40, 0, 76 }, ["Left Arm"] = { 36, 0, -82 }, ["Right Leg"] = { 46, 0, 12 }, ["Left Leg"] = { 38, 0, -14 } } },
		{ t = 0.64, pose = { Torso = { 90, 0, 0, 0, -2.2, 1.5 }, Head = { 4, 20 }, ["Right Arm"] = { 20, 0, 58 }, ["Left Arm"] = { 18, 0, -70 }, ["Right Leg"] = { 14, 0, 11 }, ["Left Leg"] = { 18, 0, -13 } } },
		{ t = 0.9, pose = down, marker = "Down" },
		{ t = 1.2, pose = down },
	} })

	local PIN = { ["Right Arm"] = { -0.45, 0.5, -0.6 }, ["Left Arm"] = { 0.45, 0.5, -0.6 } }
	local onTop = { ["Right Leg"] = { -62, 0, 14, 0.6, 0.25, 0 }, ["Left Leg"] = { -62, 0, -14, -0.6, 0.25, 0 } }
	-- Astride them, left hand on the collar, right fist ready.
	local astride = {
		Torso = { -18, -14, 0, 0, -0.72, -3.0 }, Head = { -8, 12 },
		["Right Arm"] = { 104, -8, 0, 0, 0.1, 0.35 }, ["Left Arm"] = { 80, -6 },
		["Right Leg"] = onTop["Right Leg"], ["Left Leg"] = onTop["Left Leg"],
	}
	local KNEES = { ["Right Leg"] = { 1.3, -1.3, 0 }, ["Left Leg"] = { -1.3, -1.3, 0 } }
	local ONE_HAND = { ["Right Arm"] = 0, ["Left Arm"] = 1 }
	make("Pin", { partner = partner("Pinned"), frames = {
		{ t = 0, stand = 0, feet = KNEES, grip = 0.4, hands = { ["Right Arm"] = { -0.7, 0.3, -0.5 }, ["Left Arm"] = { 0.7, 0.3, -0.5 } }, pose = {
			Torso = { -80, 0, 0, 0, -1.3, -2.7 }, Head = { 20, 0 }, ["Right Arm"] = { 80, 10, 0 }, ["Left Arm"] = { 80, -10, 0 }, ["Right Leg"] = { 6, 0, 18 }, ["Left Leg"] = { 4, 0, -18 } } },
		{ t = 0.16, stand = 0.7, grip = 1, hands = PIN, pose = { Torso = { -50, 0, 0, 0, -0.85, -2.75 }, Head = { 16, 0 }, ["Right Leg"] = { -34, 0, 16, 0.4, 0.1, 0 }, ["Left Leg"] = { -34, 0, -16, -0.4, 0.1, 0 } } },
		{ t = 0.36, stand = 1, grip = ONE_HAND, pose = astride },
	} })
	make("PinHold", { loop = true, partner = partner("Pinned"), frames = {
		{ t = 0, stand = 1, feet = KNEES, grip = ONE_HAND, hands = PIN, pose = astride },
		{ t = 0.55, pose = { Torso = { -21, -12, 1, 0, -0.68, -3.0 }, Head = { -6, 10 }, ["Right Arm"] = { 110, -10, 0, 0, 0.1, 0.3 } } },
		{ t = 1.1, pose = astride },
	} })
	make("PinPunchRight", { partner = partner("PinnedHitRight"), frames = {
		{ t = 0, stand = 1, feet = KNEES, grip = ONE_HAND, hands = PIN, pose = astride },
		{ t = 0.1, pose = { Torso = { -6, -34, 0, 0, -0.62, -2.95 }, Head = { -16, 28 }, ["Right Arm"] = { 150, -30, 0, 0, 0.1, 0.4 } } },
		{ t = 0.18, marker = "Hit", grip = 1, hands = { ["Right Arm"] = { -0.1, 1.5, -0.95 } }, pose = { Torso = { -48, 24, 0, 0, -0.75, -3.35 }, Head = { 18, -18 }, ["Right Arm"] = { 96, 4 } } },
		{ t = 0.25, pose = { Torso = { -50, 26, 0, 0, -0.78, -3.38 }, Head = { 18, -20 } } },
		{ t = 0.46, grip = ONE_HAND, hands = PIN, pose = astride },
	} })
	make("PinPunchLeft", { partner = partner("PinnedHitLeft"), frames = {
		{ t = 0, stand = 1, feet = KNEES, grip = ONE_HAND, hands = PIN, pose = astride },
		-- Swaps hands: the right one takes the collar.
		{ t = 0.11, grip = { ["Right Arm"] = 1, ["Left Arm"] = 0 }, pose = { Torso = { -8, 30, 0, 0, -0.62, -2.95 }, Head = { -14, -24 }, ["Right Arm"] = { 84, 8 }, ["Left Arm"] = { 148, 30, 0, 0, 0.1, 0.4 } } },
		{ t = 0.19, marker = "Hit", grip = 1, hands = { ["Left Arm"] = { 0.1, 1.5, -0.95 } }, pose = { Torso = { -48, -24, 0, 0, -0.75, -3.35 }, Head = { 18, 18 }, ["Left Arm"] = { 96, -4 } } },
		{ t = 0.26, pose = { Torso = { -50, -26, 0, 0, -0.78, -3.38 }, Head = { 18, 20 } } },
		{ t = 0.48, grip = ONE_HAND, hands = PIN, pose = astride },
	} })
	-- Both fists together, then off them and back on guard.
	make("PinFinish", { partner = partner("PinnedFinish"), frames = {
		{ t = 0, stand = 1, feet = KNEES, grip = ONE_HAND, hands = PIN, pose = astride },
		{ t = 0.28, grip = 0, pose = { Torso = { 14, 0, 0, 0, -0.45, -2.75 }, Head = { -22, 0 }, ["Right Arm"] = { 176, 22, 0, -0.35, 0.1, 0 }, ["Left Arm"] = { 176, -22, 0, 0.35, 0.1, 0 } } },
		{ t = 0.4, pose = { Torso = { 18, 0, 0, 0, -0.42, -2.7 }, Head = { -26, 0 }, ["Right Arm"] = { 188, 22, 0, -0.35, 0.1, 0 }, ["Left Arm"] = { 188, -22, 0, 0.35, 0.1, 0 } } },
		{ t = 0.5, marker = "Slam", grip = 1, hands = { ["Right Arm"] = { -0.35, 0.75, -0.6 }, ["Left Arm"] = { 0.35, 0.75, -0.6 } }, pose = { Torso = { -56, 0, 0, 0, -0.8, -3.1 }, Head = { 24, 0 }, ["Right Arm"] = { 92, 12, 0 }, ["Left Arm"] = { 92, -12, 0 } } },
		{ t = 0.72, pose = { Torso = { -54, 0, 0, 0, -0.78, -3.05 }, Head = { 20, 0 } } },
		{ t = 1.02, grip = 0.9, stand = 1, pose = { Torso = { -52, 0, 0, 0, -0.7, -1.9 }, Head = { 28, 0 }, ["Right Arm"] = { 60, 6, 0 }, ["Left Arm"] = { 60, -6, 0 }, ["Right Leg"] = { 30, 0, 14 }, ["Left Leg"] = { 40, 0, -14 } }, feet = { ["Right Leg"] = { 1.2, -0.3, 0.2 }, ["Left Leg"] = { -1.2, -1.1, 0 } } },
		{ t = 1.34, grip = 0, stand = 1, pose = { Torso = { -24, -8, 0, 0, -0.4, -0.7 }, Head = { 8, 6 }, ["Right Arm"] = { 34, 0, 12 }, ["Left Arm"] = { 44, 0, -12 } }, feet = { ["Right Leg"] = { 0.7, 0.6, 0.1 }, ["Left Leg"] = { -0.8, -0.8, 0 } } },
		{ t = 1.7, pose = guard, feet = feet },
	} })

	---------------------------------------------------------------- fighting back from the floor
	for side, word in { [1] = "Right", [-1] = "Left" } do
		local fist, other = word .. " Arm", (if side == 1 then "Left" else "Right") .. " Arm"
		-- The one on top takes it on the chin and rocks back.
		make("PinRocked" .. word, { partner = partner("Pinned"), frames = {
			{ t = 0, stand = 1, feet = KNEES, grip = ONE_HAND, hands = PIN, pose = astride },
			{ t = 0.06, grip = 0, pose = { Torso = { 8, -14 + 20 * side, 4 * side, 0, -0.62, -2.8 }, Head = { 24, 30 * side, 8 * side }, ["Right Arm"] = { 60, 0, 26 }, ["Left Arm"] = { 52, 0, -30 } } },
			{ t = 0.18, pose = { Torso = { 12, -14 + 24 * side, 5 * side, 0, -0.62, -2.75 }, Head = { 16, 24 * side, 6 * side }, ["Right Arm"] = { 44, 0, 34 }, ["Left Arm"] = { 40, 0, -38 } } },
			{ t = 0.42, grip = ONE_HAND, pose = astride },
		} })
		-- Curls up off the floor and swings.
		make("PinnedPunch" .. word, { partner = partner("PinHold"), frames = {
			{ t = 0, stand = 0, grip = 0, pose = lying, hands = { [fist] = { 0, 0.95, -0.55 }, [other] = { 0, 0, 0 } } },
			{ t = 0.08, pose = { Torso = { 84, -8 * side, 0, 0, -2.2, 1.46 }, Head = { -18, 0 }, [fist] = { 40, 0, 50 * side }, [other] = { 100, 20 * side, 0 } } },
			{ t = 0.16, marker = "Hit", grip = { [fist] = 0.9, [other] = 0 }, pose = { Torso = { 56, 20 * side, 0, 0, -1.72, 1.3 }, Head = { -20, -12 * side }, [fist] = { 110, 10 * side, 0 }, [other] = { 60, 0, -30 * side }, ["Right Leg"] = { 4, 0, 8 }, ["Left Leg"] = { 4, 0, -10 } } },
			{ t = 0.23, pose = { Torso = { 58, 22 * side, 0, 0, -1.75, 1.31 } } },
			{ t = 0.44, grip = 0, pose = lying },
		} })
	end
	-- Knees up, both hands on the chest, and throws them off.
	make("PinnedEscape", { partner = function(t) return ACROSS * (if parts.PinThrown then parts.PinThrown(t).Torso else parts.PinHold(0).Torso) end, frames = {
		{ t = 0, stand = 0, grip = 0, pose = lying, hands = { ["Right Arm"] = { -0.5, 0.2, -0.55 }, ["Left Arm"] = { 0.5, 0.2, -0.55 } } },
		{ t = 0.12, pose = { Torso = { 92, 0, 0, 0, -2.4, 1.5 }, Head = { -18, 0 }, ["Right Arm"] = { 78, 16, 0, 0, -0.1, 0.3 }, ["Left Arm"] = { 78, -16, 0, 0, -0.1, 0.3 }, ["Right Leg"] = { 34, 0, 6 }, ["Left Leg"] = { 30, 0, -6 } } },
		{ t = 0.24, marker = "Throw", pose = { Torso = { 74, 0, 0, 0, -2.0, 1.4 }, Head = { -22, 0 }, ["Right Arm"] = { 96, 4, 0, 0, 0, -0.2 }, ["Left Arm"] = { 96, -4, 0, 0, 0, -0.2 }, ["Right Leg"] = { 74, 0, 7 }, ["Left Leg"] = { 68, 0, -7 } } },
		{ t = 0.38, pose = { Torso = { 72, 0, 0, 0, -1.98, 1.4 }, Head = { -20, 0 }, ["Right Arm"] = { 92, 0, 10 }, ["Left Arm"] = { 90, 0, -10 }, ["Right Leg"] = { 60, 0, 8 }, ["Left Leg"] = { 54, 0, -8 } } },
		{ t = 0.66, marker = "Down", pose = down },
		{ t = 0.9, pose = down },
	} })
	make("PinThrown", { frames = {
		{ t = 0, stand = 0, grip = 0, pose = astride },
		{ t = 0.14, pose = { Torso = { -12, -4, 0, 0, -0.45, -2.9 }, Head = { -4, 4 }, ["Right Arm"] = { 80, 0, 14 }, ["Left Arm"] = { 80, 0, -14 }, ["Right Leg"] = { -50, 0, 14, 0.5, 0.2, 0 }, ["Left Leg"] = { -50, 0, -14, -0.5, 0.2, 0 } } },
		-- Up and over backwards.
		{ t = 0.3, pose = { Torso = { 30, 0, 0, 0, 0.5, -1.2 }, Head = { -24, 0 }, ["Right Arm"] = { 96, -20, 10 }, ["Left Arm"] = { 90, 20, -10 }, ["Right Leg"] = { 30, 0, 10 }, ["Left Leg"] = { 18, 0, -10 } } },
		{ t = 0.46, pose = { Torso = { 68, 0, 0, 0, -0.7, 0.7 }, Head = { -28, 0 }, ["Right Arm"] = { 110, -24, 12 }, ["Left Arm"] = { 104, 24, -12 }, ["Right Leg"] = { 48, 0, 10 }, ["Left Leg"] = { 34, 0, -12 } } },
		{ t = 0.58, marker = "Slam", pose = { Torso = { 90, 0, 0, 0, -2.4, 1.5 }, Head = { -10, 0 }, ["Right Arm"] = { 36, 0, 70 }, ["Left Arm"] = { 30, 0, -76 }, ["Right Leg"] = { 40, 0, 11 }, ["Left Leg"] = { 28, 0, -13 } } },
		{ t = 0.72, pose = { Torso = { 87, 0, 0, 0, -2.2, 1.5 }, Head = { 2, 6 }, ["Right Arm"] = { 18, 0, 56 }, ["Left Arm"] = { 18, 0, -66 }, ["Right Leg"] = { 14, 0, 11 }, ["Left Leg"] = { 20, 0, -13 } } },
		{ t = 0.94, marker = "Down", pose = down },
		{ t = 1.2, pose = down },
	} })

	---------------------------------------------------------------- tackled from behind
	-- The root faces the attacker, as in every pair, so the body starts turned
	-- around. Flat on the floor { -90, 180, 0 } and { -90, 90, 90 } are the same
	-- thing, and from there pitch alone rolls them over onto their back.
	local PRONE_ARMS = { ["Right Arm"] = { 150, 0, 24 }, ["Left Arm"] = { 138, 0, -30 } }
	local function prone(yaw: number, roll: number): any
		return { Torso = { -90, yaw, roll, 0, -2.5, 1.5 }, Head = { 24, 14 }, ["Right Arm"] = PRONE_ARMS["Right Arm"], ["Left Arm"] = PRONE_ARMS["Left Arm"], ["Right Leg"] = { -4, 0, 9 }, ["Left Leg"] = { -8, 0, -11 } }
	end
	local function side(pitch: number): any
		return { Torso = { pitch, 90, 90, 0, -2.2, 1.5 }, Head = { 4, 4 }, ["Right Arm"] = { 50, 0, 12 }, ["Left Arm"] = { 64, 0, -16 }, ["Right Leg"] = { 16, 0, 5 }, ["Left Leg"] = { 4, 0, -6 } }
	end
	make("TackledBack", { frames = {
		{ t = 0, stand = 0, pose = { Torso = { -4, 180, 0, 0, 0, 0 }, Head = { 6, 0 }, ["Right Arm"] = { 16, 0, 10 }, ["Left Arm"] = { -10, 0, -10 }, ["Right Leg"] = { -8, 0, 3 }, ["Left Leg"] = { 10, 0, -3 } } },
		-- Hips driven forward, head and arms whip back.
		{ t = 0.1, pose = { Torso = { 14, 180, 0, 0, -0.1, 0.6 }, Head = { 30, 0 }, ["Right Arm"] = { -34, 0, 34 }, ["Left Arm"] = { -28, 0, -38 }, ["Right Leg"] = { -30, 0, 5 }, ["Left Leg"] = { -18, 0, -5 } } },
		{ t = 0.26, pose = { Torso = { -44, 180, 0, 0, -0.7, 1.2 }, Head = { 34, 0 }, ["Right Arm"] = { 96, 0, 20 }, ["Left Arm"] = { 84, 0, -24 }, ["Right Leg"] = { -34, 0, 8 }, ["Left Leg"] = { -44, 0, -8 } } },
		{ t = 0.42, marker = "Slam", pose = prone(180, 0) },
		{ t = 0.6, pose = prone(90, 90) },
		{ t = 1.1, pose = prone(90, 90) },
		{ t = 1.34, pose = side(0) },
		{ t = 1.52, pose = side(90) },
		{ t = 1.72, pose = down, marker = "Down" },
		{ t = 1.95, pose = down },
	} })
	-- Flipped over by whoever is on top.
	make("PinnedTurn", { frames = {
		{ t = 0, stand = 0, pose = prone(90, 90) },
		{ t = 0.15, pose = side(0) },
		{ t = 0.27, pose = side(90) },
		{ t = 0.4, pose = lying },
	} })

	return { sequences = made, parts = parts, across = ACROSS, gap = GAP }
end
