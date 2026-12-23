--!strict
-- A path is a rectangle of sidewalk walked forever. Where someone is can be
-- worked out from the clock, so citizens without a body need no updates.

export type Path = { corners: { Vector3 }, lengths: { number }, total: number, offset: number }

local GROUND = 0.6 -- top of the sidewalks

local Paths = {}

function Paths.make(random: Random, gridSize: number, cellSize: number): Path
	-- Most people circle one lot; some circle two and cross the road.
	local wide, deep = 1, 1
	local roll = random:NextNumber()
	if roll < 0.2 then
		wide = 2
	elseif roll < 0.4 then
		deep = 2
	end
	local middle = (gridSize + 1) / 2
	local x = (random:NextInteger(1, gridSize - wide + 1) + (wide - 1) / 2 - middle) * cellSize
	local z = (random:NextInteger(1, gridSize - deep + 1) + (deep - 1) / 2 - middle) * cellSize
	local inset = random:NextNumber(103, 108) -- between the buildings and the curb
	local hx = inset + (wide - 1) * cellSize / 2
	local hz = inset + (deep - 1) * cellSize / 2

	local corners = {
		Vector3.new(x - hx, GROUND, z - hz),
		Vector3.new(x + hx, GROUND, z - hz),
		Vector3.new(x + hx, GROUND, z + hz),
		Vector3.new(x - hx, GROUND, z + hz),
	}
	if random:NextNumber() < 0.5 then
		corners[2], corners[4] = corners[4], corners[2]
	end
	local lengths, total = {}, 0
	for i, corner in corners do
		lengths[i] = (corners[i % 4 + 1] - corner).Magnitude
		total += lengths[i]
	end
	return { corners = corners, lengths = lengths, total = total, offset = random:NextNumber(0, total) }
end

-- Position after walking this far, and the corner being walked towards.
function Paths.at(path: Path, walked: number): (Vector3, number)
	local left = (path.offset + walked) % path.total
	for i, length in path.lengths do
		if left <= length then
			local nextCorner = i % 4 + 1
			return path.corners[i]:Lerp(path.corners[nextCorner], left / length), nextCorner
		end
		left -= length
	end
	return path.corners[1], 2
end

-- The nearest place on their loop to step back onto, and the corner to walk
-- towards from there. Skips anywhere within avoidRadius of avoid (where
-- something bad happened) and anywhere allowed() says no to. nil: nowhere fits.
function Paths.rejoin(path: Path, position: Vector3, avoid: Vector3?, avoidRadius: number?, allowed: ((Vector3) -> boolean)?): (Vector3?, number?)
	local flat = Vector3.new(1, 0, 1)
	local best, bestCorner, close = nil, nil, math.huge
	for i, corner in path.corners do
		local nextCorner = i % 4 + 1
		local length = path.lengths[i]
		local steps = math.max(1, math.floor(length / 6))
		for s = 0, steps do
			local point = corner:Lerp(path.corners[nextCorner], s / steps)
			local away = ((point - position) * flat).Magnitude
			if away < close
				and (not avoid or ((point - avoid) * flat).Magnitude > (avoidRadius or 0))
				and (not allowed or allowed(point))
			then
				best, bestCorner, close = point, nextCorner, away
			end
		end
	end
	return best, bestCorner
end

-- Makes the clock agree with where a body really ended up.
function Paths.sync(path: Path, walked: number, position: Vector3, nextCorner: number)
	local from = (nextCorner - 2) % 4 + 1
	local done = path.lengths[from]
	local flat = Vector3.new(position.X, GROUND, position.Z)
	done -= math.min((path.corners[nextCorner] - flat).Magnitude, done)
	for i = 1, from - 1 do
		done += path.lengths[i]
	end
	path.offset = (done - walked) % path.total
end

return Paths
