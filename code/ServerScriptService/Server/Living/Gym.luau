--!strict
-- Ironworks Gym. Three jobs and the members, all through map markers:
--   coach     clipboard at the front, walks over to whoever is training and
--             coaches them, writes on the board at the back
--   boxer     skips rope, works the heavy bag, stretches, cools down
--   cleaner   takes the mop from the closet, puts a wet-floor sign out, mops
--             the floor spots, puts it all back
-- Members go round a circuit: treadmill, heavy bag, deadlift, curls, stretch,
-- towel, water, a rest on a bench. Equipment marked PlayerFirst is a player's
-- the moment one comes near: an NPC never starts on it with a player close,
-- and steps off when one walks up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Markers = require(ReplicatedStorage:WaitForChild("Markers"))

local FLAT = Vector3.new(1, 0, 1)
local PLAYER_NEAR = 6

return function(Living: any)
local Place = Living.Place
local Actor = Living.Actor

local roomParams = OverlapParams.new()
roomParams.FilterType = Enum.RaycastFilterType.Include
roomParams.FilterDescendantsInstances = { workspace:WaitForChild("City") }

local Gym = setmetatable({}, { __index = Place })
Gym.__index = Gym

local function playerNear(position: Vector3, range: number): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and ((root.Position - position) * FLAT).Magnitude < range then
			return true
		end
	end
	return false
end

-- The equipment model a spot belongs to (its "Spot" attachment is nearest).
local function machineFor(model: Instance, spot: BasePart): Model?
	local best, bestD = nil, 6
	for _, m in model:GetChildren() do
		if m:IsA("Model") then
			local a = m:FindFirstChild("Spot")
			local p = if a and a:IsA("Attachment") then a.WorldPosition else m:GetPivot().Position
			local d = ((p - spot.Position) * FLAT).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

function Gym.new(_living: any, interior: any)
	local self = setmetatable(Place.new(interior, "gym"), Gym) :: any
	local model = self.model
	local function list(kind: string, activity: string): { BasePart }
		return self:find({ kind = kind, activity = activity, open = false, free = false })
	end
	self.spots = {
		run = list("Spot", "run"), lift = list("Spot", "lift"), bag = list("Spot", "bag"),
		stretch = list("Spot", "stretch"), towel = list("Spot", "towel"), curls = list("Spot", "curls"),
		drink = list("Spot", "drink"), rest = list("Spot", "rest"), watch = list("Spot", "watch"),
		mop = list("Work", "mop"), getmop = list("Work", "getmop")[1],
		coach = list("Work", "coach")[1], clipboard = list("Work", "clipboard")[1],
		jumprope = list("Work", "jumprope")[1],
	}
	-- the machines behind each spot
	self.machine = {} :: { [BasePart]: Model }
	for _, key in { "run", "lift", "bag" } do
		for _, spot in self.spots[key] do
			self.machine[spot] = machineFor(model, spot) :: any
		end
	end
	-- benches seat two: a hidden seat for each end
	self.benchSeats = {} :: { BasePart }
	local folder = workspace:FindFirstChild("LivingSpots") or Instance.new("Folder")
	folder.Name = "LivingSpots"
	folder.Parent = workspace
	for _, rest in self.spots.rest do
		local along = rest.CFrame.RightVector
		for _, s in { -1.6, 1.6 } do
			local seat = Instance.new("Part")
			seat.Name = "BenchSeat"
			seat.Anchored, seat.CanCollide, seat.CanQuery, seat.CanTouch = true, false, false, false
			seat.Transparency = 1
			seat.Size = rest.Size
			seat.CFrame = rest.CFrame + along * s
			seat:SetAttribute("Anim", "bench")
			seat:SetAttribute("Kind", "Spot")
			seat.Parent = folder
			table.insert(self.benchSeats, seat)
		end
	end
	-- dumbbells on the rack (props that get picked up)
	self.rackBells = {} :: { Model }
	local fit = model:FindFirstChild("Fitout")
	local rack = fit and fit:FindFirstChild("DumbbellRack")
	if rack then
		local tiers = {}
		for _, p in rack:GetChildren() do
			if p.Name == "Tier" and p:IsA("BasePart") then
				table.insert(tiers, p)
			end
		end
		for _, tier in tiers do
			for i = -2, 2 do
				local bell = Actor.newProp("Dumbbell")
				local top = tier.Position.Y + tier.Size.Y / 2
				Actor.put(nil, bell, CFrame.new(tier.Position + Vector3.new(i * 1.05, top - tier.Position.Y + 0.25, 0)) * CFrame.Angles(0, math.rad(90), 0))
				bell:SetAttribute("Home", bell:GetPivot())
				table.insert(self.rackBells, bell)
			end
		end
	end
	self.towels = {} :: { BasePart }
	local towelRack = fit and fit:FindFirstChild("TowelRack")
	for _, p in if towelRack then towelRack:GetChildren() else {} do
		if p.Name == "Towel" and p:IsA("BasePart") then
			table.insert(self.towels, p)
		end
	end
	return self
