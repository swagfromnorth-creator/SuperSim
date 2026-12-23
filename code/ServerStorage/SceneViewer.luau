-- SuperSim Scene Viewer: watch any clip, or set people up and play them
-- together, in Studio without running the game. The little plugin on the
-- toolbar opens this with start(plugin, parentGui). Your scenes are kept in
-- ServerStorage.ViewerScenes and saved with the place.
--   Data   what goes with what     Sim    who is where at any moment
--   Stage  the people in the world Scenes the ready-made ones
--   Noise  what it sounds like
--   Cues   your own sounds on it    SoundDesk  the tab you set them up in
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")
local ServerStorage = game:GetService("ServerStorage")
local Data = require(script.Data)
local Sim = require(script.Sim)
local Stage = require(script.Stage)
local Scenes = require(script.Scenes)
local Noise = require(script.Noise)
local Cues = require(script.Cues)
local SoundDesk = require(script.SoundDesk)

local C = {
	back = Color3.fromRGB(24, 26, 31), panel = Color3.fromRGB(33, 36, 43), row = Color3.fromRGB(41, 45, 54), line = Color3.fromRGB(58, 63, 75),
	text = Color3.fromRGB(232, 235, 240), dim = Color3.fromRGB(150, 157, 170), hot = Color3.fromRGB(64, 132, 246), bad = Color3.fromRGB(196, 74, 74),
}
local Viewer = {}

