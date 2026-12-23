-- What the viewer knows about the game's clips: groups, who goes with who,
-- props, and which stand-in furniture a clip needs.
local Data = {}
local animations = game:GetService("ServerStorage"):WaitForChild("Animations")

Data.WALK, Data.IDLE = "rbxassetid://180426354", "rbxassetid://180435571" -- same as the city uses

---------------------------------------------------------------- clip facts
local cache = {}
function Data.forget(name) cache[name] = nil end
function Data.clip(name)
	local known = cache[name]
	if known then return known end
	local info
	if name == "Idle" or name == "Walk" then
		info = { name = name, length = 1, loop = true, marks = {}, whole = true }
	else
		local seq = animations:FindFirstChild(name)
		if not seq or not seq:IsA("KeyframeSequence") then return nil end
		info = { name = name, length = 0.05, loop = seq.Loop, marks = {}, whole = false }
		for _, k in seq:GetKeyframes() do
			info.length = math.max(info.length, k.Time)
			for _, m in k:GetMarkers() do info.marks[m.Name] = math.min(info.marks[m.Name] or math.huge, k.Time) end
			for _, p in k:GetDescendants() do
				if p:IsA("Pose") and p.Name == "Torso" and p.Weight > 0 then info.whole = true end
			end
		end
	end
	cache[name] = info
	return info
end

local TALK = {}
for _, n in { "Talk", "Listen", "Whisper", "Shh", "Laugh", "Nod", "Wave", "Point", "Dismiss", "Flattered", "Offended", "Startled", "Wary", "Cower", "Watch", "Film", "Phone", "Window" } do TALK[n] = true end
local LIFE = {}
for _, n in { "Run", "StepUp", "Sleep", "DoorPush", "DoorShove", "FridgeSnack", "PickUp", "PutAway", "InjuredIdle", "InjuredWalk", "HurtArmIdle", "HurtArmWalk", "DizzyIdle", "DizzyWalk", "HurtSitWall", "HurtCrawl", "HelpUp", "HelpedUp", "SickIdle", "Lift", "LiftGrip", "LiftHold", "LiftFail" } do LIFE[n] = true end
Data.groups = { "All", "New fight", "Old fight", "Knockouts", "Heavy", "Reactions", "Grabs + floor", "Daily life", "Talking", "Flying" }
function Data.group(n)
	if n:find("^Pair") then return "New fight" end
	if n:find("^Flow") then return "New fight" end
	if n:find("^Knock%u") or n:find("^Knocked%u") then return "Knockouts" end
	if n == "CatchBreath" then return "New fight" end
	if n:find("^Heavy") then return "Heavy" end
	if n:find("^Fly") then return "Flying" end
	if n:find("^L%u") or LIFE[n] then return "Daily life" end
	if TALK[n] then return "Talking" end
	if n:find("^Grab") or n:find("^Pin") or n:find("^Tackle") or n:find("^Dive") or n:find("^BodySlam") or n == "Held" or n == "Carry" then return "Grabs + floor" end
	if n:find("^Hit") or n:find("^GetUp") or n == "Knockdown" or n == "Dazed" then return "Reactions" end
	return "Old fight"
end
function Data.nice(n)
	local s = n:gsub("^L(%u)", "%1"):gsub("(%l)(%u)", "%1 %2")
	return s
end
function Data.names()
	local list = {}
	for _, s in animations:GetChildren() do if s:IsA("KeyframeSequence") then table.insert(list, s.Name) end end
	table.sort(list, function(a, b) return Data.nice(a):lower() < Data.nice(b):lower() end)
	return list
end

---------------------------------------------------------------- pairs
-- [clip] = { other, gap between them, start = when the other's clip starts
--            ("Hit" or another marker, or 0 = together), push, behind }
local P = {}
Data.pairs = P
for _, n in { "Jab", "Hook", "Gut", "Rib", "Upper", "Over", "Backfist", "Hammer", "Launch", "A", "B", "C" } do
	P["Flow" .. n] = { other = "FlowHit" .. n, gap = 3.1, start = "Hit", push = 1.2 }
