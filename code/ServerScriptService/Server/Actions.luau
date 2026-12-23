--!strict
-- Runs walk-up actions (see ReplicatedStorage.Actions for the list).
--
-- A script says what an action does with Actions.bind(tag, handler):
--   check(player, target) -> boolean    may they start? (say why with a notice)
--   spot(player, target) -> (stand, into?)
--                                       where to walk to, and where to step
--                                       into after (CFrames, facing the way
--                                       to face). Defaults to standing in
--                                       front of the prompt's part.
--   effect(player, target)             the real thing, at events.effect
--   [other event name](player, target) anything else on the timeline
--   finish(player, target, done)       cleanup; done = false if it was cut short
--
-- The player's screen walks them there and says when they've arrived; the
-- server checks they really are there, then runs the timeline. Getting hurt
-- on the way or during it cuts the action short.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Actions")
local LIST = require(shared)
local beginEvent = shared:WaitForChild("Begin") :: RemoteEvent
local arrivedEvent = shared:WaitForChild("Arrived") :: RemoteEvent
local finishEvent = shared:WaitForChild("Finish") :: RemoteEvent
local playEvent = ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Play") :: RemoteEvent

local ARRIVE_WITHIN = 3.5 -- studs from the spot they were sent to
local WALK_LIMIT = 5 -- seconds to get there before giving up

local Actions = {}

type Running = { tag: string, target: Instance, stand: CFrame, into: CFrame?, health: number, arrived: boolean }
local handlers: { [string]: any } = {}
local running: { [Player]: Running } = {}
local instantUntil: { [Player]: number } = {}
local instantActions: { [Player]: any } = {}

-- Set by whoever knows about fights: true while a player can't act.
Actions.blocked = function(_player: Player): boolean
	return false
end

local function humanoidOf(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and humanoid.RootPart then
		return humanoid, humanoid.RootPart
	end
	return nil, nil
end

local floorRay = RaycastParams.new()
floorRay.FilterType = Enum.RaycastFilterType.Exclude

-- Where someone standing at this spot has their root: 3 studs over the floor.
function Actions.onFloor(position: Vector3, ignore: { Instance }?): Vector3
	floorRay.FilterDescendantsInstances = ignore or {}
	local hit = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), floorRay)
	return if hit then Vector3.new(position.X, hit.Position.Y + 3, position.Z) else position
end

-- Facing `at`, standing at `position`, level.
function Actions.facing(position: Vector3, at: Vector3): CFrame
	local flat = Vector3.new(at.X, position.Y, at.Z)
	if (flat - position).Magnitude < 0.05 then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, flat)
end

local function partOf(target: Instance): BasePart?
	local prompt = target:FindFirstChildWhichIsA("ProximityPrompt", true)
	local part = prompt and prompt.Parent
	if part and part:IsA("BasePart") then
		return part
	elseif target:IsA("BasePart") then
		return target
	elseif target:IsA("Model") then
		return target.PrimaryPart
	end
	return nil
end

-- In front of the prompt's part, on the player's side of it.
local function defaultSpot(player: Player, target: Instance): (CFrame, CFrame?)
	local part = partOf(target)
	local _, root = humanoidOf(player)
	if not part or not root then
		return CFrame.new(), nil
	end
	-- Square on to whichever side of it they're on, level with where they are
	-- along it (a long shelf: no walking to the middle).
	local at = part.CFrame:PointToObjectSpace(root.Position)
	local half = part.Size / 2
	local function along(value: number, extent: number): number
		return if extent > 1 then math.clamp(value, -extent + 1, extent - 1) else 0
	end
	local face, stand
	if math.abs(at.X) - half.X > math.abs(at.Z) - half.Z then
		local side = if at.X < 0 then -1 else 1
		face = Vector3.new(side * half.X, 0, along(at.Z, half.Z))
		stand = face + Vector3.new(side * 2.2, 0, 0)
	else
		local side = if at.Z < 0 then -1 else 1
		face = Vector3.new(along(at.X, half.X), 0, side * half.Z)
		stand = face + Vector3.new(0, 0, side * 2.2)
	end
	local position = Actions.onFloor(part.CFrame:PointToWorldSpace(stand), { target, player.Character :: Model })
	return Actions.facing(position, part.CFrame:PointToWorldSpace(face)), nil
end

