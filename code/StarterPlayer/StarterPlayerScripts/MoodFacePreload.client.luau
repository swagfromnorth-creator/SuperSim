--!strict
-- Loads every face early so heads never flash blank when a mood changes.
local ContentProvider = game:GetService("ContentProvider")
local Faces = require(game:GetService("ReplicatedStorage"):WaitForChild("MoodsValue"):WaitForChild("Faces")) :: any

local content = {}
for _, levels in Faces do
	for _, level in levels do
		for _, face in level do
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = face.mesh
			mesh.TextureId = face.texture
			table.insert(content, mesh)
		end
	end
end
ContentProvider:PreloadAsync(content)