end

---------------------------------------------------------------- staffing

local ROLES = { Trainer = "coach", Coach = "coach", Boxer = "boxer", Cleaner = "cleaner" }

function Gym.hire(self: any, body: any)
	local role = ROLES[body.citizen.job or ""]
	if not role or self.staff[role] then
		role = nil
		for _, name in { "coach", "boxer", "cleaner" } do
			if not self.staff[name] then
				role = name
				break
			end
		end
	end
	if not role then
		return
	end
	local fn = self[role]
	self.staff[role] = Living.run(body, self, role, function(actor)
		fn(self, actor)
	end)
end

function Gym.staffed(self: any): boolean
	return true -- open to members whether or not the staff are in
end

function Gym.lost(self: any, actor: any)
	for role, who in self.staff do
		if who == actor then
			self.staff[role] = nil
		end
	end
	local index = table.find(self.customers, actor)
	if index then
		table.remove(self.customers, index)
	end
	-- put back what they had out
	if actor.barbell then
		local bar, home = actor.barbell.bar, actor.barbell.home
		if bar.Parent then
			bar:PivotTo(home)
		end
		actor.barbell = nil
	end
	for _, towel in self.towels do
		if towel:GetAttribute("TakenBy") == actor.body.citizen.id then
			towel:SetAttribute("TakenBy", nil)
			towel.Transparency = 0
		end
	end
	for _, bell in self.rackBells do
		if bell.Parent == nil or bell:GetAttribute("TakenBy") == actor.body.citizen.id then
			bell:SetAttribute("TakenBy", nil)
		end
	end
	if self.sign and self.sign.owner == actor then
		if self.sign.prop.Parent then
			self.sign.prop:Destroy()
		end
		self.sign = nil
	end
end

---------------------------------------------------------------- equipment helpers

