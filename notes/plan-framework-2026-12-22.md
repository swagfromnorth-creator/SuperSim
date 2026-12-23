# Plan: reorganize the game's code (2026-12-22)

Planning only, nothing here is built. The numbers were read from the open place on 2026-12-22.

**Goal:** the game plays exactly the same, but every script has a clear home, one thing starts them all, and only one script is in charge of each shared thing (camera, walking speed, screen effects, buttons). And it is built as a singleplayer game, not a 60-player one.

## What's wrong today

| Problem | What I found | Why it matters |
|---|---|---|
| No starter on the player's side | 31 separate LocalScripts in `StarterPlayerScripts`, all starting by themselves in no fixed order | They wait on each other with `WaitForChild` and signs like `InMenu`. New ones can break old ones |
| Two giants | `FlowFight` 2,551 lines and `FlowFightServer` 1,561. Also `CombatControls` 1,229 and `Server.Combat` 1,292 | Hard to change safely. Luau allows 200 locals in one scope; `CombatControls` has 121 at the top level, `FlowFight` 116 |
| Two fight systems side by side | The old fight and the new one each have their own dodge, carry, button handling and hit rules | A fix in one doesn't reach the other. You're keeping both (Ep 1 and Ep 2), so they need shared parts |
| Many hands on one thing | Five scripts have their own colour effect (`Concussion`, `SlowMo`, `FightBody`, `Outcome`, `ProfileScreen`). Four set the camera's view (`OverheadCamera`, `Creator`, `MainMenu`, `FlowFight`). `CombatControls` and `FlightControls` both set your walking speed, and about ten server scripts set the citizens' | Effects stack or cancel, and speed can get stuck |
| Shared code in one pile | About 25 modules loose in `ReplicatedStorage`: UI, effects, data and rules mixed | This is why it looks like there are no libraries. They exist, but nothing shows what is what |
| Test tools mixed in | `DevBar`, `DevFlightPreview`, `StreamCounter`, `TestingStats` sit next to the real game | Easy to ship by accident |
| Old leftovers | 83 backup folders with 399 old scripts in `ServerStorage` | Players never download them, but they bloat the place and every search |

## What's fine
- **Few StarterCharacterScripts.** Those restart every time you respawn. That suits healing, but it would reset the camera, HUD and menus. One is about right.
- **Many modules.** Small modules with one job are what we want. The problem is loose *scripts*, not modules.
- **The server side is closer.** `Server.Main` already starts most of it in order. Four scripts start apart from it: `AppearanceStart`, `LivingStart`, `FlightSmash` and `FlowFightServer` (plus the test one, `DevDemolishServer`).

## What singleplayer changes
Roblox always runs a server, even for one player, so the split stays. What changes is who decides what.

1. **One player per server.** It is set to **60** now, so strangers could land in the same city. This is a setting on the Creator Hub, which you change yourself.
2. **Your fights decided on your side.** Today your punch goes to the server, the server decides if it hit, and the answer comes back. That guards against cheating other players, who don't exist here. Deciding it on your side makes hits instant, even on a bad connection.
3. **The server keeps:** saving, money, unlocks, hero profile, the citizens' lives and the city. If you ever sell things or add leaderboards, those stay safe.
4. **Slow motion and pausing** can really slow or stop everyone, since nobody else is there.
5. **Drop the many-player code** as we pass it: loops over all players, tables per player, sending to everyone.

## The new layout

```
ReplicatedStorage
  Shared      rules and data: Moves, Reactions, Tags, Controls, Cooldowns, Districts, Powers
  UI          MaskUI, ProfileMask, ComboCounter
  Effects     Effects, FlightEffects, Clouds, Concussion, SlowMo, Sounds, Rumble
  Remotes     every event in one place
  Assets      animations, models

StarterPlayerScripts
  Client      the ONLY LocalScript: starts everything below, in order
    Core      Camera, Movement, Input, ScreenEffects, Preload
    Fight     Shared parts, Street (Ep 1), FreeFlow (Ep 2)
    Flight
    City      citizen movement, fading, faces, sounds
    Screens   Menu, Creator, Hud, Prompts, Pockets, Profile, Gym, Sleep
    Dev       test tools, only started when testing is on

ServerScriptService
  Server      the ONLY Script: starts everything below, in order
    Player    Saves, Life, Profile, Unlocks, Appearance
    Fight     Combat, FreeFlow, Ragdoll, Smash
    People    Citizens, Population, Brains, Civilians, Living
    City      Doors, Fixtures, Clock
    Dev
```

**One pattern for every module:** `start()`, and `stop()` where it can be switched off. If one fails to start, the starter names it and carries on with the rest.

**One owner each:**
- `Camera`: others ask for a shot, the most important one wins.
- `Movement`: others ask for "slow to 40%" or "stand still" and let go again. The lowest wins, so nothing stays stuck.
- `ScreenEffects`: one place mixes the colours, blur and dark edges.
- `Input`: one list of who has the buttons now (menu, fight, flying, walking).

## Order of work
Each step is its own backup and playtest, and the game works after every one.

1. **Clean up.** Save the backups to a file on disk, check the file, then take them out of the place. Sort the modules into folders and fix every path, including the Scene Viewer and the builders. No behaviour changes.
2. **One starter.** The LocalScripts become modules started by `Client`, and the loose server scripts by `Server`. Tiny ones merge: `MoodFacePreload` into `Preload`, `FightEffects`, `BodyHits` and `Haptics` into one "hit feedback", `StreamCounter` and `TestingStats` into `Dev`.
3. **One owner each:** Movement, ScreenEffects, Camera, Input, one at a time.
4. **Split the fights.** Pull out what both share (dodge, targeting, hits, walls), then cut each giant into parts: strikes, grabs, counters, finishers, enemies.
5. **Fights on your side.** Hits decided on the player's side, street fight first. This is the one step you should feel.
6. **Citizens in the free-flow fight.** Already planned, and much easier after step 4.

**Suggested timing:** steps 1 to 3 now, before clouds, since every new feature adds to the mess. Steps 4 and 5 right before the next fight work.

## How we know nothing broke
A checklist run after every step: menu, creator, walk, run, talk, loot, buy, train, sleep, street fight, knockout, kill, fly, smash a wall, the J fight, hero profile, F2 commands, no errors in the log. As much as possible becomes one F2 command, `check`.

## Risks
- Moving scripts breaks paths. Each step searches for every use of what it moves.
- If another chat edits the game at the same time, work can get lost. Only one chat should touch it during steps 1 to 4.
- Step 5 changes how fights feel, so you try it before the old way is removed.
