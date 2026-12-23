--!strict
-- Client only: the big flying effects, on top of Effects.wind. All show; the
-- game's rules never read anything here.
--   start(character)   returns update(dt, velocity, height), stop()
--     the air: a shaking cone builds in front of you, bursts near top speed
--              and leaves a white trail across the sky
--     the street: low and fast drags paper, leaves and dust along behind you,
--              and windows flash and rattle as you pass
-- People ducking is Server.Civilians.Incidents (_flyBy). The clouds are
-- ReplicatedStorage.Clouds. Textures come from ServerStorage.VfxLibrary, where
-- each folder says who made it.
local Effects = require(script.Parent:WaitForChild("Effects")) :: any

local FlightEffects = {}

-- Speeds are studs a second (cruise 40, full boost 110).
local CONE_FROM, CONE_FULL = 58, 96
local BURST_AT, BURST_AGAIN = 100, 80 -- bursts above the first; ready again below the second
local SKY_TRAIL = 75 -- the long trail lasts while you're faster than this
local SKY_TRAIL_STAYS = 8 -- seconds
local LOW = 16 -- studs up that still stir the street
local WAKE_FROM = 34
local MOST_LITTER = 110
local RATTLE_FROM, RATTLE_REACH, RATTLE_TIME, MOST_RATTLING = 45, 24, 0.55, 40

local TEXTURE = {
	streaks = "rbxassetid://14050983225", -- cchimpkinn, Wind VFX Pack
	ring = "rbxassetid://10358044068", -- mrsquiggly9, Wind VFX
	rays = "rbxassetid://16074677231", -- mrsquiggly9, Wind VFX
	strip = "rbxassetid://4979919970", -- TheXvinn, Beam Texture Pack
	smoke = "rbxassetid://13410359900", -- 8x8, mrsquiggly9, Wind VFX
}
local WHITE = Color3.fromRGB(240, 247, 255)
local PAPER = { Color3.fromRGB(236, 232, 220), Color3.fromRGB(222, 214, 194), Color3.fromRGB(205, 208, 212) }
local LEAF = { Color3.fromRGB(122, 138, 60), Color3.fromRGB(176, 122, 48), Color3.fromRGB(150, 84, 40) }
local random = Random.new()

local function key(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, math.clamp(v, 0, 1))
end
local function facing(at: Vector3, way: Vector3): CFrame
	return CFrame.lookAlong(at, way, if math.abs(way.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
end
local function home(): Instance
	local f = workspace:FindFirstChild("FlightEffects")
	if not f then
		f = Instance.new("Folder")
		f.Name = "FlightEffects"
		f.Archivable = false
		f.Parent = workspace
	end
	return f :: Instance
end

---------------------------------------------------------------- the burst
local function sprite(at: Attachment, texture: string, from: number, to: number, life: number, clear: number)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = texture
	e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.zero
	e.Speed = NumberRange.new(0.05)
	e.Lifetime = NumberRange.new(life)
	e.Rotation = NumberRange.new(0, 360)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(0.35, from + (to - from) * 0.72), NumberSequenceKeypoint.new(1, to) })
	e.Transparency = NumberSequence.new({ key(0, clear), key(0.4, clear + 0.2), key(1, 1) })
	e.Color = ColorSequence.new(WHITE)
	e.LightEmission = 0.5
	e.Parent = at
	e:Emit(1)
end

function FlightEffects.burst(point: Vector3, way: Vector3)
	if way.Magnitude < 1 then
		return
	end
	local at = Instance.new("Attachment")
	at.Parent = workspace.Terrain
	at.WorldCFrame = facing(point, way)
	sprite(at, TEXTURE.ring, 5, 62, 0.75, 0.05)
	sprite(at, TEXTURE.rays, 4, 40, 0.5, 0.1)
	task.delay(0.12, sprite, at, TEXTURE.ring, 4, 38, 0.8, 0.3)
	-- a rolling collar of cloud thrown out sideways
	local disc = Instance.new("Part")
	disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch = true, false, false, false
	disc.Transparency = 1
	disc.Size = Vector3.new(7, 0.2, 7)
	disc.CFrame = facing(point, way) * CFrame.Angles(-math.pi / 2, 0, 0)
	disc.Parent = home()
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = TEXTURE.smoke
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.Speed, e.Drag = NumberRange.new(45, 75), 4
	e.Lifetime = NumberRange.new(0.7, 1.1)
	e.Size = NumberSequence.new(3, 10)
	e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-50, 50)
	e.Transparency = NumberSequence.new({ key(0, 0.35), key(0.5, 0.6), key(1, 1) })
	e.Color = ColorSequence.new(WHITE)
	e.LightInfluence = 0.4
	e.Parent = disc
	e:Emit(36)
	task.delay(1.4, function()
		at:Destroy()
		disc:Destroy()
	end)
	Effects.boom(point, way)