-- A free piece of kit nobody (and no player) is on or near.
function Gym.freeKit(self: any, kind: string, actor: any): BasePart?
	local options = {}
	for _, spot in self.spots[kind] or {} do
		if Markers.isFree(spot) and not (spot:GetAttribute("PlayerFirst") and playerNear(spot.Position, PLAYER_NEAR)) then
			table.insert(options, spot)
		end
	end
	if #options == 0 then
		return nil
	end
	return options[actor.random:NextInteger(1, #options)]
end

-- Keep at it for a while; give way the moment a player walks up.
local function keepAt(actor: any, spot: BasePart, seconds: number): boolean
	local yields = spot:GetAttribute("PlayerFirst") == true
	local gaveWay = actor:waitFor(function()
		return yields and playerNear(spot.Position, PLAYER_NEAR - 1.5)
	end, seconds)
	return not gaveWay
end

-- Treadmill: on from the back end, face the console, jog, off the back.
function Gym.treadmill(self: any, actor: any, spot: BasePart)
	local m = self.machine[spot]
	local belt = m and m:FindFirstChild("Belt", true) :: BasePart?
	local console = m and m:FindFirstChild("Console", true) :: BasePart?
	if not belt or not console then
		return
	end
	local forward = ((console.Position - belt.Position) * FLAT).Unit
	local top = belt.Position.Y + belt.Size.Y / 2
	-- on and off from the side of the back half (the back end is against the wall)
	local across = forward:Cross(Vector3.yAxis)
	local floorY = belt.Position.Y - 0.5
	local behind: Vector3? = nil
	for _, sign in { 1, -1 } do
		local p = belt.Position - forward * 1.4 + across * sign * (belt.Size.Z / 2 + 1.35)
		local box = CFrame.new(p.X, floorY + 2.9, p.Z)
		local clear = true
		for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(2.2, 3.8, 2.2), roomParams) do
			if part.CanCollide then
				clear = false
				break
			end
		end
		if clear then
			behind = actor:standing(Vector3.new(p.X, belt.Position.Y + 2, p.Z))
			break
		end
	end
	if not behind then
		return
	end
	local on = Vector3.new(belt.Position.X, top + actor:hip() - 0.13, belt.Position.Z) + forward * 0.6 -- the jog's feet sit 0.13 low
	actor:walkTo(behind :: Vector3)
	actor:settle(CFrame.lookAt(behind :: Vector3, (behind :: Vector3) + forward), 0.3)
	actor:settle(CFrame.lookAt(on, on + forward), 0.6)
	actor:setClip("LJog")
	local stayed = keepAt(actor, spot, actor.random:NextNumber(20, 40))
	-- the jog sat 0.13 low; standing still on the belt needs the full hip
	local stand = Vector3.new(on.X, top + actor:hip(), on.Z)
	actor:setClip("LWait")
	actor:settle(CFrame.lookAt(stand, stand + forward), 0.2)
	actor:settle(CFrame.lookAt(behind :: Vector3, (behind :: Vector3) + forward), 0.6)
	actor:setClip(nil)
	if stayed then
		actor:loop("LCatchBreath", 2)
	end
end

-- Heavy bag: the bag swings a little on each punch.
function Gym.heavyBag(self: any, actor: any, spot: BasePart)
	local m = self.machine[spot]
	local bag = m and m:FindFirstChild("Bag") :: Model?
	local mount = bag and bag:FindFirstChild("Mount") :: BasePart?
	local at = actor:goTo(spot, false)
	if bag and mount then
		actor:face(bag:GetPivot().Position, true)
	end
	local home = bag and bag:GetPivot()
	local swing = Instance.new("NumberValue")
	if bag and mount and home then
		local pivot = CFrame.new(mount.Position)
		local axis = at.RightVector
		swing.Changed:Connect(function(v)
			bag:PivotTo(pivot * CFrame.fromAxisAngle(axis, math.rad(v)) * pivot:Inverse() * home)
		end)
	end
	actor:setClip("LBagWork")
	local hits = 0
	local marks = {
		hit = function()
			hits += 1
			TweenService:Create(swing, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = -4 }):Play()
			task.delay(0.2, function()
				TweenService:Create(swing, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { Value = 0 }):Play()
			end)
		end,
	}
	local length = actor.random:NextNumber(15, 25)
	actor:play("LBagWork", marks, length, function()
		return spot:GetAttribute("PlayerFirst") and playerNear(spot.Position, PLAYER_NEAR - 1.5) or false
	end)
	swing.Value = 0
	swing:Destroy()
	if bag and home then
		bag:PivotTo(home)
	end
end

-- Deadlift: the bar comes up with their hands and goes back down.
function Gym.deadlift(self: any, actor: any, spot: BasePart)
	local m = self.machine[spot]
	local bar = m and m:FindFirstChild("Barbell") :: Model?
	local at = actor:goTo(spot, false)
	if not bar then
		actor:loop("LStretchLoop", 6)
		return
	end
	local home = bar:GetPivot()
	actor.barbell = { bar = bar, home = home }
	local floorY = at.Position.Y - actor:hip()
	local liftTo = home.Position.Y + (floorY + 2.25 - home.Position.Y)
	local toBody = at.LookVector * -0.45
	local up = CFrame.new(home.Position.X, liftTo, home.Position.Z) * home.Rotation + toBody
	local marks = {
		up = function()
			local v = Instance.new("NumberValue")
			v.Changed:Connect(function(a)
				bar:PivotTo(home:Lerp(up, a))
			end)
			TweenService:Create(v, TweenInfo.new(0.72, Enum.EasingStyle.Sine), { Value = 1 }):Play()
			task.delay(0.8, function() v:Destroy() end)
		end,
		down = function()
			local v = Instance.new("NumberValue")
			v.Value = 1
			v.Changed:Connect(function(a)
				bar:PivotTo(home:Lerp(up, a))
			end)
			TweenService:Create(v, TweenInfo.new(0.68, Enum.EasingStyle.Sine), { Value = 0 }):Play()
			task.delay(0.75, function() v:Destroy() bar:PivotTo(home) end)
		end,
	}
	local reps = actor.random:NextInteger(3, 6)
	for _ = 1, reps do
		if spot:GetAttribute("PlayerFirst") and playerNear(spot.Position, PLAYER_NEAR - 1.5) then
			break
		end
		actor:play("LDeadlift", marks)
	end
	actor:wait(0.8)
	bar:PivotTo(home)
	actor.barbell = nil
	actor:loop("LCatchBreath", 2.5)