end
P.FlowJab.push, P.FlowHammer.push, P.FlowLaunch.push, P.FlowC.push, P.FlowHook.push = 0.6, 0.5, 4, 6, 1.5
P.FlowSwing = { other = "FlowHitB", gap = 3.1, start = "Hit", push = 1.2 }
P.FlowCatch = { other = "FlowCaught", gap = 2.2, start = 0, push = 0 }
P.FlowElbow = { other = "FlowElbowed", gap = 2.2, start = 0, push = 0 }
P.Grab = { other = "Held", gap = 2.2, start = "Catch", push = 0 }
P.GrabHold = { other = "Held", gap = 2.2, start = 0, push = 0 }
P.BodySlam = { other = "BodySlammed", gap = 2.2, start = 0, push = 0 }
P.Tackle = { other = "Tackled", gap = 2.2, start = 0, push = 0 }
P.Pin = { other = "Pinned", gap = 2.2, start = 0, push = 0 }
P.PinHold = { other = "Pinned", gap = 2.2, start = 0, push = 0 }
P.PinPunchRight = { other = "PinnedHitRight", gap = 2.2, start = "Hit", push = 0 }
P.PinPunchLeft = { other = "PinnedHitLeft", gap = 2.2, start = "Hit", push = 0 }
P.PinnedPunchRight = { other = "PinRockedRight", gap = 2.2, start = "Hit", push = 0 }
P.PinnedPunchLeft = { other = "PinRockedLeft", gap = 2.2, start = "Hit", push = 0 }
P.PinFinish = { other = "PinnedFinish", gap = 2.2, start = 0, push = 0 }
P.PinnedEscape = { other = "PinThrown", gap = 2.2, start = 0, push = 0 }
-- ServerStorage.FlowMoves5
P.PairTurn = { other = "PairTurned", gap = 2.2, start = 0, push = 0 }
P.FlowSlapL = { other = "FlowSlapped", gap = 3.1, start = "Hit", push = 0 }
P.FlowSlapR = { other = "FlowSlapped", gap = 3.1, start = "Hit", push = 0 }
-- ServerStorage.FlowMoves3
for k, gap in { A = 2.8, B = 3.1, C = 2.2, D = 2.8, E = 2.4, F = 3.1 } do P["Knock" .. k] = { other = "Knocked" .. k, gap = gap, start = 0, push = 0 } end
-- ServerStorage.FlowMoves4
for k, gap in { A = 2.6, B = 3.1, C = 2.6 } do P["KnockWall" .. k] = { other = "KnockedWall" .. k, gap = gap, start = 0, push = 0 } end
for _, k in { "Gut", "Knee", "Hook", "Butt", "Elbow", "Hip", "Throw", "Hurl", "Drag", "Broken" } do P["Grab" .. k] = { other = "Grab" .. k .. "Taken", gap = 2.2, start = 0, push = 0 } end
P.GrabSuplex = { other = "GrabSuplexTaken", gap = 1.6, start = 0, push = 0 }
P.HeavyToss = { other = "HeavyTossed", gap = 2.6, start = 0, push = 0 }
P.HeavySlam = { other = "FlowHitHammer", gap = 3.3, start = "Hit", push = 0.5 }
P.HeavySwipe = { other = "FlowHitBackfist", gap = 3.3, start = "Hit", push = 2 }
P.HeavyCombo = { other = "FlowHitB", gap = 3.6, start = "Hit", push = 0.6 }
P.HeavyRam = { other = "FlowHitLaunch", gap = 3.1, start = "Hit", push = 5 }
P.FlowBarge = { other = "ReelLeft", gap = 2.6, start = "Hit", push = 2.2 }
P.HelpUp = { other = "HelpedUp", gap = 3, start = 0, push = 0, calm = true }
for clip, v in {
	Jab = { "HitFront", 3.1 }, Cross = { "HitFrontReel", 3.1 }, HookLeft = { "HitFrontJaw", 2.9 }, HookRight = { "StreetHitHookR", 3.1 },
	Uppercut = { "StreetHitCross", 2.7 }, BodyShot = { "StreetHitGut", 2.9 }, Overhand = { "StreetHitHookR", 3.1 }, Haymaker = { "Knockdown", 3.1 },
	StreetJab = { "StreetHitJab", 3.1 }, StreetCross = { "StreetHitCross", 3.1 }, StreetHook = { "StreetHitHook", 3.1 },
	RightPunch = { "HitFront", 3.1 }, LeftPunch = { "HitFront", 3.1 }, Elbow = { "StreetHitCross", 2.2 }, Headbutt = { "HitFrontReel", 2.2 },
	Knee = { "StreetHitGut", 2.2 }, FrontKick = { "StreetHitGut", 3.1 }, PushKick = { "StreetHitHook", 3.1 }, Kick = { "Knockdown", 3.4 },
	LowKick = { "HitFront", 3.1 }, Sweep = { "Knockdown", 3.1 },
} do P[clip] = { other = v[1], gap = v[2], start = "Hit", push = v[1] == "Knockdown" and 2 or 0.8 } end
for a, b in { Talk = "Listen", Whisper = "Listen", LTalk = "LListen", LHandOver = "LPay" } do
	P[a] = { other = b, gap = a == "Whisper" and 2.6 or 4, start = 0, push = 0, calm = true }
