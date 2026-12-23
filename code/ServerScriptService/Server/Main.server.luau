--!strict
local Players = game:GetService("Players")

local Config = require(script.Parent.Config)
local Relationships = require(script.Parent.Relationships)
local Citizens = require(script.Parent.Citizens)
local Population = require(script.Parent.Population)
local Combat = require(script.Parent.Combat)
local Brains = require(script.Parent.Brains)
local Life = require(script.Parent.Life)
local Civilians = require(script.Parent.Civilians)
local Saves = require(script.Parent.Saves)
local Factions = require(script.Parent.Factions)
local Profile = require(script.Parent.Profile)
local Doors = require(script.Parent.Doors)
local Fixtures = require(script.Parent.Fixtures)

local Cooldowns = require(game:GetService("ReplicatedStorage"):WaitForChild("Cooldowns"))
local COOLDOWN = Cooldowns.Talk * Cooldowns.Lenience
local SAME_PERSON = Cooldowns.TalkSamePerson * Cooldowns.Lenience
local INTERACT_DISTANCE = 16
local WITNESS_DISTANCE = 30
local NOTICE_DISTANCE = 25
local FORGET_DISTANCE = 40 -- leave and come back, and they notice you again
local SHAKEN_TIME = 15 -- seconds violence takes to fade from people's faces
local FEAR_FADE = 0.25 -- per second, so a bad beating is forgotten in a few minutes

local relationships = Relationships.new()
local citizens = Citizens.generate(Config.CitizenSeed, Config.CitizenCount, Config.Places)
Citizens.seedRelationships(citizens, relationships, Config.CitizenSeed)
print(`[City] {#citizens} citizens ready`)

local population: any
local combat: any
local brains: any
local civilians: any
local lastUse: { [Player]: number } = {}
local lastSaid: { [Player]: { [string]: number } } = {} -- "npc:17 compliment" -> when
Players.PlayerRemoving:Connect(function(player)
	lastUse[player] = nil
	lastSaid[player] = nil
end)

local function showMood(body: any, player: Player)
	local playerId = `player:{player.UserId}`
	local edge = relationships:get(body.citizen.id, playerId)
	if edge then
		local status = relationships:status(body.citizen.id, playerId)
		body.label.Text = `{body.citizen.name}\n{player.DisplayName}: {status} ({math.round(edge.feeling)})`
	end
end

local HOSTILE = { insult = true, hit = true, knockout = true }

-- Turns a change of heart into a face.
local function showReaction(body: any, change: number, fear: number, isTarget: boolean, hostile: boolean)
	if math.abs(change) < 2 then
		return -- barely noticed
	end
	local strength = math.clamp(math.abs(change) / 25, 0.2, 1)
	if change < 0 then
		body.mood:react(if fear >= 40 then "scared" else "angry", strength, 8)
	elseif hostile and not isTarget then
		body.mood:react("smug", strength, 6) -- enjoying an enemy's trouble
	else
		body.mood:react("happy", strength + 0.1, 6)
	end
end

-- A mood that stays a while after something bad, instead of going straight back
-- to a resting smile.
local function leaveMark(body: any, mood: string, strength: number)
	body.mark = { mood = mood, strength = strength, start = os.clock() }
end

-- Seeing a fight: friends of the target get angry, their enemies enjoy it,
-- and everyone else is scared.
local function showWitness(body: any, player: Player, targetId: string, knockout: boolean)
	local tie = relationships:get(body.citizen.id, targetId)
	local care = if tie then tie.feeling else 0
	if care >= 30 then
		body.mood:react("angry", if knockout then 0.9 else 0.5, 8)
		leaveMark(body, "angry", 0.5)
		brains:saw(body, player, true)
	elseif care <= -30 then
		body.mood:react("smug", if knockout then 0.9 else 0.5, 6)
	else
		body.mood:react("scared", if knockout then 1 else 0.6, 6)
		leaveMark(body, "scared", 0.4)
		brains:saw(body, player, false)
	end
