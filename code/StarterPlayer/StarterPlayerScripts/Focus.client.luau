--!strict
-- Hold to focus on someone nearby (right mouse button, or L2 on a controller).
-- Two modes, picked by what's going on:
--   talk   nobody is fighting: the camera moves over your shoulder, you turn to
--          face them, and the corner shows what you can say (Server/Main).
--   fight  fight heat is up, or they have their fists up: lock-on. A red
--          marker, you keep facing them (turning gets heavier as the fight
--          heats up) and OverheadCamera frames you both. Flick the right stick
--          or press Tab to switch to the next person.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local life = ReplicatedStorage:WaitForChild("Life")
local interactEvent = life:WaitForChild("Interact") :: RemoteEvent
local speechEvent = life:WaitForChild("Speech") :: RemoteEvent
local focusEvent = life:WaitForChild("Focus") :: RemoteEvent -- they stop and listen while focused
local PING = 1 -- seconds between "still focused" messages; the server lets go after a few missed

local REACH = 10 -- close enough that a focus press is deliberate
local KEEP = 14 -- brief target grace while someone crosses the aim
local CONE = math.cos(math.rad(20)) -- require a near-center aim on controller
local FIGHT_REACH = 16 -- lock-on reaches further
local FIGHT_KEEP = 22
local FIGHT_CONE = math.cos(math.rad(50))
local Fight = require(ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Fight"))
local Cooldowns = require(ReplicatedStorage:WaitForChild("Cooldowns"))
local COOLDOWN = Cooldowns.Talk
local Controls = require(ReplicatedStorage:WaitForChild("Controls")) -- which button does what
local CAMERA_SPEED = 10
local UI = require(ReplicatedStorage:WaitForChild("MaskUI")) :: any

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local held = false
local target: Model? = nil
local mode = "talk" -- or "fight"
local camNow: CFrame? = nil
local restoreRotate = false
local lastSay = 0
local said: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any -- when each was last said to them

-- Seconds before this can be said to them.
local function waitFor(model: Model, event: string): number
	local now = os.clock()
	local last = said[model] and said[model][event] or -math.huge
	return math.max(COOLDOWN - (now - lastSay), Cooldowns.TalkSamePerson - (now - last), 0)
end
local lastPing = 0

local function keys(): { [string]: string }
	return { focus = Controls.hint("Focus"), compliment = Controls.hint("Compliment"), insult = Controls.hint("Insult") }
end

------------------------------------------------------------------ the corner
local gui = Instance.new("ScreenGui")
gui.Name = "Focus"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(1, 1)
panel.Position = UDim2.new(1, -56, 1, -56)
panel.Size = UDim2.fromOffset(460, 240)
panel.BackgroundTransparency = 1
panel.Parent = gui
UI.fit(panel)
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Vertical
list.HorizontalAlignment = Enum.HorizontalAlignment.Right
list.VerticalAlignment = Enum.VerticalAlignment.Bottom
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 6)
list.Parent = panel

local function row(order: number, bold: boolean)
	local frame = UI.row(panel, { LayoutOrder = order, Size = UDim2.fromOffset(0, 44) }, 14, true)
	local label = UI.label(frame, { LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40), TextXAlignment = Enum.TextXAlignment.Right,
		FontFace = if bold then UI.HEAVY else UI.BOLD, TextSize = if bold then 32 else 28 })
	local badge = UI.key(frame, "", { LayoutOrder = 2 })
	badge:GetPropertyChangedSignal("Text"):Connect(function()
		UI.setKey(badge, badge.Text) -- (the right width for it)
	end)
	return { frame = frame, label = label, badge = badge }
end

local nameRow = row(1, true)
local complimentRow = row(3, false)
local insultRow = row(4, false)

local function flash(which: any)
	which.label.TextColor3 = UI.accent()
	TweenService:Create(which.label, TweenInfo.new(0.5), { TextColor3 = UI.WHITE }):Play()
end

