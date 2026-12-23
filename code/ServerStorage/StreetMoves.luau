--!strict
-- Studio tool: the street fight (the fighting before the player's senses wake up).
-- The game never runs this. Same units as FlowMoves.
--   StreetJab / StreetHitJab      lead left, quick             / head pops back, half a step
--   StreetCross / StreetHitCross  rear right, hips behind it   / turned and knocked back a step
--   StreetHook / StreetHitHook    lead left hook, all weight   / whipped round, staggers back
--   BodyShot, HookLeft, HookRight, Overhand, Uppercut, Elbow, FrontKick, Knee,
--   Stomp (on someone on the floor), LowKick, PushKick, Sweep, Haymaker, Headbutt: load, hips, hit, then the
--   weight carries on past (these replace the FightMoves ones)
-- Which way and how hard they were knocked (Combat.Reactions picks):
--   Stumble / Reel + Left, Right, Fore   steps that way, arms out for balance
--   StreetHitHookR    the hook's reaction, whipped round the other way
--   StreetHitGut      folds over the fist and backs off a step
--   HitWall           back slams into a wall, slides forward off it
-- Pairs stand D apart, face to face. A reaction starts when the punch's "Hit" lands.
-- PUSH is how far, and for how long, the server shoves them (Combat.Moves "push"):
-- the feet in the reactions step to match it, so they don't slide.
--
-- upper(sequence) makes the "<name>Move" version of any clip: no legs, calmer
-- hips, the arms still pointing where they did. It plays over the walk.

local Street = {}
Street.D = 3.1
Street.PUSH = { StreetHitJab = { 0.4, 0.18 }, StreetHitCross = { 1.0, 0.3 }, StreetHitHook = { 2.2, 0.5 },
	StreetHitHookR = { 2.2, 0.5 }, StreetHitGut = { 1.0, 0.3 }, HitWall = { 0.7, 0.14 },
	StumbleLeft = { 1.0, 0.3 }, StumbleRight = { 1.0, 0.3 }, StumbleFore = { 1.0, 0.3 },
	ReelLeft = { 2.2, 0.5 }, ReelRight = { 2.2, 0.5 }, ReelFore = { 2.2, 0.5 } }
Street.UPPER = { "StreetJab", "StreetCross", "StreetHook", "StreetHitJab", "StreetHitCross", "StreetHitHook",
	"StreetHitHookR", "StreetHitGut", "HitWall", "StumbleLeft", "StumbleRight", "StumbleFore", "ReelLeft", "ReelRight", "ReelFore",
	"Jab", "Cross", "BodyShot", "HookLeft", "HookRight", "Uppercut", "Overhand", "Elbow",
	"HitFront", "HitFrontJaw", "HitFrontGut", "HitFrontReel", "HitBack", "HitBackLurch", "HitBackStumble",
	"FightStance", "Block", "BlockHit", "Dazed" }

local function turnsOf(rig: Model): any
	local turns = {}
	for _, joint in rig:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part1 then
			turns[joint.Part1.Name] = joint.C0.Rotation
		end
	end
	return turns
end

function Street.upper(sequence: KeyframeSequence, rig: Model): KeyframeSequence
	local turns = turnsOf(rig)
	local out = sequence:Clone()
	out.Name = sequence.Name .. "Move"
	out:SetAttribute("AssetId", nil)
	out:SetAttribute("UploadIsOld", nil)
	for _, keyframe in out:GetKeyframes() do
		local torso: any = nil
		for _, p in (keyframe :: any):GetDescendants() do
			if p:IsA("Pose") and p.Name == "Torso" then
				torso = p
			end
		end
		if not torso then
			continue
		end
		local t = turns.Torso
		local old = t * torso.CFrame * t:Inverse()
		local pitch, yaw, roll = old:ToEulerAnglesYXZ()
		local new = CFrame.new(old.X * 0.35, 0, old.Z * 0.35) * CFrame.fromEulerAnglesYXZ(pitch * 0.3, yaw * 0.55, roll * 0.25)
		torso.CFrame = t:Inverse() * new * t
		local fix = new.Rotation:Inverse() * old.Rotation
		for _, p in torso:GetSubPoses() do
			if string.find(p.Name, "Leg") then
				p:Destroy()
			elseif turns[p.Name] then
				local u = turns[p.Name]
				local limb = u * p.CFrame * u:Inverse()
				limb = CFrame.new(limb.Position) * fix * limb.Rotation
				p.CFrame = u:Inverse() * limb * u
			end
		end
	end
	return out
end

function Street.make(B: any, rig: Model): (any, any)
	local D = Street.D
	local guard, feet = B.Guard, B.Feet
	local made: any, parts: any = {}, {}
	local function make(name: string, info: any)
		made[name], parts[name] = B.act(name, info, rig)
	end
	local standing = CFrame.new(0, 0, -D) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, -0.08, 0) * CFrame.Angles(math.rad(-4), math.rad(-18), 0)
	local function still() return standing end
	local function P(torso, head, right, left): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left }
	end
	local function F(rx, rz, rl, lx, lz, ll): any
		return { ["Right Leg"] = { rx, rz, rl }, ["Left Leg"] = { lx, lz, ll } }
	end
	local function H(right, left): any
		return { ["Right Arm"] = right or { 0, 0, 0 }, ["Left Arm"] = left or { 0, 0, 0 } }
	end
	local R, L = { ["Right Arm"] = 1, ["Left Arm"] = 0 }, { ["Right Arm"] = 0, ["Left Arm"] = 1 }
	local rx, rz, lx, lz = feet["Right Leg"][1], feet["Right Leg"][2], feet["Left Leg"][1], feet["Left Leg"][2]

	-- Snaps out from the shoulder, right hand stays on the cheek.
	make("StreetJab", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H(nil, { 0.08, 1.42, -0.55 }) },
		{ t = 0.08, pose = P({ -4, -6, 0, 0, -0.2, 0.12 }, { 3, 7 }, { 72, 26, 0 }, { 74, -6, 0, 0.1, 0, 0.25 }) },
		{ t = 0.16, marker = "Hit", grip = L, pose = P({ -11, -38, 2, 0, -0.26, -0.45 }, { 9, 34 }, { 82, 32, 0, 0, 0, 0.1 }, { 95, 34, 0 }), feet = F(rx, rz, 0, lx, lz - 0.55, 0.02) },
		{ t = 0.21, grip = 0.35, pose = P({ -12, -42, 2, 0, -0.28, -0.5 }, { 10, 37 }, { 82, 32, 0, 0, 0, 0.1 }, { 92, 30, 0 }), feet = F(rx, rz, 0, lx, lz - 0.6, 0) },
		{ t = 0.32, grip = 0, pose = P({ -8, -26, 0, 0, -0.2, -0.28 }, { 5, 23 }, { 74, 26, 0 }, { 84, 2, 0, 0, 0, 0.12 }) },
		{ t = 0.5, pose = guard, feet = feet },
	} })
	-- Back heel turns, hips then shoulder then fist.
	make("StreetCross", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H({ -0.05, 1.4, -0.55 }) },
		{ t = 0.14, pose = P({ -6, -48, -2, 0.08, -0.34, 0.2 }, { 4, 38 }, { 66, 30, 0, 0.05, 0, 0.35 }, { 86, 8, 0 }), feet = F(rx, rz, 0, lx, lz - 0.15, 0.12) },
		{ t = 0.21, pose = P({ -10, 2, 0, 0, -0.34, -0.2 }, { 7, -2 }, { 82, 6, 0, 0, 0, 0.1 }, { 80, -10, 0 }), feet = F(rx, rz - 0.1, 0.05, lx, lz - 0.55, 0) },
		{ t = 0.26, marker = "Hit", grip = R, pose = P({ -15, 38, 2, 0, -0.38, -0.62 }, { 11, -33 }, { 96, -30, 0 }, { 72, -28, 0, 0, 0, 0.2 }), feet = F(rx - 0.05, rz - 0.3, 0.12, lx, lz - 0.6, 0) },
		{ t = 0.34, grip = 0.3, pose = P({ -18, 50, 3, 0, -0.42, -0.72 }, { 13, -43 }, { 90, -22, 0 }, { 68, -30, 0, 0, 0, 0.2 }) },
		{ t = 0.52, grip = 0, pose = P({ -10, 18, 0, 0, -0.28, -0.35 }, { 6, -14 }, { 72, 16, 0, 0, 0, 0.15 }, { 76, -20, 0 }), feet = F(rx, rz - 0.15, 0, lx, lz - 0.4, 0) },
		{ t = 0.8, pose = guard, feet = feet },
	} })
	-- Loads on the front leg, then everything comes round at once and nearly goes past.
	make("StreetHook", { partner = still, frames = {
		{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = H(nil, { 0.58, 1.38, -0.3 }) },
		{ t = 0.19, pose = P({ -8, 44, -4, -0.22, -0.5, -0.1 }, { 6, -34 }, { 84, 2, 0 }, { 72, 58, 0, 0, 0, 0.3 }), feet = F(rx, rz, 0.05, lx, lz - 0.25, 0) },
		{ t = 0.26, pose = P({ -11, -4, 0, -0.1, -0.44, -0.4 }, { 8, 4 }, { 84, 14, 0 }, { 88, 46, 0, 0, 0, 0.1 }), feet = F(rx, rz, 0, lx, lz - 0.6, 0.05) },
		{ t = 0.32, marker = "Hit", grip = L, pose = P({ -14, -46, 4, 0.05, -0.4, -0.62 }, { 10, 40 }, { 84, 32, 0 }, { 94, -8, 0 }), feet = F(rx, rz - 0.1, 0, lx, lz - 0.7, 0) },
		{ t = 0.42, grip = 0, pose = P({ -18, -80, 6, 0.15, -0.46, -0.66 }, { 13, 66 }, { 80, 40, 0 }, { 86, -40, 0 }), feet = F(rx, rz - 0.15, 0, lx, lz - 0.7, 0) },
		{ t = 0.62, pose = P({ -12, -56, 2, 0.08, -0.34, -0.35 }, { 8, 48 }, { 68, 34, 0 }, { 66, -30, 0 }), feet = F(rx, rz, 0.05, lx, lz - 0.5, 0) },
		{ t = 0.98, pose = guard, feet = feet },
	} })

	-- The rest of the strikes. at[]: load, drive (the hips go, the hand trails),
	-- hit, follow, settle, back in guard.
	local function strike(name: string, apart: number, at: { number }, hold: any, hands: any, poses: { any }, steps: { any })
		local other = CFrame.new(0, 0, D - apart) * standing
		local grips = hold.grips or { 0, 0, hold, 0.2, 0 }
		make(name, { partner = function() return other end, frames = {
			{ t = 0, pose = guard, stand = 1, grip = 0, feet = feet, hands = hands },
			{ t = at[1], pose = poses[1], grip = grips[1], feet = steps[1] },
			{ t = at[2], pose = poses[2], grip = grips[2], feet = steps[2] },
			{ t = at[3], pose = poses[3], grip = grips[3], feet = steps[3], marker = "Hit" },
			{ t = at[4], pose = poses[4], grip = grips[4], feet = steps[4] },
			{ t = at[5], pose = poses[5], grip = grips[5], feet = steps[5] },
			{ t = at[6], pose = guard, grip = 0, feet = feet },
		} })
	end
	-- Sinks onto the front knee, digs up under the ribs, stays bent over it.
	strike("BodyShot", 3, { 0.17, 0.23, 0.28, 0.36, 0.54, 0.84 }, R, H({ -0.25, -0.15, -0.55 }), {
		P({ -14, -42, -6, 0.12, -0.62, 0.05 }, { 10, 36 }, { 38, 26, 6, 0.05, 0, 0.4 }, { 86, 4, 0 }),
		P({ -20, -4, -4, 0.02, -0.66, -0.3 }, { 14, 4 }, { 52, 8, 0, 0, 0, 0.2 }, { 84, -12, 0 }),
		P({ -22, 36, 0, -0.08, -0.62, -0.58 }, { 17, -30 }, { 70, -20, 0 }, { 80, -26, 0 }),
		P({ -24, 50, 2, -0.12, -0.64, -0.66 }, { 18, -42 }, { 78, -14, 0 }, { 78, -30, 0 }),
		P({ -14, 20, 0, 0, -0.42, -0.35 }, { 10, -14 }, { 66, 14, 0 }, { 80, -20, 0 }),
	}, { F(rx, rz, 0, lx, lz - 0.2, 0.08), F(rx, rz - 0.05, 0.05, lx, lz - 0.55, 0), F(rx, rz - 0.25, 0.1, lx, lz - 0.6, 0), F(rx, rz - 0.3, 0.1, lx, lz - 0.6, 0), F(rx, rz - 0.15, 0, lx, lz - 0.4, 0) })
	-- A tighter, quicker cousin of the StreetHook.
	strike("HookLeft", 3, { 0.17, 0.24, 0.3, 0.38, 0.56, 0.88 }, L, H(nil, { 0.55, 1.38, -0.3 }), {
		P({ -6, 32, -4, -0.18, -0.42, -0.02 }, { 4, -26 }, { 80, 6, 0 }, { 74, 56, 0, 0, 0, 0.25 }),
		P({ -9, -6, 0, -0.08, -0.38, -0.32 }, { 7, 6 }, { 82, 18, 0 }, { 88, 46, 0, 0, 0, 0.1 }),
		P({ -12, -42, 3, 0.05, -0.34, -0.52 }, { 9, 37 }, { 82, 32, 0 }, { 94, -6, 0 }),
		P({ -15, -68, 5, 0.12, -0.38, -0.56 }, { 11, 56 }, { 78, 38, 0 }, { 86, -34, 0 }),
		P({ -10, -46, 2, 0.05, -0.28, -0.3 }, { 7, 40 }, { 70, 32, 0 }, { 70, -28, 0 }),
	}, { F(rx, rz, 0.05, lx, lz - 0.15, 0), F(rx, rz, 0, lx, lz - 0.5, 0.06), F(rx, rz - 0.1, 0, lx, lz - 0.6, 0), F(rx, rz - 0.15, 0, lx, lz - 0.6, 0), F(rx, rz, 0.05, lx, lz - 0.4, 0) })
	-- Winds right back on the rear leg; that whole side comes round and the foot drags after it.
	strike("HookRight", 3.05, { 0.18, 0.26, 0.32, 0.42, 0.62, 0.98 }, R, H({ -0.55, 1.38, -0.3 }), {
		P({ -4, -58, 5, 0.22, -0.48, 0.24 }, { 3, 50 }, { 72, -46, 0, 0, 0, 0.35 }, { 84, 2, 0 }),
		P({ -10, -6, 0, 0.08, -0.44, -0.24 }, { 8, 6 }, { 86, -48, 0, 0, 0, 0.15 }, { 84, -16, 0 }),
		P({ -14, 46, -4, -0.05, -0.4, -0.62 }, { 10, -40 }, { 94, 6, 0 }, { 80, -32, 0 }),
		P({ -18, 82, -6, -0.15, -0.46, -0.7 }, { 13, -66 }, { 86, 38, 0 }, { 74, -40, 0 }),
		P({ -12, 52, -2, -0.05, -0.34, -0.42 }, { 8, -44 }, { 68, 32, 0 }, { 70, -32, 0 }),
	}, { F(rx, rz, 0, lx, lz - 0.1, 0.1), F(rx, rz - 0.05, 0.08, lx, lz - 0.55, 0), F(rx - 0.05, rz - 0.35, 0.12, lx, lz - 0.6, 0), F(rx - 0.15, rz - 0.75, 0.08, lx, lz - 0.6, 0), F(rx - 0.05, rz - 0.5, 0, lx, lz - 0.5, 0) })
	-- Fist back past the ear, then everything falls in over the top of it.
	strike("Overhand", 3.1, { 0.26, 0.35, 0.42, 0.52, 0.76, 1.16 }, R, H({ -0.2, 1.7, -0.45 }), {
		P({ 12, -56, 6, 0.2, -0.3, 0.42 }, { -8, 48 }, { 152, 34, 0, 0.1, 0.15, 0.4 }, { 92, 14, 0 }),
		P({ -6, -8, 0, 0.05, -0.34, -0.12 }, { 4, 8 }, { 160, 6, 0, 0, 0.15, 0.25 }, { 84, -12, 0 }),
		P({ -28, 40, -4, -0.06, -0.52, -0.72 }, { 22, -34 }, { 108, -26, 0 }, { 58, -28, -8 }),
		P({ -44, 56, -6, -0.14, -0.72, -0.9 }, { 30, -44 }, { 52, -4, 0 }, { 40, -26, -14 }),
		P({ -26, 30, -2, -0.05, -0.5, -0.6 }, { 18, -22 }, { 52, 14, 0 }, { 58, -22, -6 }),
	}, { F(rx, rz + 0.1, 0, lx, lz - 0.1, 0.22), F(rx, rz, 0.08, lx, lz - 0.65, 0.04), F(rx, rz - 0.3, 0.16, lx, lz - 0.8, 0), F(rx - 0.05, rz - 0.8, 0.14, lx, lz - 0.8, 0), F(rx - 0.05, rz - 0.6, 0, lx, lz - 0.65, 0) })
	-- Drops, then the legs drive it straight up the middle onto the toes.
	strike("Uppercut", 2.7, { 0.22, 0.3, 0.36, 0.46, 0.66, 1.04 }, R, H({ -0.05, 0.95, -0.5 }), {
		P({ -18, -40, -8, 0.16, -0.86, 0.1 }, { 12, 32 }, { 18, 20, 4, 0.05, -0.1, 0.25 }, { 90, 0, 0 }),
		P({ -14, 0, -4, 0.04, -0.7, -0.22 }, { 8, 0 }, { 44, 2, 0, 0, -0.05, 0.1 }, { 84, -14, 0 }),
		P({ 2, 32, 2, -0.06, -0.14, -0.48 }, { -4, -26 }, { 112, -14, 0 }, { 72, -26, 0 }),
		P({ 14, 48, 5, -0.12, 0.08, -0.42 }, { -16, -36 }, { 164, -6, 0 }, { 58, -28, -8 }),
		P({ -2, 24, 0, -0.03, -0.2, -0.26 }, { 0, -16 }, { 104, 8, 0 }, { 68, -20, 0 }),
	}, { F(rx, rz, 0, lx, lz - 0.15, 0), F(rx, rz - 0.05, 0.05, lx, lz - 0.35, 0), F(rx, rz - 0.3, 0.2, lx, lz - 0.35, 0), F(rx, rz - 0.4, 0.28, lx, lz - 0.35, 0.08), F(rx, rz - 0.2, 0, lx, lz - 0.25, 0) })
	-- Short and nasty: steps right in, the shoulder throws the elbow across.
	strike("Elbow", 2.2, { 0.12, 0.17, 0.22, 0.3, 0.46, 0.74 }, { grips = { 0, 0, 0, 0, 0 } }, H(), {
		P({ -4, -46, 4, 0.12, -0.3, 0.1 }, { 3, 40 }, { 92, 44, 0, 0.1, 0.15, 0.25 }, { 84, 4, 0 }),
		P({ -8, -4, 0, 0, -0.32, -0.15 }, { 6, 4 }, { 96, 60, 0, 0, 0.2, 0.05 }, { 80, -14, 0 }),
		P({ -14, 44, -5, -0.1, -0.32, -0.42 }, { 10, -38 }, { 98, 74, 0, -0.2, 0.25, -0.25 }, { 72, -30, -6 }),
		P({ -18, 72, -8, -0.18, -0.38, -0.46 }, { 13, -60 }, { 88, 82, 0, -0.2, 0.2, -0.15 }, { 68, -34, -8 }),
		P({ -10, 38, -2, -0.05, -0.26, -0.24 }, { 6, -32 }, { 76, 46, 0 }, { 72, -26, 0 }),
	}, { F(rx, rz, 0, lx, lz - 0.1, 0.08), F(rx, rz - 0.05, 0.05, lx, lz - 0.35, 0), F(rx, rz - 0.3, 0.1, lx, lz - 0.4, 0), F(rx - 0.05, rz - 0.5, 0.06, lx, lz - 0.4, 0), F(rx, rz - 0.3, 0, lx, lz - 0.3, 0) })
	-- Knee up to the chest, hips push the heel through, and the foot lands in front.
	strike("FrontKick", 3.1, { 0.18, 0.25, 0.32, 0.4, 0.58, 0.96 }, { grips = { 0, 0, 0, 0, 0 } }, H(), {
		P({ -12, -26, 0, -0.18, -0.3, -0.05 }, { 8, 22 }, { 66, 24, 6 }, { 82, -6, -4 }),
		P({ 2, -6, 0, -0.2, -0.2, -0.25 }, { 0, 6 }, { 44, 14, 12 }, { 78, -14, -8 }),
		P({ 20, 12, 0, -0.18, -0.18, -0.5 }, { -14, -10 }, { 4, 4, 22 }, { 62, -16, -16 }),
		P({ 24, 16, 0, -0.18, -0.2, -0.56 }, { -18, -14 }, { -6, 2, 26 }, { 56, -14, -20 }),
		P({ -16, 14, 0, -0.05, -0.46, -0.7 }, { 12, -10 }, { 40, 14, 12 }, { 66, -18, -8 }),
	}, { F(rx - 0.1, rz - 0.3, 0.7, lx, lz, 0), F(rx - 0.35, rz - 1.1, 1.9, lx, lz, 0), F(0.15, -2.62, 2.5, lx, lz, 0), F(0.15, -2.85, 2.45, lx, lz, 0), F(rx - 0.15, lz - 0.9, 0, lx, lz, 0) })
	-- Knee up high, then all your weight comes down through the heel. The one
	-- under it is on the floor, so the foot stops a body's thickness up.
	strike("Stomp", 3.1, { 0.18, 0.27, 0.34, 0.44, 0.62, 0.98 }, { grips = { 0, 0, 0, 0, 0 } }, H(), {
		P({ 14, -14, 0, -0.2, 0.02, 0.1 }, { -26, 12 }, { 50, 20, 22 }, { 40, -10, -34 }),
		P({ 6, -4, 0, -0.2, 0.06, -0.05 }, { -24, 4 }, { 44, 10, 30 }, { 28, -10, -40 }),
		P({ -12, 10, 0, -0.14, -0.04, -0.3 }, { -18, -8 }, { -6, 4, 24 }, { 34, -10, -30 }),
		P({ -20, 14, 0, -0.12, -0.16, -0.4 }, { -14, -10 }, { -16, 2, 26 }, { 38, -10, -26 }),
		P({ -10, 0, 0, -0.08, -0.14, -0.15 }, { -4, 0 }, { 40, 14, 16 }, { 60, -14, -14 }),
	}, { F(0.35, -1.5, 2.1, lx, lz, 0), F(0.32, -1.7, 1.7, lx, lz, 0.05), F(0.28, -1.45, 0.75, lx, lz, 0), F(0.28, -1.45, 0.65, lx, lz, 0), F(rx - 0.05, -0.6, 0.35, lx, lz, 0) })
	-- Drags them down onto it.
	strike("Knee", 2.2, { 0.15, 0.22, 0.28, 0.36, 0.52, 0.86 }, { grips = { 0.8, 1, 1, 0.6, 0 } }, H({ -0.7, 0.85, -0.45 }, { 0.7, 0.85, -0.45 }), {
		P({ -4, -20, 0, -0.05, -0.3, 0.1 }, { 4, 16 }, { 104, 6, 0 }, { 104, -6, 0 }),
		P({ -6, -4, 0, -0.12, -0.22, -0.1 }, { 6, 4 }, { 100, 6, 0 }, { 100, -6, 0 }),
		P({ 8, 14, 0, -0.18, -0.04, -0.25 }, { 0, -10 }, { 84, 6, 0 }, { 84, -6, 0 }),
		P({ 12, 18, 0, -0.18, 0.02, -0.25 }, { -4, -14 }, { 66, 8, 4 }, { 66, -8, -4 }),
		P({ -12, 8, 0, -0.05, -0.36, -0.3 }, { 8, -6 }, { 64, 16, 4 }, { 74, -14, -4 }),
	}, { F(rx, rz + 0.15, 0.05, lx, lz - 0.1, 0), F(rx - 0.15, rz - 0.7, 1.1, lx, lz - 0.1, 0), F(0.25, -1.72, 2.3, lx, lz - 0.1, 0), F(0.25, -1.7, 2.6, lx, lz - 0.1, 0.06), F(rx - 0.1, rz - 0.6, 0, lx, lz - 0.1, 0) })
	-- The shin chops down and through the thigh; the arm swings back to balance it.
	strike("LowKick", 2.9, { 0.17, 0.23, 0.28, 0.37, 0.54, 0.9 }, { grips = { 0, 0, 0, 0, 0 } }, H(), {
		P({ -8, -46, -4, -0.12, -0.36, 0.05 }, { 6, 40 }, { 86, 24, 0 }, { 80, 0, 0 }),
		P({ -2, -6, -8, -0.22, -0.32, -0.15 }, { 4, 6 }, { 44, 0, 24 }, { 86, -14, 0 }),
		P({ 6, 42, -14, -0.32, -0.34, -0.32 }, { -2, -36 }, { -14, 0, 40 }, { 92, -30, 0 }),
		P({ 4, 72, -14, -0.32, -0.4, -0.36 }, { 0, -58 }, { -26, 0, 44 }, { 90, -36, 0 }),
		P({ -10, 36, -4, -0.1, -0.4, -0.3 }, { 8, -28 }, { 40, 12, 14 }, { 76, -24, 0 }),
	}, { F(rx + 0.15, rz + 0.1, 0.1, lx, lz, 0), F(1.55, -0.75, 0.9, lx, lz, 0), F(0.45, -2.35, 1.0, lx, lz, 0), F(-0.75, -2.3, 0.75, lx, lz, 0), F(rx - 0.2, rz - 0.8, 0, lx, lz, 0) })
	-- Lead foot on the chest, then a long shove off the back leg.
	strike("PushKick", 3.1, { 0.2, 0.28, 0.34, 0.48, 0.66, 1.02 }, { grips = { 0, 0, 0, 0, 0 } }, H(), {
		P({ -8, -20, 0, 0.12, -0.42, 0.2 }, { 6, 16 }, { 70, 22, 0 }, { 80, -10, 0 }),
		P({ 4, -14, 0, 0.18, -0.3, 0 }, { 0, 12 }, { 58, 18, 8 }, { 70, -12, -10 }),
		P({ 18, -10, 0, 0.18, -0.24, -0.42 }, { -12, 8 }, { 48, 16, 14 }, { 38, -8, -22 }),
		P({ 28, -8, 0, 0.18, -0.34, -0.6 }, { -20, 6 }, { 38, 14, 20 }, { 22, -6, -30 }),
		P({ -14, -20, 0, 0.05, -0.46, -0.5 }, { 10, 16 }, { 62, 20, 4 }, { 64, -14, -8 }),
	}, { F(rx, rz, 0, lx + 0.1, lz + 0.2, 0.5), F(rx, rz, 0, lx + 0.4, lz - 0.5, 1.9), F(rx, rz, 0, -0.2, -2.6, 2.75), F(rx, rz - 0.05, 0.1, -0.2, -3.3, 2.65), F(rx, rz - 0.1, 0, lx, lz - 0.6, 0) })
	-- Drops onto the front leg, a hand to the floor, the back leg scythes round.
	strike("Sweep", 2.9, { 0.22, 0.32, 0.4, 0.52, 0.76, 1.16 }, { grips = { 0, 0, 0, 0, 0 } }, H(), {
		P({ -34, -44, 0, -0.1, -1.05, 0.1 }, { 26, 36 }, { 70, 20, 10 }, { 74, -10, -14 }),
		P({ -36, -6, -8, -0.2, -1.25, 0 }, { 30, 6 }, { 60, 0, 40 }, { 58, 0, -16 }),
		P({ -34, 44, -10, -0.3, -1.25, -0.05 }, { 30, -34 }, { 20, 0, 60 }, { 60, 0, -14 }),
		P({ -32, 92, -10, -0.3, -1.2, -0.05 }, { 28, -60 }, { 0, 0, 58 }, { 62, 0, -14 }),
		P({ -28, 30, 0, -0.1, -0.75, 0 }, { 20, -20 }, { 56, 10, 14 }, { 74, -12, -8 }),
	}, { F(rx + 0.4, rz + 0.3, 0.05, lx, lz, 0), F(1.9, -0.9, 0.12, lx, lz, 0), F(0.5, -2.45, 0.15, lx, lz, 0), F(-1.6, -1.7, 0.12, lx, lz, 0), F(rx, rz, 0, lx, lz, 0) })
	-- The finisher: drawn back from behind the hip, and it nearly takes them down too.
	strike("Haymaker", 3.1, { 0.38, 0.49, 0.56, 0.7, 1.02, 1.5 }, R, H({ -0.4, 1.4, -0.35 }), {
		P({ 10, -80, 10, 0.3, -0.42, 0.55 }, { -6, 62 }, { 96, -34, 0, 0.1, 0.1, 0.5 }, { 88, 20, 0 }),
		P({ -8, -20, 2, 0.1, -0.42, -0.1 }, { 6, 18 }, { 98, -54, 0, 0.05, 0.05, 0.35 }, { 78, -14, 0 }),
		P({ -24, 50, -6, -0.08, -0.56, -0.82 }, { 18, -42 }, { 98, -4, 0 }, { 48, -30, -18 }),
		P({ -40, 104, -12, -0.24, -0.86, -1.0 }, { 26, -70 }, { 78, 42, 0 }, { 24, -26, -34 }),
		P({ -34, 60, -6, -0.12, -0.7, -0.72 }, { 20, -44 }, { 40, 24, 0 }, { 44, -20, -20 }),
	}, { F(rx, rz + 0.3, 0, lx, lz, 0.25), F(rx, rz + 0.2, 0.1, lx, lz - 0.7, 0.06), F(rx, rz - 0.3, 0.2, lx, lz - 0.95, 0), F(rx - 0.4, rz - 1.5, 0.15, lx, lz - 0.95, 0), F(rx - 0.3, rz - 1.3, 0, lx, lz - 0.8, 0) })
	-- Collar in both hands, back, and in.
	strike("Headbutt", 2.2, { 0.18, 0.23, 0.28, 0.36, 0.54, 0.9 }, { grips = { 0.9, 1, 1, 0.5, 0 } }, H({ -0.55, 0.6, -0.5 }, { 0.55, 0.6, -0.5 }), {
		P({ 18, -10, 0, 0, -0.3, 0.3 }, { 16, 6 }, { 96, 4, 0 }, { 96, -4, 0 }),
		P({ -4, -4, 0, 0, -0.26, -0.1 }, { 14, 2 }, { 90, 4, 0 }, { 90, -4, 0 }),
		P({ -26, 0, 0, 0, -0.3, -0.42 }, { -16, 0 }, { 80, 4, 0 }, { 80, -4, 0 }),
		P({ -34, 0, 0, 0, -0.4, -0.5 }, { -14, 0 }, { 64, 8, 0 }, { 64, -8, 0 }),
		P({ -14, -8, 0, 0, -0.28, -0.24 }, { 10, 6 }, { 62, 16, 0 }, { 72, -12, 0 }),
	}, { F(rx, rz, 0, lx, lz - 0.05, 0.06), F(rx, rz, 0.05, lx, lz - 0.3, 0), F(rx, rz - 0.15, 0.14, lx, lz - 0.35, 0), F(rx, rz - 0.3, 0.1, lx, lz - 0.35, 0), F(rx, rz - 0.15, 0, lx, lz - 0.25, 0) })

	-- Feet given where they are in the world; the shove is taken off, so a planted foot stays put.
	local function stepper(name: string): any
		local far, long = Street.PUSH[name][1], Street.PUSH[name][2]
		return function(t: number, r: any, l: any): any
			local x = math.clamp(t / long, 0, 1)
			local d = far * (1 - (1 - x) ^ 2)
			return F(rx + r[1], rz + r[2] - d, r[3], lx + l[1], lz + l[2] - d, l[3])
		end
	end
	local at = stepper("StreetHitJab")
	make("StreetHitJab", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.05, pose = P({ 5, -14, 0, 0, -0.1, -0.05 }, { 30, 14 }, { 58, 20, 4 }, { 70, -12, -4 }), feet = at(0.05, { 0, 0.1, 0.12 }, { 0, 0, 0 }) },
		{ t = 0.13, pose = P({ 8, -10, 0, 0, -0.14, 0.02 }, { 16, 8 }, { 48, 18, 8 }, { 62, -12, -8 }), feet = at(0.13, { 0, 0.4, 0.04 }, { 0, 0, 0 }) },
		{ t = 0.26, pose = P({ -8, -16, 0, 0, -0.2, 0.05 }, { -6, 14 }, { 62, 22, 0 }, { 76, -12, 0 }), feet = at(0.26, { 0, 0.4, 0 }, { 0, 0.2, 0.12 }) },
		{ t = 0.44, pose = guard, feet = feet },
	} })
	at = stepper("StreetHitCross")
	make("StreetHitCross", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.05, pose = P({ 8, -34, -4, 0, -0.12, -0.05 }, { 26, -26, -8 }, { 46, 18, 14 }, { 58, -14, -8 }), feet = at(0.05, { 0, 0.15, 0.15 }, { 0, 0, 0 }) },
		{ t = 0.16, pose = P({ 6, -56, -6, 0.1, -0.26, 0 }, { 8, -22, -6 }, { 22, 10, 30 }, { 40, -6, -20 }), feet = at(0.16, { 0.15, 0.95, 0.08 }, { 0, 0.05, 0 }) },
		{ t = 0.3, pose = P({ -14, -44, -2, 0.08, -0.42, 0.1 }, { -14, 4 }, { 36, 14, 14 }, { 50, -8, -8 }), feet = at(0.3, { 0.15, 1.15, 0 }, { 0, 0.55, 0.16 }) },
		{ t = 0.46, pose = P({ -14, -28, 0, 0, -0.32, 0.06 }, { 0, 20 }, { 56, 20, 2 }, { 70, -12, -2 }), feet = at(0.46, { 0.08, 1.05, 0 }, { 0, 1.0, 0 }) },
		{ t = 0.7, pose = guard, feet = feet },
	} })
	at = stepper("StreetHitHook")
	make("StreetHitHook", { frames = {
		{ t = 0, pose = guard, stand = 1, feet = feet },
		{ t = 0.05, pose = P({ 2, 18, 8, -0.1, -0.12, -0.05 }, { 6, 46, 14 }, { 44, 16, 14 }, { 50, -14, -16 }), feet = at(0.05, { 0, 0, 0 }, { 0, 0.2, 0.12 }) },
		{ t = 0.16, pose = P({ -10, 60, 14, -0.3, -0.36, 0.05 }, { -10, 30, 10 }, { 10, 6, 40 }, { 12, -4, -44 }), feet = at(0.16, { 0, 0.05, 0 }, { -0.25, 1.5, 0.22 }) },
		{ t = 0.3, pose = P({ -24, 52, 8, -0.3, -0.52, 0.15 }, { -18, 8, 6 }, { 18, 4, 30 }, { 24, -4, -30 }), feet = at(0.3, { 0.05, 0.6, 0.18 }, { -0.25, 2.2, 0 }) },
		{ t = 0.46, pose = P({ -28, 18, 2, -0.15, -0.56, 0.2 }, { -20, -8 }, { 30, 6, 20 }, { 34, -6, -20 }), feet = at(0.46, { 0.1, 2.3, 0.08 }, { -0.2, 2.25, 0 }) },
		{ t = 0.66, pose = P({ -22, -6, 0, -0.05, -0.42, 0.12 }, { -4, 6 }, { 42, 14, 8 }, { 52, -10, -8 }), feet = at(0.66, { 0.08, 2.25, 0 }, { -0.08, 2.3, 0.06 }) },
		{ t = 0.98, pose = guard, feet = feet },
	} })
	-- The other way round: left and right swapped, everything mirrored.
	local function mirror(pose: any): any
		local function m(v: any): any
			return { v[1], -(v[2] or 0), -(v[3] or 0), -(v[4] or 0), v[5], v[6] }
		end
		return { Torso = m(pose.Torso), Head = m(pose.Head), ["Right Arm"] = m(pose["Left Arm"]), ["Left Arm"] = m(pose["Right Arm"]) }
	end
	-- Steps along a shove (x right, z back): one foot catches the weight, the
	-- other follows. slow stretches the whole thing.
	local function steps(name: string, x: number, z: number, rightFirst: boolean, slow: number, poses: { any }, loose: number?)
		local far, long = Street.PUSH[name][1], Street.PUSH[name][2]
		local function spot(t: number, first: { number }, second: { number }): any
			local u = math.clamp(t / long, 0, 1)
			local d = 1 - (1 - u) ^ 2
			local r, l = if rightFirst then first else second, if rightFirst then second else first
			return F(rx + (r[1] - d) * far * x, rz + (r[1] - d) * far * z, r[2], lx + (l[1] - d) * far * x, lz + (l[1] - d) * far * z, l[2])
		end
		local times = { 0.05, 0.16 * slow, 0.3 * slow, 0.46 * slow }
		make(name, { frames = {
			{ t = 0, pose = guard, stand = 1, feet = feet },
			{ t = times[1], pose = poses[1], feet = spot(times[1], { 0.15, 0.14 }, { 0, 0 }) },
			{ t = times[2], pose = poses[2], feet = spot(times[2], { 0.95, 0.12 }, { 0.05, 0 }) },
			{ t = times[3], pose = poses[3], feet = spot(times[3], { 1.1, 0 }, { 0.55, 0.18 }) },
			{ t = times[4], pose = poses[4], feet = spot(times[4], { 1.05, 0 }, { 1, 0 }) },
			{ t = 0.72 * slow, pose = guard, feet = feet },
		} })
	end
	local toLeft = {
		P({ 2, 6, 10, -0.1, -0.1, 0 }, { 4, 10, 22 }, { 40, 10, 30 }, { 50, -10, -14 }),
		P({ -6, 14, 18, -0.25, -0.3, 0.02 }, { -6, 4, 12 }, { 16, 0, 62 }, { 24, 0, -30 }),
		P({ -14, 8, 8, -0.15, -0.42, 0.05 }, { -8, -4, -6 }, { 28, 6, 36 }, { 34, -4, -34 }),
		P({ -12, -10, 0, 0, -0.32, 0.04 }, { 0, 8, 0 }, { 52, 18, 8 }, { 64, -10, -8 }),
	}
	local toRight = {}
	for i, pose in toLeft do
		toRight[i] = mirror(pose)
	end
	local fore = {
		P({ -8, -10, 0, 0, -0.1, -0.05 }, { 30, 8 }, { 40, 10, 14 }, { 50, -10, -14 }),
		P({ -30, -4, 0, 0, -0.34, -0.1 }, { 20, 2 }, { 70, 0, 34 }, { 74, 0, -34 }),
		P({ -36, 4, 0, 0, -0.52, -0.05 }, { 16, -2 }, { 58, 0, 26 }, { 60, 0, -26 }),
		P({ -20, -10, 0, 0, -0.38, 0 }, { 8, 8 }, { 56, 16, 8 }, { 66, -10, -8 }),
	}
	steps("StumbleLeft", -1, 0, false, 1, toLeft)
	steps("StumbleRight", 1, 0, true, 1, toRight)
	steps("StumbleFore", 0, -1, true, 1, fore)
	-- Harder: lower, wider, longer to find their feet.
	local function wilder(list: { any }): { any }
		local out = {}
		for i, pose in list do
			local worse: any = {}
			for limb, v in pose do
				local w = table.clone(v)
				if limb == "Torso" and i > 1 then
					w[1], w[3], w[5] = w[1] * 1.3 - 4, (w[3] or 0) * 1.5, w[5] - 0.14
				elseif limb ~= "Torso" and limb ~= "Head" then
					w[3] = (w[3] or 0) * 1.3
				end
				worse[limb] = w
			end
			out[i] = worse
		end
		return out
	end
	steps("ReelLeft", -1, 0, false, 1.4, wilder(toLeft))
	steps("ReelRight", 1, 0, true, 1.4, wilder(toRight))
	steps("ReelFore", 0, -1, true, 1.4, wilder(fore))
	steps("StreetHitHookR", 0, 1, true, 1.36, {
		mirror(P({ 2, 18, 8, -0.1, -0.12, -0.05 }, { 6, 46, 14 }, { 44, 16, 14 }, { 50, -14, -16 })),
		mirror(P({ -10, 60, 14, -0.3, -0.36, 0.05 }, { -10, 30, 10 }, { 10, 6, 40 }, { 12, -4, -44 })),
		mirror(P({ -24, 46, 8, -0.2, -0.52, 0.15 }, { -18, 8, 6 }, { 18, 4, 30 }, { 24, -4, -30 })),
		P({ -26, -22, 0, 0, -0.5, 0.16 }, { -12, 4 }, { 34, 8, 16 }, { 40, -8, -16 }),
	})
	steps("StreetHitGut", 0, 1, true, 1.35, {
		P({ -24, -10, 0, 0, -0.1, 0.35 }, { -10, 6 }, { 78, 10, 0 }, { 84, -10, 0 }),
		P({ -44, -4, 0, 0, -0.42, 0.5 }, { -20, 0 }, { 74, 34, 0 }, { 78, -34, 0 }),
		P({ -42, 4, 0, 0, -0.56, 0.42 }, { -24, -2 }, { 52, 44, 0 }, { 54, -44, 0 }),
		P({ -30, -4, 0, 0, -0.44, 0.25 }, { -4, 4 }, { 50, 38, 0 }, { 56, -36, 0 }),
	})
	steps("HitWall", 0, 1, true, 1.45, {
		P({ 4, -10, 0, 0, -0.08, 0 }, { 14, 6 }, { 40, 10, 24 }, { 46, -10, -26 }),
		P({ 6, 0, 0, 0, -0.16, 0.1 }, { 30, 0 }, { -6, 0, 58 }, { -4, 0, -62 }),
		P({ -14, 4, 4, 0, -0.5, 0.05 }, { -10, -4, 6 }, { 10, 0, 30 }, { 12, 0, -32 }),
		P({ -30, -6, 0, 0, -0.52, -0.05 }, { -16, 2 }, { 34, 8, 12 }, { 40, -8, -14 }),
	})
	return made, parts
end

return Street
