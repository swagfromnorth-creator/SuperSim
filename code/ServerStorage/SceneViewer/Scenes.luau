-- Ready-made scenes. Each returns a fresh scene (see Sim for the format).
local Data = require(script.Parent.Data)
local Sim = require(script.Parent.Sim)
local Scenes = {}

local function person(look, x, z, face, rest, steps, props)
	return { look = look, x = x, z = z, face = face, rest = rest or "Idle", steps = steps or {}, props = props or {} }
end
Scenes.person = person
-- { who, clip, who gets it, start (or nil = when both are free), or quicker = seconds sooner }
local function play(scene, list)
	for _, m in list do
		local at = m.at
		if not at then
			at = Sim.freeAt(scene.people[m[1]])
			if m[3] then at = math.max(at, Sim.freeAt(scene.people[m[3]])) end
			at = math.max(at - (m.early or 0) + (m.wait or 0), 0)
		end
		Sim.move(scene, m[1], m[2], at, m[3])
	end
	return scene
end

Scenes.list = {
	{ "Fight: one on one", function()
		return play({ people = { person("npc:14", 0, 4, 0, "FightStance"), person("npc:52", 0, -4, 180, "FightStance") } }, {
			{ 1, "FlowJab", 2, at = 0.8 }, { 1, "FlowHook", 2, early = 0.2 }, { 2, "FlowGut", 1, wait = 0.2 }, { 2, "FlowUpper", 1, early = 0.35 },
			{ 1, "FlowRib", 2, wait = 0.3 }, { 1, "FlowOver", 2, early = 0.3 }, { 2, "FlowBackfist", 1, wait = 0.3 }, { 1, "FlowGut", 2, wait = 0.3 }, { 1, "FlowHammer", 2, early = 0.4 },
			{ 1, "FlowLaunch", 2, wait = 0.6 },
		})
	end },
	{ "Fight: two against one", function()
		return play({ people = { person("npc:7", 0, 0, 0, "FightStance"), person("npc:33", 0, -7, 180, "FightStance"), person("npc:81", 6, 5, 50, "FightStance") } }, {
			{ 1, "FlowA", 2, at = 0.6 }, { 1, "FlowB", 2, early = 0.25 }, { 1, "FlowBackfist", 3, wait = 0.1 }, { 1, "FlowC", 2, wait = 0.1 },
			{ 3, "FlowJab", 1, wait = 0.1 }, { 1, "FlowCatch", 3, wait = 0.3 }, { 1, "FlowElbow", 3 },
		})
	end },
	{ "Fight: double counter", function()
		return { len = 3.4, people = {
			person("npc:14", 0, 0, 90, "FightStance", { { at = 0.7, clip = "FlowCatch" }, { at = 1, clip = "PairTurn", face = 0, glide = { 0, -2.4, 0.3, 0.36 } } }),
			person("npc:52", -2.2, 0, -90, "FightStance", { { at = 0, clip = "FlowSwing" }, { at = 0.7, clip = "FlowCaught" }, { at = 1, clip = "PairTurned", face = 180, glide = { 0, -2.2, 0, 0.3 } } }),
			person("npc:81", 0, -5.5, 180, "FightStance", { { at = 0.6, clip = "FlowSwing" }, { at = 1.3, clip = "PairOops", glide = { 0, -9.5, 0.36, 0.4 } } }),
		} }
	end },
	{ "Fight: grab and slam", function()
		return play({ people = { person("npc:21", 0, 3, 0, "FightStance"), person("npc:64", 0, -3, 180, "FightStance") } }, {
			{ 1, "FlowGut", 2, at = 0.6 }, { 1, "Grab", 2, early = 0.4 }, { 1, "GrabHold", 2, early = 0.7 }, { 1, "BodySlam", 2, early = 1.2 },
		})
	end },
	{ "Fight: tackle to the floor", function()
		return play({ people = { person("npc:45", 0, 6, 0, "FightStance"), person("npc:90", 0, -3, 180, "FightStance") } }, {
			{ 1, "Tackle", 2, at = 0.8 }, { 1, "Pin", 2, early = 0.1 }, { 1, "PinPunchRight", 2, early = 1.6 }, { 1, "PinPunchLeft", 2 }, { 1, "PinPunchRight", 2 }, { 1, "PinFinish", 2 },
		})
	end },
	{ "Fight: people watching", function()
		local s = play({ people = { person("npc:14", 0, 3, 0, "FightStance"), person("npc:52", 0, -3, 180, "FightStance") } }, {
			{ 1, "FlowJab", 2, at = 1 }, { 2, "FlowHook", 1, wait = 0.3 }, { 1, "FlowUpper", 2, wait = 0.4 }, { 1, "FlowBackfist", 2, early = 0.2 }, { 2, "FlowGut", 1, wait = 0.4 }, { 1, "FlowLaunch", 2, wait = 0.5 },
		})
		table.insert(s.people, person("npc:101", 10, 2, 95, "Watch"))
		table.insert(s.people, person("npc:102", 10, -3, 75, "Film"))
		table.insert(s.people, person("npc:103", -10, 0, -90, "Wary", { { at = 1.3, clip = "Startled" }, { at = 3, clip = "Point" }, { at = 6, clip = "Cower" } }))
		table.insert(s.people, person("npc:104", -10, -5, -60, "Watch", { { at = 2, clip = "Whisper" } }))
		table.insert(s.people, person("npc:105", -13, -8, -50, "Listen"))
		return s
	end },
	{ "All 9 new punches", function()
		local s = { people = {} }
		for n, clip in { "FlowJab", "FlowHook", "FlowGut", "FlowRib", "FlowUpper", "FlowOver", "FlowBackfist", "FlowHammer", "FlowLaunch" } do
			local x = (n - 5) * 7
			table.insert(s.people, person("npc:" .. n * 3, x, 1.55, 0, "FightStance"))
			table.insert(s.people, person("npc:" .. n * 3 + 1, x, -1.55, 180, "FightStance"))
			Sim.move(s, n * 2 - 1, clip, 0.6, n * 2)
		end
		return s
	end },
	{ "Diner", function()
		return { len = 16, people = {
			person("npc:31", -6, -6, 0, "LGrill"),
			person("npc:32", 0, -6, 0, "LChop", { { at = 8, clip = "LWipe" } }),
			person("npc:33", 6, -6, 0, "LWash"),
			person("npc:34", -6, 4, 0, "LEatStool"),
			person("npc:35", -2, 4, 0, "LDrinkStool"),
			person("npc:36", 2, 4, 0, "LChatStool", { { at = 5, clip = "LSitStool" }, { at = 9, clip = "LChatStool" } }),
			person("npc:37", 9, 9, 0, "LEatChair"),
			person("npc:38", 9, 3, 180, "LChatChair", { { at = 7, clip = "LDrinkChair" } }),
			person("npc:39", 14, 10, 60, "LWrite", { { at = 6, clip = "Walk", to = { 14, -2 } }, { at = 9, clip = "Walk", to = { 14, 10 } } }),
		} }
	end },
	{ "Corner store", function()
		return { len = 14, people = {
			person("Rosa", 0, -4, 180, "LTill", { { at = 0, clip = "LScan" }, { at = 3.9, clip = "LBag" }, { at = 6.5, clip = "LTill" }, { at = 9, clip = "LHandOver" } }),
			person("npc:41", 0, 1.4, 0, "LWait", { { at = 6.6, clip = "LPay" }, { at = 10, clip = "Nod" }, { at = 11, clip = "Walk", to = { 9, 6 } } }),
			person("npc:42", 3, 6, 0, "LText"),
			person("npc:43", -9, 0, 90, "LBrowse"),
			person("npc:44", -9, 6, 90, "LStock"),
			person("npc:45", 9, -2, 30, "LSweep"),
		} }
	end },
	{ "Gym", function()
		return { len = 14, people = {
			person("Theo", 5, 3, 60, "LCoach"),
			person("npc:51", 0, 0, 0, "LBagWork"),
			person("npc:52", -7, 0, 0, "LDeadlift"),
			person("npc:53", -13, 0, 0, "LCurl"),
			person("npc:54", 7, -5, 0, "LJumpRope"),
			person("npc:55", 13, 0, 0, "LStretchLoop"),
			person("npc:56", 12, 7, 60, "LCatchBreath", { { at = 5, clip = "LTowel" }, { at = 8, clip = "LDrink" } }),
		} }
	end },
	{ "Street corner", function()
		return { len = 16, people = {
			person("npc:61", -2, 0, -90, "LListen", { { at = 0, clip = "LTalk" }, { at = 5, clip = "LListen" }, { at = 11, clip = "LLaugh" } }),
			person("npc:62", 2, 0, 90, "LListen", { { at = 5, clip = "LTalk" }, { at = 10.5, clip = "LLaugh" } }),
			person("npc:63", 0, 3, 0, "LListen", { { at = 7, clip = "Nod" }, { at = 10.8, clip = "LLaugh" } }),
			person("npc:64", -9, -4, 180, "LLeanWall"),
			person("npc:65", 9, -4, 180, "LReadChair"),
			person("npc:66", 13, 3, 60, "LCall"),
			person("npc:67", -14, 7, -90, "Idle", { { at = 1, clip = "Walk", to = { 14, 7 } } }),
			person("npc:68", 14, 10, 90, "Idle", { { at = 0, clip = "Run", to = { -16, 10 } } }),
		} }
	end },
}

