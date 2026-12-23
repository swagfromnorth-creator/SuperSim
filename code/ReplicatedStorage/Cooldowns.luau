--!strict
-- How long players wait between actions, in seconds. Shared by the controls
-- (which show the wait) and the server (which enforces it, a little leniently
-- for players with slow internet).
return {
	-- Talking (Focus / Server.Main)
	Talk = 1.5, -- between any two compliments or insults
	TalkSamePerson = 6, -- before the same thing can be said to the same person again

	-- Fighting (CombatControls / Server.Combat)
	ComboMax = 3, -- punches in a row
	ComboRest = 0.5, -- then a short breather (the last punch's heavy feet do the rest)
	Grab = 3.5, -- between running grabs (tackles)
	Kick = 1.3, -- after a kick, before the next one (stomps don't count; controls only)

	Lenience = 0.85, -- the server accepts actions this much sooner
}
