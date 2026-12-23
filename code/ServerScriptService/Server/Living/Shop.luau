--!strict
-- Rosa's Corner Goods. Two jobs and the customers, all through map markers:
--   cashier   at the till: scans what a customer puts down, bags it, rings it
--             up (the register drawer opens only while they stand at the till),
--             takes the money, hands the bag over. Quiet: leans, counts, sweeps.
--   stocker   fetches a box from the back and refills the shelf rows people
--             have bought from. Quiet: faces the shelves, sweeps.
-- Customers browse the shelves and take things off them (the row they took
-- from gets shorter), maybe a drink from the cooler, queue, pay and leave.
-- Cooler doors swing out: a door opens or shuts only when its swing is clear
-- of everyone (NPCs and players), and whoever opens it stands outside the swing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Markers = require(ReplicatedStorage:WaitForChild("Markers"))

local FLAT = Vector3.new(1, 0, 1)
local UNITS = 3 -- how many a full row sells before it is bare

return function(Living: any)
local Place = Living.Place
local Actor = Living.Actor

local Shop = setmetatable({}, { __index = Place })
Shop.__index = Shop

local function one(list: { BasePart }): BasePart?
	return list[1]
end

---------------------------------------------------------------- the shelves

local function setUnits(block: BasePart, units: number)
	local full = block:GetAttribute("FullZ") :: number
	local centre = block:GetAttribute("FullPos") :: Vector3
	units = math.clamp(units, 0, UNITS)
	block:SetAttribute("Units", units)
	local length = full * (0.3 + 0.7 * units / UNITS)
	block.Size = Vector3.new(block.Size.X, block.Size.Y, length)
	-- the back end stays put; the row gets shorter from the front end
	block.Position = Vector3.new(centre.X, centre.Y, centre.Z - full / 2 + length / 2)
end

local function units(block: BasePart): number
	return (block:GetAttribute("Units") :: number?) or UNITS
end

---------------------------------------------------------------- the cooler

type Door = { model: Model, closed: CFrame, hinge: CFrame, sign: number, open: boolean, angle: NumberValue, busy: boolean }

local function makeDoor(model: Model): Door
	local closed = model:GetPivot()
	local hx, hz = model:GetAttribute("HingeX") :: number, model:GetAttribute("HingeZ") :: number
	local hinge = CFrame.new(hx, closed.Position.Y, hz)
	local angle = Instance.new("NumberValue")
	local door = { model = model, closed = closed, hinge = hinge, sign = model:GetAttribute("OpenSign") :: number, open = false, angle = angle, busy = false }
	angle.Changed:Connect(function(degrees)
		model:PivotTo(hinge * CFrame.Angles(0, math.rad(degrees), 0) * hinge:Inverse() * closed)
	end)
	return door
end

-- Is anyone (but the one opening it) inside the quarter circle the door sweeps?
local swingParams = OverlapParams.new()
swingParams.FilterType = Enum.RaycastFilterType.Exclude
local function swingClear(door: Door, except: Model?): boolean
	local h = door.hinge.Position
	local centre = Vector3.new(h.X - 1.15, h.Y, h.Z - door.sign * 1.15)
	swingParams.FilterDescendantsInstances = { workspace:FindFirstChild("City") :: Instance, door.model }
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(centre), Vector3.new(2.4, 6, 2.4), swingParams) do
		local model = part:FindFirstAncestorOfClass("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") and model.Parent ~= workspace do
			model = model.Parent and model.Parent:FindFirstAncestorOfClass("Model")
		end
		if model and model ~= except and model:FindFirstChildOfClass("Humanoid") then
			return false
		end
	end
	return true
end

local function swing(door: Door, open: boolean)
	door.open = open
	door.model:SetAttribute("Open", open)
	TweenService:Create(door.angle, TweenInfo.new(if open then 0.7 else 0.55, Enum.EasingStyle.Sine), { Value = if open then 100 * door.sign else 0 }):Play()
end

---------------------------------------------------------------- set up

