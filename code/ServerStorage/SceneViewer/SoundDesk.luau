-- The Sounds tab: put your own sounds on the clip or scene you're looking at.
-- start(ctx) gives back draw(), and marks() for the ticks on the play bar.
local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")
local Data = require(script.Parent.Data)
local Noise = require(script.Parent.Noise)
local Cues = require(script.Parent.Cues)
local Desk = {}

-- key, name, step, least, most, when it isn't set, shown times this, unit
local FIELDS = {
	{ "at", "When", 0.05, 0, 600, 0, 1, "s" },
	{ "volume", "Volume", 0.1, 0, 10, 1, 1, "" },
	{ "pitch", "Pitch", 0.05, 0.1, 4, 1, 1, "" },
	{ "vary", "Random pitch, up or down", 0.02, 0, 0.9, 0, 100, "%" },
	{ "loudVary", "Random volume, up or down", 0.05, 0, 0.9, 0, 100, "%" },
	{ "skip", "Skip the start", 0.05, 0, 600, 0, 1, "s" },
	{ "long", "Stop after (0 = play it all)", 0.1, 0, 60, 0, 1, "s" },
	{ "fade", "Fade out when it stops", 0.1, 0, 10, 0, 1, "s" },
}
local MARK, MARK_ON = Color3.fromRGB(255, 176, 66), Color3.fromRGB(255, 255, 255)

