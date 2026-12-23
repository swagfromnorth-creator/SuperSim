--!strict
-- Heroes, villains and everyone in between. SHELL: the rules that the rest of
-- the game will build on, with the bigger systems marked "NEXT".
--
-- On each Player (saved, and visible to their screen):
--   Side     "Nobody" before their origin, then "Hero", "Villain" or "Neutral"
--   Origin   who put them in hospital: "Hero" or "Villain" ("" before)
--   Power    an id from ReplicatedStorage.Powers ("" before they wake up)
--   Loyalty  0..100, how much their side trusts them
--
-- Turf (who holds each district) lives in ReplicatedStorage.Districts, which
-- names sides "Heroes", "Villains" and "Neutral".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Saves = require(script.Parent.Saves)
local Unlocks = require(script.Parent.Unlocks)
local Districts = require(ReplicatedStorage:WaitForChild("Districts"))
local Powers = require(ReplicatedStorage:WaitForChild("Powers"))

local START_LOYALTY = 50

local Factions = {}

-- Fires (player, what) whenever someone's side, power or loyalty changes.
local changed = Instance.new("BindableEvent")
Factions.changed = changed.Event

local TURF_NAME = { Hero = "Heroes", Villain = "Villains", Neutral = "Neutral" }
local SIDE_OF_TURF = { Heroes = "Hero", Villains = "Villain", Neutral = "Neutral" }
local OPPOSITE = { Hero = "Villain", Villain = "Hero" }

function Factions.sideOf(player: Player): string
	local side = player:GetAttribute("Side")
	return if type(side) == "string" then side else "Nobody"
end

-- The origin story's end: whoever beat them decides their side. Beaten by a
-- villain, they become a hero; beaten by a hero, a villain.
function Factions.awaken(player: Player, beatenBy: string, power: string): boolean
	if Factions.sideOf(player) ~= "Nobody" or not OPPOSITE[beatenBy] or not Powers.get(power) then
		return false
	end
	player:SetAttribute("Origin", beatenBy)
	player:SetAttribute("Power", power)
	player:SetAttribute("Side", OPPOSITE[beatenBy])
	player:SetAttribute("Loyalty", START_LOYALTY)
	changed:Fire(player, "awakened")
	return true
end

-- NEXT: turning, defecting and going rogue. For now this just sets it.
function Factions.setSide(player: Player, side: string)
	if side == "Hero" or side == "Villain" or side == "Neutral" then
		player:SetAttribute("Side", side)
		changed:Fire(player, "side")
	end
end

function Factions.changeLoyalty(player: Player, amount: number)
	local loyalty = player:GetAttribute("Loyalty")
	player:SetAttribute("Loyalty", math.clamp((if type(loyalty) == "number" then loyalty else START_LOYALTY) + amount, 0, 100))
	changed:Fire(player, "loyalty")
end

function Factions.allies(a: Player, b: Player): boolean
	local side = Factions.sideOf(a)
	return (side == "Hero" or side == "Villain") and side == Factions.sideOf(b)
end

-- May one player attack another? NEXT: heroes who hit heroes get asked whose
-- side they're really on, instead of a fight just starting. Always true
-- until that conversation exists, so combat is unchanged for now.
function Factions.mayAttack(_attacker: Player, _target: Player): boolean
	return true
end

------------------------------------------------------------------------ turf

-- "Hero", "Villain" or "Neutral" for whoever holds the district here.
function Factions.turfAt(position: Vector3): (string, string?)
	local district = Districts.at(position)
	if not district then
		return "Neutral", nil
	end
	return SIDE_OF_TURF[Districts.turf(district.name)] or "Neutral", district.name
end

-- Hands a district to a side; every player's screen sees it at once.
-- NEXT: how turf is actually won and lost, and saving it per server.
function Factions.setTurf(districtName: string, side: string)
	local turf = TURF_NAME[side]
	assert(turf, `unknown side {side}`)
	ReplicatedStorage.Districts:SetAttribute(string.gsub(districtName, " ", ""), turf)
end

-- Is this player standing on their own side's turf, an enemy's, or neither?
function Factions.standing(player: Player): string
	local root = player.Character and player.Character.PrimaryPart
	if not root then
		return "Neutral"
	end
	local held = Factions.turfAt(root.Position)
	local side = Factions.sideOf(player)
	if held == "Neutral" or (side ~= "Hero" and side ~= "Villain") then
		return "Neutral"
	end
	return if held == side then "Home" else "Enemy"
end

----------------------------------------------------------------------- setup

local function newPlayer(player: Player)
	-- Starting values; a save loaded later replaces them.
	if player:GetAttribute("Side") == nil then
		player:SetAttribute("Side", "Nobody")
		player:SetAttribute("Origin", "")
		player:SetAttribute("Power", "")
		player:SetAttribute("Loyalty", START_LOYALTY)
	end
end

function Factions.start()
	Saves.keep("Side", "Origin", "Power", "Loyalty", table.unpack(Unlocks.names))
	Players.PlayerAdded:Connect(newPlayer)
	for _, player in Players:GetPlayers() do
		newPlayer(player)
	end
	if game:GetService("RunService"):IsStudio() then
		_G.Factions = Factions -- for testing from the command bar
	end
end

return Factions
