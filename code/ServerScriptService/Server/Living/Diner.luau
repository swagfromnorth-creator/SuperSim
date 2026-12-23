--!strict
-- The Copper Kettle. Three jobs and the customers, all through map markers:
--   cook        grill, plate (puts plates on the pass, rings the bell), chop when quiet
--   server      takes orders at the table, pours coffee, carries plates out on a
--               tray, takes the money at the till, buses and wipes tables
--   dishwasher  washes what the server brings back and racks it clean
-- An order moves: seated -> taking -> ticket -> cooking -> ready -> served -> eaten -> paid.
-- Plates are counted: the cook needs a clean one off the rack, and only the
-- dishwasher puts them back. No dishwasher: the rack runs dry and the food stops.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Markers = require(ReplicatedStorage:WaitForChild("Markers"))

local FLAT = Vector3.new(1, 0, 1)
local RACK_MAX = 8
local SINK_MAX = 4

return function(Living: any)
local Place = Living.Place
local Actor = Living.Actor

local Diner = setmetatable({}, { __index = Place })
Diner.__index = Diner

local function one(list: { BasePart }): BasePart?
	return list[1]
end

function Diner.new(_living: any, interior: any)
	local self = setmetatable(Place.new(interior, "diner"), Diner) :: any
	local fit = self.model:FindFirstChild("Fitout")
	local function work(activity: string): BasePart?
		return one(self:find({ kind = "Work", activity = activity, open = false, free = false }))
	end
	self.spots = {
		grill = work("grill"), chop = work("chop"), plate = work("plate"), coffee = work("coffee"),
		pickup = work("pickup"), till = work("till"), wash = work("wash"), rack = work("rack"),
		pay = one(self:find({ kind = "Spot", activity = "pay", open = false, free = false })),
	}
	self.wipes = self:find({ kind = "Work", activity = "wipe", open = false, free = false })
	self.seats = self:find({ kind = "Spot", activity = "eat", open = false, free = false })
	self.pass = {}
	self.tableSlots = {}
	for _, slot in self:find({ kind = "Slot", open = false, free = false }) do
		if slot:GetAttribute("Holds") == "plate" then
			if slot.Position.Y < 4.05 and math.abs(slot.Position.Z + 52.9) < 0.3 then
				table.insert(self.pass, slot)
			else
				table.insert(self.tableSlots, slot)
			end
		end
	end
	self.orders = {} :: { any }
	self.bus = {} :: { any } -- left on tables: { items, seat }
	self.payQueue = {} :: { any }
	self.clean, self.dirty = RACK_MAX, 0
	self.fit = fit
	self.register = fit and fit:FindFirstChild("CashRegister")
	local function emitter(path: { string }): ParticleEmitter?
		local at: Instance? = fit
		for _, name in path do
			at = at and at:FindFirstChild(name)
		end
		return if at and at:IsA("ParticleEmitter") then at else nil
	end
	self.smoke = emitter({ "Grill", "Griddle", "Smoke" })
	self.steam = emitter({ "Coffee", "Machine", "Steam" })
	self.water = emitter({ "Sink", "WaterOut", "Water" })
	-- Where the server leaves dirty plates: the worktop just past the sink
	-- (toward the rack), so they never need the dishwasher's own spot.
	local wash = self.spots.wash
	if wash then
		local toward = if self.spots.rack then ((self.spots.rack.Position - wash.Position) * FLAT).Unit else wash.CFrame.RightVector
		local drop = Instance.new("Part")
		drop.Name = "BusDrop"
		drop.Anchored, drop.CanCollide, drop.CanQuery, drop.CanTouch = true, false, false, false
		drop.Transparency = 1
		drop.Size = wash.Size
		drop.CFrame = wash.CFrame + toward * 2.4
		local folder = workspace:FindFirstChild("LivingSpots") or Instance.new("Folder")
		folder.Name = "LivingSpots"
		folder.Parent = workspace
		drop.Parent = folder
		self.busDrop = drop
	end
	self:showStock()
	return self
