--!strict
-- Client only. Shows one training rep on any character.

local TweenService = game:GetService("TweenService")

local shared = script.Parent.Parent:WaitForChild("Combat")
local MoveTracks = require(shared:WaitForChild("MoveTracks"))
local MovePlayer = require(shared:WaitForChild("MovePlayer"))

local HIT = 0.13 -- seconds until a punch reaches the bag
local side: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function swing(bag: Model, strength: number)
	local rest = bag:GetAttribute("Rest")
	if typeof(rest) ~= "CFrame" then
		rest = bag:GetPivot()
		bag:SetAttribute("Rest", rest)
	end
	local amount = Instance.new("NumberValue")
	amount.Changed:Connect(function(degrees)
		bag:PivotTo((rest :: CFrame) * CFrame.Angles(0, 0, math.rad(degrees)))
	end)
	local out = TweenService:Create(amount, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = strength })
	out:Play()
	out.Completed:Wait()
	local back = TweenService:Create(amount, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 0 })
	back:Play()
	back.Completed:Wait()
	amount:Destroy()
end

return function(character: Model, stat: string, quality: number, machine: Model?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return
	end
	if stat == "Strength" then
		local track = MoveTracks.get(humanoid, if quality > 0 then "Lift" else "LiftFail")
		if track then
			track:Play(0.05)
		end
	elseif stat == "Stamina" then
		local run = MoveTracks.get(humanoid, "Run")
		if run then
			run:AdjustSpeed(if quality > 0 then math.min(run.Speed + 0.08 * quality, 1.7) else 0.7)
		end
	elseif stat == "Toughness" then
		side[character] = not side[character]
		local track = MoveTracks.get(humanoid, if side[character] then "RightPunch" else "LeftPunch")
		if track then
			track:Play(0.05)
			task.delay(0.42, track.Stop, track, 0.12)
		end
		MovePlayer.sound(character, "Swing")
		local bag = machine and machine:FindFirstChild("Bag")
		if quality > 0 and bag then
			task.wait(HIT)
			MovePlayer.sound(character, "Smack")
			swing(bag :: Model, if quality == 2 then 15 else 8)
		end
	end
end
