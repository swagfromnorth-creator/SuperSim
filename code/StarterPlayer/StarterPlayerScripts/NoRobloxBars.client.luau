--!strict
-- Keeps Roblox's own player list, health bar and tool bar off the screen. The
-- menu and the creator switch bars off and on again, so this watches for them.
-- The Demolisher (a test tool) lived in the tool bar: F2, then `tool`.
local StarterGui = game:GetService("StarterGui")
local OFF = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack }

local function off(kind: Enum.CoreGuiType)
	for _ = 1, 20 do -- not ready in the first moments
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false) then
			return
		end
		task.wait(0.25)
	end
end
for _, kind in OFF do
	task.spawn(off, kind)
end
while task.wait(0.25) do
	for _, kind in OFF do
		if StarterGui:GetCoreGuiEnabled(kind) then
			off(kind)
		end
	end
end