end

-- Seeing someone they have feelings about shows on their face for a moment.
local function notice(body: any, edge: any)
	if edge.fear >= 40 then
		body.mood:react("scared", edge.fear / 100, 8)
	elseif edge.feeling <= -30 then
		body.mood:react("angry", -edge.feeling / 100, 8)
	elseif edge.feeling >= 30 then
		body.mood:react("happy", edge.feeling / 100, 8)
	end
end

-- With nothing else going on, everyone goes back to their resting face.
local function settleMoods()
	local near = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character.PrimaryPart
		if root then
			table.insert(near, { id = `player:{player.UserId}`, position = root.Position })
		end
	end
	for id, body in population.bodies do
		local mode = body.fight and body.fight.mode
		local mark = body.mark
		local left = if mark then 1 - (os.clock() - mark.start) / SHAKEN_TIME else 0
		if mode == "pinned" then
			body.mood:hold("scared", 0.9)
		elseif mode == "pinning" then
			body.mood:hold("angry", 1)
		elseif mode == "run" then
			body.mood:hold("scared", 0.9)
			leaveMark(body, "scared", 0.6) -- still shaken once they stop
		elseif mode == "fight" then
			body.mood:hold("angry", 0.8)
			leaveMark(body, "angry", 0.6)
		elseif left > 0 then
			body.mood:settle(mark.mood, mark.strength * left)
		else
			body.mark = nil
			body.mood:settle()
		end

		body.noticed = body.noticed or {}
		for _, person in near do
			local away = (person.position - body.root.Position).Magnitude
			if away > FORGET_DISTANCE then
				body.noticed[person.id] = nil
			elseif away < NOTICE_DISTANCE and not body.noticed[person.id] then
				body.noticed[person.id] = true
				local edge = relationships:get(id, person.id)
				if edge and not body.fight and left <= 0 then
					notice(body, edge)
				end
			end
		end
		body.mood:update()
	end
end

local InCombat = require(script.Parent.InCombat) :: any

-- A player did something to a citizen. Everyone nearby remembers it and reacts.
-- how: "down" when they were already on the floor.
local outcomeEvent = game:GetService("ReplicatedStorage"):WaitForChild("Combat"):WaitForChild("Outcome") :: RemoteEvent -- StarterPlayerScripts.Outcome
local function happened(player: Player, citizen: any, event: string, how: string?)
	local body = population.bodies[citizen.id]
	if event == "knockout" then
		outcomeEvent:FireClient(player, if citizen.status == "Dead" then "Dead" else "Out", body.model)
	end
	if event == "hit" or event == "knockout" then
		Profile.hurt(player, citizen, body, event, how == "down")
	end
	local playerId = `player:{player.UserId}`
	local witnesses = population:witnesses(body.root.Position, WITNESS_DISTANCE)
	local before = {}
	for _, id in witnesses do
		local edge = relationships:get(id, playerId)
		before[id] = if edge then edge.feeling else 0
	end
	relationships:record(event, playerId, citizen.id, witnesses)
	-- Kind words mean little from someone they hate or fear.
	local grudge = event == "compliment" and (before[citizen.id] <= -30 or relationships:get(citizen.id, playerId).fear >= 40)
	if grudge then
		relationships:change(citizen.id, playerId, -5, 0)
	end
	local violent = event == "hit" or event == "knockout"
	if violent then
		InCombat.touch(player)
	end
	for _, id in witnesses do
		local witness = population.bodies[id]
		local edge = relationships:get(id, playerId)
		showMood(witness, player)
		if violent and id ~= citizen.id then
			showWitness(witness, player, citizen.id, event == "knockout")
		elseif grudge and edge and id == citizen.id then
			witness.mood:react(if edge.fear >= 40 then "scared" else "angry", 0.4, 4)
		elseif edge and not violent then
			showReaction(witness, edge.feeling - before[id], edge.fear, id == citizen.id, HOSTILE[event] == true)
		end
	end
	-- Everyone who saw it has a story to tell (Civilians).
	for _, id in witnesses do
		local witness = population.bodies[id]
		if witness and civilians then
			civilians:remember(witness.citizen, player, event, body.root.Position, if id == citizen.id then "me" else citizen.name)
		end
	end
	if violent and civilians then
		civilians:report(if event == "knockout" then "knockout" else "fight", body.root.Position, if event == "knockout" then 3 else 2, player)
	end
	if violent then
		-- Pain first, then what they think about it.
		local knockout = event == "knockout"
		local pain = if knockout then 5 else 0.8
		body.mood:react("hurt", 1, pain)
		body.pains = (body.pains or 0) + 1
		local pains = body.pains
		task.delay(pain, function()
			local edge = relationships:get(citizen.id, playerId)
			if body.pains == pains and edge then
				local running = body.fight and body.fight.mode == "run"
				body.mood:react(if running or edge.fear >= 40 then "scared" else "angry", if knockout then 0.9 else 0.6, 8)
			end
		end)
	end
