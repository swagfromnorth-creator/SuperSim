-- What a scene sounds like, with the game's own recordings and levels
-- (ReplicatedStorage.Sounds). Sounds go in the viewer's window: that's the only
-- place Studio plays them when the game isn't running, so nothing gets quieter
-- with distance here.
local Data = require(script.Parent.Data)
local Sounds = require(game:GetService("ReplicatedStorage").Sounds:Clone())
local Noise = { Sounds = Sounds }

local STRIKE_KINDS = { "New fight", "Old fight" }
local SILENT = { Stomp = true, Block = true, FightStance = true, Dazed = true, FlowDash = true, FlowElbow = true, FlowCatch = true }
local FLOOR = { BodySlam = true, Tackle = true, PinFinish = true } -- the one on top: the sound is the other's
local FLY = {
	FlyTakeoff = { { "Launch", "TakeOff" } }, FlyLandSoft = { { "Touch", "LandSoft" } }, FlyLandHard = { { "Impact", "LandHard" }, { "Impact", "Crush", 0.8 } },
	FlyBump = { { "Hit", "WallCrack" }, { "Hit", "WallHit", 0.7 } }, FlyBurst = { { "Hit", "BrickSmash" }, { "Hit", "Debris", 1, 0.35 } }, FlyGrab = { { "Catch", "Grab" } },
}
local HITS = { PinnedHitRight = true, PinnedHitLeft = true, PinRockedRight = true, PinRockedLeft = true, Tackled = true, TackledBack = true }

-- { { at = seconds into the clip, kind, volume, every = repeats } }
local function cues(seg, step)
	local clip = seg.clip:gsub("Move$", "")
	local info = Data.clip(seg.clip)
	local list = {}
	local function add(at, kind, volume, every) table.insert(list, { at = at, kind = kind, volume = volume or 1, every = every }) end
	if not info then return list end
	local cause = step and step.cause or Data.causedBy[clip]
	local marks = info.marks
	if clip == "Walk" then add(0.5, "Step", 0.85, 0.5 * 14.5 / 7)
	elseif clip == "Run" then add(info.length * 0.25, "Step", 1.35, info.length / 2)
	elseif FLY[clip] then
		for _, c in FLY[clip] do add((marks[c[1]] or 0) + (c[4] or 0), c[2], c[3]) end
	elseif clip == "FlyCruise" then add(0, "FlyWind", 1.5, 2)
	elseif clip == "FlyBoost" then add(0, "Boost", 1) add(0, "FlyWind", 3.5, 1.5)
	elseif clip == "BlockHit" then add(0, "BlockHit")
	elseif clip == "Startled" or clip == "Wary" then add(0.05, "Gasp")
	elseif clip == "Held" then if cause == "Grab" then add(0, "Grab") end
	elseif clip == "FlowCaught" then add(0.1, "Grab")
	elseif clip == "FlowElbowed" then add(0.17, "HeavyHit") add(0.17, "BoneCrack") add(0.22, "Hurt")
	elseif clip == "HitWall" then add(0, "Smack") add(0.1, "WallHit") add(0.05, "Hurt")
	elseif HITS[clip] then add(0, "Smack") add(0.05, "Hurt", 0.8)
	elseif clip == "DoorPush" or clip == "LDoor" then add(marks.Push or marks.push or 0.4, "DoorOpen")
	elseif clip == "DoorShove" then add(0.1, "DoorOpen")
	elseif clip == "LTill" then add(1, "Till", 1, if info.loop then info.length else nil)
	elseif clip == "LBagWork" then for _, at in { 0.13, 0.47, 0.87 } do add(at, "Smack", 0.8, if info.loop then info.length else nil) end
	elseif (step and step.by and cause and cause ~= "PinnedEscape" and not FLOOR[cause] and cause:find("^Pin") == nil and cause:find("^Grab") == nil and cause ~= "HelpUp") or (Data.causedBy[clip] and marks.Hit == nil and clip:find("Hit")) then
		add(0, Sounds.strikeKind(cause)) add(0.05, "Hurt")
		if cause == "Haymaker" or cause == "Headbutt" then add(0.03, "BoneCrack", 0.8) end
	elseif marks.Hit and not SILENT[clip] and (table.find(STRIKE_KINDS, Data.group(clip)) or clip:find("Punch")) then
		add(0, "Swing")
	elseif clip == "Dive" or clip == "Tackle" or clip == "PinnedEscape" then add(0, "Swing") end
	if not FLOOR[clip] then
		if marks.Land then add(marks.Land, "BodyFall") end
		if marks.Slam then
			add(marks.Slam, "BodyFall")
			if clip == "BodySlammed" then add(marks.Slam, "Crush") end
			if clip == "PinnedFinish" then add(marks.Slam, "BoneCrack") end
		end
	end
	return list
end

-- Calls play(person number, kind, volume, clip) for everything heard after a, up to b.
function Noise.between(plan, scene, a, b, play)
	for i, st in plan.people do
		for _, seg in st.segs do
			if seg.at > b or seg.upTo < a then continue end
			seg.cues = seg.cues or cues(seg, seg.k > 0 and scene.people[i].steps[seg.k] or nil)
			local stop = math.min(seg.upTo, seg.linear and seg.at + seg.dur or math.huge)
			for _, cue in seg.cues do
				local at = seg.at + cue.at
				if cue.every and at <= a then at += (math.floor((a - at) / cue.every) + 1) * cue.every end
				if at > a and at <= b and at < stop then play(i, cue.kind, cue.volume, seg.clip) end
			end
		end
	end
end

function Noise.play(host, kind, volume, model, take)
	if kind == "Hurt" then
		if math.random() > 0.65 then return end
		kind = if model and model:GetAttribute("Gender") == "Female" then "FemaleHurt" else "MaleHurt"
	end
	-- (the viewer's window isn't a place: 0.6 is about how loud it is from the game's camera)
	return Sounds.play(kind, host, { volume = (volume or 1) * 0.6, take = take })
end
return Noise
