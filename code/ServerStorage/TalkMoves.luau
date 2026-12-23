--!strict
-- Studio tool: the poses for talking to people.
-- The game never runs this. MoveBuilder turns it into animations.
--   Listen     loop while someone is focused on them (weight shifts, head tilts)
--   Flattered  hand to chest and a little bow, for a compliment
--   Offended   recoils, arms out "excuse me?", then points at you
--   Cower      flinches and shields their face, when they're scared of you
--   Dismiss    looks away and waves you off, for a compliment they don't buy

return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local feet = { ["Right Leg"] = { 0.62, 0.05, 0 }, ["Left Leg"] = { -0.62, -0.05, 0 } }
	-- torso, head, right arm, left arm
	local function pose(torso: { number }, head: { number }, right: { number }, left: { number }): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left, ["Right Leg"] = {}, ["Left Leg"] = {} }
	end
	local rest = pose({ 0, 0, 0 }, { 0 }, { 2, 0, 3 }, { 2, 0, -3 })

	local made: any = {}

	made.Listen = B.act("Listen", { loop = true, frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 1.1, pose = pose({ 0, 3, 2, 0.06, -0.02, 0 }, { 4, 6, 7 }, { 4, 0, 5 }, { 1, 0, -2 }) },
		{ t = 1.9, pose = pose({ 0, 1, 1, 0.03, -0.01, 0 }, { 6, 4, 5 }, { 3, 0, 4 }, { 2, 0, -3 }) },
		{ t = 3.0, pose = pose({ 0, -3, -2, -0.06, -0.02, 0 }, { 2, -7, -6 }, { 1, 0, 2 }, { 4, 0, -5 }) },
		{ t = 4.2, pose = rest },
	} }, rig)

	local chest = pose({ -6, 4, 0 }, { 12, 6, 9 }, { 58, 18, -44, -0.15, 0.05, 0 }, { 6, 0, -4 })
	made.Flattered = B.act("Flattered", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.28, pose = chest },
		{ t = 0.55, pose = pose({ -12, 4, 0, 0, -0.05, 0 }, { 18, 6, 10 }, { 60, 18, -46, -0.15, 0.05, 0 }, { 8, 0, -5 }) },
		{ t = 0.9, pose = pose({ -3, 3, 0 }, { 0, 4, 12 }, { 56, 16, -44, -0.15, 0.05, 0 }, { 5, 0, -4 }) },
		{ t = 1.15, pose = chest },
		{ t = 1.7, pose = rest },
	} }, rig)

	made.Offended = B.act("Offended", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.14, pose = pose({ 12, 0, 0, 0, 0, 0.2 }, { -16 }, { 30, 0, 22 }, { 30, 0, -22 }) },
		{ t = 0.6, pose = pose({ 6, -4, 3 }, { -8, 0, 8 }, { 48, 10, 42 }, { 48, -10, -42 }) },
		{ t = 0.82, pose = pose({ 5, 4, -3 }, { -6, 0, -8 }, { 52, 10, 46 }, { 50, -10, -44 }) },
		{ t = 1.05, pose = pose({ -5, 10, 0 }, { 6, 6, 0 }, { 88, -8, -6 }, { 8, 0, -8 }) },
		{ t = 1.3, pose = pose({ -6, 10, 0 }, { 8, 6, 0 }, { 82, -8, -6 }, { 8, 0, -8 }) },
		{ t = 1.45, pose = pose({ -5, 10, 0 }, { 6, 6, 0 }, { 90, -8, -6 }, { 8, 0, -8 }) },
		{ t = 2.0, pose = rest },
	} }, rig)

	local shield = pose({ -16, 18, 0, 0, -0.45, 0.35 }, { 22, -18, 0 }, { 128, -10, -34 }, { 116, 10, 40 })
	made.Cower = B.act("Cower", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.13, pose = shield },
		{ t = 0.5, pose = pose({ -18, 20, 2, 0, -0.5, 0.35 }, { 24, -20, 2 }, { 126, -10, -32 }, { 118, 10, 38 }) },
		{ t = 0.85, pose = pose({ -15, 17, -2, 0, -0.45, 0.35 }, { 20, -16, -2 }, { 130, -10, -36 }, { 114, 10, 42 }) },
		{ t = 1.15, pose = shield },
		{ t = 1.7, pose = rest },
	} }, rig)

	local away = pose({ 0, -12, 0 }, { -6, -32, 0 }, { 70, 0, -12 }, { 2, 0, -3 })
	made.Dismiss = B.act("Dismiss", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.25, pose = away },
		{ t = 0.45, pose = pose({ 0, -12, 0 }, { -6, -34, 0 }, { 58, 0, 28 }, { 2, 0, -3 }) },
		{ t = 0.65, pose = pose({ 0, -12, 0 }, { -6, -34, 0 }, { 70, 0, -10 }, { 2, 0, -3 }) },
		{ t = 0.85, pose = pose({ 0, -13, 0 }, { -8, -36, 0 }, { 56, 0, 30 }, { 2, 0, -3 }) },
		{ t = 1.4, pose = rest },
	} }, rig)

	return made
end
