--!strict
-- Citizens stopping to chat with each other. Part of Server.Civilians: adds its methods to Civilians.

local Shared = require(script.Parent.Shared)
local Players = Shared.Players
local CHAT_DISTANCE = Shared.CHAT_DISTANCE
local CHAT_EVERY = Shared.CHAT_EVERY
local CHAT_FIRST = Shared.CHAT_FIRST
local STRANGER_CHANCE = Shared.STRANGER_CHANCE
local LINE_GAP = Shared.LINE_GAP
local MAX_GROUP = Shared.MAX_GROUP
local HUSH_DISTANCE = Shared.HUSH_DISTANCE
local GOSSIP = Shared.GOSSIP
local TELL = Shared.TELL
local HEAR_BAD = Shared.HEAR_BAD
local HEAR_GOOD = Shared.HEAR_GOOD
local HUSH = Shared.HUSH
local BUZZ = Shared.BUZZ
local BUZZ_REPLY = Shared.BUZZ_REPLY
local SMALL_TALK = Shared.SMALL_TALK
local pick = Shared.pick
local between = Shared.between
local trait = Shared.trait
local fill = Shared.fill
local playerId = Shared.playerId
local pronouns = Shared.pronouns
local rootOf = Shared.rootOf
local canSee = Shared.canSee

return function(Civilians: any)

---------------------------------------------------------------- chats

function Civilians._knows(self: any, a: any, b: any): boolean
	return self.relationships:get(a.citizen.id, b.citizen.id) ~= nil or self.relationships:get(b.citizen.id, a.citizen.id) ~= nil
end

function Civilians._findChats(self: any, now: number)
	for _, body in self.population.bodies do
		if not body.corner or not self:_free(body) then
			continue
		end
		body.nextChat = body.nextChat or now + between(self.random, CHAT_FIRST)
		if now < body.nextChat then
			continue
		end
		-- Join a chat going on nearby, or start one.
		for _, chat in self.chats do
			if #chat.members < MAX_GROUP and (chat.middle - body.root.Position).Magnitude < CHAT_DISTANCE then
				for _, member in chat.members do
					if self:_knows(body, member) then
						self:_join(chat, body)
						break
					end
				end
			end
			if body.act then
				break
			end
		end
		if body.act then
			continue
		end
		for _, other in self.population.bodies do
			if other ~= body and other.corner and self:_free(other) and now >= (other.nextChat or math.huge)
				and (other.root.Position - body.root.Position).Magnitude < CHAT_DISTANCE then
				local buzzing = body.buzz and other.buzz and now < (body.buzzUntil or 0)
				if buzzing or self:_knows(body, other) or self.random:NextNumber() < STRANGER_CHANCE then
					self:_startChat({ body, other })
					break
				end
			end
		end
		if not body.act then
			body.nextChat = now + 3 -- nobody around; look again soon
		end
	end
end

function Civilians._join(self: any, chat: any, body: any)
	table.insert(chat.members, body)
	self:_begin(body, "chat", 60, "Listen", chat.middle)
	body.act.chat = chat
	self.play(body.model, "Wave")
	chat.middle = Vector3.zero
	for _, member in chat.members do
		chat.middle += member.root.Position / #chat.members
	end
end

function Civilians._startChat(self: any, members: { any })
	local middle = Vector3.zero
	for _, body in members do
		middle += body.root.Position / #members
	end
	local chat = { members = members, middle = middle, alive = true }
	table.insert(self.chats, chat)
	for _, body in members do
		self:_begin(body, "chat", 60, "Listen", middle)
		body.act.chat = chat
	end
	task.spawn(self._runChat, self, chat)
end

function Civilians._endChat(self: any, chat: any)
	if not chat.alive then
		return
	end
	chat.alive = false
	table.remove(self.chats, table.find(self.chats, chat) or 0)
	local now = os.clock()
	for _, body in chat.members do
		body.nextChat = now + between(self.random, CHAT_EVERY)
		if body.act and body.act.chat == chat then
			self:_finish(body)
		end
	end
end