end

---------------------------------------------------------------- windows
local rattling: { [BasePart]: { at: CFrame, color: Color3, shine: number, began: number, strength: number } } = {}
local rattlers = 0

local function rattle(point: Vector3, speed: number)
	local params = OverlapParams.new()
	params.MaxParts = 400
	for _, part in workspace:GetPartBoundsInRadius(point, RATTLE_REACH, params) do
		if rattlers >= MOST_RATTLING then
			return
		end
		if part.Material == Enum.Material.Glass and part.Anchored and not rattling[part] and part.Size.Magnitude < 40 and not part:FindFirstAncestorOfClass("Tool") then
			local near = 1 - math.clamp((part.Position - point).Magnitude / RATTLE_REACH, 0, 1)
			rattling[part] = { at = part.CFrame, color = part.Color, shine = part.Reflectance, began = os.clock() + (1 - near) * 0.12, strength = math.clamp(speed / 110, 0.4, 1) * (0.5 + 0.5 * near) }
			rattlers += 1
		end
	end
end

local function shiver()
	for part, r in rattling do
		local age = os.clock() - r.began
		if age >= RATTLE_TIME or not part.Parent then
			part.CFrame, part.Color, part.Reflectance = r.at, r.color, r.shine
			rattling[part] = nil
			rattlers -= 1
		elseif age > 0 then
			local left = (1 - age / RATTLE_TIME) * r.strength
			part.CFrame = r.at * CFrame.new(math.sin(age * 95) * 0.07 * left, math.cos(age * 80) * 0.05 * left, math.sin(age * 110) * 0.05 * left)
			local flash = math.clamp(1 - age / 0.3, 0, 1) * r.strength
			part.Color = r.color:Lerp(Color3.new(1, 1, 1), flash * 0.8)
			part.Reflectance = math.min(1, r.shine + flash * 0.45)
		end
	end
end

---------------------------------------------------------------- paper and leaves
type Litter = { part: BasePart, at: CFrame, velocity: Vector3, spin: Vector3, age: number, life: number, rest: number?, size: Vector3, seed: number }
local litter: { Litter } = {}
local spare: { [string]: { BasePart } } = { Part = {}, WedgePart = {} }

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
ground.RespectCanCollide = true

local function drop(point: Vector3, velocity: Vector3, leafy: boolean)
	if #litter >= MOST_LITTER then
		for _, l in litter do -- one that has landed makes room
			if l.rest and l.life - l.age > 0.3 then
				l.life = l.age + 0.3
				break
			end
		end
		return
	end
	local shape = if leafy then "WedgePart" else "Part"
	local part = table.remove(spare[shape]) or Instance.new(shape :: any) :: BasePart
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Color = if leafy then LEAF[random:NextInteger(1, 3)] else PAPER[random:NextInteger(1, 3)]
	local s = random:NextNumber(0.7, 1.15)
	local size = if leafy then Vector3.new(0.06, 0.6, 0.85) * s else Vector3.new(1.05, 0.05, 1.4) * s
	part.Size, part.Transparency = size, 0
	part.Parent = home()
	table.insert(litter, { part = part, at = CFrame.new(point) * CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0), velocity = velocity,
		spin = random:NextUnitVector() * random:NextNumber(5, 14), age = 0, life = random:NextNumber(3.5, 6), rest = nil, size = size, seed = random:NextNumber(0, 10) })
end

