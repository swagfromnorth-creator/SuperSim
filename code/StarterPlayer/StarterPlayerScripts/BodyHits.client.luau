--!strict
-- Bends a body where it was hit, on top of whatever animation is playing: the
-- head whips, the shoulders give and the hips rock the way the blow went, then
-- spring back. By how hard it was, so no two hits look the same. Also the thud
-- of a stumble into a wall, and of a limp body landing.
-- The server says what was hit (Combat.Impact); this is only on your screen.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local combat = ReplicatedStorage:WaitForChild("Combat")
local Moves = require(combat:WaitForChild("Moves"))
local MovePlayer = require(combat:WaitForChild("MovePlayer"))
local Concussion = require(game:GetService("ReplicatedStorage"):WaitForChild("Concussion")) :: any
local Effects = require(ReplicatedStorage:WaitForChild("Effects"))

local FAR = 90 -- studs from you: further away it isn't worth doing
-- How stiff each part is, how quickly it settles, and the furthest it bends (degrees).
local PARTS: { [string]: { number } } = {
	Head = { 260, 17, 42 },
	Torso = { 210, 17, 13 },
	["Right Arm"] = { 130, 12, 38 },
	["Left Arm"] = { 130, 12, 38 },
}
local JOINT = { Head = "Neck", Torso = "RootJoint", ["Right Arm"] = "Right Shoulder", ["Left Arm"] = "Left Shoulder" }

type Bend = { joint: Motor6D, at: Vector3, speed: Vector3, stiff: number, damp: number, most: number, base: CFrame?, wrote: CFrame? }
type Body = { root: BasePart, bends: { [string]: Bend }, hips: { Bend } }
local bodies: { [Model]: Body } = {}

local function joint(model: Model, name: string): Motor6D?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("Motor6D") then found else nil
end

local function bodyOf(model: Model): Body?
	local body = bodies[model]
	if body then
		return body
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local bends, hips = {}, {}
	for part, numbers in PARTS do
		local found = joint(model, JOINT[part])
		if found then
			bends[part] = { joint = found, at = Vector3.zero, speed = Vector3.zero, stiff = numbers[1], damp = numbers[2], most = math.rad(numbers[3]) }
		end
	end
	for _, name in { "Right Hip", "Left Hip" } do
		local found = joint(model, name)
		if found then
			table.insert(hips, { joint = found, at = Vector3.zero, speed = Vector3.zero, stiff = 0, damp = 0, most = 1 })
		end
	end
	body = { root = root, bends = bends, hips = hips } :: Body
	bodies[model] = body
	return body
end

-- Bends are kept as axis * angle in the root's space.
;(combat:WaitForChild("Impact") :: RemoteEvent).OnClientEvent:Connect(function(model: Model?, way: Vector3, power: number, what: string?)
	local me = Players.LocalPlayer.Character
	local mine = me and me.PrimaryPart
	if not model or not model.PrimaryPart or not mine or (model.PrimaryPart.Position - mine.Position).Magnitude > FAR then
		return
	end
	if what == "Wall" then
		task.wait(0.1) -- the shove gets there first
		local torso = model:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			MovePlayer.sound(model, "WallHit")
			if model == me then
				Concussion.hit(0.55)
			end
			Effects.hit(torso.Position + way * 0.7, way, 0.4, false)
		end
		way, power = -way, power * 0.6 -- thrown back off it
	end
	if model:GetAttribute("Ragdolled") then
		return
	end
	local body = bodyOf(model)
	if not body then
		return
	end
	local weight = Moves.weight(what)
	local low = weight ~= nil and weight.low == true
	local go = body.root.CFrame:VectorToObjectSpace(way)
	local tilt = Vector3.yAxis:Cross(go) -- tips over the way it went
	local twist = Vector3.yAxis * (if weight then weight.side else 0)
	local hard = math.clamp(power, 0.4, 5)
	local wobble = 0.85 + math.random() * 0.3
	local function hit(part: string, axis: Vector3, amount: number)
		local bend = body.bends[part]
		if bend then
			bend.speed += axis * amount * hard * wobble
		end
	end
	if what == "Blocked" then
		hit("Right Arm", tilt, -6)
		hit("Left Arm", tilt, -6)
		hit("Torso", tilt, 1.5)
	elseif low then
		hit("Torso", tilt, -1.6) -- folds over it
		hit("Head", tilt, -4)
		hit("Right Arm", tilt, -3)
		hit("Left Arm", tilt, -3)
	else
		hit("Head", tilt + twist * 0.9, 6)
		hit("Torso", tilt + twist * 0.7, 1.6)
		hit("Right Arm", tilt, 2.4 + math.random())
		hit("Left Arm", tilt, 2.4 + math.random())
	end
end)

