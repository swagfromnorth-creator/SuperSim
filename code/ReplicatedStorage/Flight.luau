--!strict
-- Flight facts shared by every script that shows or drives flying.
-- The clips are made by ServerStorage.FlightMoves.

local Flight = {}

-- Degrees the body tips forward while a clip plays. Clips are posed upright.
Flight.TILT = {
	FlyCruise = 72,
	FlyBoost = 84,
	FlyBrake = 12,
	FlyBurst = 78,
	FlyBump = 40,
} :: { [string]: number }

-- Where the carried person's root sits, seen from the flyer's Right Arm, so
-- they follow the arm through the wind-up and throw. Worked out from the
-- arm in FlyCarry and the collar on their chest.
local arm = CFrame.new(1, 0.5, 0) * CFrame.fromEulerAnglesYXZ(math.rad(80), math.rad(18), 0) * CFrame.new(0.5, -0.5, 0)
local hand = (arm * CFrame.new(0, -1, 0)).Position
local victim = CFrame.new(hand - Vector3.new(0, 0.8, 0.5)) * CFrame.Angles(0, math.pi, 0)
Flight.CARRY = arm:ToObjectSpace(victim)

-- Where they stand, seen from the flyer, at the moment of a grab.
Flight.GRAB_FROM = CFrame.new(victim.Position.X, 0, victim.Position.Z) * victim.Rotation

-- Handling. Speeds are studs per second; the "grip" numbers are how quickly
-- you reach the speed you're asking for (lower = heavier).
Flight.CRUISE = 40
Flight.CLIMB = 26
Flight.DROP = 75 -- coming down after asking to land from high up
Flight.ACCEL = 2.0
Flight.DRIFT = 1.4 -- slowing when you let go
Flight.HARD_LANDING = 38 -- downward speed that makes it a hard one
Flight.CEILING = 600

Flight.BOOST = 110
Flight.BOOST_ACCEL = 1.6
Flight.SMASH_SPEED = 70 -- faster than this breaks walls; slower bounces off
Flight.SMASH_RADIUS = 4.5
Flight.SMASH_KEEPS = 0.9 -- how much speed survives each wall
Flight.BUMP_SPEED = 30 -- slower than this just stops against things

return Flight
