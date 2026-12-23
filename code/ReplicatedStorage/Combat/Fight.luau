--!strict
-- Client only. The local player's fight: who they're locked on to, and the
-- fight heat. Shared by CombatControls, Focus and OverheadCamera.
--
-- Heat (0..1) goes up with every swing and hit and eases back once the fight
-- is over. The hotter it is, the slower and heavier you move, and X and B do
-- nothing (no prompts, no talk, no grabs) until it's back to 0.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Tags = require(script.Parent:WaitForChild("Tags"))

local COOL_AFTER = 2.5 -- seconds without a hit before it starts to ease back
local COOL_RATE = 0.25 -- per second
local NEAR = 20 -- studs: nobody fighting this close, and it cools twice as fast
local SLOWEST = 9 / 16 -- walk speed at full heat, compared to normal

local Fight = {
	heat = 0,
	lastHot = -math.huge,
	target = nil :: Model?, -- locked on to, in fight mode
	locked = false,
	down = false, -- on the floor or pinned (CombatControls): don't turn to face anyone
	counterUntil = 0, -- after a perfect block or a dodge through a hit (os.clock)
	BUMP = { swing = 0.15, landed = 0.35, hurt = 0.45, lock = 0.25 },
}

function Fight.bump(amount: number)
	Fight.heat = math.min(1, Fight.heat + amount)
	Fight.lastHot = os.clock()
end

function Fight.fighting(): boolean
	return Fight.heat > 0
end

-- Multiplies walking speed: fight heat, and any slowing tag (Combat.Tags).
function Fight.pace(): number
	local heat = 1 - (1 - SLOWEST) * Fight.heat
	return if RunService:IsClient() then heat * Tags.speed(Players.LocalPlayer.Character) else heat
end

-- Someone who looks like they're in a fight: fists up, or the one you're locked on to.
function Fight.hostile(model: Model?): boolean
	if not model then
		return false
	end
	return model:GetAttribute("Guard") == true or (Fight.locked and Fight.target == model)
end

if RunService:IsClient() then
	local player = Players.LocalPlayer
	local function anyoneNear(): boolean
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false
		end
		local function close(model: Model): boolean
			local other = model.PrimaryPart
			return other ~= nil and (other.Position - root.Position).Magnitude < NEAR
		end
		if Fight.target and Fight.target.Parent and close(Fight.target) then
			return true
		end
		for _, model in CollectionService:GetTagged("Citizen") do
			if model:IsA("Model") and model:GetAttribute("Guard") and close(model) then
				return true
			end
		end
		return false
	end
	local check = 0
	local near = false
	RunService.Heartbeat:Connect(function(dt)
		if Fight.heat > 0 and os.clock() - Fight.lastHot > COOL_AFTER then
			check -= dt
			if check <= 0 then
				check = 0.5
				near = anyoneNear()
			end
			Fight.heat = math.max(0, Fight.heat - COOL_RATE * (if near then 1 else 2) * dt)
		end
		local shown = math.ceil(Fight.heat * 20) / 20
		if player:GetAttribute("FightHeat") ~= shown then
			player:SetAttribute("FightHeat", shown)
		end
	end)
	player.CharacterAdded:Connect(function()
		Fight.heat, Fight.target, Fight.locked = 0, nil, false
	end)
end

return Fight
