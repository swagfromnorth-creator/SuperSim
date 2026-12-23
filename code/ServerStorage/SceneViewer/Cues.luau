-- Your own sounds on clips and scenes, for trying things out.
-- A clip's are kept in ServerStorage.ViewerSounds (one StringValue per clip,
-- saved with the place) and are heard wherever the viewer plays that clip; a
-- scene's are kept in the scene itself.
--   { auto = false to silence the game's own sounds, list = { sound } }
--   sound = { id or kind (+ take), name, at, volume, pitch, vary, loudVary, skip, long, fade, off }
--   at = seconds into the clip (a scene: into the scene). vary, loudVary = share either way.
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Data = require(script.Parent.Data)
local Noise = require(script.Parent.Noise)
local Cues = { state = {} } -- state[id] = "ok" | "bad" | nil while loading

local FOLDER = "ViewerSounds"
local read = {} -- what was read, until the value changes
function Cues.record(clip)
	local folder = ServerStorage:FindFirstChild(FOLDER)
	local value = folder and folder:FindFirstChild(clip)
	if not value then return nil end
	local was = read[clip]
	if not was or was.raw ~= value.Value then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, value.Value)
		was = { raw = value.Value, data = if ok and type(data) == "table" then data else { list = {} } }
		was.data.list = was.data.list or {}
		read[clip] = was
		Cues.load(was.data.list)
	end
	return was.data
end
function Cues.keep(clip, data)
	local folder = ServerStorage:FindFirstChild(FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER
		folder.Parent = ServerStorage
	end
	local value = folder:FindFirstChild(clip)
	if #data.list == 0 and data.auto ~= false then
		if value then value:Destroy() end
		read[clip] = nil
		return
	end
	if not value then
		value = Instance.new("StringValue")
		value.Name = clip
		value.Parent = folder
	end
	value.Value = HttpService:JSONEncode(data)
	read[clip] = { raw = value.Value, data = data }
end

-- Downloads them ahead, so they're on time from the first go.
function Cues.load(list, done)
	for _, s in list do
		local id = s.id
		if id and not Cues.state[id] then
			task.spawn(function()
				local sound = Instance.new("Sound")
				sound.SoundId = "rbxassetid://" .. id
				ContentProvider:PreloadAsync({ sound }, function(_, status)
					Cues.state[id] = if status == Enum.AssetFetchStatus.Success then "ok" else "bad"
				end)
				sound:Destroy()
				if done then done() end
			end)
		end
	end
end

function Cues.play(host, s)
	local pitch = math.max((s.pitch or 1) * (1 + (math.random() * 2 - 1) * (s.vary or 0)), 0.05)
	local loud = (s.volume or 1) * (1 + (math.random() * 2 - 1) * (s.loudVary or 0))
	local sound
	if s.kind then
		local kind = Noise.Sounds.kinds[s.kind]
		if not kind then return end
		local take = s.take or math.random(#kind.takes)
		sound = Noise.Sounds.play(s.kind, host, { take = take })
		sound.Volume = kind.takes[take][2] * loud * 0.6
		sound.TimePosition = (kind.takes[take][3] or 0) + (s.skip or 0)
	else
		sound = Instance.new("Sound")
		sound.SoundId = "rbxassetid://" .. s.id
		sound.Volume = loud * 0.6 -- (like Noise.play)
		sound.Parent = host
		sound.TimePosition = s.skip or 0
		sound:Play()
		sound.Ended:Once(function() sound:Destroy() end)
	end
	sound.PlaybackSpeed = pitch
	if (s.long or 0) > 0 then
		task.delay(s.long, function()
			if not sound.Parent then return end
			if (s.fade or 0) > 0 then
				local out = TweenService:Create(sound, TweenInfo.new(s.fade), { Volume = 0 })
				out:Play()
				out.Completed:Wait()
			end
			sound:Destroy()
		end)
	end
	return sound
end

-- When a clip starts in the scene, and how often it comes round (loops only).
function Cues.start(seg)
	local info = Data.clip(seg.clip)
	local every = info and info.loop and info.length or nil
	local at = seg.at
	if at < 0 and every then at += math.ceil(-at / every - 0.001) * every end
	return at, every
end

-- Calls play(sound) for everything of yours after a, up to b.
function Cues.between(plan, scene, a, b, play)
	for _, st in plan.people do
		for _, seg in st.segs do
			local mine = Cues.record(seg.clip) or Cues.record((seg.clip:gsub("Move$", "")))
			if not mine or #mine.list == 0 then continue end
			local from, every = Cues.start(seg)
			for _, s in mine.list do
				local at = from + s.at
				if every and at <= a then at += (math.floor((a - at) / every) + 1) * every end
				if not s.off and at > a and at <= b and (not every or at < seg.upTo) then play(s) end
			end
		end
	end
	for _, s in scene.sounds or {} do
		if not s.off and s.at > a and s.at <= b then play(s) end
	end
end

-- Are the game's own sounds silenced (for this clip, or all of it)?
function Cues.quiet(scene, clip)
	if scene.auto == false then return true end
	local main = scene.watching and Cues.record(scene.watching)
	if main and main.auto == false then return true end
	local own = clip and Cues.record(clip)
	return own ~= nil and own.auto == false
end
return Cues
