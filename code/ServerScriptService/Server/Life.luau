--!strict
-- Everyday life in Old Town: training at the gym, stocking shelves for money,
-- buying snacks and sleeping. The player's screen says how well they timed a
-- rep; everything that counts is decided here.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Stats = require(script.Parent.Stats)
local Saves = require(script.Parent.Saves)
local Actions = require(script.Parent.Actions)

local shared = ReplicatedStorage:WaitForChild("Life")
local trainEvent = shared.Train :: RemoteEvent
local noticeEvent = shared.Notice :: RemoteEvent
local playEvent = ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Play") :: RemoteEvent

local REPS = 8
local REP_ENERGY = 2.5
local GAIN = { [0] = 0.04, [1] = 0.2, [2] = 0.4 } -- missed, good, perfect
local REP_TIME = { Strength = 1.1, Stamina = 0.7, Toughness = 0.6 }
local POSE = { Strength = "LiftHold", Stamina = "Run", Toughness = "FightStance" }
local SNACK_PRICE, SNACK_ENERGY, SNACK_HEALTH = 5, 30, 15
local SNACK_BITES, SNACK_CARRY_LIMIT = 3, 5
local BOX_PAY, BOX_ENERGY = 4, 3
local START_MONEY = 20

local Life = {}
local combat: any
local sessions: { [Player]: any } = {}
local taken: { [Instance]: Player } = {} -- machines and beds in use

local function notice(player: Player, text: string)
	noticeEvent:FireClient(player, text)
end

local function add(player: Player, name: string, amount: number, most: number?)
	local value = (player:GetAttribute(name) :: number) + amount
	player:SetAttribute(name, math.clamp(value, 0, most or math.huge))
end

local function bodyOf(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, humanoid.RootPart
end

-- Free to start something new?
local function free(player: Player): boolean
	local character = player.Character
	return character ~= nil and not sessions[player] and not character:GetAttribute("Carrying")
		and not combat:isDown(player) and not combat.pins.of[player]
end

-------------------------------------------------- holding someone at a machine

local function begin(player: Player, place: Model, spot: CFrame, pose: string): any
	local character, _, root = bodyOf(player)
	if not character or not root or taken[place] or not free(player) then
		return nil
	end
	local session = { place = place, character = character, root = root, reps = 0, ready = os.clock() + 0.4 }
	sessions[player], taken[place] = session, player
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	root.CFrame = spot
	player:SetAttribute("Busy", true)
	character:SetAttribute("Pose", pose)
	return session
end

local function finish(player: Player, out: CFrame?)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player], taken[session.place] = nil, nil
	if session.prop then
		session.prop:Destroy()
	end
	if session.resting then
		for _, part in session.resting:GetChildren() do
			part.Transparency = 0
		end
	end
	player:SetAttribute("Busy", nil)
	session.character:SetAttribute("Pose", nil)
	-- If someone just tackled them off the machine, the pin holds them now.
	if session.root.Parent and not combat.pins.of[player] then
		if out then
			session.root.CFrame = out
		end
		session.root.Anchored = false
		if player.Character == session.character then
			session.root:SetNetworkOwner(player)
		end
	end
	if player.Parent then
		trainEvent:FireClient(player, "Stop")
	end
end

--------------------------------------------------------------------- training

-- A copy of the barbell in both hands. The arms move together, so holding it
-- with one of them is enough.
local function holdBar(session: any, machine: Model)
	local bar = machine:FindFirstChild("Barbell") :: Model
	local arm = session.character:FindFirstChild("Right Arm")
	if not bar or not arm then
		return
	end
	local copy = bar:Clone()
	for _, part in copy:GetChildren() do
		local rest = (bar.PrimaryPart :: BasePart).CFrame:ToObjectSpace((part :: BasePart).CFrame)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = arm, part :: BasePart
		weld.C0 = CFrame.new(-1.5, -1, -0.1) * rest
		weld.Parent = part;
		(part :: BasePart).Anchored = false;
		(part :: BasePart).Massless = true;
		(part :: BasePart).CanCollide = false;
		(part :: BasePart).CanQuery = false
	end
	copy.Parent = session.character
	for _, part in bar:GetChildren() do
		(part :: BasePart).Transparency = 1
	end
	session.prop, session.resting = copy, bar
end

