-- shatterbox!!!

local localAxisVectors = { X = "RightVector", Y = "UpVector", Z = "ZVector" }

local function MOTS(Part : PartType, GridSize : number)
	local PartSize = Part.Size
	local Axis = {}

	for axis in pairs(localAxisVectors) do
		if PartSize[axis] * 0.5 < GridSize then continue end
		table.insert(Axis, axis)
	end

	if #Axis == 0 then return nil end

	local createdParts = { { CFrame = Part.CFrame, Size = PartSize } }
	local tmpParts = {}

	local ax,ay,az, la, size, hs, cframe, hla, ps
	for _, axis in pairs(Axis) do
		ax, ay, az = axis == "X", axis == "Y", axis == "Z"
		la = localAxisVectors[axis]

		for _, part in pairs(createdParts) do
			size = part.Size
			hs = size[axis] * 0.5
			cframe = part.CFrame
			hla = cframe[la] * 0.5 * hs
			ps = Vector3.new( (ax and hs or size.X) , (ay and hs or size.Y) , (az and hs or size.Z) )

			table.insert(tmpParts, { CFrame = cframe + hla, Size = ps })
			table.insert(tmpParts, { CFrame = cframe - hla, Size = ps }) 
		end

		createdParts = tmpParts
		tmpParts = {}
	end

	return createdParts
end


local function KDS(Part : PartType, GridSize : number)
	local PartSize = Part.Size
	local axis, maxSize

	for a in pairs(localAxisVectors) do
		local PartSizeAxis = PartSize[a]
		if PartSizeAxis * 0.5 < GridSize then continue end
		if axis and maxSize > PartSizeAxis then continue end
		axis, maxSize = a, PartSizeAxis
	end

	if not axis then return nil end

	local hs = PartSize[axis] * 0.5
	local cframe = Part.CFrame
	local hla = cframe[localAxisVectors[axis]] * 0.5 * hs

	local ps = Vector3.new(
		axis == "X" and hs or PartSize.X,
		axis == "Y" and hs or PartSize.Y,
		axis == "Z" and hs or PartSize.Z
	)

	return { { CFrame = cframe + hla, Size = ps }, { CFrame = cframe - hla, Size = ps } }
end

return {MOTS,KDS}