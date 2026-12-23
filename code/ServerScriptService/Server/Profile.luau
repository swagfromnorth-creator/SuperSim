--!strict
-- The hero profile: what you really did, whether or not anyone saw. (What
-- people think of you is Relationships and gossip, and stays separate.)
--
-- One hidden score, 0 to 100, and five levels, best to worst:
--   1 Lifeline   2 Guardian   3 Wildcard (start)   4 Menace   5 Too Far Gone
-- Player attributes, all saved:
--   ProfileScore     the score; never shown to the player
--   ProfileLevel     1 to 5; the screen (ProfileScreen) shows a change
--   ProfileWarnings  0 to 3: how close Menace is to locking
--   ProfileLog       JSON list of the latest deeds, newest first
--   ProfileKills     everyone you've killed
--   ProfileLevelKills  the ones since your level last changed
-- It moves slowly. Accidents happen: a killing never drops your level unless it's
-- the third since the last change, and Too Far Gone also takes LOCK_KILLS
-- killings in all, whatever else you've done.
-- Level 5 is for good and closes the hero endings: ask Profile.isLocked.
--
-- Story code calls Profile.deed(player, "rescue", "Carried Ines out") or
-- Profile.choice(player, -15, "Took Halvard's money").

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Saves = require(script.Parent.Saves)
local Shared = require(script.Parent.Civilians.Shared) :: any

local START = 50
local FROM = { 85, 65, 40, 15 } -- the score each level starts at; under 15 is the edge
local CLIMB = 3 -- extra points to climb back up, so a level doesn't flicker
local LOCKED = 5
local WARNINGS = 3 -- then the next bad day locks it
local BAD_DAY = 24 * 60 -- seconds: a new day even if you never sleep
local SAME_PERSON = 60 -- seconds the same harm to the same person counts once
local DROP_KILLS = 3 -- killings before one of them can drop your level
local LOCK_KILLS = 6 -- and before Too Far Gone
local GRUDGE = 120 -- seconds someone who came at you stays fair game
local GOOD_SHARE = 85 -- of 100: about 15% of people are good people
local GOOD_JOBS = { Doctor = true, Nurse = true }
local LOG_KEEPS = 5

