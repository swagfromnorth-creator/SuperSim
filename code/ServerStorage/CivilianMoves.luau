--!strict
-- Studio tool: the poses for everyday city life.
-- The game never runs this. MoveBuilder turns it into animations.
-- Loops (while they're doing something):
--   Phone   looking down at their phone, both hands
--   Window  hands behind their back, looking in a shop window
--   Watch   arms crossed, watching something happen
--   Film    holding their phone up to film something
--   Talk    talking with their hands, in a chat
--   Whisper leaning in, hand by their mouth, gossiping
-- Once:
--   Wave     arm only, so it works while walking
--   Wary     steps back, palms out ("whoa, personal space")
--   Startled jumps, arms up
--   Point    points at something ("look!")
--   Laugh    leans back laughing
--   Nod      nods along
--   Shh      finger to their lips

return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local feet = { ["Right Leg"] = { 0.62, 0.05, 0 }, ["Left Leg"] = { -0.62, -0.05, 0 } }
	local function pose(torso: { number }, head: { number }, right: { number }, left: { number }): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left, ["Right Leg"] = {}, ["Left Leg"] = {} }
	end
	local rest = pose({ 0, 0, 0 }, { 0 }, { 2, 0, 3 }, { 2, 0, -3 })
	local made: any = {}

	------------------------------------------------------------------ loops
	local phoneA = pose({ -4, 0, 0 }, { 28, 0, 0 }, { 66, 0, -24, 0.05, 0, 0 }, { 62, 0, 26, -0.05, 0, 0 })
	made.Phone = B.act("Phone", { loop = true, frames = {
		{ t = 0, pose = phoneA, stand = 1, feet = feet },
		{ t = 1.6, pose = pose({ -5, 2, 1 }, { 30, 4, 2 }, { 68, 0, -24, 0.05, 0, 0 }, { 63, 0, 26, -0.05, 0, 0 }) },
		{ t = 2.4, pose = pose({ -4, 1, 0 }, { 26, 2, 0 }, { 70, 0, -22, 0.05, 0, 0 }, { 62, 0, 26, -0.05, 0, 0 }) },
		{ t = 4.0, pose = phoneA },
	} }, rig)

	local windowA = pose({ -7, 0, 0 }, { 8, 0, 0 }, { -26, 0, -20 }, { -26, 0, 20 })
	made.Window = B.act("Window", { loop = true, frames = {
		{ t = 0, pose = windowA, stand = 1, feet = feet },
		{ t = 1.8, pose = pose({ -8, 4, 0 }, { 10, 16, 0 }, { -27, 0, -20 }, { -25, 0, 20 }) },
		{ t = 3.0, pose = pose({ -8, 3, 0 }, { 6, 12, 0 }, { -26, 0, -20 }, { -26, 0, 20 }) },
		{ t = 4.6, pose = pose({ -7, -4, 0 }, { 10, -14, 0 }, { -25, 0, -20 }, { -27, 0, 20 }) },
		{ t = 6.0, pose = windowA },
	} }, rig)

	local crossed = pose({ 3, 0, 0 }, { -2, 0, 0 }, { 72, 0, -46, 0, 0.05, -0.1 }, { 70, 0, 48, 0, 0.1, -0.15 })
	made.Watch = B.act("Watch", { loop = true, frames = {
		{ t = 0, pose = crossed, stand = 1, feet = feet },
		{ t = 1.5, pose = pose({ 3, 3, 2, 0.05, 0, 0 }, { 0, 8, 3 }, { 72, 0, -46, 0, 0.05, -0.1 }, { 70, 0, 48, 0, 0.1, -0.15 }) },
		{ t = 3.2, pose = pose({ 3, -3, -2, -0.05, 0, 0 }, { -3, -6, -3 }, { 73, 0, -46, 0, 0.05, -0.1 }, { 70, 0, 48, 0, 0.1, -0.15 }) },
		{ t = 4.6, pose = crossed },
	} }, rig)

	local filmA = pose({ 2, 0, 0 }, { -3, 0, 0 }, { 96, 0, -14 }, { 30, 0, 14 })
	made.Film = B.act("Film", { loop = true, frames = {
		{ t = 0, pose = filmA, stand = 1, feet = feet },
		{ t = 1.2, pose = pose({ 2, 4, 0 }, { -3, 5, 0 }, { 97, 4, -12 }, { 30, 0, 14 }) },
		{ t = 2.4, pose = pose({ 2, -4, 0 }, { -2, -5, 0 }, { 95, -4, -15 }, { 31, 0, 14 }) },
		{ t = 3.6, pose = filmA },
	} }, rig)

	local talkA = pose({ 0, 3, 0 }, { 2, 4, 2 }, { 34, 0, 10 }, { 18, 0, -6 })
	made.Talk = B.act("Talk", { loop = true, frames = {
		{ t = 0, pose = talkA, stand = 1, feet = feet },
		{ t = 0.5, pose = pose({ 1, 5, 0 }, { 6, 6, 4 }, { 52, 14, 22 }, { 26, 0, -10 }) },
		{ t = 1.0, pose = pose({ 0, 0, 0 }, { 0, 0, 0 }, { 30, 0, 8 }, { 44, -12, -22 }) },
		{ t = 1.5, pose = pose({ 1, -4, 0 }, { 5, -4, -3 }, { 40, 6, 16 }, { 50, -14, -26 }) },
		{ t = 2.0, pose = pose({ 0, -2, 0 }, { 2, -2, 0 }, { 46, 10, 24 }, { 22, 0, -8 }) },
		{ t = 2.6, pose = talkA },
	} }, rig)

	local whisperA = pose({ -12, 12, 0, 0, -0.1, -0.15 }, { 6, 14, 6 }, { 92, 0, -44, 0, 0.15, 0 }, { 8, 0, -5 })
	made.Whisper = B.act("Whisper", { loop = true, frames = {
		{ t = 0, pose = whisperA, stand = 1, feet = feet },
		{ t = 1.0, pose = pose({ -13, 14, 1, 0, -0.12, -0.15 }, { 9, 16, 7 }, { 94, 0, -44, 0, 0.15, 0 }, { 9, 0, -5 }) },
		{ t = 2.2, pose = whisperA },
	} }, rig)

	------------------------------------------------------------------ once
	made.Wary = B.act("Wary", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.2, pose = pose({ 9, 0, 0, 0, 0, 0.3 }, { -10, 0, 0 }, { 58, 0, 16 }, { 58, 0, -16 }) },
		{ t = 0.75, pose = pose({ 6, 0, 0, 0, 0, 0.2 }, { -6, 0, 6 }, { 54, 0, 18 }, { 54, 0, -18 }) },
		{ t = 1.3, pose = rest },
	} }, rig)

	made.Startled = B.act("Startled", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.09, pose = pose({ 14, 0, 0, 0, 0.25, 0.25 }, { -16, 0, 0 }, { 44, 0, 42 }, { 44, 0, -42 }) },
		{ t = 0.35, pose = pose({ 9, 0, 0, 0, 0, 0.2 }, { -8, 0, 0 }, { 50, 0, 30 }, { 50, 0, -30 }) },
		{ t = 0.6, pose = pose({ 5, 0, 0, 0, 0, 0.1 }, { -4, 0, 0 }, { 30, 0, 14 }, { 30, 0, -14 }) },
		{ t = 1.1, pose = rest },
	} }, rig)

	local pointA = pose({ -3, 8, 0 }, { -4, 4, 0 }, { 92, -6, -4 }, { 6, 0, -4 })
	made.Point = B.act("Point", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.22, pose = pointA },
		{ t = 0.45, pose = pose({ -4, 8, 0 }, { -2, 4, 0 }, { 86, -6, -4 }, { 6, 0, -4 }) },
		{ t = 0.65, pose = pointA },
		{ t = 1.0, pose = pointA },
		{ t = 1.45, pose = rest },
	} }, rig)

	local laughA = pose({ 13, 0, 0 }, { -18, 0, 0 }, { 40, 0, -34 }, { 12, 0, -10 })
	local laughB = pose({ 10, 0, 0, 0, -0.06, 0 }, { -12, 0, 0 }, { 42, 0, -36 }, { 10, 0, -10 })
	made.Laugh = B.act("Laugh", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.22, pose = laughA },
		{ t = 0.36, pose = laughB },
		{ t = 0.5, pose = laughA },
		{ t = 0.64, pose = laughB },
		{ t = 0.8, pose = laughA },
		{ t = 1.0, pose = pose({ -6, 0, 0 }, { 10, 0, 0 }, { 30, 0, -24 }, { 8, 0, -8 }) },
		{ t = 1.5, pose = rest },
	} }, rig)

	made.Nod = B.act("Nod", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.18, pose = pose({ -2, 0, 0 }, { 16, 0, 0 }, { 2, 0, 3 }, { 2, 0, -3 }) },
		{ t = 0.36, pose = pose({ 0, 0, 0 }, { -2, 0, 0 }, { 2, 0, 3 }, { 2, 0, -3 }) },
		{ t = 0.54, pose = pose({ -2, 0, 0 }, { 14, 0, 0 }, { 2, 0, 3 }, { 2, 0, -3 }) },
		{ t = 0.9, pose = rest },
	} }, rig)

	local shhA = pose({ -4, 0, 0 }, { -2, 0, 0 }, { 128, 0, -36 }, { 4, 0, -4 })
	made.Shh = B.act("Shh", { frames = {
		{ t = 0, pose = rest, stand = 1, feet = feet },
		{ t = 0.25, pose = shhA },
		{ t = 0.9, pose = pose({ -5, 0, 0 }, { 0, 0, 0 }, { 127, 0, -36 }, { 4, 0, -4 }) },
		{ t = 1.4, pose = rest },
	} }, rig)

	-- Arm only: the legs keep walking.
	local function arm(right: { number }): any
		return { Torso = {}, Head = { -4, 0, 0 }, ["Right Arm"] = right }
	end
	made.Wave = B.build("Wave", { frames = {
		{ t = 0, name = "W0", free = true, pose = arm({ 2, 0, 3 }) },
		{ t = 0.25, name = "W1", free = true, pose = arm({ 10, 0, 150 }) },
		{ t = 0.45, name = "W2", free = true, pose = arm({ 10, 0, 168 }) },
		{ t = 0.65, name = "W3", free = true, pose = arm({ 10, 0, 144 }) },
		{ t = 0.85, name = "W4", free = true, pose = arm({ 10, 0, 166 }) },
		{ t = 1.25, name = "W5", free = true, pose = arm({ 2, 0, 3 }) },
	} }, rig)
	for _, item in made.Wave:GetDescendants() do
		if item:IsA("Pose") and item.Name ~= "Right Arm" and item.Name ~= "Head" then
			item.Weight = 0
		end
	end
	return made
end
