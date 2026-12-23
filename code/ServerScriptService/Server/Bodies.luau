--!strict
-- Builds the physical body for a citizen.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local MoodsValue = require(game:GetService("ReplicatedStorage").MoodsValue)

local GROUP = "Citizens"
local WALK = "rbxassetid://180426354" -- Roblox's standard R6 animations
local IDLE = "rbxassetid://180435571"
local WALK_ANIMATION_SPEED = 14.5 -- studs per second the walk was made for

local SKIN = { "5c3a26", "7d5136", "a06c49", "c68f66", "e0b08a", "f0cdb0" }
local SHIRT = { "b0603a", "3f7d74", "d1a03c", "5a5f9c", "8a3f4d", "6d8f4e", "d8d2c4", "39424e" }
local PANTS = { "2b2f3a", "4a3b30", "56616e", "7a6f5b", "31473f" }
local RESTING = { "neutral", "happy", "neutral", "smug", "neutral", "happy", "angry", "neutral", "sad", "happy", "tired" }
local HAIR = { "17120f", "3d2517", "7a4a24", "b98a45", "8c8c8c", "94391f" }

-- Citizens pass through each other so oncoming walkers never jam.
PhysicsService:RegisterCollisionGroup(GROUP)
PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)

local function prepare(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CollisionGroup = GROUP
			item.Anchored = false
			if item:FindFirstAncestorOfClass("Accessory") then
				item.CanCollide = false
				item.CanTouch = false
				item.CanQuery = false
				item.Massless = true
			end
		end
	end
	model.PrimaryPart = model:FindFirstChild("HumanoidRootPart") :: BasePart
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
end

-- Each citizen's finished look is a model in ServerStorage.CitizenLooks named
-- after their id, so looks can be edited by hand in Studio.
local looks: { [string]: Model } = {}
local lookFolder = ServerStorage:FindFirstChild("CitizenLooks")
for _, look in if lookFolder then lookFolder:GetChildren() else {} do
	if look:IsA("Model") then
		prepare(look)
		looks[look.Name] = look
	end
end

-- Used only for a citizen without a look.
local plain = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
prepare(plain)

local Bodies = {}

local function dress(model: Model, citizen: any)
	-- Looks come from the id, so a citizen looks the same in every server.
	local random = Random.new(tonumber(string.match(citizen.id, "%d+")) or 0)
	local function pick(list: { string }): Color3
		return Color3.fromHex(list[random:NextInteger(1, #list)])
	end
	local skin, shirt, pants, hairColor = pick(SKIN), pick(SHIRT), pick(PANTS), pick(HAIR)
	local colors = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	colors.HeadColor3 = skin
	colors.TorsoColor3 = shirt
	colors.LeftArmColor3 = skin
	colors.RightArmColor3 = skin
	colors.LeftLegColor3 = pants
	colors.RightLegColor3 = pants
	colors.Parent = model

	local style = random:NextInteger(1, 4)
	if style < 4 then -- 4 is bald
		local head = model:FindFirstChild("Head") :: BasePart
		local height = if style == 1 then 0.35 elseif style == 2 then 0.6 else 1
		local hair = Instance.new("Part")
		hair.Name = "Hair"
		hair.Size = Vector3.new(1.36, height, if style == 3 then 0.7 else 1.36)
		hair.Color = hairColor
		hair.CanCollide = false
		hair.CanTouch = false
		hair.CanQuery = false
		hair.Massless = true
		hair.CFrame = head.CFrame * CFrame.new(0, 0.7 - height / 2, if style == 3 then 0.42 else 0.04)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = head, hair
		weld.Parent = hair
		hair.Parent = model
	end
end

-- feet: where they stand and which way they face.
function Bodies.create(citizen: any, feet: CFrame, walkSpeed: number?, onInteract: (Player, any, string) -> ())
	local look = looks[citizen.id]
	local model = (look or plain):Clone()
	model.Name = citizen.name
	model:SetAttribute("CitizenId", citizen.id)
	model:SetAttribute("Gender", citizen.gender)
	model:SetAttribute("MaxHealth", 100)
	model:SetAttribute("Health", citizen.health or 100)
	model:SetAttribute("LifeState", citizen.status or "Alive")
	model:SetAttribute("Injured", citizen.injured == true)
	model:AddTag("Citizen")
	if not look then
		dress(model, citizen)
	end
	model:PivotTo(feet * CFrame.new(0, 3 * model:GetScale(), 0)) -- looks vary in height

	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	for _, state in { "Climbing", "Swimming", "FallingDown", "Ragdoll", "Seated", "Flying" } do
		humanoid:SetStateEnabled((Enum.HumanoidStateType :: any)[state], false)
	end
	local root = model.PrimaryPart :: BasePart
	local torso = model:FindFirstChild("Torso") :: BasePart
	local lootPrompt = Instance.new("ProximityPrompt")
	lootPrompt.Name = "LootPrompt"
	lootPrompt.ActionText = "Loot"
	lootPrompt.ObjectText = citizen.name
	lootPrompt.KeyboardKeyCode = Enum.KeyCode.F
	lootPrompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	lootPrompt.HoldDuration = 0.35
	lootPrompt.MaxActivationDistance = 10
	lootPrompt.RequiresLineOfSight = false
	lootPrompt.ClickablePrompt = true
	lootPrompt.Style = Enum.ProximityPromptStyle.Custom
	lootPrompt.Enabled = false
	-- The root can end up underneath a ragdolled body. Anchor the prompt to the
	-- torso so the loot card stays visible above the citizen on the ground.
	lootPrompt.Parent = torso

	local gui = Instance.new("BillboardGui")
	gui.Name = "Mood"
	gui.Size = UDim2.fromOffset(220, 44)
	gui.StudsOffset = Vector3.new(0, 3.6, 0)
	gui.MaxDistance = 25
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.TextSize = 15
	label.Font = Enum.Font.GothamMedium
	label.Text = if citizen.job then `{citizen.name}, {citizen.job}` else citizen.name
	label.Parent = gui
	gui.Parent = torso

	-- Talking to people goes through focusing on them (client: Focus,
	-- server: Main), not prompts on the body. onInteract is kept for callers.
	local _ = onInteract

	root.Anchored = walkSpeed == nil
	model.Parent = workspace

	if walkSpeed then
		humanoid.WalkSpeed = walkSpeed
		root:SetNetworkOwner(nil)
	end
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local tracks: { [string]: AnimationTrack } = {}
	local function getTrack(id: string): AnimationTrack
		if not tracks[id] then
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			tracks[id] = animator:LoadAnimation(animation)
			tracks[id].Looped = true
			tracks[id].Priority = Enum.AnimationPriority.Movement
		end
		return tracks[id]
	end
	-- A hurt citizen guards their ribs and limps at a slower pace after getting up.
	local injuredWalk = game:GetService("ReplicatedStorage").Animations.InjuredWalk:GetAttribute("AssetId") :: string
	local injuredIdle = game:GetService("ReplicatedStorage").Animations.InjuredIdle:GetAttribute("AssetId") :: string
	local gaitNow: number? = nil
	local gaitKey: string? = nil
	local function gait(speed: number)
		gaitNow = speed
		local injured = model:GetAttribute("Injured") == true
		local key = if injured then (if speed > 0 then injuredWalk else injuredIdle) else (if speed > 0 then WALK else IDLE)
		if key == gaitKey then
			local track = getTrack(key)
			track:AdjustSpeed(if speed > 0 then speed / (if injured then 8 else WALK_ANIMATION_SPEED) else 1)
			return
		end
		if gaitKey and tracks[gaitKey] then
			tracks[gaitKey]:Stop(0.15)
		end
		gaitKey = key
		local track = getTrack(key)
		if not track.IsPlaying then
			track:Play(0.15)
		end
		track:AdjustSpeed(if speed > 0 then speed / (if injured then 8 else WALK_ANIMATION_SPEED) else 1)
	end
	model:GetAttributeChangedSignal("Injured"):Connect(function()
		gait(gaitNow or 0)
	end)
	gait(walkSpeed or 0)

	-- Personality: the face they wear when nothing is going on.
	local number = tonumber(string.match(citizen.id, "%d+")) or 0
	local colors = model:FindFirstChildOfClass("BodyColors")
	if colors then
		(model:FindFirstChild("Head") :: BasePart).Color = colors.HeadColor3
	end
	local mood = MoodsValue.new(model, { seed = number, resting = RESTING[number % #RESTING + 1] })

	return { citizen = citizen, model = model, humanoid = humanoid, root = root, label = label, mood = mood, gait = gait, lootPrompt = lootPrompt }
end

return Bodies
