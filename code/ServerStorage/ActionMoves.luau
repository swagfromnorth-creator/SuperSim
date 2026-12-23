--!strict
-- Studio tool: poses for the walk-up actions (doors, fridge, gym, boxes) and
-- the extra stun reactions. The game never runs this. MoveBuilder turns it
-- into animations.

return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local made: any = {}

	-- Standing up straight, arms down.
	local N: any = { Torso = { 0, 0, 0, 0, 0, 0 }, Head = { 0 }, ["Right Arm"] = { 0 }, ["Left Arm"] = { 0 }, ["Right Leg"] = { 0 }, ["Left Leg"] = { 0 } }
	local FEET: any = { ["Right Leg"] = { 0.5, 0, 0 }, ["Left Leg"] = { -0.5, 0, 0 } }
	local function with(base: any, changes: any): any
		local pose = table.clone(base)
		for part, value in changes do
			pose[part] = value
		end
		return pose
	end
	local function feet(right: { number }?, left: { number }?): any
		return { ["Right Leg"] = right or FEET["Right Leg"], ["Left Leg"] = left or FEET["Left Leg"] }
	end

	---------------------------------------------------------------- doors
	-- Reach out, push it open with the right hand, settle.
	made.DoorPush = B.act("DoorPush", { frames = {
		{ t = 0, pose = N, stand = 1, feet = FEET },
		{ t = 0.25, pose = with(N, { Torso = { -6, 8, 0, 0, 0, -0.1 }, Head = { -4 }, ["Right Arm"] = { 78, 0, -8 }, ["Left Arm"] = { 8 } }),
			feet = feet({ 0.5, -0.45, 0 }) },
		{ t = 0.42, marker = "Push", pose = with(N, { Torso = { -10, 10, 0, 0, -0.05, -0.3 }, Head = { -6 }, ["Right Arm"] = { 88, 0, -6, 0, 0, -0.15 }, ["Left Arm"] = { 14 } }) },
		{ t = 0.62, pose = with(N, { Torso = { -4, 4, 0, 0, 0, -0.15 }, ["Right Arm"] = { 60 }, ["Left Arm"] = { 6 } }) },
		{ t = 0.9, pose = N, feet = FEET },
	} }, rig)

	-- Both arms shove forward while running into a door. Arms only: the legs keep running.
	made.DoorShove = B.build("DoorShove", { frames = {
		{ t = 0, name = "Frame0", free = true, pose = { Torso = {}, ["Right Arm"] = { 15 }, ["Left Arm"] = { 15 } } },
		{ t = 0.1, name = "Frame1", free = true, pose = { Torso = {}, ["Right Arm"] = { 92, 0, -12 }, ["Left Arm"] = { 92, 0, 12 } } },
		{ t = 0.22, name = "Frame2", free = true, pose = { Torso = {}, ["Right Arm"] = { 84, 0, -8 }, ["Left Arm"] = { 84, 0, 8 } } },
		{ t = 0.45, name = "Frame3", free = true, pose = { Torso = {}, ["Right Arm"] = { 15 }, ["Left Arm"] = { 15 } } },
	} }, rig)
	for _, item in made.DoorShove:GetDescendants() do
		if item:IsA("Pose") and not string.find(item.Name, "Arm") then
			item.Weight = 0
		end
	end

	---------------------------------------------------------------- fridge
	-- Open the door, lean in, grab a snack, shut it, take two bites.
	local holding = { 40, 0, 18 } -- left hand at the belly with the snack
	made.FridgeSnack = B.act("FridgeSnack", { frames = {
		{ t = 0, pose = N, stand = 1, feet = FEET },
		{ t = 0.35, marker = "Open", pose = with(N, { Torso = { -4, 10, 0 }, ["Right Arm"] = { 76, 0, -10 } }) },
		{ t = 0.62, pose = with(N, { Torso = { -2, 22, 0 }, ["Right Arm"] = { 55, 0, 38 } }) },
		{ t = 0.9, pose = with(N, { Torso = { -18, 12, 0, 0, -0.1, -0.15 }, Head = { 6 }, ["Right Arm"] = { 35, 0, 25 }, ["Left Arm"] = { 92, 0, 8 } }) },
		{ t = 1.15, marker = "Grab", pose = with(N, { Torso = { -20, 10, 0, 0, -0.12, -0.18 }, Head = { 4 }, ["Right Arm"] = { 35, 0, 25 }, ["Left Arm"] = { 84, 0, 6 } }) },
		{ t = 1.45, pose = with(N, { Torso = { -4, 14, 0 }, ["Right Arm"] = { 72, 0, -18 }, ["Left Arm"] = holding }) },
		{ t = 1.6, marker = "Close", pose = with(N, { Torso = { -2, 6, 0 }, ["Right Arm"] = { 62, 0, -12 }, ["Left Arm"] = holding }) },
		{ t = 1.9, pose = with(N, { ["Right Arm"] = { 4 }, ["Left Arm"] = holding }) },
		{ t = 2.2, marker = "Bite", pose = with(N, { Head = { -6 }, ["Right Arm"] = { 4 }, ["Left Arm"] = { 138, 0, 28 } }) },
		{ t = 2.42, pose = with(N, { Head = { -2 }, ["Right Arm"] = { 4 }, ["Left Arm"] = { 104, 0, 22 } }) },
		{ t = 2.62, pose = with(N, { Head = { -6 }, ["Right Arm"] = { 4 }, ["Left Arm"] = { 138, 0, 28 } }) },
		{ t = 3.0, pose = N },
	} }, rig)

	---------------------------------------------------------------- gym
	-- Squat down, grip the bar, stand up with it at the thighs (LiftHold's pose).
	local liftFeet = { ["Right Leg"] = { 0.7, 0.05, 0 }, ["Left Leg"] = { -0.7, 0.05, 0 } }
	made.LiftGrip = B.act("LiftGrip", { frames = {
		{ t = 0, pose = N, stand = 1, feet = FEET },
		{ t = 0.2, pose = with(N, { Torso = { -24, 0, 0, 0, -0.35, 0.3 }, Head = { 14 }, ["Right Arm"] = { 30 }, ["Left Arm"] = { 30 } }), feet = liftFeet },
		{ t = 0.4, marker = "Grip", pose = with(N, { Torso = { -40, 0, 0, 0, -0.75, 0.55 }, Head = { 26 }, ["Right Arm"] = { 46 }, ["Left Arm"] = { 46 } }) },
		{ t = 0.85, pose = with(N, { Torso = { -3, 0, 0, 0, 0, 0 }, Head = { 2 }, ["Right Arm"] = { 24 }, ["Left Arm"] = { 24 } }) },
	} }, rig)

	-- Step up onto the treadmill belt.
	made.StepUp = B.act("StepUp", { frames = {
		{ t = 0, pose = N, stand = 1, feet = FEET },
		{ t = 0.18, pose = with(N, { Torso = { -6 }, ["Right Arm"] = { -18 }, ["Left Arm"] = { 22 } }), feet = feet({ 0.5, -0.5, 0.9 }) },
		{ t = 0.36, pose = with(N, { Torso = { -3 }, ["Right Arm"] = { 12 }, ["Left Arm"] = { -10 } }), feet = feet({ 0.5, -0.2, 0 }, { -0.5, 0.1, 0.5 }) },
		{ t = 0.55, pose = N, feet = FEET },
	} }, rig)

	---------------------------------------------------------------- boxes
	local carry = with(N, { ["Right Arm"] = { 72, 0, -6, 0, -0.1, 0 }, ["Left Arm"] = { 72, 0, 6, 0, -0.1, 0 } })
	made.PickUp = B.act("PickUp", { frames = {
		{ t = 0, pose = N, stand = 1, feet = FEET },
		{ t = 0.42, marker = "Grab", pose = with(N, { Torso = { -35, 0, 0, 0, -0.9, 0.5 }, Head = { 22 }, ["Right Arm"] = { 70, 0, -12 }, ["Left Arm"] = { 70, 0, 12 } }),
			feet = feet({ 0.65, 0.05, 0 }, { -0.65, 0.05, 0 }) },
		{ t = 1.0, pose = carry, feet = FEET },
	} }, rig)
	made.PutAway = B.act("PutAway", { frames = {
		{ t = 0, pose = carry, stand = 1, feet = FEET },
		{ t = 0.4, marker = "Place", pose = with(N, { Torso = { -12, 0, 0, 0, 0, -0.2 }, ["Right Arm"] = { 95, 0, -6 }, ["Left Arm"] = { 95, 0, 6 } }), feet = feet({ 0.5, -0.35, 0 }) },
		{ t = 0.9, pose = N, feet = FEET },
	} }, rig)

	---------------------------------------------------------------- stuns
	-- All start and end in the fight stance, like HitFront and HitBack.
	local G = B.Guard
	local GF = B.Feet
	local function guard(changes: any): any
		return with(G, changes)
	end
	local function step(leg: string, dz: number): any
		local spots = table.clone(GF)
		local at = GF[leg]
		spots[leg] = { at[1], at[2] + dz, 0 }
		return spots
	end

	-- Head snapped to the side, like a hook to the jaw.
	made.HitFrontJaw = B.act("HitFrontJaw", { frames = {
		{ t = 0, pose = G, stand = 1, feet = GF },
		{ t = 0.06, pose = guard({ Torso = { -2, -46, -6, 0, -0.1, 0 }, Head = { -4, -38, -15 }, ["Right Arm"] = { 38, 22, 28 }, ["Left Arm"] = { 60, -12, -16 } }) },
		{ t = 0.24, pose = guard({ Torso = { -3, -38, -4, 0, -0.1, 0 }, Head = { 0, -24, -8 }, ["Right Arm"] = { 46, 22, 18 }, ["Left Arm"] = { 66, -12, -10 } }) },
		{ t = 0.6, pose = G },
	} }, rig)

	-- Doubled over, arms around the stomach.
	made.HitFrontGut = B.act("HitFrontGut", { frames = {
		{ t = 0, pose = G, stand = 1, feet = GF },
		{ t = 0.07, pose = guard({ Torso = { -38, -10, 0, 0, -0.35, -0.1 }, Head = { 20, 6 }, ["Right Arm"] = { 55, 0, -28 }, ["Left Arm"] = { 55, 0, 28 } }) },
		{ t = 0.38, pose = guard({ Torso = { -30, -12, 0, 0, -0.3, -0.05 }, Head = { 14, 8 }, ["Right Arm"] = { 52, 0, -24 }, ["Left Arm"] = { 52, 0, 24 } }) },
		{ t = 0.75, pose = G },
	} }, rig)

	-- Rocked back a step, arms thrown out.
	made.HitFrontReel = B.act("HitFrontReel", { frames = {
		{ t = 0, pose = G, stand = 1, feet = GF },
		{ t = 0.07, pose = guard({ Torso = { 18, -18, 0, 0, -0.05, 0.35 }, Head = { 22, 10 }, ["Right Arm"] = { 35, 0, 38 }, ["Left Arm"] = { 50, 0, -38 } }) },
		{ t = 0.25, feet = step("Right Leg", 0.6) },
		{ t = 0.32, pose = guard({ Torso = { 10, -18, 0, 0, -0.1, 0.45 }, Head = { 10, 10 }, ["Right Arm"] = { 40, 0, 26 }, ["Left Arm"] = { 55, 0, -26 } }) },
		{ t = 0.8, pose = G, feet = GF },
	} }, rig)

	-- Hit from behind: lurch forward, head whips back.
	made.HitBackLurch = B.act("HitBackLurch", { frames = {
		{ t = 0, pose = G, stand = 1, feet = GF },
		{ t = 0.07, pose = guard({ Torso = { -22, -18, 0, 0, -0.1, -0.35 }, Head = { 26, 16 }, ["Right Arm"] = { -20, 0, 22 }, ["Left Arm"] = { -10, 0, -22 } }) },
		{ t = 0.26, pose = guard({ Torso = { -14, -18, 0, 0, -0.08, -0.25 }, Head = { 6, 16 }, ["Right Arm"] = { 20, 0, 12 }, ["Left Arm"] = { 30, 0, -12 } }) },
		{ t = 0.6, pose = G },
	} }, rig)

	-- Hit from behind: stumble forward a step, arms out for balance.
	made.HitBackStumble = B.act("HitBackStumble", { frames = {
		{ t = 0, pose = G, stand = 1, feet = GF },
		{ t = 0.08, pose = guard({ Torso = { -18, -18, 10, 0, -0.1, -0.4 }, Head = { 10, 16 }, ["Right Arm"] = { 30, 0, 45 }, ["Left Arm"] = { 30, 0, -45 } }) },
		{ t = 0.3, feet = step("Right Leg", -0.8) },
		{ t = 0.4, pose = guard({ Torso = { -8, -18, 5, 0, -0.1, -0.3 }, Head = { 4, 16 }, ["Right Arm"] = { 40, 0, 25 }, ["Left Arm"] = { 40, 0, -25 } }) },
		{ t = 0.75, pose = G, feet = GF },
	} }, rig)

	return made
end
