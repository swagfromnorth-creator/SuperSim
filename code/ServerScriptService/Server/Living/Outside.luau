--!strict
-- Life on the street, near players only. A passer-by sometimes stops:
--   bench    sits down, reads the paper / has a coffee / just sits
--   lean     leans on a wall, gets the phone out now and then
--   group    joins (or starts) a little circle at a Spot_group / Spot_hangout:
--            one talks, the others listen, someone laughs
-- Then they get up and walk on (Living.toStreet puts them back on their loop).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Markers = require(ReplicatedStorage:WaitForChild("Markers"))

local FLAT = Vector3.new(1, 0, 1)
local MOST = 10 -- stopped on the street at once
local NEAR = 30 -- a spot this close to where they're walking

return function(Living: any)
local Nav = require(script.Parent.Parent.Nav)

local Outside = {}
Outside.__index = Outside

function Outside.new(_living: any)
	local self = setmetatable({
		kind = "outside",
		staff = {},
		customers = {} :: { any },
		interior = { people = {} },
		random = Random.new(),
		groups = {} :: { [BasePart]: any },
	}, Outside)
	local function all(activity: string): { BasePart }
		local found = {}
		for _, marker in Markers.find({ kind = "Spot", activity = activity, open = false, free = false }) do
			-- street spots only (inside places run their own)
			if not marker:FindFirstAncestor("Diner") and not marker:FindFirstAncestor("Shop") and not marker:FindFirstAncestor("Gym") then
				table.insert(found, marker)
			end
		end
		return found
	end
	self.spots = {
		bench = all("bench"),
		lean = all("lean"),
		group = all("group"),
	}
	for _, marker in all("hangout") do
		table.insert(self.spots.group, marker)
	end
	return self
end

function Outside.isOpen(_self: any): boolean
	return true
end

---------------------------------------------------------------- bookkeeping

function Outside.lost(self: any, actor: any)
	local index = table.find(self.customers, actor)
	if index then
		table.remove(self.customers, index)
	end
	for marker, group in self.groups do
		group.members[actor] = nil
		if group.talker == actor then
			group.talker = nil
		end
		if next(group.members) == nil then
			self.groups[marker] = nil
		end
	end
end

function Outside.release(self: any, actor: any)
	self:lost(actor)
	Living.toStreet(actor)
end

---------------------------------------------------------------- what they do

function Outside.bench(self: any, actor: any, marker: BasePart)
	if not actor:claim(marker) then
		return
	end
	actor:sit(marker)
	local length = actor.random:NextNumber(20, 45)
	local pick = actor.random:NextNumber()
	local prop
	if pick < 0.35 then
		prop = actor:hold("Newspaper") -- held the way the diner's readers hold it
		actor:setClip("LReadChair")
	elseif pick < 0.6 then
		prop = actor:hold("CoffeeCup")
		actor:setClip("LDrinkChair")
	end
	actor:waitFor(function()
		return false
	end, length)
	if prop then
		actor:drop(prop)
	end
	actor:setClip("LSitChair")
	actor:standUp()
	actor:release(marker)
end

function Outside.lean(self: any, actor: any, marker: BasePart)
	if not actor:claim(marker) then
		return
	end
	-- back right up to the wall behind the spot (the marker may sit out on the pavement)
	local base = Markers.standAt(marker)
	local look = (base.LookVector * FLAT).Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:WaitForChild("City") }
	local wall: RaycastResult? = nil
	for _, height in { 2.4, 1.2 } do
		local from = Vector3.new(base.Position.X, base.Position.Y - 3 + height, base.Position.Z)
		local hit = workspace:Raycast(from, -look * 6, params)
		if hit and hit.Instance.CanCollide and math.abs(hit.Normal.Y) < 0.3 then
			wall = hit
			break
		end
	end
	local spot = if wall then Vector3.new(wall.Position.X, base.Position.Y, wall.Position.Z) + look * 0.8 else base.Position
	spot = actor:standing(spot)
	actor:walkTo(spot)
	actor:settle(CFrame.lookAt(spot, spot + look), 0.4)
	local t0 = os.clock()
	local length = actor.random:NextNumber(25, 50)
	while os.clock() - t0 < length do
		actor:loop(if wall then "LLeanWall" else "LWait", actor.random:NextNumber(8, 16))
		if actor.random:NextNumber() < 0.6 then
			local phone = actor:hold("Phone")
			actor:loop("LText", actor.random:NextNumber(5, 10))
			actor:drop(phone)
		end
	end
	actor:release(marker)
end

-- A circle round the marker; each member has a slot.
local function slotPoint(marker: BasePart, slot: number, of: number): Vector3
	local angle = (slot - 1) / of * math.pi * 2 + math.rad(20)
	local radius = if of <= 2 then 1.6 else 2.1 -- shoulders a good step apart
	return marker.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
end

