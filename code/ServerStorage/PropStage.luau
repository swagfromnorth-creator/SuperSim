-- Test stage: stand-in citizens using every prop, for screenshots.
-- require(game.ServerStorage.PropStage)() during a playtest. Not used by the game.
local Actor = require(game.ServerScriptService.Server.Living.Actor)
local CollectionService = game:GetService("CollectionService")

local STATIONS = {
	{ "Phone", { "Phone" }, "LText" },
	{ "Newspaper", { "Newspaper" }, "LRead" },
	{ "Coffee cup", { "CoffeeCup" }, "LSip" },
	{ "Water bottle", { "WaterBottle" }, "LDrink" },
	{ "Mug carry", { "Mug" }, nil, "LCarryCup" },
	{ "Coffee pot", { "CoffeePot" }, "LPour" },
	{ "Notepad", { "Notepad", "Pencil" }, "LWrite" },
	{ "Plate", { "PlateFood" }, nil, "LCarryFront" },
	{ "Tray", { "Tray" }, nil, "LCarryTray" },
	{ "Knife", { "Knife" }, "LChop" },
	{ "Spatula", { "Spatula" }, "LGrill" },
	{ "Rag", { "Rag" }, "LWipe" },
	{ "Cash", { "Cash" }, "LCount" },
	{ "Shop bag", { "ShopBag" }, nil, "LCarryLow" },
	{ "Stock box", { "StockBox" }, nil, "LCarryBox" },
	{ "Broom", { "Broom" }, "LSweep" },
	{ "Mop", { "Mop" }, "LSweep" },
	{ "Bucket", { "Bucket" }, nil, "LCarryLow" },
	{ "Clipboard", { "Clipboard" }, "LCoach" },
	{ "Dumbbell", { "Dumbbell" }, "LCurl" },
	{ "Towel", { "Towel" }, "LTowel" },
	{ "Jump rope", { "JumpRope" }, "LJumpRope", nil, true },
	{ "Work bag", { "WorkBag" }, nil, "LCarryLow" },
	{ "Cigarette", { "Cigarette" }, "LTalk" },
	{ "Pan", { "Pan" }, "LGrill" },
	{ "Box lift", {}, "LLiftBox", nil, nil, "lift" },
	{ "Box from floor", {}, "LLiftBoxLow", nil, nil, "liftLow" },
}

local BASE = Vector3.new(0, 300, 740)
local COLS = 5
local GAP = 18

return function(only: { string }?)
	local old = workspace:FindFirstChild("_PropStage")
	if old then old:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "_PropStage"
	folder.Parent = workspace
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(COLS * GAP + 4, 1, 6 * GAP + 4)
	floor.CFrame = CFrame.new(BASE + Vector3.new((COLS - 1) * GAP / 2, -0.5, 2.5 * GAP))
	floor.Color = Color3.fromRGB(150, 150, 155)
	floor.Material = Enum.Material.SmoothPlastic
	floor.Parent = folder
	-- a body to copy
	local source
	for _, model in CollectionService:GetTagged("Citizen") do
		if model:FindFirstChild("HumanoidRootPart") and model:FindFirstChild("Torso") and model.Parent then
			source = model
			break
		end
	end
	assert(source, "no citizen to copy")
	local actors = {}
	local i = 0
	for _, st in STATIONS do
		if only and not table.find(only, st[1]) then continue end
		i += 1
		local col, row = (i - 1) % COLS, (i - 1) // COLS
		local at = BASE + Vector3.new(col * GAP, 0, row * GAP)
		local m = source:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then d:Destroy() end
			if d:IsA("Model") and d ~= m and d:FindFirstChild("Handle") and d.Parent == m and not d:IsA("Accessory") then d:Destroy() end
		end
		for _, a in m:GetAttributes() do end
		for k in m:GetAttributes() do m:SetAttribute(k, nil) end
		m.Name = "Stage_" .. st[1]
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
		root.Anchored = true
		m:PivotTo(CFrame.lookAt(at + Vector3.new(0, 3.09, 0), at + Vector3.new(0, 3.09, -1)))
		for _, d in m:GetDescendants() do
			if d:IsA("TextLabel") and d:FindFirstAncestorOfClass("BillboardGui") then d.Text = st[1] .. " - " .. tostring(st[3]) .. (st[4] and (" + " .. st[4]) or "") end
		end
		m.Parent = folder
		local fake = setmetatable({ body = { model = m, root = root, citizen = { name = st[1] } }, held = {}, serial = 0, scale = 1, random = Random.new(), alive = true }, Actor)
		for _, prop in st[2] do
			Actor.hold(fake, prop)
		end
		if st[5] then m:SetAttribute("Rope", true) end
		if st[6] then
			-- pick a box up (from a crate, or the floor), carry it a moment, set it down, again
			local low = st[6] == "liftLow"
			if not low then
				local crate = Instance.new("Part")
				crate.Anchored = true
				crate.Size = Vector3.new(2.4, 2.0, 2.0)
				crate.Color = Color3.fromRGB(110, 80, 50)
				crate.Material = Enum.Material.WoodPlanks
				crate.CFrame = CFrame.new(at + Vector3.new(0, 1.0, -1.9))
				crate.Parent = folder
			end
			local restAt = if low then CFrame.new(at + Vector3.new(0, 0.7, -1.6)) else CFrame.new(at + Vector3.new(0, 2.7, -1.9))
			local box = Actor.newProp("StockBox")
			Actor.put(nil, box, restAt)
			task.spawn(function()
				while m.Parent do
					Actor.setClip(fake, st[3], true)
					task.wait(if low then 0.75 else 0.6)
					box = Actor.hold(fake, box)
					task.wait(if low then 0.85 else 0.7)
					Actor.setClip(fake, nil)
					m:SetAttribute("Arms", "LCarryBox")
					task.wait(2)
					m:SetAttribute("Arms", nil)
					Actor.setClip(fake, "LSetBoxLow", true)
					task.wait(0.75)
					Actor.put(fake, box, CFrame.new(at + Vector3.new(0, 0.7, -1.6)))
					task.wait(1.0)
					Actor.setClip(fake, nil)
					task.wait(0.3)
					Actor.put(nil, box, restAt)
					task.wait(0.8)
				end
			end)
		else
			task.delay(0.5 + i * 0.05, function()
				if st[3] then Actor.setClip(fake, st[3], true) end
				if st[4] then m:SetAttribute("Arms", st[4]) end
			end)
		end
		table.insert(actors, fake)
	end
	return actors
end
