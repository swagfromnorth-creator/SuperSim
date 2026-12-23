-- Studio tool: builds every Living City clip (ServerStorage.LivingMoves) into
-- ServerStorage.Animations (players get light copies: ClipStore). Run: require(game.ServerStorage.LivingBuild)()
return function()
	local B = require(game.ServerStorage.MoveBuilder:Clone())
	local rig = game.ServerStorage.CitizenLooks["npc:1"]
	local made = require(game.ServerStorage.LivingMoves:Clone())(B, rig)
	local folder = game.ServerStorage.Animations
	local names = {}
	for name, seq in made do
		local old = folder:FindFirstChild(name)
		local id = old and old:GetAttribute("AssetId")
		if old then old:Destroy() end
		seq:SetAttribute("Living", true)
		if id then seq:SetAttribute("AssetId", id) end
		seq.Parent = folder
		table.insert(names, name)
	end
	require(game.ServerStorage.ClipStore:Clone()).sync()
	table.sort(names)
	return names
end