function Outside.group(self: any, actor: any, marker: BasePart)
	local capacity = (marker:GetAttribute("Capacity") :: number?) or 3
	local group = self.groups[marker]
	if not group then
		group = { members = {}, talker = nil, next = 0 }
		self.groups[marker] = group
	end
	local taken = {}
	local count = 0
	for _, slot in group.members do
		taken[slot] = true
		count += 1
	end
	if count >= capacity then
		return
	end
	-- the free place furthest round the circle from the people already there
	local slot, best = 1, -1
	for candidate = 1, capacity do
		if not taken[candidate] then
			local nearest = capacity
			for other in taken do
				local gap = math.abs(candidate - other)
				nearest = math.min(nearest, gap, capacity - gap)
			end
			if nearest > best then
				slot, best = candidate, nearest
			end
		end
	end
	group.members[actor] = slot
	local point = actor:standing(slotPoint(marker, slot, capacity) + Vector3.new(0, 2, 0))
	actor:walkTo(point)
	local center = Vector3.new(marker.Position.X, point.Y, marker.Position.Z)
	actor:settle(CFrame.lookAt(point, center), 0.35)
	local length = actor.random:NextNumber(30, 60)
	local t0 = os.clock()
	while os.clock() - t0 < length do
		local others = 0
		for other in group.members do
			if other ~= actor and not other.moving then
				others += 1
			end
		end
		if others == 0 then
			-- waiting for someone: on the phone; give up after a while
			if os.clock() - t0 > 25 then
				break
			end
			local phone = actor:hold("Phone")
			actor:loop("LText", 4)
			actor:drop(phone)
		else
			-- turn taking: one talker at a time, for a few seconds each
			local now = os.clock()
			if not group.talker or now > group.next or group.members[group.talker] == nil then
				local list = {}
				for other in group.members do
					if not other.moving then
						table.insert(list, other)
					end
				end
				group.talker = list[actor.random:NextInteger(1, #list)]
				group.next = now + actor.random:NextNumber(4, 7)
			end
			if group.talker == actor then
				actor:loop("LTalk", math.max(1, group.next - now))
			elseif actor.random:NextNumber() < 0.12 then
				actor:play("LLaugh")
			else
				actor:loop("LListen", actor.random:NextNumber(1.5, 3))
			end
		end
	end
	group.members[actor] = nil
	if group.talker == actor then
		group.talker = nil
	end
end

function Outside.stroller(self: any, actor: any)
	if actor.finished then
		self:release(actor)
		return
	end
	local plan = actor.plan
	if plan then
		local ok, problem = pcall(function()
			(self :: any)[plan.kind](self, actor, plan.marker)
		end)
		actor:releaseAll()
		if not ok then
			error(problem, 0)
		end
	end
	actor.finished = true
	self:release(actor)
end

---------------------------------------------------------------- who stops

-- Somewhere to stop near this walker, or nil.
function Outside.choose(self: any, position: Vector3): (string?, BasePart?)
	local options = {}
	for kind, list in self.spots do
		for _, marker in list do
			if ((marker.Position - position) * FLAT).Magnitude < NEAR then
				if kind == "group" then
					local group = self.groups[marker]
					local count = 0
					if group then
						for _ in group.members do
							count += 1
						end
					end
					if count < ((marker:GetAttribute("Capacity") :: number?) or 3) then
						-- a circle that has people in it pulls harder
						table.insert(options, { kind, marker, if count > 0 then 3 else 1 })
					end
				elseif Markers.isFree(marker) then
					table.insert(options, { kind, marker, 1 })
				end
			end
		end
	end
	local total = 0
	for _, o in options do
		total += o[3]
	end
	if total == 0 then
		return nil, nil
	end
	local roll = self.random:NextNumber() * total
	for _, o in options do
		roll -= o[3]
		if roll <= 0 then
			return o[1], o[2]
		end
	end
	return nil, nil
end

function Outside.recruit(self: any)
	for i = #self.customers, 1, -1 do
		local a = self.customers[i]
		if not a.alive or Living.actors[a.body] ~= a then
			table.remove(self.customers, i)
		end
	end
	if #self.customers >= MOST then
		return
	end
	local civilians = Living.civilians
	local candidates = {}
	for _, body in Living.population.bodies do
		if body.corner and not body.act and not Living.actors[body] and body.root and body.root.Parent
			and not body.root.Anchored and civilians:_free(body) and Nav.nearPlayer(body.root.Position) then
			table.insert(candidates, body)
		end
	end
	-- only walkers that are passing somewhere to stop
	local ready = {}
	for _, body in candidates do
		if (body.nextStop or 0) <= os.clock() then
			local kind, marker = self:choose(body.root.Position)
			if kind and marker then
				table.insert(ready, { body, kind, marker })
			end
		end
	end
	if #ready == 0 then
		return
	end
	local pick = ready[self.random:NextInteger(1, #ready)]
	local body, kind, marker = pick[1], pick[2], pick[3]
	body.nextStop = os.clock() + self.random:NextNumber(90, 180) -- not again soon
	body.corner = nil
	-- the plan goes in with them: Living.run starts the role straight away
	local plan = { kind = kind, marker = marker }
	local actor = Living.run(body, self, "stroller", function(a)
		a.plan = a.plan or plan
		self:stroller(a)
	end)
	if actor.alive then
		table.insert(self.customers, actor)
	end
end

function Outside.start(self: any)
	task.spawn(function()
		while true do
			task.wait(self.random:NextNumber(2.5, 4.5))
			if self.random:NextNumber() < 0.6 then
				local ok, problem = pcall(self.recruit, self)
				if not ok then
					warn("[Living] outside", problem)
				end
			end
		end
	end)
end

return Outside
end
