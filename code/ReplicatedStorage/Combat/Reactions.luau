--!strict
-- How someone takes a hit. Three sizes:
--   1 flinch   the head snaps, but they can still swing
--   2 stumble  real steps the way they were knocked
--   3 reel     off balance and wide open
-- The size comes from the strike's power (Combat.Moves) and the state they're
-- in; the clip from which way they're knocked, compared with where they face.
-- PUSH matches the steps in the clips (ServerStorage.StreetMoves), so feet don't slide.

local Moves = require(script.Parent:WaitForChild("Moves"))

local Reactions = {}
Reactions.STUMBLE, Reactions.REEL = 1.5, 3 -- power needed
Reactions.PUSH = { { 0.4, 0.18 }, { 1, 0.3 }, { 2.2, 0.5 } } -- studs, seconds
Reactions.HURT = { { 0.5, 0.4, 0.7 }, { 0.6, 0.8, 0.5 }, { 1.05, 1.2, 0.4 } } -- staggered for, then slowed for, slowed to
Reactions.WALL_STUN = 0.35 -- longer, after slamming into something

-- groggy: 0..1, how full their stagger meter is. health: 0..1.
function Reactions.power(moveName: string?, boost: number, groggy: number, health: number, open: boolean): number
	local weight = Moves.weight(moveName)
	return (if weight then weight.power else 1.2) * math.sqrt(math.max(boost, 0.1))
		+ groggy * 0.9 + (if health < 0.3 then 0.5 else 0) + (if open then 0.4 else 0) -- open: caught mid-swing
		+ (math.random() - 0.5) * 0.5
end

function Reactions.size(power: number): number
	return if power >= Reactions.REEL then 3 elseif power >= Reactions.STUMBLE then 2 else 1
end

-- The way they go: away from you, and round with the hand that hit them.
function Reactions.way(toAttacker: Vector3, moveName: string?): Vector3
	local weight = Moves.weight(moveName)
	local away = -toAttacker
	return (away + away:Cross(Vector3.yAxis) * (if weight then weight.side else 0) * 0.5).Unit
end

-- look: where they face. way: where they're knocked. nil: no clip, only the bend.
function Reactions.clip(look: Vector3, way: Vector3, size: number, moveName: string?): string?
	local weight = Moves.weight(moveName)
	local along = look:Dot(way)
	if along < -0.6 then
		if size == 1 then
			return "StreetHitJab"
		elseif weight and weight.low and size == 2 then
			return "StreetHitGut"
		elseif size == 2 then
			return "StreetHitCross"
		end
		return if weight and weight.side < 0 then "StreetHitHookR" else "StreetHitHook"
	elseif size == 1 then
		return nil
	end
	local kind = if size == 3 then "Reel" else "Stumble"
	if along > 0.6 then
		return kind .. "Fore"
	end
	return kind .. (if look:Cross(Vector3.yAxis):Dot(way) > 0 then "Right" else "Left")
end

return Reactions
