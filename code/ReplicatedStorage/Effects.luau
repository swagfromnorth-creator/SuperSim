--!strict
-- Client only: what hits, landings and flying look like. All of it is show; the
-- game's rules never read anything here.
-- Low-poly on purpose: chunks, shards and blood are little blocks and wedges.
--   hit(point, way, strength, blood)        a blow landing (strength about 0.3 to 1.4)
--   body(point)                             someone hits the floor
--   landing(point, size)                    you land: 0 soft, 1 hard, 2 heavy, 3 huge
--   wall(point, way, part, strength)        something goes through a wall or window
--   bump(point, normal, part)               something hits a wall that holds
--   takeoff(point)  boom(point, way)        leaving the ground, breaking into a boost
--   wind(character)                         trails and streaks: returns update(dt, velocity, height), stop()
-- Effects.jolt fires with a number when the camera should shake.
-- The player attribute NoBlood turns blood off.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Sounds = require(game:GetService("ReplicatedStorage"):WaitForChild("Sounds"))

local Effects = {}
local joltEvent = Instance.new("BindableEvent")
Effects.jolt = joltEvent.Event

local MOST = 700 -- pieces on screen at once; past this, new ones are skipped
local GRAVITY = 70 -- a bit floaty, so chunks read
local BLOOD = { Color3.fromHex("8c1218"), Color3.fromHex("a3161d"), Color3.fromHex("6e0d12") }
local DUST = Color3.fromRGB(205, 196, 180)
local BLOOD_STAYS, CRACK_STAYS = 7, 16
local random = Random.new()

local folder: Folder? = nil
local function home(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "Effects"
		f.Archivable = false
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

---------------------------------------------------------------- pieces
type Piece = {
	part: BasePart, kind: string, at: CFrame, velocity: Vector3, spin: Vector3, size: Vector3,
	age: number, life: number, fade: number, grow: number, clear: number, bounces: number,
	color: Color3, drag: number, on: Instance?, -- on: the wall it's a mark on; gone when that is
}
local live: { Piece } = {}
local spare: { [string]: { BasePart } } = { Part = {}, WedgePart = {} }
local AWAY = CFrame.new(0, -5000, 0)

local function take(shape: string): BasePart?
	if #live >= MOST then
		return nil
	end
	local part = table.remove(spare[shape])
	if not part or not part.Parent then
		part = Instance.new(shape :: any) :: BasePart
		local p = part :: BasePart
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = home()
	end
	return part
end

local function add(kind: string, shape: string, at: CFrame, size: Vector3, color: Color3, more: any?): Piece?
	local part = take(shape)
	if not part then
		return nil
	end
	more = more or {}
	part.Material = more.material or Enum.Material.SmoothPlastic
	part.Color, part.Size, part.CFrame, part.Transparency = color, size, at, more.clear or 0
	part.CastShadow = kind == "chunk" and size.Magnitude > 1
	local piece: Piece = {
		part = part, kind = kind, at = at, size = size, color = color,
		velocity = more.velocity or Vector3.zero, spin = more.spin or Vector3.zero,
		age = -(more.wait or 0), life = more.life or 1, fade = more.fade or 0.4, grow = more.grow or 1,
		clear = more.clear or 0, bounces = 0, drag = more.drag or 0, on = more.on,
	}
	if piece.age < 0 then
		part.CFrame = AWAY
	end
	table.insert(live, piece)
	return piece
end

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Exclude
solid.RespectCanCollide = true
-- People don't stop chunks and blood; the world does.
local function cast(from: Vector3, way: Vector3): RaycastResult?
	local ignore: { Instance } = { home() }
	for _ = 1, 4 do
		solid.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(from, way, solid)
		local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
		if hit and model and model:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, model)
		else
			return hit
		end
	end
	return nil
end