end

---------------------------------------------------------------- what you can see

function Diner.showStock(self: any)
	local fit = self.fit
	if not fit then
		return
	end
	local function show(folder: Instance?, name: string, count: number)
		if not folder then
			return
		end
		local i = 0
		for _, part in folder:GetChildren() do
			if part.Name == name and part:IsA("BasePart") then
				i += 1
				part.Transparency = if i <= count then 0 else 1
			end
		end
	end
	show(fit:FindFirstChild("Sink"), "DirtyPlate", self.dirty)
	show(fit:FindFirstChild("DishRack"), "CleanPlate", self.clean)
	local tickets = 0
	for _, order in self.orders do
		if order.state == "ticket" or order.state == "cooking" then
			tickets += 1
		end
	end
	show(fit:FindFirstChild("Pass"), "Ticket", tickets)
end

local function setEmitter(emitter: ParticleEmitter?, on: boolean)
	if emitter then
		emitter.Enabled = on
	end
end

-- Where a seat's plate (and mug) go: the table slot in front of it, or the
-- counter in front of a stool.
function Diner.plateSpot(self: any, seat: BasePart): (CFrame, CFrame)
	local look = (seat.CFrame.LookVector * FLAT).Unit
	local right = look:Cross(Vector3.yAxis)
	local best, bestDistance = nil, 3
	for _, slot in self.tableSlots do
		local d = ((slot.Position - (seat.Position + look * 1.6)) * FLAT).Magnitude
		if d < bestDistance then
			best, bestDistance = slot, d
		end
	end
	local at: Vector3
	if best then
		-- a little toward the aisle side, so the server can reach it
		at = best.Position + right * 0.5
	else
		at = seat.Position + look * 1.65
	end
	local top = Actor.floorAt(Vector3.new(at.X, 6, at.Z), 0, 4) or at.Y
	local position = Vector3.new(at.X, top, at.Z)
	local plate = CFrame.fromMatrix(position + Vector3.new(0, 0.05, 0), Vector3.yAxis, right)
	local mugAt = position + right * 0.9 - look * 0.1
	local mug = CFrame.lookAt(mugAt + Vector3.new(0, 0.3, 0), mugAt + Vector3.new(0, 0.3, 0) - right)
	return plate, mug
end

-- Where a server stands to reach a seat's table: beside the customer, facing the table.
function Diner.serveSpot(self: any, seat: BasePart): CFrame
	local look = (seat.CFrame.LookVector * FLAT).Unit
	local right = look:Cross(Vector3.yAxis)
	local plate = self:plateSpot(seat)
	local spot: Vector3
	if seat:GetAttribute("Anim") == "stool" then
		-- stools: across the counter from them, on the staff side
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { self.model }
		local probe = Vector3.new(seat.Position.X, plate.Position.Y - 0.6, seat.Position.Z) + look * 7
		local back = workspace:Raycast(probe, -look * 6, params)
		spot = (if back then back.Position else probe - look * 3) + look * 0.8
		local position = Vector3.new(spot.X, seat.Position.Y + 3, spot.Z)
		return CFrame.lookAt(position, position - look)
	end
	-- tables: at the long side by the plate, facing across the table
	local probe = plate.Position + right * 4 - Vector3.new(0, 0.08, 0)
	local edge = workspace:Raycast(probe, -right * 4, (function()
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Include
		p.FilterDescendantsInstances = { self.model }
		return p
	end)())
	local from = if edge then edge.Position else plate.Position + right * 2.2
	spot = from + right * 0.8
	local position = Vector3.new(spot.X, seat.Position.Y + 3, spot.Z)
	return CFrame.lookAt(position, position - right)
end

function Diner.goServe(self: any, actor: any, seat: BasePart)
	local spot = self:serveSpot(seat)
	local position = actor:standing(spot.Position)
	-- up to a step back from it, then step in (no brushing along the counter)
	actor:walkTo(actor:standing(position - spot.LookVector * 0.9))
	actor:settle(CFrame.lookAt(position, position + spot.LookVector), 0.35)
