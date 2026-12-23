--!strict
-- Every part tagged "Door": swings inwards, closes itself after a while.
-- Press the prompt and you walk up and push it (Actions); run into it and you
-- shove it open without stopping (the Push event from the Actions script).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Actions = require(script.Parent.Actions)
local pushEvent = ReplicatedStorage:WaitForChild("Actions"):WaitForChild("Push") :: RemoteEvent

local CLOSES_AFTER = 6
local SWING = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SHOVE_SWING = TweenInfo.new(1.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SHOVE_REACH = 5 -- studs; only accept a real body contact

type Door = { part: BasePart, closed: CFrame, hinge: CFrame, isOpen: boolean, uses: number, angle: NumberValue, swingAngle: number }
local doors: { [BasePart]: Door } = {}

local Doors = {}

local function set(door: Door, open: boolean, fast: boolean?, swingAngle: number?)
	door.isOpen = open
	door.uses += 1
	door.part:SetAttribute("Open", open)
	local prompt = door.part:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		prompt.ActionText = if open then "Close" else "Open"
	end
	-- Turn round the hinge, so the edge sweeps an arc.
	if open and swingAngle then
		door.swingAngle = swingAngle
	end
	TweenService:Create(door.angle, if fast then SHOVE_SWING else SWING, { Value = if open then door.swingAngle else 0 }):Play()
	if open then
		local use = door.uses
		task.delay(CLOSES_AFTER, function()
			if door.uses == use then
				set(door, false)
			end
		end)
	end
end

local function swingAwayFrom(door: Door, player: Player?): number
	local root = player and player.Character and player.Character.PrimaryPart
	if not root then
		return 90
	end
	-- Positive rotation sends the free edge toward local -Z; choose the
	-- opposite sign to swing away from the side the player is standing on.
	return if door.closed:PointToObjectSpace(root.Position).Z < 0 then -90 else 90
end

function Doors.toggle(part: BasePart, player: Player?)
	local door = doors[part]
	if door then
		local opening = not door.isOpen
		set(door, opening, nil, if opening then swingAwayFrom(door, player) else nil)
	end
end

local function setUp(part: Instance)
	if not part:IsA("BasePart") or doors[part] then
		return
	end
	local closed = part.CFrame
	local half = part.Size.X / 2
	-- Hinged on one side, swinging inwards.
	local hinge = closed * CFrame.new(-half, 0, 0)
	local angle = Instance.new("NumberValue")
	angle.Changed:Connect(function(degrees)
		part.CFrame = hinge * CFrame.Angles(0, math.rad(degrees), 0) * CFrame.new(half, 0, 0)
	end)
	doors[part] = { part = part, closed = closed, hinge = hinge, isOpen = false, uses = 0, angle = angle, swingAngle = 90 }
	part:SetAttribute("Open", false)
	-- The prompt stays in the doorway: on the door itself it would swing away
	-- with it, out of reach from outside.
	-- Doors are pushed by walking into them; they no longer have an interact prompt.
	for _, prompt in part:GetDescendants() do
		if prompt:IsA("ProximityPrompt") then prompt:Destroy() end
	end
end

function Doors.start()
	for _, part in CollectionService:GetTagged("Door") do
		setUp(part)
	end
	CollectionService:GetInstanceAddedSignal("Door"):Connect(setUp)

	Actions.bind("Door", {
		-- Stand square in front of it, on whichever side they're on.
		spot = function(player: Player, part: BasePart): (CFrame, CFrame?)
			local door = doors[part]
			local root = player.Character and player.Character.PrimaryPart
			local closed = if door then door.closed else part.CFrame
			local side = if root and closed:PointToObjectSpace(root.Position).Z < 0 then -1 else 1
			local position = closed.Position + closed.LookVector * -side * 2.8
			position = Actions.onFloor(position, { part, player.Character :: Model })
			return Actions.facing(position, closed.Position), nil
		end,
		effect = function(player: Player, part: BasePart)
			Doors.toggle(part, player)
		end,
	})

	pushEvent.OnServerEvent:Connect(function(player: Player, part: any)
		local door = typeof(part) == "Instance" and doors[part]
		local root = player.Character and player.Character.PrimaryPart
		if not door or not root or door.isOpen or Actions.isActing(player) then
			return
		end
		if (root.Position - door.closed.Position).Magnitude > SHOVE_REACH then
			return
		end
		set(door, true, true, swingAwayFrom(door, player))
	end)
end

return Doors