function Shop.new(_living: any, interior: any)
	local self = setmetatable(Place.new(interior, "shop"), Shop) :: any
	local model = self.model
	local function list(kind: string, activity: string): { BasePart }
		return self:find({ kind = kind, activity = activity, open = false, free = false })
	end
	self.spots = {
		till = one(list("Work", "till")),
		pay = one(list("Spot", "pay")),
		carry = one(list("Work", "carry")),
		count = one(list("Spot", "count")),
	}
	self.browse = list("Spot", "browse")
	self.queue = {} :: { any }
	-- every row of goods on the shop-floor shelf
	self.blocks = {} :: { BasePart }
	local shelf = model:FindFirstChild("Shelf")
	for _, part in if shelf then shelf:GetDescendants() else {} do
		if part:IsA("BasePart") and part.Name == "Goods" then
			if not part:GetAttribute("FullZ") then
				part:SetAttribute("FullZ", part.Size.Z)
				part:SetAttribute("FullPos", part.Position)
			end
			table.insert(self.blocks, part)
		end
	end
	-- the cooler
	self.doors = {} :: { Door }
	self.drinks = {} :: { BasePart }
	local cooler = model:FindFirstChild("Fridge")
	if cooler then
		local doors = cooler:FindFirstChild("Doors")
		for _, m in if doors then doors:GetChildren() else {} do
			if m:IsA("Model") then
				table.insert(self.doors, makeDoor(m))
			end
		end
		local drinks = cooler:FindFirstChild("Drinks")
		for _, d in if drinks then drinks:GetChildren() else {} do
			if d:IsA("BasePart") then
				table.insert(self.drinks, d)
			end
		end
	end
	local fit = model:FindFirstChild("Fitout")
	self.register = fit and fit:FindFirstChild("CashRegister")
	self:makePile()
	return self
end

-- Stock boxes waiting at the back, on top of the big delivery box nearest
-- the carry spot that has nothing on it. The stocker lifts them off one by
-- one; an empty place is filled again later (a delivery), unseen.
function Shop.makePile(self: any)
	self.pile = {}
	local boxes = self.model:FindFirstChild("Boxes")
	local carry = self.spots.carry
	if not boxes or not carry then
		return
	end
	local best, bestD
	for _, big in boxes:GetDescendants() do
		if big:IsA("BasePart") and big.Size.X >= 2.8 and big.Size.Z >= 2.8 then
			local top = big.Position.Y + big.Size.Y / 2
			local free = true
			for _, other in boxes:GetDescendants() do
				if other ~= big and other:IsA("BasePart") and other.Position.Y > top - 0.1 and ((other.Position - big.Position) * FLAT).Magnitude < 2 then
					free = false
				end
			end
			local d = ((big.Position - carry.Position) * FLAT).Magnitude
			if free and (not bestD or d < bestD) then
				best, bestD = big, d
			end
		end
	end
	if not best then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "StockPile"
	folder.Parent = self.model
	self.pileFolder = folder
	-- which face of the big box looks out at the room (toward the carry spot)
	local rel = best.CFrame:PointToObjectSpace(carry.Position)
	local out = if math.abs(rel.X) > math.abs(rel.Z) then best.CFrame.RightVector * math.sign(rel.X) else best.CFrame.LookVector * -math.sign(rel.Z)
	local along = out:Cross(Vector3.yAxis)
	local half = if math.abs(rel.X) > math.abs(rel.Z) then best.Size.X / 2 else best.Size.Z / 2
	local top = best.Position.Y + best.Size.Y / 2
	local floorY = best.Position.Y - best.Size.Y / 2
	-- one on top (waist height), facing the room the way it is carried
	local onTop = Vector3.new(best.Position.X, top + 0.7, best.Position.Z) + out * (half - 0.75)
	-- the map's box Slot marker wins: the box sits right on it, on whatever surface is under it
	local markers = self.model:FindFirstChild("Markers")
	for _, mk in (markers and markers:GetChildren() or {}) do
		if mk:IsA("BasePart") and mk:GetAttribute("Holds") == "box" then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { boxes }
			local hit = workspace:Raycast(mk.Position + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), params)
			local y = if hit then hit.Position.Y else mk.Position.Y - 0.5
			onTop = Vector3.new(mk.Position.X, y + 0.7, mk.Position.Z)
			break
		end
	end
	table.insert(self.pile, { cf = CFrame.lookAt(onTop, onTop - out), out = out, low = false, box = nil, emptied = 0 })
	-- one on the floor beside it, wherever there is room
	local sideHalf = if math.abs(rel.X) > math.abs(rel.Z) then best.Size.Z / 2 else best.Size.X / 2
	for _, sign in { 1, -1 } do
		local p = Vector3.new(best.Position.X, floorY + 0.7, best.Position.Z) + along * sign * (sideHalf + 1.15) + out * (half - 0.75)
		local clear = true
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(p + Vector3.new(0, 0.1, 0)), Vector3.new(2.1, 1.3, 2.1)) do
			if part.CanCollide and part.Name ~= "Floor" and not part:IsDescendantOf(folder) then
				clear = false
				break
			end
		end
		-- room to stand in front of it too
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(p + out * 1.6 + Vector3.new(0, 1.8, 0)), Vector3.new(1.6, 3.2, 1.2)) do
			if part.CanCollide then
				clear = false
				break
			end
		end
		if clear then
			table.insert(self.pile, { cf = CFrame.lookAt(p, p - out), out = out, low = true, box = nil, emptied = 0 })
			break
		end
	end
	for _, slot in self.pile do
		self:refill(slot)
	end