end
-- the other way round: click a reaction, see the hit that causes it
Data.causedBy = { TackledBack = "Tackle", HitBack = "RightPunch", HitBackLurch = "RightPunch", HitBackStumble = "RightPunch", BlockHit = "RightPunch" }
for _, n in Data.names() do
	local p = P[n]
	if p and not p.calm and not P[p.other] and not Data.causedBy[p.other] then Data.causedBy[p.other] = n end
end
Data.causedBy.Held, Data.causedBy.Pinned = "GrabHold", "PinHold"
Data.causedBy.HitFront, Data.causedBy.Knockdown = "Jab", "Haymaker"
Data.fromBehind = { GrabSuplexTaken = true, TackledBack = true, HitBack = true, HitBackLurch = true, HitBackStumble = true }

function Data.startOf(clip)
	local p, info = P[clip], Data.clip(clip)
	if not p or not info then return 0 end
	return if type(p.start) == "string" then info.marks[p.start] or 0 else p.start
end
local FRONT = { PairTurned = true, FlowHitHammer = true, KnockedA = true, KnockedD = true, KnockedF = true, GrabElbowTaken = true, GrabSuplexTaken = true, HeavyFall = true }
function Data.getUp(clip) return if FRONT[clip] then "GetUpFront" else "GetUp" end
function Data.endsDown(clip)
	local info = Data.clip(clip)
	return info ~= nil and info.marks.Down ~= nil
end
-- What they do before / after, when nothing else is set
function Data.isFight(clip)
	local g = Data.group(clip)
	return g == "New fight" or g == "Knockouts" or g == "Heavy" or g == "Old fight" or (g == "Reactions") or g == "Grabs + floor"
end

---------------------------------------------------------------- props
Data.props = {
	LText = { "Phone" }, LCall = { "Phone" }, Phone = { "Phone" }, Film = { "Phone" },
	LReadChair = { "Newspaper" }, LReadStool = { "Newspaper" }, LSip = { "CoffeeCup" }, LDrink = { "WaterBottle" },
	LDrinkChair = { "CoffeeCup" }, LDrinkStool = { "CoffeeCup" }, LPour = { "CoffeePot" }, LWrite = { "Notepad", "Pencil" },
	LCarryFront = { "PlateFood" }, LCarryTray = { "Tray" }, LCarryCup = { "Mug" }, LCarryLow = { "ShopBag" }, LCarryBox = { "StockBox" }, LCarryPole = { "Broom" },
	LChop = { "Knife" }, LGrill = { "Spatula" }, LWipe = { "Rag" }, LCount = { "Cash" }, LSweep = { "Broom" },
	LCoach = { "Clipboard" }, LCurl = { "Dumbbell", "Dumbbell:Left Arm" }, LTowel = { "Towel" },
	LJumpRope = { "JumpRope" }, LDeadlift = { "Barbell" }, LHandOver = { "ShopBag" },
}
-- held all the time: how the arms carry it when walking or standing
Data.carry = { PlateFood = "LCarryFront", PlateEmpty = "LCarryFront", Tray = "LCarryTray", Mug = "LCarryCup", CoffeeCup = "LCarryCup", ShopBag = "LCarryLow", WorkBag = "LCarryLow", Bucket = "LCarryLow", StockBox = "LCarryBox", Broom = "LCarryPole", Mop = "LCarryPole" }

---------------------------------------------------------------- furniture
local COUNTER = {}
for _, n in { "LGrill", "LWipe", "LTill", "LChop", "LWash", "LPour", "LBag", "LScan", "LLeanCounter", "LBell", "LPay" } do COUNTER[n] = true end
local GROUND = { FlyTakeoff = true, FlyWindup = true, FlyLandHard = true, FlyLandSoft = true }
-- raised off the floor: "Chair", "Stool", "Bed", "Air"
function Data.seat(clip)
	if clip == "Sleep" then return "Bed" end
	if clip:find("^Fly") and not GROUND[clip] then return "Air" end
	if clip:find("^L%u") then return clip:match("(Chair)") or clip:match("(Stool)") end
	return nil
end
function Data.furniture(clip)
	local list = {}
	local seat = Data.seat(clip)
	if seat and seat ~= "Air" then table.insert(list, seat) end
	if clip:find("^LEat") or clip:find("^LDrinkC") or clip:find("^LDrinkS") then table.insert(list, seat == "Stool" and "Bar" or "Table") end
	if COUNTER[clip] then table.insert(list, "Counter") end
	if clip == "LLeanWall" or clip == "HurtSitWall" then table.insert(list, "Wall") end
	if clip == "LBagWork" then table.insert(list, "PunchBag") end
	return list
end
function Data.restFor(seat, rest)
	if seat == "Chair" or seat == "Stool" then return "LSit" .. seat end
	if seat == "Bed" then return "Sleep" end
	if seat == "Air" then return "FlyHover" end
	return rest or "Idle"
end
return Data