-- A small marker over whoever is focused on.
local marker = Instance.new("BillboardGui")
marker.Name = "FocusMarker"
marker.Enabled = false
marker.ResetOnSpawn = false
marker.Size = UDim2.fromOffset(18, 18)
marker.StudsOffset = Vector3.new(0, 5.1, 0) -- just above their name
local diamond = Instance.new("Frame")
diamond.AnchorPoint = Vector2.new(0.5, 0.5)
diamond.Position = UDim2.fromScale(0.5, 0.5)
diamond.Size = UDim2.fromOffset(10, 10)
diamond.Rotation = 45
diamond.BackgroundColor3 = Color3.new(1, 1, 1)
local edge = Instance.new("UIStroke")
edge.Color = Color3.new(0, 0, 0)
edge.Transparency = 0.4
edge.Thickness = 1.5
edge.Parent = diamond
diamond.Parent = marker
marker.Parent = gui.Parent -- billboards only show outside a ScreenGui

------------------------------------------------------------------ who
local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character, humanoid, humanoid and humanoid.RootPart
end

local function canFocus(humanoid: Humanoid?): boolean
	return humanoid ~= nil and humanoid.Health > 0
		and ProximityPromptService.Enabled -- CombatControls turns this off while pinned
		and not player:GetAttribute("Busy") -- training or asleep
end

local function displayName(model: Model): string
	local mood = model:FindFirstChild("Mood", true)
	local label = mood and mood:FindFirstChild("Label") :: TextLabel?
	local text = label and string.match(label.Text, "^[^\n,]+")
	return text or model.Name
end

-- Can you actually see them? Walls, windows and doors block; people and
-- invisible parts don't. Either their head or their middle showing is enough.
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
sight.RespectCanCollide = true
local EYE = Vector3.new(0, 1.5, 0)
local function canSee(root: BasePart, other: BasePart): boolean
	for _, height in { EYE, Vector3.zero } do
		local from, to = root.Position + EYE, other.Position + height
		local ignore: { Instance } = { player.Character :: Instance, other.Parent :: Instance }
		local clear = true
		for _ = 1, 5 do
			sight.FilterDescendantsInstances = ignore
			local hit = workspace:Raycast(from, to - from, sight)
			if not hit then
				break
			end
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			if hit.Instance.Transparency > 0.95 or (model and model:FindFirstChildOfClass("Humanoid")) then
				table.insert(ignore, if model and model:FindFirstChildOfClass("Humanoid") then model else hit.Instance)
			else
				clear = false
				break
			end
		end
		if clear then
			return true
		end
	end
	return false
end

-- Standing, alive and not on the floor.
local function upright(model: Model): boolean
	local state = model:GetAttribute("LifeState")
	if (state ~= nil and state ~= "Alive") or model:GetAttribute("Ragdolled") then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Everyone who could be focused on: citizens, and in a fight other players too.
local function people(fight: boolean): { Model }
	local list = CollectionService:GetTagged("Citizen") :: { any }
	if fight then
		list = table.clone(list)
		for _, other in Players:GetPlayers() do
			if other ~= player and other.Character then
				table.insert(list, other.Character)
			end
		end
	end
	return list
end

-- The person nearest to where the camera points, that you can see. In a
-- fight the net is wider, and people with their fists up come first.
local function pick(root: BasePart, fight: boolean?): Model?
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		return nil
	end
	look = look.Unit
	local reach, cone = if fight then FIGHT_REACH else REACH, if fight then FIGHT_CONE else CONE
	local found, score = nil, -math.huge
	for _, model in people(fight == true) do
		local other = model:IsA("Model") and model.PrimaryPart
		if other and model ~= player.Character and upright(model) then
			local offset = (other.Position - root.Position) * Vector3.new(1, 0, 1)
			local away = offset.Magnitude
			if away > 0.5 and away < reach then
				local dot = look:Dot(offset.Unit)
				local s = dot * 3 - away / reach + (if fight and Fight.hostile(model) then 1.5 else 0)
				if dot > cone and s > score and canSee(root, other) then
					found, score = model, s
				end
			end
		end
	end
	return found
end

