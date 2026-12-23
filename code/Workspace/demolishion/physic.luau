local config = require(script.Parent.config)
local runservice = game:GetService("RunService")
local physic = {}

local OFFSET_SIZE = Vector3.new(0.001,0.001,0.001)
local visited = {}
local stack = {}

local function weld(part_1,part_2)
	if part_2:HasTag("Ground") and not part_1:HasTag("Ground") then
		part_1, part_2 = part_2, part_1
	end
	
	visited[part_1] = visited[part_1] or {}
	visited[part_2] = visited[part_2] or {}
	
	if visited[part_1][part_2] and visited[part_2][part_1] then
		return
	end
	
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part_1
	weld.Part1 = part_2
	weld.Parent = part_1
	
	visited[part_1][part_2] = true
	visited[part_2][part_1] = true
end

function physic.process(feed : {BasePart},ignore : BasePart)
	local to_process = {}
	local already_process = {}
	
	local function recursive(part)
		if already_process[part] then return end
		if not part:HasTag(config.tag) or part:HasTag("Ground") then return end
		table.insert(stack,part)
		already_process[part] = true
		
		local bounding_box = workspace:GetPartBoundsInBox(part.CFrame,part.Size + OFFSET_SIZE)

		for _,neighbor in pairs(bounding_box) do
			if neighbor:HasTag(config.tag) and neighbor ~= ignore and neighbor ~= part then
				table.insert(to_process,part)
				table.insert(to_process,neighbor)
				table.insert(stack,neighbor)

				weld(part,neighbor)
				recursive(neighbor)
			end
		end
	end
	
	if #feed > 0 then
		recursive(feed[1])
	end
	-- idk if sort help or smth
	--table.sort(to_process, function(a, b)
	--	return a.Position.Y < b.Position.Y
	--end)
	
	for _,v in pairs(to_process) do
		if not v:HasTag("Ground") then
			v.Anchored = false
		end
	end
end

runservice.PreSimulation:Connect(function()
	for i = 1,100 do
		local part = table.remove(stack,1) :: BasePart

		if part and not part:HasTag("Ground") then
			local bounding_box = workspace:GetPartBoundsInBox(part.CFrame,part.Size + OFFSET_SIZE)
			local origin = part.Position + Vector3.new(0, part.Size.Y / 2, 0)
			local direction = Vector3.new(0, -part.Size.Y, 0)

			local rayParams = RaycastParams.new()
			rayParams.FilterDescendantsInstances = {part}
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.IgnoreWater = true

			local rayResult = workspace:Raycast(origin, direction, rayParams)
			if #bounding_box < 2 and not rayResult then
				part:RemoveTag(config.tag)
				part.Anchored = false

				for _,v in pairs(part:GetDescendants()) do
					if v:IsA("WeldConstraint") then
						v:Destroy()
					end
				end
			end
		end
	end
end)

return physic
