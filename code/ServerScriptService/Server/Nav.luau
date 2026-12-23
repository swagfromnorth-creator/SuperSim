--!strict
-- Invisible map helpers, and the one place citizens ask for paths.
--
-- Workspace.NavHelpers (move these around in Studio, they're plain parts):
--   WalkZones  sidewalks. After running off, people rejoin their walk inside one.
--   Blockers   calm paths go around these (PathfindingModifier "NavBlocker").
--              Pathfinding only sees them with CanQuery on; the "NavHelpers"
--              collision group keeps normal raycasts from hitting them.
--   SafeSpots  where scared people run to. Attributes: Capacity (people) and
--              DoorLink (optional: name of the DoorLink to go through first).
--   DoorLinks  stand here, outside a door. Attachment "Inside" is where to stand
--              inside, ObjectValue "Door" is the door to open.
--   Danger     made while the game runs: incident spots calm paths avoid.
-- In Studio they are coloured see-through boxes. In a game they are invisible,
-- unless NavHelpers has the attribute ShowHelpers = true (tick it on the server
-- during a playtest to see them).
--
-- Paths: Nav.request(from, to, callback) asks for one. Paths are cached per pair
-- of spots (rounded to CACHE_GRID studs) and only STARTS_PER_STEP new computes
-- start each frame, so a crowd running at once doesn't stall the server.

local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CACHE_TIME = 30 -- seconds a computed path is reused
local FAILED_TIME = 5 -- seconds a "no way there" answer is reused
local CACHE_GRID = 6 -- studs: starts and goals this close share a path
local STARTS_PER_STEP = 2 -- new path computes started per frame
local MAX_BUSY = 6 -- computes running at once
local NEAR_PLAYER = 180 -- only bodies this close to a player use pathfinding
local SHOWN = 0.6 -- transparency when shown

local AGENTS: { [string]: any } = {
	-- Everyday walking and running away: around blockers and danger.
	calm = { AgentRadius = 1.5, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 6,
		Costs = { NavBlocker = math.huge, Danger = 30 } },
	-- Fights: blockers are only a nuisance, so nobody gives up a chase over them.
	chase = { AgentRadius = 1.5, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 6,
		Costs = { NavBlocker = 8, Danger = 1 } },
}

local FLAT = Vector3.new(1, 0, 1)

local Nav = {}
Nav.NEAR_PLAYER = NEAR_PLAYER
Nav.stats = { asked = 0, computes = 0, hits = 0, failed = 0, queuedMax = 0, waitTotal = 0, done = 0, busyMax = 0 }

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end
Nav.flatDistance = flatDistance

if not PhysicsService:IsCollisionGroupRegistered("NavHelpers") then
	pcall(function()
		PhysicsService:RegisterCollisionGroup("NavHelpers")
		for _, group in PhysicsService:GetRegisteredCollisionGroups() do
			PhysicsService:CollisionGroupSetCollidable("NavHelpers", group.name, false)
		end
	end)
end

local folder = workspace:WaitForChild("NavHelpers", 10) :: Folder?
local dangerFolder: Folder? = nil

---------------------------------------------------------------- the helpers

local function look(part: BasePart, show: boolean)
	part.Transparency = if show then SHOWN else 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = false
	-- Only parts that change paths need CanQuery.
	part.CanQuery = part:FindFirstChildOfClass("PathfindingModifier") ~= nil
	part.CollisionGroup = "NavHelpers"
	for _, child in part:GetChildren() do
		if child:IsA("Attachment") then
			child.Visible = show
		end
	end
end

local function shown(): boolean
	return folder ~= nil and folder:GetAttribute("ShowHelpers") == true
end

local function lookAll()
	if folder then
		for _, part in folder:GetDescendants() do
			if part:IsA("BasePart") then
				look(part, shown())
			end
		end
	end
end

local cache: { [string]: any } = {}
local forgetSoon = false

if folder then
	lookAll()
	folder:GetAttributeChangedSignal("ShowHelpers"):Connect(lookAll)
	folder.DescendantAdded:Connect(function(item)
		if item:IsA("BasePart") then
			look(item, shown())
		end
	end)
	local danger = folder:FindFirstChild("Danger") or Instance.new("Folder")
	danger.Name = "Danger"
	danger.Parent = folder
	dangerFolder = danger :: Folder
end

local function parts(name: string): { BasePart }
	local list = {}
	local holder = folder and folder:FindFirstChild(name)
	if holder then
		for _, part in holder:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(list, part)
			end
		end
	end
	return list
end

-- Is this point inside the part's box (with some head room)?
local function inside(part: BasePart, position: Vector3): boolean
	local offset = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(offset.X) <= half.X and math.abs(offset.Z) <= half.Z and math.abs(offset.Y) <= half.Y + 5
end

function Nav.hasWalkZones(): boolean
	return #parts("WalkZones") > 0
end

function Nav.inWalkZone(position: Vector3): boolean
	for _, zone in parts("WalkZones") do
		if inside(zone, position) then
			return true
		end
	end
	return false
end

-- A straight walk from a to b that cuts through a blocker or danger zone?
function Nav.crossesBlocker(a: Vector3, b: Vector3): boolean
	local zones = parts("Blockers")
	if dangerFolder then
		for _, part in dangerFolder:GetChildren() do
			if part:IsA("BasePart") then
				table.insert(zones, part)
			end
		end
	end
	if #zones == 0 then
		return false
	end
	local steps = math.max(1, math.ceil(flatDistance(a, b) / 2))
	for i = 1, steps do
		local point = a:Lerp(b, i / steps)
		for _, zone in zones do
			if inside(zone, point) then
				return true
			end
		end
	end
	return false
end

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.FilterDescendantsInstances = { workspace:WaitForChild("City") }

-- Is the way clear at knee height (and not through a blocker, for calm walks)?
function Nav.clear(from: Vector3, to: Vector3, calm: boolean?): boolean
	local low = Vector3.new(0, 1.5, 0)
	local offset = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if offset.Magnitude < 0.05 then
		return true
	end
	if offset.Magnitude > 1000 then
		return false -- further than Roblox can check in one go
	end
	if workspace:Blockcast(CFrame.new(from - low), Vector3.new(2, 1, 2), offset, walls) then
		return false
	end
	return not (calm and Nav.crossesBlocker(from, to))
end

-- Is any player close enough that this body is worth a real path?
function Nav.nearPlayer(position: Vector3, radius: number?): boolean
	local limit = radius or NEAR_PLAYER
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if root and (root.Position - position).Magnitude < limit then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- safe spots and doors

local occupied: { [BasePart]: number } = {}

-- Safe spots worth running to from here, best first: further from the danger
-- than we are, not back past it, and not full.
function Nav.safeSpots(from: Vector3, danger: Vector3, reach: number): { BasePart }
	local away = (from - danger) * FLAT
	local found = {}
	for _, spot in parts("SafeSpots") do
		local trip = (spot.Position - from) * FLAT
		local safe = flatDistance(spot.Position, danger)
		local capacity = spot:GetAttribute("Capacity") or 6
		if trip.Magnitude <= reach and safe > away.Magnitude + 6 and safe > 18 and (occupied[spot] or 0) < capacity then
			local past = away.Magnitude > 0.5 and trip.Magnitude > 0.5 and trip.Unit:Dot(away.Unit) < -0.3
			if not past then
				table.insert(found, { spot = spot, score = trip.Magnitude - safe * 0.3 })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.score < b.score
	end)
	local list = {}
	for _, entry in found do
		table.insert(list, entry.spot)
	end
	return list