end

-- A player was hit, by another player or by a citizen's body.
local function playerHurt(attacker: any, player: Player, event: string)
	InCombat.touch(player)
	if typeof(attacker) == "Instance" and attacker:IsA("Player") then
		InCombat.touch(attacker)
	end
	Life.interrupt(player) -- release walk-up actions, workouts and carried props on any landed hit
	local victimId = `player:{player.UserId}`
	if typeof(attacker) ~= "Instance" then
		Profile.struckBy(player, attacker.citizen)
		relationships:record(event, attacker.citizen.id, victimId)
		showMood(attacker, player)
		return
	end
	local root = player.Character and player.Character.PrimaryPart
	if not root then
		return
	end
	local witnesses = population:witnesses(root.Position, WITNESS_DISTANCE)
	relationships:record(event, `player:{attacker.UserId}`, victimId, witnesses)
	for _, id in witnesses do
		local witness = population.bodies[id]
		showMood(witness, attacker)
		showWitness(witness, attacker, victimId, event == "knockout")
	end
end

-- True if it counted.
local function interact(player: Player, citizen: any, event: string): boolean
	local body = population.bodies[citizen.id]
	local root = player.Character and player.Character.PrimaryPart
	if not body or not root or (root.Position - body.root.Position).Magnitude > INTERACT_DISTANCE then
		return false
	end
	if body.fight and body.fight.down then
		return false
	end
	local now = os.clock()
	local said = lastSaid[player] or {}
	lastSaid[player] = said
	local key = `{citizen.id} {event}`
	if now - (lastUse[player] or 0) < COOLDOWN or now - (said[key] or -math.huge) < SAME_PERSON then
		return false
	end
	lastUse[player] = now
	said[key] = now
	happened(player, citizen, event)
	return true
end

local function onInteract(player: Player, citizen: any, event: string)
	interact(player, citizen, event)
end

-- Focusing on someone (client: Focus) and picking what to say. The player's
-- character says a line everyone nearby can see.
local LINES = {
	compliment = {
		"Looking sharp today.", "Nice shoes.", "You seem alright.", "Good to see you, friend.",
		"Love the hair.", "You've got an honest face.", "Keep your chin up.", "That's a great jacket.",
	},
	insult = {
		"Outta my way.", "What are you looking at?", "Get lost, clown.", "You smell like the docks.",
		"Nice face. Did it hurt?", "Walk somewhere else.", "Nobody likes you.", "Go home.",
	},
}
local lifeShared = game:GetService("ReplicatedStorage"):WaitForChild("Life")
local interactEvent = lifeShared:WaitForChild("Interact") :: RemoteEvent
local speechEvent = lifeShared:WaitForChild("Speech") :: RemoteEvent
local lineRandom = Random.new()
local playEvent = game:GetService("ReplicatedStorage"):WaitForChild("Combat"):WaitForChild("Play") :: RemoteEvent

