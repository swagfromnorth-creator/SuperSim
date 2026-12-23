--!strict
-- Shows ReplicatedStorage.Effects for the normal fights: your hits landing, and
-- hits on you. It only listens; the new fight (FlowFight) and flying call
-- Effects themselves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Effects = require(ReplicatedStorage:WaitForChild("Effects"))
local combat = ReplicatedStorage:WaitForChild("Combat")
local Moves = require(combat:WaitForChild("Moves"))
local player = Players.LocalPlayer

local function part(model: Model?, name: string): BasePart?
	local found = model and model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

;(combat:WaitForChild("Landed") :: RemoteEvent).OnClientEvent:Connect(function(name: any, victim: any)
	local me = part(player.Character, "Torso")
	if typeof(victim) ~= "Instance" or not victim:IsA("Model") or not me or (Moves.all[name] :: any).quiet then
		return
	end
	local weight = if type(name) == "string" then Moves.weight(name) else nil
	local low = type(name) == "string" and (string.find(name, "Body") or string.find(name, "Kick") or string.find(name, "Knee") or string.find(name, "Sweep")) ~= nil
	local at = part(victim, if low then "Torso" else "Head") or part(victim, "Torso")
	if not at then
		return
	end
	local way = (at.Position - me.Position) * Vector3.new(1, 0, 1)
	way = if way.Magnitude > 0.1 then way.Unit else me.CFrame.LookVector
	Effects.hit(at.Position - way * 0.5, way, if weight then math.clamp(weight.stop * 8, 0.35, 1.15) else 0.45, victim:GetAttribute("Guard") ~= true)
end)

local QUIET = { GetUp = true, GetUpFast = true, GetUpFront = true, Dodged = true, Dazed = true, DazedOff = true }
;(combat:WaitForChild("Hurt") :: RemoteEvent).OnClientEvent:Connect(function(move: any)
	local head = part(player.Character, "Head")
	if type(move) ~= "string" or QUIET[move] or not head then
		return
	end
	local blocked = move == "BlockHit" or move == "PerfectBlock" or move == "GuardBreak"
	local from = if string.find(move, "^HitBack") then head.CFrame.LookVector else -head.CFrame.LookVector
	Effects.hit(head.Position - from * 0.6, from, if move == "Knockdown" then 1.1 elseif blocked then 0.4 else 0.6, not blocked)
end)