end

function Nav.claim(spot: BasePart)
	occupied[spot] = (occupied[spot] or 0) + 1
end

function Nav.release(spot: BasePart)
	occupied[spot] = math.max((occupied[spot] or 1) - 1, 0)
end

-- Somewhere to stand on a spot, spread out so a crowd doesn't stack up.
function Nav.standOn(spot: BasePart, random: Random): Vector3
	local half = spot.Size / 2
	local x = random:NextNumber(-half.X, half.X) * 0.7
	local z = random:NextNumber(-half.Z, half.Z) * 0.7
	return (spot.CFrame * CFrame.new(x, 0, z)).Position
end

function Nav.doorLinks(): { BasePart }
	return parts("DoorLinks")
end

function Nav.doorLink(name: string): BasePart?
	for _, link in parts("DoorLinks") do
		if link.Name == name then
			return link
		end
	end
	return nil
end

-- Where to stand inside, and the door, for a DoorLink.
function Nav.through(link: BasePart): (Vector3, BasePart?)
	local spot = link:FindFirstChild("Inside")
	local door = link:FindFirstChild("Door")
	local inner = if spot and spot:IsA("Attachment") then spot.WorldPosition else link.Position
	local part = if door and door:IsA("ObjectValue") and door.Value and door.Value:IsA("BasePart") then door.Value else nil
	return inner, part
end

---------------------------------------------------------------- danger zones

-- Calm paths keep away from here for a while.
function Nav.danger(position: Vector3, radius: number, seconds: number)
	if not dangerFolder then
		return
	end
	local untilTime = os.clock() + seconds
	for _, part in dangerFolder:GetChildren() do
		if part:IsA("BasePart") and flatDistance(part.Position, position) < radius * 0.5 then
			part:SetAttribute("Until", math.max(part:GetAttribute("Until") or 0, untilTime))
			return
		end
	end
	local part = Instance.new("Part")
	part.Name = "Danger"
	part.Color = Color3.fromRGB(255, 120, 40)
	part.Material = Enum.Material.SmoothPlastic
	part.Size = Vector3.new(radius * 2, 8, radius * 2)
	part.Position = Vector3.new(position.X, position.Y + 1, position.Z)
	part:SetAttribute("Until", untilTime)
	part:SetAttribute("Radius", radius)
	local modifier = Instance.new("PathfindingModifier")
	modifier.Label = "Danger"
	modifier.Parent = part
	part.Parent = dangerFolder
	forgetSoon = true