-- What they say back, and how they move (ServerStorage.TalkMoves).
local REPLY_DELAY = 0.7
local REPLIES: { [string]: { move: string, tone: string, lines: { string } } } = {
	thanks = { move = "Flattered", tone = "compliment", lines = {
		"Aw, thanks!", "That's kind of you.", "Well, aren't you sweet.", "You made my day.", "Ha! Thank you.", "Oh, stop it.",
	} },
	friend = { move = "Flattered", tone = "compliment", lines = {
		"Always good to see you too!", "You're the best, you know that?", "Stop, you'll make me blush.", "Right back at you, pal.",
	} },
	cold = { move = "Dismiss", tone = "cold", lines = {
		"Save it.", "Like I care what you think.", "Don't try to butter me up.", "Yeah, right.", "Not interested.",
	} },
	angry = { move = "Offended", tone = "insult", lines = {
		"Excuse me?!", "Watch your mouth.", "Say that again. I dare you.", "Who do you think you are?", "Get out of my face.",
	} },
	betrayed = { move = "Offended", tone = "insult", lines = {
		"Wow. I thought we were friends.", "Really? From you?", "That's low, even for you.",
	} },
	scared = { move = "Cower", tone = "scared", lines = {
		"P-please, leave me alone.", "I don't want any trouble!", "Okay, okay! I'm going.", "Don't hurt me...",
	} },
}

local function replyKind(event: string, before: any, after: any): string
	if event == "compliment" then
		if before.feeling <= -30 or before.fear >= 40 then
			return "cold"
		end
		return if before.feeling >= 30 then "friend" else "thanks"
	end
	if after.fear >= 40 then
		return "scared"
	end
	return if before.feeling >= 30 then "betrayed" else "angry"
end

