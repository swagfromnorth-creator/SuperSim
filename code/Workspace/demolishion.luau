local subdivide_function = require(script.subdivide_function)
local physic = require(script.physic)
local mesh = require(script.mesh)
local config = require(script.config)

local demolishion = {}

local function get_depth(biggest_part : BasePart, voxel_size : number) : number
	local size = biggest_part.Size
	local max_size = math.max(size.X, size.Y, size.Z)

	local depth = 0
	while max_size > voxel_size do
		max_size = max_size / 2
		depth = depth + 1
	end

	return depth
end


function demolishion.Destroy(hitbox,voxel_size,voxel_hanlder)
	--// Init
	voxel_hanlder = voxel_hanlder or config.default_voxel_handler
	local feed = {}
	local parts = workspace:GetPartsInPart(hitbox)
	if #parts == 0 then return end
	
	table.sort(parts, function(part_a, part_b) 
		return (part_a.size.x * part_a.size.y * part_a.size.z) > (part_b.size.x * part_b.size.y * part_b.size.z) 
	end)
	
	-- calurate depth to make dymanic octree (idk if help with performance but ehh idc)
	local depth = 7 + #parts + get_depth(parts[1],voxel_size)
	
	for i = 1,depth do
		if #parts == 0 then break end

		for _,part in pairs(parts) do
			if config.is_processable(part) then
				local size_x, size_y, size_z = part.Size.X,part.Size.Y,part.Size.Z
				local divide = subdivide_function[(math.max(size_x, size_y, size_z) > 2 * math.min(size_x, size_y, size_z)) and 2 or 1](part,voxel_size)
				if divide then
					for _,data in pairs(divide) do
						local clone = part:Clone()
						clone.CFrame = data.CFrame
						clone.Size = data.Size
						clone.Parent = workspace
						
						table.insert(feed,clone)
					end

					part:Destroy()
				else
					
					local i = table.find(feed,part)
					if i then
						table.remove(feed,i)
					end
					
					part:RemoveTag(config.tag)
					voxel_hanlder(part)
				end
			end
		end
		
		parts = workspace:GetPartsInPart(hitbox)
	end
	
	if config.greedy_mesh then
		feed = mesh:MergeParts(feed)
	end
	
	if config.physic then
		task.spawn(function()
			physic.process(feed,hitbox)
		end)
	end
end

return demolishion
