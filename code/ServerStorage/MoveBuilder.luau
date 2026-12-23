--!strict
-- Studio tool: turns lists of R6 poses into KeyframeSequences.
-- The game never runs this. It only makes the animations.
--
-- A pose is { pitch, yaw, roll, x, y, z } in the parent part's space:
-- +pitch swings a limb forward (and leans the torso back), +yaw turns left, -z is forward.
--
-- Frame options:
--   plant = "Left Leg"  shifts the body so that foot stays where the guard pose has it
--   floor = -3          height the lowest body part rests at (default: the guard's feet)
--   free = true         leave the body exactly where the pose puts it (in the air)

local Builder = {}

-- Standard R6 joints: where each limb attaches to the torso, and to itself.
local JOINTS: { [string]: { Vector3 } } = {
	["Head"] = { Vector3.new(0, 1, 0), Vector3.new(0, -0.5, 0) },
	["Right Arm"] = { Vector3.new(1, 0.5, 0), Vector3.new(-0.5, 0.5, 0) },
	["Left Arm"] = { Vector3.new(-1, 0.5, 0), Vector3.new(0.5, 0.5, 0) },
	["Right Leg"] = { Vector3.new(1, -1, 0), Vector3.new(0.5, 1, 0) },
	["Left Leg"] = { Vector3.new(-1, -1, 0), Vector3.new(-0.5, 1, 0) },
}
local SIZE: { [string]: Vector3 } = {
	["Torso"] = Vector3.new(2, 2, 1),
	["Head"] = Vector3.new(1.2, 1.2, 1.2),
	["Right Arm"] = Vector3.new(1, 2, 1),
	["Left Arm"] = Vector3.new(1, 2, 1),
	["Right Leg"] = Vector3.new(1, 2, 1),
	["Left Leg"] = Vector3.new(1, 2, 1),
}
local LIMBS = { "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

Builder.Guard = {
	Torso = { -4, -18, 0, 0, -0.08, 0 }, Head = { 2, 16 },
	["Right Arm"] = { 62, 22, 0, -0.1, 0, 0 }, ["Left Arm"] = { 78, -12, 0, 0.1, 0, -0.1 },
	["Right Leg"] = { -14, 10, 4 }, ["Left Leg"] = { 14, 16, -4 },
}

local function toCFrame(v: any): CFrame
	if typeof(v) == "CFrame" then
		return v
	end
	return CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0)
		* CFrame.fromEulerAnglesYXZ(math.rad(v[1] or 0), math.rad(v[2] or 0), math.rad(v[3] or 0))
end

local function place(poses: any, torso: CFrame): { [string]: CFrame }
	local parts = { Torso = torso }
	for _, limb in LIMBS do
		local joint = JOINTS[limb]
		parts[limb] = torso * CFrame.new(joint[1]) * toCFrame(poses[limb] or {}) * CFrame.new(-joint[2])
	end
	return parts
end

local function lowest(parts: { [string]: CFrame }): number
	local low = math.huge
	for name, cf in parts do
		local half = SIZE[name] / 2
		local reach = math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z
		low = math.min(low, cf.Y - reach)
	end
	return low
end

local function foot(parts: { [string]: CFrame }, leg: string): Vector3
	return (parts[leg] * CFrame.new(0, -1, 0)).Position
end

local guardParts = place(Builder.Guard, toCFrame(Builder.Guard.Torso))
local guardFloor = lowest(guardParts)

function Builder.build(name: string, info: any, rig: Model): KeyframeSequence
	local turns: { [string]: CFrame } = {}
	for _, joint in rig:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part1 then
			turns[joint.Part1.Name] = joint.C0.Rotation
		end
	end

	local sequence = Instance.new("KeyframeSequence")
	sequence.Name = name
	sequence.Loop = info.loop == true
	sequence.Priority = info.priority or Enum.AnimationPriority.Action

	for _, frame in info.frames do
		local poses = frame.pose or Builder.Guard
		local torso = toCFrame(poses.Torso)
		if poses ~= Builder.Guard and not frame.free then
			local parts = place(poses, torso)
			local shift = Vector3.new(0, (frame.floor or guardFloor) - lowest(parts), 0)
			if frame.plant then
				local off = foot(guardParts, frame.plant) - foot(parts, frame.plant)
				shift += Vector3.new(off.X, 0, off.Z)
			end
			torso += shift
		end

		local style = frame.style or Enum.PoseEasingStyle.Cubic
		local direction = frame.dir or Enum.PoseEasingDirection.InOut
		local function pose(part: string, turn: CFrame, weight: number): Pose
			local p = Instance.new("Pose")
			p.Name = part
			p.CFrame = if turns[part] then turns[part]:Inverse() * turn * turns[part] else CFrame.identity
			p.Weight = weight
			p.EasingStyle = style
			p.EasingDirection = direction
			return p
		end

		local keyframe = Instance.new("Keyframe")
		keyframe.Name = frame.name
		keyframe.Time = frame.t
		local rootPose = pose("HumanoidRootPart", CFrame.identity, 0)
		local torsoPose = pose("Torso", torso, 1)
		for _, limb in LIMBS do
			torsoPose:AddSubPose(pose(limb, toCFrame(poses[limb] or {}), 1))
		end
		rootPose:AddSubPose(torsoPose)
		keyframe:AddPose(rootPose)
		if frame.marker then
			local marker = Instance.new("KeyframeMarker")
			marker.Name = frame.marker
			marker.Parent = keyframe
		end
		sequence:AddKeyframe(keyframe)
	end
	return sequence
end

-- Like build, but turns the poses into one flowing motion instead of stopping
-- at each one. Saves a keyframe every 1/30 s, with the body resting on the floor
-- in all of them.
--   info.lead   = { Head = 0.05 }  seconds a part runs ahead (negative = trails)
--   info.plant  = { leg, from, to } that foot eases into its guard spot over this time
--   info.floor  = { from, to }      floor eases from -3 to the guard's feet
--   frame.marker                   kept, on the nearest saved keyframe
function Builder.smooth(name: string, info: any, rig: Model): KeyframeSequence
	local frames = info.frames
	local length = frames[#frames].t
	local parts = { "Torso", table.unpack(LIMBS) }

	local function value(i: number, part: string, axis: number): number
		local pose = frames[i].pose or Builder.Guard
		return (pose[part] and pose[part][axis]) or 0
	end
	-- Speed through a pose. Zero at the ends and wherever the motion turns
	-- around, so nothing overshoots.
	local function slope(i: number, part: string, axis: number): number
		if i == 1 or i == #frames then
			return 0
		end
		local here = value(i, part, axis)
		local before = (here - value(i - 1, part, axis)) / (frames[i].t - frames[i - 1].t)
		local after = (value(i + 1, part, axis) - here) / (frames[i + 1].t - frames[i].t)
		if before * after <= 0 then
			return 0
		end
		return 2 * before * after / (before + after)
	end
	local function sample(part: string, t: number): { number }
		t = math.clamp(t, 0, length)
		local i = 1
		while i < #frames - 1 and t > frames[i + 1].t do
			i += 1
		end
		local span = frames[i + 1].t - frames[i].t
		local s = (t - frames[i].t) / span
		local s2, s3 = s * s, s * s * s
		local out = {}
		for axis = 1, 6 do
			out[axis] = (2 * s3 - 3 * s2 + 1) * value(i, part, axis)
				+ (s3 - 2 * s2 + s) * span * slope(i, part, axis)
				+ (3 * s2 - 2 * s3) * value(i + 1, part, axis)
				+ (s3 - s2) * span * slope(i + 1, part, axis)
		end
		return out
	end
	local function ease(t: number, from: number, to: number): number
		local s = math.clamp((t - from) / (to - from), 0, 1)
		return s * s * (3 - 2 * s)
	end

	local count = math.round(length * 30)
	local baked, heights = {}, {}
	for k = 0, count do
		local t = length * k / count
		local pose: any = {}
		for _, part in parts do
			-- Leading and trailing fades out at both ends, so they match exactly.
			local lead = (info.lead and info.lead[part] or 0) * ease(t, 0, 0.2) * (1 - ease(t, length - 0.25, length))
			pose[part] = sample(part, t + lead)
		end
		local placed = place(pose, toCFrame(pose.Torso))
		if info.plant then
			local off = foot(guardParts, info.plant[1]) - foot(placed, info.plant[1])
			local amount = ease(t, info.plant[2], info.plant[3])
			pose.Torso[4] += off.X * amount
			pose.Torso[6] += off.Z * amount
		end
		local floor = -3 + (guardFloor + 3) * ease(t, info.floor[1], info.floor[2])
		heights[k] = pose.Torso[5] + floor - lowest(placed)
		baked[k] = { t = t, name = "Frame" .. k, free = true, style = Enum.PoseEasingStyle.Linear, pose = pose }
	end
	-- Soften the moments when a different part starts carrying the weight.
	for k = 0, count do
		local reach = math.min(3, k, count - k)
		local total, weight = 0, 0
		for d = -reach, reach do
			local w = reach + 1 - math.abs(d)
			total += heights[k + d] * w
			weight += w
		end
		baked[k].pose.Torso[5] = total / weight
	end
	for _, frame in frames do
		if frame.marker then
			baked[math.round(frame.t / length * count)].marker = frame.marker
		end
	end
	local list = {}
	for k = 0, count do
		table.insert(list, baked[k])
	end
	return Builder.build(name, { frames = list, loop = info.loop, priority = info.priority }, rig)
end

-- A smooth curve through numbers at given times. Never overshoots.
local function curve(times: { number }, values: { number }): (number) -> number
	local n = #times
	local slopes = table.create(n, 0)
	for i = 2, n - 1 do
		local before = (values[i] - values[i - 1]) / (times[i] - times[i - 1])
		local after = (values[i + 1] - values[i]) / (times[i + 1] - times[i])
		slopes[i] = if before * after <= 0 then 0 else 2 * before * after / (before + after)
	end
	return function(t: number): number
		t = math.clamp(t, times[1], times[n])
		local i = 1
		while i < n - 1 and t > times[i + 1] do
			i += 1
		end
		local span = times[i + 1] - times[i]
		local s = (t - times[i]) / span
		local s2, s3 = s * s, s * s * s
		return (2 * s3 - 3 * s2 + 1) * values[i] + (s3 - 2 * s2 + s) * span * slopes[i]
			+ (3 * s2 - 2 * s3) * values[i + 1] + (s3 - s2) * span * slopes[i + 1]
	end
end

-- Aims a straight limb from its socket at a point. If the point is closer than
-- the limb is long, the limb slides into the body, like R6 animators do by hand.
local function reach(torso: CFrame, limb: string, point: Vector3, front: Vector3): CFrame
	local joint = JOINTS[limb]
	local socket = torso * CFrame.new(joint[1])
	local top = socket * CFrame.new(-joint[2] + Vector3.yAxis * joint[2].Y) -- middle of the limb's top
	local up = (top.Position - point).Unit
	local right = front:Cross(up)
	right = if right.Magnitude > 0.05 then right.Unit else torso.RightVector
	local turn = CFrame.fromMatrix(Vector3.zero, right, up)
	local center = point + up * (SIZE[limb].Y / 2)
	return socket:ToObjectSpace((turn + center) * CFrame.new(joint[2]))
end

Builder.Feet = {} :: { [string]: { number } }
for _, leg in { "Right Leg", "Left Leg" } do
	local at = foot(guardParts, leg)
	Builder.Feet[leg] = { at.X, at.Z, 0 }
end

-- For moves with planted feet, gripping hands or flying bodies. Anything a
-- frame leaves out carries over from the frame before.
--   frame.pose   = as above; Torso height is used as written, but never sinks through the floor
--   frame.feet   = { ["Right Leg"] = { x, z, lift } }  where each foot is
--   frame.stand  = 1 feet stay on those spots, 0 legs follow the pose
--   frame.hands  = { ["Right Arm"] = { x, y, z } }  a spot on the other person's torso
--   frame.grip   = 1 hands hold those spots, 0 arms follow the pose. Or one number per arm.
--   info.partner = (t) -> CFrame  the other person's torso, seen from this root
-- Returns the sequence, and (t) -> part positions for lining up a partner.
function Builder.act(name: string, info: any, rig: Model): (KeyframeSequence, (number) -> { [string]: CFrame })
	local times, filled = {}, {}
	local last: any = { stand = 0, grip = 0, pose = Builder.Guard, feet = Builder.Feet, hands = { ["Right Arm"] = { 0, 0, 0 }, ["Left Arm"] = { 0, 0, 0 } } }
	for i, frame in info.frames do
		local merged = { stand = frame.stand or last.stand, grip = frame.grip or last.grip, pose = {}, feet = {}, hands = {} }
		for _, part in { "Torso", table.unpack(LIMBS) } do
			merged.pose[part] = (frame.pose and frame.pose[part]) or last.pose[part] or {}
		end
		for _, leg in { "Right Leg", "Left Leg" } do
			merged.feet[leg] = (frame.feet and frame.feet[leg]) or last.feet[leg]
		end
		for _, arm in { "Right Arm", "Left Arm" } do
			merged.hands[arm] = (frame.hands and frame.hands[arm]) or last.hands[arm]
		end
		times[i], filled[i], last = frame.t, merged, merged
	end
	local function channel(get: (any) -> number): (number) -> number
		local values = {}
		for i, frame in filled do
			values[i] = get(frame)
		end
		return curve(times, values)
	end
	local function list(kind: string, part: string, count: number)
		local curves = {}
		for axis = 1, count do
			curves[axis] = channel(function(frame) return frame[kind][part][axis] or 0 end)
		end
		return curves
	end
	local pose, feet, hands = {}, {}, {}
	for _, part in { "Torso", table.unpack(LIMBS) } do
		pose[part] = list("pose", part, 6)
	end
	for _, leg in { "Right Leg", "Left Leg" } do
		feet[leg] = list("feet", leg, 3)
	end
	for _, arm in { "Right Arm", "Left Arm" } do
		hands[arm] = list("hands", arm, 3)
	end
	local stand = channel(function(frame) return frame.stand end)
	local grip = {}
	for _, arm in { "Right Arm", "Left Arm" } do
		grip[arm] = channel(function(frame) return if type(frame.grip) == "table" then frame.grip[arm] else frame.grip end)
	end

	local function poseAt(t: number): { [string]: CFrame }
		local out = {}
		for part, curves in pose do
			local v = {}
			for axis = 1, 6 do
				v[axis] = curves[axis](t)
			end
			out[part] = toCFrame(v)
		end
		local planted = stand(t)
		for _ = 1, 2 do
			if info.partner then
				local other = info.partner(t)
				for arm, c in hands do
					local point = other * Vector3.new(c[1](t), c[2](t), c[3](t))
					local held = grip[arm](t)
					if held > 0.001 then
						out[arm] = out[arm]:Lerp(reach(out.Torso, arm, point, out.Torso.UpVector), held)
					end
				end
			end
			-- Never through the floor.
			local placed = place(out, out.Torso)
			if planted > 0.5 then
				placed["Right Leg"], placed["Left Leg"] = nil, nil
			end
			local under = -3 - lowest(placed)
			if under > 0 then
				out.Torso += Vector3.yAxis * under
			end
		end
		if planted > 0.001 then
			for leg, c in feet do
				local point = Vector3.new(c[1](t), -3 + c[3](t), c[2](t))
				for _ = 1, 3 do -- lift the ankle until the tilted sole rests on the floor
					local cf = (out.Torso * CFrame.new(JOINTS[leg][1])) * reach(out.Torso, leg, point, -Vector3.zAxis) * CFrame.new(-JOINTS[leg][2])
					local dip = math.abs(cf.RightVector.Y) * 0.5 + math.abs(cf.LookVector.Y) * 0.5
					point = Vector3.new(point.X, -3 + c[3](t) + dip, point.Z)
				end
				out[leg] = out[leg]:Lerp(reach(out.Torso, leg, point, -Vector3.zAxis), planted)
			end
		end
		local under = -3 - lowest(place(out, out.Torso)) -- feet on their way to a spot
		if under > 0 then
			out.Torso += Vector3.yAxis * under
		end
		return out
	end

	local length = times[#times]
	local count = math.round(length * 30)
	local baked = {}
	for k = 0, count do
		local t = length * k / count
		baked[k + 1] = { t = t, name = "Frame" .. k, free = true, style = Enum.PoseEasingStyle.Linear, pose = poseAt(t) }
	end
	for _, frame in info.frames do
		if frame.marker then
			baked[math.round(frame.t / length * count) + 1].marker = frame.marker
		end
	end
	local sequence = Builder.build(name, { frames = baked, loop = info.loop, priority = info.priority }, rig)
	return sequence, function(t: number)
		local out = poseAt(t)
		return place(out, out.Torso)
	end
end

-- Reads a saved keyframe back as a pose, so one move can start where another ends.
function Builder.read(sequence: KeyframeSequence, last: boolean, rig: Model): any
	local turns = {}
	for _, joint in rig:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part1 then
			turns[joint.Part1.Name] = joint.C0.Rotation
		end
	end
	local frames = sequence:GetKeyframes()
	table.sort(frames, function(a: any, b: any) return a.Time < b.Time end)
	local out = {}
	for _, p in (frames[if last then #frames else 1] :: any):GetDescendants() do
		if p:IsA("Pose") and turns[p.Name] and p.Weight > 0 then
			local cf = turns[p.Name] * p.CFrame * turns[p.Name]:Inverse()
			local x, y, z = cf:ToEulerAnglesYXZ()
			out[p.Name] = { math.deg(x), math.deg(y), math.deg(z), cf.X, cf.Y, cf.Z }
		end
	end
	return out
end

return Builder
