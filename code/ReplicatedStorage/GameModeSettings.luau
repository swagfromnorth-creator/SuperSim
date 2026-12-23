local storage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Settings = {}
function Settings.testing()
 return RunService:IsStudio() or storage:GetAttribute("LiveTesting") == true
end
return Settings