-- Where to train on a machine (`into`, facing the right way) and where to
-- walk up to first (`stand`, a step back from it).
local function machineSpots(machine: Model, player: Player?): (CFrame, CFrame)
	local stat = machine:GetAttribute("Stat")
	local base = machine.PrimaryPart :: BasePart
	local spot = (base:FindFirstChild("Spot") :: Attachment).WorldCFrame * CFrame.new(0, 3, 0)
	local into, step = spot, CFrame.new(0, 0, 2.2) -- a step back
	if stat == "Stamina" then
		-- On the middle of the belt, facing the console. They walk up beside
		-- the back half of it (the back end is against the wall), on
		-- whichever side they came from, and step across onto it.
		local belt = machine:FindFirstChild("Belt", true) :: BasePart?
		local console = machine:FindFirstChild("Console", true) :: BasePart?
		local base = machine:FindFirstChild("Base", true) :: BasePart?
		if belt and console then
			into = Actions.facing(belt.Position + Vector3.new(0, belt.Size.Y / 2 + 3, 0), console.Position)
			local wide = (if base then math.min(base.Size.X, base.Size.Z) else 3.8) / 2 + 1.1
			local root = player and player.Character and player.Character.PrimaryPart
			local side = if root and into:PointToObjectSpace(root.Position).X < 0 then -1 else 1
			step = CFrame.new(side * wide, 0, 1.4)
		end
	elseif stat == "Toughness" then
		-- Facing the bag.
		local bag = machine:FindFirstChild("Bag")
		if bag and bag:IsA("Model") then
			into = Actions.facing(spot.Position, bag:GetPivot().Position)
		end
	elseif stat == "Strength" then
		-- Behind the bar, facing it.
		local bar = machine:FindFirstChild("Barbell")
		if bar and bar:IsA("Model") then
			into = Actions.facing(spot.Position, bar:GetPivot().Position)
		end
	end
	local stand = into * step
	local floor = Actions.onFloor(stand.Position, { machine })
	stand = if stat == "Stamina" then CFrame.new(floor) * into.Rotation else Actions.facing(floor, into.Position)
	return stand, into
end

local function canTrain(player: Player, machine: Model): boolean
	if taken[machine] then
		notice(player, "Someone is using that one")
		return false
	elseif (player:GetAttribute("Energy") :: number) < REP_ENERGY * REPS then
		notice(player, "Too tired. Get a snack or some sleep")
		return false
	end
	return free(player)
end

local function startTraining(player: Player, machine: Model)
	local stat = machine:GetAttribute("Stat") :: string
	if not canTrain(player, machine) then
		return
	end
	local stand, into = machineSpots(machine, player)
	local session = begin(player, machine, into, POSE[stat])
	if not session then
		return
	end
	session.stat, session.gained, session.out = stat, 0, stand
	if stat == "Strength" then
		holdBar(session, machine)
	end
	trainEvent:FireClient(player, "Start", stat, REPS, REP_TIME[stat], machine)
end

local function rep(player: Player, quality: any)
	local session = sessions[player]
	local now = os.clock()
	if not session or not session.stat or session.reps >= REPS or now < session.ready or GAIN[quality] == nil then
		return
	end
	session.ready = now + REP_TIME[session.stat] * 0.8 -- leaves room for uneven internet
	session.reps += 1
	add(player, "Energy", -REP_ENERGY, 100)
	session.gained += Stats.train(player, session.stat, GAIN[quality])
	for _, other in Players:GetPlayers() do
		if other ~= player then
			trainEvent:FireClient(other, "Rep", session.stat, quality, session.character, session.place)
		end
	end
	if session.reps >= REPS then
		task.delay(REP_TIME[session.stat] + 0.1, function()
			if sessions[player] == session then
				finish(player, session.out)
				notice(player, string.format("Set done: %s +%.1f", session.stat, session.gained))
			end
		end)
	end
end

------------------------------------------------------------ sleep, food, work

