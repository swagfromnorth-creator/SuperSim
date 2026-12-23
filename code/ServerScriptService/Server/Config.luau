--!strict
return {
	-- The same seed makes the same citizens in every server, so a saved grudge
	-- with "npc:17" always means the same person. Changing the seed, the count
	-- or the places changes who everyone is.
	CitizenSeed = 20261,
	CitizenCount = 300,

	GridSize = 8,
	CellSize = 250,

	WalkSpeed = 8,
	-- Citizens get a body inside BodyRadius and lose it past BodyKeepRadius.
	BodyRadius = 320,
	BodyKeepRadius = 340,
	BodiesPerPlayer = 20,
	MaxBodies = 100,
	-- In plain view, bodies only appear or vanish beyond these distances, and
	-- they fade. Anywhere closer it has to happen out of sight.
	VisibleSpawnDistance = 240,
	VisibleRemoveDistance = 450,
	-- Nobody pops in closer than this, unless the player just arrived.
	MinSpawnDistance = 70,

	InteriorFillDistance = 80,
	InteriorKeepDistance = 110,
	InteriorEmptyAfter = 20,

	Places = {
		{ id = "diner", name = "The Copper Kettle", jobs = { "Cook", "Server", "Dishwasher" } },
		{ id = "clinic", name = "Eastgate Clinic", jobs = { "Doctor", "Nurse", "Receptionist" } },
		{ id = "gym", name = "Ironworks Gym", jobs = { "Trainer", "Boxer", "Cleaner" } },
		{ id = "station", name = "Ward 4 Station", jobs = { "Officer", "Detective", "Dispatcher" } },
		{ id = "paper", name = "The Morning Lantern", jobs = { "Reporter", "Editor", "Photographer" } },
		-- "late" places hire people who were out of work, so nobody else's life changes.
		{ id = "shop", name = "Corner Goods", late = true, jobs = { "Shopkeeper", "Cashier" } },
		{ id = "docks", name = "Pier 9", jobs = { "Loader", "Crane Operator", "Guard" } },
	},
}
