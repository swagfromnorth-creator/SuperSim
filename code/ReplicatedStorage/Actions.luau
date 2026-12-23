--!strict
-- Walk-up actions: press the prompt on anything with one of these tags, and
-- your character stops, walks up to it, turns to face it and plays a short
-- animation. The server does the real thing (open the door, start the set,
-- eat the snack) at the moment named in "events".
--
-- To add one:
--   1. Tag the model or part (it needs a ProximityPrompt inside).
--   2. Add an entry here with the same name as the tag.
--   3. In a server script: Actions.bind("Tag", { check = ..., effect = ... })
--      (Server.Actions), saying what happens.
--
-- Fields:
--   anim     animation to play once they're there (ReplicatedStorage.Animations)
--   length   seconds the whole action takes, from arriving to free again
--   events   name = seconds after arriving. "effect" is the main thing; any
--            other name is handled by that tag's server code (fridge door...)
--   stepIn   seconds to step from where they stop into the exact spot
--            (onto the treadmill, behind the bar); nil = no step

export type Action = { anim: string?, length: number, events: { [string]: number }, stepIn: number?, instant: boolean? }

local Actions: { [string]: Action } = {
	Door = { anim = "DoorPush", length = 0.9, events = { effect = 0.42 }, instant = true },
	SnackFridge = { anim = "FridgeGrab", length = 1.95, events = { open = 0.35, prop = 1.1, effect = 1.15, close = 1.6 }, instant = true },
	Barbell = { anim = "LiftGrip", length = 0.85, stepIn = 0.35, events = { effect = 0.4 } },
	Treadmill = { anim = "StepUp", length = 0.9, stepIn = 0.45, events = { effect = 0.5 } },
	HeavyBag = { length = 0.7, stepIn = 0.3, events = { effect = 0.3 } },
	Bed = { length = 0.6, events = { effect = 0 } },
	StockBoxes = { anim = "PickUp", length = 1.0, events = { effect = 0.42 } },
	StockShelf = { anim = "PutAway", length = 0.9, events = { effect = 0.4 } },
}

return table.freeze(Actions)