function Desk.start(ctx)
	local C, U, make, round, label, button, box, scroller = ctx.C, ctx.U, ctx.make, ctx.round, ctx.label, ctx.button, ctx.box, ctx.scroller
	local host = ctx.host
	local chosen = nil -- the sound being edited
	local adding = false -- picking one from the lists
	local source, find, onlyPro = "The game's", "", true
	local found, searching, searched = {}, false, nil
	local scrolled = 0
	local ticks = {}
	local desk = {}

	------------------------------------------------------------ whose sounds these are
	local function record()
		local scene = ctx.scene()
		if scene.watching then return Cues.record(scene.watching) or { list = {} } end
		scene.sounds = scene.sounds or {}
		return { list = scene.sounds, auto = scene.auto }
	end
	local function keep(data)
		local scene = ctx.scene()
		if scene.watching then
			Cues.keep(scene.watching, data)
		else
			ctx.own()
			scene.sounds, scene.auto = data.list, data.auto
			ctx.save()
		end
		desk.marks()
	end
	-- Sounds count from the start of the clip; the play bar from the start of what you see.
	local function shift()
		local scene, plan = ctx.scene(), ctx.stage.plan
		if not scene.watching then return 0, nil end
		local rest
		for _, st in plan.people do
			for _, seg in st.segs do
				if seg.clip == scene.watching then
					if seg.k > 0 then return Cues.start(seg) end
					rest = rest or seg
				end
			end
		end
		if rest then return Cues.start(rest) end
		return 0, nil
	end
	local function toBar(s) return s.at + (shift()) end
	local function setTime(s, x)
		local by, every = shift()
		x = math.clamp(x, 0, math.max(ctx.stage.plan.length - 0.01, 0)) - by
		s.at = math.round((if every then x % every else x) * 1000) / 1000
	end
	local function add(s)
		local data = record()
		s.volume, s.pitch, s.vary = s.volume or 1, s.pitch or 1, s.vary or 0
		setTime(s, ctx.time())
		table.insert(data.list, s)
		chosen, adding = s, false
		keep(data)
		Cues.load({ s }, function() if ctx.open() then desk.draw() end end)
		Cues.play(host, s)
		desk.draw()
	end

	------------------------------------------------------------ ticks on the play bar
	local drag = nil
	function desk.marks()
		for _, m in ticks do m:Destroy() end
		ticks = {}
		if not ctx.stage.plan or not ctx.scene() then return end
		for _, s in record().list do
			local m = round(make("TextButton", { Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Size = U(0, if s == chosen then 9 else 7, 0, 20), Position = U(math.clamp(toBar(s) / ctx.stage.plan.length, 0, 1), 0, 0.5, 0), BackgroundColor3 = if s == chosen then MARK_ON else MARK, BackgroundTransparency = if s.off then 0.6 else 0, ZIndex = 4 }, ctx.bar), 3)
			m.InputBegan:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = { s = s, mark = m, from = i.Position.X } end
			end)
			table.insert(ticks, m)
		end
	end
	local function moved(i)
		if not drag or i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
		if not drag.going and math.abs(i.Position.X - drag.from) < 3 then return end
		drag.going = true
		local x = math.clamp((i.Position.X - ctx.bar.AbsolutePosition.X) / math.max(ctx.bar.AbsoluteSize.X, 1), 0, 1)
		setTime(drag.s, x * ctx.stage.plan.length)
		drag.mark.Position = U(x, 0, 0.5, 0)
	end
	local function dropped(i)
		if not drag or i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		local was = drag
		drag = nil
		chosen, adding = was.s, false
		if was.going then keep(record()) else desk.marks() end
		ctx.goTo() -- opens this tab if another is open
	end
	for _, o in { ctx.root, ctx.bar } do
		o.InputChanged:Connect(moved)
		o.InputEnded:Connect(dropped)
	end

	------------------------------------------------------------ choosing a sound
	local function search()
		if searching or find == "" then return end
		searching, searched, found = true, find .. tostring(onlyPro), {}
		desk.draw()
		task.spawn(function()
			local seen, problem = {}, nil
			for _, how in { { "SearchKeyword", find }, { "Title", find }, { "SearchKeyword", find .. " sfx" } } do
				local params = Instance.new("AudioSearchParams")
				params[how[1]] = how[2]
				if onlyPro then params.Artist = "Pro Sound Effects" end
				local ok, pages = pcall(function() return AssetService:SearchAudio(params) end)
				if not ok then problem = pages continue end
				for page = 1, 4 do
					for _, item in pages:GetCurrentPage() do
						-- the search also gives things that have nothing to do with it
						local about, fits = (item.Title .. " " .. (item.Description or "")):lower(), 0
						for word in find:lower():gmatch("%w+") do if about:find(word, 1, true) then fits += 1 end end
						if fits > 0 and not seen[item.Id] then
							seen[item.Id] = true
							table.insert(found, { id = item.Id, name = (item.Title:gsub(" %(SFX%)$", "")), long = item.Duration, fits = fits, n = #found })
						end
					end
					if pages.IsFinished or not pcall(function() pages:AdvanceToNextPageAsync() end) then break end
				end
			end
			table.sort(found, function(a, b) if a.fits ~= b.fits then return a.fits > b.fits end return a.n < b.n end)
			for _, item in found do item.fits, item.n = nil, nil end
			searching = false
			if problem and #found == 0 then warn("[Scene Viewer] search:", problem) end
			if ctx.open() then desk.draw() end
		end)
	end
	local function choices()
		local list = {}
		if source == "The game's" then
			for _, g in Noise.Sounds.groups do
				local kinds = {}
				for kind, info in Noise.Sounds.kinds do if info.group == g then table.insert(kinds, kind) end end
				table.sort(kinds)
				for _, kind in kinds do
					local takes = #Noise.Sounds.kinds[kind].takes
					local vary = Noise.Sounds.kinds[kind].pitch
					if takes > 1 then table.insert(list, { kind = kind, vary = vary, name = Data.nice(kind) .. ", any of " .. takes }) end
					for take = 1, takes do table.insert(list, { kind = kind, take = take, vary = vary, name = Data.nice(kind) .. " " .. take }) end
				end
			end
		elseif source == "Earlier picks" then
			local picks = ServerStorage:FindFirstChild("SoundPicks")
			for _, f in picks and picks:GetChildren() or {} do
				for _, s in f:GetChildren() do
					local id = s:IsA("Sound") and tonumber(s.SoundId:match("%d+"))
					if id then table.insert(list, { id = id, name = Data.nice(f.Name) .. " " .. s.Name, volume = math.round(s.Volume * 100) / 100, skip = tonumber(s:GetAttribute("Start")) or 0 }) end
				end
			end
			table.sort(list, function(a, b) return a.name < b.name end)
		else
			return found
		end
		if find == "" then return list end
		local some = {}
		for _, s in list do if s.name:lower():find(find:lower(), 1, true) then table.insert(some, s) end end
		return some
	end
	local function drawAdding(page)
		button(page, "Back", U(0, 60, 0, 26), U(1, -60, 0, 0), function() adding = false desk.draw() end)
		label(page, string.format("Add a sound at %.2f s", ctx.time()), U(1, -70, 0, 26), nil, C.text, { Font = Enum.Font.GothamBold })
		for n, name in { "The game's", "Earlier picks", "Search Roblox" } do
			button(page, name, U(1 / 3, -4, 0, 26), U((n - 1) / 3, (n - 1) * 2, 0, 32), function() source = name desk.draw() end, if source == name then C.hot else C.row)
		end
		local online = source == "Search Roblox"
		box(page, find, if online then "Type a sound, then press Enter" else "Find", U(1, 0, 0, 28), U(0, 0, 0, 64), function(text)
			if text == find then return end
			find = text
			if online then search() else desk.draw() end
		end)
		local top = 98
		if online then
			button(page, if onlyPro then "Only Pro Sound Effects: on" else "Only Pro Sound Effects: off (check you may use it)", U(1, 0, 0, 24), U(0, 0, 0, top), function()
				onlyPro = not onlyPro
				if find ~= "" then search() else desk.draw() end
			end, if onlyPro then C.hot else C.row)
			top += 30
			if find ~= "" and searched ~= find .. tostring(onlyPro) and not searching then search() return end
		end
		local list = scroller(page, U(1, 0, 1, -top), U(0, 0, 0, top))
		local all = choices()
		if #all == 0 then
			label(list, if searching then "Searching" elseif online and find == "" then "Results show up here." else "Nothing by that name.", U(1, 0, 0, 30), nil, C.dim)
		end
		for n, s in all do
			local r = button(list, "", U(1, -8, 0, 26), nil, function()
				local try = table.clone(s)
				try.long = nil
				Cues.play(host, try)
			end)
			r.LayoutOrder = n
			label(r, s.name, U(1, -106, 1, 0), U(0, 10, 0, 0))
			if online and s.long then label(r, s.long .. "s", U(0, 36, 1, 0), U(1, -94, 0, 0), C.dim, { TextXAlignment = Enum.TextXAlignment.Right, TextSize = 12 }) end
			button(r, "Add", U(0, 46, 0, 20), U(1, -50, 0, 3), function()
				local new = table.clone(s)
				new.long = nil
				add(new)
			end, C.hot).Name = "Add " .. s.name
		end
	end

	------------------------------------------------------------ the list
	local function drawFields(list, s, order)
		local card = round(make("Frame", { Size = U(1, -8, 0, #FIELDS * 27 + 66), BackgroundColor3 = C.panel, LayoutOrder = order }, list))
		box(card, s.name or "", "Name", U(1, -12, 0, 24), U(0, 6, 0, 6), function(text) if text ~= s.name then s.name = text keep(record()) desk.draw() end end).BackgroundColor3 = C.back
		for n, f in FIELDS do
			local key, by, times = f[1], f[3], f[7]
			local y = 9 + n * 27
			label(card, f[2], U(1, -176, 0, 24), U(0, 8, 0, y), C.dim, { TextSize = 12 })
			local function now() return if key == "at" then toBar(s) else s[key] or f[6] end
			local function set(v)
				v = math.clamp(v, f[4], f[5])
				if key == "at" then setTime(s, v) else s[key] = math.round(v * 1000) / 1000 end
				keep(record())
				desk.draw()
			end
			local function step(way)
				set(now() + way * by)
				if key ~= "at" then Cues.play(host, s) end
			end
			button(card, "-", U(0, 26, 0, 24), U(1, -164, 0, y), function() step(-1) end).Name = key .. "-"
			local b = box(card, string.format(if times == 100 then "%.0f" else "%.2f", now() * times) .. f[8], "", U(0, 62, 0, 24), U(1, -135, 0, y), function(text)
				local v = tonumber((text:gsub("[^%d%.%-]", "")))
				if v and math.abs(v / times - now()) > 0.0051 / times then set(v / times) end
			end)
			b.BackgroundColor3, b.TextXAlignment = C.back, Enum.TextXAlignment.Center
			button(card, "+", U(0, 26, 0, 24), U(1, -70, 0, y), function() step(1) end).Name = key .. "+"
			if key == "at" then
				button(card, "Here", U(0, 36, 0, 24), U(1, -41, 0, y), function() set(ctx.time()) end, C.hot).TextSize = 11
			end
		end
		local y = #FIELDS * 27 + 36
		button(card, "Copy", U(0.5, -9, 0, 24), U(0, 6, 0, y), function()
			local new = table.clone(s)
			local data = record()
			table.insert(data.list, new)
			chosen = new
			setTime(new, math.min(toBar(s) + 0.1, ctx.stage.plan.length))
			keep(data)
			desk.draw()
		end)
		button(card, "Delete", U(0.5, -9, 0, 24), U(0.5, 3, 0, y), function()
			local data = record()
			local at = table.find(data.list, s)
			if at then table.remove(data.list, at) end
			chosen = nil
			keep(data)
			desk.draw()
		end, C.bad)
	end

	function desk.draw()
		local page = ctx.page
		if not ctx.open() then return end
		for _, c in page:GetChildren() do
			if c.Name == "SoundList" then scrolled = c.CanvasPosition.Y end
			c:Destroy()
		end
		if adding then return drawAdding(page) end
		local scene, data = ctx.scene(), record()
		label(page, scene.title or "Scene", U(1, 0, 0, 22), nil, C.text, { Font = Enum.Font.GothamBold })
		button(page, "+ Add a sound here", U(0.5, -3, 0, 28), U(0, 0, 0, 26), function() ctx.pause() adding = true desk.draw() end, C.hot)
		local auto = data.auto ~= false
		button(page, if auto then "Game's sounds: on" else "Game's sounds: off", U(0.5, -3, 0, 28), U(0.5, 3, 0, 26), function()
			data.auto = if auto then false else nil
			keep(data)
			desk.draw()
		end, if auto then C.hot else C.row)
		box(page, "", "Or paste a sound's ID or link", U(1, 0, 0, 28), U(0, 0, 0, 60), function(text, b)
			local id = tonumber(text:match("%d%d%d+"))
			if id then b.Text = "" add({ id = id, name = "Sound " .. id }) elseif text ~= "" then b.Text = "" end
		end)
		local list = scroller(page, U(1, 0, 1, -96), U(0, 0, 0, 96))
		list.Name = "SoundList"
		if #data.list == 0 then
			label(list, "None of your own yet. Stop the clip where you want one, then add it. Drag the orange ticks on the bar below to move them.", U(1, -8, 0, 56), nil, C.dim, { TextWrapped = true })
		end
		table.sort(data.list, function(a, b) return a.at < b.at end)
		if chosen and not table.find(data.list, chosen) then chosen = nil end
		for n, s in data.list do
			local r = button(list, "", U(1, -8, 0, 28), nil, function() chosen = if chosen == s then nil else s desk.draw() desk.marks() end, if s == chosen then C.hot else C.row)
			r.LayoutOrder = n * 2
			local bad = s.id and Cues.state[s.id] == "bad"
			label(r, string.format("%.2f", toBar(s)), U(0, 36, 1, 0), U(0, 8, 0, 0), if s == chosen then C.text else C.dim, { TextSize = 12 })
			label(r, (s.name or "Sound") .. (if bad then " (won't load)" else ""), U(1, -140, 1, 0), U(0, 46, 0, 0), nil, { TextTransparency = if s.off then 0.5 else 0 })
			button(r, "Hear", U(0, 42, 0, 22), U(1, -86, 0, 3), function() Cues.play(host, s) end, C.panel)
			button(r, if s.off then "Off" else "On", U(0, 36, 0, 22), U(1, -40, 0, 3), function()
				s.off = if s.off then nil else true
				keep(data)
				desk.draw()
			end, C.panel)
			if s == chosen then drawFields(list, s, n * 2 + 1) end
		end
		task.defer(function() if list.Parent then list.CanvasPosition = Vector2.new(0, scrolled) end end)
	end
	function desk.reset() chosen, adding, scrolled = nil, false, 0 desk.marks() end
	return desk
end
return Desk
