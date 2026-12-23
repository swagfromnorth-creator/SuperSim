--!strict
-- Everyone who lives in the city, as plain data. Bodies come later and only
-- near players.

export type Citizen = {
	id: string,
	name: string,
	gender: string, -- "Male" or "Female", from their look's Gender attribute
	age: number,
	home: string,
	job: string?,
	workplace: string?,
	health: number,
	money: number,
}

local FIRST = require(game:GetService("ReplicatedStorage"):WaitForChild("LookKit")).FIRST

local LAST = {
	"Abara", "Alder", "Barlow", "Bianchi", "Calloway", "Cho", "Danner", "Diaz", "Ekberg", "Farrow",
	"Fontaine", "Gallo", "Grady", "Haddad", "Holt", "Ibarra", "Ito", "Jansen", "Kaplan", "Keane",
	"Kowal", "Lund", "Maddox", "Mbeki", "Moreno", "Nair", "Novak", "Okafor", "Orlov", "Pace",
	"Pham", "Quill", "Ramos", "Reyes", "Sable", "Santos", "Tanaka", "Thorne", "Usman", "Vance",
	"Varga", "Weller", "Wu", "Yates", "Yilmaz", "Zeller", "Ziegler", "Zorn",
}

local LATE_STAFF = 8 -- people hired by each "late" place

local Citizens = {}

function Citizens.generate(seed: number, count: number, places: { any }): { Citizen }
	local random = Random.new(seed)
	local citizens: { Citizen } = {}
	local usedNames: { [string]: boolean } = {}
	local household = 0
	local first, late = {}, {}
	for _, place in places do
		table.insert(if place.late then late else first, place)
	end

	local looks = game:GetService("ServerStorage"):FindFirstChild("CitizenLooks")

	while #citizens < count do
		household += 1
		local surname = LAST[random:NextInteger(1, #LAST)]
		for _ = 1, math.min(random:NextInteger(1, 4), count - #citizens) do
			local look = looks and looks:FindFirstChild("npc:" .. (#citizens + 1))
			local gender = look and look:GetAttribute("Gender") or "Male"
			local firsts = FIRST[gender]
			local name
			repeat
				name = firsts[random:NextInteger(1, #firsts)] .. " " .. surname
			until not usedNames[name]
			usedNames[name] = true

			local citizen: Citizen = {
				id = "npc:" .. (#citizens + 1),
				name = name,
				gender = gender,
				age = random:NextInteger(18, 75),
				home = "home:" .. household,
				health = 100,
				money = random:NextInteger(10, 500),
			}
			if random:NextNumber() < 0.85 then
				local place = first[random:NextInteger(1, #first)]
				citizen.workplace = place.id
				citizen.job = place.jobs[random:NextInteger(1, #place.jobs)]
			end
			table.insert(citizens, citizen)
		end
	end
	for _, place in late do
		local wanted = LATE_STAFF
		for _, citizen in citizens do
			if wanted > 0 and not citizen.job then
				citizen.workplace = place.id
				citizen.job = place.jobs[wanted % #place.jobs + 1]
				wanted -= 1
			end
		end
	end
	return citizens
end

-- Gives the city a past: families, coworkers, friends and grudges.
function Citizens.seedRelationships(citizens: { Citizen }, relationships: any, seed: number)
	local random = Random.new(seed + 1)

	local function connect(a: Citizen, b: Citizen, low: number, high: number, bond: string?)
		if a == b or relationships:get(a.id, b.id) then
			return
		end
		-- Each side rolls separately, so feelings are not always returned.
		relationships:change(a.id, b.id, random:NextInteger(low, high), 0)
		relationships:change(b.id, a.id, random:NextInteger(low, high), 0)
		if bond then
			relationships:setBond(a.id, b.id, bond)
			relationships:setBond(b.id, a.id, bond)
		end
	end

	for i, a in citizens do
		for j = i + 1, #citizens do
			local b = citizens[j]
			if b.home ~= a.home then
				break -- households are generated next to each other
			end
			if random:NextNumber() < 0.12 then
				connect(a, b, -70, -20, "family")
			else
				connect(a, b, 35, 90, "family")
			end
		end
	end

	local staff: { [string]: { Citizen } } = {}
	local workplaces: { string } = {}
	for _, citizen in citizens do
		local workplace = citizen.workplace
		if workplace then
			if not staff[workplace] then
				staff[workplace] = {}
				table.insert(workplaces, workplace)
			end
			table.insert(staff[workplace], citizen)
		end
	end
	for _, workplace in workplaces do
		local team = staff[workplace]
		for i, citizen in team do
			for step = 1, 2 do
				connect(citizen, team[(i + step - 1) % #team + 1], -25, 50, "coworker")
			end
		end
	end

	local function anyone(): Citizen
		return citizens[random:NextInteger(1, #citizens)]
	end
	for _ = 1, #citizens // 2 do
		connect(anyone(), anyone(), 30, 75)
	end
	for _ = 1, #citizens // 7 do
		connect(anyone(), anyone(), -85, -35)
	end
end

return Citizens
