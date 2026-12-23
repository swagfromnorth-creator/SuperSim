--!strict
-- Client only: low-poly clouds above the city. Fly through one and it opens
-- around your path; it closes again once you've been gone a while.
-- start() is called once by StarterPlayerScripts.FlightControls.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Clouds = {}

local HOW_MANY = 26
local SPREAD = 1100 -- studs from the middle of the map
local LOWEST, HIGHEST = 235, 420 -- the tallest roof is about 171, the ceiling 600
local HOLE = 6.5 -- how wide open the tunnel is, from your path to its wall
local CLOSES_AFTER, CLOSES_AWAY = 22, 110 -- seconds, and studs you have to be away
local TOP, BELLY = Color3.fromRGB(246, 249, 253), Color3.fromRGB(196, 207, 224)

type Lump = { part: MeshPart, at: Vector3, r: number, size: Vector3, turn: CFrame, open: boolean }
type Cloud = { at: Vector3, reach: number, lumps: { Lump }, bits: { BasePart }, touched: number, broken: boolean }
local all: { Cloud } = {}
local random = Random.new(41) -- the same sky every time
local folder: Folder
local template: MeshPart

local function lumpPart(at: Vector3, size: Vector3, turn: CFrame, shade: number): MeshPart
	local part = template:Clone()
	part.Size = size
	part.CFrame = CFrame.new(at) * turn
	part.Color = BELLY:Lerp(TOP, shade)
	part.Parent = folder
	return part
end

local function build(at: Vector3, big: number)
	local cloud: Cloud = { at = at, reach = 0, lumps = {}, bits = {}, touched = 0, broken = false }
	local count = random:NextInteger(12, 17)
	local long = big * random:NextNumber(2, 2.9)
	local heading = CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
	for i = 1, count do
		local x = (i - 0.5) / count * 2 - 1
		local tall = 1 - math.abs(x) ^ 1.8 * 0.62 -- fat in the middle
		local r = big * tall * random:NextNumber(0.55, 0.85)
		local offset = heading * Vector3.new(x * long, r * 0.35 * random:NextNumber(0.2, 1.7), random:NextNumber(-0.7, 0.7) * big * tall)
		local place = at + offset
		local size = Vector3.new(r * 2, r * random:NextNumber(1.25, 1.6), r * 2)
		local turn = CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(0, 6.28), random:NextNumber(-0.3, 0.3))
		table.insert(cloud.lumps, { part = lumpPart(place, size, turn, math.clamp(0.45 + offset.Y / big, 0, 1)), at = place, r = r, size = size, turn = turn, open = false })
		cloud.reach = math.max(cloud.reach, offset.Magnitude + r)
	end
	table.insert(all, cloud)
end

local function mist(point: Vector3, way: Vector3, count: number, size: number, speed: number)
	local at = Instance.new("Attachment")
	at.Parent = workspace.Terrain
	at.WorldCFrame = CFrame.lookAlong(point, way, if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	for _, texture in { "rbxassetid://12565968570", "rbxassetid://248294226" } do -- sammycolletti8975, bruh_man015
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = texture
		e.EmissionDirection = Enum.NormalId.Front
		e.SpreadAngle = Vector2.new(55, 55)
		e.Speed, e.Drag = NumberRange.new(speed * 0.3, speed), 2.5
		e.Lifetime = NumberRange.new(0.8, 1.7)
		e.Size = NumberSequence.new(size * 0.5, size * 1.4)
		e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-30, 30)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
		e.LightInfluence = 0.3
		e.Parent = at
		e:Emit(count)
	end
	task.delay(1.9, at.Destroy, at)
end

local OUT = TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local BACK = TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

