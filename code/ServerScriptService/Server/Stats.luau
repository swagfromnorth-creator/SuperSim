--!strict
-- A player's civilian body: numbers from 10 (a nobody) to 100, kept as
-- attributes on the Player so their screen can show them. Not saved yet.

local Stats = {}

Stats.START, Stats.MOST = 10, 100
Stats.names = { "Strength", "Stamina", "Toughness" }

function Stats.get(player: Player, name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else Stats.START
end

-- 0 for a nobody, 1 for someone who is done training.
local function grown(player: Player, name: string): number
	return (Stats.get(player, name) - Stats.START) / (Stats.MOST - Stats.START)
end

-- How much harder their punches land.
function Stats.force(who: any): number
	return if typeof(who) == "Instance" then 1 + grown(who, "Strength") else 1
end

-- How much more each button press does in a fight on the floor.
function Stats.struggle(who: any): number
	return if typeof(who) == "Instance" then 1 + 0.6 * grown(who, "Stamina") else 1
end

function Stats.health(player: Player): number
	return math.round(100 + 100 * grown(player, "Toughness"))
end

-- Gets slower the better they are. Returns how much it really went up.
function Stats.train(player: Player, name: string, amount: number): number
	local before = Stats.get(player, name)
	local after = math.min(before + amount * (1.1 - before / Stats.MOST), Stats.MOST)
	player:SetAttribute(name, after)
	return after - before
end

return Stats