-- The next person round to the right (side = 1) or left (-1) of the target.
local function nextTo(root: BasePart, side: number): Model?
	local current = target and target.PrimaryPart
	if not current then
		return nil
	end
	local function bearing(p: Vector3): number
		return math.atan2(p.X - root.Position.X, p.Z - root.Position.Z)
	end
	local from = bearing(current.Position)
	local found, best = nil, math.huge
	for _, model in people(true) do
		local other = model:IsA("Model") and model.PrimaryPart
		if other and model ~= target and model ~= player.Character and upright(model)
			and (other.Position - root.Position).Magnitude < FIGHT_REACH and canSee(root, other) then
			-- Clockwise seen from above is a smaller bearing.
			local turn = ((from - bearing(other.Position)) * side) % (2 * math.pi)
			if turn > 0.05 and turn < best then
				found, best = model, turn
			end
		end
	end
	return found
end

-- Lost from sight for a moment (someone walks behind a pillar) is fine; longer isn't.
local SIGHT_GRACE = 0.5
local hiddenSince: number? = nil
local function stillGood(model: Model, root: BasePart): boolean
	local other = model.Parent and model.PrimaryPart
	if other == nil or (other.Position - root.Position).Magnitude >= (if mode == "fight" then FIGHT_KEEP else KEEP) then
		return false
	end
	if mode == "fight" and not upright(model) then
		return false -- they're down: let go, press again for the next one
	end
	if mode == "fight" and (other.Position - root.Position).Magnitude < 6 then
		hiddenSince = nil
		return true -- right up close in a fight: never lose them to a sight line
	end
	if canSee(root, other) then
		hiddenSince = nil
	else
		hiddenSince = hiddenSince or os.clock()
		if os.clock() - (hiddenSince :: number) > SIGHT_GRACE then
			hiddenSince = nil
			return false
		end
	end
	return true
end

------------------------------------------------------------------ saying things
local function say(event: string)
	if not target or waitFor(target, event) > 0 then
		return
	end
	lastSay = os.clock()
	said[target] = said[target] or {}
	said[target][event] = lastSay
	flash(if event == "compliment" then complimentRow else insultRow)
	interactEvent:FireServer(target, event)
end