local function reply(body: any, kind: string)
	local answer = REPLIES[kind]
	task.delay(REPLY_DELAY, function()
		if population.bodies[body.citizen.id] ~= body or not body.model.Parent or body.fight then
			return
		end
		playEvent:FireAllClients(body.model, answer.move)
		speechEvent:FireAllClients(body.model, answer.lines[lineRandom:NextInteger(1, #answer.lines)], answer.tone)
	end)
end

local function feelings(citizenId: string, player: Player): any
	local edge = relationships:get(citizenId, `player:{player.UserId}`)
	return { feeling = if edge then edge.feeling else 0, fear = if edge then edge.fear else 0 }
end

interactEvent.OnServerEvent:Connect(function(player: Player, model: any, event: any)
	if typeof(model) ~= "Instance" or not model:HasTag("Citizen") or not LINES[event] then
		return
	end
	local body = population.bodies[model:GetAttribute("CitizenId")]
	if not body or body.model ~= model then
		return
	end
	local before = feelings(body.citizen.id, player)
	if interact(player, body.citizen, event) and player.Character then
		local lines = LINES[event]
		speechEvent:FireAllClients(player.Character, lines[lineRandom:NextInteger(1, #lines)], event)
		reply(body, replyKind(event, before, feelings(body.citizen.id, player)))
	end
end)

-- While a player is focused on someone, they stop, turn to face them and
-- listen. The client says it's still focused every second.
local TALK_TIMEOUT = 2.5
local TALK_DISTANCE = 22
local TURN_SPEED = 6
local focusEvent = lifeShared:WaitForChild("Focus") :: RemoteEvent
local talking: { [any]: any } = {}

local function stopTalking(body: any)
	local talk = talking[body]
	talking[body] = nil
	body.talk = nil
	if body.model.Parent then
		body.model:SetAttribute("Talking", nil)
	end
	if not body.root.Parent or body.fight then
		return -- a fight has taken over
	end
	if body.corner then
		body.humanoid.WalkSpeed = body.walkSpeed or Config.WalkSpeed
		body.gait(body.walkSpeed or Config.WalkSpeed) -- Population sends them on their way
	elseif talk and talk.home and body.root.Anchored then
		game:GetService("TweenService"):Create(body.root, TweenInfo.new(0.6), { CFrame = talk.home }):Play()
	end
end

focusEvent.OnServerEvent:Connect(function(player: Player, model: any)
	for body, talk in talking do
		if talk.player == player and body.model ~= model then
			stopTalking(body)
		end
	end
	if typeof(model) ~= "Instance" or not model:HasTag("Citizen") then
		return
	end
	local body = population.bodies[model:GetAttribute("CitizenId")]
	if not body or body.model ~= model or body.fight then
		return
	end
	local talk = talking[body]
	if talk and talk.player ~= player then
		return -- already talking to someone else
	end
	if not talk then
		talk = { player = player, home = if body.root.Anchored then body.root.CFrame else nil }
		talking[body] = talk
		body.talk = talk
		if not body.root.Anchored then
			body.humanoid:MoveTo(body.root.Position)
			body.humanoid.WalkSpeed = 0
		end
		body.gait(0)
		model:SetAttribute("Talking", true)
	end
	talk.expires = os.clock() + TALK_TIMEOUT
end)

Players.PlayerRemoving:Connect(function(player)
	for body, talk in talking do
		if talk.player == player then
			stopTalking(body)
		end
	end
end)

game:GetService("RunService").Heartbeat:Connect(function(dt)
	local now = os.clock()
	for body, talk in talking do
		local root = talk.player.Character and talk.player.Character.PrimaryPart
		if
			not body.root.Parent
			or body.fight
			or population.bodies[body.citizen.id] ~= body
			or not root
			or now > talk.expires
			or (root.Position - body.root.Position).Magnitude > TALK_DISTANCE
		then
			stopTalking(body)
		else
			local dir = (root.Position - body.root.Position) * Vector3.new(1, 0, 1)
			if dir.Magnitude > 0.1 then
				local want = CFrame.lookAt(body.root.Position, body.root.Position + dir)
				body.root.CFrame = body.root.CFrame:Lerp(want, 1 - math.exp(-dt * TURN_SPEED))
			end
		end
	end
end)

-- Doors: see Server.Doors (walk up and push, or run into them).

population = Population.new(citizens, onInteract)
combat = Combat.new(population, {
	citizenHurt = happened,
	playerHurt = playerHurt,
	wasHit = function(body: any, player: Player)
		brains:wasHit(body, player)
	end,
	citizenVsCitizen = function(attacker: any, target: any, event: string)
		brains:citizenHit(attacker, target, event)
		if civilians and attacker.fight and (not attacker.fight.reported or event == "knockout") then
			attacker.fight.reported = true
			civilians:report(if event == "knockout" then "knockout" else "fight",
				(attacker.root.Position + target.root.Position) / 2, if event == "knockout" then 3 else 2, nil)
		end
	end,
})
brains = Brains.new(population, combat, function(citizenId: string, player: Player): number
	local edge = relationships:get(citizenId, `player:{player.UserId}`)
	return if edge then edge.fear else 0
end, relationships)
brains:start()
civilians = Civilians.new(population, relationships, {
	speak = function(model: Model, text: string, tone: string)
		speechEvent:FireAllClients(model, text, tone)
	end,
	play = function(model: Model, move: string)
		playEvent:FireAllClients(model, move)
	end,
})
population.steer = function(body: any, goal: Vector3): Vector3
	return civilians:steer(body, goal)
end
civilians:start()
if game:GetService("RunService"):IsStudio() then
	_G.Civilians = civilians
end
require(script.Parent.DevCommands).start({ population = population, combat = combat, brains = brains })
population:start()
Life.start(combat)
Factions.start()
Profile.start(relationships)
Doors.start()
Fixtures.start()
Saves.start(relationships) -- after Life, so a save lands on top of the starting values

while true do
	settleMoods()
	relationships:fadeFear(FEAR_FADE * task.wait(0.25))
end
