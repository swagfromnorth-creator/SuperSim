--!strict
-- Plays fight moves on citizens and other players when the server says so, and
-- keeps a citizen's fists up for exactly as long as their "Guard" attribute is set.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared = ReplicatedStorage:WaitForChild("Combat")
local MoveTracks = require(shared:WaitForChild("MoveTracks"))
local MovePlayer = require(shared:WaitForChild("MovePlayer"))

local FADE = 0.2

shared:WaitForChild("Play").OnClientEvent:Connect(function(model: Model?, move: string)
	if not model or not model.PrimaryPart then
		return -- too far away to be loaded here
	end
	-- Other players' uploaded moves already show by themselves.
	local owner = Players:GetPlayerFromCharacter(model)
	MovePlayer.play(model, move, owner ~= nil and owner ~= Players.LocalPlayer and MoveTracks.isUploaded(move))
end)

local LOOPS = { Listen = true, Phone = true, Window = true, Watch = true, Film = true, Talk = true, Whisper = true }

-- A phone in their right hand, only on this screen.
local function showPhone(model: Model, show: boolean)
	local existing = model:FindFirstChild("PhoneProp")
	if not show then
		if existing then
			existing:Destroy()
		end
		return
	end
	local arm = model:FindFirstChild("Right Arm") :: BasePart?
	if existing or not arm then
		return
	end
	local phone = Instance.new("Part")
	phone.Name = "PhoneProp"
	phone.Size = Vector3.new(0.5, 0.08, 0.9)
	phone.Color = Color3.fromRGB(25, 27, 32)
	phone.Material = Enum.Material.SmoothPlastic
	phone.CanCollide, phone.CanTouch, phone.CanQuery, phone.Massless = false, false, false, true
	local screen = Instance.new("SurfaceGui")
	screen.Face = Enum.NormalId.Top
	local glow = Instance.new("Frame")
	glow.Size = UDim2.fromScale(0.86, 0.9)
	glow.Position = UDim2.fromScale(0.07, 0.05)
	glow.BackgroundColor3 = Color3.fromRGB(120, 180, 255)
	glow.Parent = screen
	screen.Parent = phone
	local weld = Instance.new("Weld")
	weld.Part0 = arm
	weld.Part1 = phone
	-- In the palm, screen facing back up the arm towards their face.
	weld.C0 = CFrame.new(0, -1.05, -0.15) * CFrame.Angles(0, 0, 0)
	weld.Parent = phone
	phone.CFrame = arm.CFrame * weld.C0
	phone.Parent = model
end

-- Citizens whose fists are up, or on their way down.
type Fighter = { last: Vector3, up: boolean, since: number }
local fighters: { [Model]: Fighter } = {}

local function watch(instance: Instance)
	local model = instance :: Model
	local function changed()
		local root = model.PrimaryPart
		if model:GetAttribute("Guard") and root and not fighters[model] then
			fighters[model] = { last = root.Position, up = false, since = 0 }
		end
	end
	model:GetAttributeChangedSignal("Guard"):Connect(changed)
	-- What they're doing while standing: listening to a player ("Talking"), or
	-- something from Server/Civilians ("Activity"). One loop at a time.
	local playing: string? = nil
	local function activity()
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
			return
		end
		if model:GetAttribute("Ragdolled") then
			if playing then
				local old = MoveTracks.get(humanoid, playing)
				if old then old:Stop(0) end
				playing = nil
			end
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				for _, track in animator:GetPlayingAnimationTracks() do
					track:Stop(0)
				end
			end
			showPhone(model, false)
			return
		end
		local wanted = if model:GetAttribute("Talking") then "Listen" else model:GetAttribute("Activity") :: string?
		if not LOOPS[wanted or ""] then
			wanted = nil
		end
		if wanted == playing then
			return
		end
		if playing then
			local old = MoveTracks.get(humanoid, playing)
			if old then
				old:Stop(0.35)
			end
		end
		playing = wanted
		if wanted then
			local track = MoveTracks.get(humanoid, wanted)
			if track then
				track:Play(0.35)
			end
		end
		showPhone(model, wanted == "Phone" or wanted == "Film")
	end
	model:GetAttributeChangedSignal("Talking"):Connect(activity)
	model:GetAttributeChangedSignal("Activity"):Connect(activity)
	model:GetAttributeChangedSignal("Ragdolled"):Connect(activity)
	task.defer(activity)
	-- Someone who was far away may have missed the end of their fight.
	task.defer(function()
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			MoveTracks.stopAll(humanoid)
		end
		changed()
	end)