local function isFree(player: Player): boolean
	return running[player] == nil
		and instantActions[player] == nil
		and not player:GetAttribute("Busy")
		and not Actions.blocked(player)
end

function Actions.isActing(player: Player): boolean
	return running[player] ~= nil
end

local function stop(player: Player, done: boolean)
	local act = running[player]
	if not act then
		return
	end
	running[player] = nil
	player:SetAttribute("Acting", nil)
	local handler = handlers[act.tag]
	if handler.finish then
		task.spawn(handler.finish, player, act.target, done)
	end
	if player.Parent then
		finishEvent:FireClient(player, done)
	end
end
Actions.cancel = function(player: Player)
	stop(player, false)
	local action = instantActions[player]
	if action then
		instantActions[player] = nil
		local handler = handlers[action.tag]
		if handler and handler.finish then
			task.spawn(handler.finish, player, action.target, false)
		end
	end
end

-- Still going, and not hurt since it started?
local function still(player: Player, act: Running): boolean
	if running[player] ~= act then
		return false
	end
	local humanoid = humanoidOf(player)
	if not humanoid or humanoid.Health < act.health - 0.5 then
		stop(player, false)
		return false
	end
	return true
end

function Actions.start(player: Player, tag: string, target: Instance): boolean
	local handler, info = handlers[tag], LIST[tag]
	local humanoid = humanoidOf(player)
	if not handler or not info or not humanoid or not isFree(player) then
		return false
	end
	if handler.check and not handler.check(player, target) then
		return false
	end
	if info.instant then
		local now = os.clock()
		if now < (instantUntil[player] or 0) then
			return false
		end
		instantUntil[player] = now + 0.85
		local action = { tag = tag, target = target }
		instantActions[player] = action
		local character = player.Character
		if info.anim and character then
			playEvent:FireAllClients(character, info.anim)
		end
		for name, at in info.events do
			local run = if name == "effect" then handler.effect else handler[name]
			if run then
				if at <= 0 then
					run(player, target)
				else
					task.delay(at, function()
						if instantActions[player] == action and player.Parent and target:IsDescendantOf(workspace) then
							run(player, target)
						end
					end)
				end
			end
		end
		task.delay(info.length, function()
			if instantActions[player] == action then
				instantActions[player] = nil
				if handler.finish then
					handler.finish(player, target, true)
				end
			end
		end)
		return true
	end
	local stand, into = (handler.spot or defaultSpot)(player, target)
	local act: Running = { tag = tag, target = target, stand = stand, into = into, health = humanoid.Health, arrived = false }
	running[player] = act
	player:SetAttribute("Acting", tag)
	beginEvent:FireClient(player, tag, target, stand, into)
	task.delay(WALK_LIMIT, function()
		if running[player] == act and not act.arrived then
			stop(player, false)
		end
	end)
	return true
end

arrivedEvent.OnServerEvent:Connect(function(player: Player)
	local act = running[player]
	local _, root = humanoidOf(player)
	if not act or act.arrived or not root then
		return
	end
	local function away(spot: CFrame?): number
		return if spot then ((root.Position - spot.Position) * Vector3.new(1, 0, 1)).Magnitude else math.huge
	end
	if math.min(away(act.stand), away(act.into)) > ARRIVE_WITHIN then
		stop(player, false)
		return
	end
	if not still(player, act) then
		return
	end
	act.arrived = true
	local handler, info = handlers[act.tag], LIST[act.tag]
	for name, at in info.events do
		local run = if name == "effect" then handler.effect else handler[name]
		if run then
			task.delay(at, function()
				if still(player, act) then
					run(player, act.target)
				end
			end)
		end
	end
	task.delay(info.length, function()
		if running[player] == act then
			stop(player, true)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	Actions.cancel(player)
	instantUntil[player] = nil
end)

-- Every prompt inside anything with this tag starts the action.
function Actions.bind(tag: string, handler: any)
	assert(LIST[tag], `[Actions] add {tag} to ReplicatedStorage.Actions first`)
	handlers[tag] = handler
	local function connect(target: Instance)
		if not target:IsDescendantOf(workspace) then
			return -- a stored copy, not the real thing
		end
		local prompt = if target:IsA("ProximityPrompt") then target else target:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(player)
				Actions.start(player, tag, target)
			end)
		end
	end
	for _, target in CollectionService:GetTagged(tag) do
		connect(target)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(connect)
end

return Actions
