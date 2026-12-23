--!strict
-- The time of day. One game hour passes every MINUTE_SECONDS * 60 real
-- seconds (a whole day is 24 minutes). Lighting.ClockTime is the clock, so
-- the sun and the shadows move with it, and Markers.isOpen reads it for
-- opening hours. workspace attribute "Hour" mirrors it for client scripts.
-- In Studio, workspace attribute "ClockSpeed" (default 1) speeds it up.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local HOUR_SECONDS = 60
local START_HOUR = 11 -- late morning: the diner's busy, the shop and gym are open

local Clock = {}
Clock.HOUR_SECONDS = HOUR_SECONDS

function Clock.hour(): number
	return Lighting.ClockTime
end

-- Whole hours from now until hour h (wrapping past midnight).
function Clock.until_(h: number): number
	return (h - Lighting.ClockTime) % 24
end

function Clock.set(h: number)
	Lighting.ClockTime = h % 24
	workspace:SetAttribute("Hour", Lighting.ClockTime)
end

local started = false
function Clock.start()
	if started then
		return
	end
	started = true
	Clock.set(START_HOUR)
	local last = 0
	RunService.Heartbeat:Connect(function(dt)
		local speed = workspace:GetAttribute("ClockSpeed")
		local rate = if type(speed) == "number" then speed else 1
		Lighting.ClockTime = (Lighting.ClockTime + dt * rate / HOUR_SECONDS) % 24
		-- The attribute only every game minute or so: it replicates.
		local now = math.floor(Lighting.ClockTime * 60)
		if now ~= last then
			last = now
			workspace:SetAttribute("Hour", Lighting.ClockTime)
		end
	end)
end

return Clock