end

function Shop.refill(self: any, slot: any)
	local box = Actor.newProp("StockBox")
	for _, part in box:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = part == box.PrimaryPart
		end
	end
	box:PivotTo(slot.cf)
	local solid = box.PrimaryPart :: BasePart
	solid.CanCollide = true -- solid on the pile; picked up, it goes quiet again
	box.Parent = self.pileFolder
	slot.box = box
end

-- Empty places come back after a while, when no player is close by.
function Shop.restock(self: any)
	for _, slot in self.pile or {} do
		if not slot.box and os.clock() - slot.emptied > 75 then
			local seen = false
			for _, player in game:GetService("Players"):GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and (root.Position - slot.cf.Position).Magnitude < 22 then
					seen = true
				end
			end
			if not seen then
				self:refill(slot)
			end
		end
	end
end

---------------------------------------------------------------- staffing

local ROLES = { Shopkeeper = "cashier", Cashier = "cashier", Stocker = "stocker" }

function Shop.hire(self: any, body: any)
	local role = ROLES[body.citizen.job or ""]
	if not role or self.staff[role] then
		role = nil
		for _, name in { "cashier", "stocker" } do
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

function Shop.staffed(self: any): boolean
	return self.staff.cashier ~= nil
end

function Shop.lost(self: any, actor: any)
	for role, who in self.staff do
		if who == actor then
			self.staff[role] = nil
		end
	end
	for _, list in { self.customers, self.queue } do
		local index = table.find(list, actor)
		while index do
			table.remove(list, index)
			index = table.find(list, actor)
		end
	end
	for _, item in actor.onCounter or {} do
		if item.Parent then
			item:Destroy()
		end
	end
	actor.onCounter = nil
	-- shut any cooler door they left open (when it can swing shut)
	for _, door in self.doors do
		if door.busy == actor then
			door.busy = false
			task.spawn(function()
				for _ = 1, 20 do
					if swingClear(door, nil) then
						swing(door, false)
						return
					end
					task.wait(0.5)
				end
			end)
		end
	end
	-- Nobody left: full shelves for next time.
	if next(self.staff) == nil and #self.customers == 0 then
		for _, block in self.blocks do
			setUnits(block, UNITS)
		end
		for _, drink in self.drinks do
			drink.Transparency = 0
			for _, c in drink:GetChildren() do
				if c:IsA("BasePart") then
					c.Transparency = 0
				end
			end
		end
	end
end

---------------------------------------------------------------- helpers

-- Where the cashier is, and the counter around them (in their frame).
local function tillFrame(self: any): CFrame?
	local cashier = self.staff.cashier
	if cashier and cashier.atTill then
		return cashier.atTill
	end
	return nil
end