end

---------------------------------------------------------------- staffing

local ROLES = { Cook = "cook", Server = "server", Dishwasher = "dishwasher" }

function Diner.hire(self: any, body: any)
	local role = ROLES[body.citizen.job or ""]
	if not role or self.staff[role] then
		role = nil
		for _, name in { "cook", "server", "dishwasher" } do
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

function Diner.lost(self: any, actor: any)
	for role, who in self.staff do
		if who == actor then
			self.staff[role] = nil
		end
	end
	local index = table.find(self.customers, actor)
	if index then
		table.remove(self.customers, index)
	end
	for i = #self.orders, 1, -1 do
		local order = self.orders[i]
		if order.customer == actor then
			if order.plate and order.plate.Parent then
				table.insert(self.bus, { items = { order.plate, order.mug }, seat = order.seat })
			end
			table.remove(self.orders, i)
		end
	end
	-- Nobody left at all: tidy the place for next time.
	if next(self.staff) == nil and #self.customers == 0 then
		for _, job in self.bus do
			for _, item in job.items do
				if item and item.Parent then
					item:Destroy()
				end
			end
		end
		self.bus, self.orders, self.payQueue = {}, {}, {}
		self.clean, self.dirty = RACK_MAX, 0
		setEmitter(self.smoke, false)
		setEmitter(self.steam, false)
		setEmitter(self.water, false)
		self:showStock()
	end
end

function Diner.staffed(self: any): boolean
	return self.staff.server ~= nil and self.staff.cook ~= nil
end

---------------------------------------------------------------- the cook

function Diner.cook(self: any, actor: any)
	while true do
		actor:check()
		local order = nil
		for _, o in self.orders do
			if o.state == "ticket" then
				order = o
				break
			end
		end
		if order and self.clean > 0 and self.spots.grill then
			order.state = "cooking"
			order.cook = actor
			self:showStock()
			actor:goTo(self.spots.grill)
			local spatula = actor:hold("Spatula")
			setEmitter(self.smoke, true)
			actor:loop("LGrill", actor.random:NextNumber(6, 9))
			setEmitter(self.smoke, false)
			actor:drop(spatula)
			-- plate it
			local slot = nil
			for _, s in self.pass do
				if Markers.isFree(s, actor) then
					slot = s
					break
				end
			end
			actor:goTo(self.spots.plate)
			if self.clean <= 0 or not slot then
				actor:setClip("LWait")
				actor:waitFor(function()
					if self.clean > 0 then
						for _, s in self.pass do
							if Markers.isFree(s, actor) then
								slot = s
								return true
							end
						end
					end
					return false
				end, 60)
			end
			if not slot or self.clean <= 0 then
				order.state = "ticket" -- someone else (or later)
				continue
			end
			actor:claim(slot)
			self.clean -= 1
			self:showStock()
			local plate = actor:hold("PlateFood")
			actor:play("LReachMid", {
				hand = function()
					Actor.put(actor, plate, CFrame.fromMatrix(slot.Position + Vector3.new(0, 0.0, 0), Vector3.yAxis, Vector3.xAxis))
				end,
			})
			actor:release(slot)
			order.plate = plate
			order.passSlot = slot
			actor:play("LBell")
			order.state = "ready"
			self:showStock()
		else
			-- Quiet: prep, wipe down, or take a breath.
			local pick = actor.random:NextNumber()
			if pick < 0.5 and self.spots.chop then
				actor:goTo(self.spots.chop)
				local knife = actor:hold("Knife")
				actor:loop("LChop", actor.random:NextNumber(4, 7))
				actor:drop(knife)
			elseif pick < 0.75 and self.spots.grill then
				actor:goTo(self.spots.grill)
				local rag = actor:hold("Rag")
				actor:loop("LWipe", actor.random:NextNumber(3, 5))
				actor:drop(rag)
			else
				actor:setClip(if actor.random:NextNumber() < 0.5 then "LWait" else "LCheckWatch")
				actor:wait(actor.random:NextNumber(2, 4))
			end
		end
	end
