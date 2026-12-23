-- Works out where everyone is and what they're doing at any moment of a scene.
--
-- scene = { name, len?, people = { {
--    look = "npc:12", x, z, face (degrees, 0 = towards -Z), rest = "Idle", props = { "Broom" },
--    steps = { { at = 0, clip = "Talk" },
--              { at = 2, clip = "Walk", to = { x, z }, run? },
--              { at = 3, clip = "FlowJab", target = 2 },     steps in and hits person 2
--              { at = 3.1, clip = "FlowHitJab", by = 1 } } } } }   faces person 1, pushed back
local Data = require(script.Parent.Data)
local Sim = {}
local OFF = { Chair = Vector3.new(2.3, 0, 0), Stool = Vector3.new(0, 0, 2.3) } -- where they stand before sitting
local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local function heading(v) return math.atan2(-v.X, -v.Z) end
local function turned(face, v) return CFrame.Angles(0, face, 0) * v end

function Sim.compile(scene)
	local people, events = {}, {}
	for i, person in scene.people do
		people[i] = { pos = Vector3.new(person.x or 0, 0, person.z or 0), face = math.rad(person.face or 0), segs = {}, furniture = {}, rest = person.rest or "Idle" }
		table.insert(events, { i = i, at = -100, step = { clip = person.rest or "Idle", at = -100 }, k = 0, first = true })
		for k, step in person.steps or {} do
			if Data.clip(step.clip) then table.insert(events, { i = i, at = step.at or 0, step = step, k = k }) end
		end
	end
	table.sort(events, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		local x, y = a.step.target and 0 or 1, b.step.target and 0 or 1
		if x ~= y then return x < y end
		if a.i ~= b.i then return a.i < b.i end
		return a.k < b.k
	end)
	local length = 0
	for n, e in events do
		local st, step, info = people[e.i], e.step, Data.clip(e.step.clip)
		local seg = { at = e.at, clip = step.clip, k = e.k, p0 = st.pos, f0 = st.face, s0 = st.seat, dur = 0.12, late = 0 }
		local seat = Data.seat(step.clip)
		local other = people[step.target or step.by or 0]
		if step.clip == "Walk" or (step.to and step.clip == "Run") then
			if st.seat and OFF[st.seat] then seg.p0 = st.pos + turned(st.face, OFF[st.seat]) seg.s0 = nil end
			local to = Vector3.new(step.to and step.to[1] or st.pos.X, 0, step.to and step.to[2] or st.pos.Z)
			local way = to - seg.p0
			seg.dur = math.max(way.Magnitude / (step.clip == "Run" and 16 or 7), 0.05)
			seg.p1, seg.linear, seg.travel = to, true, way.Magnitude
			seg.f1 = if way.Magnitude > 0.05 then heading(way) else st.face
			st.seat = nil
		elseif seat then
			local off = OFF[seat] and turned(st.face, OFF[seat]) or Vector3.zero
			if step.clip:find("Up$") then
				if not st.seat then seg.p0, seg.s0 = st.pos, seat end
				seg.p1, seg.dur = seg.p0 + off, 0.65
				st.seat = nil
				seg.seatAt = seg.p0
			else
				if st.seat ~= seat then
					if step.clip:find("Down$") then seg.p1, seg.dur = st.pos - off, 0.6 else seg.s0 = seat end
				end
				st.seat = seat
			end
		else
			if st.seat then
				seg.p1 = st.pos + (OFF[st.seat] and turned(st.face, OFF[st.seat]) or Vector3.zero)
				seg.dur = 0.5
				st.seat = nil
			end
			if other and step.target then
				local pair = Data.pairs[step.clip]
				local way = other.pos - st.pos
				way = if way.Magnitude > 0.05 then way.Unit else turned(st.face, Vector3.new(0, 0, -1))
				seg.f1 = heading(way)
				if pair and not pair.calm then
					seg.p1 = other.pos - way * pair.gap
					seg.dur = math.max(Data.startOf(step.clip) * 0.9, 0.08)
				end
			elseif other and step.by then
				local way = st.pos - other.pos
				if way.Magnitude > 0.05 then
					way = way.Unit
					seg.f1 = heading(if Data.fromBehind[step.clip] then way else -way)
					local pair = Data.pairs[step.cause or Data.causedBy[step.clip] or ""]
					if pair and pair.push > 0 then
						seg.p1, seg.dur = st.pos + way * pair.push, if pair.push > 3 then 0.42 else 0.18
						seg.out = true
					end
				end
			end
		end
		if step.glide then -- { x, z, seconds until it starts, how long }
			local g = step.glide
			seg.p1, seg.wait, seg.dur, seg.out = Vector3.new(g[1], 0, g[2]), g[3], g[4], nil
		end
		if step.face then seg.f1 = math.rad(step.face) end
		seg.p1, seg.f1, seg.s1 = seg.p1 or seg.p0, seg.f1 or seg.f0, st.seat
		-- turn the short way
		seg.f1 = seg.f0 + (seg.f1 - seg.f0 + math.pi) % (2 * math.pi) - math.pi
		st.pos, st.face = seg.p1, seg.f1
		for _, kind in Data.furniture(step.clip) do
			if not st.furniture[kind] then st.furniture[kind] = CFrame.new(seg.seatAt or seg.p1) * CFrame.Angles(0, seg.f1, 0) end
		end
		table.insert(st.segs, seg)
		if not e.first then
			length = math.max(length, e.at + (if seg.linear then seg.dur elseif info.loop then (step.dur or math.max(info.length, 3)) else info.length))
		end
	end
	for _, st in people do for k, seg in st.segs do seg.upTo = st.segs[k + 1] and st.segs[k + 1].at or math.huge end end
	return { people = people, length = scene.len or math.max(length + 0.6, 2) }