-- The point on top of whatever is under a spot (a counter, a shelf).
local downParams = RaycastParams.new()
downParams.FilterType = Enum.RaycastFilterType.Include
local function surfaceAt(self: any, p: Vector3): Vector3
	downParams.FilterDescendantsInstances = { self.model }
	local hit = workspace:Raycast(p + Vector3.new(0, 2, 0), Vector3.new(0, -4, 0), downParams)
	return if hit then hit.Position else p
end

local function newItem(color: Color3, size: Vector3?): Model
	local m = Instance.new("Model")
	m.Name = "Item"
	local p = Instance.new("Part")
	p.Name = "Handle"
	p.Size = size or Vector3.new(0.3, 0.45, 0.3)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.Anchored = true
	p.Parent = m
	m.PrimaryPart = p
	return m
end

-- Turn toward something only part of the way: a whole-body turn at a shelf
-- swings a shoulder into it. The reach clip does the rest.
local function faceToward(actor: any, point: Vector3, base: CFrame)
	local root = actor.body.root
	local look = (base.LookVector * FLAT).Unit -- from the spot's facing, not the last turn
	local want = ((point - root.Position) * FLAT)
	if want.Magnitude < 0.1 then
		return
	end
	local blend = (look + want.Unit * 0.5)
	actor:face(root.Position + blend.Unit * 3, true)
end

local function reachFor(height: number): string
	-- height above the floor
	if height < 1.9 then
		return "LReachLow"
	elseif height > 4.2 then
		return "LReachHigh"
	end
	return "LReachMid"
end

local function freeBrowse(self: any, actor: any, near: Vector3?): BasePart?
	local best, bestD = nil, math.huge
	for _, spot in self.browse do
		if Markers.isFree(spot) then
			local d = if near then ((spot.Position - near) * FLAT).Magnitude else actor.random:NextNumber()
			if d < bestD then
				best, bestD = spot, d
			end
		end
	end
	return best
end

-- The rows a person at a spot can reach.
local function rowsAt(self: any, spot: BasePart): { BasePart }
	local look = (spot.CFrame.LookVector * FLAT).Unit
	local out = {}
	for _, block in self.blocks do
		local off = (block:GetAttribute("FullPos") :: Vector3 - spot.Position) * FLAT
		local ahead = off:Dot(look)
		local across = (off - look * ahead).Magnitude
		if ahead > 0.5 and ahead < 3.5 and across < 2.4 then
			table.insert(out, block)
		end
	end
	return out
end

---------------------------------------------------------------- the cashier

function Shop.cashier(self: any, actor: any)
	local till = self.spots.till
	if not till then
		actor:loop("LWait", 5)
		return
	end
	while true do
		-- at the till, facing the counter; the drawer has room behind them
		local at = actor:goTo(till, nil, 0.95)
		actor.atTill = at
		local idle = 0
		while true do
			local customer = self.queue[1]
			if customer and customer.ready and not customer.done then
				self:serve(actor, customer)
				idle = 0
			else
				local pick = actor.random:NextNumber()
				if idle > 30 and pick < 0.25 and #self.queue == 0 and not (self.sweeper and self.sweeper ~= actor and self.sweeper.alive) then
					break -- go and sweep
				end
				local clip = if pick < 0.45 then "LLeanCounter" elseif pick < 0.7 then "LCheckWatch" elseif pick < 0.85 then "LCount" else "LWait"
				local cash = if clip == "LCount" then actor:hold("Cash") else nil
				actor:setClip(clip)
				local t = 0
				local length = actor.random:NextNumber(3, 6)
				repeat
					actor:wait(0.25)
					t += 0.25
				until t >= length or (self.queue[1] and self.queue[1].ready and not self.queue[1].done)
				if cash then
					actor:drop(cash)
				end
				idle += t
			end
		end
		actor.atTill = nil
		-- a sweep round the floor, back when someone needs serving
		if self.sweeper and self.sweeper ~= actor and self.sweeper.alive then
			-- someone's already on the floor: back to the till
			actor:wait(0.1)
		else
			self.sweeper = actor
			local spot = self.spots.count or till
			local ok, err = pcall(function()
				actor:goTo(spot, false)
				local broom = actor:hold("Broom")
				actor:setClip("LSweep")
				actor:waitFor(function()
					return #self.queue > 0
				end, actor.random:NextNumber(6, 10))
				actor:drop(broom)
			end)
			if self.sweeper == actor then self.sweeper = nil end
			if not ok then error(err, 0) end
		end
	end
