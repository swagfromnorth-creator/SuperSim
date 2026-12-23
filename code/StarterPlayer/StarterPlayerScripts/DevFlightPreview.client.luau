--!strict
-- DEV TEST ONLY: press P in a Studio playtest to see every flight clip played
-- by copies of your character. Press P again to clear. Delete this script to
-- remove it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

if not RunService:IsStudio() then
	return
end

local MoveTracks = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("MoveTracks"))
local Flight = require(ReplicatedStorage:WaitForChild("Flight"))
local player = Players.LocalPlayer

local folder: Folder? = nil

local function clone(name: string, cf: CFrame, anchored: boolean): (Model, Humanoid)
	local character = player.Character :: Model
	character.Archivable = true
	local model = character:Clone()
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("BillboardGui") or item:IsA("ProximityPrompt") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = false
			item.CanCollide = false
			item.CanQuery = false
			item.Massless = true
		end
	end
	model.Name = name
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = anchored
	model.PrimaryPart = root
	root.CFrame = cf
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	model.Parent = folder
	return model, humanoid
end

local function label(model: Model, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 24)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	gui.AlwaysOnTop = true
	gui.Adornee = model.PrimaryPart
	local words = Instance.new("TextLabel")
	words.Size = UDim2.fromScale(1, 1)
	words.BackgroundColor3 = Color3.new(0, 0, 0)
	words.BackgroundTransparency = 0.3
	words.TextColor3 = Color3.new(1, 1, 1)
	words.TextSize = 16
	words.Font = Enum.Font.GothamBold
	words.Text = text
	words.Parent = gui
	gui.Parent = model
end

local function tilt(cf: CFrame, clip: string): CFrame
	return cf * CFrame.Angles(math.rad(-(Flight.TILT[clip] or 0)), 0, 0)
end

local function play(humanoid: Humanoid, clip: string): AnimationTrack?
	local track = MoveTracks.get(humanoid, clip)
	if track then
		track:Play(0.1)
	end
	return track
end

local function stop(humanoid: Humanoid)
	MoveTracks.stopAll(humanoid)
end

local function hold(victim: Model, flyer: Model): Weld
	local weld = Instance.new("Weld")
	weld.Part0 = flyer:FindFirstChild("Right Arm") :: BasePart
	weld.Part1 = victim.PrimaryPart
	weld.C0 = Flight.CARRY
	weld.Parent = victim
	return weld
end

local function alive(mine: Folder): boolean
	return folder == mine and mine.Parent ~= nil
end

local function show()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local mine = Instance.new("Folder")
	mine.Name = "FlightPreview"
	mine.Parent = workspace
	folder = mine

	-- The rows stand in front of you, turned side on so the lean shows.
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local base = CFrame.lookAlong(root.Position, look.Unit)
	local function spot(column: number, row: number, height: number): CFrame
		return base * CFrame.new((column - 3.5) * 7, height, -16 - row * 9) * CFrame.Angles(0, math.pi / 2, 0)
	end

	local function single(clip: string, column: number, row: number, height: number)
		local cf = spot(column, row, height)
		local model, humanoid = clone(clip, tilt(cf, clip), true)
		label(model, clip)
		task.spawn(function()
			while alive(mine) do
				local track = play(humanoid, clip)
				if not track then
					return
				end
				if track.Looped then
					return
				end
				while track.Length == 0 and alive(mine) do
					task.wait()
				end
				task.wait(track.Length + 0.8)
				stop(humanoid)
				task.wait(0.2)
			end
		end)
	end

	for i, clip in { "FlyTakeoff", "FlyHover", "FlyRise", "FlyDescend", "FlyLandSoft", "FlyLandHard" } do
		local grounded = clip == "FlyTakeoff" or clip == "FlyLandSoft" or clip == "FlyLandHard"
		single(clip, i, 0, if grounded then 0 else 2.5)
	end
	for i, clip in { "FlyCruise", "FlyBoost", "FlyBrake", "FlyBurst", "FlyBump" } do
		single(clip, i, 1, 3)
	end

	-- The snatch.
	do
		local a, ah = clone("Grabber", spot(1.5, 2, 1), true)
		local b, bh = clone("Grabbed", spot(1.5, 2, 1) * Flight.GRAB_FROM, true)
		label(a, "FlyGrab")
		task.spawn(function()
			while alive(mine) do
				local root = b.PrimaryPart :: BasePart
				local weld: Weld? = nil
				root.Anchored = true
				root.CFrame = (a.PrimaryPart :: BasePart).CFrame * Flight.GRAB_FROM
				play(ah, "FlyGrab")
				play(bh, "FlyGrabbed")
				task.wait(0.26)
				if not alive(mine) then
					return
				end
				root.Anchored = false
				weld = hold(b, a)
				task.wait(1.6)
				stop(ah)
				stop(bh)
				if weld then
					weld:Destroy()
				end
			end
		end)
	end

	-- Carry, wind up, hold, throw.
	do
		local start = spot(4, 2, 4)
		local a, ah = clone("Thrower", start, true)
		local b, bh = clone("Thrown", start, false)
		label(a, "Carry and throw")
		task.spawn(function()
			while alive(mine) do
				local root = b.PrimaryPart :: BasePart
				root.Anchored = false
				local weld = hold(b, a)
				play(ah, "FlyCarry")
				play(bh, "FlyDangle")
				task.wait(2)
				if not alive(mine) then
					return
				end
				stop(ah)
				local windup = play(ah, "FlyWindup")
				task.wait(0.75)
				if windup then
					windup:AdjustSpeed(0) -- held while the throw charges
				end
				task.wait(0.8)
				if not alive(mine) then
					return
				end
				stop(ah)
				play(ah, "FlyThrow")
				task.wait(0.1)
				local from = root.CFrame
				weld:Destroy()
				root.Anchored = true
				stop(bh)
				play(bh, "FlyTumble")
				local way = (start.LookVector + Vector3.new(0, -0.5, 0)).Unit
				local began = os.clock()
				while os.clock() - began < 0.7 and alive(mine) do
					local t = os.clock() - began
					root.CFrame = (from.Rotation + from.Position + way * 24 * t) * CFrame.Angles(t * 7, 0, 0)
					RunService.Heartbeat:Wait()
				end
				task.wait(0.6)
				stop(ah)
				stop(bh)
			end
		end)
	end
end

UserInputService.InputBegan:Connect(function(input, typing)
	if typing or input.KeyCode ~= Enum.KeyCode.P or Players.LocalPlayer:GetAttribute("InMenu") then
		return
	end
	if folder then
		folder:Destroy()
		folder = nil
	else
		show()
	end
end)

-- Studio tools can toggle it too, without a key press.
player:GetAttributeChangedSignal("FlightPreview"):Connect(function()
	if folder then
		folder:Destroy()
		folder = nil
	end
	if player:GetAttribute("FlightPreview") then
		show()
	end
end)