-- Points. Hurting good people counts double (killing doesn't: it costs enough).
-- From Wildcard to Menace is about ten people beaten up for nothing; from there
-- to the edge about twenty-five more. Killing someone who came at you counts half.
local HARM = { hit = -0.25, knockout = -0.75, stomp = -0.75, smashed = -0.75, kill = -4 }
local HARM_SAYS = {
	hit = "Hit %s, who did nothing", knockout = "Knocked out %s", stomp = "Stomped %s on the floor",
	smashed = "Hurt %s flying through a wall", kill = "Killed %s",
}
local GOOD = { rescue = 5, mugging = 3, stopFight = 1.5, helpUp = 1 }
local GOOD_SAYS = { rescue = "Got %s out of danger", mugging = "Stopped a mugging", stopFight = "Broke up a fight", helpUp = "Helped %s up" }

local Profile = {}
Profile.HARM, Profile.GOOD = HARM, GOOD

local changed = Instance.new("BindableEvent")
Profile.changed = changed.Event -- (player, level, before)

local relationships: any = nil
type Memory = { harm: { [string]: number }, came: { [string]: number }, mine: { [string]: number }, today: { [string]: number }, day: number, warnedAt: number, warnedDay: number }
local memories: { [Player]: Memory } = {}
local function memory(player: Player): Memory
	local m = memories[player]
	if not m then
		m = { harm = {}, came = {}, mine = {}, today = {}, day = 0, warnedAt = -math.huge, warnedDay = -1 }
		memories[player] = m
	end
	return m
end

local function get(player: Player, name: string, otherwise: number): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else otherwise
end

function Profile.isLocked(player: Player): boolean
	return get(player, "ProfileLevel", 3) >= LOCKED
end

local function setLevel(player: Player, level: number)
	local before = get(player, "ProfileLevel", 3)
	if level ~= before then
		player:SetAttribute("ProfileLevel", level)
		player:SetAttribute("ProfileLevelKills", 0)
		changed:Fire(player, level, before)
	end
end

local function levelFor(score: number, level: number): number
	while level < 4 and score < FROM[level] do
		level += 1
	end
	while level > 1 and score >= FROM[level - 1] + CLIMB do
		level -= 1
	end
	return level
end

-- about: who it's about, so a worse deed to the same person replaces the last line.
local function log(player: Player, text: string, about: string?)
	local raw = player:GetAttribute("ProfileLog")
	local ok, list = pcall(HttpService.JSONDecode, HttpService, if type(raw) == "string" and raw ~= "" then raw else "[]")
	list = if ok and type(list) == "table" then list else {}
	for i = #list, 1, -1 do
		if list[i].text == text or (about and list[i].about == about) then
			table.remove(list, i)
		end
	end
	table.insert(list, 1, { text = text, about = about })
	while #list > LOG_KEEPS do
		table.remove(list)
	end
	player:SetAttribute("ProfileLog", HttpService:JSONEncode(list))
end

-- Hurting someone while under 15: a warning, once a day. After three, it locks.
local function edge(player: Player)
	local m = memory(player)
	local day = get(player, "Day", 1)
	if day == m.warnedDay and os.clock() - m.warnedAt < BAD_DAY then
		return
	end
	m.warnedDay, m.warnedAt = day, os.clock()
	local warnings = get(player, "ProfileWarnings", 0)
	if warnings >= WARNINGS then
		if get(player, "ProfileKills", 0) >= LOCK_KILLS then
			setLevel(player, LOCKED)
		end
	else
		player:SetAttribute("ProfileWarnings", warnings + 1)
	end
end

local function add(player: Player, points: number, killing: boolean?)
	if Profile.isLocked(player) then
		return
	end
	local before = get(player, "ProfileScore", START)
	local score = math.clamp(before + points, 0, 100)
	if killing and get(player, "ProfileLevelKills", 0) < DROP_KILLS then
		score = math.max(score, math.min(before, FROM[math.min(get(player, "ProfileLevel", 3), 4)])) -- right to the edge of this level, not over it
	end
	player:SetAttribute("ProfileScore", score)
	setLevel(player, levelFor(score, get(player, "ProfileLevel", 3)))
	if points < 0 and score < FROM[4] then
		edge(player)
	elseif score >= FROM[4] + CLIMB and get(player, "ProfileWarnings", 0) > 0 then
		player:SetAttribute("ProfileWarnings", 0) -- backed off in time
	end
end

-- Doctors, nurses, your friends, and some people who simply are.
function Profile.isGood(player: Player, citizen: any): boolean
	if GOOD_JOBS[citizen.job] or Shared.trait(citizen, 61) >= GOOD_SHARE then
		return true
	end
	local edgeTo = relationships and relationships:get(citizen.id, `player:{player.UserId}`)
	return edgeTo ~= nil and edgeTo.feeling >= 30
end

-- You hurt someone who did nothing to you.
function Profile.harm(player: Player, what: string, citizen: any, share: number?)
	local m = memory(player)
	local key, now = `{citizen.id} {what}`, os.clock()
	if now - (m.harm[key] or -math.huge) < SAME_PERSON then
		return
	end
	m.harm[key] = now
	log(player, string.format(HARM_SAYS[what], citizen.name), citizen.id)
	if what == "kill" then
		player:SetAttribute("ProfileKills", get(player, "ProfileKills", 0) + 1)
		player:SetAttribute("ProfileLevelKills", get(player, "ProfileLevelKills", 0) + 1)
	end
	add(player, HARM[what] * (if what ~= "kill" and Profile.isGood(player, citizen) then 2 else 1) * (share or 1), what == "kill")
end

-- A good thing. The same kind again on the same day counts half, then a quarter.
function Profile.deed(player: Player, what: string, name: string?)
	local points = assert(GOOD[what], `no deed called {what}`)
	local m = memory(player)
	local day = get(player, "Day", 1)
	if m.day ~= day then
		m.day = day
		table.clear(m.today)
	end
	local times = m.today[what] or 0
	m.today[what] = times + 1
	log(player, string.format(GOOD_SAYS[what], name or "someone"))
	add(player, points / 2 ^ math.min(times, 2))
end

-- A story choice: any points, in your own words.
function Profile.choice(player: Player, points: number, text: string)
	log(player, text)
	add(player, math.clamp(points, -15, 15))
end

------------------------------------------------------------------ from the fights
-- They hit you first (Main.playerHurt): fighting back costs nothing.
function Profile.struckBy(player: Player, citizen: any)
	local m, now = memory(player), os.clock()
	if now - (m.mine[citizen.id] or -math.huge) > GRUDGE then
		m.came[citizen.id] = now
	end
end

-- You hit someone (Main.happened, before they react). down: they were already
-- on the floor, and that counts whoever started it.
function Profile.hurt(player: Player, citizen: any, body: any, event: string, down: boolean)
	local m, now = memory(player), os.clock()
	local fight = body.fight
	if down or (fight and fight.dead) then
		local came = now - (m.came[citizen.id] or -math.huge) < GRUDGE
		Profile.harm(player, if fight and fight.dead then "kill" else "stomp", citizen, if came then 0.5 else 1)
		return
	end
	if fight and fight.foeBody then -- they're fighting someone else
		if event == "knockout" then
			Profile.deed(player, "stopFight")
		end
		return
	end
	local struck = now - (m.mine[citizen.id] or -math.huge) < GRUDGE
	if not struck and fight and fight.mode == "fight" and fight.foe == player then
		m.came[citizen.id] = now -- already coming at you
	end
	if now - (m.came[citizen.id] or -math.huge) < GRUDGE then
		return
	end
	m.mine[citizen.id] = now
	Profile.harm(player, event, citizen)
end

------------------------------------------------------------------------- setup
-- For testing (F2, `profile`).
function Profile.set(player: Player, score: number)
	player:SetAttribute("ProfileScore", score)
	player:SetAttribute("ProfileWarnings", 0)
	setLevel(player, levelFor(score, 3))
end
function Profile.lock(player: Player)
	player:SetAttribute("ProfileScore", 0)
	setLevel(player, LOCKED)
end
function Profile.reset(player: Player)
	memories[player] = nil
	player:SetAttribute("ProfileLog", "")
	player:SetAttribute("ProfileScore", START)
	player:SetAttribute("ProfileWarnings", 0)
	player:SetAttribute("ProfileKills", 0)
	setLevel(player, 3)
	player:SetAttribute("ProfileLevelKills", 0)
end
Profile.warn = function(player: Player)
	memory(player).warnedDay = -1
	edge(player)
end

function Profile.start(theRelationships: any)
	relationships = theRelationships
	Saves.keep("ProfileScore", "ProfileLevel", "ProfileWarnings", "ProfileLog", "ProfileKills", "ProfileLevelKills")
	local function join(player: Player)
		if player:GetAttribute("ProfileScore") == nil then
			player:SetAttribute("ProfileScore", START)
			player:SetAttribute("ProfileLevel", 3)
			player:SetAttribute("ProfileWarnings", 0)
			player:SetAttribute("ProfileLog", "")
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		memories[player] = nil
	end)
end

return Profile