-- They tumble in your wake, lose the wind, then see-saw down to the street.
local function flutter(dt: number, pull: Vector3?, from: Vector3?)
	local i = 1
	while i <= #litter do
		local l = litter[i]
		l.age += dt
		if not l.rest then
			if pull and from and l.age < 0.9 then -- still in the wake: dragged after you
				local to = from - l.at.Position
				if to.Magnitude < 45 then
					l.velocity += (pull * 0.55 - l.velocity) * math.min(1, dt * 2.2) + to.Unit * dt * 14
				end
			end
			local float = math.clamp(l.age - 0.6, 0, 1)
			l.velocity *= math.exp(-dt * (0.7 + 1.6 * float))
			l.velocity += Vector3.new(math.sin(l.age * 3.1 + l.seed) * 16 * float, -13 - 2 * float, math.cos(l.age * 2.6 + l.seed) * 16 * float) * dt
			local move = l.velocity * dt
			local hit = workspace:Raycast(l.at.Position, move + Vector3.new(0, -0.15, 0), ground)
			if hit and hit.Normal.Y > 0.6 and l.age > 0.25 then
				l.rest = l.age
				l.at = CFrame.new(hit.Position + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, l.seed, if l.part:IsA("WedgePart") then math.pi / 2 else 0)
			elseif hit then
				l.velocity = (l.velocity - hit.Normal * l.velocity:Dot(hit.Normal) * 1.2) * 0.6
			else
				local slow = 1 - 0.65 * float
				l.at = CFrame.new(l.at.Position + move) * l.at.Rotation * CFrame.Angles(l.spin.X * dt * slow, l.spin.Y * dt * slow, l.spin.Z * dt * slow)
			end
			l.part.CFrame = l.at
			if l.rest then
				l.life = l.age + random:NextNumber(1.5, 3.5)
			elseif l.age > 9 then
				l.life = l.age
			end
		end
		local left = if l.rest then math.clamp((l.life - l.age) / 0.6, 0, 1) else 1
		if l.age >= l.life and (l.rest or l.age > 9) or not l.part.Parent then
			if l.part.Parent then
				l.part.Parent = nil
				table.insert(spare[l.part.ClassName], l.part)
			end
			litter[i] = litter[#litter]
			litter[#litter] = nil
		else
			if left < 1 then
				l.part.Size = l.size * math.max(left, 0.05)
			end
			i += 1
		end
	end
end

local flying = 0
game:GetService("RunService").Heartbeat:Connect(function(dt)
	if rattlers > 0 then
		shiver()
	end
	if flying == 0 and #litter > 0 then
		flutter(math.min(dt, 0.05))
	end
end)

---------------------------------------------------------------- one flight
local RIBS = 11

function FlightEffects.start(character: Model): ((number, Vector3, number) -> (), () -> ())
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local made: { Instance } = {}
	local function keep(item: any): any
		table.insert(made, item)
		return item
	end
	local function attachment(): Attachment
		local a = keep(Instance.new("Attachment"))
		a.Parent = root
		return a
	end

	-- the cone: ribs of streaked air from a point ahead of you out to a skirt
	local ribs: { { nose: Attachment, skirt: Attachment, beam: Beam } } = {}
	for i = 1, RIBS do
		local nose, skirt = attachment(), attachment()
		local beam = keep(Instance.new("Beam")) :: Beam
		beam.Attachment0, beam.Attachment1 = nose, skirt
		beam.Texture = TEXTURE.streaks
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = random:NextNumber(2.5, 4)
		beam.FaceCamera = true
		beam.Segments = 12
		beam.LightEmission = 0.35
		beam.LightInfluence = 0.3
		beam.Color = ColorSequence.new(WHITE)
		beam.Enabled = false
		beam.Parent = root
		ribs[i] = { nose = nose, skirt = skirt, beam = beam }
	end
	-- the long trail across the sky
	local left, right = attachment(), attachment()
	left.Position, right.Position = Vector3.new(-1.1, -0.6, 0), Vector3.new(1.1, -0.6, 0)
	local sky = Instance.new("Trail")
	sky.Attachment0, sky.Attachment1 = left, right
	sky.Texture = TEXTURE.strip
	sky.TextureMode = Enum.TextureMode.Wrap
	sky.TextureLength = 14
	sky.FaceCamera = true
	sky.Lifetime = SKY_TRAIL_STAYS
	sky.MinLength = 1.5
	sky.LightInfluence, sky.LightEmission = 0.4, 0.2
	sky.Color = ColorSequence.new(Color3.new(1, 1, 1))
	sky.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.12, 1), NumberSequenceKeypoint.new(1, 3) })
	sky.Transparency = NumberSequence.new({ key(0, 0.35), key(0.15, 0.1), key(0.6, 0.45), key(1, 1) })
	sky.Enabled = false
	sky.Parent = root
	-- dust off the street
	local floor = Instance.new("Attachment")
	floor.Parent = workspace.Terrain
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = TEXTURE.smoke
	dust.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	dust.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	dust.Size = NumberSequence.new(2.5, 8)
	dust.Lifetime = NumberRange.new(0.8, 1.4)
	dust.Speed, dust.Drag = NumberRange.new(6, 16), 2
	dust.EmissionDirection = Enum.NormalId.Back
	dust.SpreadAngle = Vector2.new(40, 60)
	dust.Rotation, dust.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-60, 60)
	dust.Transparency = NumberSequence.new({ key(0, 0.55), key(0.4, 0.7), key(1, 1) })
	dust.Color = ColorSequence.new(Color3.fromRGB(205, 196, 180))
	dust.LightInfluence = 1
	dust.Rate = 0
	dust.Enabled = false
	dust.Parent = floor

	flying += 1
	local built, shown = 0, -1 -- how much cone there is, 0 to 1; what's drawn
	local burst, burstAt = false, -10
	local owed, dusty, nextRattle = 0, 0, 0
	ground.FilterDescendantsInstances = { character, home() }

	local function update(dt: number, velocity: Vector3, height: number)
		dt = math.min(dt, 0.05)
		local speed = velocity.Magnitude
		local now = os.clock()
		local low = height < LOW and speed > WAKE_FROM

		------------------------------------------------ the air
		local want = math.clamp((speed - CONE_FROM) / (CONE_FULL - CONE_FROM), 0, 1)
		built += (want - built) * (1 - math.exp(-dt * 5))
		if speed > BURST_AT and not burst then
			burst, burstAt = true, now
			FlightEffects.burst(root.Position + velocity.Unit * 3, velocity)
		elseif speed < BURST_AGAIN then
			burst = false
		end
		local since = now - burstAt
		local flare = if since < 0.3 then since / 0.3 else 0 -- the cone being blown open
		local solid = if since < 0.3 then 1 - flare else if burst then built * math.min(0.3, (since - 0.3) * 0.6) else built
		local on = solid > 0.03 and speed > 5
		if on then
			local frame = facing(root.Position, velocity)
			local shake = 0.05 + 0.3 * built * (if burst then 0.3 else 1)
			local wide = (4.6 - 1.2 * built) * (1 + 2.6 * flare)
			for i, rib in ribs do
				local angle = i / RIBS * 2 * math.pi + now * 1.3
				local out = frame.RightVector * math.cos(angle) + frame.UpVector * math.sin(angle)
				local jitter = Vector3.new(random:NextNumber(-shake, shake), random:NextNumber(-shake, shake), random:NextNumber(-shake, shake))
				local tip = root.Position + frame.LookVector * (5.2 + built) + out * 0.25 * (1 + 8 * flare) + jitter * 0.5
				local hem = root.Position - frame.LookVector * (2.5 + 2 * built) + out * wide + jitter
				rib.nose.WorldCFrame = CFrame.fromMatrix(tip, out, frame.LookVector)
				rib.skirt.WorldCFrame = CFrame.fromMatrix(hem, -frame.LookVector, out)
				rib.beam.CurveSize0, rib.beam.CurveSize1 = wide * 0.75, 4
				rib.beam.Width0, rib.beam.Width1 = 0.5, wide * 0.75
			end
		end
		if math.abs(solid - shown) > 0.02 or on ~= ribs[1].beam.Enabled then
			shown = solid
			local clear = NumberSequence.new({ key(0, 1 - 0.75 * solid), key(0.35, 1 - 0.55 * solid), key(1, 1) })
			for _, rib in ribs do
				rib.beam.Enabled = on
				rib.beam.Transparency = clear
			end
		end
		sky.Enabled = burst and since > 0.05 and speed > SKY_TRAIL

		------------------------------------------------ the street
		if low then
			local rush = math.clamp((speed - WAKE_FROM) / 70, 0, 1)
			local near = 1 - math.clamp(height / LOW, 0, 1)
			local behind = root.Position - velocity.Unit * 3
			local hit = workspace:Raycast(behind, Vector3.new(0, -LOW - 8, 0), ground)
			if hit then
				local flat = velocity * Vector3.new(1, 0, 1)
				local side = if flat.Magnitude > 1 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
				local grass = hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass or hit.Material == Enum.Material.Ground
				owed += dt * (6 + 20 * rush) * (0.4 + 0.6 * near)
				while owed >= 1 do
					owed -= 1
					local across = random:NextNumber(-5, 5)
					drop(hit.Position + side * across + Vector3.new(0, 0.3, 0), flat * random:NextNumber(0.3, 0.6) - side * across * 0.8 + Vector3.new(0, random:NextNumber(7, 15), 0),
						random:NextNumber() < (if grass then 0.95 else 0.45))
				end
				dusty += dt * (10 + 26 * rush) * near
				if dusty >= 1 and flat.Magnitude > 1 then
					floor.WorldCFrame = CFrame.lookAlong(hit.Position + side * random:NextNumber(-3, 3) + Vector3.new(0, 0.8, 0), flat)
					dust:Emit(math.floor(dusty))
					dusty %= 1
				end
			end
		end
		if speed > RATTLE_FROM and now > nextRattle then
			nextRattle = now + 0.12
			rattle(root.Position, speed)
		end
		flutter(dt, if low then velocity else nil, root.Position)
	end

	return update, function()
		flying -= 1
		sky.Enabled = false
		for _, item in made do
			if item ~= left and item ~= right then
				item:Destroy()
			end
		end
		task.delay(SKY_TRAIL_STAYS, function() -- the trail outlasts the flight
			sky:Destroy()
			left:Destroy()
			right:Destroy()
			floor:Destroy()
		end)
	end
end

function FlightEffects.count(): (number, number)
	return #litter, rattlers
end

return FlightEffects
