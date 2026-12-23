--!nonstrict
-- The Mask HUD (mockups/ui-mask.html). Bottom left: your mask, health, energy,
-- and above the bars whichever fits: the eyes on you, your flying speed, or what
-- is still cooling down. Top right: your money, only when it changes. Top left:
-- where you are, when you get there. Rumours go in the strip at the top.
-- It all fades after a while and comes back when something changes, in a fight
-- and in the air. H (or D-pad down) brings it back.
-- The mask itself changes here (drawn by ProfileScreen) while this is on screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Districts = require(ReplicatedStorage:WaitForChild("Districts"))
local Controls = require(ReplicatedStorage:WaitForChild("Controls"))
local Mask = require(ReplicatedStorage:WaitForChild("ProfileMask"))
local Art = require(ReplicatedStorage:WaitForChild("HudArt"))
local UI = require(ReplicatedStorage:WaitForChild("MaskUI"))
local make, label = UI.make, UI.label
local player = Players.LocalPlayer

local SHOW_FOR = 6 -- seconds after the last change
local LOW = 0.3 -- health bar turns red
local FULL_SPEED = 110 -- studs a second: all eight triangles
local gui = UI.screen("Hud")

local awake = { me = 0, money = 0, place = 0 }
local function wake(part, long)
	awake[part] = math.max(awake[part], os.clock() + (long or SHOW_FOR))
end

---------------------------------------------------------------- you
local me = make("Frame", gui, { Name = "Me", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromOffset(640, 260), BackgroundTransparency = 1 })
UI.fit(me)
-- The view is much bigger than the mask, so pieces have room to fly.
local FACE = 118
local view = Mask.view(me, 170)
view.Name, view.AnchorPoint = "Mask", Vector2.new(0.5, 0.5)
view.Position, view.Size = UDim2.new(0, 111, 1, -107), UDim2.fromOffset(FACE * 3.4, FACE * 3.4)
local face
local function drawFace()
	if face then
		face:destroy()
	end
	face = Mask.new(view, UI.level())
end

local bars = make("CanvasGroup", me, { Name = "Bars", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 182, 1, -70), Size = UDim2.fromOffset(440, 170), BackgroundTransparency = 1 })
local health = UI.track(bars, 390, 18, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -28) })
local energy = UI.track(bars, 270, 9, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -10) })
UI.onAccent(function(color)
	energy.fill.BackgroundColor3 = color
	drawFace()
end)

local eyes = {}
local eyeRow = UI.row(bars, { Name = "Eyes", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -58), Size = UDim2.fromOffset(0, 24), Visible = false }, 12)
for i = 1, 5 do
	eyes[i] = make("ImageLabel", eyeRow, { LayoutOrder = i, BackgroundTransparency = 1, Size = UDim2.fromOffset(44, 22), Image = Art.ids.eye, ImageColor3 = UI.DARK, ImageTransparency = UI.DARK_SEEN })
end
local speed = UI.triangles(bars, 8, 300, 30, { Name = "Speed", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -58), Visible = false })
UI.rest = UI.row(bars, { Name = "Rest", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -94), Size = UDim2.fromOffset(0, 38) }, 26)

local function watchHealth(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	local last
	local function update()
		local share = humanoid.Health / math.max(humanoid.MaxHealth, 1)
		health.set(share)
		health.fill.BackgroundColor3 = if share < LOW then UI.RED else UI.WHITE
		if not last or math.abs(share - last) > 0.002 then
			wake("me")
		end
		last = share
	end
	humanoid.HealthChanged:Connect(update)
	update()
end
player.CharacterAdded:Connect(watchHealth)
if player.Character then
	task.spawn(watchHealth, player.Character)
end
local function showEnergy()
	energy.set((player:GetAttribute("Energy") or 100) / 100)
	wake("me")
end
player:GetAttributeChangedSignal("Energy"):Connect(showEnergy)
showEnergy()

---------------------------------------------------------------- money
local money = make("CanvasGroup", gui, { Name = "Money", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(420, 150), BackgroundTransparency = 1, GroupTransparency = 1 })
UI.fit(money)
local RIGHT = Enum.TextXAlignment.Right
local cash = label(money, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, -56, 0, 46), FontFace = UI.HEAVY, TextSize = 42, TextXAlignment = RIGHT })
local gain = label(money, { Position = UDim2.fromOffset(0, 90), Size = UDim2.new(1, -56, 0, 30), TextSize = 26, TextXAlignment = RIGHT, TextTransparency = 1 })
local function commas(n)
	local text = tostring(math.floor(math.abs(n))):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return text
