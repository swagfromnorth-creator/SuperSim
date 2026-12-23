--!nonstrict
-- The dev command bar's commands (client: DevBar, opened with F2). Studio only:
-- Main never starts this in a published game.
--
-- To add one: add({ name, args, help, run }). args is what Tab offers for each
-- word: "who", "move", "clip", "place", "sound", "stat", "cmd", "onoff", "unlock" or "number". run
-- gets the player and the words, and returns what to print. error("...", 0)
-- prints in red.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Clock = require(script.Parent.Clock)
local Config = require(script.Parent.Config)
local Stats = require(script.Parent.Stats)
local Unlocks = require(script.Parent.Unlocks)
local Profile = require(script.Parent.Profile)
local shared = ReplicatedStorage:WaitForChild("Combat")
local Attacks = require(shared:WaitForChild("Attacks"))

local Dev = {}
local commands, order = {}, {}
local population, combat, brains
local made = {} -- citizens put here by a command, and the courage they had
local crowd = Config.BodiesPerPlayer

local function add(command)
	commands[command.name] = command
	table.insert(order, command.name)
end
local function fail(text)
	error(text, 0)
end

local function rootOf(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root or fail("You have no character right now")
end
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function number(word, name, least, most)
	local value = tonumber(word)
	if not value or value ~= value then
		fail(`{name} needs to be a number`)
	end
	return math.clamp(value, least, most)
end

-- Citizens by distance from you.
local function near(player)
	local from, list = rootOf(player).Position, {}
	for _, body in population.bodies do
		if body.root.Parent then
			table.insert(list, body)
		end
	end
	table.sort(list, function(a, b)
		return (a.root.Position - from).Magnitude < (b.root.Position - from).Magnitude
	end)
	return list
end

-- "near" (or nothing), "all" (within 60 studs), "made" (from spawn and fight), or a name.
local function who(player, words, from)
	local text = string.lower(table.concat(words, " ", from))
	local list = near(player)
	if text == "" or text == "near" then
		return { list[1] or fail("Nobody is around") }
	end
	local found = {}
	for _, body in list do
		if text == "all" then
			if (body.root.Position - rootOf(player).Position).Magnitude < 60 then
				table.insert(found, body)
			end
		elseif text == "made" then
			if made[body.citizen] then
				table.insert(found, body)
			end
		elseif string.find(string.lower(body.citizen.name), text, 1, true) then
			return { body }
		end
	end
	return if #found > 0 then found else fail(`Nobody nearby called "{text}"`)
end

local function names(bodies)
	return if #bodies == 1 then bodies[1].citizen.name else `{#bodies} people`
end

-- New people in front of you, standing in a row.
local function bring(player, amount, away)
	local root = rootOf(player)
	local ahead = flat(root.CFrame.LookVector).Unit
	local side = ahead:Cross(Vector3.yAxis)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local bodies = {}
	for _, citizen in population.citizens do
		if #bodies >= amount then
			break
		end
		if not population.bodies[citizen.id] and (citizen.status or "Alive") == "Alive" and not citizen.injured then
			local at = root.Position + ahead * away + side * (#bodies - (amount - 1) / 2) * 3.5
			local ground = workspace:Raycast(at + Vector3.yAxis * 2, -Vector3.yAxis * 30, params)
			local feet = if ground then ground.Position else at - Vector3.yAxis * 3
			population:_spawn(citizen, CFrame.lookAlong(feet, -ahead), nil)
			local body = population.bodies[citizen.id]
			if body then
				made[citizen] = { courage = citizen.courage }
				table.insert(bodies, body)
			end
		end
	end
	if #bodies == 0 then
		fail("Nobody is free to bring here")
	end
	return bodies
end

local function wake(body)
	local fight = combat:engage(body)
	local dead = fight.dead
	fight.dead = false
	fight.health, body.citizen.health = 100, 100
	body.model:SetAttribute("Health", 100)
	body.citizen.injured = false
	body.model:SetAttribute("Injured", false)
	if dead or body.citizen.status == "Knocked" then
		body.citizen.status = "Knocked"
		body.model:SetAttribute("LifeState", "Knocked")
		combat:_lieDown(body, fight, 0)
	elseif not fight.mode then
		combat:calm(body)
	end
end

---------------------------------------------------------------- the commands
add({ name = "help", args = { "cmd" }, help = "every command, or one of them", run = function(_, words)
	local one = words[1] and commands[string.lower(words[1])]
	local lines = {}
	for _, name in if one then { one.name } else order do
		local c = commands[name]
		table.insert(lines, `{c.name} {c.usage or ""}  -  {c.help}`)
	end
	return table.concat(lines, "\n")
end })

add({ name = "spawn", usage = "[how many]", args = { "number" }, help = "people standing in front of you (up to 8)", run = function(player, words)
	return `Brought {names(bring(player, number(words[1] or 1, "How many", 1, 8), 6))}`
end })
add({ name = "fight", usage = "[how many]", args = { "number" }, help = "people who fight you and don't run", run = function(player, words)
	local bodies = bring(player, number(words[1] or 1, "How many", 1, 8), 8)
	for _, body in bodies do
		body.citizen.courage = 1000 -- never loses their nerve
		brains:_start(body, player, "fight")
	end
	return `{names(bodies)} against you`
end })
add({ name = "brawl", usage = "[pairs]", args = { "number" }, help = "people who fight each other", run = function(player, words)
	local bodies = bring(player, number(words[1] or 1, "Pairs", 1, 4) * 2, 10)
	for i = 1, #bodies - 1, 2 do
		brains:_startBrawl(bodies[i], bodies[i + 1])
	end
	return `{#bodies // 2} fight(s) started`
end })
add({ name = "clear", help = "removes everyone spawn, fight and brawl brought", run = function()
	local count = 0
	for citizen, before in made do
		citizen.courage = before.courage
		citizen.status, citizen.health, citizen.injured, citizen.wakeAt = "Alive", 100, false, nil
		if population.bodies[citizen.id] then
			population:_remove(citizen.id)
			count += 1
		end
	end
	table.clear(made)
	return `Removed {count}`
end })

add({ name = "knock", usage = "[who]", args = { "who" }, help = "knocks them out", run = function(player, words)
	local bodies = who(player, words, 1)
	for _, body in bodies do
		local fight = combat:engage(body)
		if not fight.dead and body.citizen.status ~= "Knocked" then
			fight.health, body.citizen.health = 0, 0
			body.model:SetAttribute("Health", 0)
			combat:_knock(body, fight, flat(body.root.Position - rootOf(player).Position).Unit, "StreetCross", 1)
		end
	end
	return `Knocked {names(bodies)}`
end })
add({ name = "kill", usage = "[who]", args = { "who" }, help = "kills them", run = function(player, words)
	local bodies = who(player, words, 1)
	for _, body in bodies do
		local fight = combat:engage(body)
		if not fight.dead then
			if body.citizen.status ~= "Knocked" then
				combat:_knock(body, fight, flat(body.root.Position - rootOf(player).Position).Unit, "StreetCross", 1)
			end
			combat:_die(body, fight)
		end
	end
	return `Killed {names(bodies)}`
end })
add({ name = "revive", usage = "[who]", args = { "who" }, help = "back to alive, on their feet, full health", run = function(player, words)
	local bodies = who(player, words, 1)
	for _, body in bodies do
		wake(body)
	end
	return `Revived {names(bodies)}`
end })
add({ name = "state", usage = "[who]", args = { "who" }, help = "alive, knocked or dead, and their health", run = function(player, words)
	local lines = {}
	for _, body in who(player, words, 1) do
		local fight = body.fight
		table.insert(lines, `{body.citizen.name}: {body.model:GetAttribute("LifeState")}, health {body.model:GetAttribute("Health")}`
			.. (if body.citizen.injured then ", injured" else "") .. (if fight and fight.mode then `, {fight.mode}` else ""))
	end
	return table.concat(lines, "\n")
end })
add({ name = "health", usage = "<number> [who]", args = { "number", "who" }, help = "sets their health (1 to 100)", run = function(player, words)
	local value = number(words[1], "Health", 1, 100)
	local bodies = who(player, words, 2)
	for _, body in bodies do
		if (body.citizen.status or "Alive") ~= "Alive" then
			fail(`{body.citizen.name} is on the floor: use revive`)
		end
		body.citizen.health = value
		body.model:SetAttribute("Health", value)
		if body.fight then
			body.fight.health = value
		end
	end
	return `{names(bodies)}: health {value}`
end })
add({ name = "hit", usage = "<move> [who]", args = { "move", "who" }, help = "hits them with a move, as if you threw it", run = function(player, words)
	local found
	for name in Attacks do
		if string.lower(name) == string.lower(words[1] or "") then
			found = name
		end
	end
	if not found then
		fail("Which move? Press Tab for the list")
	end
	local bodies = who(player, words, 2)
	for _, body in bodies do
		if (found == "Stomp") ~= (body.citizen.status == "Knocked" or body.citizen.status == "Dead") then
			fail("Stomp is for people on the floor, everything else is for people standing")
		end
		combat:_hurtCitizen(player, rootOf(player), body, Attacks[found].damage * Stats.force(player), found)
	end
	return `{found} on {names(bodies)}`
end })
add({ name = "anim", usage = "<clip> [who]", args = { "clip", "who" }, help = "plays any animation (who can be me)", run = function(player, words)
	for _, clip in ReplicatedStorage.Animations:GetChildren() do
		if string.lower(clip.Name) == string.lower(words[1] or "") then
			local models = {}
			if words[2] == "me" then
				models = { player.Character }
			else
				for _, body in who(player, words, 2) do
					table.insert(models, body.model)
				end
			end
			for _, model in models do
				shared.Play:FireAllClients(model, clip.Name)
			end
			return `Playing {clip.Name}`
		end
	end
	return fail("Which animation? Press Tab for the list")
end })

add({ name = "passive", usage = "on|off", args = { "onoff" }, help = "people you hit don't fight back or run", run = function(_, words)
	local on = words[1] ~= "off"
	brains.wasHit = if on then function() end else nil
	brains.saw = if on then function() end else nil
	return `Passive {if on then "on" else "off"}`
end })
add({ name = "crowd", usage = "<0 to 40>|off", args = { "number" }, help = "how many people walk the streets (off: back to normal)", run = function(_, words)
	Config.BodiesPerPlayer = if words[1] == "off" then crowd else number(words[1], "Crowd", 0, 40)
	return `Crowd {Config.BodiesPerPlayer}. People in view leave once you look away`
end })

add({ name = "sound", usage = "<group> [number]", args = { "sound", "number" }, help = "plays a sound to choose from (no number: all of them, one by one)", run = function(_, words)
	local picks = game:GetService("ServerStorage"):FindFirstChild("SoundPicks") or fail("ServerStorage.SoundPicks is gone")
	local group
	for _, folder in picks:GetChildren() do
		if string.lower(folder.Name) == string.lower(words[1] or "") then
			group = folder
		end
	end
	if not group then
		fail("Which group? Press Tab for the list")
	end
	local from, to = 1, #group:GetChildren()
	if words[2] then
		from = math.floor(number(words[2], "Which one", 1, to))
		to = from
	end
	local service = game:GetService("SoundService")
	for _, old in service:GetChildren() do
		if old.Name == "DevSound" then
			old:Destroy()
		end
	end
	local wait = 0
	for i = from, to do
		local sound = group[tostring(i)]:Clone()
		sound.Name = "DevSound"
		sound.Parent = service
		task.delay(wait, function()
			if sound.Parent then
				sound.TimePosition = sound:GetAttribute("Start") or 0
				sound:Play()
				task.delay(10, sound.Destroy, sound)
			end
		end)
		wait += 2.5
	end
	return if from == to then `{group.Name} {from}` else `{group.Name} 1 to {to}, one every 2.5 seconds`
end })

local gods = {}
local function shield(player)
	local character = player.Character
	local old = character and character:FindFirstChild("DevGod")
	if old then
		old:Destroy()
	end
	if character and gods[player] then
		local field = Instance.new("ForceField")
		field.Name, field.Visible = "DevGod", false
		field.Parent = character
	end
end
add({ name = "god", usage = "on|off", args = { "onoff" }, help = "nobody can hurt you", run = function(player, words)
	gods[player] = words[1] ~= "off" or nil
	shield(player)
	return `God {if gods[player] then "on" else "off"}`
end })
add({ name = "unlock", usage = "<move> [off]", args = { "unlock", "onoff" }, help = "give yourself a move that has to be unlocked", run = function(player, words)
	local name = Unlocks.find(words[1] or "") or fail("Which move? Press Tab for the list")
	Unlocks.give(player, name, words[2] ~= "off")
	return `{name} {if Unlocks.has(player, name) then "unlocked" else "locked"}`
end })
add({ name = "profile", usage = "[0 to 100 | lock | warn | reset]", args = { "number" }, help = "your hero profile: show it or set it", run = function(player, words)
	if words[1] == "lock" or words[1] == "warn" or words[1] == "reset" then
		Profile[words[1]](player)
	elseif words[1] then
		Profile.set(player, number(words[1], "Score", 0, 100))
	end
	return `Level {player:GetAttribute("ProfileLevel")}, score {player:GetAttribute("ProfileScore")}, warnings {player:GetAttribute("ProfileWarnings")}, killed {player:GetAttribute("ProfileKills") or 0}`
end })
add({ name = "tool", help = "takes out the Demolisher, or puts it away", run = function(player)
	local character = player.Character or fail("You have no character right now")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if character:FindFirstChild("Demolisher") then
		humanoid:UnequipTools()
		return "Demolisher away"
	end
	humanoid:EquipTool(player.Backpack:FindFirstChild("Demolisher") or fail("You don't have the Demolisher"))
	return "Demolisher out"
end })
add({ name = "heal", help = "your health back to full", run = function(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid") or fail("You have no character right now")
	humanoid.Health = humanoid.MaxHealth
	return `Health {math.floor(humanoid.Health)}`
end })
add({ name = "stat", usage = "<stat|all> <10 to 100>", args = { "stat", "number" }, help = "your strength, stamina or toughness", run = function(player, words)
	local value = number(words[2], "The stat", Stats.START, Stats.MOST)
	local set = {}
	for _, name in Stats.names do
		if words[1] == "all" or string.lower(name) == string.lower(words[1] or "") then
			player:SetAttribute(name, value)
			table.insert(set, name)
		end
	end
	return if #set > 0 then `{table.concat(set, ", ")}: {value}` else fail("Which stat? Strength, Stamina, Toughness or all")
end })
add({ name = "money", usage = "<amount>", args = { "number" }, help = "sets your money", run = function(player, words)
	player:SetAttribute("Money", math.floor(number(words[1], "Money", 0, 1e9)))
	return `Money ${player:GetAttribute("Money")}`
end })
add({ name = "time", usage = "<hour>", args = { "number" }, help = "sets the clock, 0 to 24", run = function(_, words)
	Clock.set(number(words[1], "The hour", 0, 24))
	return string.format("It's %02d:%02d", math.floor(Clock.hour()), math.floor(Clock.hour() % 1 * 60))
end })

local function places()
	local list = {}
	for _, interior in population.interiors do
		-- On the street side of the door.
		local door = interior.door.Position
		local inside = interior.guests[1] or interior.staff[1]
		local out = if inside then flat(door - inside.Position) else Vector3.zAxis
		list[interior.placeId] = door + (if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis) * 7
	end
	for _, part in CollectionService:GetTagged("Marker") do
		if part:GetAttribute("Kind") == "Area" and part:GetAttribute("Name") and part:IsDescendantOf(workspace) and not part:GetAttribute("Inside") then
			list[part:GetAttribute("Name")] = list[part:GetAttribute("Name")] or part.Position
		end
	end
	return list
end
add({ name = "tp", usage = "<place> or <x> <y> <z>", args = { "place" }, help = "takes you there", run = function(player, words)
	local goal, name = nil, table.concat(words, " ")
	if #words == 3 and tonumber(words[1]) and tonumber(words[2]) and tonumber(words[3]) then
		goal = Vector3.new(tonumber(words[1]), tonumber(words[2]), tonumber(words[3]))
	else
		for place, position in places() do
			if name ~= "" and string.find(string.lower(place), string.lower(name), 1, true) then
				goal, name = position, place
				break
			end
		end
	end
	if not goal then
		fail("Where? Press Tab for the list")
	end
	local ground = workspace:Raycast(goal + Vector3.yAxis * 3, -Vector3.yAxis * 200)
	rootOf(player).AssemblyLinearVelocity = Vector3.zero
	player.Character:PivotTo(CFrame.new(if ground then ground.Position + Vector3.yAxis * 4.5 else goal))
	return `At {name}`
end })

---------------------------------------------------------------- the bar
-- What Tab can offer. People change, so it's asked for each time the bar opens.
local function words(player)
	local list = { who = { "near", "all", "made" }, move = {}, clip = {}, place = {}, sound = {}, stat = { "all" }, cmd = order, onoff = { "on", "off" }, unlock = {}, number = {} }
	for _, name in Unlocks.names do
		table.insert(list.unlock, string.lower(name))
	end
	if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
		for i, body in near(player) do
			if i <= 12 then
				table.insert(list.who, body.citizen.name)
			end
		end
	end
	for name in Attacks do
		table.insert(list.move, name)
	end
	for _, clip in game:GetService("ServerStorage").Animations:GetChildren() do
		table.insert(list.clip, clip.Name)
	end
	for place in places() do
		table.insert(list.place, place)
	end
	local picks = game:GetService("ServerStorage"):FindFirstChild("SoundPicks")
	for _, group in if picks then picks:GetChildren() else {} do
		table.insert(list.sound, group.Name)
	end
	for _, name in Stats.names do
		table.insert(list.stat, string.lower(name))
	end
	for _, name in { "move", "clip", "place", "sound" } do
		table.sort(list[name])
	end
	local info = {}
	for _, name in order do
		local c = commands[name]
		table.insert(info, { name = name, usage = c.usage or "", help = c.help, args = c.args or {} })
	end
	return { commands = info, words = list }
end

function Dev.run(player, line)
	local parts = {}
	for word in string.gmatch(line, "%S+") do
		table.insert(parts, word)
	end
	local command = commands[string.lower(table.remove(parts, 1) or "")]
	if not command then
		return false, "No such command. Type help"
	end
	local ok, answer = pcall(command.run, player, parts)
	return ok, tostring(answer)
end

function Dev.start(parts)
	population, combat, brains = parts.population, parts.combat, parts.brains
	task.spawn(function() require(game:GetService("ServerStorage").ClipStore).check() end) -- are the players' clips up to date?
	local remote = Instance.new("RemoteFunction")
	remote.Name = "DevCommand"
	remote.OnServerInvoke = function(player, line)
		if not require(game.ReplicatedStorage.GameModeSettings).testing() then
			return false, "Testing mode is off"
		end
		if type(line) == "string" and #line > 256 then return false, "Command too long" end
		if line == nil then
			return words(player)
		end
		if type(line) ~= "string" then
			return false, "?"
		end
		return Dev.run(player, line)
	end
	remote.Parent = ReplicatedStorage
	local function watch(player)
		player.CharacterAdded:Connect(function()
			task.defer(shield, player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return Dev
