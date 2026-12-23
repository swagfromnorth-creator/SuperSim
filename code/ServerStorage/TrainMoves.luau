--!strict
-- Studio tool: the poses for training and everyday life.
-- The game never runs this. MoveBuilder turns it into animations.

return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local feet = { ["Right Leg"] = { 0.7, 0.05, 0 }, ["Left Leg"] = { -0.7, 0.05, 0 } }
	local function pose(torso: { number }, arms: number, head: number): any
		return { Torso = torso, Head = { head }, ["Right Arm"] = { arms }, ["Left Arm"] = { arms }, ["Right Leg"] = {}, ["Left Leg"] = {} }
	end
	local hips = pose({ -3, 0, 0, 0, 0, 0 }, 24, 2)
	local low = pose({ -40, 0, 0, 0, -0.75, 0.55 }, 46, 26)
	local chest = pose({ 7, 0, 0, 0, -0.15, -0.05 }, 108, -2)
	local top = pose({ 1, 0, 0, 0, 0, 0 }, 177, 8)

	local made: any = {}
	made.Lift = B.act("Lift", { frames = {
		{ t = 0, pose = hips, stand = 1, feet = feet },
		{ t = 0.18, pose = low },
		{ t = 0.4, pose = chest },
		{ t = 0.58, pose = top },
		{ t = 0.84, pose = top },
		{ t = 1.1, pose = hips },
	} }, rig)
	-- Gets it halfway, shakes, and has to let it down.
	made.LiftFail = B.act("LiftFail", { frames = {
		{ t = 0, pose = hips, stand = 1, feet = feet },
		{ t = 0.18, pose = low },
		{ t = 0.4, pose = pose({ 9, 0, 3, 0, -0.25, 0 }, 84, -6) },
		{ t = 0.52, pose = pose({ 12, 4, -5, 0.08, -0.3, 0 }, 92, -10) },
		{ t = 0.66, pose = pose({ 10, -4, 5, -0.08, -0.35, 0 }, 80, -8) },
		{ t = 0.88, pose = low },
		{ t = 1.1, pose = hips },
	} }, rig)
	made.LiftHold = B.act("LiftHold", { loop = true, frames = {
		{ t = 0, pose = hips, stand = 1, feet = feet },
		{ t = 0.9, pose = pose({ -4, 0, 0, 0, -0.06, 0 }, 25, 4) },
		{ t = 1.8, pose = hips },
	} }, rig)

	local lying: any = { Torso = { 90, 0, 0, 0, 0, 0 }, Head = { -8 }, ["Right Arm"] = { 10, 0, 9 }, ["Left Arm"] = { 10, 0, -9 }, ["Right Leg"] = { 0, 0, 3 }, ["Left Leg"] = { 0, 0, -3 } }
	local breath: any = table.clone(lying)
	breath.Torso, breath["Right Arm"], breath["Left Arm"] = { 90, 0, 0, 0, 0.07, 0 }, { 13, 0, 11 }, { 13, 0, -11 }
	made.Sleep = B.build("Sleep", { loop = true, frames = {
		{ t = 0, name = "Frame1", free = true, pose = lying }, { t = 1.4, name = "Frame2", free = true, pose = breath }, { t = 2.8, name = "Frame3", free = true, pose = lying },
	} }, rig)

	-- Only the arms: the legs keep walking.
	local hold: any = { Torso = {}, ["Right Arm"] = { 72, 0, -6, 0, -0.1, 0 }, ["Left Arm"] = { 72, 0, 6, 0, -0.1, 0 } }
	made.Carry = B.build("Carry", { loop = true, frames = { { t = 0, name = "Frame4", free = true, pose = hold }, { t = 1, name = "Frame5", free = true, pose = hold } } }, rig)
	for _, item in made.Carry:GetDescendants() do
		if item:IsA("Pose") and not string.find(item.Name, "Arm") then
			item.Weight = 0
		end
	end
	return made
end
