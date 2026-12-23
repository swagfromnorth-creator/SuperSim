--!strict
-- Citizens fade in and out instead of popping.
-- Their parts are collected once per fade, not every frame.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local FADE_TIME = 0.8
local ALWAYS_SHOW_WITHIN = 60

local function fade(model: Model, from: number, to: number)
	local items = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			table.insert(items, item)
		end
	end
	local start = os.clock()
	repeat
		local progress = math.min((os.clock() - start) / FADE_TIME, 1)
		local value = from + (to - from) * progress
		for _, item in items do
			(item :: any).LocalTransparencyModifier = value
		end
		RunService.RenderStepped:Wait()
	until progress >= 1 or not model.Parent
end

local function added(model: Instance)
	if not model:IsA("Model") then
		return
	end
	model:GetAttributeChangedSignal("Leaving"):Connect(function()
		fade(model, 0, 1)
	end)
	local camera = workspace.CurrentCamera
	if camera and (model:GetPivot().Position - camera.CFrame.Position).Magnitude > ALWAYS_SHOW_WITHIN then
		fade(model, 1, 0)
	end
end

CollectionService:GetInstanceAddedSignal("Citizen"):Connect(added)
for _, model in CollectionService:GetTagged("Citizen") do
	task.spawn(added, model)
end
