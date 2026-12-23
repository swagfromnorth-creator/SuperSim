--!strict
-- MoodsValue: a character's face is whatever mood they are in.
-- Faces are still pictures; when the mood changes, the picture changes.
--
--   local mood = MoodsValue.new(character, { seed = 17, resting = "neutral" })
--   mood:settle("angry", 0.4)      -- how they feel underneath
--   mood:react("surprised", 1, 2)  -- a reaction that fades over 2 seconds
--   mood:update()                  -- call a few times a second
--
-- Strength runs from 0 to 1 and picks a mild, medium or extreme face.

local Faces = require(script.Faces)

local MoodsValue = {}
MoodsValue.__index = MoodsValue

MoodsValue.Faces = Faces

export type Options = { seed: number?, resting: string?, restingStrength: number? }

function MoodsValue.new(character: Model, options: Options?)
	local settings: Options = options or {}
	local head = character:FindFirstChild("Head") :: BasePart
	assert(head, "MoodsValue needs a character with a Head")

	-- Everyone gets their own face for each mood and level, so two angry
	-- people do not look alike but one person always looks like themselves.
	local random = Random.new(settings.seed or 0)
	local moods = {}
	for mood in Faces do
		table.insert(moods, mood)
	end
	table.sort(moods)
	local own: { [string]: { any } } = {}
	for _, mood in moods do
		own[mood] = {}
		for level, choices in Faces[mood] do
			own[mood][level] = choices[random:NextInteger(1, #choices)]
		end
	end

	local resting = settings.resting or "neutral"
	assert(Faces[resting], "unknown mood: " .. resting)
	local self = setmetatable({
		character = character,
		head = head,
		own = own,
		resting = resting,
		restingStrength = settings.restingStrength or 0.2,
		base = resting,
		baseStrength = settings.restingStrength or 0.2,
		reaction = nil :: any,
		shown = nil :: any,
	}, MoodsValue)
	self:update()
	return self
end

-- The lasting mood. Leave out the mood to go back to their resting face.
function MoodsValue.settle(self: any, mood: string?, strength: number?)
	assert(mood == nil or Faces[mood], "unknown mood: " .. tostring(mood))
	self.base = mood or self.resting
	self.baseStrength = if mood then strength or 0.5 else self.restingStrength
end

-- Like settle, but also ends any reaction that doesn't fit. Only pain still shows.
function MoodsValue.hold(self: any, mood: string, strength: number)
	self:settle(mood, strength)
	if self.reaction and self.reaction.mood ~= "hurt" then
		self.reaction = nil
	end
end

-- A passing reaction. The same mood again builds on what is left of it, so
-- repeated insults go from annoyed to furious.
function MoodsValue.react(self: any, mood: string, strength: number, seconds: number)
	assert(Faces[mood], "unknown mood: " .. mood)
	local now = os.clock()
	local current, left = self:current(now)
	if self.reaction and current == mood then
		strength += left
	end
	self.reaction = { mood = mood, strength = math.clamp(strength, 0, 1), start = now, seconds = math.max(seconds, 0.1) }
	self:update()
end

-- The mood showing right now, and how strong it is.
function MoodsValue.current(self: any, now: number?): (string, number)
	local reaction = self.reaction
	if reaction then
		local left = 1 - ((now or os.clock()) - reaction.start) / reaction.seconds
		if left > 0 then
			local strength = reaction.strength * left
			if reaction.mood == self.base then
				strength = math.max(strength, self.baseStrength) -- never calmer than they feel underneath
			end
			return reaction.mood, strength
		end
		self.reaction = nil
	end
	return self.base, self.baseStrength
end

function MoodsValue.update(self: any)
	local mood, strength = self:current()
	local levels = self.own[mood]
	local face = levels[math.clamp(math.ceil(strength * #levels), 1, #levels)]
	if face == self.shown then
		return
	end
	self.shown = face

	local head = self.head
	local mesh = head:FindFirstChildOfClass("SpecialMesh") or Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = face.mesh
	mesh.TextureId = face.texture
	mesh.Scale = Vector3.one * self.character:GetScale()
	-- Characters tint this with their own skin color, so leave it plain.
	mesh.VertexColor = Vector3.one
	mesh.Parent = head
	local old = head:FindFirstChild("face")
	if old and old:IsA("Decal") then
		old.Transparency = 1
	end
	self.character:SetAttribute("Mood", mood)
	self.character:SetAttribute("Face", face.name)
end

return MoodsValue