-- One lump, with your path going through or past it.
local function open(cloud: Cloud, lump: Lump, point: Vector3, way: Vector3)
	lump.open = true
	-- Flat wisps stretch and thin as they move aside.
	if lump.size.Y < 6 then
		local side = lump.at - point
		side = side - way * side:Dot(way)
		if side.Magnitude < 0.1 then side = way:Cross(Vector3.yAxis) end
		if side.Magnitude < 0.1 then side = Vector3.xAxis end
		TweenService:Create(lump.part, OUT, {
			CFrame = CFrame.new(lump.at + side.Unit * 9) * lump.turn,
			Size = Vector3.new(lump.size.X * 1.2, 0.5, lump.size.Z),
		}):Play()
		return
	end
	local from = lump.at - point
	local away = from - way * from:Dot(way) -- from your path straight out to the lump
	if away.Magnitude > lump.r * 0.62 then
		-- Only brushed: it's shoved aside.
		TweenService:Create(lump.part, OUT, { CFrame = CFrame.new(lump.at + away.Unit * math.max(HOLE + lump.r * 0.9 - away.Magnitude, 1)) * lump.turn }):Play()
		return
	end
	-- Straight through: it breaks into a ring of smaller lumps around the path.
	local middle = lump.at - away
	local frame = CFrame.lookAlong(middle, way, if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	local color = lump.part.Color
	lump.part.Transparency = 1
	for _, along in { -0.45, 0.4 } do
		for i = 1, 7 do
			local angle = i / 7 * 2 * math.pi + random:NextNumber(-0.25, 0.25)
			local out = frame.RightVector * math.cos(angle) + frame.UpVector * math.sin(angle)
			local r = lump.r * random:NextNumber(0.3, 0.48)
			local rests = middle + way * along * lump.r + out * (HOLE + r * 0.8)
			if (rests - lump.at).Magnitude < lump.r * 1.35 + HOLE * 0.5 then
				local bit = template:Clone()
				bit.Color = color
				bit.Size = Vector3.one * r * 1.1
				local turn = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
				bit.CFrame = CFrame.new(middle + way * along * lump.r + out * r * 0.8) * turn
				bit.Parent = folder
				table.insert(cloud.bits, bit)
				TweenService:Create(bit, OUT, { CFrame = CFrame.new(rests + way * 1.5) * turn * CFrame.Angles(0.8, 0.4, 0), Size = Vector3.new(r * 2, r * 1.7, r * 2) }):Play()
			end
		end
	end
	mist(middle, way, 5, lump.r * 0.7, 40)
end

local function close(cloud: Cloud)
	cloud.broken = false
	local bits = cloud.bits
	cloud.bits = {}
	for _, bit in bits do
		TweenService:Create(bit, BACK, { Size = Vector3.one * 0.5 }):Play()
	end
	task.delay(4.1, function()
		for _, bit in bits do
			bit:Destroy()
		end
	end)
	for _, lump in cloud.lumps do
		if lump.open then
			lump.open = false
			if lump.part.Transparency == 1 then
				lump.part.Size = Vector3.one * 0.5
				lump.part.Transparency = 0
			end
			TweenService:Create(lump.part, BACK, { Size = lump.size, CFrame = CFrame.new(lump.at) * lump.turn }):Play()
		end
	end
end

local last: Vector3? = nil
local function step()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		last = nil
		return
	end
	local here = root.Position
	local before = last or here
	last = here
	local move = here - before
	for _, cloud in all do
		local gap = (here - cloud.at).Magnitude
		if cloud.broken and os.clock() - cloud.touched > CLOSES_AFTER and gap > cloud.reach + CLOSES_AWAY then
			close(cloud)
		end
		if gap > cloud.reach + 12 or move.Magnitude < 0.05 or move.Magnitude > 60 then
			continue -- not here, not moving, or moved by a teleport
		end
		local way = move.Unit
		for _, lump in cloud.lumps do
			if not lump.open then
				local t = math.clamp((lump.at - before):Dot(way), 0, move.Magnitude + 2)
				if (before + way * t - lump.at).Magnitude < lump.r * 0.88 + 1.5 then
					open(cloud, lump, here, way)
					cloud.broken, cloud.touched = true, os.clock()
				end
			end
		end
	end
end

local started = false
function Clouds.start()
	if started then
		return
	end
	started = true
	template = ReplicatedStorage:WaitForChild("Lump") :: MeshPart
	folder = Instance.new("Folder")
	folder.Name = "Clouds"
	folder.Archivable = false
	folder.Parent = workspace
	require(script.Parent:WaitForChild("CloudBankShowcase")).start()
	local across = math.ceil(math.sqrt(HOW_MANY))
	for i = 0, HOW_MANY - 1 do
		local cell = 2 * SPREAD / across
		local x = -SPREAD + (i % across + random:NextNumber(0.15, 0.85)) * cell
		local z = -SPREAD + (i // across + random:NextNumber(0.15, 0.85)) * cell
		build(Vector3.new(x, random:NextNumber(LOWEST, HIGHEST), z), random:NextNumber(15, 27))
	end
	RunService.Heartbeat:Connect(step)
end

-- For testing: where they are, and how many are open.
function Clouds.list(): { Cloud }
	return all
end

return Clouds
