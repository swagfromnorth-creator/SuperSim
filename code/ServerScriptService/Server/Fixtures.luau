--!strict
-- Moving parts in furniture that make places feel real: cash register
-- drawers (tag "CashRegister"), and later cupboards, fridge doors, shutters.
--
-- A register is a model with an anchored "Drawer" part (the bills, coins and
-- front are welded to it) and attribute OpenOffset: studs the drawer slides
-- along its own X axis when open. Fixtures.ring(register) opens it, shows
-- THANK YOU and shuts it again; Fixtures.setDrawer(register, true/false) holds it.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local OPEN = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SHUT = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

type Register = { model: Model, drawer: BasePart, closed: CFrame, open: CFrame, isOpen: boolean, busy: number, label: string }

local registers: { [Model]: Register } = {}

local Fixtures = {}

local function setUp(model: Instance)
	if not model:IsA("Model") or registers[model] or not model:IsDescendantOf(workspace) then
		return
	end
	local drawer = model:FindFirstChild("Drawer")
	if not drawer or not drawer:IsA("BasePart") then
		return
	end
	local offset = model:GetAttribute("OpenOffset")
	local slide = if type(offset) == "number" then offset else -0.9
	local readout = model:FindFirstChild("Readout", true)
	registers[model] = {
		model = model,
		drawer = drawer,
		closed = drawer.CFrame,
		open = drawer.CFrame * CFrame.new(slide, 0, 0),
		isOpen = false,
		busy = 0,
		label = if readout and readout:IsA("TextLabel") then readout.Text else "",
	}
	model:SetAttribute("Open", false)
end

function Fixtures.setDrawer(model: Model, open: boolean)
	local register = registers[model]
	if not register or register.isOpen == open then
		return
	end
	register.isOpen = open
	model:SetAttribute("Open", open)
	TweenService:Create(register.drawer, if open then OPEN else SHUT, { CFrame = if open then register.open else register.closed }):Play()
	local sound = model:FindFirstChild(if open then "OpenSound" else "ShutSound")
	if sound and sound:IsA("Sound") then
		sound:Play()
	end
end

-- Open the drawer for a moment (a sale), then shut it.
function Fixtures.ring(model: Model, seconds: number?)
	local register = registers[model]
	if not register then
		return
	end
	register.busy += 1
	local mine = register.busy
	local readout = model:FindFirstChild("Readout", true)
	if readout and readout:IsA("TextLabel") then
		readout.Text = "THANK YOU"
		task.delay(2.5, function()
			if register.busy == mine then
				readout.Text = register.label
			end
		end)
	end
	Fixtures.setDrawer(model, true)
	task.delay(seconds or 1.6, function()
		if register.busy == mine then
			Fixtures.setDrawer(model, false)
		end
	end)
end

-- The register nearest a point (a cashier marker, a customer).
function Fixtures.registerNear(position: Vector3, within: number?): Model?
	local best, bestDistance = nil, within or 8
	for model, register in registers do
		local distance = (register.closed.Position - position).Magnitude
		if distance < bestDistance then
			best, bestDistance = model, distance
		end
	end
	return best
end

function Fixtures.start()
	for _, model in CollectionService:GetTagged("CashRegister") do
		setUp(model)
	end
	CollectionService:GetInstanceAddedSignal("CashRegister"):Connect(setUp)
end

return Fixtures