end

-- One customer's things: scan, bag, ring up, money, bag over.
function Shop.serve(self: any, actor: any, customer: any)
	local at = actor.atTill :: CFrame
	local right = at.RightVector
	local scanned = surfaceAt(self, at.Position + at.LookVector * 1.45 - right * 0.75)
	for i, item in table.clone(customer.onCounter or {}) do
		if not item.Parent then
			continue
		end
		local held
		actor:play("LScan", {
			take = function()
				held = actor:hold(item, "Right Arm")
			end,
			drop = function()
				if held then
					Actor.put(actor, held, CFrame.new(scanned + Vector3.new(0, 0.23, i * 0.05)))
				end
			end,
		})
	end
	-- into a bag
	local bag = Actor.newProp("ShopBag")
	Actor.put(nil, bag, CFrame.new(scanned + Vector3.new(0, 0.68, 0)) * at.Rotation)
	local list = customer.onCounter or {}
	local n = 0
	while n < #list do
		actor:play("LBag", {
			bag = function()
				n += 1
				local item = list[n]
				if item and item.Parent then
					item:Destroy()
				end
			end,
		})
	end
	customer.onCounter = {}
	-- ring it up: the drawer opens on the first key, while they stand here
	local rung = false
	if self.register then
		actor:face(self.register:GetPivot().Position, true)
	end
	actor:play("LTill", {
		key = function()
			if not rung and self.register then
				rung = true
				require(script.Parent.Parent.Fixtures).ring(self.register, 3)
			end
		end,
	})
	actor:face(at.Position + at.LookVector, true)
	customer.total = true
	actor:setClip("LWait")
	actor:waitFor(function()
		return customer.paid == true
	end, 10)
	actor:play("LHandOver", {
		hand = function()
			if bag.Parent and customer.body.model.Parent then
				customer:hold(bag, "Right Arm")
				customer.bag = bag
			elseif bag.Parent then
				bag:Destroy()
			end
		end,
	})
	if bag.Parent and not customer.bag then
		bag:Destroy()
	end
	customer.done = true
end

---------------------------------------------------------------- the stocker

