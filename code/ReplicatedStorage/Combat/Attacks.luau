--!strict
-- Every strike's numbers, by name. Kept for the code that already uses it:
-- the real list is Combat.Moves, where new moves go.
local Moves = require(script.Parent.Moves)

local strikes: { [string]: any } = {}
for name, move in Moves.all do
	if move.kind == "strike" then
		strikes[name] = move
	end
end
return table.freeze(strikes) :: { [string]: { hit: number, free: number, damage: number, toPlayer: number, reach: number } }
