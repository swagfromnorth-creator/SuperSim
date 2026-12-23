--!strict
-- Studio tool: pieces for building districts. The game never runs this.

local Kit = {}

local GROUND = 0.6 -- top of the sidewalks
local STOREY = 11

function Kit.part(parent: Instance, name: string, size: Vector3, at: any, color: string, material: Enum.Material?, props: any?): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = if typeof(at) == "CFrame" then at else CFrame.new(at)
	part.Color = Color3.fromHex(color)
	part.Material = material or Enum.Material.SmoothPlastic
	for key, value in props or {} do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

function Kit.text(part: BasePart, face: Enum.NormalId, text: string, color: string, font: Enum.Font?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.4
	gui.MaxDistance = 300
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.8)
	label.Position = UDim2.fromScale(0.03, 0.1)
	label.BackgroundTransparency = 1
	label.Font = font or Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex(color)
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

-- Walls with windows. Window strips wrap the whole building and brick piers
-- cut through them, so a tower costs about 25 parts instead of thousands.
function Kit.facade(parent: Instance, center: Vector3, width: number, depth: number, bottom: number, top: number, brick: string, trim: string)
	local height = top - bottom
	local middle = Vector3.new(center.X, (top + bottom) / 2, center.Z)
	local material = Enum.Material.Brick
	Kit.part(parent, "Walls", Vector3.new(width, height, depth), middle, brick, material)
	local storeys = math.max(math.floor(height / STOREY), 1)
	local each = height / storeys
	for i = 1, storeys do
		local y = bottom + each * (i - 0.45)
		Kit.part(parent, "Windows", Vector3.new(width + 0.3, each * 0.5, depth + 0.3), Vector3.new(center.X, y, center.Z), "3b4a57", Enum.Material.SmoothPlastic, { Reflectance = 0.12 })
		Kit.part(parent, "Sill", Vector3.new(width + 1.1, 0.4, depth + 1.1), Vector3.new(center.X, y - each * 0.25, center.Z), trim, Enum.Material.Concrete)
	end
	local function piers(length: number, place: (number) -> (Vector3, Vector3))
		local count = math.max(math.round(length / 11), 2)
		for i = 1, count - 1 do -- the corners are separate, or they would cover a whole side
			local size, at = place(-length / 2 + length * i / count)
			Kit.part(parent, "Pier", size, at, brick, material)
		end
	end
	piers(width - 3.2, function(x) return Vector3.new(4, height, depth + 0.8), middle + Vector3.new(x, 0, 0) end)
	piers(depth - 3.2, function(z) return Vector3.new(width + 0.8, height, 4), middle + Vector3.new(0, 0, z) end)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Kit.part(parent, "Corner", Vector3.new(4, height, 4), middle + Vector3.new(sx * (width / 2 - 1.6), 0, sz * (depth / 2 - 1.6)), brick, material)
		end
	end
	Kit.part(parent, "Cornice", Vector3.new(width + 2.4, 1.4, depth + 2.4), Vector3.new(center.X, top, center.Z), trim, Enum.Material.Concrete)
end

-- A room you can walk into, with its door in the middle of the front (+Z) wall.
-- The windows are covered: people are placed inside while nobody can see.
function Kit.room(parent: Instance, name: string, x: number, front: number, width: number, depth: number, look: any, door: BasePart): Model
	local model = Instance.new("Model")
	model.Name = name
	local z = front - depth / 2
	local low, high = GROUND, 14.6
	local tall = high - low
	local y = (low + high) / 2
	local wall, material = look.wall, look.wallMaterial or Enum.Material.SmoothPlastic
	Kit.part(model, "Floor", Vector3.new(width, 0.2, depth), Vector3.new(x, 0.7, z), look.floor, look.floorMaterial)
	Kit.part(model, "WallBack", Vector3.new(width, tall, 1), Vector3.new(x, y, front - depth + 0.5), wall, material)
	Kit.part(model, "WallLeft", Vector3.new(1, tall, depth), Vector3.new(x - width / 2 + 0.5, y, z), wall, material)
	Kit.part(model, "WallRight", Vector3.new(1, tall, depth), Vector3.new(x + width / 2 - 0.5, y, z), wall, material)
	for _, s in { -1, 1 } do
		Kit.part(model, "Outside", Vector3.new(0.3, tall, depth), Vector3.new(x + s * (width / 2 + 0.1), y, z), look.brick, Enum.Material.Brick)
	end
	Kit.part(model, "Outside", Vector3.new(width, tall, 0.3), Vector3.new(x, y, front - depth - 0.1), look.brick, Enum.Material.Brick)
	local side = (width - 8) / 2
	for _, s in { -1, 1 } do
		local sx = x + s * (4 + side / 2)
		Kit.part(model, "WallFront", Vector3.new(side, tall, 0.6), Vector3.new(sx, y, front - 0.7), wall, material)
		Kit.part(model, "Front", Vector3.new(side, tall, 0.6), Vector3.new(sx, y, front - 0.1), look.brick, Enum.Material.Brick)
		Kit.part(model, "CoveredWindow", Vector3.new(side - 4, 5.4, 0.2), Vector3.new(sx, 6.9, front + 0.25), look.window or "a9854f", Enum.Material.Neon)
		for _, bar in { -0.5, 0, 0.5 } do
			Kit.part(model, "WindowBar", Vector3.new(0.3, 5.8, 0.3), Vector3.new(sx + bar * (side - 4), 6.9, front + 0.35), look.trim, Enum.Material.Wood)
		end
		for _, edge in { -1, 1 } do
			Kit.part(model, "WindowFrame", Vector3.new(side - 3.4, 0.4, 0.6), Vector3.new(sx, 6.9 + edge * 2.8, front + 0.4), look.trim, Enum.Material.Wood)
		end
	end
	Kit.part(model, "WallOverDoor", Vector3.new(8, high - 9.7, 1.2), Vector3.new(x, (high + 9.7) / 2, front - 0.4), look.brick, Enum.Material.Brick)
	local panel = door:Clone()
	panel.CFrame = CFrame.new(x, 5.2, front - 0.5) * door.CFrame.Rotation
	panel.Color = Color3.fromHex(look.door or look.trim)
	panel.Material = Enum.Material.Wood
	panel.Parent = model
	Kit.part(model, "Ceiling", Vector3.new(width, 1, depth), Vector3.new(x, high + 0.5, z), look.ceiling or "d8d2c6")
	for i = 1, look.lamps or 1 do
		local lamp = Kit.part(model, "CeilingLamp", Vector3.new(6, 0.3, 2), Vector3.new(x + width * (i / ((look.lamps or 1) + 1) - 0.5), high - 0.15, z), "fff1d6", Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color = 30, look.bright or 1, Color3.fromHex(look.light or "ffe9c7")
		light.Parent = lamp
	end
	model.Parent = parent
	return model
end

-- Where someone stands (a floor position and the way they face).
function Kit.spot(part: BasePart, name: string, position: Vector3, degrees: number)
	local spot = Instance.new("Attachment")
	spot.Name = name
	spot.Parent = part
	spot.WorldCFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(degrees), 0)
end

function Kit.prompt(parent: Instance, name: string, action: string, object: string, hold: number?, distance: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- E and Q are for people
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX -- X interacts on a controller
	prompt.HoldDuration = hold or 0
	prompt.MaxActivationDistance = distance or 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

return Kit