function Shop.stocker(self: any, actor: any)
	while true do
		-- the emptiest row
		local worst, least = nil, UNITS
		for _, block in self.blocks do
			if units(block) < least then
				worst, least = block, units(block)
			end
		end
		self:restock()
		local slot
		for _, s in self.pile or {} do
			if s.box then
				slot = s
				break
			end
		end
		if worst and self.spots.carry and not slot and self.pile and #self.pile > 0 then
			-- the pile is used up: wait for the delivery
			actor:goTo(self.spots.carry)
			actor:loop("LCheckWatch", actor.random:NextNumber(4, 7))
		elseif worst and self.spots.carry then
			-- a box from the pile at the back: step up to it, hands on its
			-- sides, lift it in to the chest
			local box
			if slot then
				local stand = actor:standing(slot.cf.Position + slot.out * 1.3 + Vector3.new(0, 1, 0))
				actor:walkTo(stand)
				actor:face(slot.cf.Position, true)
				local lean = if slot.low
					then CFrame.new(0, -1.2, -0.25) * CFrame.fromEulerAnglesYXZ(math.rad(-36), 0, 0)
					else CFrame.new(0, -0.3, -0.15) * CFrame.fromEulerAnglesYXZ(math.rad(-26), 0, 0)
				actor:play(if slot.low then "LLiftBoxLow" else "LLiftBox", {
					grab = function()
						local lying = slot.box
						slot.box = nil
						slot.emptied = os.clock()
						if lying then
							for _, part in lying:GetDescendants() do
								if part:IsA("BasePart") then
									part.Anchored = false
								end
							end
							box = actor:holdFrom(lying, lean, if slot.low then 0.8 else 0.6)
						end
					end,
				})
			else
				actor:goTo(self.spots.carry)
				actor:play("LReachLow", {
					hand = function()
						box = actor:hold("StockBox")
					end,
				})
			end
			actor:arms("LCarryBox")
			local spot = freeBrowse(self, actor, worst:GetAttribute("FullPos") :: Vector3)
			if spot and actor:claim(spot) then
				local at = actor:goTo(spot)
				actor:arms(nil)
				-- the box down at their feet, in front, both hands
				local boxAt
				actor:play("LSetBoxLow", {
					release = function()
						if box then
							local p = at.Position + at.LookVector * 1.4
							local floorY = Actor.floorAt(p, 2, 6) or (p.Y - actor:hip())
							boxAt = CFrame.new(p.X, floorY + 0.7, p.Z) * at.Rotation
							Actor.put(actor, box, boxAt)
						end
					end,
				})
				-- a step back from it, to the shelf
				actor:settle(at, 0.3)
				-- fill every row they can reach, one item at a time
				for _, block in rowsAt(self, spot) do
					while units(block) < UNITS do
						local item
						faceToward(actor, block.Position, at)
						actor:play("LStock", {
							take = function()
								item = actor:hold(newItem(block.Color), "Right Arm")
							end,
							put = function()
								if item then
									actor:drop(item)
								end
								setUnits(block, units(block) + 1)
							end,
						})
					end
				end
				actor:face(at.Position + at.LookVector, true)
				actor:play("LLiftBoxLow", {
					grab = function()
						if box then
							box = actor:holdFrom(box, CFrame.new(0, -1.2, -0.25) * CFrame.fromEulerAnglesYXZ(math.rad(-36), 0, 0), 0.8)
						end
					end,
				})
				actor:release(spot)
			end
			actor:arms("LCarryBox")
			local back = actor:goTo(self.spots.carry)
			actor:arms(nil)
			actor:play("LSetBoxLow", {
				release = function()
					if box then
						local p = back.Position + back.LookVector * 1.4
						local floorY = Actor.floorAt(p, 2, 6) or (p.Y - actor:hip())
						local empty = box
						Actor.put(actor, empty, CFrame.new(p.X, floorY + 0.7, p.Z) * back.Rotation)
						task.delay(25, function()
							empty:Destroy()
						end)
					end
				end,
			})
		else
			-- nothing to fill: tidy the shelves, or sweep
			local spot = freeBrowse(self, actor, nil)
			if spot and actor.random:NextNumber() < 0.5 and actor:claim(spot) then
				actor:goTo(spot)
				actor:loop("LBrowse", actor.random:NextNumber(4, 7))
				actor:release(spot)
			elseif not (self.sweeper and self.sweeper ~= actor and self.sweeper.alive) then
				self.sweeper = actor
				local ok, err = pcall(function()
					actor:goTo(self.spots.carry or self.spots.count, false)
					local broom = actor:hold("Broom")
					actor:loop("LSweep", actor.random:NextNumber(6, 10))
					actor:drop(broom)
				end)
				if self.sweeper == actor then self.sweeper = nil end
				if not ok then error(err, 0) end
			end
			actor:loop("LWait", actor.random:NextNumber(2, 5))
		end
	end
end

---------------------------------------------------------------- customers

