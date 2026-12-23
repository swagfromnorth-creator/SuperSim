--!strict
-- Every control in SuperSim, in one place. The game is laid out for the
-- DualSense; keyboard and mouse are listed beside each action.
-- To move a button, change it here: scripts ask for actions by name.
-- Client only (the functions read the local player's devices).

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local K = Enum.KeyCode

-- twice: on a pad, tap it twice quickly.
export type Binding = { pad: { Enum.KeyCode }?, keys: { Enum.KeyCode }?, mouse: Enum.UserInputType?, twice: boolean? }

-- Face buttons are taps, shoulder buttons are holds:
--   Square hits. Triangle deals with whoever is in front of you (interact, or
--   counter in a fight). Circle grabs. Cross gets you out of the way or off the
--   ground. R2 goes faster, on foot and in the air. L2 focuses. L1 is kept for
--   powers (guard, until the new combat replaces the old). L3 is empty.
local Controls = {}

Controls.TWICE = 0.32 -- seconds between the taps of a double tap

-- true: always name and draw PlayStation buttons (Cross, Circle...).
-- false: follow whatever pad Roblox says is connected.
Controls.FORCE_PLAYSTATION = true

Controls.DEADZONE = 0.15 -- camera stick
Controls.TURN_DEADZONE = 0.2 -- turning the character in the creator
Controls.FLICK, Controls.FLICK_REST = 0.8, 0.3 -- right stick flick to switch target
Controls.ZOOMS = { 10, 16, 24 } -- camera distances R3 steps through

Controls.map = {
	-- moving and looking
	Move = { pad = { K.Thumbstick1 }, keys = { K.W, K.A, K.S, K.D, K.Up, K.Down, K.Left, K.Right } },
	Look = { pad = { K.Thumbstick2 } }, -- mouse movement
	Zoom = { pad = { K.ButtonR3 } }, -- mouse wheel
	UnlockCamera = { keys = { K.LeftAlt } },
	Run = { pad = { K.ButtonR2 }, keys = { K.LeftShift } }, -- pad: hold; a light press jogs
	-- flying
	Fly = { pad = { K.ButtonA }, keys = { K.V }, twice = true }, -- take off. V again drops you; on a pad, Descend twice
	Rise = { pad = { K.ButtonA }, keys = { K.Space } },
	Descend = { pad = { K.ButtonL1 }, keys = { K.LeftControl } },
	Boost = { pad = { K.ButtonR2 }, keys = { K.LeftShift } }, -- pad: harder press, faster
	-- the world
	Interact = { pad = { K.ButtonY }, keys = { K.F } }, -- prompts keep their own key
	Pockets = { pad = { K.DPadRight } },
	ShowHud = { pad = { K.DPadDown }, keys = { K.H } },
	Profile = { pad = { K.DPadLeft }, keys = { K.P } }, -- hold: your hero profile
	-- focus and talk
	Focus = { pad = { K.ButtonL2 }, mouse = Enum.UserInputType.MouseButton2 },
	SwitchTarget = { pad = { K.Thumbstick2 }, keys = { K.Tab } },
	Compliment = { pad = { K.ButtonY }, keys = { K.E } },
	Insult = { pad = { K.ButtonB }, keys = { K.Q } },
	-- fighting
	Punch = { pad = { K.ButtonX }, mouse = Enum.UserInputType.MouseButton1 },
	Heavy = { pad = { K.ButtonR1 }, keys = { K.R } },
	Block = { pad = { K.ButtonL1 }, keys = { K.LeftControl } },
	Grab = { pad = { K.ButtonB }, keys = { K.G } }, -- running: tackle
	Kick = { pad = { K.ButtonY }, keys = { K.C } }, -- pad: while locked on
	Dodge = { pad = { K.ButtonA }, keys = { K.Space } }, -- while locked on
	-- training
	Rep = { pad = { K.ButtonA, K.ButtonR2 }, keys = { K.Space, K.F }, mouse = Enum.UserInputType.MouseButton1 },
	StopTraining = { pad = { K.ButtonB }, keys = { K.Q } },
	-- menus (the D-pad and left stick move the highlight)
	Confirm = { pad = { K.ButtonA } },
	Back = { pad = { K.ButtonB } },
	-- character creator
	PrevPage = { pad = { K.ButtonL1 }, keys = { K.Q } },
	NextPage = { pad = { K.ButtonR1 }, keys = { K.E } },
	PrevList = { pad = { K.ButtonL2 }, keys = { K.Left } },
	NextList = { pad = { K.ButtonR2 }, keys = { K.Right } },
	Randomise = { pad = { K.ButtonY }, keys = { K.R } },
	Roll = { pad = { K.ButtonR3 }, keys = { K.N } },
	WriteName = { pad = { K.ButtonX }, keys = { K.T } },
	Done = { pad = { K.ButtonStart }, keys = { K.G } },
	JumpToDone = { pad = { K.ButtonL3 } }, -- highlights "Go to Press"
} :: { [string]: Binding }

---------------------------------------------------------------- asking about input
local function binding(action: string): Binding
	return assert(Controls.map[action], "unknown action " .. action)
end

function Controls.pads(action: string): { Enum.KeyCode }
	return binding(action).pad or {}
end

function Controls.keys(action: string): { Enum.KeyCode }
	return binding(action).keys or {}
end

-- Everything that does this action, ready for ContextActionService:
--   BindAction(name, fn, touchButton, table.unpack(Controls.inputs("Punch")))
function Controls.inputs(...: string): { any }
	local list: { any } = {}
	local function add(item: any)
		if item and not table.find(list, item) then
			table.insert(list, item)
		end
	end
	for _, action in { ... } do
		local b = binding(action)
		add(b.mouse)
		for _, key in b.keys or {} do
			add(key)
		end
		for _, key in b.pad or {} do
			add(key)
		end
	end
	return list
end

function Controls.isPadInput(action: string, input: InputObject): boolean
	return table.find(Controls.pads(action), input.KeyCode) ~= nil
end

function Controls.isKeyInput(action: string, input: InputObject): boolean
	return table.find(Controls.keys(action), input.KeyCode) ~= nil
end

function Controls.is(action: string, input: InputObject): boolean
	return Controls.isPadInput(action, input) or Controls.isKeyInput(action, input)
		or input.UserInputType == binding(action).mouse
end

-- Roblox also sends a mouse click when R2 is pulled, so a left click only
-- counts as a click while the trigger is at rest.
function Controls.isTriggerClick(input: InputObject): boolean
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return false
	end
	for _, pad in UserInputService:GetConnectedGamepads() do
		for _, state in UserInputService:GetGamepadState(pad) do
			if state.KeyCode == Enum.KeyCode.ButtonR2 and state.Position.Z > 0.05 then
				return true
			end
		end
	end
	return false
end

function Controls.onPad(): boolean
	-- (ForcePad on ReplicatedStorage: see the pad's buttons in a playtest without one)
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad or (game:GetService("RunService"):IsStudio() and game:GetService("ReplicatedStorage"):GetAttribute("ForcePad") == true)
end

-- Calls fn now, and again whenever the player changes device.
function Controls.watchDevice(fn: () -> ()): RBXScriptConnection
	fn()
	return UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fn)
end

---------------------------------------------------------------- names and glyphs
local PS_NAMES: { [Enum.KeyCode]: string } = {
	[K.ButtonA] = "Cross", [K.ButtonB] = "Circle", [K.ButtonX] = "Square", [K.ButtonY] = "Triangle",
	[K.ButtonL1] = "L1", [K.ButtonR1] = "R1", [K.ButtonL2] = "L2", [K.ButtonR2] = "R2",
	[K.ButtonL3] = "L3", [K.ButtonR3] = "R3", [K.ButtonStart] = "Options",
	[K.DPadUp] = "D-pad up", [K.DPadDown] = "D-pad down", [K.DPadLeft] = "D-pad left", [K.DPadRight] = "D-pad right",
	[K.Thumbstick1] = "Left stick", [K.Thumbstick2] = "Right stick",
}
local PS_GLYPHS: { [Enum.KeyCode]: string } = {
	[K.ButtonA] = "✖", [K.ButtonB] = "○", [K.ButtonX] = "□", [K.ButtonY] = "△",
	[K.DPadUp] = "↑", [K.DPadDown] = "↓", [K.DPadLeft] = "←", [K.DPadRight] = "→",
}
local SHORT = { LeftShift = "SHIFT", LeftControl = "CTRL", LeftAlt = "ALT", Return = "ENTER", Space = "SPACE", Tab = "TAB", Left = "←", Right = "→", Up = "↑", Down = "↓" }

-- Does Roblox know the connected pad is a PlayStation one?
local function playStationPad(): boolean
	return UserInputService:GetStringForKeyCode(K.ButtonA) == "ButtonCross"
end

local function followPad(): boolean
	return not Controls.FORCE_PLAYSTATION and not playStationPad()
end

local function xboxName(code: Enum.KeyCode): string
	return (UserInputService:GetStringForKeyCode(code):gsub("^Button", ""))
end

-- "Cross", "L2"...
function Controls.padName(code: Enum.KeyCode): string
	if followPad() then
		return xboxName(code)
	end
	return PS_NAMES[code] or code.Name
end

-- Short enough for a key ring: "✕", "L2"...
function Controls.glyph(code: Enum.KeyCode): string
	if followPad() then
		return xboxName(code)
	end
	return PS_GLYPHS[code] or PS_NAMES[code] or code.Name
end

-- Roblox's own button picture, when it has the right one for this pad.
function Controls.image(code: Enum.KeyCode): string?
	if Controls.FORCE_PLAYSTATION and not playStationPad() then
		return nil -- it would give the Xbox picture
	end
	local image = UserInputService:GetImageForKeyCode(code)
	return if image ~= "" then image else nil
end

function Controls.keyName(code: Enum.KeyCode): string
	local short = (SHORT :: any)[code.Name]
	if short then
		return short
	end
	local text = UserInputService:GetStringForKeyCode(code)
	return if text ~= "" then string.upper(text) else code.Name
end

-- What to print for an action on the device in hand.
function Controls.hint(action: string): string
	local b = binding(action)
	if Controls.onPad() and b.pad then
		local glyph = Controls.glyph(b.pad[1])
		return if b.twice then glyph .. glyph else glyph
	elseif b.mouse == Enum.UserInputType.MouseButton2 then
		return "RMB"
	elseif b.mouse == Enum.UserInputType.MouseButton1 then
		return "LMB"
	end
	return if b.keys then Controls.keyName(b.keys[1]) else ""
end

---------------------------------------------------------------- menus
-- The main menu or the creator is up (they set "InMenu" on the player). Nothing
-- in the game listens to buttons then, and the mouse is free. Scripts that watch
-- UserInputService themselves have to ask: a swallowed button still reaches them.
function Controls.inMenu(): boolean
	return game:GetService("Players").LocalPlayer:GetAttribute("InMenu") == true
end

-- Every key and button there is, for a menu to swallow (not the mouse).
function Controls.everything(): { any }
	local list: { any } = {}
	for _, key in K:GetEnumItems() do
		if key ~= K.Unknown and not string.find(key.Name, "Mouse") and key ~= K.Escape then
			table.insert(list, key)
		end
	end
	return list
end

-- Puts the pad's highlight on a button, only while a pad is in use.
function Controls.select(object: GuiObject?)
	if object and Controls.onPad() then
		GuiService.SelectedObject = object
	end
end

return Controls
