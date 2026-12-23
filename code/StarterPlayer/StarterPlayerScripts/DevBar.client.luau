--!strict
-- The dev command bar. Press F2 to open it, type "help". Tab or
-- the right arrow finishes a word, Up and Down go through what you typed before, Escape or F2
-- closes it (` belongs to Roblox's backpack). The commands are in Server.DevCommands. Studio only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Testing commands are available in Studio and when LiveTesting is enabled.
if not require(ReplicatedStorage:WaitForChild("GameModeSettings")).testing() then
	return
end
local remote = ReplicatedStorage:WaitForChild("DevCommand") :: RemoteFunction

local KEY = Enum.KeyCode.F2
local LINES = 200 -- kept in the log

local gui = Instance.new("ScreenGui")
gui.Name = "DevBar"
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 0)
frame.Position = UDim2.new(0.5, 0, 0, 12)
frame.Size = UDim2.new(0.6, 0, 0, 0)
frame.AutomaticSize = Enum.AutomaticSize.Y
frame.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
frame.BackgroundTransparency = 0.12
frame.BorderSizePixel = 0
frame.Visible = false
frame.Parent = gui
local list = Instance.new("UIListLayout")
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = frame
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 6), UDim.new(0, 6)
pad.Parent = frame

local function words(class: string, order: number, color: Color3): any
	local item: any = Instance.new(class)
	item.LayoutOrder = order
	item.Size = UDim2.new(1, 0, 0, 22)
	item.BackgroundTransparency = 1
	item.Font = Enum.Font.Code
	item.TextSize = 16
	item.TextColor3 = color
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.Text = ""
	return item
end
local log = Instance.new("ScrollingFrame")
log.LayoutOrder = 1
log.Size = UDim2.new(1, 0, 0, 0)
log.CanvasSize = UDim2.new()
log.AutomaticCanvasSize = Enum.AutomaticSize.Y
log.BackgroundTransparency = 1
log.BorderSizePixel = 0
log.ScrollBarThickness = 5
log.Parent = frame
local logList = Instance.new("UIListLayout")
logList.SortOrder = Enum.SortOrder.LayoutOrder
logList.Parent = log
local box = words("TextBox", 2, Color3.new(1, 1, 1)) :: TextBox
box.ClearTextOnFocus = false
box.PlaceholderText = "type a command, or help"
box.Parent = frame
local hint = words("TextLabel", 3, Color3.fromRGB(140, 150, 165)) :: TextLabel
hint.TextTruncate = Enum.TextTruncate.AtEnd
hint.Parent = frame

logList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	log.Size = UDim2.new(1, 0, 0, math.min(logList.AbsoluteContentSize.Y, 260))
	log.CanvasPosition = Vector2.new(0, 1e6)
end)

local printed = 0
local function say(text: string, color: Color3)
	for _, line in string.split(text, "\n") do
		printed += 1
		local label = words("TextLabel", printed, color)
		label.Name = tostring(printed)
		label.TextWrapped = true
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.Size = UDim2.new(1, -8, 0, 18)
		label.Text = line
		label.Parent = log
		local old = log:FindFirstChild(tostring(printed - LINES))
		if old then
			old:Destroy()
		end
	end
end

local known: any = { commands = {}, words = {} }
local history: { string } = {}
local at = 0 -- place in the history, 0 is the line being typed

-- What fits the word being typed: everything before it, the choices, and the command.
local function options(): (string, { string }, any)
	local before, word = string.match(box.Text, "^(.-)(%S*)$")
	before, word = before or "", string.lower(word or "")
	local typed = string.split((string.gsub(string.gsub(before, "^%s+", ""), "%s+$", "")), " ")
	local first = string.match(box.Text, "^%s*(%S+)%s")
	local choices: { string }, command: any = {}, nil
	if not first then
		for _, c in known.commands do
			table.insert(choices, c.name)
		end
	else
		for _, c in known.commands do
			if c.name == string.lower(first) then
				command = c
			end
		end
		local kinds = command and command.args or {}
		local index = #typed
		-- Names and places have spaces in them: keep matching the last kind.
		local kind = kinds[math.min(index, #kinds)]
		if kind == "who" or kind == "place" then
			local start = first
			for i = 2, #kinds do
				start ..= " " .. (typed[i] or "")
			end
			before = start .. " "
			word = string.lower(string.sub((string.gsub(box.Text, "^%s+", "")), #before + 1))
		elseif index > #kinds then
			kind = nil
		end
		choices = kind and known.words[kind] or {}
	end
	local fits = {}
	for _, choice in choices do
		if string.sub(string.lower(choice), 1, #word) == word then
			table.insert(fits, choice)
		end
	end
	return before, fits, command
end

local function refresh()
	local _, fits, command = options()
	local text = if command then `{command.name} {command.usage}  -  {command.help}` else ""
	if #fits > 0 and not (command and box.Text == "") then
		local shown = table.concat(fits, "  ", 1, math.min(#fits, 14))
		text = if command then `{command.name} {command.usage}   [{shown}]` else shown
	end
	hint.Text = text
end
box:GetPropertyChangedSignal("Text"):Connect(function()
	if string.find(box.Text, "\t") then
		box.Text = string.gsub(box.Text, "\t", "") -- Tab finishes a word instead
		return
	end
	refresh()
end)

local function show(on: boolean)
	frame.Visible = on
	if on then
		at = 0
		task.spawn(function()
			known = remote:InvokeServer(nil)
			refresh()
		end)
		task.wait() -- or the key that opened it is typed in
		box:CaptureFocus()
	else
		box:ReleaseFocus()
	end
end

local function put(text: string)
	box.Text = text
	box.CursorPosition = #text + 1
end

local function send(line: string)
	line = string.match(line, "^%s*(.-)%s*$") :: string
	if line == "" then
		return
	end
	if history[#history] ~= line then
		table.insert(history, line)
	end
	at = 0
	say("> " .. line, Color3.fromRGB(235, 190, 70))
	local ok, answer = remote:InvokeServer(line)
	say(tostring(answer), if ok then Color3.fromRGB(215, 220, 228) else Color3.fromRGB(240, 110, 100))
end

box.FocusLost:Connect(function(enter)
	if enter then
		local line = box.Text
		box.Text = ""
		task.spawn(send, line)
		task.wait()
		if frame.Visible then
			box:CaptureFocus() -- ready for the next one
		end
	end
end)

UserInputService.InputBegan:Connect(function(input)
	local key = input.KeyCode
	if key == KEY then
		if frame.Visible then
			show(false)
		elseif not UserInputService:GetFocusedTextBox() and not game:GetService("Players").LocalPlayer:GetAttribute("InMenu") then
			show(true)
		end
	elseif not frame.Visible or not box:IsFocused() then
		return
	elseif key == Enum.KeyCode.Escape then
		show(false)
	elseif key == Enum.KeyCode.Tab or (key == Enum.KeyCode.Right and box.CursorPosition > #box.Text) then
		local before, fits = options()
		if #fits > 0 then
			-- As far as they all agree, or the whole word if there's one.
			local same = fits[1]
			for _, fit in fits do
				while string.lower(string.sub(fit, 1, #same)) ~= string.lower(same) do
					same = string.sub(same, 1, #same - 1)
				end
			end
			put(before .. same .. (if #fits == 1 then " " else ""))
		end
		task.defer(function()
			if frame.Visible and not box:IsFocused() then
				box:CaptureFocus()
			end
		end)
	elseif key == Enum.KeyCode.Up and #history > 0 then
		at = math.min(at + 1, #history)
		put(history[#history + 1 - at])
	elseif key == Enum.KeyCode.Down and at > 0 then
		at -= 1
		put(if at == 0 then "" else history[#history + 1 - at])
	end
end)
