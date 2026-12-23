--!nonstrict
-- Your pockets: click for one bite, hold to finish one bar. It shows for a
-- moment when something in them changes, with H, while the mouse is free, and
-- while it's open on a pad (D-pad right).
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local Controls = require(ReplicatedStorage:WaitForChild("Controls")) -- which button does what

local player = Players.LocalPlayer
local inventory = player:WaitForChild("Inventory") :: Folder
local useItem = ReplicatedStorage:WaitForChild("Life"):WaitForChild("UseItem") :: RemoteEvent
local hurtEvent = ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Hurt") :: RemoteEvent

local UI = require(ReplicatedStorage:WaitForChild("MaskUI"))
local gui = UI.screen("InventoryScreen")
local panel = UI.make("Frame", gui, { Name = "Items", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -56, 1, -250), Size = UDim2.fromOffset(380, 136), BackgroundTransparency = 1, Visible = false })
UI.fit(panel)
UI.label(panel, { Name = "Header", Size = UDim2.new(1, 0, 0, 30), FontFace = UI.HEAVY, TextSize = 26, Text = "Pockets" })
local hasItems, showUntil = false, 0

local content = Instance.new("Frame")
content.Name = "Content"
content.BackgroundTransparency = 1
content.Position = UDim2.fromOffset(0, 36)
content.Size = UDim2.new(1, 0, 1, -36)
content.Parent = panel

local foodButton: TextButton? = nil
local pressed = false
local cancelledByHit = false
local wholeSent = false

local function beginHold(button: TextButton)
	if button ~= foodButton then return end
	pressed = true
	cancelledByHit = false
	wholeSent = false
	task.delay(0.45, function()
		if pressed and not cancelledByHit and button.Parent then
			wholeSent = true
			useItem:FireServer("SnackBar", "Whole")
		end
	end)
end

local function endHold()
	pressed = false
end

local function newText(parent: Instance, name: string, position: UDim2, size: UDim2, text: string, color: Color3, fontSize: number, bold: boolean?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.FontFace = if bold then UI.HEAVY else UI.TEXT
	label.TextSize = fontSize
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = text
	label.Parent = parent
	return label
end

local function render()
	-- A bite redraws the card: keep the pad's highlight on it.
	local wasSelected = foodButton ~= nil and GuiService.SelectedObject == foodButton
	for _, child in content:GetChildren() do child:Destroy() end
	foodButton = nil
	local snack = inventory:FindFirstChild("SnackBar")
	local snackCount = if snack and snack:IsA("IntValue") then snack.Value else 0
	local others = {}
	for _, item in inventory:GetChildren() do
		if item.Name ~= "SnackBar" and item:IsA("IntValue") and item.Value > 0 then
			local display = item:GetAttribute("DisplayName")
			table.insert(others, (if type(display) == "string" then display else item.Name) .. " x" .. item.Value)
		end
	end
	table.sort(others)
	hasItems = snackCount > 0 or #others > 0
	showUntil = os.clock() + 5
	if not hasItems then return end

	if snackCount > 0 and snack and snack:IsA("IntValue") then
		local bites = snack:GetAttribute("BitesRemaining")
		if type(bites) ~= "number" then bites = snackCount * 3 end
		local button = Instance.new("TextButton")
		button.Name = "SnackBar"
		button.Position = UDim2.fromOffset(0, 0)
		button.Size = UDim2.new(1, 0, 0, 70)
		button.BackgroundColor3 = UI.PANEL
		button.BackgroundTransparency = UI.PANEL_SEEN
		button.BorderSizePixel = 0
		button.Text = ""
		button.AutoButtonColor = true
		button.Selectable = true
		button.SelectionOrder = 1
		button.Parent = content
		UI.slant(button, 14)
		newText(button, "Name", UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 26), "Snack bar", UI.WHITE, 24, true)
		newText(button, "Bites", UDim2.fromOffset(130, 8), UDim2.new(1, -150, 0, 26), if bites == 1 then "one bite left" else `{bites} bites left`, UI.DIM, 20)
		local hint = if Controls.onPad()
			then "Cross for a bite, hold for the whole bar. Circle closes"
			else "Click for a bite, hold for the whole bar"
		newText(button, "Hint", UDim2.fromOffset(16, 36), UDim2.new(1, -32, 0, 22), hint, UI.DIM, 19)
		foodButton = button
		if wasSelected then GuiService.SelectedObject = button end

		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				beginHold(button)
			end
		end)
		button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				endHold()
			end
		end)
		button.Activated:Connect(function()
			if cancelledByHit then
				cancelledByHit = false
				wholeSent = false
				return
			end
			if wholeSent then
				wholeSent = false
				return
			end
			useItem:FireServer("SnackBar", "Bite")
		end)
	end

	if #others > 0 then
		local y = if snackCount > 0 then 72 else 0
		newText(content, "OtherItems", UDim2.fromOffset(4, y), UDim2.new(1, -8, 0, 30),
			table.concat(others, ", "), UI.WHITE, 20)
	end
end

-- D-pad right opens the pockets on a controller (highlights the snack so Cross
-- bites); D-pad right again or Circle closes.
ContextActionService:BindAction("Pockets", function(_, state)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	if GuiService.SelectedObject ~= nil and GuiService.SelectedObject == foodButton then
		GuiService.SelectedObject = nil
	elseif foodButton and hasItems then
		GuiService.SelectedObject = foodButton
	end
	return Enum.ContextActionResult.Sink
end, false, table.unpack(Controls.pads("Pockets")))

GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
	if foodButton and GuiService.SelectedObject == foodButton then
		-- Above the fight mute (3500), so it closes even mid-fight.
		ContextActionService:BindActionAtPriority("PocketsBack", function(_, state)
			if state == Enum.UserInputState.Begin then
				GuiService.SelectedObject = nil
			end
			return Enum.ContextActionResult.Sink
		end, false, 3600, table.unpack(Controls.pads("Back")))
	else
		ContextActionService:UnbindAction("PocketsBack")
	end
end)

UserInputService.InputBegan:Connect(function(input)
	if not Controls.isPadInput("Confirm", input) then return end
	local selected = GuiService.SelectedObject
	if selected and selected:IsA("TextButton") and selected == foodButton then
		beginHold(selected)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if Controls.isPadInput("Confirm", input) then endHold() end
end)

hurtEvent.OnClientEvent:Connect(function()
	if pressed then
		pressed = false
		cancelledByHit = true
		wholeSent = false
	end
end)

local function watch(item: Instance)
	if item:IsA("IntValue") then
		item.Changed:Connect(render)
		item.AttributeChanged:Connect(render)
	end
	render()
end
inventory.ChildAdded:Connect(watch)
inventory.ChildRemoved:Connect(render)
Controls.watchDevice(render) -- the hint names the buttons in hand
for _, item in inventory:GetChildren() do watch(item) end
render()

UserInputService.InputBegan:Connect(function(input, handled)
	if not handled and Controls.is("ShowHud", input) then
		showUntil = os.clock() + 6
	end
end)
showUntil = 0
game:GetService("RunService").Heartbeat:Connect(function()
	local open = foodButton ~= nil and GuiService.SelectedObject == foodButton
	local free = not Controls.onPad() and UserInputService.MouseBehavior == Enum.MouseBehavior.Default
	panel.Visible = hasItems and not Controls.inMenu() and not game:GetService("Players").LocalPlayer:GetAttribute("InCombat") and (open or free or os.clock() < showUntil)
end)