-- Is the player this story is about close enough to overhear?
local function subjectNear(story: any, middle: Vector3): Player?
	for _, player in Players:GetPlayers() do
		if playerId(player) == story.about then
			local root = rootOf(player)
			if root and (root.Position - middle).Magnitude < HUSH_DISTANCE and canSee(middle, root.Position) then
				return player
			end
		end
	end
	return nil
end

function Civilians._runChat(self: any, chat: any)
	local random = self.random
	local function ok(): boolean
		if not chat.alive then
			return false
		end
		for _, body in chat.members do
			if not body.act or body.act.chat ~= chat or body.fight or body.talk or not body.root.Parent
				or self.population.bodies[body.citizen.id] ~= body then
				return false
			end
		end
		return true
	end
	local function say(body: any, text: string, tone: string, loop: string?)
		for _, member in chat.members do
			self:_loop(member, if member == body then (loop or "Talk") else "Listen")
		end
		self.speak(body.model, text, tone)
	end
	local function wait(): boolean
		task.wait(between(random, LINE_GAP))
		return ok()
	end
	local function others(body: any): any
		local list = {}
		for _, member in chat.members do
			if member ~= body then
				table.insert(list, member)
			end
		end
		return list[random:NextInteger(1, #list)]
	end

	-- Say hello and face each other.
	task.wait(0.4)
	if not ok() then
		self:_endChat(chat)
		return
	end
	local first = chat.members[random:NextInteger(1, #chat.members)]
	local rounds = random:NextInteger(2, 3)
	for _ = 1, rounds do
		local speaker = chat.members[random:NextInteger(1, #chat.members)]
		local listener = others(speaker)
		local now = os.clock()
		-- 1: something that just happened. 2: gossip. 3: small talk.
		if speaker.buzz and now < (speaker.buzzUntil or 0) and not chat.buzzed then
			chat.buzzed = true
			self.play(speaker.model, "Point")
			say(speaker, pick(random, BUZZ[speaker.buzz.kind] or BUZZ.fight), "scared")
			if not wait() then break end
			self.play(listener.model, "Nod")
			say(listener, pick(random, BUZZ_REPLY), "scared")
		else
			local story = self:_pass(speaker.citizen, listener.citizen)
			if story then
				local overheard = subjectNear(story, chat.middle)
				if overheard then
					-- They're right there. Act normal.
					local root = rootOf(overheard)
					for _, member in chat.members do
						if root then
							member.act.face = root.Position
						end
					end
					self.play(listener.model, "Shh")
					say(listener, fill(pick(random, HUSH), pronouns(story.gender)), "cold", "Listen")
					task.wait(1.6)
					break
				end
				local words = pronouns(story.gender)
				words.name, words.place, words.target = story.name, story.place, story.target or "some poor soul"
				local line = fill(pick(random, TELL[story.event]), words)
				say(speaker, line, "cold", "Whisper")
				if not wait() then break end
				local bad = GOSSIP[story.event].feeling < 0
				if bad then
					listener.mood:react("angry", 0.4, 4)
				else
					self.play(listener.model, "Nod")
					listener.mood:react("happy", 0.4, 4)
				end
				say(listener, fill(pick(random, if bad then HEAR_BAD else HEAR_GOOD), pronouns(story.gender)), if bad then "insult" else "compliment")
			else
				local tie = self.relationships:get(listener.citizen.id, speaker.citizen.id)
				if tie and tie.feeling < -25 then
					say(speaker, "So. Anything new?", "cold", "Talk")
					if not wait() then break end
					self.play(listener.model, "Wary")
					say(listener, "No. And I'm leaving.", "cold", "Listen")
				else
					local talk = pick(random, SMALL_TALK)
					say(speaker, talk[1], "compliment")
					if not wait() then break end
					if trait(listener.citizen, 4) > 55 or random:NextNumber() < 0.25 then
						self.play(listener.model, if random:NextNumber() < 0.5 then "Laugh" else "Nod")
					end
					say(listener, talk[2], "compliment")
				end
			end
		end
		if not wait() then break end
	end
	if ok() then
		self.play(first.model, "Wave")
		task.wait(0.6)
	end
	self:_endChat(chat)
end

end
