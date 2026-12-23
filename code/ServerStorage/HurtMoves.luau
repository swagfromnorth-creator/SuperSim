--!strict
-- Studio tool: more hurt and sick people. The game never runs this.
--   HurtArmIdle / HurtArmWalk   the right arm hangs useless, the left hand holds it
--   DizzyIdle / DizzyWalk       swaying, a hand to the head, feet wandering
--   HurtSitWall                 slumped on the ground, back to a wall (wall face 0.7 behind the root)
--   HurtCrawl                   dragging themselves along, made for 1.2 studs a second
--   HelpUp / HelpedUp           a hand up off the floor, 3 studs apart, facing each other, started together
--   SickIdle / LSickChair       coughing, standing and on a chair
-- Walks are made for 8 studs a second, like InjuredWalk.
return function(B: any, rig: Model): { [string]: KeyframeSequence }
	local made: { [string]: KeyframeSequence } = {}
	local MOVE, ACT = Enum.AnimationPriority.Movement, Enum.AnimationPriority.Action
	local function smooth(x: number): number x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
	local function P(torso: any, head: any, right: any, left: any, rightLeg: any?, leftLeg: any?): any
		return { Torso = torso, Head = head, ["Right Arm"] = right, ["Left Arm"] = left, ["Right Leg"] = rightLeg, ["Left Leg"] = leftLeg }
	end
	-- hands placed on the person's own body: part is what the hand spots are measured from
	local function own(name: string, part: string, info: any)
		local _, parts = B.act(name, table.clone(info), rig)
		info.partner = function(t: number): CFrame return parts(t)[part] end
		made[name] = B.act(name, info, rig)
	end

	---------------------------------------------------------------- walking
	local SPEED = 8
	-- one foot: down for the first part of its cycle, then swung forward to where it lands next
	local function foot(c: number, step: number, down: number, lift: number, spots: { number }): { number }
		local n, a = math.floor(c), c % 1
		local half = SPEED * step * down / 2
		local x0, x1 = spots[n % #spots + 1], spots[(n + 1) % #spots + 1]
		if a < down then
			return { x0, 0.08 - half + 2 * half * (a / down), 0 }
		end
		local s = (a - down) / (1 - down)
		return { x0 + (x1 - x0) * smooth(s), 0.08 + half - 2 * half * smooth(s), math.sin(s * math.pi) * lift }
	end

	-- hurt arm: quick short steps, held stiff so the arm isn't jolted
	do
		local step, cycles = 0.45, 4
		local frames = {}
		for i = 0, math.round(step * cycles * 30) do
			local t = i / 30
			local c = t / step
			local bob = math.cos(c * 4 * math.pi) -- twice a step
			local side = math.sin(c * 2 * math.pi)
			local slow = math.sin(t / (step * cycles) * 2 * math.pi)
			frames[i + 1] = { t = t, stand = 1, grip = { ["Right Arm"] = 0, ["Left Arm"] = 1 }, hands = { ["Left Arm"] = { -0.35, -0.55, -0.5 } },
				feet = { ["Right Leg"] = foot(c, step, 0.56, 0.25, { 0.5 }), ["Left Leg"] = foot(c + 0.5, step, 0.56, 0.25, { -0.5 }) },
				pose = P({ -11 + bob, -8 + 2 * side, 5 + 1.5 * side, 0.06 * side, -0.2 - 0.05 * bob, 0 }, { -8 + 3 * slow, -14 + 8 * slow, 3 }, { 36 + 2 * bob, 42, 0, -0.05, -0.12, -0.2 }, { 45, -40, 0 }) }
		end
		own("HurtArmWalk", "Right Arm", { loop = true, priority = MOVE, frames = frames })
	end
	do
		local feet = { ["Right Leg"] = { 0.6, 0.15, 0 }, ["Left Leg"] = { -0.6, -0.15, 0 } }
		local rest = P({ -10, -8, 6, 0, -0.16, 0 }, { -14, -18, 3 }, { 36, 42, 0, -0.05, -0.12, -0.2 }, { 45, -40, 0 })
		own("HurtArmIdle", "Right Arm", { loop = true, priority = MOVE, frames = {
			{ t = 0, stand = 1, feet = feet, grip = { ["Right Arm"] = 0, ["Left Arm"] = 1 }, hands = { ["Left Arm"] = { -0.35, -0.55, -0.5 } }, pose = rest },
			{ t = 1.1, pose = P({ -7, -8, 6, 0, -0.11, 0 }, { -11, -16, 3 }, { 38, 42, 0, -0.05, -0.07, -0.2 }, { 45, -40, 0 }) },
			{ t = 2.2, pose = P({ -10, -6, 4, -0.08, -0.16, 0 }, { -4, 20, 0 }, { 36, 42, 0, -0.05, -0.12, -0.2 }, { 45, -40, 0 }) }, -- looks for help
			{ t = 2.9, pose = P({ -9, -6, 4, -0.08, -0.14, 0 }, { -2, 24, 0 }, { 37, 42, 0, -0.05, -0.1, -0.2 }, { 45, -40, 0 }) },
			{ t = 3.12, pose = P({ -19, -16, 12, 0.08, -0.3, 0 }, { -18, -10, 12 }, { 46, 48, 0, -0.05, 0.02, -0.25 }, { 45, -40, 0 }) }, -- moved it: a mistake
			{ t = 3.5, pose = P({ -21, -17, 12, 0.08, -0.33, 0 }, { -22, -12, 12 }, { 46, 48, 0, -0.05, 0.02, -0.25 }, { 45, -40, 0 }) },
			{ t = 4.4, pose = P({ -13, -10, 7, 0.02, -0.21, 0 }, { -18, -18, 5 }, { 38, 43, 0, -0.05, -0.1, -0.2 }, { 45, -40, 0 }) },
			{ t = 5.4, pose = rest },
		} })
	end

	-- dizzy: the feet land wherever the body is falling
	do
		local step, cycles = 0.6, 4
		local rights, lefts = { 0.55, 0.95, 0.35, -0.05 }, { -0.25, 0.05, -0.75, -0.95 }
		local frames = {}
		for i = 0, math.round(step * cycles * 30) do
			local t = i / 30
			local c = t / step
			local w = t / (step * cycles) * 2 * math.pi
			local sway, late = math.sin(w), math.sin(w - 0.9)
			local bob = math.cos(c * 4 * math.pi)
			frames[i + 1] = { t = t, stand = 1, grip = { ["Right Arm"] = 1, ["Left Arm"] = 0 }, hands = { ["Right Arm"] = { 0.45, 0.25, -0.55 } },
				feet = { ["Right Leg"] = foot(c, step, 0.6, 0.2, rights), ["Left Leg"] = foot(c + 0.5, step, 0.6, 0.2, lefts) },
				pose = P({ -8 - 5 * math.cos(w * 2), 7 * late, -9 * sway, 0.42 * sway, -0.24 - 0.05 * bob, 0 }, { -12 + 5 * math.cos(w), 10 * late, 12 * late }, { 150, 30, 0 }, { 14 + 12 * late, 0, -24 - 14 * sway }) }
		end
		own("DizzyWalk", "Head", { loop = true, priority = MOVE, frames = frames })
	end
	do
		local L0 = { -0.65, -0.1, 0 }
		local feet = { ["Right Leg"] = { 0.6, 0.2, 0 }, ["Left Leg"] = L0 }
		local rest = P({ -6, 0, -3, 0.05, -0.16, 0 }, { -14, 0, 4 }, { 150, 30, 0 }, { 10, 0, -16 })
		own("DizzyIdle", "Head", { loop = true, priority = MOVE, frames = {
			{ t = 0, stand = 1, feet = feet, grip = { ["Right Arm"] = 1, ["Left Arm"] = 0 }, hands = { ["Right Arm"] = { 0.45, 0.25, -0.55 } }, pose = rest },
			{ t = 1, pose = P({ 2, 5, -8, 0.24, -0.16, 0.1 }, { -4, 8, -10 }, { 150, 30, 0 }, { 4, 0, -26 }) },
			{ t = 1.9, pose = P({ -4, -5, 7, -0.2, -0.17, 0 }, { -10, -10, 12 }, { 150, 30, 0 }, { 18, 0, -20 }) },
			{ t = 2.5, pose = P({ -10, -8, 12, -0.45, -0.24, -0.1 }, { -14, -12, 14 }, { 150, 30, 0 }, { 26, 0, -48 }) }, -- going over
			{ t = 2.68, feet = { ["Left Leg"] = { -0.95, -0.2, 0.22 } }, pose = P({ -13, -8, 12, -0.6, -0.3, -0.12 }, { -16, -12, 14 }, { 150, 30, 0 }, { 30, 0, -62 }) },
			{ t = 2.86, feet = { ["Left Leg"] = { -1.25, -0.3, 0 } }, pose = P({ -16, -4, 6, -0.6, -0.42, -0.12 }, { -20, -6, 4 }, { 150, 30, 0 }, { 24, 0, -50 }) }, -- catches it
			{ t = 3.6, pose = P({ -14, 0, 1, -0.4, -0.36, -0.05 }, { -8, 6, -8 }, { 150, 30, 0 }, { 12, 0, -24 }) }, -- shakes it off
			{ t = 3.85, pose = P({ -13, 0, 0, -0.3, -0.32, -0.05 }, { -8, -12, 8 }, { 150, 30, 0 }, { 12, 0, -22 }) },
			{ t = 4.1, pose = P({ -12, 0, -1, -0.18, -0.28, -0.05 }, { -10, 6, -4 }, { 150, 30, 0 }, { 12, 0, -20 }) },
			{ t = 4.4, feet = { ["Left Leg"] = { -0.95, -0.2, 0.16 } }, pose = P({ -9, 0, -3, 0.05, -0.22, 0 }, { -12, 2, 2 }, { 150, 30, 0 }, { 11, 0, -18 }) },
			{ t = 4.7, feet = { ["Left Leg"] = L0 }, pose = P({ -7, 0, -3, 0.06, -0.18, 0 }, { -13, 0, 4 }, { 150, 30, 0 }, { 10, 0, -16 }) },
			{ t = 5.4, pose = rest },
		} })
	end

	---------------------------------------------------------------- coughing
	-- the same fit, standing and sitting. y = body height, d = how far it folds them
	local function cough(name: string, y: number, d: number, info: any, still: any)
		local fist = { 0.05, -0.28, -0.72 }
		local function pose(lean: number, drop: number, nod: number, roll: number, right: any): any
			local p = P({ still.lean - lean * d, 4, roll, 0, y - drop * d, still.z or 0 }, { nod, -4, 2 }, right, still.left)
			p["Right Leg"], p["Left Leg"] = still.rightLeg, still.leftLeg
			return p
		end
		local low, up = still.right, { 105, 40, 0 }
		local OFF, ON = { ["Right Arm"] = 0, ["Left Arm"] = 0 }, { ["Right Arm"] = 1, ["Left Arm"] = 0 }
		info.frames = {
			{ t = 0, stand = if still.feet then 1 else 0, feet = still.feet, grip = OFF, hands = { ["Right Arm"] = fist }, pose = pose(0, 0, -14, 2, low) },
			{ t = 1.3, pose = pose(-4, -0.05, -10, 2, low) }, -- a thin breath in
			{ t = 2.5, pose = pose(1, 0.01, -16, 1, low) },
			{ t = 3.1, grip = OFF, pose = pose(-6, -0.06, 2, 0, low) }, -- it's coming
			{ t = 3.42, grip = ON, pose = pose(-7, -0.07, 6, 0, up) },
			{ t = 3.54, pose = pose(14, 0.14, -22, 0, up) }, -- one
			{ t = 3.76, pose = pose(6, 0.07, -8, 0, up) },
			{ t = 3.88, pose = pose(18, 0.19, -26, 1, up) }, -- two
			{ t = 4.06, pose = pose(10, 0.11, -12, 1, up) },
			{ t = 4.18, pose = pose(24, 0.27, -30, 3, up) }, -- three, the bad one
			{ t = 4.75, pose = pose(20, 0.22, -26, 3, up) },
			{ t = 4.87, pose = pose(25, 0.28, -32, 3, up) }, -- and a last one
			{ t = 5.3, grip = ON, pose = pose(20, 0.22, -24, 3, up) },
			{ t = 6.1, grip = OFF, pose = pose(9, 0.1, -18, 2, low) },
			{ t = 7, pose = pose(0, 0, -14, 2, low) },
		}
		own(name, "Head", info)
	end
	-- arms wrapped round themselves: cold with it
	cough("SickIdle", -0.16, 1, { loop = true, priority = MOVE }, { lean = -9, feet = { ["Right Leg"] = { 0.45, 0.1, 0 }, ["Left Leg"] = { -0.45, -0.1, 0 } },
		right = { 46, 60, 0, -0.1, -0.05, -0.35 }, left = { 34, -58, 0, 0.1, -0.12, -0.3 } })
	cough("LSickChair", 0, 0.8, { loop = true, priority = MOVE }, { lean = -8, rightLeg = { 80, 0, 4 }, leftLeg = { 80, 0, -4 },
		right = { 46, 60, 0, -0.1, -0.05, -0.35 }, left = { 34, -58, 0, 0.1, -0.12, -0.3 } })

	---------------------------------------------------------------- on the ground
	do
		local R, L = { 84, -8, 6, 0, 0.5, 0 }, { 80, 10, -6, 0, 0.5, 0 }
		local function pose(lean: number, head: any, right: any, left: any, roll: number?): any
			return P({ lean, 0, roll or 3, 0, -2, -0.36 }, head, right, left, R, L)
		end
		local low, limp = { 48, 58, 0, -0.12, -0.08, -0.45 }, { 6, 0, -20 }
		local rest = pose(6, { -24, 12, 8 }, low, limp)
		made.HurtSitWall = B.act("HurtSitWall", { loop = true, priority = MOVE, frames = {
			{ t = 0, pose = rest },
			{ t = 1.1, pose = pose(8, { -19, 12, 8 }, { 51, 57, 0, -0.12, -0.02, -0.47 }, limp) },
			{ t = 2.2, pose = pose(6, { -25, 11, 8 }, low, limp) },
			{ t = 3.2, pose = pose(8, { 6, 2, 3 }, { 51, 57, 0, -0.12, -0.02, -0.47 }, limp) }, -- head back against the wall
			{ t = 4.2, pose = pose(7, { 8, -4, 2 }, low, limp) },
			{ t = 4.45, pose = pose(-6, { -18, -4, -4 }, { 56, 62, 0, -0.12, -0.12, -0.45 }, { 30, 10, -12 }, 6) }, -- a jab of pain
			{ t = 4.8, pose = pose(-7, { -22, -4, -4 }, { 56, 62, 0, -0.12, -0.12, -0.45 }, { 32, 12, -12 }, 6) },
			{ t = 5.8, pose = pose(5, { -16, 8, 5 }, low, { 10, 2, -18 }) },
			{ t = 6.8, pose = rest },
		} }, rig)
	end
	do
		-- one arm reaches, plants and pulls, then the other. The right leg shoves, the left just drags.
		local CRAWL, step, cycles, down = 1.2, 1.6, 2, 0.62
		local function hand(a: number, x: number): { number }
			local half = CRAWL * step * down / 2
			if a < down then
				return { x, -2.52, -2.4 - half + 2 * half * (a / down) }
			end
			local s = (a - down) / (1 - down)
			return { x + math.sin(s * math.pi) * 0.25 * math.sign(x), -2.52 + math.sin(s * math.pi) * 0.45, -2.4 + half - 2 * half * smooth(s) }
		end
		local frames = {}
		for i = 0, math.round(step * cycles * 30) do
			local t = i / 30
			local c = t / step
			local w = c * 2 * math.pi
			local side = math.sin(w)
			local tired = math.sin(w / cycles)
			local shove = math.max(math.sin(w + 0.6), 0)
			frames[i + 1] = { t = t, stand = 0, grip = 1, hands = { ["Right Arm"] = hand(c % 1, 1.05), ["Left Arm"] = hand((c + 0.5) % 1, -1.05) },
				pose = P({ -77 + 2 * math.cos(w * 2), 7 * side, 6 * side, 0.08 * side, -2.3, 0 }, { 38 + 12 * tired, 0, -6 * side }, { 150, 0, 10 }, { 150, 0, -10 },
					{ -8 + 26 * shove, 0, 8 + 16 * shove }, { -10, 0, -7 - 4 * side }) }
		end
		made.HurtCrawl = B.act("HurtCrawl", { loop = true, priority = MOVE, partner = function() return CFrame.identity end, frames = frames }, rig)
	end

	---------------------------------------------------------------- a hand up
	-- Both lists share the same times, so the two right hands stay on one spot.
	do
		local GAP = 3
		local times = { 0, 0.35, 0.8, 1.1, 1.3, 1.5, 1.8, 2.15, 2.5, 3, 3.4, 3.8 }
		local clasp = { -- in the helper's space
			{ 0.4, -0.6, -2 }, { 0.3, -0.8, -2.3 }, { 0.05, -0.95, -2.55 }, { 0.05, -0.92, -2.5 }, { 0.05, -0.7, -2.35 }, { 0.05, -0.35, -2.1 }, { 0.05, 0, -1.65 },
			{ 0.05, 0.05, -1.5 }, { 0.05, 0, -1.5 }, { 0.05, -0.1, -1.5 }, { 0.2, -0.4, -1.5 }, { 0.3, -0.6, -1.5 },
		}
		local holdR = { 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0 }
		local holdL = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0 } -- helper's free hand steadies their shoulder
		local stand = P({ 0, 0, 0, 0, 0, 0 }, { 0, 0, 0 }, { 2, 0, 4 }, { 2, 0, -4 })
		local help = {
			stand,
			P({ -20, 6, 0, 0, -0.25, -0.2 }, { -8, 0, 0 }, { 55, 10, 0 }, { 10, 0, -12 }),
			P({ -38, 10, 0, 0, -0.6, -0.5 }, { 6, -4, 0 }, { 75, 10, 0 }, { 34, 10, -6 }),
			P({ -36, 8, 0, 0, -0.62, -0.42 }, { 8, -4, 0 }, { 75, 10, 0 }, { 32, 10, -8 }), -- set, then heave
			P({ -26, 2, 0, 0, -0.55, -0.15 }, { 4, -2, 0 }, { 75, 10, 0 }, { 18, 4, -14 }),
			P({ -12, -4, 0, 0, -0.42, 0.1 }, { 0, 0, 0 }, { 75, 10, 0 }, { 4, 0, -20 }),
			P({ 2, -8, 0, 0, -0.2, 0.2 }, { -4, 2, 0 }, { 75, 10, 0 }, { 0, 0, -20 }),
			P({ -3, -6, 0, 0, -0.12, 0.05 }, { -6, 0, 0 }, { 75, 10, 0 }, { 40, 0, -14 }),
			P({ -9, -6, 0, 0, -0.14, -0.1 }, { -4, 0, 4 }, { 75, 10, 0 }, { 80, 0, -6 }),
			P({ -8, -6, 0, 0, -0.13, -0.08 }, { -6, 0, 5 }, { 75, 10, 0 }, { 80, 0, -6 }), -- you all right?
			P({ -3, -2, 0, 0, -0.05, 0 }, { -3, 0, 2 }, { 24, 0, 4 }, { 30, 0, -6 }),
			stand,
		}
		local helpFeet = { { -0.5, 0, 0 }, { -0.55, -0.45, 0.25 }, { -0.6, -0.9, 0 }, false, false, false, false, false, false, { -0.6, -0.9, 0 }, { -0.55, -0.45, 0.2 }, { -0.5, 0, 0 } }
		local on = B.read(game:GetService("ServerStorage").Animations.GetUp, false, rig) -- flat on the back, as GetUp starts
		-- the way InjuredIdle stands
		local hurt = P({ -13, 10, -4, 0.14, -0.2, 0 }, { -12, -8, 2 }, { 50, 58, 0, -0.12, -0.08, -0.5 }, { 8, 4, -7 })
		local rise = {
			on,
			P({ 78, 0, 0, 0, -2.2, 1.4 }, { -22, 6, 0 }, { 50, 0, 14 }, { -10, 0, -30 }, { 4, -6, 8 }, { 4, 8, -10 }),
			P({ 52, 0, 0, 0, -1.95, 1.1 }, { -26, 0, 0 }, { 75, 0, 6 }, { -40, 0, -24 }, { 36, -4, 6 }, { 34, 6, -8 }),
			P({ 46, 0, 0, 0, -1.85, 1.0 }, { -26, 0, 0 }, { 75, 0, 6 }, { -42, 0, -24 }, { 40, -4, 6 }, { 38, 6, -8 }),
			P({ 24, -3, 0, 0, -1.4, 0.7 }, { -20, 2, 0 }, { 75, 0, 6 }, { -24, 0, -30 }, { 44, -2, 4 }, { 44, 2, -6 }), -- off the ground
			P({ 2, -8, 0, 0, -0.95, 0.2 }, { -16, 4, 0 }, { 75, 0, 6 }, { -10, 0, -34 }),
			P({ -20, -10, -4, 0, -0.52, -0.3 }, { -4, 8, 0 }, { 75, 0, 6 }, { 24, 0, -30 }),
			P({ -24, 0, -6, 0, -0.42, 0.08 }, { -8, 4, 4 }, { 75, 0, 6 }, { 30, 0, -18 }), -- wobbles
			P({ -17, 4, -3, 0.06, -0.3, 0.05 }, { -2, 2, 2 }, { 75, 0, 6 }, { 24, 30, -6 }),
			P({ -14, 6, -4, 0.1, -0.24, 0 }, { 2, 2, 2 }, { 75, 0, 6 }, { 14, 10, -6 }), -- a nod of thanks
			P({ -14, 9, -4, 0.13, -0.22, 0 }, { -8, -4, 2 }, { 56, 44, 0, -0.1, -0.06, -0.4 }, { 9, 5, -7 }),
			hurt,
		}
		local down = { 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1 }
		local riseR = { { 0.5, -0.95, 0 }, false, false, false, false, false, { 0.5, -0.95, 0 }, { 0.55, -0.3, 0.2 }, { 0.55, 0.2, 0 } }
		local riseL = { { -0.7, -0.75, 0 }, false, false, false, false, false, false, false, { -0.7, -0.75, 0 }, { -0.75, -0.42, 0.12 }, { -0.8, -0.35, 0.06 } }
		local a, b = {}, {}
		for i, t in times do
			local p = clasp[i]
			a[i] = { t = t, stand = 1, pose = help[i], grip = { ["Right Arm"] = holdR[i], ["Left Arm"] = holdL[i] },
				hands = { ["Right Arm"] = p, ["Left Arm"] = { -1.3, 0.35, -2.35 } }, feet = { ["Right Leg"] = { 0.5, 0.1, 0 }, ["Left Leg"] = helpFeet[i] or nil } }
			b[i] = { t = t, stand = down[i], pose = rise[i], grip = { ["Right Arm"] = holdR[i], ["Left Arm"] = 0 },
				hands = { ["Right Arm"] = { -p[1], p[2], -p[3] - GAP } }, feet = { ["Right Leg"] = riseR[i] or nil, ["Left Leg"] = riseL[i] or nil } }
		end
		a[3].marker, b[3].marker, a[8].marker, b[8].marker = "Grab", "Grab", "Up", "Up"
		local here = function() return CFrame.identity end
		made.HelpUp = B.act("HelpUp", { priority = ACT, partner = here, frames = a }, rig)
		made.HelpedUp = B.act("HelpedUp", { priority = ACT, partner = here, frames = b }, rig)
	end
	return made
end