local function sleep(player: Player, bed: Model)
	local frame = bed.PrimaryPart :: BasePart
	local lie = (frame:FindFirstChild("Lie") :: Attachment).WorldCFrame * CFrame.new(0, 0.5, 0)
	local out = (frame:FindFirstChild("GetOut") :: Attachment).WorldCFrame * CFrame.new(0, 3, 0)
	if taken[bed] then
		notice(player, "Someone is already asleep in there")
		return
	end
	if player:GetAttribute("InCombat") then
		notice(player, "Not in the middle of a fight")
		return
	end
	local _, rested = bodyOf(player)
	if rested and (player:GetAttribute("Energy") :: number) >= 90 and rested.Health >= rested.MaxHealth * 0.9 then
		notice(player, "You're not tired")
		return
	end
	local session = begin(player, bed, lie, "Sleep")
	if not session then
		return
	end
	trainEvent:FireClient(player, "Sleep")
	task.wait(2.6) -- the screen is black by now
	if sessions[player] ~= session then
		return
	end
	local _, humanoid = bodyOf(player)
	if humanoid then
		humanoid.Health = humanoid.MaxHealth
	end
	player:SetAttribute("Energy", 100)
	add(player, "Day", 1)
	task.wait(1.2)
	if sessions[player] == session then
		finish(player, out)
	end
end

local function inventory(player: Player): Folder
	local folder = player:FindFirstChild("Inventory")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Inventory"
		folder.Parent = player
	end
	return folder :: Folder
end

local function snackItem(player: Player): IntValue
	local folder = inventory(player)
	local item = folder:FindFirstChild("SnackBar") :: IntValue?
	if not item then
		item = Instance.new("IntValue")
		item.Name = "SnackBar"
		item:SetAttribute("ItemId", "SnackBar")
		item:SetAttribute("DisplayName", "Snack Bar")
		item:SetAttribute("BitesRemaining", 0)
		item.Parent = folder
	end
	return item
end

local function canSnack(player: Player): boolean
	local _, humanoid = bodyOf(player)
	if not humanoid or not free(player) then
		return false
	elseif (player:GetAttribute("Money") :: number) < SNACK_PRICE then
		notice(player, "Not enough money. Stock some shelves")
		return false
	elseif snackItem(player).Value >= SNACK_CARRY_LIMIT then
		notice(player, "Your bag is full of snack bars")
		return false
	end
	return true
end

local function buySnack(player: Player)
	if not bodyOf(player) or (player:GetAttribute("Money") :: number) < SNACK_PRICE then
		return
	end
	local item = snackItem(player)
	if item.Value >= SNACK_CARRY_LIMIT then
		return
	end
	add(player, "Money", -SNACK_PRICE)
	item.Value += 1
	item:SetAttribute("BitesRemaining", (item:GetAttribute("BitesRemaining") or 0) + SNACK_BITES)
	notice(player, "Snack Bar added to your bag")
end

local function useItem(player: Player, itemKey: any, mode: any)
	if typeof(itemKey) ~= "string" or (mode ~= "Bite" and mode ~= "Whole") then
		return
	end
	if combat:isDown(player) or combat.pins.of[player] then
		return
	end
	if player:GetAttribute("InCombat") then
		notice(player, "Not in the middle of a fight")
		return
	end
	local item = inventory(player):FindFirstChild(itemKey)
	if not item or not item:IsA("IntValue") or item:GetAttribute("ItemId") ~= "SnackBar" then
		return
	end
	local _, humanoid = bodyOf(player)
	if not humanoid then
		return
	end
	local bites = item:GetAttribute("BitesRemaining")
	if type(bites) ~= "number" then
		bites = item.Value * SNACK_BITES
	end
	bites = math.floor(bites)
	if bites <= 0 then
		item:Destroy()
		return
	end
	if (player:GetAttribute("Energy") :: number) >= 100 and humanoid.Health >= humanoid.MaxHealth then
		notice(player, "You're not hungry")
		return
	end
	local servings = if mode == "Whole" then math.min(SNACK_BITES, bites) else 1
	bites -= servings
	add(player, "Energy", (SNACK_ENERGY / SNACK_BITES) * servings, 100)
	humanoid.Health = math.min(humanoid.Health + (SNACK_HEALTH / SNACK_BITES) * servings, humanoid.MaxHealth)
	playEvent:FireAllClients(player.Character, if mode == "Whole" then "SnackEatAll" else "SnackBite")
	if bites <= 0 then
		item:Destroy()
	else
		item:SetAttribute("BitesRemaining", bites)
		item.Value = math.ceil(bites / SNACK_BITES)
	end
	if mode == "Whole" then
		notice(player, "Ate the whole snack bar")
	else
		notice(player, tostring(bites) .. " bites left")
	end
end

