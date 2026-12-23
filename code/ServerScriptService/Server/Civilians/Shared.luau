	--!strict
-- Used by every part of Civilians: settings, the lines people say, the
-- rumour mill, and small helpers.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Districts = require(game:GetService("ReplicatedStorage"):WaitForChild("Districts"))

local TICK = 0.25
local FLAT = Vector3.new(1, 0, 1)
local TURN_SPEED = 6

-- Walking
local LOOK_AHEAD = 6 -- studs ahead they watch for people in the way
local SIDESTEP = 2.6 -- how far apart two people must be to pass
local MAX_LANE = 3.5 -- how far off their line they will go
local PAUSE_EVERY = { 30, 80 } -- seconds between stops
local PAUSE_FOR = { 4, 9 }
local GREET_DISTANCE = 10
local GREET_AGAIN = 90
local SPACE = 3.2 -- standing this close is too close
local SPACE_AFTER = 1.2 -- seconds before they say something
local SPACE_AGAIN = 20

-- Strange things
local SEEN_BASE, SEEN_PER = 20, 28 -- how far an incident is noticed: base + per severity
local WATCH_FOR = { 6, 12 }
local SAFE_DISTANCE = 14 -- they back off to at least this before watching
local BUZZ_TIME = 75 -- seconds they keep wanting to talk about it
local FLY_HEIGHT = 14
local FLY_TIME = 1

-- Chats
local CHAT_DISTANCE = 7
local CHAT_EVERY = { 40, 90 }
local CHAT_FIRST = { 5, 40 }
local STRANGER_CHANCE = 0.12
local LINE_GAP = { 2.2, 3.0 }
local MAX_GROUP = 3

-- Gossip
local MAX_STORIES = 6
local MAX_HOPS = 2 -- a story is passed on at most this many times
local HOP_SHARE = 0.55 -- each retelling counts for this much less
local HUSH_DISTANCE = 18
local OFFSCREEN_EVERY = 20
local OFFSCREEN_TELLS = 12