end

-- Curls: two dumbbells off the rack, a set, back on the rack.
function Gym.curls(self: any, actor: any, spot: BasePart)
	local free = {}
	for _, bell in self.rackBells do
		if not bell:GetAttribute("TakenBy") then
			table.insert(free, bell)
		end
	end
	if #free < 2 then
		return
	end
	local a, b = free[1], free[2]
	a:SetAttribute("TakenBy", actor.body.citizen.id)
	b:SetAttribute("TakenBy", actor.body.citizen.id)
	actor:goTo(spot)
	actor:play("LReachLow", {
		hand = function()
			actor:hold(a, "Right Arm")
			actor:hold(b, "Left Arm")
		end,
	})
	actor:loop("LCurl", actor.random:NextNumber(10, 16))
	actor:play("LReachLow", {
		hand = function()
			for _, bell in { a, b } do
				Actor.put(actor, bell, bell:GetAttribute("Home") :: CFrame)
				bell:SetAttribute("TakenBy", nil)
			end
		end,
	})
end

function Gym.towel(self: any, actor: any, spot: BasePart)
	local pick
	for _, t in self.towels do
		if not t:GetAttribute("TakenBy") then
			pick = t
			break
		end
	end
	actor:goTo(spot)
	if not pick then
		return
	end
	local held
	actor:play("LReachMid", {
		hand = function()
			pick:SetAttribute("TakenBy", actor.body.citizen.id)
			pick.Transparency = 1
			held = actor:hold("Towel", "Right Arm")
		end,
	})
	actor:play("LTowel")
	if held then
		actor:drop(held) -- into the hamper
	end
	task.delay(40, function()
		pick:SetAttribute("TakenBy", nil)
		pick.Transparency = 0
	end)
end

function Gym.water(self: any, actor: any, spot: BasePart)
	actor:goTo(spot)
	local cup
	actor:play("LReachMid", {
		hand = function()
			cup = actor:hold("CoffeeCup", "Right Arm")
		end,
	})
	actor:loop("LSip", actor.random:NextNumber(3, 5))
	if cup then
		actor:drop(cup)
	end
end

function Gym.rest(self: any, actor: any)
	for _, seat in self.benchSeats do
		if Markers.isFree(seat) and actor:claim(seat) then
			actor:sit(seat)
			local bottle = if actor.random:NextNumber() < 0.5 then actor:hold("WaterBottle") else nil
			actor:waitFor(function() return false end, actor.random:NextNumber(8, 15))
			if bottle then
				actor:drop(bottle)
			end
			actor:standUp()
			actor:release(seat)
			return
		end
	end
end

function Gym.stretch(self: any, actor: any, spot: BasePart, offset: number?)
	local base = Markers.standAt(spot)
	local p = actor:standing(base.Position + base.RightVector * (offset or 0))
	actor:walkTo(p)
	actor:settle(CFrame.lookAt(p, p + base.LookVector), 0.3)
	actor:loop("LStretchLoop", actor.random:NextNumber(7, 10))
end

---------------------------------------------------------------- members

local CIRCUIT = { "run", "bag", "lift", "curls", "stretch", "towel", "drink", "rest" }

function Gym.workout(self: any, actor: any, kind: string)
	if kind == "rest" then
		self:rest(actor)
		return
	end
	local spot = self:freeKit(kind, actor)
	if not spot or not actor:claim(spot) then
		return
	end
	local ok, problem = pcall(function()
		if kind == "run" then
			self:treadmill(actor, spot)
		elseif kind == "bag" then
			self:heavyBag(actor, spot)
		elseif kind == "lift" then
			self:deadlift(actor, spot)
		elseif kind == "curls" then
			self:curls(actor, spot)
		elseif kind == "stretch" then
			self:stretch(actor, spot, actor.random:NextNumber(-1.8, 1.8))
		elseif kind == "towel" then
			self:towel(actor, spot)
		elseif kind == "drink" then
			self:water(actor, spot)
		end
	end)
	actor:release(spot)
	if not ok then
		error(problem, 0)
	end
end

