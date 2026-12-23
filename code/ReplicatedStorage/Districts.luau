--!strict
-- The districts of the city, in lots (1 to 8 from west to east and north to
-- south). "turf" is who holds it when a server starts. Turf can change hands,
-- so ask Districts.turf(name) instead of reading it from this list.

export type District = { name: string, x: { number }, z: { number }, turf: string }

local CELL, GRID = 250, 8

local list: { District } = {
	{ name = "Campus", x = { 1, 3 }, z = { 1, 2 }, turf = "Neutral" },
	{ name = "Park", x = { 4, 5 }, z = { 1, 2 }, turf = "Neutral" },
	{ name = "The Heights", x = { 6, 8 }, z = { 1, 2 }, turf = "Neutral" },
	{ name = "Old Town", x = { 1, 4 }, z = { 3, 5 }, turf = "Neutral" },
	{ name = "Downtown", x = { 5, 6 }, z = { 3, 5 }, turf = "Heroes" },
	{ name = "Eastgate", x = { 7, 8 }, z = { 3, 5 }, turf = "Heroes" },
	{ name = "Factory Row", x = { 1, 4 }, z = { 6, 8 }, turf = "Villains" },
	{ name = "The Docks", x = { 5, 8 }, z = { 6, 8 }, turf = "Villains" },
}

local Districts = { list = list }

function Districts.at(position: Vector3): District?
	local x = math.floor(position.X / CELL) + GRID / 2 + 1
	local z = math.floor(position.Z / CELL) + GRID / 2 + 1
	for _, district in list do
		if x >= district.x[1] and x <= district.x[2] and z >= district.z[1] and z <= district.z[2] then
			return district
		end
	end
	return nil
end

-- "Neutral", "Heroes" or "Villains". The server changes it by setting this
-- attribute, and every player sees the change.
function Districts.turf(name: string): string
	local held = script:GetAttribute(string.gsub(name, " ", ""))
	if type(held) == "string" then
		return held
	end
	for _, district in list do
		if district.name == name then
			return district.turf
		end
	end
	return "Neutral"
end

return Districts
