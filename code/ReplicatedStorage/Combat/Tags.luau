--!strict
-- Short-lived labels on a character that say what they can't do right now.
-- Any script can add one; the effects live here, so a new move only has to say
-- "slow them" or "lock them".
--
--   Tags.add(model, "Slow", 0.5, 0.4)   -- 40% speed for half a second
--   local free = Tags.add(model, "Held", 3)  ...  free()   -- ends it early
--   if Tags.can(model) then             -- may they punch, fly, grab, dodge...?
--   humanoid.WalkSpeed = walk * Tags.speed(model)
--
-- Added on the server, everyone sees them (attributes "Tag_<name>"). Added on a
-- client, only that client does: use that for your own character, so it's instant.
-- The local player's speed is applied through Combat.Fight.pace, and their
-- buttons are blocked by StarterPlayerScripts.TagEffects.

local RunService = game:GetService("RunService")

export type Effect = { acts: boolean, speed: number }

local Tags = {}

-- acts: can still use moves. speed: walking speed, unless add() says otherwise.
Tags.all = {
	Slow = { acts = true, speed = 0.5 }, -- heavy feet: after a punch, near a counter
	Rooted = { acts = true, speed = 0 }, -- can't walk, can still fight
	Disabled = { acts = false, speed = 1 }, -- can walk, can't do anything else
	Committed = { acts = false, speed = 0 }, -- in the middle of something big: a counter, a slam
	Staggered = { acts = false, speed = 0.35 }, -- just been hit
	Held = { acts = false, speed = 0 }, -- in someone's hands
	Downed = { acts = false, speed = 0 }, -- on the floor
} :: { [string]: Effect }

local EASE = 0.22 -- a slowdown lets go over its last moments instead of snapping off
local SERVER = RunService:IsServer()

type Entry = { name: string, till: number, speed: number }
local entries: { [Model]: { Entry } } = setmetatable({}, { __mode = "k" }) :: any

local function now(): number
	return workspace:GetServerTimeNow()
end

local function live(model: Model): { Entry }
	local list = entries[model]
	if not list then
		return {}
	end
	local time = now()
	for i = #list, 1, -1 do
		if list[i].till <= time then
			table.remove(list, i)
		end
	end
	return list
end

-- Tells the clients the longest and slowest of each kind.
local function publish(model: Model, name: string)
	local till, speed = 0, 1
	for _, entry in live(model) do
		if entry.name == name then
			till, speed = math.max(till, entry.till), math.min(speed, entry.speed)
		end
	end
	model:SetAttribute("Tag_" .. name, if till > 0 then till else nil)
	model:SetAttribute("TagSpeed_" .. name, if till > 0 then speed else nil)
end

function Tags.add(model: Model, name: string, seconds: number, speed: number?): () -> ()
	local effect = assert(Tags.all[name], "unknown tag " .. name)
	local entry: Entry = { name = name, till = now() + seconds, speed = speed or effect.speed }
	local list = entries[model]
	if not list then
		list = {}
		entries[model] = list
	end
	table.insert(list, entry)
	local function finish()
		entry.till = 0
		if SERVER then
			publish(model, name)
		end
	end
	if SERVER then
		publish(model, name)
		task.delay(seconds + 0.02, function()
			if entry.till > 0 then
				finish()
			end
		end)
	end
	return finish
end

-- Ends every tag of this kind that this side (server or client) added.
function Tags.clear(model: Model, name: string)
	for _, entry in live(model) do
		if entry.name == name then
			entry.till = 0
		end
	end
	if SERVER then
		publish(model, name)
	end
end

local function each(model: Model, visit: (string, number, number) -> ())
	for _, entry in live(model) do
		visit(entry.name, entry.till, entry.speed)
	end
	if not SERVER then
		local time = now()
		for name, effect in Tags.all do
			local till = model:GetAttribute("Tag_" .. name)
			if type(till) == "number" and till > time then
				visit(name, till, (model:GetAttribute("TagSpeed_" .. name) :: number?) or effect.speed)
			end
		end
	end
end

function Tags.has(model: Model, wanted: string): boolean
	local found = false
	each(model, function(name)
		found = found or name == wanted
	end)
	return found
end

-- Free to punch, grab, dodge, fly?
function Tags.can(model: Model?): boolean
	local free = true
	if model then
		each(model, function(name)
			free = free and Tags.all[name].acts
		end)
	end
	return free
end

-- Multiplies walking speed. The slowest tag wins.
function Tags.speed(model: Model?): number
	local slowest = 1
	if model then
		local time = now()
		each(model, function(_, till, speed)
			local hold = math.clamp((till - time) / EASE, 0, 1)
			slowest = math.min(slowest, 1 - (1 - speed) * hold)
		end)
	end
	return slowest
end

return Tags