-- One clip on its own (with whoever it's done to, and the hit that causes a reaction)
function Scenes.watch(clip, both)
	local lead = clip
	if both and not Data.pairs[clip] and Data.causedBy[clip] then lead = Data.causedBy[clip] end
	local pair = both and Data.pairs[lead]
	local info = Data.clip(lead)
	if pair then
		local rest = if pair.calm then "Idle" else "FightStance"
		local half = pair.gap / 2
		local other = if lead ~= clip then clip else pair.other
		local s = { people = { person("npc:14", 0, half, 0, rest), person("npc:52", 0, -half, if Data.fromBehind[other] then 0 else 180, rest) } }
		if lead:find("^Pin") then
			s.people[1].rest = if lead:find("^Pinned") then "Pinned" else "PinHold"
			s.people[2].rest = if lead:find("^Pinned") then "PinHold" else "Pinned"
		end
		local at = if info.loop then 0 else 0.35
		local start = Data.startOf(lead)
		s.people[1].steps = { { at = at, clip = lead, target = 2 } }
		s.people[2].steps = { { at = at + start, clip = other, by = 1, cause = lead } }
		local oi = Data.clip(other)
		s.len = if info.loop then info.length else at + math.max(info.length, start + oi.length) + 0.5
		return s
	end
	local rest = if info.loop then clip elseif Data.seat(clip) then nil else (Data.isFight(clip) and "FightStance" or "Idle")
	local p = person("npc:14", 0, 0, 0, rest)
	if not info.loop then
		p.steps = { { at = 0.35, clip = clip } }
		if clip:find("Up$") and Data.seat(clip) then p.rest = "LSit" .. Data.seat(clip) end
	end
	return { people = { p }, len = if info.loop then info.length else info.length + 0.85 }
end
return Scenes
