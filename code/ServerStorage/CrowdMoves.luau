--!strict
-- Studio tool: people under a low flyer. The game never runs this.
--   DuckHat     drop into a crouch with both hands on the head, peek up, stand
--   WindBrace   an arm up against the gust, a hand holding the hat, then straighten
return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local made: { [string]: KeyframeSequence } = {}
	local function P(torso: any, head: any, right: any, left: any): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left }
	end
	local function F(rx, rz, lx, lz): any
		return { ["Right Leg"] = { rx, rz, 0 }, ["Left Leg"] = { lx, lz, 0 } }
	end
	local stand = P({ 0, 0, 0, 0, 0, 0 }, { 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 })
	made.DuckHat = B.act("DuckHat", { priority = Enum.AnimationPriority.Action2, frames = {
		{ t = 0, stand = 1, feet = F(0.5, 0, -0.5, 0), pose = stand },
		{ t = 0.14, pose = P({ -30, 6, 0, 0, -0.55, -0.1 }, { -18, 0 }, { 110, 0, -10 }, { 104, 0, 10 }), feet = F(0.6, 0.2, -0.6, -0.4) },
		{ t = 0.26, pose = P({ -52, 8, 3, 0, -1.05, -0.15 }, { -26, 4 }, { 158, 0, -26 }, { 154, 0, 26 }), feet = F(0.7, 0.35, -0.7, -0.65) },
		{ t = 0.7, pose = P({ -50, 6, 2, 0, -1.0, -0.15 }, { -22, -6 }, { 158, 0, -26 }, { 154, 0, 26 }) },
		{ t = 1.0, pose = P({ -36, 0, 0, 0, -0.75, -0.1 }, { 24, -18 }, { 160, 0, -24 }, { 150, 0, 22 }) },
		{ t = 1.35, pose = P({ -12, -4, 0, 0, -0.25, 0 }, { 26, 14 }, { 164, 0, -22 }, { 40, 0, -6 }) },
		{ t = 1.7, pose = P({ -2, 0, 0, 0, -0.04, 0 }, { 14, 10 }, { 100, 0, -10 }, { 6, 0, -4 }), feet = F(0.5, 0, -0.5, 0) },
		{ t = 2, pose = stand },
	} }, rig)
	made.WindBrace = B.act("WindBrace", { priority = Enum.AnimationPriority.Action2, frames = {
		{ t = 0, stand = 1, feet = F(0.5, 0, -0.5, 0), pose = stand },
		{ t = 0.18, pose = P({ -8, 14, 0, 0, -0.12, 0.05 }, { -14, -16 }, { 158, 0, -22 }, { 96, 30, 0 }), feet = F(0.55, 0.5, -0.6, -0.5) },
		{ t = 0.34, pose = P({ -20, 20, -4, 0, -0.3, 0 }, { -20, -22 }, { 162, 0, -26 }, { 112, 44, 0 }), feet = F(0.55, 0.75, -0.6, -0.65) },
		{ t = 0.55, pose = P({ -16, 16, -2, 0, -0.25, 0 }, { -16, -18 }, { 162, 0, -26 }, { 108, 40, 0 }) },
		{ t = 0.8, pose = P({ -19, 20, -4, 0, -0.29, 0 }, { -19, -22 }, { 162, 0, -26 }, { 112, 44, 0 }) },
		{ t = 1.1, pose = P({ -6, 6, 0, 0, -0.1, 0 }, { 12, 8 }, { 164, 0, -24 }, { 40, 12, 0 }), feet = F(0.5, 0.4, -0.55, -0.3) },
		{ t = 1.5, pose = P({ 0, 0, 0, 0, 0, 0 }, { 8, 12 }, { 60, 0, -6 }, { 4, 0, 0 }), feet = F(0.5, 0, -0.5, 0) },
		{ t = 1.7, pose = stand },
	} }, rig)
	return made
end
