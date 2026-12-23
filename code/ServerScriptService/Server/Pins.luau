--!strict
-- Tackles, and the fight on the floor afterwards. Works for any mix of players
-- and citizens.
--
-- Nobody sees it, but there is a bar from 0 to 100. The person underneath is
-- pushing it up, the one on top is pushing it down. Mashing any button moves it
-- a little, landing a punch moves it a lot. At 100 they throw the other one off.
-- At 0 they get finished.

local TweenService = game:GetService("TweenService")

local Brains = require(script.Parent.Brains)
local Stats = require(script.Parent.Stats)

local GAP = 2.2 -- studs between the two roots; the animations are made for this
local LYING = 4.3 -- studs of floor a lying person needs behind their root
local SLIDE = 4 -- studs a tackle carries both of them
local DECIDE = 0.6 -- seconds after landing contact to press something and stay on top

local START, MASH, HIT = 45, 3, 9
local MASH_GAP = 0.085 -- counts at most this often, however fast they press
local PUNCH_GAP = 0.48
local LANDS = 0.18 -- seconds until a punch on the floor connects
local DRIFT = 2 -- per second, in favour of whoever is underneath
local TIME_LIMIT = 14
local DAMAGE = { tackle = 10, top = 7, under = 5, thrown = 8, finish = 25 }

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances = { workspace:WaitForChild("City") }

local Pins = {}
Pins.__index = Pins

-- "Who" is a Player, or a citizen's body.
local function isPlayer(who: any): boolean
	return typeof(who) == "Instance"
end

local function flat(v: Vector3): Vector3
	local level = Vector3.new(v.X, 0, v.Z)
	return if level.Magnitude > 0.01 then level.Unit else Vector3.zAxis
end

function Pins.new(combat: any, show: (Model, string, Player?) -> (), pinEvent: RemoteEvent, struggleEvent: RemoteEvent)
	local self = setmetatable({
		combat = combat,
		show = show,
		event = pinEvent,
		of = {} :: { [any]: any }, -- the pin someone is in
		random = Random.new(),
	}, Pins)
	struggleEvent.OnServerEvent:Connect(function(player, kind)
		local pin = self.of[player]
		if pin then
			self:_press(pin, player, kind == "Punch")
		end
	end)
	return self
end

function Pins._here(self: any, pin: any, who: any): boolean
	if isPlayer(who) then
		return who.Parent ~= nil and who.Character == pin.model[who] and self.combat.livingRoot(who) ~= nil
	end
	return self.combat:isHere(who)
end

local function rootOf(who: any): BasePart?
	if isPlayer(who) then
		return who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	end
	return who.root
end

-- Standing height at a spot.
local function onFloor(position: Vector3): Vector3
	local hit = workspace:Raycast(position, Vector3.new(0, -8, 0), walls)
	return if hit then Vector3.new(position.X, hit.Position.Y + 3, position.Z) else position
end

local function slide(root: BasePart, target: CFrame, seconds: number)
	TweenService:Create(root, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = target }):Play()
end

function Pins._harm(self: any, pin: any, by: any, who: any, damage: number, event: string)
	if not self:_here(pin, who) then
		return
	end
	if isPlayer(who) then
		local humanoid = who.Character:FindFirstChildOfClass("Humanoid")
		humanoid.Health = math.max(humanoid.Health - damage, 1)
		self.combat.hooks.playerHurt(by, who, event)
	else
		who.fight.health -= damage
		who.fight.last = os.clock()
		if isPlayer(by) and by.Parent then
			self.combat.hooks.citizenHurt(by, who.citizen, event)
		end
	end
end

local function spent(who: any): boolean
	if isPlayer(who) then
		local humanoid = who.Character and who.Character:FindFirstChildOfClass("Humanoid")
		return humanoid ~= nil and humanoid.Health <= 1
	end
	return who.fight ~= nil and who.fight.health <= 0
end