end

-- The clip showing in one segment: name, time in it, seconds since it began
local function showing(st, seg, t)
	local info, since = Data.clip(seg.clip), t - seg.at
	if seg.linear then
		if since < seg.dur then
			local rate = if seg.clip == "Walk" then 7 / 14.5 else 1
			return seg.clip, since * rate, since
		end
		return Data.restFor(nil, st.rest), t, since - seg.dur
	end
	if info.loop then return seg.clip, since % info.length, since end
	if since < info.length then return seg.clip, since, since end
	if info.marks.Down then return seg.clip, info.length, since end
	return Data.restFor(seg.s1, st.rest), t, since - info.length, seg.clip, info.length
end

local FADE = 0.09
-- -> root position (y = 0), facing, seat from, seat to, how far between, clips { {name, time, weight} }
function Sim.at(st, t)
	local seg, before = st.segs[1], nil
	for k = 2, #st.segs do
		if st.segs[k].at <= t then before, seg = seg, st.segs[k] else break end
	end
	local x = (t - seg.at - (seg.wait or 0)) / seg.dur
	local u = if seg.linear then math.clamp(x, 0, 1) elseif seg.out then 1 - (1 - math.clamp(x, 0, 1)) ^ 2 else smooth(x)
	local pos = seg.p0:Lerp(seg.p1, u)
	local face = seg.f0 + (seg.f1 - seg.f0) * smooth(if seg.linear then (t - seg.at) / 0.25 elseif seg.wait then (t - seg.at) / 0.3 else x)
	local name, time, since, was, wasTime = showing(st, seg, t)
	local info = Data.clip(name)
	if info.loop then time %= info.length end
	local clips = { { name, time, 1 } }
	local fade = if was then 0.2 else FADE
	if since < fade then
		if not was and before then was, wasTime = showing(st, before, t) end
		if was and was ~= name then
			local w = smooth(since / fade)
			local wi = Data.clip(was)
			if wi.loop then wasTime %= wi.length end
			clips = { { name, time, w }, { was, wasTime, 1 - w } }
		end
	end
	return pos, face, seg.s0, seg.s1, u, clips, seg
end

---------------------------------------------------------------- building scenes
-- When this person is done with what they have so far
function Sim.freeAt(person)
	local t = 0
	for _, s in person.steps do
		local info = Data.clip(s.clip)
		if info then
			local long = if s.to then (s.long or 1) elseif info.loop then (s.dur or math.max(info.length, 2)) else info.length
			t = math.max(t, s.at + long)
		end
	end
	return t
end
local function last(person)
	local best
	for _, s in person.steps do if not best or s.at >= best.at then best = s end end
	return best
end
function Sim.sort(person) table.sort(person.steps, function(a, b) return a.at < b.at end) end
-- Back on their feet if they're on the floor. Returns when they're ready.
function Sim.rise(person, at)
	local l = last(person)
	if l and Data.endsDown(l.clip) then
		local up = Data.getUp(l.clip)
		at = math.max(at or 0, l.at + Data.clip(l.clip).length + 0.3)
		table.insert(person.steps, { at = at, clip = up })
		return at + Data.clip(up).length
	end
	return at
end
-- Person i does a move; with a partner clip, person j gets it. Returns the time it's over.
function Sim.move(scene, i, clip, at, j)
	local a, b = scene.people[i], j and scene.people[j]
	local pair = Data.pairs[clip]
	at = at or math.max(Sim.freeAt(a), if b and pair then Sim.freeAt(b) else 0)
	at = Sim.rise(a, at)
	local floor = clip:find("^Pin")
	if pair and b then
		if not floor then at = math.max(at, Sim.rise(b, at)) end
		at = math.round(at * 100) / 100
		table.insert(a.steps, { at = at, clip = clip, target = j })
		table.insert(b.steps, { at = at + Data.startOf(clip), clip = pair.other, by = i, cause = clip })
		Sim.sort(a) Sim.sort(b)
		return math.max(Sim.freeAt(a), Sim.freeAt(b))
	end
	table.insert(a.steps, { at = math.round(at * 100) / 100, clip = clip })
	Sim.sort(a)
	return Sim.freeAt(a)
end
return Sim