end

---------------------------------------------------------------- the server

function Diner.takeOrder(self: any, actor: any, order: any)
	order.state = "taking"
	order.server = actor
	order.takingSince = os.clock()
	-- Interrupted on the way or mid-note (an alarm, a shift change): give the
	-- table back, or the customer waits for a server who never comes.
	local ok, err = pcall(function()
		self:goServe(actor, order.seat)
		local pad = actor:hold("Notepad")
		local pencil = actor:hold("Pencil")
		actor:loop("LWrite", actor.random:NextNumber(3.5, 5))
		actor:drop(pad)
		actor:drop(pencil)
	end)
	if not ok then
		if order.state == "taking" then
			order.state = "seated"
			order.server = nil
		end
		error(err, 0)
	end
	order.state = "ticket"
	self:showStock()
	if order.coffee and self.spots.coffee then
		actor:goTo(self.spots.coffee)
		local pot = actor:hold("CoffeePot")
		local mug
		actor:play("LPour", {
			pour = function()
				setEmitter(self.steam, true)
			end,
			done = function()
				setEmitter(self.steam, false)
			end,
		})
		actor:drop(pot)
		mug = actor:hold("Mug")
		actor:arms("LCarryCup")
		self:goServe(actor, order.seat)
		actor:arms(nil)
		local _, mugAt = self:plateSpot(order.seat)
		actor:play("LReachMid", {
			hand = function()
				Actor.put(actor, mug, mugAt)
			end,
		})
		order.mug = mug
	end
end

function Diner.serve(self: any, actor: any, order: any)
	order.state = "carrying"
	actor:goTo(self.spots.pickup)
	local tray = actor:hold("Tray")
	local plate = order.plate
	actor:play("LReachMid", {
		hand = function()
			if plate and plate.Parent then
				-- onto the tray
				for _, part in plate:GetDescendants() do
					if part:IsA("BasePart") then
						part.Anchored = false
					end
				end
				local weld = Instance.new("Weld")
				weld.Name = "OnTray"
				weld.Part0 = tray.PrimaryPart
				weld.Part1 = plate.PrimaryPart
				weld.C0 = CFrame.new(0, 0.15, 0) * CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis)
				weld.Parent = plate.PrimaryPart
				plate.Parent = actor.body.model
			end
		end,
	})
	actor:arms("LCarryTray")
	self:goServe(actor, order.seat)
	actor:arms(nil)
	local plateAt = self:plateSpot(order.seat)
	actor:play("LReachMid", {
		hand = function()
			if plate and plate.Parent then
				local weld = plate.PrimaryPart:FindFirstChild("OnTray")
				if weld then
					weld:Destroy()
				end
				Actor.put(nil, plate, plateAt)
			end
		end,
	})
	actor:drop(tray)
	order.state = "served"
end

function Diner.cashUp(self: any, actor: any, customer: any)
	actor:goTo(self.spots.till)
	customer.cashier = actor
	actor:waitFor(function()
		return customer.paid == true or not customer.alive
	end, 20)
	if customer.paid then
		actor:play("LTill", {
			key = function(n)
				if n == 2 and self.register then
					require(script.Parent.Parent.Fixtures).ring(self.register, 1.4)
				end
			end,
		})
	end
	customer.cashier = nil
	customer.done = true
end

