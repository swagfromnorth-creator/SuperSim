-- Studio tool (playtest, server side): rows of frozen citizens, one per moment of a clip, props in hand.
-- require(game.ServerStorage.PoseSheet)({ { clip="LSweep", props={"Broom"}, times={0,0.6,1.2} }, ... })
-- returns the sheet's centre and size; point a client camera at it. require(...).clear() removes it.
local Pose = require(game.ServerStorage.LivingPose:Clone())
local Sheet = {}
local Y = 600
local STEP, ROWH = 6.5, 9
function Sheet.clear() Pose.clear() end
return setmetatable(Sheet, { __call = function(_, rows, look)
	Pose.clear()
	local widest = 0
	for r, row in rows do
		widest = math.max(widest, #row.times)
		for i, t in row.times do
			local rig = Pose.rig(row.look or look or "npc:4", CFrame.new((i - 1) * STEP, Y + 3.09 - (r - 1) * ROWH, 0))
			if row.clip then Pose.apply(rig, row.clip, t) end
			if row.arms then Pose.apply(rig, row.arms, t) end
			for _, p in row.props or {} do Pose.hold(rig, p) end
			local f = Instance.new("Part") f.Anchored = true f.CanCollide = false f.Size = Vector3.new(5, 0.2, 5) f.Color = Color3.fromRGB(120, 130, 120)
			f.CFrame = CFrame.new((i - 1) * STEP, Y - (r - 1) * ROWH, 0) f.Parent = rig.Parent
		end
	end
	local centre = Vector3.new((widest - 1) * STEP / 2, Y + 1.5 - (#rows - 1) * ROWH / 2, 0)
	return { centre = centre, w = widest * STEP, h = #rows * ROWH }
end })