local function spread(way: Vector3, angle: number): Vector3
	local base = CFrame.lookAlong(Vector3.zero, way, if math.abs(way.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	return (base * CFrame.Angles(0, 0, random:NextNumber(0, 2 * math.pi)) * CFrame.Angles(random:NextNumber(0, angle), 0, 0)).LookVector
end
local function tumble(): Vector3
	return random:NextUnitVector() * random:NextNumber(3, 14)
end
local function anyTurn(): CFrame
	return CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), random:NextNumber(0, 6))
end
-- Flat against a surface, any way round.
local function against(point: Vector3, normal: Vector3): CFrame
	local side = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local right = normal:Cross(side).Unit
	return CFrame.fromMatrix(point, right, normal) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
end

-- A drop lands: a flat, jagged little star.
local function splat(piece: Piece, hit: RaycastResult)
	local wide = piece.size.X * random:NextNumber(2.2, 3.6)
	local at = against(hit.Position + hit.Normal * random:NextNumber(0.02, 0.035), hit.Normal)
	for i = 1, 2 do
		add("mark", "Part", at * CFrame.Angles(0, math.rad(45) * i, 0), Vector3.new(wide * (if i == 1 then 1 else 0.8), 0.02, wide * random:NextNumber(0.55, 0.9)), piece.color,
			{ life = BLOOD_STAYS, fade = 2, on = hit.Instance })
	end
end

local moving: { BasePart }, places: { CFrame } = {}, {}
local pace = 1 -- below 1: slow motion (SlowMo)
local smokes: { [ParticleEmitter]: boolean } = {}
function Effects.pace(speed: number)
	pace = speed
	for e in smokes do
		e.TimeScale = speed
	end
end

