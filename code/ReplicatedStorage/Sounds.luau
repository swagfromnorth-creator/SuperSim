--!strict
-- Every sound the game plays, in one list: which recordings, how loud, how far
-- they carry. Made by Pro Sound Effects and licensed for use on Roblox (all but
-- Heartbeat, a free one from the Toolbox, the user's call). Picked
-- by the user on 2026-12-22 (notes\sound-picks-2026-12-22.md).
--   Sounds.play("KickHit", part or position)   one recording, never the same twice in a row
--   Sounds.strikeKind("FrontKick")             what a strike sounds like when it lands
--   Sounds.wind(part)                          flying: returns update(dt, speed), stop()
-- Client only (and the Scene Viewer). To change a sound, change it here.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Sounds = {}

-- takes = { { id, volume, seconds to skip at the start } }. The recordings are
-- very uneven, so the volumes level them: all of a kind come out about the same.
-- pitch: how far it wanders each time. near / far: studs.
-- under: another kind that always plays underneath.
type Take = { number }
type Kind = { takes: { Take }, pitch: number, near: number?, far: number?, group: string, under: string? }
local KINDS: { [string]: Kind } = {
	-- fighting
	Swing = { group = "Fighting", pitch = 0.16, takes = { { 9120728815, 0.35 }, { 9120728883, 0.35 }, { 9120729007, 0.35 } } },
	Smack = { group = "Fighting", pitch = 0.14, takes = { { 9117969584, 0.8 }, { 9117969687, 0.8 }, { 9117969717, 0.8 }, { 9117969878, 0.8 }, { 9117969892, 0.8 }, { 9117970193, 0.8 } } },
	Thud = { group = "Fighting", pitch = 0.12, takes = { { 9113474578, 1.6 }, { 9113475004, 1.6 }, { 9113473249, 1.6 } } },
	KickHit = { group = "Fighting", pitch = 0.12, takes = { { 9113531280, 1.65, 0.38 } } },
	GutHit = { group = "Fighting", pitch = 0.12, takes = { { 9113564874, 1.1 }, { 9117969420, 1.5 } } },
	HeavyHit = { group = "Fighting", pitch = 0.1, takes = { { 9117971636, 3, 0.15 }, { 9118167124, 2.65, 0.3 } } },
	BlockHit = { group = "Fighting", pitch = 0.12, takes = { { 9113533010, 4.5 } } },
	Grab = { group = "Fighting", pitch = 0.08, takes = { { 9113822732, 1.4 }, { 9113823112, 2.1, 0.12 }, { 9113823418, 2.6, 0.25 } } },
	BodyFall = { group = "Fighting", pitch = 0.14, takes = { { 9113524237, 1.7 } } },
	WallHit = { group = "Fighting", pitch = 0.1, takes = { { 9117971636, 3, 0.15 } } }, -- the one with brick at the end
	BoneCrack = { group = "Fighting", pitch = 0.08, takes = { { 9113542363, 1.75 } } },
	Crush = { group = "Fighting", pitch = 0.08, near = 14, far = 160, takes = { { 9116477734, 1 } } },
	Heartbeat = { group = "Fighting", pitch = 0.02, takes = { { 9116795681, 0.35 } } }, -- both beats, 0.31 s apart ("Heart Beat" by puszak, Toolbox)
	-- voices
	MaleHurt = { group = "Voices", pitch = 0.03, takes = { { 9125651609, 2.1 }, { 9120415730, 2.8 }, { 9120415958, 3.7 }, { 9120415788, 3.7 }, { 9125652443, 0.36 } } },
	FemaleHurt = { group = "Voices", pitch = 0.03, takes = { { 9114399465, 1.55 }, { 9114398795, 1.65 }, { 9114399475, 2.3 }, { 9114399009, 1.7 } } },
	Gasp = { group = "Voices", pitch = 0.06, takes = { { 9114013354, 4.2, 0.75 }, { 9114013353, 2.6, 1.1 } } },
	-- flying
	TakeOff = { group = "Flying", pitch = 0.05, near = 20, far = 200, takes = { { 9117235033, 2.3, 0.6 } } },
	FlyWind = { group = "Flying", pitch = 0.05, near = 30, far = 200, takes = { { 9120698168, 0.4, 0.4 } } },
	Boost = { group = "Flying", pitch = 0.05, near = 30, far = 250, takes = { { 9119382815, 0.7, 0.25 } } },
	FlyTurn = { group = "Flying", pitch = 0.1, near = 30, far = 150, takes = { { 9114373678, 3.6 } } },
	LandSoft = { group = "Flying", pitch = 0.08, takes = { { 9114523358, 3 }, { 9114523161, 2.1 } } },
	LandHard = { group = "Flying", pitch = 0.06, near = 20, far = 200, takes = { { 9114036511, 0.57, 0.1 } } },
	-- breaking things
	BrickSmash = { group = "Breaking", pitch = 0.08, near = 20, far = 220, under = "BrickFall", takes = { { 9118612665, 1.2, 0.1 }, { 9118614718, 1, 0.17 } } },
	BrickFall = { group = "Breaking", pitch = 0.08, near = 18, far = 180, takes = { { 9114221862, 1.7, 0.1 } } }, -- stones coming down, under BrickSmash
	Debris = { group = "Breaking", pitch = 0.1, near = 14, far = 140, takes = { { 9118587493, 1.2 }, { 9117372863, 1 } } },
	WallCrack = { group = "Breaking", pitch = 0.08, near = 16, far = 180, takes = { { 9113225476, 0.52 }, { 9113225187, 0.53 } } },
	GlassBreak = { group = "Breaking", pitch = 0.08, near = 18, far = 200, takes = { { 9114592102, 2.1, 0.65 }, { 9114592103, 2, 0.55 } } },
	WoodBreak = { group = "Breaking", pitch = 0.08, near = 18, far = 200, takes = { { 9120828793, 0.8, 0.15 }, { 9120805690, 3.4 } } },
	MetalCrash = { group = "Breaking", pitch = 0.06, near = 20, far = 220, takes = { { 9116546326, 1.1, 0.2 }, { 9116546593, 1.2, 0.15 } } },
	-- around town
	Step = { group = "Around town", pitch = 0.1, near = 6, far = 45, takes = { { 9114523612, 0.65 }, { 9114523351, 1.4 } } },
	DoorOpen = { group = "Around town", pitch = 0.04, far = 60, takes = { { 9120839581, 2.8, 0.45 } } },
	DoorShut = { group = "Around town", pitch = 0.04, far = 60, takes = { { 9120839870, 1.45, 0.9 } } },
	StoreBell = { group = "Around town", pitch = 0.02, far = 60, takes = { { 9119643158, 1.6 } } },
	Till = { group = "Around town", pitch = 0.02, far = 50, takes = { { 9113728049, 1.1 } } },
}
Sounds.kinds = KINDS
Sounds.groups = { "Fighting", "Voices", "Flying", "Breaking", "Around town" }

-- Everything goes through one group, so it can all be muffled (Concussion).
local world: SoundGroup? = nil
if RunService:IsRunning() and RunService:IsClient() then
	local group = Instance.new("SoundGroup")
	group.Name = "World"
	group.Volume = 1
	group.Parent = game:GetService("SoundService")
	world = group
end

local templates: { [string]: { Sound } } = {}
for kind, info in KINDS do
	templates[kind] = {}
	for _, take in info.takes do
		local sound = Instance.new("Sound")
		sound.Name = kind
		sound.SoundId = "rbxassetid://" .. take[1]
		sound.Volume = take[2]
		sound.SoundGroup = world
		sound.RollOffMinDistance = info.near or 8
		sound.RollOffMaxDistance = info.far or 90
		table.insert(templates[kind], sound)
	end
end
if RunService:IsRunning() then
	task.spawn(function()
		for _, list in templates do
			ContentProvider:PreloadAsync(list)
		end
	end)
end

local lastPlayed: { [string]: number } = {}
export type Options = { pitch: number?, volume: number?, take: number?, delay: number? }

-- where: a part (the sound follows it), a position (it stays there), or any
-- other instance (heard the same everywhere).
-- pitch, volume: multipliers. Lower and louder sounds heavier.
function Sounds.play(kind: string, where: Instance | Vector3, options: Options?): Sound
	local how: Options = options or {}
	local list = templates[kind]
	assert(list, `no sound called {kind}`)
	local index = how.take
	if not index then
		-- Never the same recording twice in a row.
		local last = lastPlayed[kind]
		local pick = math.random(if last and #list > 1 then #list - 1 else #list)
		if last and #list > 1 and pick >= last then
			pick += 1
		end
		lastPlayed[kind] = pick
		index = pick
	end
	local sound = list[index :: number]:Clone()
	sound.Volume *= (how.volume or 1) * (0.88 + math.random() * 0.24)
	sound.PlaybackSpeed = (how.pitch or 1) * (1 + (math.random() * 2 - 1) * KINDS[kind].pitch)
	local spot: Attachment? = nil
	if typeof(where) == "Vector3" then
		local made = Instance.new("Attachment")
		made.Name = "SoundSpot"
		made.WorldPosition = where
		made.Parent = workspace.Terrain
		sound.Parent = made
		spot = made
	else
		sound.Parent = where
	end
	local function done()
		sound:Destroy()
		if spot then
			spot:Destroy()
		end
	end
	local function go()
		if sound.Parent then
			sound.TimePosition = KINDS[kind].takes[index :: number][3] or 0
			sound:Play()
		end
	end
	local under = KINDS[kind].under
	if under then
		Sounds.play(under, where, { volume = how.volume, pitch = how.pitch, delay = (how.delay or 0) + 0.06 })
	end
	sound.Ended:Once(done)
	task.delay(9 + (how.delay or 0), done)
	if how.delay then
		task.delay(how.delay, go)
	else
		go()
	end
	return sound
end

-- What a strike sounds like when it lands.
local HEAVY = { "Overhand", "Over$", "Upper", "Haymaker", "Headbutt", "Hammer", "Launch", "FlowC$" }
local GUT = { "BodyShot", "Knee", "Gut", "Rib" }
local KICK = { "Kick", "Sweep" }
local function any(name: string, list: { string }): boolean
	for _, pattern in list do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end
function Sounds.strikeKind(name: string?): string
	if not name then
		return "Smack"
	end
	name = string.gsub(name, "Move$", "")
	return if any(name :: string, KICK) then "KickHit" elseif any(name :: string, GUT) then "GutHit" elseif any(name :: string, HEAVY) then "HeavyHit" else "Smack"
end

function Sounds.breakKind(material: Enum.Material, glass: boolean): string
	local name = material.Name
	return if glass then "GlassBreak"
		elseif string.find(name, "Wood") then "WoodBreak"
		elseif string.find(name, "Metal") or name == "DiamondPlate" or name == "Foil" then "MetalCrash"
		else "BrickSmash"
end

-- Wind past your ears. The recording is one rush of air, not a loop, so rushes
-- overlap; louder and higher the faster you go, always fading in and out.
local RUSH, NEXT = 3.2, 1.1
function Sounds.wind(part: BasePart): ((number, number) -> (), () -> ())
	local rushes: { { sound: Sound, age: number, pitch: number } } = {}
	local level, wait = 0, 0
	local take = KINDS.FlyWind.takes[1]
	local function update(dt: number, speed: number)
		local goal = math.clamp((speed - 18) / 90, 0, 1)
		level += (goal - level) * (1 - math.exp(-dt * (if goal > level then 1.4 else 3)))
		wait -= dt
		if wait <= 0 and level > 0.03 then
			wait = NEXT
			local sound = templates.FlyWind[1]:Clone()
			sound.Volume = 0
			sound.Parent = part
			sound.TimePosition = take[3]
			sound:Play()
			table.insert(rushes, { sound = sound, age = 0, pitch = 0.93 + math.random() * 0.14 })
		end
		for i = #rushes, 1, -1 do
			local rush = rushes[i]
			rush.age += dt
			if rush.age >= RUSH then
				rush.sound:Destroy()
				table.remove(rushes, i)
			else
				rush.sound.Volume = take[2] * (0.25 + 1.25 * level) * math.min(level * 6, 1) * math.clamp(rush.age / 0.6, 0, 1) * math.clamp((RUSH - rush.age) / 0.9, 0, 1)
				rush.sound.PlaybackSpeed = rush.pitch * (0.85 + 0.35 * level)
			end
		end
	end
	return update, function()
		for _, rush in rushes do
			game:GetService("TweenService"):Create(rush.sound, TweenInfo.new(0.35), { Volume = 0 }):Play()
			task.delay(0.4, rush.sound.Destroy, rush.sound)
		end
		table.clear(rushes)
	end
end

return Sounds
