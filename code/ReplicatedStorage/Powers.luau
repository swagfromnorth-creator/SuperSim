--!strict
-- Every power a player can wake up with. Shared, so screens can show them.
--
-- SHELL: these entries are placeholders to test the system with. Replace
-- them with the real powers. Moves that need a power say so in Combat.Moves
-- (needs = { power = "Brute" }), so a power's moves live with the moves.
--
-- Fields:
--   name         shown to players
--   blurb        one line about it
--   placeholder  true until it's a real, designed power

export type Power = { id: string, name: string, blurb: string, placeholder: boolean? }

local LIST: { [string]: any } = {
	Brute = { name = "Brute", blurb = "Hits like a truck.", placeholder = true },
	Swift = { name = "Swift", blurb = "Faster than anyone on the street.", placeholder = true },
	Ironhide = { name = "Ironhide", blurb = "Shrugs off what would floor others.", placeholder = true },
}

local Powers = {}
local all: { [string]: Power } = {}
for id, power in LIST do
	power.id = id
	all[id] = table.freeze(power) :: Power
end
Powers.all = table.freeze(all)

function Powers.get(id: any): Power?
	return if type(id) == "string" then all[id] else nil
end

return Powers
