--!strict
-- What a body can be knocked through, shared by server and client.
-- TOUGH: how hard something has to hit it to break it (roughly studs per
-- second). Anything not listed only cracks.
local CollectionService = game:GetService("CollectionService")

local Walls = {}
Walls.TOUGH = {
	Glass = 8, WoodPlanks = 26, Wood = 26, Plaster = 26, SmoothPlastic = 32,
	Brick = 48, Limestone = 56, Concrete = 58, Granite = 64,
} :: { [string]: number }

function Walls.breaks(part: BasePart, force: number): boolean
	local tough = Walls.TOUGH[part.Material.Name]
	return tough ~= nil and force >= tough and CollectionService:HasTag(part, "Destroyable") and not CollectionService:HasTag(part, "Ground")
end

-- On the player's own screen: go through while the server is still breaking it.
function Walls.letThrough(point: Vector3, radius: number)
	for _, part in workspace:GetPartBoundsInRadius(point, radius) do
		if part.CanCollide and CollectionService:HasTag(part, "Destroyable") and not CollectionService:HasTag(part, "Ground") then
			part.CanCollide = false
			task.delay(1.2, function()
				if part.Parent then
					part.CanCollide = true
				end
			end)
		end
	end
end

return Walls
