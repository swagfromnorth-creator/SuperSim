--!strict
-- Remembering what players did and passing it on. Part of Server.Civilians: adds its methods to Civilians.

local Shared = require(script.Parent.Shared)
local MAX_STORIES = Shared.MAX_STORIES
local MAX_HOPS = Shared.MAX_HOPS
local HOP_SHARE = Shared.HOP_SHARE
local OFFSCREEN_TELLS = Shared.OFFSCREEN_TELLS
local GOSSIP = Shared.GOSSIP
local rumour = Shared.rumour
local pick = Shared.pick
local playerId = Shared.playerId
local where = Shared.where

return function(Civilians: any)

---------------------------------------------------------------- gossip

-- citizen saw player do something.
function Civilians.remember(_self: any, citizen: any, player: Player, event: string, position: Vector3, target: string?)
	if not GOSSIP[event] then
		return
	end
	citizen.stories = citizen.stories or {}
	local id = playerId(player)
	for _, story in citizen.stories do
		if story.about == id and story.event == event and os.time() - story.time < 120 then
			return -- already know about this one
		end
	end
	table.insert(citizen.stories, 1, {
		about = id, name = player.DisplayName, gender = player:GetAttribute("Gender"), event = event, place = where(position),
		target = target, hops = 0, time = os.time(),
	})
	while #citizen.stories > MAX_STORIES do
		table.remove(citizen.stories)
	end
end

-- teller passes a story to listener. Returns the story if it was news.
function Civilians._pass(self: any, teller: any, listener: any): any?
	for _, story in teller.stories or {} do
		if story.hops >= MAX_HOPS then
			continue
		end
		local known = false
		for _, other in listener.stories or {} do
			if other.about == story.about and other.event == story.event and other.time == story.time then
				known = true
				break
			end
		end
		if not known then
			local copy = table.clone(story)
			copy.hops += 1
			listener.stories = listener.stories or {}
			table.insert(listener.stories, 1, copy)
			while #listener.stories > MAX_STORIES do
				table.remove(listener.stories)
			end
			local effect = GOSSIP[story.event]
			local share = HOP_SHARE ^ story.hops
			if listener.id ~= story.about then
				self.relationships:change(listener.id, story.about, effect.feeling * share, effect.fear * share, "heard " .. story.event)
			end
			rumour(copy)
			return story
		end
	end
	return nil
end

-- People without a body keep talking too, so news travels across the city.
function Civilians._offscreen(self: any)
	local citizens = self.population.citizens
	for _ = 1, OFFSCREEN_TELLS do
		local teller = citizens[self.random:NextInteger(1, #citizens)]
		if teller.stories and #teller.stories > 0 then
			local edges = self.relationships._edges[teller.id]
			local friends = {}
			for id in edges or {} do
				if string.sub(id, 1, 4) == "npc:" then
					table.insert(friends, id)
				end
			end
			if #friends > 0 then
				local wanted = pick(self.random, friends)
				for _, citizen in citizens do
					if citizen.id == wanted then
						self:_pass(teller, citizen)
						break
					end
				end
			end
		end
	end
end

end