function Diner.busTable(self: any, actor: any, job: any)
	self:goServe(actor, job.seat)
	local carried = {}
	actor:play("LReachMid", {
		hand = function()
			for _, item in job.items do
				if item and item.Parent then
					table.insert(carried, actor:hold(item, if #carried == 0 then "Right Arm" else "Left Arm"))
				end
			end
		end,
	})
	actor:arms("LCarryFront")
	-- Dirty plates go on the worktop beside the sink, not where the
	-- dishwasher stands.
	if self.busDrop then
		actor:goTo(self.busDrop)
	elseif self.spots.wash then
		actor:goTo(self.spots.wash)
	end
	actor:arms(nil)
	actor:play("LReachMid", {
		hand = function()
			for _, item in carried do
				actor:drop(item)
			end
			self.dirty = math.min(self.dirty + 1, SINK_MAX)
			self:showStock()
		end,
	})
	-- wipe the table down
	local nearest, best = nil, math.huge
	for _, wipe in self.wipes do
		local d = ((wipe.Position - job.seat.Position) * FLAT).Magnitude
		if d < best then
			nearest, best = wipe, d
		end
	end
	if nearest and actor:claim(nearest) then
		actor:goTo(nearest)
		local rag = actor:hold("Rag")
		actor:loop("LWipe", actor.random:NextNumber(3, 4.5))
		actor:drop(rag)
		actor:release(nearest)
	end
end

function Diner.server(self: any, actor: any)
	while true do
		actor:check()
		local did = false
		-- 1. someone waiting to pay
		local payer = self.payQueue[1]
		if payer and payer.alive and not payer.cashier and self.spots.till then
			self:cashUp(actor, payer)
			did = true
		end
		-- 2. food up
		if not did then
			for _, order in self.orders do
				if order.state == "ready" then
					self:serve(actor, order)
					did = true
					break
				end
			end
		end
		-- 3. someone to take an order from
		if not did then
			for _, order in self.orders do
				local stale = order.state == "taking" and (order.server ~= actor or os.clock() - (order.takingSince or 0) > 30)
				if stale or (order.state == "seated" and order.customer.seatedAt and os.clock() - order.customer.seatedAt > 3) then
					self:takeOrder(actor, order)
					did = true
					break
				end
			end
		end
		-- 4. a table to clear
		if not did and #self.bus > 0 then
			local job = table.remove(self.bus, 1)
			self:busTable(actor, job)
			did = true
		end
		-- 5. nothing on: wait by the till
		if not did then
			if self.spots.till and actor.random:NextNumber() < 0.6 then
				actor:goTo(self.spots.till)
				actor:setClip(if actor.random:NextNumber() < 0.6 then "LLeanCounter" else "LCheckWatch")
				actor:wait(actor.random:NextNumber(2, 4))
			elseif #self.wipes > 0 then
				local wipe = self.wipes[actor.random:NextInteger(1, #self.wipes)]
				if actor:claim(wipe) then
					actor:goTo(wipe)
					local rag = actor:hold("Rag")
					actor:loop("LWipe", actor.random:NextNumber(2.5, 4))
					actor:drop(rag)
					actor:release(wipe)
				else
					actor:wait(1)
				end
			end
		end
	end
end

---------------------------------------------------------------- the dishwasher

function Diner.dishwasher(self: any, actor: any)
	while true do
		actor:check()
		if self.dirty > 0 and self.spots.wash then
			actor:goTo(self.spots.wash)
			setEmitter(self.water, true)
			actor:loop("LWash", actor.random:NextNumber(4, 6))
			setEmitter(self.water, false)
			self.dirty -= 1
			self:showStock()
			local plate = actor:hold("PlateEmpty")
			if self.spots.rack then
				actor:goTo(self.spots.rack)
			end
			actor:play("LReachMid", {
				hand = function()
					actor:drop(plate)
					self.clean = math.min(self.clean + 1, RACK_MAX)
					self:showStock()
				end,
			})
		else
			local pick = actor.random:NextNumber()
			if pick < 0.35 and self.spots.wash then
				actor:goTo(self.spots.wash)
				local rag = actor:hold("Rag")
				actor:loop("LWipe", actor.random:NextNumber(3, 5))
				actor:drop(rag)
			elseif pick < 0.55 then
				actor:setClip("LStretch")
				actor:wait(2.8)
			else
				actor:setClip("LWait")
				actor:wait(actor.random:NextNumber(3, 5))
			end
		end
	end
end

---------------------------------------------------------------- customers

function Diner.freeSeat(self: any, actor: any): BasePart?
	local free = {}
	for _, seat in self.seats do
		if Markers.isFree(seat, actor) then
			table.insert(free, seat)
		end
	end
	if #free == 0 then
		return nil
	end
	return free[actor.random:NextInteger(1, #free)]
end

local function sitIdle(self: any, actor: any, order: any, seconds: number)
	local kind = if actor.seated then actor.seated.kind else "Chair"
	-- a sip now and then (not every few seconds), held a while, put back down
	if order and order.mug and order.mug.Parent and os.clock() - (actor.lastSip or 0) > 9
		and actor.random:NextNumber() < 0.45 then
		local mug = order.mug
		actor:hold(mug)
		actor:loop("LDrink" .. kind, actor.random:NextNumber(3, 5))
		Actor.put(actor, mug, select(2, self:plateSpot(order.seat)))
		actor.lastSip = os.clock()
		return
	end
	if actor.paper then
		actor:loop("LRead" .. kind, seconds)
	else
		if actor.clipName ~= "LSit" .. kind then
			actor:setClip("LSit" .. kind)
		end
		actor:wait(seconds)
	end
end

function Diner.customer(self: any, actor: any)
	actor.stage = actor.stage or "arrive"
	if actor.stage ~= "arrive" and actor.stage ~= "leave" and not actor.seated then
		actor.stage = "leave" -- shaken up: forget it
	end
	if actor.stage == "arrive" then
		self:useDoor(actor, true)
		actor.stage = "seat"
	end
	if actor.stage == "seat" then
		local seat = self:freeSeat(actor)
		if not seat or not actor:claim(seat) then
			actor.stage = "leave"
		else
			actor:sit(seat)
			actor.seatedAt = os.clock()
			actor.paper = actor.random:NextNumber() < 0.3 and actor:hold("Newspaper") or nil
			actor.order = { customer = actor, seat = seat, state = "seated", coffee = actor.random:NextNumber() < 0.55 }
			table.insert(self.orders, actor.order)
			actor.stage = "order"
		end
	end
	local order = actor.order
	if actor.stage == "order" then
		local waited = 0
		while order.state == "seated" or order.state == "taking" do
			if order.state == "taking" then
				actor:setClip("LChat" .. actor.seated.kind)
				actor:wait(0.5)
			else
				sitIdle(self, actor, nil, 2)
				waited += 2
				if waited > (if self:staffed() then 90 else 25) then
					actor.stage = "leave"
					break
				end
			end
		end
		if actor.stage == "order" then
			actor.stage = "food"
		end
	end
	if actor.stage == "food" then
		local waited = 0
		while order.state ~= "served" do
			sitIdle(self, actor, order, 3)
			waited += 3
			if waited > (if self:staffed() then 150 else 30) then
				actor.stage = "leave"
				break
			end
		end
		if actor.stage == "food" then
			actor.stage = "eat"
		end
	end
	if actor.stage == "eat" then
		if actor.paper then
			actor:drop(actor.paper)
			actor.paper = nil
		end
		local plate = order.plate
		local bites = 0
		local marks = {
			bite = function()
				bites += 1
				local food = plate and plate:FindFirstChild("Food" .. bites, true)
				if food and food:IsA("BasePart") then
					food.Transparency = 1
				end
			end,
		}
		-- a bite, then chew and look about (or a sip), then the next bite
		local rounds = 0
		while bites < 3 and rounds < 12 do
			actor:play("LEat" .. actor.seated.kind, marks)
			rounds += 1
			if bites < 3 then
				if order.mug and order.mug.Parent and actor.random:NextNumber() < 0.3 then
					actor.lastSip = 0
					sitIdle(self, actor, order, 3)
				else
					actor:setClip("LSit" .. actor.seated.kind)
					actor:wait(actor.random:NextNumber(1.5, 3.5))
				end
			end
		end
		actor.stage = "eaten"
	end
	if actor.stage == "eaten" then
		-- swap the plate for an empty one
		local plate = order.plate
		if plate and plate.Parent then
			local at = plate:GetPivot()
			plate:Destroy()
			local empty = Actor.newProp("PlateEmpty")
			Actor.put(nil, empty, at)
			order.plate = empty
		end
		sitIdle(self, actor, order, actor.random:NextNumber(3, 7))
		order.state = "eaten"
		actor.stage = "pay"
	end
	if actor.stage == "pay" then
		table.insert(self.bus, { items = { order.plate, order.mug }, seat = order.seat })
		local index = table.find(self.orders, order)
		if index then
			table.remove(self.orders, index)
		end
		actor:standUp()
		actor:release(order.seat)
		local pay = self.spots.pay
		if pay and self.staff.server then
			table.insert(self.payQueue, actor)
			-- queue behind whoever's paying
			actor:waitFor(function()
				return self.payQueue[1] == actor
			end, 40)
			if self.payQueue[1] == actor then
				actor:goTo(pay)
				actor:waitFor(function() return actor.cashier ~= nil end, 25)
				if actor.cashier then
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
					actor:waitFor(function() return actor.done == true end, 6)
					actor:setClip("LWait")
					actor:wait(0.6)
				end
			end
			local at = table.find(self.payQueue, actor)
			if at then
				table.remove(self.payQueue, at)
			end
		end
		actor.stage = "leave"
	end
	if actor.stage == "leave" then
		if actor.seated then
			actor:standUp()
		end
		if actor.order then
			local index = table.find(self.orders, actor.order)
			if index then
				table.remove(self.orders, index)
			end
		end
		actor:releaseAll()
		self:useDoor(actor, false)
		self:release(actor)
	end
end

-- Someone walking past wants a bite?
function Diner.offerCustomer(self: any, body: any): boolean
	if not self:isOpen() or not self:staffed() or #self.customers >= 7 then
		return false
	end
	if self.random:NextNumber() > 0.45 then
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

-- Already in when the player arrived: sat down, somewhere in their meal.
function Diner.seatGuest(self: any, body: any)
	if #self.customers >= 7 then
		return
	end
	local actor
	actor = Living.run(body, self, "customer", function(a)
		if not a.stage then
			local seat = self:freeSeat(a)
			if not seat or not a:claim(seat) then
				a.stage = "leave"
				a.seated = nil
			else
				a:sitNow(seat)
				a.seatedAt = os.clock() - 10
				a.order = { customer = a, seat = seat, state = "seated", coffee = a.random:NextNumber() < 0.5 }
				table.insert(self.orders, a.order)
				local r = a.random:NextNumber()
				if r < 0.35 then
					a.stage = "order"
					a.paper = a.random:NextNumber() < 0.4 and a:hold("Newspaper") or nil
				elseif r < 0.6 then
					a.stage = "food"
					a.order.state = "ticket"
				else
					-- already eating
					a.order.state = "served"
					local plateAt, mugAt = self:plateSpot(seat)
					local plate = Actor.newProp("PlateFood")
					Actor.put(nil, plate, plateAt)
					a.order.plate = plate
					if a.order.coffee then
						local mug = Actor.newProp("Mug")
						Actor.put(nil, mug, mugAt)
						a.order.mug = mug
					end
					a.stage = "eat"
				end
			end
		end
		self:customer(a)
	end)
	table.insert(self.customers, actor)
end

function Diner.tick(self: any)
	-- Closing time: customers finish up; staff go home once it's empty.
	if not self:isOpen() then
		for _, actor in self.customers do
			if actor.stage == "seat" or actor.stage == "order" then
				actor.stage = "leave"
			end
		end
	end
end

return Diner
end
