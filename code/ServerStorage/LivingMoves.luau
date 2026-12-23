--!strict
-- Studio tool: poses for the Living City (jobs, meals, chores, breaks).
-- The game never runs this. Build with ServerStorage.LivingBuild.
-- Every clip is named L<Name>. Server.Living plays them through the "Clip" and
-- "Arms" attributes on a citizen (client: LivingClient). Keyframe markers say
-- when a prop changes hands ("hand"), a bite is taken ("bite"), and so on.
--
-- Standing clips keep both feet planted. Seated clips leave the root where the
-- server puts it (seat top + 1.5): the torso never moves, the legs go forward.

return function(B: any, rig: Model): ({ [string]: KeyframeSequence }, any)
	local feet = { ["Right Leg"] = { 0.55, 0.05, 0 }, ["Left Leg"] = { -0.55, -0.05, 0 } }
	-- Head pitch here: + looks DOWN (the builder's + tilts the head back, so it is
	-- flipped once, here; every clip below was written as + = down).
	local function P(torso: { number }, head: { number }, right: { number }, left: { number }, rl: { number }?, ll: { number }?): any
		local h = { -(head[1] or 0), head[2] or 0, head[3] or 0 }
		return { Torso = torso, Head = h, ["Right Arm"] = right, ["Left Arm"] = left, ["Right Leg"] = rl or {}, ["Left Leg"] = ll or {} }
	end
	local made: any = {}
	local partsOf: any = {}
	local function stand(name: string, loop: boolean, frames: { any })
		frames[1].stand = 1
		frames[1].feet = feet
		made[name], partsOf[name] = B.act(name, { loop = loop, frames = frames }, rig)
	end
	-- Seated: legs forward (chair 78, stool 52 so they clear the counter front).
	local function sitter(legs: number)
		local rl, ll = { legs, 0, 4 }, { legs, 0, -4 }
		return function(torso: { number }, head: { number }, right: { number }, left: { number }): any
			return P(torso, head, right, left, rl, ll)
		end
	end
	local function seated(name: string, loop: boolean, frames: { any })
		frames[1].stand = 0
		made[name], partsOf[name] = B.act(name, { loop = loop, frames = frames }, rig)
	end
	-- Arms only (the walk keeps the legs going): every other part has no weight.
	local function arms(name: string, poses: { { number } }, times: { number }, loop: boolean, keepHead: boolean?)
		local frames = {}
		for i, t in times do
			local pose = poses[i]
			table.insert(frames, { t = t, name = "A" .. i, free = true, pose = { Torso = {}, Head = {}, ["Right Arm"] = pose[1], ["Left Arm"] = pose[2] } })
		end
		local seq = B.build(name, { frames = frames, loop = loop }, rig)
		for _, item in seq:GetDescendants() do
			if item:IsA("Pose") and item.Name ~= "Right Arm" and item.Name ~= "Left Arm" then
				item.Weight = 0
			end
		end
		made[name] = seq
	end

	local rest = P({ 0, 0, 0 }, { 0 }, { 2, 0, 3 }, { 2, 0, -3 })

	------------------------------------------------------------ carrying (arms only)
	-- Tray on the right palm at shoulder height, left hand steadying it.
	arms("LCarryTray", { { { 66, 0, -8 }, { 66, 0, 8 } }, { { 68, 0, -8 }, { 68, 0, 8 } }, { { 66, 0, -8 }, { 66, 0, 8 } } }, { 0, 0.6, 1.2 }, true)
	-- Something held in front with both hands (a plate, a box).
	arms("LCarryFront", { { { 64, 0, -24 }, { 64, 0, 24 } }, { { 66, 0, -24 }, { 66, 0, 24 } }, { { 64, 0, -24 }, { 64, 0, 24 } } }, { 0, 0.6, 1.2 }, true)
	-- Heavy box: arms low under it.
	arms("LCarryBox", { { { 42, 0, -16 }, { 42, 0, 16 } }, { { 44, 0, -16 }, { 44, 0, 16 } }, { { 42, 0, -16 }, { 42, 0, 16 } } }, { 0, 0.5, 1.0 }, true)
	-- One thing in the right hand at the side (a bag, a bucket, a pot).
	arms("LCarryLow", { { { 6, 0, 6 }, { 8, 0, -4 } }, { { 4, 0, 6 }, { -8, 0, -4 } }, { { 6, 0, 6 }, { 8, 0, -4 } } }, { 0, 0.55, 1.1 }, true)
	-- Cup held up by the chest (coffee on the go).
	arms("LCarryCup", { { { 70, 0, -26 }, { 10, 0, -4 } }, { { 71, 0, -26 }, { -8, 0, -4 } }, { { 70, 0, -26 }, { 10, 0, -4 } } }, { 0, 0.55, 1.1 }, true)
	-- Mop or broom over the shoulder... held upright at the side.
	arms("LCarryPole", { { { 30, 0, -4 }, { 12, 0, -4 } }, { { 31, 0, -4 }, { -6, 0, -4 } }, { { 30, 0, -4 }, { 12, 0, -4 } } }, { 0, 0.55, 1.1 }, true)

	------------------------------------------------------------ standing everyday
	local waitA = P({ 0, 0, 1, 0.04, 0, 0 }, { 2, 0, 0 }, { 4, 0, 4 }, { 3, 0, -4 })
	stand("LWait", true, {
		{ t = 0, pose = waitA },
		{ t = 1.8, pose = P({ 0, 4, -1, -0.04, 0, 0 }, { 0, 22, 0 }, { 5, 0, 5 }, { 4, 0, -3 }) },
		{ t = 3.2, pose = P({ 0, 2, -1, -0.03, 0, 0 }, { -2, 14, 0 }, { 5, 0, 4 }, { 4, 0, -3 }) },
		{ t = 4.8, pose = P({ 0, -3, 1, 0.03, 0, 0 }, { 2, -20, 0 }, { 4, 0, 4 }, { 3, 0, -4 }) },
		{ t = 6.4, pose = waitA },
	})
	-- Forearms on a counter, weight on them.
	local leanA = P({ -24, 0, 0, 0, -0.15, -0.2 }, { -16, 0, 0 }, { 104, 0, -28 }, { 104, 0, 28 })
	stand("LLeanCounter", true, {
		{ t = 0, pose = leanA },
		{ t = 2.2, pose = P({ -24, 4, 2, 0, -0.15, -0.2 }, { -12, 18, 0 }, { 104, 0, -28 }, { 105, 0, 28 }) },
		{ t = 4.0, pose = P({ -25, -3, -1, 0, -0.15, -0.2 }, { -18, -10, 0 }, { 105, 0, -28 }, { 104, 0, 28 }) },
		{ t = 5.6, pose = leanA },
	})
	-- Back against a wall, arms folded, one look around.
	local wallA = P({ 6, 0, 0 }, { -4, 0, 0 }, { 72, 0, -46, 0, 0.05, -0.1 }, { 70, 0, 48, 0, 0.1, -0.15 })
	stand("LLeanWall", true, {
		{ t = 0, pose = wallA },
		{ t = 2.6, pose = P({ 6, 3, 0 }, { -2, 26, 0 }, { 72, 0, -46, 0, 0.05, -0.1 }, { 70, 0, 48, 0, 0.1, -0.15 }) },
		{ t = 4.4, pose = P({ 7, -2, 0 }, { -6, -18, 0 }, { 73, 0, -46, 0, 0.05, -0.1 }, { 70, 0, 48, 0, 0.1, -0.15 }) },
		{ t = 6.2, pose = wallA },
	})
	stand("LCheckWatch", false, {
		{ t = 0, pose = rest },
		{ t = 0.35, pose = P({ -2, 0, 0 }, { 26, 8, 0 }, { 50, 0, -38 }, { 2, 0, -3 }) },
		{ t = 1.2, pose = P({ -2, 0, 0 }, { 28, 8, 0 }, { 52, 0, -38 }, { 2, 0, -3 }) },
		{ t = 1.6, pose = rest },
	})
	stand("LStretch", false, {
		{ t = 0, pose = rest },
		{ t = 0.6, pose = P({ 10, 0, 0 }, { -16, 0, 0 }, { 170, 0, -8 }, { 170, 0, 8 }) },
		{ t = 1.5, pose = P({ 12, 0, 4 }, { -18, 0, 4 }, { 172, 0, -14 }, { 168, 0, 4 }) },
		{ t = 2.1, pose = P({ 12, 0, -4 }, { -18, 0, -4 }, { 168, 0, -4 }, { 172, 0, 14 }) },
		{ t = 2.8, pose = rest },
	})
	-- Coffee cup: sip now and then.
	local sipA = P({ 0, 0, 0 }, { 0, 0, 0 }, { 70, 0, -26 }, { 3, 0, -4 })
	stand("LSip", true, {
		{ t = 0, pose = sipA },
		{ t = 1.6, pose = sipA },
		{ t = 2.2, pose = P({ 3, 0, 0 }, { -8, 0, 0 }, { 128, 0, -38 }, { 3, 0, -4 }) },
		{ t = 2.9, pose = P({ 3, 0, 0 }, { -10, 0, 0 }, { 130, 0, -38 }, { 3, 0, -4 }) },
		{ t = 3.5, pose = sipA },
		{ t = 5.5, pose = P({ 0, 3, 0 }, { 2, 14, 0 }, { 70, 0, -26 }, { 3, 0, -4 }) },
		{ t = 7.0, pose = sipA },
	})
	-- Phone to the ear (calling someone, the police).
	local callA = P({ 0, 0, 0 }, { 4, 0, 6 }, { 150, 0, -40 }, { 40, 0, 36 })
	stand("LCall", true, {
		{ t = 0, pose = callA },
		{ t = 1.4, pose = P({ 0, 6, 0 }, { 2, 10, 6 }, { 150, 0, -40 }, { 52, 0, 30 }) },
		{ t = 2.6, pose = P({ 0, -4, 0 }, { 6, -8, 6 }, { 150, 0, -40 }, { 30, 0, 40 }) },
		{ t = 3.8, pose = callA },
	})

	------------------------------------------------------------ reaching (once)
	-- marker "hand": the moment something is taken or put down.
	local function reach(name: string, lean: number, arm: number, crouch: number, head: number)
		stand(name, false, {
			{ t = 0, pose = rest },
			{ t = 0.4, pose = P({ lean, 0, 0, 0, crouch, -0.1 }, { head, 0, 0 }, { arm, 0, -10 }, { arm - 6, 0, 10 }) },
			{ t = 0.55, pose = P({ lean - 2, 0, 0, 0, crouch, -0.15 }, { head + 2, 0, 0 }, { arm + 2, 0, -10 }, { arm - 4, 0, 10 }), marker = "hand" },
			{ t = 0.75, pose = P({ lean, 0, 0, 0, crouch, -0.1 }, { head, 0, 0 }, { arm - 4, 0, -10 }, { arm - 10, 0, 10 }) },
			{ t = 1.1, pose = rest },
		})
	end
	reach("LReachMid", -20, 98, -0.1, 14) -- worktops, tables, counters
	reach("LReachHigh", 4, 150, 0, -24) -- the pass shelf, the rack, top shelves
	reach("LReachLow", -38, 70, -1.0, 16) -- low shelves, the floor
	-- Hand something across a counter or to a person, or take it.
	stand("LHandOver", false, {
		{ t = 0, pose = rest },
		{ t = 0.4, pose = P({ -6, 0, 0 }, { 6, 0, 0 }, { 96, 0, -12 }, { 4, 0, -4 }) },
		{ t = 0.6, pose = P({ -8, 0, 0 }, { 8, 0, 0 }, { 100, 0, -12 }, { 4, 0, -4 }), marker = "hand" },
		{ t = 0.85, pose = P({ -6, 0, 0 }, { 6, 0, 0 }, { 92, 0, -12 }, { 4, 0, -4 }) },
		{ t = 1.2, pose = rest },
	})
	-- Customer pays: hand into a pocket, out with the cash, across the counter.
	stand("LPay", false, {
		{ t = 0, pose = rest },
		{ t = 0.4, pose = P({ 0, 8, -4 }, { 14, -14, 0 }, { -10, 0, 18 }, { 4, 0, -4 }) },
		{ t = 0.7, pose = P({ 0, 6, -3 }, { 14, -12, 0 }, { -12, 0, 16 }, { 4, 0, -4 }), marker = "cash" },
		{ t = 1.2, pose = P({ -6, 0, 0 }, { 8, 0, 0 }, { 98, 0, -12 }, { 4, 0, -4 }) },
		{ t = 1.4, pose = P({ -8, 0, 0 }, { 8, 0, 0 }, { 100, 0, -12 }, { 4, 0, -4 }), marker = "hand" },
		{ t = 1.9, pose = rest },
	})
	-- Push a door open with the right hand.
	stand("LDoor", false, {
		{ t = 0, pose = rest },
		{ t = 0.3, pose = P({ -6, 0, 0 }, { 4, 0, 0 }, { 88, 0, -6 }, { 4, 0, -4 }) },
		{ t = 0.5, pose = P({ -10, 0, 0, 0, 0, -0.2 }, { 4, 0, 0 }, { 92, 0, -6 }, { 4, 0, -4 }), marker = "push" },
		{ t = 0.9, pose = rest },
	})

	------------------------------------------------------------ sitting
	local chair, stool = sitter(78), sitter(30)
	for _, kind in { { "Chair", chair }, { "Stool", stool } } do
		local name, S = kind[1], kind[2]
		local sitA = S({ 4, 0, 0 }, { 4, 0, 0 }, { 36, 0, -10 }, { 36, 0, 10 })
		seated("LSit" .. name, true, {
			{ t = 0, pose = sitA },
			{ t = 2.4, pose = S({ 5, 6, 0 }, { 2, 20, 0 }, { 36, 0, -10 }, { 37, 0, 10 }) },
			{ t = 4.2, pose = S({ 4, -4, 0 }, { 6, -16, 0 }, { 37, 0, -10 }, { 36, 0, 10 }) },
			{ t = 6.0, pose = sitA },
		})
		-- Sitting down / standing up: the server slides the root onto the seat
		-- at the same time (see Living.Actor).
		local standing = P({ 0, 0, 0 }, { 0 }, { 2, 0, 3 }, { 2, 0, -3 })
		local mid = P({ -18, 0, 0 }, { 10, 0, 0 }, { 30, 0, -10 }, { 30, 0, 10 }, { kind[1] == "Chair" and 50 or 22, 0, 4 }, { kind[1] == "Chair" and 50 or 22, 0, -4 })
		seated("L" .. name .. "Down", false, {
			{ t = 0, pose = standing },
			{ t = 0.35, pose = mid },
			{ t = 0.7, pose = sitA },
		})
		seated("L" .. name .. "Up", false, {
			{ t = 0, pose = sitA },
			{ t = 0.35, pose = mid },
			{ t = 0.75, pose = standing },
		})
		-- Eating: fork from the plate to the mouth. marker "bite".
		local plateA = S({ -14, 0, 0 }, { 18, 0, 0 }, { 78, 0, -16 }, { 74, 0, 14 })
		seated("LEat" .. name, true, {
			{ t = 0, pose = plateA },
			{ t = 0.6, pose = S({ -12, 0, 0 }, { 20, 0, 0 }, { 76, 0, -18 }, { 74, 0, 14 }) },
			{ t = 1.1, pose = S({ -6, 0, 0 }, { 4, 0, 0 }, { 138, 0, -44 }, { 74, 0, 14 }), marker = "bite" },
			{ t = 1.6, pose = S({ -6, 0, 0 }, { 6, 4, 0 }, { 134, 0, -42 }, { 74, 0, 14 }) },
			{ t = 2.2, pose = plateA },
			{ t = 3.4, pose = S({ -8, 6, 0 }, { 10, 18, 0 }, { 78, 0, -16 }, { 74, 0, 14 }) },
			{ t = 4.2, pose = plateA },
		})
		-- Drinking from a mug.
		local mugA = S({ -8, 0, 0 }, { 8, 0, 0 }, { 76, 0, -14 }, { 40, 0, 10 })
		seated("LDrink" .. name, true, {
			{ t = 0, pose = mugA },
			{ t = 1.0, pose = mugA },
			{ t = 1.6, pose = S({ 2, 0, 0 }, { -10, 0, 0 }, { 124, 0, -40 }, { 40, 0, 10 }), marker = "sip" },
			{ t = 2.4, pose = S({ 2, 0, 0 }, { -12, 0, 0 }, { 126, 0, -40 }, { 40, 0, 10 }) },
			{ t = 3.0, pose = mugA },
			{ t = 4.8, pose = S({ -4, -6, 0 }, { 6, -16, 0 }, { 76, 0, -14 }, { 40, 0, 10 }) },
			{ t = 6.0, pose = mugA },
		})
		-- Reading the paper.
		local readA = S({ 2, 0, 0 }, { 18, 0, 0 }, { 66, 0, -22 }, { 66, 0, 22 })
		seated("LRead" .. name, true, {
			{ t = 0, pose = readA },
			{ t = 2.5, pose = S({ 2, 3, 0 }, { 20, 8, 0 }, { 66, 0, -22 }, { 66, 0, 22 }) },
			{ t = 4.5, pose = S({ 2, -3, 0 }, { 18, -8, 0 }, { 67, 0, -22 }, { 66, 0, 22 }) },
			{ t = 6.0, pose = readA },
		})
		-- Chatting while seated.
		local chatA = S({ 2, 0, 0 }, { 2, 0, 0 }, { 44, 0, -12 }, { 36, 0, 10 })
		seated("LChat" .. name, true, {
			{ t = 0, pose = chatA },
			{ t = 0.7, pose = S({ 3, 6, 0 }, { 0, 10, 4 }, { 64, 12, -24 }, { 36, 0, 10 }) },
			{ t = 1.4, pose = S({ 2, -2, 0 }, { 4, -4, 0 }, { 46, 0, -12 }, { 50, -10, 20 }) },
			{ t = 2.2, pose = chatA },
		})
	end

	------------------------------------------------------------ diner
	-- Cook at the griddle: spatula in the right hand flips, left hand on the rail.
	local grillA = P({ -16, 0, 0, 0, 0, -0.05 }, { 22, 0, 0 }, { 98, 0, -12 }, { 90, 0, 14 })
	stand("LGrill", true, {
		{ t = 0, pose = grillA },
		{ t = 0.5, pose = P({ -17, 2, 0, 0, 0, -0.05 }, { 24, 2, 0 }, { 97, 0, -10 }, { 90, 0, 14 }) },
		{ t = 0.75, pose = P({ -17, 2, 0, 0, 0, -0.05 }, { 24, 2, 0 }, { 95, 0, -10 }, { 90, 0, 14 }) },
		{ t = 0.95, pose = P({ -16, 2, 0, 0, 0, -0.05 }, { 22, 2, 0 }, { 114, 0, -14 }, { 90, 0, 14 }), marker = "flip" },
		{ t = 1.3, pose = P({ -16, 0, 0, 0, 0, -0.05 }, { 24, 0, 0 }, { 99, 0, -12 }, { 90, 0, 14 }) },
		{ t = 2.1, pose = P({ -15, -4, 0, 0, 0, -0.05 }, { 18, -10, 0 }, { 97, 0, -10 }, { 91, 0, 14 }) },
		{ t = 2.8, pose = grillA },
	})
	-- Chopping on the board: knife up, down, three times, slide the pieces.
	local chopUp = P({ -14, 0, 0 }, { 26, 0, 0 }, { 125, 0, -12 }, { 100, 0, 20 })
	local chopDown = P({ -15, 0, 0 }, { 27, 0, 0 }, { 104, 0, -12 }, { 100, 0, 20 })
	stand("LChop", true, {
		{ t = 0, pose = chopUp },
		{ t = 0.22, pose = chopDown, marker = "chop" },
		{ t = 0.44, pose = chopUp },
		{ t = 0.66, pose = chopDown, marker = "chop" },
		{ t = 0.88, pose = chopUp },
		{ t = 1.1, pose = chopDown, marker = "chop" },
		{ t = 1.5, pose = P({ -16, 0, 0 }, { 26, 0, 0 }, { 104, 0, -2 }, { 102, 0, 8 }) },
		{ t = 1.9, pose = P({ -16, 0, 0 }, { 26, 0, 0 }, { 104, 0, -22 }, { 100, 0, 20 }) },
		{ t = 2.3, pose = chopUp },
	})
	-- Washing up: both hands in the sink, scrubbing a plate.
	local washA = P({ -30, 0, 0, 0, -0.1, -0.1 }, { 26, 0, 0 }, { 95, 0, -20 }, { 95, 0, 20 })
	stand("LWash", true, {
		{ t = 0, pose = washA },
		{ t = 0.4, pose = P({ -30, 0, 0, 0, -0.1, -0.1 }, { 26, 0, 0 }, { 98, 0, -12 }, { 94, 0, 20 }) },
		{ t = 0.8, pose = P({ -30, 0, 0, 0, -0.1, -0.1 }, { 26, 0, 0 }, { 93, 0, -26 }, { 95, 0, 20 }) },
		{ t = 1.2, pose = P({ -30, 0, 0, 0, -0.1, -0.1 }, { 26, 0, 0 }, { 98, 0, -12 }, { 94, 0, 20 }) },
		{ t = 1.6, pose = P({ -28, 3, 0, 0, -0.1, -0.1 }, { 22, 8, 0 }, { 104, 0, -18 }, { 100, 0, 20 }) },
		{ t = 2.2, pose = washA },
	})
	-- Wiping a table or counter: rag in circles, other hand flat on the top.
	local wipeA = P({ -26, 0, 0, 0, -0.1, -0.1 }, { 24, 0, 0 }, { 106, 0, -8 }, { 104, 0, 18 })
	stand("LWipe", true, {
		{ t = 0, pose = wipeA },
		{ t = 0.4, pose = P({ -26, 4, 0, 0, -0.1, -0.1 }, { 24, 6, 0 }, { 108, 0, -22 }, { 104, 0, 18 }) },
		{ t = 0.8, pose = P({ -27, 2, 0, 0, -0.1, -0.1 }, { 25, 4, 0 }, { 112, 0, -12 }, { 104, 0, 18 }) },
		{ t = 1.2, pose = P({ -26, -2, 0, 0, -0.1, -0.1 }, { 24, -2, 0 }, { 108, 0, 4 }, { 104, 0, 18 }) },
		{ t = 1.6, pose = wipeA },
	})
	-- Pouring coffee: pot tips over the cup, then levels.
	stand("LPour", false, {
		{ t = 0, pose = rest },
		{ t = 0.5, pose = P({ -10, 0, 0 }, { 20, 0, 0 }, { 104, 0, -16 }, { 46, 0, 14 }) },
		{ t = 0.9, pose = P({ -11, 0, 0 }, { 22, 0, 0 }, { 110, -30, -18 }, { 46, 0, 14 }), marker = "pour" },
		{ t = 2.1, pose = P({ -11, 0, 0 }, { 22, 0, 0 }, { 110, -32, -18 }, { 46, 0, 14 }) },
		{ t = 2.4, pose = P({ -10, 0, 0 }, { 20, 0, 0 }, { 104, 0, -16 }, { 46, 0, 14 }), marker = "done" },
		{ t = 2.9, pose = rest },
	})
	-- Taking an order: notepad in the left hand, writing with the right.
	local writeA = P({ -4, 0, 0 }, { 18, 0, 0 }, { 62, 0, -34 }, { 60, 0, 24 })
	stand("LWrite", true, {
		{ t = 0, pose = writeA },
		{ t = 0.3, pose = P({ -4, 0, 0 }, { 18, 0, 0 }, { 64, 0, -30 }, { 60, 0, 24 }) },
		{ t = 0.6, pose = P({ -4, 0, 0 }, { 18, 0, 0 }, { 61, 0, -36 }, { 60, 0, 24 }) },
		{ t = 0.9, pose = P({ -4, 0, 0 }, { 18, 0, 0 }, { 64, 0, -31 }, { 60, 0, 24 }) },
		{ t = 1.5, pose = P({ -2, 4, 0 }, { 2, 14, 0 }, { 58, 0, -30 }, { 56, 0, 22 }) },
		{ t = 2.4, pose = writeA },
	})
	-- Ringing the bell on the pass.
	stand("LBell", false, {
		{ t = 0, pose = rest },
		{ t = 0.3, pose = P({ -8, 0, 0 }, { 14, 0, 0 }, { 112, 0, -10 }, { 4, 0, -4 }) },
		{ t = 0.42, pose = P({ -9, 0, 0 }, { 14, 0, 0 }, { 102, 0, -10 }, { 4, 0, -4 }), marker = "ding" },
		{ t = 0.8, pose = rest },
	})
	-- At the register: tapping the keys.
	local tillA = P({ -10, 0, 0 }, { 22, 0, 0 }, { 112, 0, -16 }, { 92, 0, 14 })
	stand("LTill", true, {
		{ t = 0, pose = tillA },
		{ t = 0.2, pose = P({ -8, 0, 0 }, { 22, 0, 0 }, { 106, 0, -16 }, { 92, 0, 14 }), marker = "key" },
		{ t = 0.4, pose = tillA },
		{ t = 0.6, pose = P({ -8, 0, 0 }, { 22, 0, 0 }, { 106, 0, -10 }, { 92, 0, 14 }), marker = "key" },
		{ t = 0.8, pose = tillA },
		{ t = 1.0, pose = P({ -8, 0, 0 }, { 22, 0, 0 }, { 106, 0, -22 }, { 92, 0, 14 }), marker = "key" },
		{ t = 1.6, pose = tillA },
	})
	-- Counting the cash in hand.
	local countA = P({ -6, 0, 0 }, { 26, 0, 0 }, { 96, 0, -24 }, { 94, 0, 24 })
	stand("LCount", true, {
		{ t = 0, pose = countA },
		{ t = 0.35, pose = P({ -4, 0, 0 }, { 26, 0, 0 }, { 100, 0, -18 }, { 94, 0, 24 }) },
		{ t = 0.7, pose = countA },
		{ t = 1.05, pose = P({ -4, 0, 0 }, { 26, 0, 0 }, { 100, 0, -18 }, { 94, 0, 24 }) },
		{ t = 1.6, pose = P({ -2, 3, 0 }, { 10, 10, 0 }, { 94, 0, -24 }, { 92, 0, 24 }) },
		{ t = 2.4, pose = countA },
	})
	------------------------------------------------------------ the shop
	-- Browsing a shelf: eyes along it, low shelf, top shelf, a hand to the chin.
	local browseA = P({ 0, 0, 0 }, { 8, -24, 0 }, { 20, 0, -8 }, { 6, 0, -4 })
	stand("LBrowse", true, {
		{ t = 0, pose = browseA },
		{ t = 1.2, pose = P({ -4, 0, 0 }, { 26, 0, 0 }, { 22, 0, -8 }, { 6, 0, -4 }) },
		{ t = 2.2, pose = P({ 0, 4, 0 }, { -14, 20, 0 }, { 92, 0, -44 }, { 52, 0, 34 }) },
		{ t = 3.4, pose = P({ 0, 4, 0 }, { -6, 26, 0 }, { 94, 0, -46 }, { 52, 0, 34 }) },
		{ t = 4.4, pose = browseA },
	})
	-- Turning an item over in the hands, reading the label.
	local lookA = P({ -2, 0, 0 }, { 28, 0, 0 }, { 66, 0, -22 }, { 60, 0, 22 })
	stand("LExamine", true, {
		{ t = 0, pose = lookA },
		{ t = 0.8, pose = P({ -2, 0, 0 }, { 30, 6, 0 }, { 70, 18, -24 }, { 62, 0, 20 }) },
		{ t = 1.6, pose = P({ -2, 0, 0 }, { 26, -4, 0 }, { 64, -14, -20 }, { 58, 0, 22 }) },
		{ t = 2.4, pose = lookA },
	})
	-- Cashier: an item from the counter on the right, over the scanner, down on the left.
	local scanA = P({ -10, -8, 0 }, { 24, -16, 0 }, { 78, 0, 10 }, { 40, 0, 8 })
	stand("LScan", true, {
		{ t = 0, pose = scanA },
		{ t = 0.25, pose = P({ -12, -8, 0 }, { 26, -16, 0 }, { 82, 0, 12 }, { 40, 0, 8 }), marker = "take" },
		{ t = 0.6, pose = P({ -10, 0, 0 }, { 26, 0, 0 }, { 88, 0, -18 }, { 40, 0, 8 }), marker = "beep" },
		{ t = 0.9, pose = P({ -10, 8, 0 }, { 24, 14, 0 }, { 80, 0, -40 }, { 40, 0, 8 }), marker = "drop" },
		{ t = 1.3, pose = scanA },
	})
	-- Both hands holding a bag open on the counter, putting things in.
	local bagA = P({ -10, 0, 0 }, { 26, 0, 0 }, { 82, 0, -14 }, { 82, 0, 14 })
	stand("LBag", true, {
		{ t = 0, pose = bagA },
		{ t = 0.35, pose = P({ -12, 0, 0 }, { 28, 0, 0 }, { 76, 0, -10 }, { 84, 0, 16 }), marker = "bag" },
		{ t = 0.7, pose = bagA },
		{ t = 1.0, pose = P({ -8, 0, 0 }, { 24, 0, 0 }, { 88, 0, -18 }, { 80, 0, 12 }) },
		{ t = 1.3, pose = bagA },
	})
	-- Stocking: bend to the box on the floor, up, onto the middle shelf.
	stand("LStock", true, {
		{ t = 0, pose = rest },
		{ t = 0.45, pose = P({ -38, 0, 0, 0, -1.0, -0.1 }, { 16, 0, 0 }, { 70, 0, -12 }, { 64, 0, 12 }), marker = "take" },
		{ t = 0.9, pose = P({ -6, 0, 0 }, { 10, 0, 0 }, { 70, 0, -16 }, { 66, 0, 16 }) },
		{ t = 1.3, pose = P({ -14, 0, 0 }, { 6, 0, 0 }, { 96, 0, -10 }, { 90, 0, 10 }), marker = "put" },
		{ t = 1.7, pose = P({ -8, 0, 0 }, { 8, 0, 0 }, { 80, 0, -10 }, { 20, 0, 4 }) },
		{ t = 2.2, pose = rest },
	})
	-- Fridge door: reach the handle, pull it round to the side.
	stand("LFridgeOpen", false, {
		{ t = 0, pose = rest },
		{ t = 0.4, pose = P({ -8, 0, 0 }, { 8, 0, 0 }, { 94, 0, -8 }, { 4, 0, -4 }) },
		{ t = 0.55, pose = P({ -8, 0, 0 }, { 8, 0, 0 }, { 96, 0, -8 }, { 4, 0, -4 }), marker = "pull" },
		{ t = 0.95, pose = P({ -2, 14, 0 }, { 4, 18, 0 }, { 70, 0, 38 }, { 4, 0, -4 }) },
		{ t = 1.3, pose = rest },
	})
	-- And pushing it shut with the free hand.
	stand("LFridgeClose", false, {
		{ t = 0, pose = rest },
		{ t = 0.35, pose = P({ -2, 12, 0 }, { 4, 16, 0 }, { 4, 0, 4 }, { 74, 0, -34 }) },
		{ t = 0.6, pose = P({ -4, 0, 0 }, { 6, 0, 0 }, { 4, 0, 4 }, { 92, 0, 6 }), marker = "push" },
		{ t = 1.0, pose = rest },
	})
	-- Sweeping with a broom: both hands down the handle, side to side.
	local sweepA = P({ -14, -10, 0 }, { 18, -6, 0 }, { 46, 0, -26 }, { 66, 0, 30 })
	stand("LSweep", true, {
		{ t = 0, pose = sweepA },
		{ t = 0.6, pose = P({ -14, 12, 0 }, { 18, 8, 0 }, { 44, 0, -36 }, { 62, 0, 20 }) },
		{ t = 1.2, pose = sweepA },
	})
	------------------------------------------------------------ the gym
	-- Jogging on the treadmill: legs and arms swing, the body bobs. Feet are not
	-- planted (the belt moves under them); the root stays where it is put.
	-- side = which leg is forward; knee bend on the leg that is passing under.
	local function jogPose(side: number, bob: number): any
		return P({ -8, 0, 0, 0, bob, 0 }, { 6, 0, 0 }, { 42 * side + 20, 0, -8 }, { -42 * side + 20, 0, 8 }, { 36 * side, 0, 2 }, { -36 * side, 0, -2 })
	end
	made.LJog, partsOf.LJog = B.act("LJog", { loop = true, frames = {
		{ t = 0, pose = jogPose(1, -0.05), stand = 0, free = true },
		{ t = 0.17, pose = jogPose(0, 0.2), free = true },
		{ t = 0.34, pose = jogPose(-1, -0.05), free = true },
		{ t = 0.51, pose = jogPose(0, 0.2), free = true },
		{ t = 0.68, pose = jogPose(1, -0.05), free = true },
	} }, rig)
	-- The heavy bag: guard up, jab, cross, hook. "hit" on each landing.
	local guard = P({ -8, 12, 0 }, { 10, -8, 0 }, { 80, 0, -34 }, { 92, 0, 30 })
	stand("LBagWork", true, {
		{ t = 0, pose = guard },
		{ t = 0.14, pose = P({ -8, 4, 0 }, { 10, -4, 0 }, { 80, 0, -34 }, { 104, 0, 8 }), marker = "hit" },
		{ t = 0.3, pose = guard },
		{ t = 0.46, pose = P({ -10, -18, 0 }, { 10, 6, 0 }, { 102, 0, -6 }, { 88, 0, 30 }), marker = "hit" },
		{ t = 0.66, pose = guard },
		{ t = 0.86, pose = P({ -8, 26, 0 }, { 10, -14, 0 }, { 80, 0, -34 }, { 90, -50, 70 }), marker = "hit" },
		{ t = 1.1, pose = guard },
		{ t = 1.6, pose = P({ -6, 10, 0 }, { 6, -6, 0 }, { 76, 0, -30 }, { 86, 0, 28 }) },
	})
	-- Deadlift: down to the bar, drive up, hold, lower. "up" and "down" move the bar.
	stand("LDeadlift", true, {
		{ t = 0, pose = P({ -58, 0, 0, 0, -0.9, -0.1 }, { 30, 0, 0 }, { 64, 0, -4 }, { 64, 0, 4 }) },
		{ t = 0.25, pose = P({ -58, 0, 0, 0, -0.9, -0.1 }, { 30, 0, 0 }, { 64, 0, -4 }, { 64, 0, 4 }), marker = "up" },
		{ t = 1.0, pose = P({ 2, 0, 0 }, { -2, 0, 0 }, { 4, 0, -6 }, { 4, 0, 6 }) },
		{ t = 1.5, pose = P({ 2, 0, 0 }, { -2, 0, 0 }, { 4, 0, -6 }, { 4, 0, 6 }), marker = "down" },
		{ t = 2.2, pose = P({ -58, 0, 0, 0, -0.9, -0.1 }, { 30, 0, 0 }, { 64, 0, -4 }, { 64, 0, 4 }) },
		{ t = 2.8, pose = P({ -58, 0, 0, 0, -0.9, -0.1 }, { 30, 0, 0 }, { 64, 0, -4 }, { 64, 0, 4 }) },
	})
	-- Dumbbell curls, one arm then the other.
	-- (the hands-aimed version is further down)
	-- Jump rope: little hops, hands turning low at the sides. Feet not planted.
	local function hop(up: number, turn: number): any
		return P({ 0, 0, 0, 0, up, 0 }, { 2, 0, 0 }, { 24 + turn, 0, 34 }, { 24 + turn, 0, -34 }, { -4, 0, 2 }, { -4, 0, -2 })
	end
	-- one hop per turn of the rope: 0.5 s; the rope passes under at the top (0.25)
	made.LJumpRope, partsOf.LJumpRope = B.act("LJumpRope", { loop = true, frames = {
		{ t = 0, pose = hop(0, 0), stand = 0, free = true },
		{ t = 0.25, pose = hop(0.4, 14), free = true },
		{ t = 0.5, pose = hop(0, 0), free = true },
		{ t = 0.75, pose = hop(0.4, 14), free = true },
		{ t = 1.0, pose = hop(0, 0), free = true },
	} }, rig)
	-- Stretching: touch the toes, up and over each side.
	stand("LStretchLoop", true, {
		{ t = 0, pose = rest },
		{ t = 1.0, pose = P({ -72, 0, 0, 0, -0.2, -0.2 }, { 20, 0, 0 }, { 78, 0, -6 }, { 78, 0, 6 }) },
		{ t = 2.4, pose = P({ -72, 0, 0, 0, -0.2, -0.2 }, { 20, 0, 0 }, { 82, 0, -6 }, { 82, 0, 6 }) },
		{ t = 3.3, pose = rest },
		{ t = 4.2, pose = P({ 0, 0, 22 }, { 0, 0, 10 }, { 6, 0, 6 }, { 168, 0, -30 }) },
		{ t = 5.4, pose = P({ 0, 0, 22 }, { 0, 0, 10 }, { 6, 0, 6 }, { 170, 0, -30 }) },
		{ t = 6.2, pose = rest },
		{ t = 7.1, pose = P({ 0, 0, -22 }, { 0, 0, -10 }, { 168, 0, 30 }, { 6, 0, -6 }) },
		{ t = 8.3, pose = P({ 0, 0, -22 }, { 0, 0, -10 }, { 170, 0, 30 }, { 6, 0, -6 }) },
		{ t = 9.1, pose = rest },
	})
	-- Coach: clipboard in the left hand, pointing and nodding, a clap.
	local coachA = P({ 0, 0, 0 }, { 6, 0, 0 }, { 8, 0, 4 }, { 70, 0, 20 })
	stand("LCoach", true, {
		{ t = 0, pose = coachA },
		{ t = 0.8, pose = P({ 0, 10, 0 }, { 4, 14, 0 }, { 96, 0, -14 }, { 70, 0, 20 }) },
		{ t = 1.6, pose = P({ 0, 10, 0 }, { 10, 14, 0 }, { 92, 0, -14 }, { 70, 0, 20 }) },
		{ t = 2.4, pose = coachA },
		{ t = 3.0, pose = P({ 0, 0, 0 }, { 16, 0, 0 }, { 8, 0, 4 }, { 74, 0, 22 }) },
		{ t = 3.8, pose = coachA },
	})
	-- Towel over the face and neck.
	stand("LTowel", false, {
		{ t = 0, pose = rest },
		{ t = 0.4, pose = P({ -4, 0, 0 }, { 14, 0, 0 }, { 150, 0, -40 }, { 6, 0, -4 }) },
		{ t = 0.8, pose = P({ -4, 0, 0 }, { 10, 10, 0 }, { 146, 0, -30 }, { 6, 0, -4 }) },
		{ t = 1.2, pose = P({ -4, 0, 0 }, { 14, -10, 0 }, { 152, 0, -46 }, { 6, 0, -4 }) },
		{ t = 1.6, pose = P({ 0, 0, 0 }, { 4, 0, 0 }, { 120, 0, -60 }, { 6, 0, -4 }) },
		{ t = 2.1, pose = rest },
	})
	-- Hands on knees, catching their breath.
	stand("LCatchBreath", true, {
		{ t = 0, pose = P({ -40, 0, 0, 0, -0.5, -0.1 }, { -10, 0, 0 }, { 30, 0, -16 }, { 30, 0, 16 }) },
		{ t = 0.6, pose = P({ -36, 0, 0, 0, -0.45, -0.1 }, { -14, 0, 0 }, { 32, 0, -16 }, { 32, 0, 16 }) },
		{ t = 1.2, pose = P({ -40, 0, 0, 0, -0.5, -0.1 }, { -10, 0, 0 }, { 30, 0, -16 }, { 30, 0, 16 }) },
	})

	------------------------------------------------------------ reactions
	-- Duck down behind a counter, hands over the head.
	stand("LDuck", true, {
		{ t = 0, pose = P({ -30, 0, 0, 0, -1.6, -0.2 }, { 30, 0, 0 }, { 150, 0, -50 }, { 150, 0, 50 }) },
		{ t = 0.5, pose = P({ -32, 0, 0, 0, -1.65, -0.2 }, { 32, 0, 0 }, { 152, 0, -50 }, { 152, 0, 50 }) },
		{ t = 1.0, pose = P({ -30, 0, 0, 0, -1.6, -0.2 }, { 30, 0, 0 }, { 150, 0, -50 }, { 150, 0, 50 }) },
	})
	-- Hands up, don't shoot.
	stand("LHandsUp", true, {
		{ t = 0, pose = P({ 4, 0, 0 }, { -4, 0, 0 }, { 160, 0, 30 }, { 160, 0, -30 }) },
		{ t = 0.6, pose = P({ 4, 0, 0 }, { -2, 6, 0 }, { 164, 0, 32 }, { 162, 0, -32 }) },
		{ t = 1.2, pose = P({ 4, 0, 0 }, { -4, 0, 0 }, { 160, 0, 30 }, { 160, 0, -30 }) },
	})
	-- Flinch and cower where they stand.
	stand("LCower", true, {
		{ t = 0, pose = P({ -18, 20, 0, 0, -0.5, 0 }, { 24, 20, 0 }, { 120, 0, -40 }, { 110, 0, 40 }) },
		{ t = 0.4, pose = P({ -20, 22, 0, 0, -0.55, 0 }, { 26, 24, 0 }, { 124, 0, -40 }, { 112, 0, 40 }) },
		{ t = 0.8, pose = P({ -18, 20, 0, 0, -0.5, 0 }, { 24, 20, 0 }, { 120, 0, -40 }, { 110, 0, 40 }) },
	})
	------------------------------------------------------------ outside
	-- Talking in a group: weight shifts, an open hand, a point, a shrug.
	local talkA = P({ 0, 4, 0 }, { 4, 8, 0 }, { 34, 0, -14 }, { 8, 0, -4 })
	stand("LTalk", true, {
		{ t = 0, pose = talkA },
		{ t = 0.6, pose = P({ 0, -4, 0 }, { 2, -6, 0 }, { 58, 0, -22 }, { 40, 0, 18 }) },
		{ t = 1.3, pose = P({ 2, 0, 0 }, { 8, 0, 0 }, { 44, 0, -4 }, { 40, 0, 6 }) },
		{ t = 2.0, pose = talkA },
		{ t = 2.6, pose = P({ 0, 8, 0 }, { 0, 12, 0 }, { 84, 0, -6 }, { 6, 0, -4 }) },
		{ t = 3.2, pose = P({ 0, 4, 0 }, { 6, 4, 0 }, { 26, 0, 30 }, { 26, 0, -30 }) },
		{ t = 3.8, pose = talkA },
	})
	-- Listening: arms folded across the chest, a nod now and then.
	local fold = function(head: number, turn: number): any
		return P({ 0, 0, 0 }, { head, turn, 0 }, { 78, 0, -38 }, { 74, 0, 38 })
	end
	stand("LListen", true, {
		{ t = 0, pose = fold(0, 0) },
		{ t = 1.4, pose = fold(0, 0) },
		{ t = 1.7, pose = fold(14, 0) },
		{ t = 2.0, pose = fold(0, 0) },
		{ t = 2.3, pose = fold(12, 0) },
		{ t = 2.6, pose = fold(0, 0) },
		{ t = 4.0, pose = fold(-4, 10) },
		{ t = 4.8, pose = fold(0, 0) },
	})
	-- A laugh: lean back, shoulders bounce.
	stand("LLaugh", false, {
		{ t = 0, pose = rest },
		{ t = 0.25, pose = P({ 10, 0, 0 }, { -18, 0, 0 }, { 20, 0, 8 }, { 20, 0, -8 }) },
		{ t = 0.4, pose = P({ 6, 0, 0 }, { -12, 0, 0 }, { 24, 0, 8 }, { 24, 0, -8 }) },
		{ t = 0.55, pose = P({ 10, 0, 0 }, { -18, 0, 0 }, { 20, 0, 8 }, { 20, 0, -8 }) },
		{ t = 0.7, pose = P({ 6, 0, 0 }, { -12, 0, 0 }, { 24, 0, 8 }, { 24, 0, -8 }) },
		{ t = 1.0, pose = P({ -14, 0, 0 }, { 10, 0, 0 }, { 34, 0, -20 }, { 34, 0, 20 }) },
		{ t = 1.5, pose = rest },
	})
	-- Texting: phone in both hands at the chest, head down, thumbs going.
	local phone = P({ -2, 0, 0 }, { 28, 0, 0 }, { 84, 0, -24 }, { 82, 0, 26 })
	stand("LText", true, {
		{ t = 0, pose = phone },
		{ t = 0.3, pose = P({ -2, 0, 0 }, { 28, 0, 0 }, { 87, 0, -24 }, { 82, 0, 26 }) },
		{ t = 0.6, pose = P({ -2, 0, 0 }, { 28, 0, 0 }, { 84, 0, -24 }, { 85, 0, 26 }) },
		{ t = 0.9, pose = phone },
		{ t = 2.5, pose = P({ -2, 4, 0 }, { 22, 8, 0 }, { 84, 0, -24 }, { 82, 0, 26 }) },
		{ t = 3.2, pose = phone },
	})
	-- Leaning on a wall with the phone out (back to the wall).

	------------------------------------------------------------ hands where the work is
	-- These replace the first versions of the same clips. Hands are aimed at
	-- spots in front of the body (root space: +x right, +y up, -z forward;
	-- the torso's middle is 0,0,0, the shoulders y 0.5). Kept close in, so
	-- the straight R6 arm slides into the body and reads as a bent elbow.
	local function H(r: { number }?, l: { number }?): any
		local out = {}
		if r then out["Right Arm"] = r end
		if l then out["Left Arm"] = l end
		return out
	end
	local both = { ["Right Arm"] = 1, ["Left Arm"] = 1 }
	local rightOnly = { ["Right Arm"] = 1, ["Left Arm"] = 0 }
	local function work(name: string, loop: boolean, frames: { any }, grip: any?)
		frames[1].stand = 1
		frames[1].feet = feet
		for _, f in frames do
			f.grip = f.grip or grip or both
		end
		made[name], partsOf[name] = B.act(name, {
			loop = loop,
			frames = frames,
			partner = function()
				return CFrame.identity
			end,
		}, rig)
	end
	local hang = { 3, 0, -4 } -- a free left arm at the side

	-- Texting: both hands on the phone under the chin, thumbs going, eyes on it.
	local textP = P({ -4, 0, 0 }, { 32, 0, 0 }, { 60, 0, -20 }, { 60, 0, 20 })
	local tR, tL = { 0.28, 0.2, -1.15 }, { -0.22, 0.17, -1.12 }
	work("LText", true, {
		{ t = 0, pose = textP, hands = H(tR, tL) },
		{ t = 0.2, hands = H({ 0.26, 0.26, -1.13 }, tL) },
		{ t = 0.4, hands = H(tR, tL) },
		{ t = 0.6, hands = H(tR, { -0.2, 0.23, -1.1 }) },
		{ t = 0.8, hands = H(tR, tL) },
		{ t = 1.0, hands = H({ 0.26, 0.26, -1.13 }, tL) },
		{ t = 1.2, hands = H(tR, tL) },
		{ t = 2.4, pose = textP, hands = H(tR, tL) },
		{ t = 2.9, pose = P({ -2, 6, 0 }, { 6, 14, 0 }, { 60, 0, -20 }, { 60, 0, 20 }), hands = H({ 0.3, 0.05, -1.05 }, { -0.2, 0.02, -1.0 }) },
		{ t = 3.6, pose = textP, hands = H(tR, tL) },
	})

	-- Coffee on the go: cup at the chest, up to the mouth, head back a little.
	local sipP = P({ 0, 0, 0 }, { 6, 0, 0 }, { 40, 0, -20 }, hang)
	local cupLow = { 0.42, -0.25, -0.95 }
	work("LSip", true, {
		{ t = 0, pose = sipP, hands = H(cupLow), grip = rightOnly },
		{ t = 1.6, pose = sipP, hands = H(cupLow) },
		{ t = 2.2, pose = P({ 2, 0, 0 }, { -12, 0, 0 }, { 40, 0, -20 }, hang), hands = H({ 0.15, 0.85, -0.78 }) },
		{ t = 2.9, pose = P({ 2, 0, 0 }, { -14, 0, 0 }, { 40, 0, -20 }, hang), hands = H({ 0.14, 0.88, -0.76 }) },
		{ t = 3.5, pose = sipP, hands = H(cupLow) },
		{ t = 5.5, pose = P({ 0, 6, 0 }, { 2, 16, 0 }, { 40, 0, -20 }, hang), hands = H({ 0.45, -0.2, -0.95 }) },
		{ t = 7.0, pose = sipP, hands = H(cupLow) },
	}, rightOnly)

	-- Water bottle: swig, head right back.
	local drinkP = P({ 0, 0, 0 }, { 4, 0, 0 }, { 30, 0, -10 }, hang)
	local bottleLow = { 0.7, -0.6, -0.7 }
	work("LDrink", true, {
		{ t = 0, pose = drinkP, hands = H(bottleLow), grip = rightOnly },
		{ t = 1.2, pose = drinkP, hands = H(bottleLow) },
		{ t = 1.8, pose = P({ 4, 0, 0 }, { -26, 0, 0 }, { 30, 0, -10 }, hang), hands = H({ 0.12, 1.0, -0.72 }) },
		{ t = 2.8, pose = P({ 4, 0, 0 }, { -28, 0, 0 }, { 30, 0, -10 }, hang), hands = H({ 0.12, 1.02, -0.7 }) },
		{ t = 3.4, pose = drinkP, hands = H(bottleLow) },
		{ t = 5.0, pose = drinkP, hands = H(bottleLow) },
	}, rightOnly)

	-- Taking an order: pad in the left hand, pencil going in the right.
	local writeP = P({ -4, 0, 0 }, { 30, 0, 0 }, { 50, 0, -20 }, { 50, 0, 20 })
	local pad = { -0.25, 0.0, -1.1 }
	work("LWrite", true, {
		{ t = 0, pose = writeP, hands = H({ 0.1, 0.06, -1.05 }, pad) },
		{ t = 0.3, hands = H({ 0.0, 0.04, -1.07 }, pad) },
		{ t = 0.6, hands = H({ 0.12, 0.02, -1.05 }, pad) },
		{ t = 0.9, hands = H({ 0.02, -0.02, -1.07 }, pad) },
		{ t = 1.2, hands = H({ 0.1, 0.06, -1.05 }, pad) },
		{ t = 1.6, pose = P({ -2, 4, 0 }, { 6, 14, 0 }, { 50, 0, -20 }, { 50, 0, 20 }), hands = H({ 0.3, -0.1, -0.95 }, { -0.25, -0.05, -1.0 }) },
		{ t = 2.4, pose = writeP, hands = H({ 0.1, 0.06, -1.05 }, pad) },
	})

	-- Counting notes: both hands at the belly, the right flicking each one.
	local countP = P({ -4, 0, 0 }, { 30, 0, 0 }, { 50, 0, -20 }, { 50, 0, 20 })
	local cL = { -0.15, -0.15, -1.05 }
	work("LCount", true, {
		{ t = 0, pose = countP, hands = H({ 0.2, -0.12, -1.05 }, cL) },
		{ t = 0.3, hands = H({ 0.05, -0.05, -1.1 }, cL) },
		{ t = 0.6, hands = H({ 0.3, -0.12, -1.02 }, cL) },
		{ t = 0.9, hands = H({ 0.05, -0.05, -1.1 }, cL) },
		{ t = 1.2, hands = H({ 0.3, -0.12, -1.02 }, cL) },
		{ t = 1.8, pose = P({ -2, 3, 0 }, { 14, 10, 0 }, { 50, 0, -20 }, { 50, 0, 20 }), hands = H({ 0.25, -0.2, -1.0 }, cL) },
		{ t = 2.4, pose = countP, hands = H({ 0.2, -0.12, -1.05 }, cL) },
	})

	-- Chopping: left hand holds the food on the board, knife up and down.
	local chopP = P({ -14, 0, 0 }, { 34, 0, 0 }, { 60, 0, -14 }, { 60, 0, 16 })
	local hold = { -0.4, -0.05, -1.45 }
	local up, down = { 0.35, 0.55, -1.35 }, { 0.3, 0.02, -1.5 }
	work("LChop", true, {
		{ t = 0, pose = chopP, hands = H(up, hold) },
		{ t = 0.22, hands = H(down, hold), marker = "chop" },
		{ t = 0.44, hands = H(up, hold) },
		{ t = 0.66, hands = H({ 0.25, 0.02, -1.5 }, { -0.35, -0.05, -1.45 }), marker = "chop" },
		{ t = 0.88, hands = H(up, { -0.3, -0.05, -1.45 }) },
		{ t = 1.1, hands = H({ 0.2, 0.02, -1.5 }, { -0.3, -0.05, -1.45 }), marker = "chop" },
		{ t = 1.5, hands = H({ 0.45, 0.02, -1.45 }, { -0.1, 0.0, -1.5 }) },
		{ t = 1.9, hands = H({ 0.5, 0.1, -1.4 }, hold) },
		{ t = 2.3, pose = chopP, hands = H(up, hold) },
	})

	-- At the griddle: spatula slides under, flips; left hand on the rail.
	local grillP = P({ -14, 0, 0, 0, 0, -0.05 }, { 32, 0, 0 }, { 60, 0, -14 }, { 60, 0, 16 })
	local rail = { -0.65, 0.05, -1.35 }
	work("LGrill", true, {
		{ t = 0, pose = grillP, hands = H({ 0.4, 0.15, -1.5 }, rail) },
		{ t = 0.5, hands = H({ 0.3, 0.08, -1.65 }, rail) },
		{ t = 0.75, hands = H({ 0.28, 0.06, -1.7 }, rail) },
		{ t = 0.95, hands = H({ 0.35, 0.5, -1.5 }, rail), marker = "flip" },
		{ t = 1.3, hands = H({ 0.4, 0.15, -1.5 }, rail) },
		{ t = 2.1, pose = P({ -13, -4, 0, 0, 0, -0.05 }, { 26, -10, 0 }, { 60, 0, -14 }, { 60, 0, 16 }), hands = H({ 0.5, 0.2, -1.4 }, rail) },
		{ t = 2.8, pose = grillP, hands = H({ 0.4, 0.15, -1.5 }, rail) },
	})

	-- Wiping: rag in circles on the top, left hand flat beside it.
	local wipeP = P({ -24, 0, 0, 0, -0.1, -0.1 }, { 30, 0, 0 }, { 60, 0, -14 }, { 60, 0, 16 })
	local flat = { -0.55, -0.25, -1.55 }
	work("LWipe", true, {
		{ t = 0, pose = wipeP, hands = H({ 0.35, -0.3, -1.7 }, flat) },
		{ t = 0.4, hands = H({ 0.1, -0.3, -1.85 }, flat) },
		{ t = 0.8, hands = H({ 0.35, -0.3, -2.0 }, flat) },
		{ t = 1.2, hands = H({ 0.6, -0.3, -1.85 }, flat) },
		{ t = 1.6, pose = wipeP, hands = H({ 0.35, -0.3, -1.7 }, flat) },
	})

	-- Dumbbell curls, one arm then the other: elbow stays by the side.
	local curlP = P({ 0, 0, 0 }, { 12, 0, 0 }, { 6, 0, 4 }, { 6, 0, -4 })
	local rDown, lDown = { 1.1, -1.45, -0.25 }, { -1.1, -1.45, -0.25 }
	work("LCurl", true, {
		{ t = 0, pose = curlP, hands = H(rDown, lDown) },
		{ t = 0.5, pose = P({ 2, 0, 0 }, { 16, 0, 0 }, { 6, 0, 4 }, { 6, 0, -4 }), hands = H({ 1.0, 0.25, -0.95 }, lDown) },
		{ t = 1.0, pose = curlP, hands = H(rDown, lDown) },
		{ t = 1.5, pose = P({ 2, 0, 0 }, { 16, 0, 0 }, { 6, 0, 4 }, { 6, 0, -4 }), hands = H(rDown, { -1.0, 0.25, -0.95 }) },
		{ t = 2.0, pose = curlP, hands = H(rDown, lDown) },
	})

	------------------------------------------------------------ boxes, two hands
	-- Carrying a stock box against the chest: hands on its sides, a little low.
	arms("LCarryBox", { { { 52, 0, 4 }, { 52, 0, -4 } }, { { 54, 0, 4 }, { 54, 0, -4 } }, { { 52, 0, 4 }, { 52, 0, -4 } } }, { 0, 0.5, 1.0 }, true)
	-- Picking one up from a stack at waist height: lean, hands on its sides,
	-- lift it in to the chest ("grab" = it comes off the stack).
	local carryP = P({ 2, 0, 0 }, { 10, 0, 0 }, { 52, 0, 4 }, { 52, 0, -4 })
	stand("LLiftBox", false, {
		{ t = 0, pose = rest },
		{ t = 0.45, pose = P({ -24, 0, 0, 0, -0.25, -0.15 }, { 26, 0, 0 }, { 84, 0, 4 }, { 84, 0, -4 }) },
		{ t = 0.6, pose = P({ -26, 0, 0, 0, -0.3, -0.15 }, { 28, 0, 0 }, { 82, 0, 4 }, { 82, 0, -4 }), marker = "grab" },
		{ t = 1.0, pose = P({ -8, 0, 0, 0, -0.1, -0.05 }, { 16, 0, 0 }, { 60, 0, 4 }, { 60, 0, -4 }) },
		{ t = 1.3, pose = carryP },
	})
	-- From the floor: bend at the knees, grab low, stand up with it.
	stand("LLiftBoxLow", false, {
		{ t = 0, pose = rest },
		{ t = 0.55, pose = P({ -28, 0, 0, 0, -0.95, -0.2 }, { 30, 0, 0 }, { 70, 0, 4 }, { 70, 0, -4 }) },
		{ t = 0.75, pose = P({ -30, 0, 0, 0, -1.0, -0.2 }, { 30, 0, 0 }, { 68, 0, 4 }, { 68, 0, -4 }), marker = "grab" },
		{ t = 1.3, pose = P({ -10, 0, 0, 0, -0.3, -0.05 }, { 16, 0, 0 }, { 58, 0, 4 }, { 58, 0, -4 }) },
		{ t = 1.6, pose = carryP },
	})
	-- Setting it down on the floor in front ("release" = it is down).
	stand("LSetBoxLow", false, {
		{ t = 0, pose = carryP },
		{ t = 0.6, pose = P({ -28, 0, 0, 0, -0.95, -0.2 }, { 30, 0, 0 }, { 70, 0, 4 }, { 70, 0, -4 }) },
		{ t = 0.75, pose = P({ -30, 0, 0, 0, -1.0, -0.2 }, { 30, 0, 0 }, { 68, 0, 4 }, { 68, 0, -4 }), marker = "release" },
		{ t = 1.0, pose = P({ -30, 0, 0, 0, -1.0, -0.2 }, { 28, 0, 0 }, { 40, 0, 4 }, { 40, 0, -4 }) },
		{ t = 1.5, pose = rest },
	})
	------------------------------------------------------------ chores and breaks, hands aimed
	local leftOnly = { ["Right Arm"] = 0, ["Left Arm"] = 1 }
	local shoulderR = Vector3.new(1, 0.5, 0)
	-- Both hands on a broom/mop shaft. The prop is welded to the right hand and runs on along
	-- that arm, tipped 25 degrees down past it (see Holds); the left hand grips the same line
	-- `back` studs up the shaft.
	local function shaftHands(R: { number }, back: number): ({ number }, { number })
		local r = Vector3.new(R[1], R[2], R[3])
		local arm = (r - shoulderR).Unit
		local ps = math.atan2(-arm.Z, -arm.Y) - math.rad(25)
		local sx = arm.X * 0.9
		local h = math.sqrt(1 - sx * sx)
		local dir = Vector3.new(sx, -math.cos(ps) * h, -math.sin(ps) * h)
		local l = r - dir * back
		return R, { l.X, l.Y, l.Z }
	end
	local function sweepAt(R: { number }): any
		local r, l = shaftHands(R, 1.0)
		return H(r, l)
	end
	-- Sweeping: broom held forward in both hands, head on the floor, long strokes side to side.
	local sweepP = P({ -10, -8, 0 }, { 16, -6, 0 }, { 60, 0, -20 }, { 60, 0, 20 })
	local swR, swL = { 0.8, -0.5, -1.6 }, { 0.35, -0.5, -1.55 }
	work("LSweep", true, {
		{ t = 0, pose = sweepP, hands = sweepAt(swR) },
		{ t = 0.4, pose = P({ -11, 0, 0 }, { 16, 0, 0 }, { 60, 0, -20 }, { 60, 0, 20 }), hands = sweepAt({ 0.58, -0.45, -1.62 }) },
		{ t = 0.8, pose = P({ -10, 8, 0 }, { 16, 6, 0 }, { 60, 0, -20 }, { 60, 0, 20 }), hands = sweepAt(swL) },
		{ t = 1.2, pose = P({ -11, 0, 0 }, { 16, 0, 0 }, { 60, 0, -20 }, { 60, 0, 20 }), hands = sweepAt({ 0.58, -0.45, -1.62 }) },
		{ t = 1.6, pose = sweepP, hands = sweepAt(swR) },
	})
	-- Walking with a broom or mop: the arm swung out in front, the head just off the floor.
	arms("LCarryPole", { { { 62, 0, -6 }, { 8, 0, -4 } }, { { 63, 0, -6 }, { -6, 0, -4 } }, { { 62, 0, -6 }, { 8, 0, -4 } } }, { 0, 0.55, 1.1 }, true)

	-- Towel (in the right hand): up to the face, wipe across, down the neck, away.
	work("LTowel", false, {
		{ t = 0, pose = rest },
		{ t = 0.45, pose = P({ -4, 0, 0 }, { 12, 0, 0 }, { 100, 0, -20 }, { 6, 0, -4 }), hands = H({ 0.3, 1.0, -1.0 }) },
		{ t = 0.85, pose = P({ -4, 0, 0 }, { 14, 10, 0 }, { 100, 0, -20 }, { 6, 0, -4 }), hands = H({ -0.15, 1.5, -0.85 }) },
		{ t = 1.25, pose = P({ -4, 0, 0 }, { 14, -10, 0 }, { 100, 0, -20 }, { 6, 0, -4 }), hands = H({ 0.4, 1.45, -0.85 }) },
		{ t = 1.65, pose = P({ -2, 0, 0 }, { 8, 0, 0 }, { 100, 0, -20 }, { 6, 0, -4 }), hands = H({ 0.0, 1.0, -0.75 }) },
		{ t = 2.2, pose = P({ 0, 0, 0 }, { 2, 0, 0 }, { 40, 0, -10 }, { 6, 0, -4 }), hands = H({ 0.8, 0.0, -0.9 }) },
		{ t = 2.7, pose = rest },
	}, rightOnly)

	-- Pouring coffee: the pot comes up over the cup, holds, comes back (it hovers; no wrist roll).
	work("LPour", false, {
		{ t = 0, pose = rest },
		{ t = 0.5, pose = P({ -10, 0, 0 }, { 20, 0, 0 }, { 80, 0, -14 }, { 46, 0, 14 }), hands = H({ 0.6, -0.25, -1.5 }) },
		{ t = 0.9, pose = P({ -12, 0, 0 }, { 24, 0, 0 }, { 84, 0, -14 }, { 46, 0, 14 }), hands = H({ 0.5, 0.05, -1.75 }), marker = "pour" },
		{ t = 2.1, pose = P({ -12, 0, 0 }, { 24, 0, 0 }, { 84, 0, -14 }, { 46, 0, 14 }), hands = H({ 0.5, 0.1, -1.8 }) },
		{ t = 2.4, pose = P({ -10, 0, 0 }, { 20, 0, 0 }, { 80, 0, -14 }, { 46, 0, 14 }), hands = H({ 0.6, -0.25, -1.5 }), marker = "done" },
		{ t = 2.9, pose = rest },
	}, rightOnly)

	-- Coach: clipboard in the left hand at the chest, right arm points and gestures, now and then a look down.
	local coachClip = { -0.5, 0.0, -1.15 }
	local coachP = P({ 0, 0, 0 }, { 6, 0, 0 }, { 8, 0, 4 }, { 60, 0, 20 })
	work("LCoach", true, {
		{ t = 0, pose = coachP, hands = H(nil, coachClip) },
		{ t = 0.8, pose = P({ 0, 10, 0 }, { 4, 14, 0 }, { 96, 0, -14 }, { 60, 0, 20 }), hands = H(nil, coachClip) },
		{ t = 1.6, pose = P({ 0, 10, 0 }, { 10, 14, 0 }, { 92, 0, -14 }, { 60, 0, 20 }), hands = H(nil, coachClip) },
		{ t = 2.4, pose = coachP, hands = H(nil, coachClip) },
		{ t = 3.0, pose = P({ -2, 0, 0 }, { 30, 0, 0 }, { 8, 0, 4 }, { 60, 0, 20 }), hands = H(nil, { -0.5, 0.05, -1.1 }) },
		{ t = 3.8, pose = coachP, hands = H(nil, coachClip) },
	}, leftOnly)

	-- Reading the paper, seated: a fist on each edge, the page up in front of the face.
	for _, kind in { { "Chair", 78 }, { "Stool", 30 } } do
		local S = sitter(kind[2])
		local rP, rR, rL = S({ 2, 0, 0 }, { 14, 0, 0 }, { 60, 0, -20 }, { 60, 0, 20 }), { 0.95, 0.62, -1.2 }, { -0.55, 0.62, -1.2 }
		local frames = {
			{ t = 0, pose = rP, hands = H(rR, rL) },
			{ t = 2.5, pose = S({ 2, 3, 0 }, { 16, 8, 0 }, { 60, 0, -20 }, { 60, 0, 20 }), hands = H({ 0.95, 0.6, -1.2 }, { -0.55, 0.6, -1.2 }) },
			{ t = 4.5, pose = S({ 2, -3, 0 }, { 14, -8, 0 }, { 60, 0, -20 }, { 60, 0, 20 }), hands = H({ 0.95, 0.64, -1.2 }, { -0.55, 0.64, -1.2 }) },
			{ t = 6.0, pose = rP, hands = H(rR, rL) },
		}
		frames[1].stand = 0
		for _, f in frames do
			f.grip = both
		end
		made["LRead" .. kind[1]], partsOf["LRead" .. kind[1]] = B.act("LRead" .. kind[1], {
			loop = true,
			frames = frames,
			partner = function()
				return CFrame.identity
			end,
		}, rig)
	end
	return made, partsOf
end
