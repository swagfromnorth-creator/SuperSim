local tag = "Destroyable"

return {
	tag = tag,
	default_voxel_handler = function(part : BasePart)
		part:Destroy()
	end,
	is_processable = function(part : BasePart) : boolean
		if not part:IsA("Part") then return end
		if not part:HasTag(tag) then return false end
		
		return true
	end,
	physic = true, -- remainder this is buggy and a ground need a tag called "Ground"
	greedy_mesh = true,-- recommand enabled this
}