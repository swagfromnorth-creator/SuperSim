--!strict
-- Limp bodies, shared by the city's fights (Server.Combat) and the free-flow
-- fight (FlowFightServer). body: anything with model, humanoid and root.

local Ragdoll = {}

-- A small R6 ragdoll tuned for citizen bodies: loose limbs, a supported neck,
-- and the HumanoidRootPart stays connected so the whole body remains recoverable.
function Ragdoll.on(body: any)
	if body.ragdoll then
		return
	end
	local model, humanoid = body.model, body.humanoid
	local data = { joints = {}, parts = {} }
	body.ragdoll = data
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			data.parts[item] = item.CanCollide
			if item.Name ~= "HumanoidRootPart" and not item:FindFirstAncestorOfClass("Accessory") then
				item.CanCollide = true
			end
			item.Anchored = false
		elseif item:IsA("Motor6D") and item.Part0 and item.Part1 then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Name, a1.Name = "CitizenRagdollA0", "CitizenRagdollA1"
			a0.CFrame, a1.CFrame = item.C0, item.C1
			a0.Parent, a1.Parent = item.Part0, item.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Name = "CitizenRagdollJoint"
			socket.Attachment0, socket.Attachment1 = a0, a1
			socket.LimitsEnabled = true
			socket.UpperAngle = if item.Name == "Neck" then 32 else 58
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = if item.Name == "Neck" then -22 else -38
			socket.TwistUpperAngle = if item.Name == "Neck" then 22 else 38
			socket.MaxFrictionTorque = 6
			socket.Parent = item.Part0
			table.insert(data.joints, { motor = item, a0 = a0, a1 = a1, socket = socket })
			item.Enabled = false
		end
	end
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	body.root:SetNetworkOwner(nil)
	model:SetAttribute("Ragdolled", true)
end

function Ragdoll.off(body: any)
	local data = body.ragdoll
	if not data then
		return
	end
	for _, joint in data.joints do
		joint.motor.Enabled = true
		joint.socket:Destroy()
		joint.a0:Destroy()
		joint.a1:Destroy()
	end
	for part, canCollide in data.parts do
		if part.Parent then
			part.CanCollide = canCollide
		end
	end
	body.ragdoll = nil
	body.model:SetAttribute("Ragdolled", nil)
	body.humanoid.PlatformStand = false
	body.humanoid.AutoRotate = true
	body.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
end

return Ragdoll
