--!strict
-- How each hand prop (ServerStorage.Props) sits in a hand. "at" is the prop's
-- Grip point in the arm's space: the arm's end is (0, -1, 0); -Y runs down the
-- arm to the fingers, -Z is the arm's front (up, when the arm points forward).
-- Tools (knife, spatula) carry on from the arm, so they reach the work.

local function frame(x: Vector3, y: Vector3): CFrame
	return CFrame.fromMatrix(Vector3.zero, x, y)
end
local END = CFrame.new(0, -1, 0)
local DOWN = Vector3.new(0, -1, 0) -- along the arm, away from the shoulder
local FRONT = Vector3.new(0, 0, -1) -- the arm's front face
local SIDE = Vector3.new(1, 0, 0)

-- Lies flat on the palm when the arm points forward (Y is the prop's thin side).
local FLAT_ON_PALM = END * CFrame.new(0, 0.15, -0.55) * frame(SIDE, FRONT)
-- Lies flat, thin side X (plates are discs turned on their side).
local DISC_ON_PALM = END * CFrame.new(0, 0.2, -0.55) * frame(FRONT, SIDE)
-- In the fist, sticking out past the fingers (long side X).
local TOOL = END * CFrame.new(0, 0.1, 0) * frame(DOWN, FRONT)
-- Upright in the fist when the arm hangs (bags, bottles stood up).
local HANG = END * CFrame.new(0, 0.15, 0)

return {
	-- Flat in front of the belly, both hands under the rim (LCarryFront / LCarryTray).
	Tray = { arm = "Torso", at = CFrame.new(0, -0.55, -1.55) },
	PlateFood = { arm = "Torso", at = CFrame.new(0, -0.5, -1.4) * CFrame.Angles(0, 0, math.pi / 2) },
	PlateEmpty = { arm = "Torso", at = CFrame.new(0, -0.5, -1.4) * CFrame.Angles(0, 0, math.pi / 2) },
	Mug = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, -0.1) * frame(FRONT, DOWN) },
	CoffeePot = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, 0) * frame(FRONT, DOWN) },
	CoffeeCup = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, -0.1) * frame(FRONT, DOWN) },
	WaterBottle = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, 0) * frame(DOWN, FRONT) },
	Pan = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, 0) * frame(FRONT, DOWN) },
	Spatula = { arm = "Right Arm", at = TOOL },
	Knife = { arm = "Right Arm", at = TOOL },
	Pencil = { arm = "Right Arm", at = TOOL },
	Rag = { arm = "Right Arm", at = END * CFrame.new(0, 0.3, 0.05) * frame(SIDE, FRONT) },
	Notepad = { arm = "Left Arm", at = FLAT_ON_PALM },
	-- screen turned to the face (tilt found by measuring the pose, see PoseSheet notes)
	Phone = { arm = "Right Arm", at = END * CFrame.new(-0.25, 0.05, -0.55) * frame(SIDE, FRONT) * CFrame.Angles(math.rad(-35), 0, 0) * CFrame.Angles(math.rad(80), 0, math.rad(30)) },
	-- tipped toward the face, like the phone
	Clipboard = { arm = "Left Arm", at = END * CFrame.new(0, 0.1, -0.45) * frame(SIDE, FRONT) * CFrame.Angles(math.rad(45), 0, 0) * CFrame.Angles(0, 0, math.rad(-40)) },
	Cash = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, -0.3) * frame(SIDE, FRONT) },
	ShopBag = { arm = "Right Arm", at = HANG },
	WorkBag = { arm = "Right Arm", at = HANG },
	Bucket = { arm = "Right Arm", at = HANG },
	-- Against the chest, between both hands (LCarryBox / LLiftBox put the hands on its sides).
	StockBox = { arm = "Torso", at = CFrame.new(0, -0.3, -1.25) },
	-- Shaft runs on along the arm, the head toward the floor, tipped 25 degrees past the arm
	-- (an arm swung 60 forward holds it 35 off the vertical, head on the floor ahead).
	Mop = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, 0) * CFrame.Angles(math.rad(-25), 0, 0) },
	Broom = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, 0) * CFrame.Angles(math.rad(-25), 0, 0) },
	WetFloorSign = { arm = "Right Arm", at = HANG },
	Dumbbell = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, 0) * frame(FRONT, SIDE) },
	Towel = { arm = "Left Arm", at = HANG },
	JumpRope = { arm = "Right Arm", at = END * CFrame.new(0, 0.1, 0) * frame(SIDE, FRONT) },
	-- the right fist on its right edge, the page standing up toward the reader's face
	Newspaper = { arm = "Right Arm", at = END * CFrame.new(-0.7, 0.1, -0.25) * frame(SIDE, FRONT) * CFrame.Angles(math.rad(65), 0, 0) * CFrame.Angles(math.rad(-40), 0, math.rad(30)) },
	-- Shop goods and drinks: upright in the palm (up when the arm reaches forward).
	Item = { arm = "Right Arm", at = END * CFrame.new(0, 0.15, -0.68) * frame(SIDE, FRONT) },
	Cigarette = { arm = "Right Arm", at = TOOL },
}