end

-- Inside a danger zone (plus a margin)?
function Nav.inDanger(position: Vector3, margin: number?): boolean
	if not dangerFolder then
		return false
	end
	for _, part in dangerFolder:GetChildren() do
		if part:IsA("BasePart") and flatDistance(part.Position, position) < (part:GetAttribute("Radius") or 10) + (margin or 0) then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- paths

local waiting: { [string]: { any } } = {}
local queue: { any } = {}
local busy = 0

local function cell(v: Vector3): string
	return `{math.round(v.X / CACHE_GRID)},{math.round(v.Y / 8)},{math.round(v.Z / CACHE_GRID)}`
end

-- Asks for a path. callback(points) gets the corners to walk through, or nil
-- when there's no way there. A cached path answers straight away (before
-- request returns); a new one waits its turn.
function Nav.request(from: Vector3, to: Vector3, callback: ({ Vector3 }?) -> (), agent: string?)
	local kind = agent or "calm"
	local key = `{kind}:{cell(from)}>{cell(to)}`
	Nav.stats.asked += 1
	local known = cache[key]
	if known and os.clock() < known.expires then
		Nav.stats.hits += 1
		callback(known.points)
		return
	end
	local list = waiting[key]
	if list then
		table.insert(list, callback)
		return
	end
	waiting[key] = { callback }
	table.insert(queue, { key = key, from = from, to = to, kind = kind, asked = os.clock() })
	Nav.stats.queuedMax = math.max(Nav.stats.queuedMax, #queue)
end

local function compute(job: any)
	busy += 1
	Nav.stats.busyMax = math.max(Nav.stats.busyMax, busy)
	Nav.stats.computes += 1
	local path = PathfindingService:CreatePath(AGENTS[job.kind] or AGENTS.calm)
	local ok = pcall(path.ComputeAsync, path, job.from, job.to)
	local points: { Vector3 }? = nil
	if ok and path.Status == Enum.PathStatus.Success then
		local list = {}
		for _, waypoint in path:GetWaypoints() do
			table.insert(list, waypoint.Position)
		end
		points = list
	else
		Nav.stats.failed += 1
	end
	busy -= 1
	local now = os.clock()
	cache[job.key] = { points = points, expires = now + (if points then CACHE_TIME else FAILED_TIME) }
	Nav.stats.done += 1
	Nav.stats.waitTotal += now - job.asked
	local list = waiting[job.key]
	waiting[job.key] = nil
	for _, callback in list or {} do
		task.spawn(callback, points)
	end
end

-- Where to start on a path that may have been made from a few studs away.
function Nav.startAt(points: { Vector3 }, position: Vector3): number
	local best, close = 1, math.huge
	for i = 1, math.min(#points, 4) do
		local away = flatDistance(points[i], position)
		if away < close then
			best, close = i, away
		end
	end
	return if close < 2 then best + 1 else best
end

-- The next corner of a route { points, at } to walk to, skipping reached ones.
-- reach: how close counts as reached (more for runners, so they don't stop at each).
function Nav.nextPoint(route: any, position: Vector3, reach: number?): Vector3?
	local points = route.points
	if not points then
		return nil
	end
	local near = reach or 2
	while points[route.at] and flatDistance(points[route.at], position) < (if route.at == #points then 2 else near) do
		route.at += 1
	end
	return points[route.at]
end

-- Forget all paths (the city changed: a wall came down, a danger zone came or went).
function Nav.forget()
	table.clear(cache)
end

local nextClean = 0
RunService.Heartbeat:Connect(function()
	local started = 0
	while #queue > 0 and started < STARTS_PER_STEP and busy < MAX_BUSY do
		started += 1
		task.spawn(compute, table.remove(queue, 1))
	end
	local now = os.clock()
	if now < nextClean then
		return
	end
	nextClean = now + 1
	if dangerFolder then
		for _, part in dangerFolder:GetChildren() do
			if now > (part:GetAttribute("Until") or 0) then
				part:Destroy()
				forgetSoon = true
			end
		end
	end
	if forgetSoon then
		forgetSoon = false
		Nav.forget()
	else
		for key, known in cache do
			if now > known.expires then
				cache[key] = nil
			end
		end
	end
end)

-- Walls coming down open (and close) ways through.
local city = workspace:FindFirstChild("City")
if city then
	city.DescendantRemoving:Connect(function(item)
		if item:IsA("BasePart") and item.CanCollide then
			forgetSoon = true
		end
	end)
end

return Nav