-- Your own strikes. Landing: the shock comes back up your arm and into your
-- shoulders. Missing: nothing stops you, so you're pulled round after it.
;(combat:WaitForChild("Follow") :: BindableEvent).Event:Connect(function(model: Model, name: string, landed: boolean)
	local weight = Moves.weight(name)
	local body = bodyOf(model)
	if not weight or not body then
		return
	end
	local ahead = Vector3.yAxis:Cross(-Vector3.zAxis) -- tips forward
	local round = Vector3.yAxis * (if weight.side ~= 0 then -math.sign(weight.side) else 0.4)
	local hard = math.clamp(weight.power, 0.5, 4)
	for part, bend in body.bends do
		local amount = if part == "Torso" then 1.1 elseif part == "Head" then 0.8 else 1
		if landed then
			bend.speed -= (ahead * 0.7 + round * 0.6) * amount * hard
		elseif part ~= "Head" then
			bend.speed += (ahead * 1.2 + round) * amount * hard
		else
			bend.speed += ahead * 1.6 * hard
		end
	end
end)

-- Adds a turn (in the space of the part the joint hangs from) to an animated joint.
local function apply(bend: Bend, turn: CFrame)
	local motor = bend.joint
	local current = motor.Transform
	if not bend.wrote or current ~= bend.wrote then
		bend.base = current -- the animation has moved it since
	end
	local rest = motor.C0.Rotation
	local new = rest:Inverse() * turn * rest * (bend.base :: CFrame)
	motor.Transform = new
	bend.wrote = motor.Transform
end
local function turnOf(v: Vector3): CFrame
	return if v.Magnitude > 1e-4 then CFrame.fromAxisAngle(v.Unit, v.Magnitude) else CFrame.identity
end

-- After animations are worked out, before they're shown.
RunService.Stepped:Connect(function(_, dt)
	for model, body in bodies do
		if not body.root.Parent or model:GetAttribute("Ragdolled") then
			bodies[model] = nil
			continue
		end
		local moving = false
		for _, bend in body.bends do
			local left = math.min(dt, 0.1)
			while left > 0 do -- small steps, so a slow frame can't make it explode
				local step = math.min(left, 1 / 120)
				bend.speed += (-bend.stiff * bend.at - bend.damp * bend.speed) * step
				bend.at += bend.speed * step
				left -= step
			end
			if bend.at.Magnitude > bend.most then
				bend.at = bend.at.Unit * bend.most
				bend.speed *= 0.5
			end
			moving = moving or bend.at.Magnitude > 0.004 or bend.speed.Magnitude > 0.05
		end
		if not moving then
			for _, bend in body.bends do
				if bend.wrote and bend.joint.Transform == bend.wrote then
					bend.joint.Transform = bend.base :: CFrame
				end
			end
			for _, hip in body.hips do
				if hip.wrote and hip.joint.Transform == hip.wrote then
					hip.joint.Transform = hip.base :: CFrame
				end
			end
			bodies[model] = nil
			continue
		end
		local rock = CFrame.identity
		for part, bend in body.bends do
			local turn = turnOf(bend.at)
			if part == "Torso" then
				rock = turn
			end
			apply(bend, turn)
		end
		for _, hip in body.hips do
			apply(hip, rock:Inverse()) -- the legs stay under them
		end
	end
end)

-- A limp body hitting the ground.
local function watch(instance: Instance)
	local model = instance :: Model
	model:GetAttributeChangedSignal("Ragdolled"):Connect(function()
		local torso = model:FindFirstChild("Torso") :: BasePart?
		if not model:GetAttribute("Ragdolled") or not torso or model:GetAttribute("Stomped") then
			return
		end
		local started, fastest = os.clock(), 0
		while os.clock() - started < 2.5 and torso.Parent and model:GetAttribute("Ragdolled") do
			RunService.Heartbeat:Wait()
			local down = -torso.AssemblyLinearVelocity.Y
			fastest = math.max(fastest, down)
			if fastest > 4 and down < fastest * 0.35 then
				MovePlayer.sound(model, "BodyFall", 1, math.clamp(fastest / 14, 0.5, 1.2))
				if fastest > 30 then
					MovePlayer.sound(model, "Crush", 1, 0.8) -- thrown or dropped from high up
				end
				Effects.body(torso.Position, fastest > 22)
				return
			end
		end
	end)
end
CollectionService:GetInstanceAddedSignal("Citizen"):Connect(watch)
for _, model in CollectionService:GetTagged("Citizen") do
	watch(model)
end