-- Someone tackled someone. False if it can't happen.
function Pins.begin(self: any, top: any, under: any): boolean
	local topRoot, underRoot = rootOf(top), rootOf(under)
	if self.of[top] or self.of[under] or not topRoot or not underRoot then
		return false
	end
	if isPlayer(under) and not self.combat:canBeHit(under) then
		return false
	end
	local pin: any = {
		top = top, under = under, progress = START, started = os.clock(), phase = "tackle", stay = not isPlayer(top),
		model = {}, pressed = {}, nextPunch = {}, swing = {}, side = {}, think = {},
	}

	-- Make sure there is room to land.
	local forward = flat(underRoot.Position - topRoot.Position)
	local behind = flat(underRoot.CFrame.LookVector):Dot(forward) > 0.2 -- they never saw it coming
	-- Lined up on the person being tackled, so they aren't pulled backwards.
	local from = underRoot.Position - forward * GAP
	local reach = GAP + LYING + SLIDE
	local wall = workspace:Raycast(from - Vector3.yAxis * 1.5, forward * reach, walls)
	local room = if wall then wall.Distance else reach
	local carried = math.clamp(room - GAP - LYING, 0, SLIDE)
	from -= forward * math.max(GAP + LYING - room, 0)
	local function topAt(distance: number): CFrame
		local position = onFloor(from + forward * distance)
		return CFrame.lookAt(position, position + forward)
	end
	local function underAt(distance: number): CFrame
		local position = onFloor(from + forward * (distance + GAP))
		return CFrame.lookAt(position, position - forward)
	end

	for _, who in { top, under } do
		self.of[who] = pin
		pin.pressed[who], pin.nextPunch[who], pin.swing[who], pin.side[who] = 0, 0, 0, 0
		if isPlayer(who) then
			pin.model[who] = who.Character
			local root = rootOf(who) :: BasePart
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true
			self.combat:setDown(who, who == under)
			self.event:FireClient(who, "Start", if who == top then "Top" else "Under")
		else
			pin.model[who] = who.model
			local fight = self.combat:engage(who)
			self.combat:plant(who, true)
			who.settling = nil
			who.root.Anchored = true
			self.combat:guard(who, false)
			if who.tween then
				who.tween:Cancel()
				who.tween = nil
			end
			fight.hits += 1 -- cancels a punch they were throwing
			fight.busyUntil = math.huge
			fight.down = who == under
			fight.mode = if who == under then "pinned" else "pinning"
			pin.think[who] = os.clock() + self.random:NextNumber(0.6, 1)
		end
	end
	topRoot.CFrame, underRoot.CFrame = topAt(0), underAt(0)
	slide(topRoot, topAt(carried), 0.5)
	slide(underRoot, underAt(carried), 0.5)
	pin.forward = forward
	pin.behind = behind

	self.show(pin.model[top], "Tackle")
	self.show(pin.model[under], if behind then "TackledBack" else "Tackled")
	self:_harm(pin, top, under, DAMAGE.tackle * Stats.force(top), "hit")
	task.spawn(function()
		self:_run(pin)
	end)
	return true
end

function Pins._push(_self: any, pin: any, who: any, amount: number)
	pin.progress += if who == pin.under then amount else -amount
end

-- A button press. Punches only count as punches if there has been time to swing.
function Pins._press(self: any, pin: any, who: any, punch: boolean)
	if pin.over then
		return
	end
	if pin.phase == "tackle" then
		pin.stay = pin.stay or who == pin.top
		return
	end
	local now = os.clock()
	if punch and now >= pin.nextPunch[who] then
		pin.nextPunch[who] = now + PUNCH_GAP
		self:_punch(pin, who)
	elseif now - pin.pressed[who] >= MASH_GAP then
		pin.pressed[who] = now
		self:_push(pin, who, MASH * Stats.struggle(who))
	end
end

function Pins._punch(self: any, pin: any, who: any)
	local onTop = who == pin.top
	local other = if onTop then pin.under else pin.top
	pin.side[who] = 1 - pin.side[who]
	local side = if pin.side[who] == 1 then "Right" else "Left"
	pin.swing[who] += 1
	local swing = pin.swing[who]
	self.show(pin.model[who], (if onTop then "PinPunch" else "PinnedPunch") .. side)
	task.delay(LANDS, function()
		if pin.over or pin.swing[who] ~= swing or not self:_here(pin, who) or not self:_here(pin, other) then
			return -- too late, or they were hit first
		end
		pin.swing[other] += 1 -- knocks their own punch off course
		self.show(pin.model[other], (if onTop then "PinnedHit" else "PinRocked") .. side)
		self:_push(pin, who, HIT)
		self:_harm(pin, who, other, (if onTop then DAMAGE.top else DAMAGE.under) * Stats.force(who), "hit")
	end)
end

-- Someone outside the pin hit one of them.
function Pins.struck(self: any, who: any, by: any, damage: number)
	local pin = self.of[who]
	if pin.over then
		return
	end
	self:_push(pin, if who == pin.top then pin.under else pin.top, HIT * 2)
	self:_harm(pin, by, who, damage, "hit")
	self.show(pin.model[who], if who == pin.top then "PinRockedRight" else "PinnedHitRight")
end

-- Citizens press buttons too. Brave and healthy ones struggle harder.
function Pins._think(self: any, pin: any, who: any, delta: number)
	if isPlayer(who) then
		return
	end
	local now = os.clock()
	local nerve = Brains.courage(who.citizen) / 100
	local energy = 0.6 + 0.4 * math.clamp(who.fight.health / 100, 0, 1)
	local onTop = who == pin.top
	self:_push(pin, who, (if onTop then 1.5 + nerve * 1.5 else 2.5 + nerve * 3.5) * energy * MASH * delta)
	if now >= pin.think[who] then
		pin.think[who] = now + (if onTop then self.random:NextNumber(0.65, 1.2) else self.random:NextNumber(0.9, 1.8))
		if onTop or nerve > 0.4 then
			self:_press(pin, who, true)
		end
	end
