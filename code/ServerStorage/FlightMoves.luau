--!strict
-- Studio tool: the flight and carry clips. The game never runs this.
-- Build them with:
--   require(game.ServerStorage.FlightMoves:Clone())(require(game.ServerStorage.MoveBuilder:Clone()), rig)
-- Clips are posed upright, where "up" is the way you fly. Code tilts the body.
-- A pose is { pitch, yaw, roll, x, y, z }. +pitch swings a limb forward and
-- leans the torso back. +roll takes a right limb out, -roll a left limb.

return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local PARTS = { "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
	local made: { [string]: KeyframeSequence } = {}

	local function p(torso, head, ra, la, rl, ll)
		return { Torso = torso, Head = head, ["Right Arm"] = ra, ["Left Arm"] = la, ["Right Leg"] = rl, ["Left Leg"] = ll }
	end

	-- A smooth curve through poses in the air, saved 30 times a second.
	-- keys = { { t, pose, marker? }, ... }. A loop must end on its first pose.
	local function air(name: string, keys: any, loop: boolean?)
		local n = #keys
		local length = keys[n][1]
		local function value(i: number, part: string, axis: number): number
			return keys[i][2][part][axis] or 0
		end
		local function slope(i: number, part: string, axis: number): number
			local before, after = i - 1, i + 1
			local tb, ta
			if i == 1 or i == n then
				if not loop then
					return 0
				end
				before, after = n - 1, 2
				tb = keys[n][1] - keys[n - 1][1]
				ta = keys[2][1]
			else
				tb = keys[i][1] - keys[before][1]
				ta = keys[after][1] - keys[i][1]
			end
			local a = (value(i, part, axis) - value(before, part, axis)) / tb
			local b = (value(after, part, axis) - value(i, part, axis)) / ta
			return (a + b) / 2
		end
		local frames = {}
		local count = math.max(1, math.round(length * 30))
		for k = 0, count do
			local t = length * k / count
			local i = 1
			while i < n - 1 and t > keys[i + 1][1] do
				i += 1
			end
			local span = keys[i + 1][1] - keys[i][1]
			local s = (t - keys[i][1]) / span
			local s2, s3 = s * s, s * s * s
			local pose = {}
			for _, part in PARTS do
				local out = {}
				for axis = 1, 6 do
					out[axis] = (2 * s3 - 3 * s2 + 1) * value(i, part, axis)
						+ (s3 - 2 * s2 + s) * span * slope(i, part, axis)
						+ (3 * s2 - 2 * s3) * value(i + 1, part, axis)
						+ (s3 - s2) * span * slope(i + 1, part, axis)
				end
				pose[part] = out
			end
			frames[k + 1] = { t = t, name = "Frame" .. k, pose = pose, free = true, style = Enum.PoseEasingStyle.Linear }
		end
		for _, key in keys do
			if key[3] then
				frames[math.round(key[1] / length * count) + 1].marker = key[3]
			end
		end
		made[name] = B.build(name, { frames = frames, loop = loop }, rig)
	end

	-- Clips that touch the ground: feet stay on their spots.
	local function ground(name: string, frames: any)
		made[name] = B.act(name, { frames = frames }, rig)
	end

	---------------------------------------------------------------- poses
	local stand = p({ 0 }, { 0 }, { 0, 0, 4 }, { 0, 0, -4 }, { 0 }, { 0 })
	local hover = p({ -3 }, { -4 }, { 6, 0, 16 }, { 4, 0, -16 }, { 16, 0, 3 }, { -5, 0, -3 })
	local hoverUp = p({ 1, 0, 0, 0, 0.22 }, { -7 }, { 10, 0, 21 }, { 8, 0, -21 }, { 10, 0, 5 }, { -1, 0, -5 })
	local cruise = p({ 0 }, { 58 }, { -10, 0, 10 }, { -10, 0, -10 }, { -3, 0, 2 }, { -9, 0, -2 })
	local cruiseB = p({ 0, 4, 0, 0, 0.08 }, { 56, -4 }, { -13, 0, 13 }, { -8, 0, -9 }, { -8, 0, 2 }, { -3, 0, -2 })
	local boost = p({ 0, -8 }, { 62, 8 }, { 178, 0, -6 }, { -6, 0, -5 }, { -2, 0, 1 }, { -6, 0, -1 })
	local boostB = p({ 1, -10, 1 }, { 61, 10 }, { 176, 0, -7 }, { -9, 0, -7 }, { -5, 0, 1 }, { -2, 0, -1 })
	local rise = p({ 4 }, { 32 }, { -10, 0, 14 }, { -10, 0, -14 }, { 2, 0, 1 }, { -6, 0, -1 })
	local riseB = p({ 5, 0, 0, 0, 0.1 }, { 34 }, { -13, 0, 17 }, { -13, 0, -17 }, { -1, 0, 1 }, { -3, 0, -1 })
	local descend = p({ -6 }, { -22 }, { 20, 0, 48 }, { 14, 0, -52 }, { 32, 0, 4 }, { 8, 0, -5 })
	local descendB = p({ -4, 3, 2 }, { -20 }, { 24, 0, 55 }, { 10, 0, -45 }, { 27, 0, 5 }, { 12, 0, -5 })

	---------------------------------------------------------------- flying
	air("FlyHover", { { 0, hover }, { 1.2, hoverUp }, { 2.4, hover } }, true)
	air("FlyCruise", { { 0, cruise }, { 0.8, cruiseB }, { 1.6, cruise } }, true)
	air("FlyBoost", { { 0, boost }, { 0.15, boostB }, { 0.3, boost } }, true)
	air("FlyRise", { { 0, rise }, { 0.6, riseB }, { 1.2, rise } }, true)
	air("FlyDescend", { { 0, descend }, { 0.8, descendB }, { 1.6, descend } }, true)

	local brake = p({ 28, 0, 0, 0, 0, 0.3 }, { -30 }, { 45, 0, 78 }, { 40, 0, -82 }, { 66, 0, 8 }, { 42, 0, -10 })
	air("FlyBrake", {
		{ 0, cruise }, { 0.14, brake },
		{ 0.45, p({ 18 }, { -18 }, { 32, 0, 60 }, { 28, 0, -64 }, { 45, 0, 6 }, { 26, 0, -8 }) },
		{ 0.9, hover },
	})

	-- Shoulder first, arms over the head, then burst open.
	local tuck = p({ -16, 38 }, { -20, -30 }, { 140, 45, 0, -0.2 }, { 152, -48, 0, 0.2 }, { 38, 0, 3 }, { 18, 0, -3 })
	air("FlyBurst", {
		{ 0, boost }, { 0.12, tuck }, { 0.24, tuck, "Hit" },
		{ 0.45, p({ 14, -6 }, { 26 }, { 40, 0, 108 }, { 40, 0, -108 }, { -10, 0, 22 }, { -18, 0, -22 }) },
		{ 0.85, cruise },
	})

	-- Too slow to break through: bounce off, flailing.
	air("FlyBump", {
		{ 0, cruise },
		{ 0.1, p({ 34, 8, 0, 0, 0, 0.45 }, { -28 }, { 140, 0, 55 }, { 100, 0, -90 }, { 70, 0, 14 }, { 25, 0, -18 }), "Hit" },
		{ 0.35, p({ 24, -16, -12, 0, 0, 0.3 }, { -8, 18 }, { 60, 0, 100 }, { 150, 0, -50 }, { 20, 0, 24 }, { 55, 0, -10 }) },
		{ 0.6, p({ 8, 6, 5 }, { -6 }, { 30, 0, 50 }, { 20, 0, -45 }, { 24, 0, 8 }, { -8, 0, -8 }) },
		{ 1, hover },
	})

	---------------------------------------------------------------- takeoff and landing
	local FEET = { ["Right Leg"] = { 0.55, 0, 0 }, ["Left Leg"] = { -0.55, 0, 0 } }
	local crouch = p({ -26, 0, 0, 0, -0.85, 0 }, { 6 }, { -48, 0, 16 }, { -48, 0, -16 }, { 0 }, { 0 })
	ground("FlyTakeoff", {
		{ t = 0, pose = stand, stand = 1, feet = FEET },
		{ t = 0.22, pose = crouch },
		{ t = 0.3, pose = crouch },
		{ t = 0.4, marker = "Launch", stand = 0, pose = p({ 2 }, { 36 }, { 172, 0, -4 }, { -14, 0, -10 }, { 4, 0, 1 }, { -8, 0, -1 }) },
		{ t = 0.65, pose = p({ 3 }, { 30 }, { 168, 0, -2 }, { -12, 0, -12 }, { 8, 0, 2 }, { -10, 0, -2 }) },
		{ t = 0.95, pose = hover },
	})

	ground("FlyLandSoft", {
		{ t = 0, pose = descend, stand = 0, feet = FEET },
		{ t = 0.16, marker = "Touch", stand = 1, pose = p({ -4, 0, 0, 0, -0.1, 0 }, { -14 }, { 14, 0, 36 }, { 10, 0, -36 }, { 0 }, { 0 }) },
		{ t = 0.3, pose = p({ -12, 0, 0, 0, -0.42, 0 }, { -6 }, { 18, 0, 24 }, { 14, 0, -24 }, { 0 }, { 0 }) },
		{ t = 0.65, pose = stand },
	})

	local three = p({ -34, 0, 0, 0, -0.95, 0 }, { -6 }, { 46, -6, 2 }, { -46, 0, -44 }, { 0 }, { 0 })
	local SPREAD = { ["Right Leg"] = { 0.9, -1.35, 0 }, ["Left Leg"] = { -0.8, 1.55, 0 } }
	ground("FlyLandHard", {
		{ t = 0, stand = 0, feet = SPREAD, pose = p({ -8 }, { -28 }, { 150, 0, 20 }, { 40, 0, -70 }, { 40, 0, 6 }, { 6, 0, -6 }) },
		{ t = 0.1, marker = "Impact", stand = 1, pose = three },
		{ t = 0.55, pose = three },
		{ t = 0.8, pose = p({ -30, 0, 0, 0, -0.9, 0 }, { 30 }, { 46, -6, 2 }, { -40, 0, -36 }, { 0 }, { 0 }) },
		{ t = 1.35, pose = stand, feet = FEET },
	})

	---------------------------------------------------------------- grab, carry, throw
	-- Flyer: the right hand has their collar.
	local carry = p({ -6, 6 }, { -20, -4 }, { 80, 18 }, { -6, 0, -24 }, { 2, 0, 3 }, { -14, 0, -3 })
	local carryB = p({ -4, 8, 0, 0, 0.12 }, { -18, -8 }, { 82, 18 }, { -2, 0, -30 }, { -8, 0, 3 }, { -4, 0, -3 })
	air("FlyCarry", { { 0, carry }, { 0.8, carryB }, { 1.6, carry } }, true)
	air("FlyGrab", {
		{ 0, hover },
		{ 0.12, p({ 6, -30, 0, 0, 0, 0.2 }, { -6, 26 }, { -35, 0, 34 }, { 60, 30, -10 }, { -10, 0, 4 }, { 22, 0, -4 }) },
		{ 0.24, p({ -26, 18, 0, 0, 0, -0.35 }, { 6, -16 }, { 94, 14 }, { -30, 0, -30 }, { -22, 0, 4 }, { -36, 0, -4 }), "Catch" },
		{ 0.55, carry },
	})
	local cocked = p({ 18, -44, -6, 0, 0, 0.2 }, { -18, 36 }, { 142, -6, 46 }, { 72, 26, -8 }, { -18, 0, 6 }, { 34, 0, -6 })
	air("FlyWindup", {
		{ 0, carry },
		{ 0.3, p({ 8, -26 }, { -24, 22 }, { 132, 14, 8 }, { 40, 20, -18 }, { -10, 0, 4 }, { 18, 0, -5 }) },
		{ 0.8, cocked },
	})
	air("FlyThrow", {
		{ 0, cocked },
		{ 0.1, p({ -22, 20, 0, 0, 0, -0.2 }, { -10, -16 }, { 112, 4 }, { -20, 0, -40 }, { 10, 0, 4 }, { -20, 0, -4 }), "Release" },
		{ 0.22, p({ -40, 34, 0, 0, 0, -0.3 }, { 4, -28 }, { 30, 30, -10 }, { -42, 0, -46 }, { 24, 0, 6 }, { -34, 0, -6 }) },
		{ 0.75, hover },
	})

	-- The one being carried.
	local dangle = p({ 8, 0, 0, 0, 0.1 }, { -14 }, { 122, 24 }, { 130, -24 }, { -16, 0, 6 }, { 24, 0, -6 })
	air("FlyDangle", {
		{ 0, dangle },
		{ 0.25, p({ 14, 10, 7 }, { -6, -26 }, { 116, 30 }, { 136, -18 }, { 34, 0, 10 }, { -30, 0, -4 }) },
		{ 0.55, p({ 4, -6, -4 }, { -20, 10 }, { 134, 20 }, { 114, -30 }, { -36, 0, 4 }, { 40, 0, -12 }) },
		{ 0.8, p({ 12, -10, -8 }, { -10, 24 }, { 118, 26 }, { 126, -22 }, { 28, 0, 8 }, { -12, 0, -10 }) },
		{ 1.05, dangle },
	}, true)
	air("FlyGrabbed", {
		{ 0, stand },
		{ 0.24, stand },
		{ 0.34, p({ 24 }, { -30 }, { 40, 0, 80 }, { 40, 0, -80 }, { 34, 0, 10 }, { 14, 0, -10 }), "Caught" },
		{ 0.7, dangle },
	})
	air("FlyTumble", {
		{ 0, p({ 0 }, { -16 }, { 150, 0, 40 }, { 30, 0, -110 }, { 50, 0, 18 }, { -30, 0, -14 }) },
		{ 0.22, p({ 8, 14, 8 }, { 10, -20 }, { 80, 0, 115 }, { 140, 0, -45 }, { -20, 0, 26 }, { 45, 0, -8 }) },
		{ 0.45, p({ -6, -8, -6 }, { -24, 14 }, { 20, 0, 100 }, { 165, 0, -60 }, { -38, 0, 10 }, { 20, 0, -28 }) },
		{ 0.68, p({ 4, -14, -10 }, { 6, 22 }, { 130, 0, 60 }, { 70, 0, -120 }, { 30, 0, 30 }, { -40, 0, -6 }) },
		{ 0.9, p({ 0 }, { -16 }, { 150, 0, 40 }, { 30, 0, -110 }, { 50, 0, 18 }, { -30, 0, -14 }) },
	}, true)

	return made
end
