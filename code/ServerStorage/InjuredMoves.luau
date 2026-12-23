--!strict
-- Studio tool: people recovering from a knockout. The game never runs this.
-- Left leg is the bad one; the right arm guards the left ribs.
-- The walk is made for 8 studs a second (Bodies plays it at speed / 8, about
-- 0.6x in the city): a foot on the ground moves back at exactly that speed.
return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local made: { [string]: KeyframeSequence } = {}
	local function smooth(x: number): number x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
	local function P(torso: any, head: any, right: any, left: any): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left }
	end

	---------------------------------------------------------------- limping
	local SPEED, STEP, CYCLES = 8, 0.5, 4
	local GOOD, BAD = 0.6, 0.42 -- share of a step each foot is down: off the bad leg fast
	-- where a foot is: z and lift, a = 0..1 through its own cycle (down first)
	local function foot(a: number, down: number, middle: number, lift: number): (number, number)
		local half = SPEED * STEP * down / 2
		if a < down then
			return middle - half + 2 * half * (a / down), 0
		end
		local x = (a - down) / (1 - down)
		return middle + half - 2 * half * smooth(x), math.sin(x * math.pi) * lift
	end
	local frames = {}
	local count = math.round(STEP * CYCLES * 30)
	for i = 0, count do
		local t = i / 30
		local c = t / STEP
		local n = math.floor(c) % CYCLES -- which step: the third one nearly gives way
		local a = c % 1
		local rz, rl = foot(a, GOOD, 0.1, 0.32)
		local lz, ll = foot((a - 0.55) % 1, BAD, 0.05, 0.1) -- the bad foot barely clears the floor
		-- 1 while the weight is on the bad leg
		local bad = math.max(math.sin(((a - 0.5) % 1) / 0.52 * math.pi), 0)
		if ((a - 0.5) % 1) > 0.52 then bad = 0 end
		local good = math.max(math.sin(a / 0.6 * math.pi), 0)
		if a > 0.6 then good = 0 end
		local give = if n == 2 then 1.7 else 1
		local slow = math.sin(t / (STEP * CYCLES) * 2 * math.pi)
		frames[i + 1] = { t = t, stand = 1, feet = { ["Right Leg"] = { 0.5, rz, rl }, ["Left Leg"] = { -0.62, lz, ll } },
			pose = P(
				{ -15 - 6 * bad * give, 9 - 5 * good, 4 + 6 * bad * give - 3 * good, -0.16 * bad * give + 0.1 * good, -0.36 - 0.17 * bad * give + 0.05 * good, -0.12 },
				{ -6 - 9 * bad * give + 5 * good, -6 + 5 * slow, -3 - 3 * bad },
				{ 50 + 4 * bad * give, 58, 0, -0.12, -0.08, -0.5 },
				{ 4 + 16 * bad * give - 14 * good, 4, -9 - 5 * bad * give }
			) }
	end
	made.InjuredWalk = B.act("InjuredWalk", { loop = true, priority = Enum.AnimationPriority.Movement, frames = frames }, rig)

	---------------------------------------------------------------- standing hurt
	local feet = { ["Right Leg"] = { 0.55, 0.2, 0 }, ["Left Leg"] = { -0.8, -0.35, 0.06 } }
	local rest = P({ -13, 10, -4, 0.14, -0.2, 0 }, { -12, -8, 2 }, { 50, 58, 0, -0.12, -0.08, -0.5 }, { 8, 4, -7 })
	made.InjuredIdle = B.act("InjuredIdle", { loop = true, priority = Enum.AnimationPriority.Movement, frames = {
		{ t = 0, stand = 1, feet = feet, pose = rest },
		{ t = 0.9, pose = P({ -9, 9, -4, 0.14, -0.13, 0 }, { -8, -9, 2 }, { 53, 57, 0, -0.12, -0.02, -0.52 }, { 5, 4, -9 }) }, -- in
		{ t = 1.8, pose = P({ -14, 10, -4, 0.14, -0.21, 0 }, { -13, -7, 2 }, { 50, 58, 0, -0.12, -0.09, -0.5 }, { 9, 4, -7 }) }, -- out
		{ t = 2.6, pose = P({ -10, 11, -3, 0.12, -0.14, 0 }, { -2, 6, 1 }, { 53, 57, 0, -0.12, -0.03, -0.52 }, { 6, 4, -9 }) }, -- looks up
		{ t = 3.0, pose = P({ -10, 11, -3, 0.12, -0.14, 0 }, { 0, 14, 1 }, { 53, 57, 0, -0.12, -0.03, -0.52 }, { 6, 4, -9 }) },
		{ t = 3.18, feet = { ["Left Leg"] = { -0.8, -0.35, 0 } }, pose = P({ -27, 3, 7, -0.05, -0.42, 0.05 }, { -20, -4, -6 }, { 56, 62, 0, -0.12, -0.12, -0.5 }, { 34, 26, 0 }) }, -- it catches them
		{ t = 3.5, pose = P({ -30, 2, 7, -0.05, -0.46, 0.05 }, { -24, -5, -6 }, { 57, 62, 0, -0.12, -0.12, -0.5 }, { 38, 34, 0 }) },
		{ t = 4.3, feet = feet, pose = P({ -21, 7, 0, 0.08, -0.3, 0 }, { -18, -8, -1 }, { 53, 60, 0, -0.12, -0.1, -0.5 }, { 20, 14, -4 }) }, -- breathes through it
		{ t = 4.9, pose = P({ -14, 9, -3, 0.12, -0.2, 0 }, { -10, -6, 1 }, { 53, 58, 0, -0.12, -0.04, -0.52 }, { 10, 6, -8 }) },
		{ t = 6, pose = rest },
	} }, rig)
	return made
end
