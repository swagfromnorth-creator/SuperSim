--!strict
-- Moves you have to unlock. Each is a player attribute, kept in the save; the
-- game gives one with Unlocks.give(player, "CloseDodge"). Nothing in the story
-- gives any yet. To test: F2, then `unlock closedodge`.
local Unlocks = {}

Unlocks.names = {
	"CloseDodge", -- dodging at the last moment slows time and makes your next hit stronger
}

function Unlocks.find(name: string): string?
	for _, known in Unlocks.names do
		if string.lower(known) == string.lower(name) then
			return known
		end
	end
	return nil
end

function Unlocks.has(player: Player, name: string): boolean
	return player:GetAttribute(name) == true
end

function Unlocks.give(player: Player, name: string, on: boolean?)
	assert(table.find(Unlocks.names, name), `no move called {name}`)
	player:SetAttribute(name, on ~= false)
end

return Unlocks