-- A drink from the cooler: stand clear, open (when the swing is clear), step
-- in, take one, step back out, shut it (when the swing is clear).
function Shop.cooler(self: any, actor: any): boolean
	local door: Door? = nil
	for _, d in self.doors do
		if not d.busy and not d.open then
			door = d
			break
		end
	end
	if not door then
		return false
	end
	door.busy = actor
	local h = door.hinge.Position
	local handleSide = Vector3.new(0, 0, -door.sign) -- from the hinge toward the handle
	local out = Vector3.new(-1, 0, 0) -- the cooler faces -x
	local zLine = h + handleSide * 1.5
	local wait = actor:standing(Vector3.new(h.X - 3.05, h.Y, zLine.Z))
	local close = actor:standing(Vector3.new(h.X - 1.55, h.Y, zLine.Z))
	actor:walkTo(wait)
	actor:settle(CFrame.lookAt(wait, wait - out), 0.3)
	if not actor:waitFor(function()
		return swingClear(door, actor.body.model)
	end, 8) then
		door.busy = false
		return false
	end
	actor:play("LFridgeOpen", {
		pull = function()
			swing(door, true)
		end,
	})
	actor:wait(0.3)
	actor:settle(CFrame.lookAt(close, close - out), 0.45)
	-- a drink at hand height in that door's half
	local pick, best = nil, math.huge
	for _, d in self.drinks do
		local rel = d.Position - h
		if d.Transparency < 1 and rel:Dot(handleSide) > 0 and rel:Dot(handleSide) < 2.1 then
			local height = d.Position.Y - (close.Y - actor:hip())
			local score = math.abs(height - 3.0) + actor.random:NextNumber() * 0.5
			if score < best then
				pick, best = d, score
			end
		end
	end
	local held
	if pick then
		local height = pick.Position.Y - (close.Y - actor:hip())
		actor:face(pick.Position, true)
		actor:play(reachFor(height), {
			hand = function()
				pick.Transparency = 1
				for _, c in pick:GetChildren() do
					if c:IsA("BasePart") then
						c.Transparency = 1
					end
				end
				held = actor:hold(newItem(pick.Color, Vector3.new(0.3, 0.7, 0.3)), "Left Arm")
			end,
		})
	end
	actor:settle(CFrame.lookAt(wait, wait - out), 0.45)
	actor:waitFor(function()
		return swingClear(door, actor.body.model)
	end, 8)
	actor:play("LFridgeClose", {
		push = function()
			swing(door, false)
		end,
	})
	door.busy = false
	if held then
		table.insert(actor.basket, held)
	end
	return held ~= nil
end

