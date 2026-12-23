-- Studio tool: lays a move's key moments side by side, high above the city.
local COLORS = { A = Color3.fromRGB(70, 120, 220), B = Color3.fromRGB(225, 120, 60) }
local SIZE = { Torso = Vector3.new(2, 2, 1), Head = Vector3.new(1.2, 1.2, 1.2) }
local Preview = {}
function Preview.clear()
	local f = workspace.CurrentCamera:FindFirstChild("MovePreview")
	if f then f:Destroy() end
end
-- rows = { { times = {...}, a = partsFn, b = partsFn? } }, side view
function Preview.show(rows, across, spacing)
	Preview.clear()
	local folder = Instance.new("Folder") folder.Name = "MovePreview" folder.Parent = workspace.CurrentCamera
	local function block(cf, size, color)
		local part = Instance.new("Part") part.Anchored = true part.CanCollide = false part.Size = size part.Color = color part.CFrame = cf part.TopSurface = Enum.SurfaceType.Smooth part.Parent = folder
		return part
	end
	local function person(parts, root, color)
		for name, cf in parts do
			local c = name == "Head" and Color3.fromRGB(240, 205, 160) or name:find("Arm") and color:Lerp(Color3.new(1, 1, 1), 0.45) or name:find("Leg") and color:Lerp(Color3.new(0, 0, 0), 0.5) or color
			if name:find("Right") then c = c:Lerp(Color3.new(0, 0, 0), 0.22) end
			block(root * cf, SIZE[name] or Vector3.new(1, 2, 1), c)
			if name == "Head" then block(root * cf * CFrame.new(0, 0.1, -0.62), Vector3.new(0.8, 0.25, 0.1), Color3.new(0, 0, 0)) end
		end
	end
	local widest = 0
	for r, row in rows do
		for i, t in row.times do
			local origin = CFrame.new((i - 1) * spacing, 2000 - (r - 1) * 9, 0) * CFrame.Angles(0, -math.pi / 2, 0) -- faces +X
			person(row.a(t), origin, COLORS.A)
			if row.b then person(row.b(t), origin * across, COLORS.B) end
			block(origin * CFrame.new(0, -3.1, -1.5), Vector3.new(3.5, 0.2, spacing - 0.6), Color3.fromRGB(120, 130, 120))
		end
		widest = math.max(widest, #row.times)
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable cam.FieldOfView = 25
	local mid = Vector3.new((widest - 1) * spacing / 2 + 1.5, 2000 - (#rows - 1) * 4.5 - 0.3, 0)
	local w, h = widest * spacing + 1, #rows * 9
	local aspect = cam.ViewportSize.X / cam.ViewportSize.Y
	local d = math.max(h, w / aspect) / 2 / math.tan(math.rad(12.5))
	cam.CFrame = CFrame.lookAt(mid + Vector3.new(0, d * 0.12, d), mid)
end
return Preview
