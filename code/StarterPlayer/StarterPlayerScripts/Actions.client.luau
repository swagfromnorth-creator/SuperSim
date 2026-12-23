--!strict
-- This player's side of walk-up actions (ReplicatedStorage.Actions): when the
-- server says go, stop taking input, walk to the spot, turn to face it, step
-- in and play the animation, then hand control back.
-- Also: running into a closed door shoves it open without stopping.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Actions")
local LIST = require(shared :: ModuleScript)
local beginEvent = shared:WaitForChild("Begin") :: RemoteEvent
local arrivedEvent = shared:WaitForChild("Arrived") :: RemoteEvent
local finishEvent = shared:WaitForChild("Finish") :: RemoteEvent
local pushEvent = shared:WaitForChild("Push") :: RemoteEvent
local MoveTracks = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("MoveTracks"))
local MovePlayer = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("MovePlayer"))
local ContextActionService = game:GetService("ContextActionService")

-- Hold the movement keys while an action runs, so only the walk-up moves them.
local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local MOVE_KEYS = Controls.inputs("Move", "Dodge") -- walking, plus Space and Cross
local controls = {
	Disable = function(_: any)
		ContextActionService:BindActionAtPriority("ActionsHold", function()
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 1000, table.unpack(MOVE_KEYS))
	end,
	Enable = function(_: any)
		ContextActionService:UnbindAction("ActionsHold")
	end,
}

local WALK_GIVE_UP = 3.5 -- seconds
local TURN_TIME = 0.22
local FLAT = Vector3.new(1, 0, 1)

local current = 0 -- which action is running; 0 = none
local ended: { [number]: boolean } = {}

