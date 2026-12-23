--!strict
-- Studio tool: counters against several people at once.
-- The game never runs this. Same units as FlowMoves3 (see MoveBuilder.act).
--   PairTurn / PairTurned   you swing the one you caught round into his friend's
--       punch ("Take", 0.3), then step over him with a right ("Hit", 0.66).
--       Face to face, 2.2 apart. Your roots turn while this plays (the scripts do it).
--   PairOops                the friend: sees who he hit, then your right lands
--       ("Hit", 0.36, same moment as yours) and he goes over backwards
--   FlowSlapped             his punch is slapped aside and he stumbles past you
--   FlowSlapL / FlowSlapR   your slap: one arm only, on top of anything else
-- To run: require(this)(require(MoveBuilder), rig, ServerStorage.Animations), then ClipStore.sync()

return function(B: any, rig: Model, saved: any): any
	local guard, feet = B.Guard, B.Feet
	local onBack, onFront = B.read(saved.GetUp, false, rig), B.read(saved.GetUpFront, false, rig)
	local made: any, parts: any = {}, {}
	local function P(torso, head, right, left, rightLeg, leftLeg): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left, ["Right Leg"] = rightLeg, ["Left Leg"] = leftLeg }
	end
	local function F(rx, rz, rl, lx, lz, ll): any
		return { ["Right Leg"] = { rx, rz, rl }, ["Left Leg"] = { lx, lz, ll } }
	end
	local function H(right, left): any
		return { ["Right Arm"] = right, ["Left Arm"] = left }
	end
	local G = H
	local function make(name: string, info: any)
		made[name], parts[name] = B.act(name, info, rig)
	end

	make("PairTurned", { frames = {
		{ t = 0, stand = 0, pose = P({ 8, 0, 0, 0, 0.1, 0.05 }, { -14, 0 }, { 74, 26, 0 }, { 80, -26, 0 }, { -14, 0, 5 }, { 8, 0, -6 }) },
		{ t = 0.1, pose = P({ -16, -14, 8, 0, -0.15, 0.1 }, { -6, 10 }, { 88, 10, 14 }, { 70, -10, -20 }, { 30, 0, 10 }, { -34, 0, -10 }) },
		{ t = 0.2, pose = P({ -4, 16, -8, 0, -0.1, -0.1 }, { 8, 40 }, { 60, 20, 26 }, { 90, -20, -10 }, { -34, 0, 10 }, { 30, 0, -10 }) },
		{ t = 0.3, marker = "Take", pose = P({ 6, 6, 0, 0, -0.1, 0 }, { 6, 34 }, { 70, 20, 20 }, { 80, -20, -16 }, { -14, 0, 8 }, { 14, 0, -8 }) },
		{ t = 0.35, pose = P({ -22, 30, 10, 0, -0.1, -0.35 }, { -34, 30, 16 }, { 20, 0, 40 }, { 14, 0, -44 }, { -26, 0, 8 }, { 6, 0, -8 }) },
		{ t = 0.5, pose = P({ -46, 44, 6, 0, -0.75, -0.2 }, { -20, 10 }, { 30, 0, 50 }, { 40, 0, -40 }, { -40, 0, 8 }, { 40, 0, -8 }) },
		{ t = 0.66, pose = P({ -84, 24, 0, 0, -2.0, 0.2 }, { 4, 0 }, { 70, 0, 60 }, { 60, 0, -66 }, { -14, 0, 8 }, { -4, 0, -10 }) },
		{ t = 0.72, marker = "Land", pose = P({ -92, 14, 0, 0, -2.45, 0.3 }, { 12, 0 }, { 60, 0, 70 }, { 60, 0, -72 }, { -20, 0, 8 }, { -12, 0, -8 }) },
		{ t = 0.84, pose = P({ -84, 6, 0, 0, -2.0, 0.2 }, { 4, 0 }, { 40, 0, 50 }, { 40, 0, -52 }, { 4, 0, 8 }, { 8, 0, -8 }) },
		{ t = 1.02, pose = onFront, marker = "Down" },
		{ t = 1.5, pose = onFront },
	} })

	-- Hands on his collar until the punch lands, then on the friend's head.
	local near = CFrame.new(0, 0, -2.2) * CFrame.Angles(0, math.pi, 0)
	local friend = CFrame.new(0, 0, -3.1) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, -0.1, 0)
	make("PairTurn", { partner = function(t: number): CFrame
		return if t < 0.45 then near * parts.PairTurned(t).Torso else friend
	end, frames = {
		{ t = 0, pose = P({ -5, -6, 0, 0, -0.15, -0.15 }, { 4, 6 }, { 92, 8 }, { 92, -8 }), stand = 1, grip = 1,
			feet = F(0.85, 0.75, 0, -0.8, -0.45, 0), hands = H({ -0.55, 0.45, -0.6 }, { 0.55, 0.45, -0.6 }) },
		{ t = 0.1, pose = P({ -14, 26, 0, 0, -0.55, 0.15 }, { 8, -20 }), feet = F(0.9, 0.2, 0.25, -0.9, -0.2, 0) },
		{ t = 0.2, pose = P({ 2, -22, 0, 0, -0.5, 0.2 }, { -2, 18 }), feet = F(0.95, 0.9, 0, -0.9, -0.5, 0.2) },
		{ t = 0.3, marker = "Take", pose = P({ 12, -8, 0, 0, -0.45, 0.45 }, { -8, 6 }), feet = F(0.9, 1.25, 0, -0.85, -0.5, 0) },
		{ t = 0.38, grip = 0, pose = P({ 8, -34, 0, 0, -0.4, 0.5 }, { -4, 30 }, { 70, 50, 10, 0.1, 0.1, 0.3 }, { 80, 40, -10 }) },
		{ t = 0.52, hands = H({ 0, 1.4, -0.5 }, { 0.5, 1.3, -0.5 }), pose = P({ 6, -62, 0, 0, -0.45, 0.35 }, { -4, 54 }, { 112, 72, 0, 0.1, 0.25, 0.4 }, { 90, 8, 0 }), feet = F(0.9, 1.25, 0, -0.75, -0.7, 0.45) },
		{ t = 0.66, marker = "Hit", grip = G(1, 0), pose = P({ -22, 44, 0, 0, -0.45, -0.7 }, { 14, -38 }, { 96, -26, 0 }, { 40, -20, -16, 0, 0, 0.25 }), feet = F(0.8, 1.2, 0.05, -0.6, -1.4, 0) },
		{ t = 0.77, grip = 0, pose = P({ -28, 66, 0, 0, -0.55, -0.7 }, { 18, -54 }, { 72, 26, 0 }, { 34, -14, -20, 0, 0, 0.3 }) },
		{ t = 0.98, pose = P({ -14, 34, 0, 0, -0.35, -0.4 }, { 8, -28 }, { 60, 10, 4 }, { 58, 6, -6 }), feet = F(0.8, 0.9, 0.1, -0.65, -1.1, 0) },
		{ t = 1.3, pose = guard, feet = feet },
	} })

	make("PairOops", { frames = {
		{ t = 0, stand = 1, feet = F(0.8, 1.4, 0, -0.6, -1.3, 0), pose = P({ -20, 44, 0, 0, -0.4, -0.55 }, { 13, -38 }, { 94, -18, 0 }, { 42, -20, -14, 0, 0, 0.25 }) },
		{ t = 0.1, pose = P({ -22, 58, 0, 0, -0.42, -0.45 }, { 6, -50 }, { 76, 24, 0 }, { 40, -14, -20 }) },
		{ t = 0.22, pose = P({ 4, 16, 0, 0, -0.15, 0.1 }, { -14, -8 }, { 56, 10, 26 }, { 60, -10, -30 }), feet = F(0.8, 1.1, 0, -0.7, -0.4, 0.2) },
		{ t = 0.34, pose = P({ 10, 0, 0, 0, -0.08, 0.25 }, { 0, 2 }, { 84, 14, 20 }, { 88, -14, -24 }), feet = F(0.8, 1.1, 0, -0.75, 0, 0) },
		{ t = 0.36, marker = "Hit", stand = 0.6, pose = P({ 14, 4, 0, 0, -0.05, 0.35 }, { 12, 16 }, { 76, 14, 26 }, { 78, -14, -30 }, { -10, 0, 6 }, { 14, 0, -8 }) },
		{ t = 0.42, stand = 0, pose = P({ 24, 44, -14, -0.1, 0.05, 0.7 }, { 24, 50, -16 }, { 24, 0, 46 }, { 20, 0, -54 }, { -4, 0, 8 }, { 26, 0, -10 }) },
		{ t = 0.58, pose = P({ 54, 60, -8, -0.1, -0.5, 1.2 }, { 10, 24 }, { 50, 0, 64 }, { 40, 0, -70 }, { 34, 0, 12 }, { 40, 0, -14 }) },
		{ t = 0.74, marker = "Land", pose = P({ 90, 22, 0, 0, -2.4, 1.6 }, { -14, 6 }, { 36, 0, 78 }, { 36, 0, -84 }, { 46, 0, 10 }, { 34, 0, -12 }) },
		{ t = 0.86, pose = P({ 84, 8, 0, 0, -2.05, 1.6 }, { 10, 6 }, { 24, 0, 60 }, { 26, 0, -70 }, { 18, 0, 10 }, { 32, 4, -12 }) },
		{ t = 1.06, pose = onBack, marker = "Down" },
		{ t = 1.5, pose = onBack },
	} })

	make("FlowSlapped", { frames = {
		{ t = 0, stand = 0, pose = P({ -8, 0, 0, 0, -0.2, -0.1 }, { 6, 0 }, { 100, 20, 0 }, { 60, -10, -10 }, { -20, 6, 4 }, { 22, 8, -4 }) },
		{ t = 0.08, pose = P({ -18, 46, 8, 0, -0.3, -0.3 }, { 6, -30 }, { 74, -58, 0 }, { 30, -10, -34 }, { -30, 6, 4 }, { 30, 8, -6 }) },
		{ t = 0.22, pose = P({ -44, 40, 10, 0, -0.45, -0.3 }, { 14, -24 }, { 50, -40, 10 }, { -20, 0, -60 }, { 44, 0, 8 }, { -40, 0, -8 }) },
		{ t = 0.38, pose = P({ -50, 4, -10, 0, -0.55, -0.3 }, { 24, 0 }, { -10, 0, 70 }, { 30, 0, -70 }, { -46, 0, 8 }, { 50, 0, -8 }) },
		{ t = 0.54, pose = P({ -34, -20, 8, 0, -0.4, -0.1 }, { 20, -30 }, { 40, 0, 56 }, { -20, 0, -50 }, { 40, 0, 10 }, { -26, 0, -10 }) },
		{ t = 0.72, pose = P({ -26, -30, 0, 0, -0.5, 0 }, { 14, -36 }, { 24, 0, 24 }, { 30, 0, -26 }, { -24, 0, 10 }, { 30, 0, -10 }) },
		{ t = 0.95, pose = P({ -18, 12, -6, 0, -0.35, 0.1 }, { 4, 12 }, { 40, 10, 20 }, { 34, -10, -24 }, { -18, 6, 8 }, { 24, 8, -8 }) },
		{ t = 1.2, pose = P({ -12, -14, 5, 0, -0.28, 0.1 }, { -6, 10 }, { 50, 16, 10 }, { 56, -12, -12 }, { -16, 8, 6 }, { 20, 12, -6 }) },
		{ t = 1.6, pose = guard },
	} })

	-- One arm; every other part is left to whatever else is playing.
	for name, arm in { FlowSlapL = "Left Arm", FlowSlapR = "Right Arm" } do
		local s = if arm == "Left Arm" then 1 else -1
		local function pose(pitch: number, yaw: number, z: number): any
			local p = table.clone(guard)
			p[arm] = { pitch, yaw * s, 0, 0, 0.1, z }
			return p
		end
		make(name, { frames = {
			{ t = 0, stand = 0, pose = pose(96, -30, 0) },
			{ t = 0.05, pose = pose(110, -44, 0.2) },
			{ t = 0.12, marker = "Hit", pose = pose(92, 62, -0.2) },
			{ t = 0.18, pose = pose(80, 78, 0) },
			{ t = 0.32, pose = pose(88, 0, 0) },
		} })
		for _, p in made[name]:GetDescendants() do
			if p:IsA("Pose") and p.Name ~= arm then
				p.Weight = 0
			end
		end
	end
	return made, parts
end