end
CollectionService:GetInstanceAddedSignal("Citizen"):Connect(watch)
for _, model in CollectionService:GetTagged("Citizen") do
	watch(model)
end

-- The stance plants both feet, so it also gives way while they walk.
RunService.Heartbeat:Connect(function(delta)
	local now = os.clock()
	for model, info in fighters do
		local root = model.PrimaryPart
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local stance = if humanoid then MoveTracks.get(humanoid, "FightStance") else nil
		if not model.Parent or not root or not stance then
			fighters[model] = nil
			continue
		end
		local moved = (root.Position - info.last) * Vector3.new(1, 0, 1)
		info.last = root.Position
		local walking = not root.Anchored and moved.Magnitude / math.max(delta, 1 / 240) > 3
		local guard = model:GetAttribute("Guard") == true
		local up = guard and not walking
		if up ~= info.up then
			info.up = up
			info.since = now
			if up then
				stance:Play(FADE)
			else
				stance:Stop(FADE)
			end
		elseif not up and now - info.since > FADE * 2 then
			if stance.IsPlaying then
				stance:Stop(0) -- the fade didn't finish
			end
			if not guard then
				fighters[model] = nil
			end
		end
	end
end)

-- People glance at you as you pass: their head turns to follow you.
local GLANCE_DISTANCE = 14
local GLANCE_MAX = math.rad(65)
local GLANCE_SPEED = 5
type Glance = { neck: Motor6D, rest: CFrame, angle: number }
local glances: { [Model]: Glance } = {}

RunService.Heartbeat:Connect(function(delta)
	local character = Players.LocalPlayer.Character
	local me = character and character.PrimaryPart
	if not me then
		return
	end
	for _, model in CollectionService:GetTagged("Citizen") do
		local root = model.PrimaryPart
		local glance = glances[model]
		-- Cheap check first: far away people who aren't mid-glance are skipped.
		if not root or (not glance and (me.Position - root.Position).Magnitude >= GLANCE_DISTANCE) then
			continue
		end
		local neck = if glance then glance.neck else nil
		if not neck then
			local torso = model:FindFirstChild("Torso")
			neck = torso and torso:FindFirstChild("Neck") :: Motor6D?
		end
		if not neck then
			continue
		end
		local wanted = 0
		local busy = model:GetAttribute("Activity") or model:GetAttribute("Guard")
		if me and not busy then
			local offset = me.Position - root.Position
			if offset.Magnitude < GLANCE_DISTANCE then
				local flat = root.CFrame:VectorToObjectSpace(offset * Vector3.new(1, 0, 1))
				local angle = math.atan2(-flat.X, -flat.Z) -- 0 straight ahead, + to their left
				if math.abs(angle) < math.rad(110) then
					wanted = math.clamp(angle, -GLANCE_MAX, GLANCE_MAX)
				end
			end
		end
		if not glance then
			if wanted == 0 then
				continue
			end
			glance = { neck = neck, rest = neck.C0, angle = 0 }
			glances[model] = glance
		end
		glance.angle += (wanted - glance.angle) * (1 - math.exp(-delta * GLANCE_SPEED))
		if wanted == 0 and math.abs(glance.angle) < 0.01 then
			neck.C0 = glance.rest
			glances[model] = nil
		else
			neck.C0 = glance.rest * CFrame.Angles(0, 0, -glance.angle)
		end
	end
	for model in glances do
		if not model.Parent then
			glances[model] = nil
		end
	end
end)
