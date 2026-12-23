-- Takes the place of Roblox's own healing script (the name matters): the same
-- slow healing, but never in the middle of a fight.
local Players = game:GetService("Players")
local character = script.Parent
local humanoid = character:WaitForChild("Humanoid")
local PER_SECOND = 0.01 -- share of full health

while humanoid.Parent do
	local dt = task.wait(1)
	local player = Players:GetPlayerFromCharacter(character)
	if humanoid.Health > 0 and humanoid.Health < humanoid.MaxHealth and not (player and player:GetAttribute("InCombat")) then
		humanoid.Health = math.min(humanoid.Health + dt * PER_SECOND * humanoid.MaxHealth, humanoid.MaxHealth)
	end
end