local function bindTalk(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority("FocusCompliment", function(_, state)
			if state == Enum.UserInputState.Begin then say("compliment") end
			return Enum.ContextActionResult.Sink
		end, true, 3000, table.unpack(Controls.inputs("Compliment")))
		ContextActionService:SetTitle("FocusCompliment", "Compliment")
		ContextActionService:BindActionAtPriority("FocusInsult", function(_, state)
			if state == Enum.UserInputState.Begin then say("insult") end
			return Enum.ContextActionResult.Sink
		end, true, 3000, table.unpack(Controls.inputs("Insult")))
		ContextActionService:SetTitle("FocusInsult", "Insult")
	else
		ContextActionService:UnbindAction("FocusCompliment")
		ContextActionService:UnbindAction("FocusInsult")
	end
end

ContextActionService:BindAction("Focus", function(_, state, input)
	if input.UserInputType == Enum.UserInputType.Touch then
		if state == Enum.UserInputState.Begin then
			held = not held -- a tap on phones
		end
	else
		held = state == Enum.UserInputState.Begin
	end
	return Enum.ContextActionResult.Pass
end, true, table.unpack(Controls.inputs("Focus")))
ContextActionService:SetTitle("Focus", "Focus")

------------------------------------------------------------------ every frame
local TALK_MARK, FIGHT_MARK = Color3.new(1, 1, 1), Color3.fromRGB(225, 60, 50)

-- Talk, unless a fight is on or they have their fists up.
local function modeFor(model: Model?): string
	return if Fight.fighting() or Fight.hostile(model) then "fight" else "talk"
end

local function setTarget(model: Model?, humanoid: Humanoid?, newMode: string?)
	newMode = newMode or mode
	if model == target and newMode == mode then
		return
	end
	if target and mode == "talk" then
		focusEvent:FireServer(nil) -- they stop listening
	end
	target, mode = model, newMode :: string
	local talking = model ~= nil and mode == "talk"
	local fighting = model ~= nil and mode == "fight"
	lastPing = os.clock()
	if talking then
		focusEvent:FireServer(model)
	end
	bindTalk(talking)
	marker.Adornee = if model then model.PrimaryPart else nil
	marker.Enabled = model ~= nil -- with no adornee it would float at the middle of the map
	diamond.BackgroundColor3 = if fighting then FIGHT_MARK else TALK_MARK
	player:SetAttribute("Focusing", talking) -- OverheadCamera hands over the camera
	player:SetAttribute("LockedOn", fighting) -- OverheadCamera frames the two of you
	local wasLocked = Fight.locked
	Fight.target = if fighting then model else nil
	Fight.locked = fighting
	if fighting and not wasLocked and model and model:GetAttribute("Guard") then
		Fight.bump(Fight.BUMP.lock)
	end
	if humanoid and model then
		-- Take rotation ownership while focused, even if combat briefly disabled
		-- AutoRotate already; restore it after the focus ends.
		humanoid.AutoRotate = false
		restoreRotate = true
	end
end

-- Switching targets while locked on: flick the right stick, or Tab.
local flick = 0
local flicked = false
UserInputService.InputChanged:Connect(function(input)
	if Controls.isPadInput("SwitchTarget", input) and not Controls.inMenu() then
		local x = input.Position.X
		if not flicked and math.abs(x) > Controls.FLICK and Fight.locked then
			flicked, flick = true, if x > 0 then 1 else -1
		elseif math.abs(x) < Controls.FLICK_REST then
			flicked = false
		end
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if Controls.isKeyInput("SwitchTarget", input) and not processed and Fight.locked then
		flick = 1
	end
end)

local function shoulder(root: BasePart, other: BasePart): CFrame
	local dir = ((other.Position - root.Position) * Vector3.new(1, 0, 1)).Unit
	local right = dir:Cross(Vector3.yAxis)
	local eye = root.Position + Vector3.new(0, 1.6, 0)
	local want = eye - dir * 6 + right * 4.4 + Vector3.new(0, 0.3, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance, other.Parent :: Instance }
	local hit = workspace:Raycast(eye, want - eye, params)
	if hit then
		want = eye + (want - eye).Unit * math.max(hit.Distance - 0.6, 1)
	end
	local face = other.Position + Vector3.new(0, 1.3, 0)
	return CFrame.lookAt(want, face:Lerp(eye, 0.5))
end

RunService:BindToRenderStep("Focus", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local _, humanoid, root = parts()
	if not humanoid or not root then
		setTarget(nil, nil)
		panel.Visible = false
		return
	end

	if held and canFocus(humanoid) then
		if target and not stillGood(target, root) then
			setTarget(nil, humanoid)
		end
		if not target then
			local found = pick(root, Fight.fighting())
			if not found and not Fight.fighting() then
				local near = pick(root, true) -- someone further off with their fists up
				found = if near and Fight.hostile(near) then near else nil
			end
			if found then
				setTarget(found, humanoid, modeFor(found))
			end
		elseif modeFor(target) ~= mode then
			setTarget(target, humanoid, modeFor(target)) -- a swing turns a chat into a fight
		end
		if target and mode == "fight" and flick ~= 0 then
			local other = nextTo(root, flick)
			if other then
				setTarget(other, humanoid, "fight")
			end
		end
	else
		setTarget(nil, humanoid)
	end
	flick = 0
	if target and mode == "talk" and os.clock() - lastPing > PING then
		lastPing = os.clock()
		focusEvent:FireServer(target)
	end
	-- Give back turning once nothing else is holding the character still.
	if restoreRotate and not target and humanoid.WalkSpeed > 0 and not player:GetAttribute("Busy") then
		humanoid.AutoRotate = true
		restoreRotate = false
		-- Don't leave the character locked onto the last citizen after L2 is released.
		local forward = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		if forward.Magnitude > 0.05 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + forward.Unit)
		end
	end

	-- Camera: over the shoulder while talking, then ease back. Locked on in a
	-- fight, OverheadCamera does the framing.
	local free = camera.CFrame
	local other = target and target.PrimaryPart
	local talkingTo = if mode == "talk" then other else nil
	local wanted = if talkingTo then shoulder(root, talkingTo) else free
	if talkingTo or camNow then
		camNow = (camNow or free):Lerp(wanted, 1 - math.exp(-dt * CAMERA_SPEED))
		if not talkingTo and ((camNow :: CFrame).Position - free.Position).Magnitude < 0.05 then
			camNow = nil
		else
			camera.CFrame = camNow :: CFrame
		end
	end
	if other and not Fight.down then
		local dir = (other.Position - root.Position) * Vector3.new(1, 0, 1)
		if dir.Magnitude > 0.1 then
			local goal = CFrame.lookAt(root.Position, root.Position + dir)
			if mode == "fight" then
				-- Heavier the hotter the fight: you can't spin on the spot.
				root.CFrame = root.CFrame:Lerp(goal, 1 - math.exp(-dt * (16 - 9 * Fight.heat)))
			else
				root.CFrame = goal
			end
		end
	end

	-- The corner: the options while focused, a hint when someone is near.
	local k = keys()
	local hint = if not target and canFocus(humanoid) then pick(root) else nil
	local shown = target or hint
	panel.Visible = shown ~= nil
	if shown then
		nameRow.label.Text = displayName(shown)
		nameRow.badge.Text = k.focus
		nameRow.frame.BackgroundTransparency = 1
		nameRow.label.TextTransparency = if target then 0 else 0.25
		local talking = target ~= nil and mode == "talk"
		complimentRow.frame.Visible = talking
		insultRow.frame.Visible = talking
		complimentRow.label.Text = "Compliment"
		insultRow.label.Text = "Insult"
		-- Waiting to be said again: dimmed, with seconds instead of the key.
		for _, pair in { { complimentRow, "compliment" }, { insultRow, "insult" } } do
			local row, event = pair[1], pair[2]
			local left = if target then waitFor(target, event) else 0
			row.badge.Text = if left > 0 then tostring(math.ceil(left)) else k[event]
			row.label.TextTransparency = if left > 0 then 0.55 else 0
			row.badge.TextTransparency = if left > 0 then 0.4 else 0
		end
	end
end)