function Gym.member(self: any, actor: any)
	actor.stage = actor.stage or "arrive"
	if actor.stage == "arrive" then
		self:useDoor(actor, true)
		actor.stage = "train"
		actor.left = actor.random:NextInteger(3, 5)
	end
	if actor.stage == "train" then
		while (actor.left or 0) > 0 and self:isOpen() do
			local kind = CIRCUIT[actor.random:NextInteger(1, #CIRCUIT)]
			if kind == actor.lastKit then
				kind = "stretch"
			end
			actor.lastKit = kind
			self:workout(actor, kind)
			actor.left -= 1
			actor:loop(if actor.random:NextNumber() < 0.5 then "LCatchBreath" else "LWait", actor.random:NextNumber(1.5, 3))
		end
		actor.stage = "leave"
	end
	if actor.stage == "leave" then
		actor:releaseAll()
		self:useDoor(actor, false)
		self:release(actor)
	end
end
Gym.customer = Gym.member

---------------------------------------------------------------- staff

-- Somewhere beside the member, clear of kit and of other people, to watch from.
function Gym.watchSpot(self: any, target: any): Vector3?
	local cf = target.body.root.CFrame
	local p = cf.Position
	local floorY = p.Y - target:hip()
	for _, offset in { { 2.8, 0.8 }, { -2.8, 0.8 }, { 3.2, -0.5 }, { -3.2, -0.5 }, { 0.6, 3.2 }, { 0.6, -3.2 } } do
		local at = p + cf.RightVector * offset[1] + cf.LookVector * offset[2]
		local box = CFrame.new(at.X, floorY + 2.9, at.Z)
		local clear = true
		for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(2.6, 3.8, 2.6), roomParams) do
			if part.CanCollide or (part.CanQuery and part.Transparency < 0.9 and part.Size.Magnitude > 1.2 and part.Position.Y > floorY + 0.3) then
				clear = false
				break
			end
		end
		if clear then
			for body, _ in Living.actors do
				if body.root and body ~= target.body and ((body.root.Position - at) * FLAT).Magnitude < 2.2 then
					clear = false
					break
				end
			end
		end
		if clear then
			return Vector3.new(at.X, floorY + target:hip(), at.Z)
		end
	end
	return nil
end

function Gym.coach(self: any, actor: any)
	while true do
		local pick = actor.random:NextNumber()
		-- someone training? go and coach them
		local target
		local TRAINING = { LJog = true, LBagWork = true, LDeadlift = true, LCurl = true, LStretchLoop = true }
		for _, other in self.customers do
			local clip = other.body.root and other.body.model:GetAttribute("Clip")
			local name = if type(clip) == "string" then clip:match("^([^:]+)") else nil
			if name and TRAINING[name] and not other.moving then
				target = other
				break
			end
		end
		if pick < 0.45 and target then
			local p = target.body.root.Position
			local spot = self:watchSpot(target)
			local ok = spot ~= nil and pcall(function()
				actor:walkTo(spot :: Vector3)
			end)
			actor:check() -- still ours? (an interrupt that wasn't just "no way there")
			-- still where we planned around? (they may have stepped off)
			if ok and target.body.root and ((target.body.root.Position - p) * FLAT).Magnitude < 0.8 then
				actor:face(p, true)
				local board = actor:hold("Clipboard", "Left Arm")
				actor:setClip("LCoach")
				actor:waitFor(function()
					return not target.body.root or ((target.body.root.Position - p) * FLAT).Magnitude > 0.8
				end, actor.random:NextNumber(6, 10))
				actor:drop(board)
			end
		elseif pick < 0.65 and self.spots.clipboard then
			actor:goTo(self.spots.clipboard)
			local pencil = actor:hold("Pencil")
			actor:loop("LWrite", actor.random:NextNumber(4, 7))
			actor:drop(pencil)
		elseif self.spots.coach then
			actor:goTo(self.spots.coach, false)
			local board = actor:hold("Clipboard", "Left Arm")
			actor:loop(if actor.random:NextNumber() < 0.6 then "LCoach" else "LCheckWatch", actor.random:NextNumber(5, 9))
			actor:drop(board)
		else
			actor:loop("LWait", 4)
		end
	end
end

function Gym.boxer(self: any, actor: any)
	while true do
		local pick = actor.random:NextNumber()
		if pick < 0.35 and self.spots.jumprope then
			actor:goTo(self.spots.jumprope, false)
			-- the rope itself is drawn on each client, hand to hand, in time with the clip
			local hook = self.model:FindFirstChild("JumpRope", true)
			if hook and hook:IsA("BasePart") then
				hook.Transparency = 1
			end
			actor.body.model:SetAttribute("Rope", true)
			actor:loop("LJumpRope", actor.random:NextNumber(15, 25))
			actor.body.model:SetAttribute("Rope", nil)
			if hook and hook:IsA("BasePart") then
				hook.Transparency = 0
			end
		elseif pick < 0.7 then
			local spot = self:freeKit("bag", actor)
			if spot and actor:claim(spot) then
				local ok, problem = pcall(function()
					self:heavyBag(actor, spot)
				end)
				actor:release(spot)
				if not ok then
					error(problem, 0)
				end
			end
		elseif pick < 0.85 then
			local spot = self.spots.stretch[1]
			if spot then
				self:stretch(actor, spot, 0)
			end
		else
			self:workout(actor, if actor.random:NextNumber() < 0.5 then "drink" else "towel")
		end
		actor:loop("LCatchBreath", actor.random:NextNumber(2, 4))
	end
end

function Gym.cleaner(self: any, actor: any)
	while true do
		local closet = self.spots.getmop
		if closet and #self.spots.mop > 0 then
			actor:goTo(closet)
			local mop, bucket
			actor:play("LReachMid", {
				hand = function()
					mop = actor:hold("Mop", "Right Arm")
				end,
			})
			actor:play("LReachLow", {
				hand = function()
					bucket = actor:hold("Bucket", "Left Arm")
				end,
			})
			actor:arms("LCarryPole")
			local order = table.clone(self.spots.mop)
			for i = #order, 2, -1 do
				local j = actor.random:NextInteger(1, i)
				order[i], order[j] = order[j], order[i]
			end
			local done = 0
			for _, spot in order do
				if done >= 2 then
					break
				end
				-- not under someone's feet (players included)
				local busy = playerNear(spot.Position, 3.5)
				for body, other in Living.actors do
					if other ~= actor and body.root and ((body.root.Position - spot.Position) * FLAT).Magnitude < 3.5 then
						busy = true
					end
				end
				if busy then
					continue
				end
				done += 1
				local at = actor:goTo(spot, false)
				actor:arms(nil)
				if bucket then
					Actor.put(actor, bucket, CFrame.new(at.Position - Vector3.new(0, actor:hip() - 0.45, 0) + at.RightVector * 1.4) * at.Rotation)
				end
				if not self.sign then
					local sign = Actor.newProp("WetFloorSign")
					Actor.put(nil, sign, CFrame.new(at.Position - Vector3.new(0, actor:hip() - 1.02, 0) - at.RightVector * 1.6 + at.LookVector * 1.2) * at.Rotation)
					self.sign = { prop = sign, owner = actor }
				end
				actor:loop("LSweep", actor.random:NextNumber(8, 12))
				if bucket then
					actor:play("LReachLow", {
						hand = function()
							bucket = actor:hold(bucket, "Left Arm")
						end,
					})
				end
				actor:arms("LCarryPole")
			end
			if self.sign and self.sign.owner == actor then
				local sign = self.sign.prop
				task.delay(20, function()
					if sign.Parent then
						sign:Destroy()
					end
					if self.sign and self.sign.prop == sign then
						self.sign = nil
					end
				end)
			end
			actor:goTo(closet)
			actor:arms(nil)
			actor:play("LReachMid", {
				hand = function()
					if mop then
						actor:drop(mop)
					end
					if bucket then
						actor:drop(bucket)
					end
				end,
			})
		end
		-- a breather by the water cooler
		self:workout(actor, "drink")
		actor:loop("LWait", actor.random:NextNumber(6, 12))
	end
end

---------------------------------------------------------------- arrivals

function Gym.offerCustomer(self: any, body: any): boolean
	if not self:isOpen() or #self.customers >= 6 then
		return false
	end
	if self.random:NextNumber() > 0.3 then
		return false
	end
	body.corner = nil
	table.insert(self.interior.people, body.citizen.id)
	local actor = Living.run(body, self, "member", function(a)
		self:member(a)
	end)
	table.insert(self.customers, actor)
	return true
end

function Gym.seatGuest(self: any, body: any)
	if #self.customers >= 6 then
		return
	end
	local actor = Living.run(body, self, "member", function(a)
		if not a.stage then
			a.stage = "train"
			a.left = a.random:NextInteger(2, 4)
		end
		self:member(a)
	end)
	table.insert(self.customers, actor)
end

function Gym.tick(self: any)
	if not self:isOpen() then
		for _, actor in self.customers do
			actor.left = 0
		end
	end
end

return Gym
end