-- The fridge's glass front is a door, hinged on one side, opening outwards.
type FridgeDoor = { closed: CFrame, open: CFrame, angle: NumberValue }
local fridgeDoors: { [Model]: FridgeDoor } = {}
local FRIDGE_SWING = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function fridgeDoor(fridge: Model): FridgeDoor?
	if fridgeDoors[fridge] then
		return fridgeDoors[fridge]
	end
	local glass = fridge:FindFirstChild("Glass", true) :: BasePart?
	if not glass then
		return nil
	end
	local closed = glass.CFrame
	local out = ((glass.Position - fridge:GetPivot().Position) * Vector3.new(1, 0, 1)).Unit
	-- Hinged on its widest side edge.
	local axis = if glass.Size.Z >= glass.Size.X then Vector3.zAxis else Vector3.xAxis
	local half = math.max(glass.Size.X, glass.Size.Z) / 2
	local hinge = closed * CFrame.new(axis * half)
	local function at(degrees: number): CFrame
		return hinge * CFrame.Angles(0, math.rad(degrees), 0) * CFrame.new(-axis * half)
	end
	-- Whichever way swings it out of the fridge, not into it.
	local sign = if (at(100).Position - closed.Position):Dot(out) > 0 then 1 else -1
	local angle = Instance.new("NumberValue")
	angle.Changed:Connect(function(value)
		glass.CFrame = at(value * sign)
	end)
	local door = { closed = closed, open = at(100 * sign), angle = angle }
	fridgeDoors[fridge] = door
	return door
end

local function swingFridge(fridge: Model, open: boolean)
	local door = fridgeDoor(fridge)
	if door then
		TweenService:Create(door.angle, FRIDGE_SWING, { Value = if open then 100 else 0 }):Play()
	end
end

-- Stand in front of the glass, facing it.
local function fridgeSpot(_player: Player, fridge: Model): (CFrame, CFrame?)
	local door = fridgeDoor(fridge)
	local front = if door then door.closed.Position else fridge:GetPivot().Position
	local out = ((front - fridge:GetPivot().Position) * Vector3.new(1, 0, 1)).Unit
	local position = Actions.onFloor(front + out * 2.6, { fridge })
	return Actions.facing(position, front), nil
end

-- A snack bar in their left hand.
local function holdSnack(player: Player)
	local arm = player.Character and player.Character:FindFirstChild("Left Arm") :: BasePart?
	if not arm or arm:FindFirstChild("Snack") then
		return
	end
	local bar = Instance.new("Part")
	bar.Name = "Snack"
	bar.Size = Vector3.new(0.35, 0.25, 0.9)
	bar.Color = Color3.fromHex("c0392b")
	bar.Material = Enum.Material.SmoothPlastic
	bar.CanCollide, bar.CanQuery, bar.CanTouch, bar.Massless = false, false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = arm, bar
	weld.C0 = CFrame.new(0, -1.1, -0.25)
	weld.Parent = bar
	bar.Parent = arm
end

local function dropSnack(player: Player)
	local arm = player.Character and player.Character:FindFirstChild("Left Arm")
	local bar = arm and arm:FindFirstChild("Snack")
	if bar then
		bar:Destroy()
	end
end

local function dropBox(character: Model)
	local box = character:FindFirstChild("CarriedBox")
	if box then
		box:Destroy()
	end
	character:SetAttribute("Carrying", nil)
	if character:GetAttribute("Pose") == "Carry" then
		character:SetAttribute("Pose", nil)
	end
end

local function canGrabBox(player: Player): boolean
	if not free(player) then
		return false
	elseif (player:GetAttribute("Energy") :: number) < BOX_ENERGY then
		notice(player, "Too tired. Get a snack or some sleep")
		return false
	end
	return true
end

local function grabBox(player: Player)
	local character = bodyOf(player)
	local torso = character and character:FindFirstChild("Torso")
	if not character or not torso or not canGrabBox(player) then
		return
	end
	local box = Instance.new("Part")
	box.Name = "CarriedBox"
	box.Size = Vector3.new(2.2, 1.7, 1.9)
	box.Color = Color3.fromHex("b98d5a")
	box.Material = Enum.Material.Cardboard
	box.CanCollide, box.CanQuery, box.Massless = false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = torso :: BasePart, box
	weld.C0 = CFrame.new(0, 0.35, -1.55)
	weld.Parent = box
	box.Parent = character
	character:SetAttribute("Carrying", true)
	character:SetAttribute("Pose", "Carry")
	notice(player, "Take it to the shelf by the wall")
end