-- Browse a shelf and maybe take something off it.
function Shop.shelf(self: any, actor: any)
	local spot = freeBrowse(self, actor, nil)
	if not spot or not actor:claim(spot) then
		actor:loop("LWait", 2)
		return
	end
	local at = actor:goTo(spot)
	actor:loop("LBrowse", actor.random:NextNumber(2.5, 5))
	local rows = {}
	for _, block in rowsAt(self, spot) do
		if units(block) > 0 then
			table.insert(rows, block)
		end
	end
	if #rows > 0 and actor.random:NextNumber() < 0.8 then
		local block = rows[actor.random:NextInteger(1, #rows)]
		local floorY = at.Position.Y - actor:hip()
		local height = block.Position.Y - floorY
		faceToward(actor, block.Position, at)
		local item
		actor:play(reachFor(height), {
			hand = function()
				if units(block) > 0 then
					setUnits(block, units(block) - 1)
					item = actor:hold(newItem(block.Color), if #actor.basket == 0 then "Right Arm" else "Left Arm")
				end
			end,
		})
		if item then
			if actor.random:NextNumber() < 0.4 then
				actor:loop("LExamine", actor.random:NextNumber(1.5, 3))
			end
			table.insert(actor.basket, item)
		end
	end
	actor:release(spot)
end

function Shop.customer(self: any, actor: any)
	actor.stage = actor.stage or "arrive"
	actor.basket = actor.basket or {}
	if actor.stage == "arrive" then
		self:useDoor(actor, true)
		actor.stage = "browse"
		actor.wants = actor.random:NextInteger(1, 2)
		actor.wantsDrink = actor.random:NextNumber() < 0.45
	end
	if actor.stage == "browse" then
		local tries = 0
		while #actor.basket < (actor.wants or 1) and tries < 4 and #actor.basket < 2 do
			self:shelf(actor)
			tries += 1
		end
		if actor.wantsDrink and #actor.basket < 2 then
			actor.wantsDrink = false
			self:cooler(actor)
		end
		actor.stage = if #actor.basket > 0 and self:staffed() then "queue" else "leave"
	end
	if actor.stage == "queue" then
		if not table.find(self.queue, actor) then
			table.insert(self.queue, actor)
		end
		-- a fresh turn at the till (an interrupted one leaves nothing behind)
		actor.ready, actor.total, actor.paid, actor.done = nil, nil, nil, nil
		local pay = self.spots.pay
		local look = if pay then (pay.CFrame.LookVector * FLAT).Unit else Vector3.zAxis
		local back = if pay then pay.CFrame.RightVector * FLAT else Vector3.xAxis
		-- line up behind the one paying, along the counter
		local place = 0
		local waited = 0
		while self.queue[1] ~= actor and waited < 90 do
			local index = table.find(self.queue, actor) or 1
			if index ~= place and pay then
				place = index
				-- one behind the payer, then the line bends toward the door
				local offset = if index == 2 then -look * 2.0 else -look * 2.0 + Vector3.new(0, 0, 1.9 * (index - 2))
				local spot = actor:standing(pay.Position + offset)
				actor:walkTo(spot)
				actor:settle(CFrame.lookAt(spot, spot + look), 0.3)
				actor:setClip(if actor.random:NextNumber() < 0.5 then "LWait" else "LCheckWatch")
			end
			actor:wait(0.5)
			waited += 0.5
		end
		if self.queue[1] == actor and pay and self.staff.cashier then
			local at = actor:goTo(pay)
			-- things down on the counter, in front of the cashier
			local till = tillFrame(self) or at
			actor.onCounter = {}
			actor:play("LReachMid", {
				hand = function()
					for i, item in actor.basket do
						local p = surfaceAt(self, till.Position + till.LookVector * 1.75 + till.RightVector * (0.25 + 0.4 * (i - 1)))
						Actor.put(actor, item, CFrame.new(p + Vector3.new(0, item.PrimaryPart.Size.Y / 2, 0)))
						table.insert(actor.onCounter, item)
					end
					actor.basket = {}
				end,
			})
			actor.ready = true
			actor:setClip("LWait")
			actor:waitFor(function()
				return actor.total == true or not self.staff.cashier
			end, 30)
			if actor.total then
				local cash
				actor:play("LPay", {
					cash = function()
						cash = actor:hold("Cash")
					end,
					hand = function()
						if cash then
							actor:drop(cash)
						end
						actor.paid = true
					end,
				})
				actor:setClip("LWait")
				actor:waitFor(function()
					return actor.done == true
				end, 10)
			end
		end
		local index = table.find(self.queue, actor)
		if index then
			table.remove(self.queue, index)
		end
		actor.stage = "leave"
	end
	if actor.stage == "leave" then
		for _, item in actor.basket do
			if item.Parent then
				actor:drop(item) -- put back... into a pocket
			end
		end
		actor.basket = {}
		if actor.bag then
			actor:arms("LCarryLow")
		end
		actor:releaseAll()
		self:useDoor(actor, false)
		actor:arms(nil)
		if actor.bag and actor.bag.Parent then
			actor:drop(actor.bag)
		end
		self:release(actor)
	end
end

-- Someone walking past wants something?
function Shop.offerCustomer(self: any, body: any): boolean
	if not self:isOpen() or not self:staffed() or #self.customers >= 5 then
		return false
	end
	if self.random:NextNumber() > 0.35 then
		return false
	end
	body.corner = nil
	table.insert(self.interior.people, body.citizen.id)
	local actor = Living.run(body, self, "customer", function(a)
		self:customer(a)
	end)
	table.insert(self.customers, actor)
	return true
end

-- Already in when the player arrived: somewhere along the shelves.
function Shop.seatGuest(self: any, body: any)
	if #self.customers >= 5 then
		return
	end
	local actor = Living.run(body, self, "customer", function(a)
		if not a.stage then
			a.stage = "browse"
			a.wants = a.random:NextInteger(1, 2)
			a.wantsDrink = a.random:NextNumber() < 0.3
		end
		self:customer(a)
	end)
	table.insert(self.customers, actor)
end

function Shop.tick(self: any)
	-- closing: whoever is still browsing heads out (the queue still gets served)
	if not self:isOpen() then
		for _, actor in self.customers do
			if actor.stage == "browse" then
				actor.wants = 0
				actor.wantsDrink = false
			end
		end
	end
end

return Shop
end