local function body(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and humanoid.RootPart then
		return humanoid, humanoid.RootPart
	end
	return nil, nil
end

-- Move the root from where it is to `goal` over `seconds`, holding it still.
local function glide(root: BasePart, goal: CFrame, seconds: number, id: number)
	local from = root.CFrame
	local started = os.clock()
	root.Anchored = true
	while current == id do
		local s = math.min((os.clock() - started) / seconds, 1)
		s = s * s * (3 - 2 * s)
		root.CFrame = from:Lerp(goal, s)
		if s >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end

local function letGo(id: number, track: AnimationTrack?)
	if current ~= id then
		return
	end
	current = 0
	local humanoid, root = body()
	if track and track.IsPlaying then
		track:Stop(0.2)
	end
	if humanoid and root then
		humanoid.AutoRotate = not player:GetAttribute("Busy")
		-- A set or a nap holds them in place from the server; leave that alone.
		if root.Anchored and not player:GetAttribute("Busy") then
			root.Anchored = false
		end
	end
	-- A set or a nap turns prompts off itself (LifeScreen) until it ends.
	ProximityPromptService.Enabled = not player:GetAttribute("Busy")
	controls:Enable()
end

beginEvent.OnClientEvent:Connect(function(tag: string, target: Instance, stand: CFrame, into: CFrame?)
	local info = LIST[tag]
	local humanoid, root = body()
	if not info or not humanoid or not root then
		return
	end
	current += 1
	local id = current
	controls:Disable()
	ProximityPromptService.Enabled = false

	-- Walk there.
	humanoid.AutoRotate = true
	humanoid:MoveTo(stand.Position)
	local started = os.clock()
	local checkAt, checkFrom = started + 0.5, root.Position
	while current == id do
		local away = ((root.Position - stand.Position) * FLAT).Magnitude
		local now = os.clock()
		if away < 0.8 or now - started > WALK_GIVE_UP then
			break
		end
		-- Someone in the way: stop where they are rather than keep pushing.
		if now >= checkAt then
			if ((root.Position - checkFrom) * FLAT).Magnitude < 0.4 then
				break
			end
			checkAt, checkFrom = now + 0.5, root.Position
		end
		RunService.Heartbeat:Wait()
	end
	humanoid:Move(Vector3.zero)
	humanoid:MoveTo(root.Position)
	if current ~= id then
		return
	end

	-- Face it.
	humanoid.AutoRotate = false
	local turnFrom = root.CFrame
	local turnTo = CFrame.new(root.Position) * stand.Rotation
	local turned = os.clock()
	while current == id do
		local s = math.min((os.clock() - turned) / TURN_TIME, 1)
		root.CFrame = CFrame.new(root.Position) * turnFrom.Rotation:Lerp(turnTo.Rotation, s * s * (3 - 2 * s))
		if s >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	if current ~= id then
		return
	end

	-- Go.
	arrivedEvent:FireServer()
	local track = if info.anim then MoveTracks.get(humanoid, info.anim) else nil
	if track then
		track:Play(0.12)
	end
	if into and info.stepIn then
		task.spawn(glide, root, into, info.stepIn, id)
	end
	task.delay(info.length + 2, letGo, id, track) -- in case the server never says
	local done = finishEvent.OnClientEvent:Wait()
	local _ = done
	letGo(id, track)
end)

-- The server cut it short (hurt, too far) before it got going.
finishEvent.OnClientEvent:Connect(function(done: boolean)
	if not done and current ~= 0 then
		letGo(current, nil)
	end
end)

-- Training or asleep: the server holds them in place facing the machine, so
-- the camera mustn't turn them round to face it.
player:GetAttributeChangedSignal("Busy"):Connect(function()
	local humanoid = body()
	if humanoid and current == 0 then
		humanoid.AutoRotate = not player:GetAttribute("Busy")
	end
end)

player.CharacterAdded:Connect(function()
	if current ~= 0 then
		current = 0
		ProximityPromptService.Enabled = true
		controls:Enable()
	end
end)

-------------------------------------------------------------- body-pushed doors

local PUSH_SPEED = 1.2 -- walking into the door is enough
local PUSH_AHEAD = 1.8 -- start only when the torso reaches the door
local pushedAt: { [Instance]: number } = {}
local heldShove: AnimationTrack? = nil
local heldDoor: Instance? = nil
local shoveStartedAt = 0

RunService.Heartbeat:Connect(function()
	local humanoid, root = body()
	if not humanoid or not root or current ~= 0 then
		if heldShove then heldShove:Stop(0.12); heldShove = nil; heldDoor = nil end
		return
	end
	local move = humanoid.MoveDirection * FLAT
	local contactDoor: BasePart? = nil
	for _, candidate in CollectionService:GetTagged("Door") do
		if not candidate:IsA("BasePart") then continue end
		local door = candidate :: BasePart
		local at = door.CFrame:PointToObjectSpace(root.Position)
		local heading = door.CFrame:VectorToObjectSpace(root.CFrame.LookVector * FLAT)
		local pushHeading = door.CFrame:VectorToObjectSpace(move)
		local close = math.abs(at.X) <= door.Size.X / 2 + 0.75
			and math.abs(at.Z) <= PUSH_AHEAD and math.abs(at.Y) <= door.Size.Y / 2 + 1
		local facingDoor = math.abs(heading.Z) > 0.25 and heading.Z * at.Z < 0
		if close and facingDoor then
			contactDoor = door
			if move.Magnitude * humanoid.WalkSpeed >= PUSH_SPEED and pushHeading.Z * at.Z < 0
				and not door:GetAttribute("Open") and os.clock() - (pushedAt[door] or 0) > 0.5 then
				pushedAt[door] = os.clock()
				pushEvent:FireServer(door)
			end
			break
		end
	end
	if contactDoor then
		if heldDoor ~= contactDoor then
			if heldShove then heldShove:Stop(0.1) end
			heldDoor = contactDoor
			heldShove = MoveTracks.get(humanoid, "DoorShove")
			shoveStartedAt = os.clock()
			if heldShove then heldShove:Play(0.08) end
		end
		-- Settle into the arm brace while still leaning into the door.
		if heldShove and humanoid.MoveDirection.Magnitude < 0.05 and os.clock() - shoveStartedAt > 0.28 then
			heldShove:AdjustSpeed(0)
		elseif heldShove and heldShove.Speed == 0 then
			heldShove:AdjustSpeed(1)
		end
	elseif heldShove then
		heldShove:Stop(0.12)
		heldShove = nil
		heldDoor = nil
	end
end)