local function canStock(player: Player): boolean
	local character = bodyOf(player)
	if not character then
		return false
	elseif not character:GetAttribute("Carrying") then
		notice(player, "Grab a box from the back first")
		return false
	end
	return true
end

local function stockShelf(player: Player)
	local character = bodyOf(player)
	if not character or not character:GetAttribute("Carrying") then
		return
	end
	dropBox(character)
	add(player, "Money", BOX_PAY)
	add(player, "Energy", -BOX_ENERGY, 100)
	notice(player, `+${BOX_PAY}`)
end

------------------------------------------------------------------------ setup

local function newBody(player: Player, character: Model)
	finish(player)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.MaxHealth = Stats.health(player)
	humanoid.Health = humanoid.MaxHealth
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < last and player.Character == character then
			finish(player) -- attacked: let go of everything
			dropBox(character)
		end
		last = health
	end)
end

local function newPlayer(player: Player)
	for _, name in Stats.names do
		player:SetAttribute(name, Stats.START)
	end
	player:SetAttribute("Energy", 100)
	player:SetAttribute("Money", START_MONEY)
	player:SetAttribute("Day", 1)
	inventory(player)
	player:GetAttributeChangedSignal("Toughness"):Connect(function()
		local _, humanoid = bodyOf(player)
		if humanoid then
			humanoid.MaxHealth = Stats.health(player)
		end
	end)
	player.CharacterAdded:Connect(function(character)
		newBody(player, character)
	end)
	if player.Character then
		newBody(player, player.Character)
	end
end

function Life.interrupt(player: Player)
	Actions.cancel(player)
	finish(player)
	local character = player.Character
	if character then dropBox(character) end
end

function Life.start(theCombat: any)
	combat = theCombat
	local useItemEvent = shared:FindFirstChild("UseItem") :: RemoteEvent?
	if not useItemEvent then
		useItemEvent = Instance.new("RemoteEvent")
		useItemEvent.Name = "UseItem"
		useItemEvent.Parent = shared
	end
	(useItemEvent :: RemoteEvent).OnServerEvent:Connect(useItem)
	Saves.keep("Energy", "Money", "Day", table.unpack(Stats.names))
	-- A saved Toughness raises their health; start them at full.
	Saves.whenLoaded(function(player)
		local _, humanoid = bodyOf(player)
		if humanoid then
			humanoid.MaxHealth = Stats.health(player)
			humanoid.Health = humanoid.MaxHealth
		end
	end)
	-- Everything here is a walk-up action (ReplicatedStorage.Actions).
	Actions.blocked = function(player: Player): boolean
		return combat:isDown(player) or combat.pins.of[player] ~= nil
	end
	for _, tag in { "Barbell", "Treadmill", "HeavyBag" } do
		Actions.bind(tag, {
			check = canTrain,
			spot = function(player: Player, machine: Model): (CFrame, CFrame?)
				return machineSpots(machine, player)
			end,
			effect = startTraining,
		})
	end
	Actions.bind("Bed", {
		spot = function(_player: Player, bed: Model): (CFrame, CFrame?)
			local frame = bed.PrimaryPart :: BasePart
			local out = (frame:FindFirstChild("GetOut") :: Attachment).WorldPosition
			return Actions.facing(Actions.onFloor(out, { bed }), frame.Position), nil
		end,
		effect = function(player: Player, bed: Model)
			task.spawn(sleep, player, bed)
		end,
	})
	Actions.bind("SnackFridge", {
		check = canSnack,
		spot = fridgeSpot,
		open = function(_player: Player, fridge: Model)
			swingFridge(fridge, true)
		end,
		prop = holdSnack,
		close = function(_player: Player, fridge: Model)
			swingFridge(fridge, false)
		end,
		effect = buySnack,
		finish = function(player: Player, fridge: Model)
			swingFridge(fridge, false)
			dropSnack(player)
		end,
	})
	Actions.bind("StockBoxes", { check = canGrabBox, effect = grabBox })
	Actions.bind("StockShelf", { check = canStock, effect = stockShelf })
	trainEvent.OnServerEvent:Connect(function(player, what, quality)
		local session = sessions[player]
		if what == "Rep" then
			rep(player, quality)
		elseif what == "Stop" and session and session.stat then
			finish(player, session.out) -- step off the machine
		end
	end)
	Players.PlayerAdded:Connect(newPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(newPlayer, player)
	end
	Players.PlayerRemoving:Connect(finish)
end

return Life