------------------------------------------------------------------ speech bubbles
local bubbles: { [Model]: BillboardGui } = {}
local TONES = {
	compliment = Color3.fromHex("1f3a24"), -- kind words, green
	insult = Color3.fromHex("8c1f1f"), -- rude or angry, red
	scared = Color3.fromHex("4a3a6e"), -- shaky, purple
	cold = Color3.fromHex("3d4450"), -- unimpressed, grey
}
speechEvent.OnClientEvent:Connect(function(character: Model, text: string, event: string)
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	if bubbles[character] then
		bubbles[character]:Destroy()
	end
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "Speech"
	bubble.ResetOnSpawn = false
	bubble.Size = UDim2.fromOffset(240, 46)
	-- Citizens have their name above their head, so their words go higher.
	bubble.StudsOffset = Vector3.new(0, if character:HasTag("Citizen") then 4.3 else 2.6, 0)
	bubble.MaxDistance = 60
	bubble.Adornee = head
	local box = Instance.new("TextLabel")
	box.AnchorPoint = Vector2.new(0.5, 1)
	box.Position = UDim2.fromScale(0.5, 1)
	box.AutomaticSize = Enum.AutomaticSize.X
	box.Size = UDim2.fromOffset(0, 34)
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.BackgroundTransparency = 0.08
	box.FontFace = UI.BOLD
	box.TextSize = 20
	box.TextColor3 = TONES[event] or TONES.compliment
	box.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	pad.Parent = box
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = box
	box.Parent = bubble
	bubble.Parent = gui.Parent
	bubbles[character] = bubble
	task.delay(3, function()
		if bubbles[character] ~= bubble then
			return
		end
		local fade = TweenInfo.new(0.4)
		TweenService:Create(box, fade, { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		task.wait(0.4)
		if bubbles[character] == bubble then
			bubbles[character] = nil
		end
		bubble:Destroy()
	end)
end)