end
local had = player:GetAttribute("Money") or 0
local counter = Instance.new("NumberValue")
counter.Changed:Connect(function(v)
	cash.Text = (if v < 0 then "-$" else "$") .. commas(math.round(v))
end)
counter.Value = had
cash.Text = "$" .. commas(had)
local changes = 0
player:GetAttributeChangedSignal("Money"):Connect(function()
	local now = player:GetAttribute("Money") or 0
	local diff = now - had
	had = now
	if diff == 0 then
		return
	end
	wake("money", 3.4)
	UI.go(counter, math.clamp(math.abs(diff) / 40, 0.35, 1.2), { Value = now })
	changes += 1
	local mine = changes
	gain.Text = (if diff > 0 then "+$" else "-$") .. commas(diff)
	gain.TextColor3 = if diff > 0 then UI.GREEN else UI.RED
	gain.TextTransparency = 0
	task.delay(2.6, function()
		if changes == mine then
			UI.go(gain, 0.4, { TextTransparency = 1 })
		end
	end)
end)

---------------------------------------------------------------- where you are
local place = make("CanvasGroup", gui, { Name = "Place", Size = UDim2.fromOffset(620, 130), BackgroundTransparency = 1, GroupTransparency = 1 })
UI.fit(place)
local where = label(place, { Position = UDim2.fromOffset(56, 44), Size = UDim2.new(1, -56, 0, 36), FontFace = UI.HEAVY, TextSize = 34, Text = "" })
local day = label(place, { Position = UDim2.fromOffset(56, 80), Size = UDim2.new(1, -56, 0, 28), FontFace = UI.TEXT, TextSize = 24, TextColor3 = UI.DIM, Text = "" })
local function showDay()
	day.Text = `Day {player:GetAttribute("Day") or 1}`
end
player:GetAttributeChangedSignal("Day"):Connect(showDay)
showDay()
task.spawn(function()
	while true do
		local root = player.Character and player.Character.PrimaryPart
		local district = root and Districts.at(root.Position)
		if district and district.name ~= where.Text and not Controls.inMenu() then
			where.Text = district.name
			wake("place", 4)
		end
		task.wait(0.5)
	end
end)

---------------------------------------------------------------- who's watching
local citizens = {}
local function maybeCitizen(child)
	if child:IsA("Model") and child:GetAttribute("CitizenId") then
		citizens[child] = true
	end
end
for _, child in workspace:GetChildren() do
	maybeCitizen(child)
end
workspace.ChildAdded:Connect(maybeCitizen)
workspace.ChildRemoved:Connect(function(child)
	citizens[child] = nil
end)
local WATCHING = { Watch = 1, Film = 1.3 }
local NEAR, FULL = 60, 4 -- studs; this much attention opens every eye
local open = 0
task.spawn(function()
	while true do
		local root = player.Character and player.Character.PrimaryPart
		local total = 0
		for model in if root then citizens else {} do
			local pivot = model.PrimaryPart
			if pivot and (pivot.Position - root.Position).Magnitude < NEAR then
				total += (WATCHING[model:GetAttribute("Activity")] or 0) + (if model:GetAttribute("Guard") then 1 else 0)
			end
		end
		local now = if total > 0 then math.clamp(math.ceil(total / FULL * 5), 1, 5) else 0
		if now ~= open then
			open = now
			for i, eye in eyes do
				UI.go(eye, 0.2, { ImageColor3 = if i <= open then UI.WHITE else UI.DARK, ImageTransparency = if i <= open then 0 else UI.DARK_SEEN })
			end
			wake("me")
		end
		task.wait(0.3)
	end
end)

---------------------------------------------------------------- rumours
ReplicatedStorage:WaitForChild("Life"):WaitForChild("Rumour").OnClientEvent:Connect(function(text)
	if not player:GetAttribute("NoTicker") then
		UI.news(text, 5)
	end
end)

---------------------------------------------------------------- coming and going
local function wakeAll()
	wake("me")
	wake("money")
	wake("place")
end
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and Controls.is("ShowHud", input) then
		wakeAll()
	end
end)
player.CharacterAdded:Connect(wakeAll)
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	if not Controls.inMenu() then
		wakeAll()
	end
end)
wakeAll()

local gone = { me = 1, money = 1, place = 1 }
UI.hudMask = view
UI.hudShown = function()
	return gui.Enabled and not Controls.inMenu() and gone.me < 0.35 and os.clock() < awake.me
end
RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	local character = player.Character
	local flying = character and character:GetAttribute("Flying") == true
	local playing = player:GetAttribute("MaskPlaying")
	if flying or open > 0 or player:GetAttribute("InCombat") or playing == "corner" or health.value < LOW then
		wake("me", 1.5)
	end
	for part in gone do
		local goal = if now < awake[part] then 0 else 1
		gone[part] += (goal - gone[part]) * (1 - math.exp(-dt * (if goal == 0 then 12 else 3)))
	end
	view.ImageTransparency = gone.me
	view.Visible = playing ~= "corner" and gone.me < 0.99
	bars.GroupTransparency, money.GroupTransparency, place.GroupTransparency = gone.me, gone.money, gone.place
	speed.strip.Visible = flying == true
	eyeRow.Visible = open > 0 and not flying
	if flying and character.PrimaryPart then
		speed.set(math.round(math.min(character.PrimaryPart.AssemblyLinearVelocity.Magnitude / FULL_SPEED, 1) * 8), energy.fill.BackgroundColor3)
	end
end)