-- What hearing about it does to someone's view of the player.
local GOSSIP: { [string]: { feeling: number, fear: number } } = {
	compliment = { feeling = 3, fear = 0 },
	insult = { feeling = -4, fear = 0 },
	hit = { feeling = -7, fear = 4 },
	knockout = { feeling = -12, fear = 9 },
	smash = { feeling = -4, fear = 6 },
	flying = { feeling = 2, fear = 3 },
}
local TELL: { [string]: { string } } = {
	compliment = { "{name}? {He}'s sweet. Said something nice to {target} {place}.", "Ran into {name} {place}. Real friendly.", "{name} made {target} smile {place}." },
	insult = { "{name} was mouthing off at {target} {place}.", "Heard {name} was rude to {target} {place}.", "That {name} has a nasty mouth." },
	hit = { "Did you hear? {name} hit {target} {place}!", "{name} started a fight {place}.", "Watch out for {name}. {He} throws punches." },
	knockout = { "{name} knocked {target} out cold {place}!", "{target} got flattened by {name} {place}.", "Stay away from {name}. Seriously." },
	smash = { "{name} smashed right through a building {place}!", "You see the hole {name} left {place}?", "{name} wrecked a wall {place}. Just like that." },
	flying = { "I swear I saw {name} flying {place}.", "{name} was up in the air {place}. Like, flying!", "People can fly now? {name} can." },
}
-- Headlines for the rumour mill: the ticker at the bottom of every player's
-- screen. Sent as gossip spreads, at most one every RUMOUR_GAP seconds, and the
-- same story at most once every RUMOUR_REPEAT seconds.
local HEADLINE: { [string]: { string } } = {
	compliment = { "{name} seen being kind to {target} {place}", "Locals say {name} is a sweetheart" },
	insult = { "{name} caught mouthing off at {target} {place}", "Word is {name} has a nasty mouth" },
	hit = { "Witnesses say {name} threw punches {place}", "{name} started a fight {place}" },
	knockout = { "{name} flattened {target} {place}, say witnesses", "{target} knocked out cold by {name} {place}" },
	smash = { "{name} smashed clean through a building {place}", "Hole in the wall {place}: locals blame {name}" },
	flying = { "Locals swear {name} was flying {place}", "Is it a bird? {name} spotted in the sky {place}" },
}
local RUMOUR_GAP, RUMOUR_REPEAT = 8, 30
local rumourEvent = game:GetService("ReplicatedStorage"):WaitForChild("Life"):WaitForChild("Rumour") :: RemoteEvent
local lastRumour = 0
local rumourHeard: { [string]: number } = {}
local rumourSent: { [string]: number } = {}
local function rumour(story: any)
	local key = `{story.about}:{story.event}:{story.time}`
	rumourHeard[key] = (rumourHeard[key] or 0) + 1
	local now = os.clock()
	if now - lastRumour < RUMOUR_GAP or now - (rumourSent[key] or -math.huge) < RUMOUR_REPEAT then
		return
	end
	local lines = HEADLINE[story.event]
	if not lines then
		return
	end
	lastRumour, rumourSent[key] = now, now
	local text = lines[math.random(#lines)]
	text = (string.gsub(text, "{(%w+)}", { name = story.name or "Someone", target = story.target or "a local", place = story.place or "downtown" }))
	text = string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
	rumourEvent:FireAllClients(text, rumourHeard[key] + 1)
end

local HEAR_BAD = { "No way.", "That's terrible.", "I'll keep away from {him}.", "Someone should do something.", "Ugh, figures." }
local HEAR_GOOD = { "Huh, nice.", "Good to hear.", "We need more people like that.", "Aw, really?" }
local HUSH = { "Shh! That's {him}.", "Quiet, {he}'s right there.", "...Anyway.", "Shh, shh!" }
local BUZZ: { [string]: { string } } = {
	fight = { "Did you see that fight?!", "Someone's going to get killed out here.", "Somebody call the cops!" },
	knockout = { "Somebody just got dropped!", "Are they okay? They're not moving!", "I've never seen a hit like that." },
	smash = { "Did you SEE that?! Right through the wall!", "This whole street's going to come down.", "Who's paying for that?!" },
	flying = { "Was that person flying?!", "Tell me you saw that too.", "People don't just fly!" },
}
local BUZZ_REPLY = { "I saw! Crazy.", "I'm still shaking.", "This city, man.", "I'm getting out of here." }
local SMALL_TALK = {
	{ "Busy day?", "Don't get me started." },
	{ "Nice weather, huh?", "Can't complain." },
	{ "Heading to work?", "Unfortunately." },
	{ "Long time no see!", "Too long!" },
	{ "Did you try the Copper Kettle's pie?", "Every Sunday." },
	{ "Traffic's been crazy.", "Tell me about it." },
	{ "How's the family?", "Good, good. Yours?" },
	{ "You hear about the docks?", "Something's always going on down there." },
	{ "Rent went up again.", "Mine too. Ridiculous." },
	{ "That gym's been packed lately.", "Everyone wants to be a hero." },
}
local GREET = { "Hey, {name}!", "{name}! Good to see you.", "Morning, {name}!", "There's my friend!" }
local GRUMBLE = { "Ugh. You again.", "Don't start anything.", "Keep walking." }
local SPACE_LINES = { "Uh... can I help you?", "Personal space, buddy.", "Do you mind?", "Little close there." }
local SCARED_LINES = { "Oh no, oh no...", "Not again!", "Don't look at me..." }

---------------------------------------------------------------- helpers

local function pick<T>(random: Random, list: { T }): T
	return list[random:NextInteger(1, #list)]
end

local function between(random: Random, range: { number }): number
	return random:NextNumber(range[1], range[2])
end

local function trait(citizen: any, salt: number): number
	local id = tonumber(string.match(citizen.id, "%d+")) or 0
	return Random.new(id * 7919 + salt * 104729):NextInteger(0, 100)
end

local function fill(text: string, values: { [string]: string }): string
	return (string.gsub(text, "{(%w+)}", function(key)
		return values[key] or key
	end))
end

-- The words a line uses for someone: {He} {he} {him} {his}.
local function pronouns(gender: string?): { [string]: string }
	if gender == "Female" then
		return { He = "She", he = "she", him = "her", his = "her" }
	end
	return { He = "He", he = "he", him = "him", his = "his" }
end

local function playerId(player: Player): string
	return `player:{player.UserId}`
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid.RootPart
	end
	return nil
end

local function where(position: Vector3): string
	local district = Districts.at(position)
	return if district then `in {district.name}` else "downtown"
end

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances = { workspace:WaitForChild("City") }

local function canSee(from: Vector3, to: Vector3): boolean
	local eyes = from + Vector3.new(0, 1.5, 0)
	local target = to + Vector3.new(0, 1, 0)
	return workspace:Raycast(eyes, target - eyes, walls) == nil
end

return {
	Players = Players,
	RunService = RunService,
	CollectionService = CollectionService,
	Districts = Districts,
	TICK = TICK,
	FLAT = FLAT,
	TURN_SPEED = TURN_SPEED,
	LOOK_AHEAD = LOOK_AHEAD,
	SIDESTEP = SIDESTEP,
	MAX_LANE = MAX_LANE,
	PAUSE_EVERY = PAUSE_EVERY,
	PAUSE_FOR = PAUSE_FOR,
	GREET_DISTANCE = GREET_DISTANCE,
	GREET_AGAIN = GREET_AGAIN,
	SPACE = SPACE,
	SPACE_AFTER = SPACE_AFTER,
	SPACE_AGAIN = SPACE_AGAIN,
	SEEN_BASE = SEEN_BASE,
	SEEN_PER = SEEN_PER,
	WATCH_FOR = WATCH_FOR,
	SAFE_DISTANCE = SAFE_DISTANCE,
	BUZZ_TIME = BUZZ_TIME,
	FLY_HEIGHT = FLY_HEIGHT,
	FLY_TIME = FLY_TIME,
	CHAT_DISTANCE = CHAT_DISTANCE,
	CHAT_EVERY = CHAT_EVERY,
	CHAT_FIRST = CHAT_FIRST,
	STRANGER_CHANCE = STRANGER_CHANCE,
	LINE_GAP = LINE_GAP,
	MAX_GROUP = MAX_GROUP,
	MAX_STORIES = MAX_STORIES,
	MAX_HOPS = MAX_HOPS,
	HOP_SHARE = HOP_SHARE,
	HUSH_DISTANCE = HUSH_DISTANCE,
	OFFSCREEN_EVERY = OFFSCREEN_EVERY,
	OFFSCREEN_TELLS = OFFSCREEN_TELLS,
	GOSSIP = GOSSIP,
	TELL = TELL,
	HEADLINE = HEADLINE,
	RUMOUR_GAP = RUMOUR_GAP,
	RUMOUR_REPEAT = RUMOUR_REPEAT,
	rumourEvent = rumourEvent,
	rumour = rumour,
	HEAR_BAD = HEAR_BAD,
	HEAR_GOOD = HEAR_GOOD,
	HUSH = HUSH,
	BUZZ = BUZZ,
	BUZZ_REPLY = BUZZ_REPLY,
	SMALL_TALK = SMALL_TALK,
	GREET = GREET,
	GRUMBLE = GRUMBLE,
	SPACE_LINES = SPACE_LINES,
	SCARED_LINES = SCARED_LINES,
	pick = pick,
	between = between,
	trait = trait,
	fill = fill,
	pronouns = pronouns,
	playerId = playerId,
	rootOf = rootOf,
	where = where,
	walls = walls,
	canSee = canSee,
}
