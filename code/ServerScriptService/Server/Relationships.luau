--!strict
-- Who feels what about whom. Ids are "npc:17" or "player:12345".
-- Every relationship is one-way: A can like B while B hates A.

export type Edge = {
	feeling: number, -- -100 hates .. 100 loves
	fear: number, -- 0 .. 100
	bond: string?, -- "family", "coworker"; never forgotten
	lastEvent: string?,
	updated: number,
}

type Effect = { feeling: number, fear: number }
type Event = { target: Effect, actor: Effect, crowd: number }

local MAX_PER_PERSON = 60
local WITNESS_SHARE = 0.5

-- target: how the target's view of the actor changes.
-- actor: how the actor's view of the target changes.
-- crowd: what a witness with no ties to the target thinks of the actor.
local EVENTS: { [string]: Event } = {
	compliment = { target = { feeling = 8, fear = 0 }, actor = { feeling = 2, fear = 0 }, crowd = 0 },
	insult = { target = { feeling = -10, fear = 0 }, actor = { feeling = -3, fear = 0 }, crowd = -1 },
	help = { target = { feeling = 20, fear = -5 }, actor = { feeling = 5, fear = 0 }, crowd = 3 },
	hit = { target = { feeling = -20, fear = 8 }, actor = { feeling = -5, fear = 0 }, crowd = -4 },
	knockout = { target = { feeling = -35, fear = 25 }, actor = { feeling = -5, fear = -5 }, crowd = -8 },
	rescue = { target = { feeling = 40, fear = -10 }, actor = { feeling = 10, fear = 0 }, crowd = 8 },
}

local Relationships = {}
Relationships.__index = Relationships

function Relationships.new()
	return setmetatable({ _edges = {} :: { [string]: { [string]: Edge } } }, Relationships)
end

local function isPlayer(id: string): boolean
	return string.sub(id, 1, 7) == "player:"
end

local function number(value: any, low: number, high: number): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(value, low, high)
end

local function dropWeakest(edges: { [string]: Edge })
	local count, weakest, weakestScore, weakestTime = 0, nil :: string?, math.huge, math.huge
	for id, edge in edges do
		count += 1
		if not edge.bond then
			local score = math.abs(edge.feeling) + edge.fear
			if score < weakestScore or (score == weakestScore and edge.updated < weakestTime) then
				weakest, weakestScore, weakestTime = id, score, edge.updated
			end
		end
	end
	if count >= MAX_PER_PERSON and weakest then
		edges[weakest] = nil
	end
end

function Relationships.get(self: any, from: string, to: string): Edge?
	local edges = self._edges[from]
	return edges and edges[to]
end

-- Adds to a relationship, creating it if the two have never met.
function Relationships.change(self: any, from: string, to: string, feeling: number, fear: number, event: string?): Edge
	assert(from ~= to, "a person has no relationship with themselves")
	local edges = self._edges[from]
	if not edges then
		edges = {}
		self._edges[from] = edges
	end
	local edge = edges[to]
	if not edge then
		dropWeakest(edges)
		edge = { feeling = 0, fear = 0, updated = 0 } :: Edge
		edges[to] = edge
	end
	edge.feeling = math.clamp(edge.feeling + feeling, -100, 100)
	edge.fear = math.clamp(edge.fear + fear, 0, 100)
	edge.lastEvent = event or edge.lastEvent
	edge.updated = os.time()
	return edge
end

-- Fear of players wears off with time. What people think of them does not.
function Relationships.fadeFear(self: any, amount: number)
	for _, edges in self._edges do
		for id, edge in edges do
			if edge.fear > 0 and isPlayer(id) then
				edge.fear = math.max(edge.fear - amount, 0)
			end
		end
	end
end

function Relationships.setBond(self: any, from: string, to: string, bond: string)
	self:change(from, to, 0, 0).bond = bond
end

-- Something happened between two people, possibly in front of others.
function Relationships.record(self: any, eventName: string, actor: string, target: string, witnesses: { string }?)
	local event = EVENTS[eventName]
	assert(event, "unknown relationship event: " .. eventName)
	self:change(target, actor, event.target.feeling, event.target.fear, eventName)
	self:change(actor, target, event.actor.feeling, event.actor.fear, eventName)

	for _, witness in witnesses or {} do
		if witness ~= actor and witness ~= target then
			-- Friends of the target share their reaction; enemies feel the opposite.
			local tie = self:get(witness, target)
			local care = if tie then tie.feeling / 100 else 0
			local feeling = event.crowd * (1 - math.abs(care)) + event.target.feeling * care * WITNESS_SHARE
			local fear = math.max(event.target.fear, 0) * WITNESS_SHARE
			if feeling ~= 0 or fear ~= 0 then
				self:change(witness, actor, feeling, fear, "saw " .. eventName)
			end
		end
	end
end

function Relationships.status(self: any, from: string, to: string): string
	local edge = self:get(from, to)
	if not edge then
		return "Stranger"
	elseif edge.feeling >= 70 then
		return "Close friend"
	elseif edge.feeling >= 30 then
		return "Friend"
	elseif edge.feeling <= -70 then
		return "Enemy"
	elseif edge.feeling <= -30 then
		return "Rival"
	end
	return "Acquaintance"
end

-- Everything to store with a player: their own feelings, and how NPCs feel
-- about them. Another player's feelings belong in that player's save.
function Relationships.export(self: any, playerId: string)
	assert(isPlayer(playerId), "only players are saved")
	local outgoing, incoming = {}, {}
	for id, edge in self._edges[playerId] or {} do
		outgoing[id] = table.clone(edge)
	end
	for id, edges in self._edges do
		if not isPlayer(id) and edges[playerId] then
			incoming[id] = table.clone(edges[playerId])
		end
	end
	return { version = 1, outgoing = outgoing, incoming = incoming }
end

function Relationships.import(self: any, playerId: string, saved: any)
	assert(isPlayer(playerId), "only players are saved")
	if type(saved) ~= "table" or saved.version ~= 1 then
		return
	end
	local function load(from: string, to: string, edge: any)
		if from == to or type(edge) ~= "table" then
			return
		end
		local loaded = self:change(from, to, 0, 0)
		loaded.feeling = number(edge.feeling, -100, 100)
		loaded.fear = number(edge.fear, 0, 100)
		loaded.bond = if type(edge.bond) == "string" then edge.bond else nil
		loaded.lastEvent = if type(edge.lastEvent) == "string" then edge.lastEvent else nil
		loaded.updated = number(edge.updated, 0, math.huge)
	end
	for id, edge in saved.outgoing or {} do
		load(playerId, id, edge)
	end
	for id, edge in saved.incoming or {} do
		if not isPlayer(id) then
			load(id, playerId, edge)
		end
	end
end

-- Call after exporting a player who left.
function Relationships.forget(self: any, id: string)
	self._edges[id] = nil
	for _, edges in self._edges do
		edges[id] = nil
	end
end

return Relationships
