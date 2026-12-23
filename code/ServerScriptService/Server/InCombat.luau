--!strict
-- Is the player in a fight right now? Any hit given or taken keeps it on for a
-- while. Shown as the attribute InCombat on the player; nothing heals while
-- it's on (StarterCharacterScripts.Health, Server.Life, FlowFightServer).
local InCombat = {}

local STAYS = 8 -- seconds after the last hit
local untils: { [Player]: number } = {}
local blows: { [Player]: number } = {}

function InCombat.touch(player: Player)
	local running = untils[player] ~= nil
	untils[player] = os.clock() + STAYS
	player:SetAttribute("InCombat", true)
	if os.clock() - (blows[player] or 0) > 0.4 then
		blows[player] = os.clock()
		player:SetAttribute("LastBlow", os.clock()) -- for catching your breath (FightBody)
	end
	if not running then
		task.spawn(function()
			while player.Parent and os.clock() < untils[player] do
				task.wait(0.25)
			end
			untils[player], blows[player] = nil, nil
			player:SetAttribute("InCombat", nil)
		end)
	end
end

function InCombat.stop(player: Player)
	if untils[player] then
		untils[player] = 0
	end
end

return InCombat
