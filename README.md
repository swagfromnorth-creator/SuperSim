# SuperSim

A singleplayer Roblox superhero story game: open world, living city, breakable buildings, weighty fights, low-poly look. Played on a controller. Characters are R6.

This is a copy of the game's scripts and design notes, taken from Roblox Studio on 2026-12-22. The map, models, animations and sounds live in the Roblox place and are not here, so this does not run on its own.

## Where to start
1. `FRAMEWORK.md`: how the game is built today.
2. `notes/plan-framework-2026-12-22.md`: the planned reorganization. Not built yet, second opinions welcome.
3. `RECAP.md`: what is done, what is decided, what is next.
4. `notes/SuperSim-GDD.md`: the full design. `notes/episode1-script.md`: the first episode.
5. `code/`: every script, in the same folders as in Studio. `code/place-tree.txt` lists what else is in the place.

`.client.luau` runs on the player's side, `.server.luau` on the server, plain `.luau` files are modules.

## Good to know when reviewing
- Singleplayer only: no PvP, and server size is meant to be 1.
- There are two fights on purpose. The street fight is for Episode 1; the free-flow fight (`FlowFight`) unlocks in Episode 2.
- Saving is switched off for now, and `LiveTesting` is on. Both are deliberate while testing.
- Known problem: citizens walk into light poles and doors and get stuck.