end

function Pins._run(self: any, pin: any)
	local top, under = pin.top, pin.under
	while os.clock() - pin.started < DECIDE do
		task.wait()
	end
	if not self:_here(pin, top) or not self:_here(pin, under) then
		self:_abandon(pin)
		return
	end
	if not pin.stay then
		-- Pushes off and stands up.
		pin.over = true
		task.delay(1.6 - DECIDE, self._release, self, pin, top, under)
		self:_recover(pin, under, top, 2)
		return
	end

	pin.phase = "pin"
	self.show(pin.model[top], "Pin")
	self.show(pin.model[under], if pin.behind then "PinnedTurn" else "Pinned")
	local last = os.clock()
	local began = last
	while true do
		local delta = task.wait(0.05)
		if not self:_here(pin, top) or not self:_here(pin, under) then
			self:_abandon(pin)
			return
		end
		pin.progress += DRIFT * delta
		self:_think(pin, top, delta)
		self:_think(pin, under, delta)
		pin.model[under]:SetAttribute("Struggle", math.clamp(math.round(pin.progress / 10) / 10, 0, 1))
		local tooLong = os.clock() - began > TIME_LIMIT
		if spent(top) or pin.progress >= 100 or (tooLong and pin.progress >= 50) then
			self:_escape(pin)
			return
		elseif spent(under) or pin.progress <= 0 or tooLong then
			self:_finish(pin)
			return
		end
	end
end

function Pins._escape(self: any, pin: any)
	local top, under = pin.top, pin.under
	pin.over, pin.result = true, "escaped"
	self.show(pin.model[under], "PinnedEscape")
	self.show(pin.model[top], "PinThrown")
	local root = rootOf(top) :: BasePart
	local wall = workspace:Raycast(root.Position - Vector3.yAxis * 1.5, -pin.forward * (LYING + 2), walls)
	local back = math.clamp((if wall then wall.Distance else LYING + 2) - LYING, 0, 2)
	task.delay(0.15, slide, root, root.CFrame - pin.forward * back, 0.45)
	task.delay(0.58, self._harm, self, pin, under, top, DAMAGE.thrown, "hit")
	self:_recover(pin, under, top, 0.8) -- first one up
	self:_recover(pin, top, under, 2)
end

function Pins._finish(self: any, pin: any)
	local top, under = pin.top, pin.under
	pin.over, pin.result = true, "finished"
	self.show(pin.model[top], "PinFinish")
	self.show(pin.model[under], "PinnedFinish")
	task.delay(0.5, self._harm, self, pin, top, under, DAMAGE.finish * Stats.force(top), "knockout")
	task.delay(1.7, self._release, self, pin, top, under)
	self:_recover(pin, under, top, 3.4)
end

-- One of them left or died. Let the other one up.
function Pins._abandon(self: any, pin: any)
	pin.over = true
	local top, under = pin.top, pin.under
	if self:_here(pin, top) then
		self.show(pin.model[top], if pin.phase == "pin" then "PinFinish" else "DiveMiss")
		task.delay(1.6, self._release, self, pin, top, under)
	else
		self.of[top] = nil
	end
	if self:_here(pin, under) then
		self:_recover(pin, under, top, 0.5)
	else
		self.of[under] = nil
	end
end

function Pins._recover(self: any, pin: any, who: any, other: any, after: number)
	task.delay(after, function()
		if self:_here(pin, who) then
			self.show(pin.model[who], "GetUp")
			task.wait(1.5)
		end
		self:_release(pin, who, other)
	end)
end

function Pins._release(self: any, pin: any, who: any, other: any)
	if self.of[who] ~= pin then
		return
	end
	self.of[who] = nil
	if not self:_here(pin, who) then
		return
	end
	pin.model[who]:SetAttribute("Struggle", nil)
	local won = who == pin.top and pin.result ~= "escaped"
	if isPlayer(who) then
		local root = rootOf(who) :: BasePart
		root.Anchored = false
		root:SetNetworkOwner(who)
		self.combat:setDown(who, false, not won)
		local humanoid = who.Character:FindFirstChildOfClass("Humanoid")
		humanoid.Health = math.max(humanoid.Health, if pin.result == "finished" and not won then 35 else 15) -- 35: same as after any knockout (Server.Combat)
		self.event:FireClient(who, "End")
		return
	end
	local fight = who.fight
	if not fight then
		return
	end
	fight.down = false
	fight.busyUntil = 0
	fight.last = os.clock()
	if fight.health <= 0 or (pin.result == "finished" and not won) then
		fight.health = 60
	end
	if pin.result == "escaped" and who == pin.under then
		fight.bold = true -- throwing someone off gives them courage
	end
	if won then
		fight.mode, fight.foe = "fight", other
	elseif isPlayer(other) and other.Parent then
		self.combat.hooks.wasHit(who, other)
	else
		self.combat:calm(who)
	end
end

return Pins
