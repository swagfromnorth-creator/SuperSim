--!strict
-- Keeps each player's progress between visits.
--
-- What is saved: every player attribute listed with Saves.keep (stats, money,
-- day, and later their side and power), plus how they and the city's people
-- feel about each other (Relationships.export).
--
-- Safety:
--  * A profile is locked to one server while someone plays, so two servers
--    can never overwrite each other.
--  * If loading fails, nothing is ever saved for that visit, so a bad moment
--    on Roblox's side cannot wipe anyone's progress.
--  * Studio playtests use a separate store, so testing never touches real
--    players' saves.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- SAVING IS OFF for now (2026-12-22): every visit starts from nothing and nothing
-- is written. Set this to true to save again. The store names below end in _2, so
-- what was saved before the switch never comes back.
local SAVING = false

local VERSION = 1
local AUTOSAVE_EVERY = 120
local LOCK_EXPIRES = 15 * 60 -- a crashed server's lock is ignored after this
local LOAD_TRIES = 5

local Saves = {}

local store: DataStore? = nil
local relationships: any = nil
local kept: { [string]: boolean } = {}
local loaded: { [Player]: boolean } = {}
local onLoaded: { (Player, boolean) -> () } = {}
local serverId = if game.JobId ~= "" then game.JobId else "studio"

-- Any module can ask for a player attribute to be saved.
function Saves.keep(...: string)
	for _, name in { ... } do
		kept[name] = true
	end
end

-- Runs once a player's save has been applied (fresh = first visit ever).
function Saves.whenLoaded(run: (Player, boolean) -> ())
	table.insert(onLoaded, run)
	for player in loaded do
		task.spawn(run, player, false)
	end
end

function Saves.isLoaded(player: Player): boolean
	return loaded[player] == true
end

local function key(player: Player): string
	return `player_{player.UserId}`
end

local function snapshot(player: Player): any
	local attributes = {}
	for name in kept do
		local value = player:GetAttribute(name)
		if type(value) == "number" or type(value) == "string" or type(value) == "boolean" then
			attributes[name] = value
		end
	end
	return {
		version = VERSION,
		attributes = attributes,
		relationships = if relationships then relationships:export(`player:{player.UserId}`) else nil,
		savedAt = os.time(),
	}
end

local function update(player: Player, change: (any) -> any): (boolean, any)
	if not store then
		return false, "no store"
	end
	return pcall(function()
		return (store :: DataStore):UpdateAsync(key(player), change)
	end)
end

local function load(player: Player)
	local data, fresh = nil, false
	if not SAVING then
		data = { version = VERSION, attributes = {}, new = true }
	end
	for try = 1, if SAVING then LOAD_TRIES else 0 do
		local lockedElsewhere = false
		local ok, result = update(player, function(saved: any)
			saved = if type(saved) == "table" then saved else nil
			local lock = saved and saved.lock
			if lock and lock.server ~= serverId and os.time() - (lock.at or 0) < LOCK_EXPIRES then
				lockedElsewhere = true
				return nil -- leave it alone, try again in a moment
			end
			saved = saved or { version = VERSION, attributes = {}, new = true }
			saved.lock = { server = serverId, at = os.time() }
			return saved
		end)
		if ok and not lockedElsewhere then
			data = result
			break
		end
		if not player.Parent then
			return
		end
		warn(`[Saves] couldn't load {player.Name} (try {try}):`, if ok then "open on another server" else result)
		task.wait(try * 2)
	end
	if not player.Parent then
		return
	end
	if not data then
		-- Play on with a fresh start, but never save over what they have.
		player:SetAttribute("SaveFailed", true)
		warn(`[Saves] {player.Name} is playing without saving this visit`)
		return
	end
	fresh = data.new == true
	for name, value in data.attributes or {} do
		if kept[name] then
			player:SetAttribute(name, value)
		end
	end
	if relationships and data.relationships then
		relationships:import(`player:{player.UserId}`, data.relationships)
	end
	loaded[player] = true
	player:SetAttribute("Loaded", true)
	for _, run in onLoaded do
		task.spawn(run, player, fresh)
	end
end

-- release: let go of the lock too (they left, or the server is closing).
local function save(player: Player, release: boolean): boolean
	if not SAVING or not loaded[player] then
		return false
	end
	local fresh = snapshot(player)
	local ok, problem = update(player, function(saved: any)
		local lock = type(saved) == "table" and saved.lock
		if lock and lock.server ~= serverId then
			return nil -- another server has taken over; it has the newer copy
		end
		if not release then
			fresh.lock = { server = serverId, at = os.time() }
		end
		return fresh
	end)
	if not ok then
		warn(`[Saves] couldn't save {player.Name}:`, problem)
	end
	return ok
end
Saves.save = save

local function leave(player: Player)
	save(player, true)
	loaded[player] = nil
	if relationships then
		relationships:forget(`player:{player.UserId}`)
	end
end

function Saves.start(theRelationships: any)
	relationships = theRelationships
	local name = if RunService:IsStudio() then "PlayerSave_Studio_2" elseif require(game.ReplicatedStorage.GameModeSettings).testing() then "PlayerSave_LiveTest_2" else "PlayerSave_2"
	local ok, result = true, nil
	if SAVING then
		ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, name)
	end
	if ok then
		store = result
	else
		warn("[Saves] saving is off:", result)
	end

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(leave)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_EVERY)
			for player in loaded do
				task.spawn(save, player, false)
			end
		end
	end)

	game:BindToClose(function()
		local waiting = 0
		for player in loaded do
			waiting += 1
			task.spawn(function()
				save(player, true)
				waiting -= 1
			end)
		end
		local deadline = os.clock() + 25
		while waiting > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return Saves