local function step(dt: number)
	if #live == 0 then
		return
	end
	dt = math.min(dt, 1 / 20) * pace
	table.clear(moving)
	table.clear(places)
	local i = 1
	while i <= #live do
		local p = live[i]
		p.age += dt
		if p.on and not p.on.Parent then -- broken: nothing left to be a mark on
			p.on = nil
			p.life, p.fade = math.min(p.life, p.age + 0.12), 0.12
		end
		local gone = p.age >= p.life or not p.part.Parent
		if p.age >= 0 and not gone then
			if p.kind == "chunk" or p.kind == "blood" then
				p.velocity -= Vector3.new(0, GRAVITY * dt, 0)
				local move = p.velocity * dt
				local hit = if move.Magnitude > 0.001 then cast(p.at.Position, move + move.Unit * p.size.Y * 0.4) else nil
				if hit and p.kind == "blood" then
					splat(p, hit)
					gone = true
				elseif hit then
					p.bounces += 1
					local into = p.velocity:Dot(hit.Normal)
					p.velocity = (p.velocity - hit.Normal * into * 1.35) * 0.55
					p.spin *= 0.4
					p.at = p.at.Rotation + hit.Position + hit.Normal * p.size.Y * 0.4
					if p.bounces >= 3 or p.velocity.Magnitude < 4 then
						p.kind = "still"
						p.life = math.min(p.life, p.age + 3)
					end
				else
					p.at = (p.at.Rotation * CFrame.fromAxisAngle(if p.spin.Magnitude > 0.01 then p.spin.Unit else Vector3.yAxis, p.spin.Magnitude * dt)) + p.at.Position + move
				end
				if p.kind == "blood" and not gone and p.velocity.Magnitude > 3 then
					-- stretched along the way it flies
					p.at = CFrame.lookAlong(p.at.Position, p.velocity, if math.abs(p.velocity.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
				end
			elseif p.kind == "drift" or p.kind == "puff" then
				p.velocity *= math.exp(-p.drag * dt)
				p.at = (p.at + p.velocity * dt) * CFrame.Angles(p.spin.X * dt, p.spin.Y * dt, p.spin.Z * dt)
			end
			if not gone then
				local x = p.age / p.life
				local left = math.clamp((p.life - p.age) / p.fade, 0, 1)
				if p.kind == "puff" then
					local big = if x < 0.22 then 0.45 + 0.55 * (x / 0.22) else 1 - ((x - 0.22) / 0.78) ^ 1.6
					p.part.Size = p.size * math.max(big, 0.02)
				elseif p.kind == "drift" then
					p.part.Size = p.size * (1 + (p.grow - 1) * (1 - (1 - x) ^ 2.5))
					p.part.Transparency = p.clear + (1 - p.clear) * (1 - left)
				elseif left < 1 then
					if p.kind == "mark" then
						p.part.Transparency = p.clear + (1 - p.clear) * (1 - left)
					else
						p.part.Size = p.size * math.max(left, 0.02)
					end
				end
				table.insert(moving, p.part)
				table.insert(places, p.at)
			end
		end
		if gone then
			if p.part.Parent then
				p.part.CFrame = AWAY
				table.insert(spare[p.part.ClassName], p.part)
			end
			live[i] = live[#live]
			live[#live] = nil
		else
			i += 1
		end
	end
	workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
end
RunService.Heartbeat:Connect(step)

---------------------------------------------------------------- ingredients
-- Soft dust behind the blocks, with Roblox's own smoke picture.
local function smoke(point: Vector3, count: number, from: number, to: number, speed: number, color: Color3, life: number, flat: boolean?)
	local at = Instance.new("Attachment")
	at.WorldPosition = point
	at.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(0.3, to * 0.75), NumberSequenceKeypoint.new(1, to) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.Drag = 5
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	e.SpreadAngle = if flat then Vector2.new(85, 85) else Vector2.new(180, 180)
	e.LightInfluence = 1
	e.TimeScale = pace
	e.Parent = at
	e:Emit(count)
	smokes[e] = true
	task.delay(life + (if pace < 1 then 1.4 else 0.2), function()
		smokes[e] = nil
		at:Destroy()
	end)
end

local function chunks(point: Vector3, way: Vector3, angle: number, count: number, size: number, speed: number, color: Color3, material: Enum.Material?, clear: number?)
	for _ = 1, count do
		local s = size * random:NextNumber(0.35, 1)
		local shade = random:NextNumber(0.75, 1.05)
		local glass = clear ~= nil
		add("chunk", if glass or random:NextNumber() < 0.45 then "WedgePart" else "Part", CFrame.new(point + random:NextUnitVector() * size * 0.6) * anyTurn(),
			if glass then Vector3.new(0.07, s, s * random:NextNumber(0.5, 1.2)) else Vector3.new(s, s * random:NextNumber(0.5, 1), s * random:NextNumber(0.6, 1.3)),
			Color3.new(math.min(color.R * shade, 1), math.min(color.G * shade, 1), math.min(color.B * shade, 1)),
			{ material = material, clear = clear, velocity = spread(way, angle) * speed * random:NextNumber(0.4, 1.1), spin = tumble(), life = random:NextNumber(2.5, 4), fade = 0.5 })
	end
end

-- A solid lump of dust: swells fast, then shrinks away.
local function puff(point: Vector3, size: number, velocity: Vector3, color: Color3, life: number)
	local shade = random:NextNumber(0.86, 1.04)
	add("puff", "Part", CFrame.new(point) * anyTurn(), Vector3.new(size, size * random:NextNumber(0.75, 1), size * random:NextNumber(0.8, 1.1)),
		Color3.new(math.min(color.R * shade, 1), math.min(color.G * shade, 1), math.min(color.B * shade, 1)), { velocity = velocity, drag = 3.4, spin = tumble() * 0.25, life = life })
end

-- Lumps of dust rolling outwards along a surface.
local function ring(point: Vector3, normal: Vector3, count: number, radius: number, size: number, speed: number, color: Color3, life: number)
	local flat = against(point, normal)
	for i = 1, count do
		local out = (flat * CFrame.Angles(0, i / count * 2 * math.pi + random:NextNumber(-0.15, 0.15), 0)).LookVector
		for k = 1, 2 do -- a big one leading, a small one trailing
			local s = size * (if k == 1 then random:NextNumber(0.7, 1.1) else random:NextNumber(0.35, 0.65))
			puff(point + out * radius + normal * size * 0.25, s, out * speed * (if k == 1 then random:NextNumber(0.8, 1.15) else random:NextNumber(0.35, 0.75)) + normal * speed * random:NextNumber(0.05, 0.22), color, life * random:NextNumber(0.7, 1.1))
		end
	end
end

-- A thin bright hoop, square on to `way`.
local function hoop(point: Vector3, way: Vector3, radius: number, wide: number, life: number, color: Color3, clear: number)
	local frame = CFrame.lookAlong(point, way, if math.abs(way.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	local sides = 14
	for i = 1, sides do
		local turn = frame * CFrame.Angles(0, 0, i / sides * 2 * math.pi)
		local length = 2 * radius * math.tan(math.pi / sides)
		add("drift", "Part", turn * CFrame.new(0, radius * 0.25, 0), Vector3.new(length * 0.35, wide, wide), color,
			{ material = Enum.Material.Neon, velocity = turn.UpVector * radius * 0.78 / life * 2.2, drag = 2 / life, life = life, fade = life * 0.8, grow = 2.9, clear = clear })
	end
end

-- Jagged lines running out from a point, following the surface.
local function cracks(point: Vector3, normal: Vector3, lines: number, reach: number, wide: number, color: Color3)
	local flat = against(point, normal)
	local dark = color:Lerp(Color3.new(0.04, 0.04, 0.05), 0.72)
	local function line(from: Vector3, angle: number, length: number, width: number, branches: boolean)
		local parts = math.max(2, math.ceil(length / 1.6))
		for k = 1, parts do
			angle += random:NextNumber(-0.5, 0.5)
			local way = (flat * CFrame.Angles(0, angle, 0)).LookVector
			local to = from + way * length / parts
			local hit = cast(to + normal * 0.8, -normal * 1.6)
			if not hit or hit.Normal:Dot(normal) < 0.9 then
				return -- ran off the edge
			end
			to = hit.Position + normal * 0.03
			local w = width * (1 - (k - 1) / parts * 0.8)
			local long = (to - from).Magnitude
			if long < 0.05 then
				return
			end
			add("mark", "Part", CFrame.lookAt((from + to) / 2, to, normal), Vector3.new(w, 0.03, long + w * 0.5), dark, { life = CRACK_STAYS, fade = 3, on = hit.Instance })
			from = to
			if branches and k < parts and random:NextNumber() < 0.45 then
				line(from, angle + random:NextNumber(0.6, 1.1) * (if random:NextNumber() < 0.5 then -1 else 1), length * 0.35, w * 0.6, false)
			end
		end
	end
	for i = 1, lines do
		line(point + normal * 0.03, i / lines * 2 * math.pi + random:NextNumber(-0.25, 0.25), reach * random:NextNumber(0.6, 1), wide, true)
	end
end

local function shake(amount: number)
	joltEvent:Fire(amount)
end
local function noBlood(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute("NoBlood") == true
end
-- Painted lines and mats lie thin on top: rubble comes from what's under them.
local function under(hit: RaycastResult): BasePart
	local part = hit.Instance :: BasePart
	if part:IsA("Terrain") or math.min(part.Size.X, part.Size.Y, part.Size.Z) > 0.3 then
		return part
	end
	solid.FilterDescendantsInstances = { home(), part }
	local below = workspace:Raycast(hit.Position + hit.Normal * 0.1, -hit.Normal * 1.5, solid)
	return if below then below.Instance :: BasePart else part
end
local function look(part: BasePart?): (Color3, Enum.Material)
	if part and not part:IsA("Terrain") then
		return part.Color, part.Material
	end
	return Color3.fromRGB(120, 118, 112), Enum.Material.Concrete
end
local function isGlass(part: BasePart?): boolean
	return part ~= nil and (part.Material == Enum.Material.Glass or part.Name:find("Glass") ~= nil)
end

---------------------------------------------------------------- the effects
function Effects.hit(point: Vector3, way: Vector3, strength: number, blood: boolean?)
	way = if way.Magnitude > 0.01 then way.Unit else Vector3.yAxis
	-- a spiky flash, gone in a blink
	local face = CFrame.lookAlong(point, way, if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	local spikes = math.floor(5 + 4 * strength)
	for i = 1, spikes do
		local turn = face * CFrame.Angles(0, 0, i / spikes * 2 * math.pi + random:NextNumber(-0.3, 0.3))
		local long = (0.7 + 1.1 * strength) * random:NextNumber(0.6, 1.2)
		add("drift", "WedgePart", turn * CFrame.new(0, 0.35 + long / 2, 0), Vector3.new(0.08, long, 0.22), Color3.fromRGB(255, 240, 205),
			{ material = Enum.Material.Neon, velocity = turn.UpVector * (9 + 12 * strength), drag = 9, life = 0.13 + 0.05 * strength, fade = 0.1, grow = 0.7 })
	end
	smoke(point, math.floor(3 + 6 * strength), 0.4, 1 + 1.2 * strength, 9, Color3.fromRGB(235, 225, 205), 0.35)
	if strength > 0.7 then
		hoop(point, way, 1 + 1.3 * strength, 0.07, 0.2, Color3.fromRGB(255, 246, 225), 0.35)
	end
	-- Only the hardest blows draw blood, and only a few drops.
	if blood and not noBlood() and strength >= 0.85 then
		for _ = 1, math.floor(1 + 2.5 * strength) do
			local s = random:NextNumber(0.07, 0.15)
			local fly = (spread(way, math.rad(48)) + Vector3.new(0, random:NextNumber(0.1, 0.55), 0)) * random:NextNumber(7, 12 + 12 * strength)
			add("blood", "WedgePart", CFrame.new(point) * anyTurn(), Vector3.new(s, s, s * 1.9), BLOOD[random:NextInteger(1, #BLOOD)], { velocity = fly, life = 3, fade = 0.2 })
		end
	end
end

local function floorUnder(point: Vector3, far: number?): RaycastResult?
	return cast(point + Vector3.new(0, 1, 0), Vector3.new(0, -(far or 7), 0))
end

function Effects.body(point: Vector3, heavy: boolean?)
	local hit = floorUnder(point)
	if not hit then
		return
	end
	local color, material = look(under(hit))
	local dust = color:Lerp(DUST, 0.45)
	local k = if heavy then 1.5 else 1
	ring(hit.Position, hit.Normal, math.floor(9 * k), 1.2, 0.65 * k, 13 * k, dust, 0.55)
	smoke(hit.Position + hit.Normal * 0.4, math.floor(8 * k), 1, 3.5 * k, 12, dust, 0.8, true)
	if heavy then
		cracks(hit.Position, hit.Normal, 6, 3.6, 0.16, color)
		chunks(hit.Position + hit.Normal * 0.3, hit.Normal, math.rad(65), 8, 0.4, 20, color, material)
	end
end

function Effects.landing(point: Vector3, size: number)
	if size <= 0 then
		Sounds.play("LandSoft", point)
	else
		-- The slam on top of the boom, more of it the harder you land.
		Sounds.play("LandHard", point, { volume = 0.7 + 0.15 * size })
		Sounds.play("Crush", point, { volume = 0.3 + 0.25 * size, pitch = 1.06 - 0.05 * size })
	end
	local hit = floorUnder(point)
	if not hit then
		return
	end
	local at, normal = hit.Position, hit.Normal
	local color, material = look(under(hit))
	local dust = color:Lerp(DUST, 0.42)
	if size <= 0 then
		ring(at, normal, 8, 0.8, 0.4, 8, dust, 0.45)
		smoke(at, 5, 0.6, 2, 8, dust, 0.6, true)
		return
	end
	ring(at, normal, 10 + 5 * size, 1.5, 0.6 + 0.35 * size, 16 + 11 * size, dust, 0.6 + 0.15 * size)
	smoke(at + normal * 0.5, 8 + 7 * size, 1.5, 3 + 2.4 * size, 14 + 9 * size, dust, 0.9 + 0.25 * size, true)
	cracks(at, normal, 5 + 2 * size, 2.5 + 3.4 * size, 0.12 + 0.09 * size, color)
	chunks(at + normal * 0.4, normal, math.rad(60), 5 + 9 * size, 0.3 + 0.24 * size, 17 + 9 * size, color, material)
	if size >= 2 then
		hoop(at + normal * 0.5, normal, 4 + 3.5 * size, 0.12, 0.35, Color3.fromRGB(255, 244, 220), 0.4)
		-- broken slabs, tipped up round the edge
		local n = 5 + 2 * size
		for i = 1, n do
			local angle = i / n * 2 * math.pi + random:NextNumber(-0.2, 0.2)
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(1.5, 1.9) * (size + 0.4)
			local floor = cast(at + out + normal * 0.8, -normal * 1.6)
			if floor and floor.Normal:Dot(normal) > 0.9 then
				local s = random:NextNumber(0.9, 1.4) * (0.6 + 0.3 * size)
				add("mark", "Part", CFrame.lookAt(floor.Position, floor.Position + out) * CFrame.Angles(math.rad(random:NextNumber(14, 27)), 0, math.rad(random:NextNumber(-10, 10))),
					Vector3.new(s * 1.3, 0.35, s), color:Lerp(Color3.new(0, 0, 0), random:NextNumber(0.05, 0.22)), { life = CRACK_STAYS, fade = 1.5, material = material, on = floor.Instance })
			end
		end
	end
	shake(0.35 + 0.6 * size)
end

local lastSmash = 0
function Effects.wall(point: Vector3, way: Vector3, part: BasePart?, strength: number)
	way = if way.Magnitude > 0.01 then way.Unit else -Vector3.zAxis
	local color, material = look(part)
	-- Heard from the hole, not from whoever made it.
	if os.clock() - lastSmash > 0.15 then
		lastSmash = os.clock()
		local glass = isGlass(part)
		Sounds.play(Sounds.breakKind(material, glass), point, { volume = math.clamp(0.6 + 0.4 * strength, 0.6, 1.1) })
		if not glass then
			Sounds.play("Debris", point + way * 5, { delay = 0.35 })
		end
	end
	if isGlass(part) then
		local pale = color:Lerp(Color3.fromRGB(205, 232, 240), 0.6)
		chunks(point, way, math.rad(50), math.floor(16 + 14 * strength), 0.85, 34 + 22 * strength, pale, Enum.Material.Glass, 0.35)
		chunks(point, -way, math.rad(60), 7, 0.5, 14, pale, Enum.Material.Glass, 0.35)
		hoop(point, way, 3, 0.06, 0.22, Color3.fromRGB(230, 246, 255), 0.5)
	else
		local dust = color:Lerp(DUST, 0.5)
		chunks(point + way, way, math.rad(42), math.floor(12 + 14 * strength), 0.7 + 0.6 * strength, 30 + 24 * strength, color, material)
		chunks(point, -way, math.rad(65), 6, 0.6, 14, color, material)
		smoke(point, math.floor(9 + 9 * strength), 2, 5 + 3 * strength, 20, dust, 1.3)
		ring(point, -way, 10, 2, 0.9, 16, dust, 0.7)
	end
end

-- size: 1 is a shoulder, 2 a whole body at full speed.
function Effects.bump(point: Vector3, normal: Vector3, part: BasePart?, size: number?)
	local k = size or 1
	local color, material = look(part)
	if normal.Magnitude < 0.5 then
		return
	end
	if not isGlass(part) then
		chunks(point + normal * 0.2, normal, math.rad(60), math.floor(7 * k), 0.35 * k, 15, color, material)
	end
	cracks(point, normal, math.floor(6 + k), 3.2 * k, 0.14 * k, color)
	if isGlass(part) then
		Sounds.play("WallHit", point)
	else
		Sounds.play("WallCrack", point)
		Sounds.play("WallHit", point, { volume = 0.7 })
	end
	ring(point, normal, 9, 0.8, 0.5, 13, color:Lerp(DUST, 0.5), 0.5)
	shake(0.9)
end

function Effects.takeoff(point: Vector3)
	local hit = floorUnder(point)
	if not hit then
		return
	end
	local color, material = look(under(hit))
	local dust = color:Lerp(DUST, 0.42)
	ring(hit.Position, hit.Normal, 14, 0.8, 0.7, 24, dust, 0.7)
	smoke(hit.Position + hit.Normal * 0.4, 14, 1.2, 4.5, 20, dust, 1, true)
	cracks(hit.Position, hit.Normal, 5, 2.4, 0.1, color)
	shake(0.35)
end

function Effects.boom(point: Vector3, way: Vector3)
	if way.Magnitude < 0.5 then
		return
	end
	local white = Color3.fromRGB(240, 248, 255)
	hoop(point, way, 7, 0.14, 0.38, white, 0.35)
	hoop(point - way.Unit * 2, way, 4.5, 0.1, 0.5, white, 0.55)
	smoke(point, 8, 1, 4, 12, white, 0.5)
	shake(0.7)
end

-- Flying: trails off the hands and feet when fast, streaks of air going past,
-- and dust off the ground when low.
function Effects.wind(character: Model): ((number, Vector3, number) -> (), () -> ())
	local trails: { Trail } = {}
	local made: { Instance } = {}
	for _, limb in { "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local part = character:FindFirstChild(limb)
		if part and part:IsA("BasePart") then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Position, b.Position = Vector3.new(-0.2, -part.Size.Y / 2, 0), Vector3.new(0.2, -part.Size.Y / 2, 0)
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a, b
			trail.Lifetime = 0.35
			trail.MinLength = 0.2
			trail.FaceCamera = true
			trail.Color = ColorSequence.new(Color3.fromRGB(236, 244, 250))
			trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
			trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
			trail.LightInfluence = 0.5
			trail.Enabled = false
			a.Parent, b.Parent, trail.Parent = part, part, part
			table.insert(trails, trail)
			table.insert(made, a)
			table.insert(made, b)
			table.insert(made, trail)
		end
	end
	local owed, low = 0, 0
	local function update(dt: number, velocity: Vector3, height: number)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local speed = velocity.Magnitude
		for _, trail in trails do
			trail.Enabled = speed > 34
			trail.Lifetime = math.clamp(speed / 200, 0.15, 0.5)
		end
		if not root or speed < 34 then
			owed, low = 0, 0
			return
		end
		local way = velocity.Unit
		local rush = math.clamp((speed - 34) / 70, 0, 1)
		owed += dt * (8 + 50 * rush)
		while owed >= 1 do
			owed -= 1
			local frame = CFrame.lookAlong(root.Position, way, if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
				* CFrame.Angles(0, 0, random:NextNumber(0, 6.28)) * CFrame.new(0, random:NextNumber(4, 13), -random:NextNumber(8, 34))
			add("drift", "Part", frame, Vector3.new(0.05, 0.05, 4 + 9 * rush), Color3.fromRGB(240, 247, 252),
				{ material = Enum.Material.Neon, life = 0.28, fade = 0.22, clear = 0.62 - 0.12 * rush })
		end
		if height < 9 then
			low += dt * (10 + 16 * rush)
			if low >= 1 then
				low = 0
				local hit = floorUnder(root.Position, 14)
				if hit then
					local dust = look(under(hit)):Lerp(DUST, 0.6)
					for _, side in { -1, 1 } do
						local out = way:Cross(Vector3.yAxis) * side
						puff(hit.Position + out * 1.4 + Vector3.new(0, 0.3, 0), random:NextNumber(0.6, 1.3), out * random:NextNumber(8, 15) + Vector3.new(0, 5, 0) + way * speed * 0.15, dust, 0.75)
					end
					smoke(hit.Position, 2, 1, 4, 8, dust, 0.8, true)
				end
			end
		end
	end
	return update, function()
		for _, item in made do
			item:Destroy()
		end
	end
end

function Effects.count(): number
	return #live
end

return Effects