function Viewer.start(plugin, host)
	local alive = true
	local links = {}
	local stage = Stage.new()
	local looks = Stage.looks()
	local tab, scene, mine, chosen = "Watch", nil, nil, 1
	local clip, group, find, both = nil, "All", "", true
	local t, playing, speed, looping = 0, true, 1, true
	local loud = true -- sounds on
	local picking = nil -- "add" while choosing a move for someone
	local draw, drawList, desk
	local clicks = {} -- so tests can press buttons

	---------------------------------------------------------------- little gui helpers
	local function make(class, props, parent)
		local o = Instance.new(class)
		for k, v in props do o[k] = v end
		if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
		o.Parent = parent
		return o
	end
	local function round(o, r) make("UICorner", { CornerRadius = UDim.new(0, r or 5) }, o) return o end
	local function label(parent, text, size, pos, color, props)
		local l = make("TextLabel", { BackgroundTransparency = 1, Text = text, Size = size, Position = pos or UDim2.new(), TextColor3 = color or C.text, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, parent)
		for k, v in props or {} do l[k] = v end
		return l
	end
	local function button(parent, text, size, pos, click, color)
		local b = round(make("TextButton", { Text = text, Size = size, Position = pos or UDim2.new(), BackgroundColor3 = color or C.row, TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 13, AutoButtonColor = true, TextTruncate = Enum.TextTruncate.AtEnd }, parent))
		b.Activated:Connect(click)
		clicks[b] = click
		return b
	end
	local function box(parent, text, hint, size, pos, done)
		local b = round(make("TextBox", { Text = text, PlaceholderText = hint, Size = size, Position = pos, BackgroundColor3 = C.row, TextColor3 = C.text, PlaceholderColor3 = C.dim, Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false }, parent))
		if done then b.FocusLost:Connect(function() done(b.Text, b) end) end
		return b
	end
	local function scroller(parent, size, pos, across)
		local s = make("ScrollingFrame", { Size = size, Position = pos, BackgroundTransparency = 1, ScrollBarThickness = across and 3 or 6, ScrollBarImageColor3 = C.line, CanvasSize = UDim2.new(), AutomaticCanvasSize = across and Enum.AutomaticSize.X or Enum.AutomaticSize.Y, ScrollingDirection = across and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y }, parent)
		make("UIListLayout", { Padding = UDim.new(0, across and 5 or 3), FillDirection = across and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder }, s)
		return s
	end
	local function U(sx, ox, sy, oy) return UDim2.new(sx, ox, sy, oy) end

	local root = make("Frame", { Name = "SceneViewer", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.back, Active = true }, host)
	local head = make("Frame", { Size = U(1, -16, 0, 30), Position = U(0, 8, 0, 8), BackgroundTransparency = 1 }, root)
	local page = make("Frame", { Size = U(1, -16, 1, -138), Position = U(0, 8, 0, 46), BackgroundTransparency = 1 }, root)
	local foot = make("Frame", { Size = U(1, 0, 0, 86), Position = U(0, 0, 1, -86), BackgroundColor3 = C.panel }, root)

	---------------------------------------------------------------- your scenes
	local function store()
		local f = ServerStorage:FindFirstChild("ViewerScenes")
		if not f then f = make("Folder", { Name = "ViewerScenes" }, ServerStorage) end
		return f
	end
	local function save()
		if mine and mine.Parent then mine.Value = HttpService:JSONEncode({ people = scene.people, len = scene.len, sounds = scene.sounds, auto = scene.auto }) end
	end
	local function freeName(want)
		local name, n = want, 2
		while store():FindFirstChild(name) do name = want .. " " .. n n += 1 end
		return name
	end
	-- A ready-made scene turns into your own copy the first time you change it.
	local function own()
		if mine then return end
		mine = make("StringValue", { Name = freeName((scene.title or "Scene") .. " (mine)") }, store())
		scene.title = mine.Name
	end
	local function show(s, keepCamera)
		scene, chosen, t, playing = s, 1, 0, true
		stage:load(s)
		stage:pose(0)
		if not keepCamera then stage:frame() end
		Cues.load(s.sounds or {})
		if desk then desk.reset() end
	end
	local function changed()
		own()
		save()
		stage:refresh()
		stage:pose(math.min(t, stage.plan.length))
		desk.marks()
		draw()
	end
	local framed = false
	local function watch(name)
		clip, mine = name, nil
		local wide = #(scene and scene.people or {})
		local s = Scenes.watch(name, both)
		s.title, s.watching = Data.nice(name), name
		local was = stage.reach
		show(s, framed and wide == #s.people)
		framed = true
	end

	---------------------------------------------------------------- the clip list (both tabs use it)
	local function clipList(parent, top, choose)
		local search = box(parent, find, "Search animations", U(1, 0, 0, 28), U(0, 0, 0, top))
		local chips = scroller(parent, U(1, 0, 0, 28), U(0, 0, 0, top + 34), true)
		local list = scroller(parent, U(1, 0, 1, -(top + 68)), U(0, 0, 0, top + 68))
		local function fill()
			for _, r in list:GetChildren() do if r:IsA("GuiObject") then r:Destroy() end end
			local n = 0
			for _, name in Data.names() do
				local g = Data.group(name)
				local text = (Data.nice(name) .. " " .. name):lower()
				if (group == "All" or group == g) and (find == "" or text:find(find:lower(), 1, true)) then
					n += 1
					local info = Data.clip(name)
					local r = button(list, "", U(1, -8, 0, 26), nil, function() choose(name) end, if name == clip and tab == "Watch" then C.hot else C.row)
					r.LayoutOrder = n
					label(r, Data.nice(name), U(1, -120, 1, 0), U(0, 10, 0, 0))
					local with = Data.pairs[name] or Data.causedBy[name]
					label(r, (with and "2 people   " or "") .. (info.loop and "loops" or string.format("%.1fs", info.length)), U(0, 104, 1, 0), U(1, -112, 0, 0), C.text, { TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 0.35, TextSize = 12 })
				end
			end
			if n == 0 then label(list, "Nothing by that name.", U(1, 0, 0, 30), nil, C.dim) end
		end
		local function fillChips()
			for _, r in chips:GetChildren() do if r:IsA("GuiObject") then r:Destroy() end end
			for n, g in Data.groups do
				local b = button(chips, g, U(0, 0, 0, 24), nil, function() group = g fillChips() fill() end, group == g and C.hot or C.row)
				b.AutomaticSize = Enum.AutomaticSize.X
				b.LayoutOrder = n
				b.TextTruncate = Enum.TextTruncate.None
				make("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, b)
			end
		end
		search:GetPropertyChangedSignal("Text"):Connect(function() if search.Text ~= find then find = search.Text fill() end end)
		fillChips()
		fill()
		drawList = fill
	end

	---------------------------------------------------------------- watch tab
	local function drawWatch()
		button(page, both and "With the other person: on" or "With the other person: off", U(1, 0, 0, 26), nil, function()
			both = not both
			if clip then watch(clip) end
			draw()
		end, both and C.hot or C.row)
		clipList(page, 32, function(name) watch(name) draw() end)
	end

	---------------------------------------------------------------- scenes tab
	local function linked(i, step) -- the reaction that belongs to a hit
		if not step.target then return nil end
		local other = scene.people[step.target]
		for k, s in other and other.steps or {} do
			if s.by == i and s.cause == step.clip and math.abs(s.at - step.at - Data.startOf(step.clip)) < 0.02 then return other, k, s end
		end
	end
	local function removeStep(i, k)
		local step = scene.people[i].steps[k]
		local other, ok = linked(i, step)
		table.remove(scene.people[i].steps, k)
		if other then table.remove(other.steps, ok) end
	end
	local function removePerson(i)
		for n, p in scene.people do
			for k = #p.steps, 1, -1 do
				local s = p.steps[k]
				if s.target == i or s.by == i then table.remove(p.steps, k)
				else
					if s.target and s.target > i then s.target -= 1 end
					if s.by and s.by > i then s.by -= 1 end
				end
			end
		end
		table.remove(scene.people, i)
	end
	local function nearest(i)
		stage.plan = Sim.compile(scene)
		local me, best, far = stage.plan.people[i], nil, 30
		for n, st in stage.plan.people do
			local d = (st.pos - me.pos).Magnitude
			if n ~= i and d < far then best, far = n, d end
		end
		return best
	end
	local function nameOf(look) return (look:gsub("npc:", "Citizen "):gsub("(%l)(%u)", "%1 %2")) end
	local RESTS = { "Idle", "FightStance", "LTalk", "LListen", "LText", "LWait", "LLeanWall", "LSitChair", "LSitStool", "LCatchBreath", "Dazed", "Watch", "Cower", "InjuredIdle", "HurtArmIdle", "DizzyIdle", "HurtSitWall", "SickIdle", "LSickChair", "FlyHover" }
	local HOLDS = { "nothing", "Phone", "CoffeeCup", "ShopBag", "StockBox", "Tray", "PlateFood", "Broom", "Mop", "Bucket", "WorkBag", "Newspaper", "Clipboard", "Towel", "Cigarette", "WaterBottle", "Dumbbell", "Cash" }
	local function cycle(list, now, by)
		local at = table.find(list, now) or 1
		return list[(at - 1 + by) % #list + 1]
	end

	local pickWalk
	local function drawScenes()
		if picking and scene.people[chosen] then
			label(page, "Add a move for person " .. chosen, U(1, -80, 0, 26), nil, C.text, { Font = Enum.Font.GothamBold })
			button(page, "Back", U(0, 70, 0, 26), U(1, -70, 0, 0), function() picking = nil draw() end)
			clipList(page, 32, function(name)
				picking = nil
				local who, other = scene.people[chosen], Data.pairs[name] and nearest(chosen) or nil
				if Data.isFight(name) then
					for _, p in { who, scene.people[other or 0] } do if p.rest == "Idle" then p.rest = "FightStance" end end
				end
				local first = #who.steps == 0 and (not other or #scene.people[other].steps == 0)
				Sim.move(scene, chosen, name, if first then 0.4 else nil, other)
				local from = 0
				for _, st in who.steps do if st.clip == name then from = st.at end end
				t, playing = math.max(from - 0.4, 0), true
				changed()
			end)
			return
		end
		-- which scene
		local bar = scroller(page, U(1, 0, 0, 96), U(0, 0, 0, 0))
		local n = 0
		for _, v in store():GetChildren() do
			n -= 1
			local on = mine == v
			local r = button(bar, "   " .. v.Name, U(1, -8, 0, 24), nil, function()
				local s = HttpService:JSONDecode(v.Value)
				s.title, mine = v.Name, v
				show(s)
				draw()
			end, on and C.hot or C.row)
			r.TextXAlignment = Enum.TextXAlignment.Left
			r.LayoutOrder = n
		end
		for k, s in Scenes.list do
			local r = button(bar, "   " .. s[1], U(1, -8, 0, 24), nil, function()
				local made = s[2]()
				made.title, mine = s[1], nil
				show(made)
				draw()
			end, (not mine and scene and scene.title == s[1]) and C.hot or C.row)
			r.TextXAlignment = Enum.TextXAlignment.Left
			r.LayoutOrder = k
		end
		button(page, "New empty scene", U(0.5, -3, 0, 26), U(0, 0, 0, 102), function()
			mine = make("StringValue", { Name = freeName("My scene") }, store())
			show({ title = mine.Name, people = { Scenes.person(looks[math.random(#looks)], 0, 2, 0), Scenes.person(looks[math.random(#looks)], 0, -2, 180) } })
			save()
			draw()
		end)
		if mine then
			box(page, mine.Name, "Name", U(0.5, -36, 0, 26), U(0.5, 3, 0, 102), function(text)
				if text ~= "" and text ~= mine.Name then mine.Name = freeName(text) scene.title = mine.Name draw() end
			end)
			local sure = false
			local del del = button(page, "X", U(0, 28, 0, 26), U(1, -28, 0, 102), function()
				if not sure then sure = true del.Text = "Sure?" del.TextSize = 9 task.delay(3, function() sure = false if del.Parent then del.Text = "X" del.TextSize = 13 end end) return end
				mine:Destroy()
				mine = nil
				local made = Scenes.list[1][2]()
				made.title = Scenes.list[1][1]
				show(made)
				draw()
			end, C.bad)
		end
		if not scene then return end
		-- people
		local people = scroller(page, U(1, 0, 0, 30), U(0, 0, 0, 136), true)
		for i, p in scene.people do
			local b = button(people, " " .. i .. " ", U(0, 30, 0, 26), nil, function()
				chosen = i
				local rig = stage.rigs[i]
				if rig then Selection:Set({ rig.model }) end
				draw()
			end, i == chosen and C.hot or C.row)
			b.LayoutOrder = i
		end
		local plus = button(people, "+ Person", U(0, 74, 0, 26), nil, function()
			local far = 0
			for _, p in scene.people do far = math.max(far, p.x) end
			table.insert(scene.people, Scenes.person(looks[math.random(#looks)], #scene.people == 0 and 0 or far + 4, 0, 0))
			chosen = #scene.people
			changed()
			stage:frame()
		end)
		plus.LayoutOrder = 999
		local p = scene.people[chosen]
		if not p then return end
		local function picker(y, title, text, prev, next_)
			label(page, title, U(0, 62, 0, 26), U(0, 0, 0, y), C.dim)
			button(page, "<", U(0, 26, 0, 26), U(0, 64, 0, y), prev)
			local l = round(label(page, text, U(1, -126, 0, 26), U(0, 94, 0, y), C.text, { TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = C.panel }))
			button(page, ">", U(0, 26, 0, 26), U(1, -26, 0, y), next_)
			return l
		end
		picker(170, "Who", nameOf(p.look), function() p.look = cycle(looks, p.look, -1) changed() end, function() p.look = cycle(looks, p.look, 1) changed() end)
		local function rest(by) return function() p.rest = cycle(RESTS, p.rest, by) changed() end end
		picker(200, "Waiting", Data.nice(p.rest), rest(-1), rest(1))
		local function held(by) return function() local v = cycle(HOLDS, p.props[1] or "nothing", by) p.props = v == "nothing" and {} or { v } changed() end end
		picker(230, "Holding", Data.nice(p.props[1] or "nothing"), held(-1), held(1))
		local w = 1 / 4
		button(page, "+ Move", U(w, -4, 0, 28), U(0, 0, 0, 264), function() picking = "add" draw() end, C.hot)
		local walk walk = button(page, "+ Walk to", U(w, -4, 0, 28), U(w, 0, 0, 264), function() walk.Text = "Click floor" pickWalk() end, C.hot)
		button(page, "Turn", U(w, -4, 0, 28), U(2 * w, 0, 0, 264), function() p.face = (p.face + 45) % 360 changed() end)
		button(page, "Remove", U(w, 0, 0, 28), U(3 * w, 0, 0, 264), function() removePerson(chosen) chosen = math.max(1, chosen - 1) changed() end, C.bad)
		-- what they do
		local list = scroller(page, U(1, 0, 1, -298), U(0, 0, 0, 298))
		if #p.steps == 0 then
			label(list, "No moves yet: they just wait. Drag them around with Studio's Move tool.", U(1, -8, 0, 40), nil, C.dim, { TextWrapped = true })
		end
		for k, s in p.steps do
			local r = round(make("Frame", { Size = U(1, -8, 0, 28), BackgroundColor3 = C.row, LayoutOrder = k }, list))
			local when = box(r, string.format("%.2f", s.at), "0", U(0, 52, 0, 22), U(0, 3, 0, 3), function(text, b)
				local v = tonumber(text)
				if not v then b.Text = string.format("%.2f", s.at) return end
				v = math.clamp(v, 0, 600)
				local _, _, reply = linked(chosen, s)
				if math.abs(v - s.at) < 0.005 then return end
				if reply then reply.at += v - s.at end
				s.at = v
				Sim.sort(p)
				if reply then Sim.sort(scene.people[s.target]) end
				changed()
			end)
			when.BackgroundColor3 = C.back
			label(r, Data.nice(s.clip) .. (s.target and ("  > person " .. s.target) or s.by and ("  < person " .. s.by) or ""), U(1, -140, 1, 0), U(0, 64, 0, 0))
			button(r, "See", U(0, 38, 0, 22), U(1, -72, 0, 3), function() t = math.max(s.at - 0.05, 0) end, C.panel)
			button(r, "X", U(0, 26, 0, 22), U(1, -30, 0, 3), function() removeStep(chosen, k) changed() end, C.panel).Name = "Step" .. k
		end
	end

	---------------------------------------------------------------- sounds tab
	local function drawSounds() desk.draw() end

	function draw()
		if not alive then return end
		for _, c in page:GetChildren() do c:Destroy() end
		for _, c in head:GetChildren() do c:Destroy() end
		for b in clicks do if not b.Parent then clicks[b] = nil end end
		drawList = nil
		for n, name in { "Watch", "Scenes", "Sounds" } do
			button(head, name, U(1 / 3, -4, 1, 0), U((n - 1) / 3, (n - 1) * 2, 0, 0), function()
				if tab == name then return end
				tab, picking = name, nil
				if name == "Scenes" and scene and not scene.watching then
					chosen = math.min(chosen, #scene.people) -- back from its sounds
				elseif name == "Watch" and scene and scene.watching then
					framed = true
				elseif name == "Scenes" then
					local made = Scenes.list[1][2]()
					made.title, mine = Scenes.list[1][1], nil
					show(made)
				elseif name == "Sounds" then
					playing = false
				else
					framed = false
					watch(clip or "FlowJab")
				end
				draw()
			end, tab == name and C.hot or C.row)
		end
		if tab == "Watch" then drawWatch() elseif tab == "Sounds" then drawSounds() else drawScenes() end
	end

	---------------------------------------------------------------- play bar
	local bar = round(make("TextButton", { Text = "", AutoButtonColor = false, Size = U(1, -16, 0, 14), Position = U(0, 8, 0, 8), BackgroundColor3 = C.back }, foot), 7)
	local done = round(make("Frame", { Size = U(0, 0, 1, 0), BackgroundColor3 = C.hot }, bar), 7)
	local dragging = false
	local function scrub(x) t = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1) * stage.plan.length playing = false end
	bar.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true scrub(i.Position.X) end end)
	bar.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
	root.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
	bar.InputChanged:Connect(function(i) if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then scrub(i.Position.X) end end)
	root.InputChanged:Connect(function(i) if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then scrub(i.Position.X) end end)
	desk = SoundDesk.start({
		C = C, U = U, make = make, round = round, label = label, button = button, box = box, scroller = scroller,
		host = host, root = root, page = page, bar = bar, stage = stage,
		scene = function() return scene end, time = function() return t end, own = own, save = save,
		open = function() return alive and tab == "Sounds" end,
		pause = function() playing = false end,
		goTo = function() if tab ~= "Sounds" then tab, picking = "Sounds", nil end draw() end,
	})
	local play = button(foot, "Pause", U(0, 58, 0, 24), U(0, 8, 0, 28), function()
		playing = not playing
		if playing and t >= stage.plan.length then t = 0 end
	end, C.hot)
	button(foot, "<", U(0, 24, 0, 24), U(0, 70, 0, 28), function() playing = false t = math.max(t - 1 / 30, 0) end)
	button(foot, ">", U(0, 24, 0, 24), U(0, 97, 0, 28), function() playing = false t = math.min(t + 1 / 30, stage.plan.length) end)
	local pace pace = button(foot, "Speed 1x", U(0, 74, 0, 24), U(0, 125, 0, 28), function() speed = cycle({ 1, 0.5, 0.25, 0.1, 2 }, speed, 1) pace.Text = "Speed " .. speed .. "x" end)
	local loop loop = button(foot, "Loop", U(0, 46, 0, 24), U(0, 203, 0, 28), function() looping = not looping loop.BackgroundColor3 = looping and C.hot or C.row end, C.hot)
	local hear hear = button(foot, "Sound", U(0, 52, 0, 24), U(0, 252, 0, 28), function() loud = not loud hear.BackgroundColor3 = loud and C.hot or C.row end, C.hot)
	local clock = label(foot, "", U(1, -316, 0, 24), U(0, 308, 0, 28), C.dim, { TextXAlignment = Enum.TextXAlignment.Right, TextSize = 12 })
	button(foot, "Look at them", U(1 / 3, -8, 0, 24), U(0, 8, 0, 57), function() stage:frame() end)
	local place place = button(foot, "Put in the city", U(1 / 3, -5, 0, 24), U(1 / 3, 3, 0, 57), function()
		if stage.sky then
			local cam = workspace.CurrentCamera
			local params = RaycastParams.new()
			params.FilterDescendantsInstances = { stage.folder }
			local city = _G.SceneViewerSpot or cam.CFrame -- the last view of the city, if the camera is at the sky stage
			local hit = workspace:Raycast(city.Position, city.LookVector * 600, params)
			if not hit then place.Text = "Look at a floor" task.delay(2, function() if place.Parent and stage.sky then place.Text = "Put in the city" end end) return end
			local look = city.LookVector * Vector3.new(1, 0, 1)
			look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
			stage:place(CFrame.lookAt(hit.Position, hit.Position + look))
			place.Text = "Back to the stage"
		else
			stage:place(nil)
			place.Text = "Put in the city"
		end
		stage:pose(t)
		stage:frame()
	end)
	local set set = button(foot, "Furniture: on", U(1 / 3, -11, 0, 24), U(2 / 3, 3, 0, 57), function()
		stage.furnitureOn = not stage.furnitureOn
		set.Text = stage.furnitureOn and "Furniture: on" or "Furniture: off"
		stage:decorate()
		for _, r in stage.rigs do r.last = nil end
	end)

	---------------------------------------------------------------- walk to: click a spot on the floor
	function pickWalk()
		if not plugin then return end
		local who = chosen
		plugin:Activate(true)
		local mouse = plugin:GetMouse()
		local link link = mouse.Button1Down:Connect(function()
			link:Disconnect()
			local ray = mouse.UnitRay
			local point
			if stage.sky then
				if ray.Direction.Y < -0.01 then point = ray.Origin + ray.Direction * ((stage.base.Y - ray.Origin.Y) / ray.Direction.Y) end
			else
				local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, stage.params)
				point = hit and hit.Position
			end
			plugin:Deactivate()
			local person = scene.people[who]
			if point and person then
				local at = stage.base:PointToObjectSpace(point)
				local start = Sim.rise(person, Sim.freeAt(person))
				local from = Sim.compile(scene).people[who].pos
				local to = { math.round(at.X * 10) / 10, math.round(at.Z * 10) / 10 }
				table.insert(person.steps, { at = math.round(start * 100) / 100, clip = "Walk", to = to, long = (Vector3.new(to[1], 0, to[2]) - from).Magnitude / 7 })
				Sim.sort(person)
				changed()
			else draw() end
		end)
		table.insert(links, link)
	end

	---------------------------------------------------------------- every frame
	local saveAt
	table.insert(links, RunService.Heartbeat:Connect(function(dt)
		if not alive or not stage.plan then return end
		local cam = workspace.CurrentCamera
		if (cam.CFrame.Position - Vector3.new(0, 1500, 0)).Magnitude > 500 then _G.SceneViewerSpot = cam.CFrame end
		local who = stage:moved()
		if who then
			if tab == "Scenes" then
				if not mine then own() draw() end
				saveAt = os.clock() + 0.5
			end
			stage.plan = Sim.compile(scene)
			for _, r in stage.rigs do r.last = nil end
		end
		if saveAt and os.clock() > saveAt then saveAt = nil save() stage:refresh() end
		if playing then
			local from = t
			t += dt * speed
			if loud then
				local ok, problem = pcall(Noise.between, stage.plan, scene, if from == 0 then -0.001 else from, t, function(i, kind, volume, of)
					if Cues.quiet(scene, of) then return end
					Noise.play(host, kind, volume, stage.rigs[i] and stage.rigs[i].model)
				end)
				if ok then
					ok, problem = pcall(Cues.between, stage.plan, scene, if from == 0 then -0.001 else from, t, function(s) Cues.play(host, s) end)
				end
				if not ok then warn("[Scene Viewer]", problem) loud = false end
			end
			if t >= stage.plan.length then
				if looping then t = 0 else t, playing = stage.plan.length, false end
			end
		end
		local ok, problem = pcall(stage.pose, stage, t)
		if not ok then warn("[Scene Viewer]", problem) playing = false end
		done.Size = U(t / stage.plan.length, 0, 1, 0)
		play.Text = playing and "Pause" or "Play"
		clock.Text = string.format("%.2f / %.1f s", t, stage.plan.length)
	end))
	-- clicking a person in the world picks them in the panel
	table.insert(links, Selection.SelectionChanged:Connect(function()
		if tab ~= "Scenes" or picking then return end
		local at = Selection:Get()[1]
		for i, rig in stage.rigs do
			if at and (at == rig.model or at:IsDescendantOf(rig.model)) and i ~= chosen then chosen = i draw() end
		end
	end))
	-- a clip was rebuilt with MoveBuilder, or a new one was made: show it
	local stale = false
	local function clipsChanged(c)
		Data.forget(c.Name)
		if stale then return end
		stale = true
		task.delay(0.3, function()
			stale = false
			if not alive then return end
			if drawList then drawList() end
			if scene then
				if tab == "Watch" and clip and Data.clip(clip) then watch(clip) else stage:refresh() end
			end
		end)
	end
	local Store = require(script.Parent.ClipStore:Clone())
	Store.sync()
	local animations = Store.full()
	-- a builder that still writes to ReplicatedStorage: take its clip in
	table.insert(links, game:GetService("ReplicatedStorage").Animations.ChildAdded:Connect(function(c)
		if not c:GetAttribute("Copy") then task.defer(Store.sync) end
	end))
	table.insert(links, animations.ChildAdded:Connect(clipsChanged))
	table.insert(links, animations.ChildRemoved:Connect(clipsChanged))

	watch("FlowJab")
	draw()

	local self = {}
	function self.stop()
		if not alive then return end
		alive = false
		for _, l in links do l:Disconnect() end
		stage:destroy()
		root:Destroy()
		if _G.SceneViewerSpot then workspace.CurrentCamera.CFrame = _G.SceneViewerSpot workspace.CurrentCamera.Focus = _G.SceneViewerSpot * CFrame.new(0, 0, -10) end
	end
	-- used for testing
	function self.debug() return { desk = desk, run = function(x) t, playing = x, true end, stage = stage, scene = scene, seek = function(x) t, playing = x, false end, watch = watch, page = page, foot = foot, head = head, t = t, mine = mine, press = function(text)
		for b, click in clicks do if b.Parent and b:IsDescendantOf(root) then
			local l = b:FindFirstChildOfClass("TextLabel")
			if b.Text == text or b.Name == text or (l and l.Text == text) then click() return true end
		end end
		return false
	end } end
	return self
end
return Viewer
