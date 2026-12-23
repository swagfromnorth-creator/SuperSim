--!strict
-- Knocks a round hole in whatever is breakable there (workspace.demolishion).
-- Used by flying (FlightSmash) and by bodies going through walls (FlowFightServer).
local demolishion = require(workspace:WaitForChild("demolishion")) :: any

local VOXEL = 2
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude

return function(position: Vector3, way: Vector3, radius: number, ignore: { Instance })
	-- Keep the hole above the floor: the foundations are what hold a damaged
	-- building up, and the module would break them too.
	local center = position + way.Unit
	ground.FilterDescendantsInstances = ignore
	local below = workspace:Raycast(position - way.Unit * 3, Vector3.new(0, -12, 0), ground)
	if below then
		center = Vector3.new(center.X, math.max(center.Y, below.Position.Y + radius + 0.6), center.Z)
	end
	local hitbox = Instance.new("Part")
	hitbox.Shape = Enum.PartType.Ball
	hitbox.Size = Vector3.one * radius * 2
	hitbox.Anchored, hitbox.CanCollide, hitbox.CanQuery, hitbox.CanTouch = true, false, false, false
	hitbox.Transparency = 1
	hitbox.CFrame = CFrame.new(center)
	hitbox.Parent = workspace
	local ok, err = pcall(demolishion.Destroy, hitbox, VOXEL)
	hitbox:Destroy()
	if not ok then
		warn("[Smash]", err)
	end
end
