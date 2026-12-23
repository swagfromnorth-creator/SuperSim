# SuperSim: how the game is built today (2026-12-22)

This is for anyone, person or AI, giving a second opinion on the game. It describes what exists now, not what is planned. The code is in `code/`, a copy taken from Roblox Studio on the date above. Studio holds the real version, so the copy goes out of date.

**What I'd like from you**
1. What would you change first in the structure, and why?
2. What is over-built or missing for a **singleplayer** Roblox game?
3. Where do you expect bugs or slowdowns?
4. What do you think of the game itself: what stands out, and what is weak?

Please point to files and lines, and say what you couldn't check. Section 9 has problems we already know about; tell us if you disagree with them.

---

## 1. The game
A singleplayer, open-world superhero story game on Roblox, in Luau, with R6 characters. You start as a nobody in Calder Row, a neighborhood that a company, Halvard Labs, is buying up block by block. An accident at its drilling site gives you powers. You choose who to help, and people remember what you do.

- **Story:** five episodes. Episode 1 will be released first. **None of the story is playable yet.** The places for Episode 1 and the character models are built.
- **City life:** 300 citizens with names, jobs, friendships and grudges. They work, eat, chat, gossip, run away, fight back and help each other.
- **Fighting:** a slower, weighty street fight for Episode 1, and a faster free-flow fight against groups that unlocks in Episode 2. The second one only exists as a test arena (J key).
- **Flying:** take off, hover, boost, and smash through walls.
- **Breakable buildings:** holes are cut where something hits.
- **Everyday life:** gym training, a job stocking shelves, snacks, sleep, money.
- **Hero profile:** a hidden score and five levels, from Lifeline to Too Far Gone, shown as a mask that changes.
- **Input:** made for a DualSense controller first; keyboard and mouse also work.

Rules for the design: borrow mechanics from other games, never names, characters or art. Low-poly effects. No narration, and titles instead of numbers.

## 2. Size

| What | How much |
|---|---|
| Scripts that run in the game | 116: 32 LocalScripts, 7 server Scripts, 77 ModuleScripts |
| Code | about 1.1 million characters |
| City | 38,232 parts, 96 lights, streaming on (128 minimum, 384 target) |
| Animations | 336 clips, 330 of them uploaded |
| Building tools, never run in the game | another 38 modules in `ServerStorage` |

No outside libraries or frameworks. No automated tests. The code was mostly written by AI, one feature at a time, and tested in Studio playtests. Most files are `--!strict`, though many use `any`.

## 3. Where things live

```
ReplicatedStorage                 both sides can read it
  Combat/      Moves (every strike and its numbers), Reactions, Tags, Fight,
               MoveTracks + MovePlayer (play clips and sounds), 11 events
  Life/        Reps, 6 events
  FlowFight/   Config (every number of the new fight), 1 event
  Actions      walk-up actions: doors, beds, gym machines, fridge; 4 events
  Controls     every button in one list; scripts ask for actions by name
  MaskUI, ProfileMask, ComboCounter, HudArt               UI
  Effects, FlightEffects, Clouds, CloudBankShowcase,
  Concussion, SlowMo, Sounds, Rumble                      show only
  Districts, Powers, Cooldowns, Walls, Flight, Markers,
  LookKit, MoodsValue, GameModeSettings                   data and shared rules
  Animations   336 light copies: a name, settings and the uploaded ID

ServerScriptService
  Server/
    Main             starts most of the server and ties it together
    Citizens         who the 300 people are, as plain data
    Population       who has a body right now
    Bodies           builds that body
    Brains           fight, run or help a friend
    Civilians/       walking, chats, gossip, noticing things, trips
    Living/          jobs and customers: Diner, Shop, Gym, Outside, Actor
    Relationships    who feels what about whom
    Combat, Pins, Ragdoll, InCombat      street fights and floor fights
    Life, Stats, Profile, Unlocks, Factions, Saves, Appearance    the player
    Nav, Paths, Doors, Fixtures, Clock, Smash                     the city
    DevCommands      the F2 test commands
  FlowFightServer    the new fight's enemies and rules
  FlightSmash        breaks walls you fly through
  DevDemolishServer  test tool

StarterPlayer
  StarterPlayerScripts      31 LocalScripts, no folders (section 5)
  StarterCharacterScripts   Health (slow healing, not during a fight)

Workspace
  City           the map, in lots
  NavHelpers     sidewalks, blockers and safe spots for citizens
  demolishion    the module that cuts holes in walls (that spelling)
```

## 4. How the server starts and runs
There are seven server Scripts. `Server/Main` is the main one:

1. Makes 300 citizens from a fixed seed, so "npc:17" is always the same person.
2. Creates `Population`, `Combat`, `Brains` and `Civilians`, and connects them with callbacks passed in as tables.
3. Starts DevCommands, Population, Life, Factions, Profile, Doors, Fixtures, then Saves last.

`AppearanceStart`, `LivingStart`, `FlowFightServer`, `FlightSmash` and `DevDemolishServer` start separately. The seventh is the healing script on your character.

**Citizens.** All 300 exist as data. Only those near you get a body: up to 20 per player, inside 320 studs. Others need no updates, because their place on their walk can be worked out from the clock. A body is a plain table (`body`) that many modules read and write.

**Who controls a citizen.** Fighting (`body.fight`, Brains) beats you talking to them (`body.talk`, Main), which beats everyday things (`body.act`, Civilians and Living). This is a shared rule that each module checks for itself, not one controller.

**When you hurt someone.** `Main.happened` updates feelings, faces, gossip, the hero profile and the knockout effect.

**Saving.** `Saves` stores player attributes in a DataStore, with a lock so two servers can't use one save. A module lists what it wants kept with `Saves.keep("Money", ...)`. **It is switched off for now**: every visit starts from nothing.

## 5. How the player's side starts and runs
There is no main script. All 31 LocalScripts start by themselves and find what they need with `WaitForChild`.

| Group | Scripts |
|---|---|
| Fighting | CombatControls (1,228 lines), FlowFight (2,550), BodyHits, FightEffects, FightBody, Haptics, Outcome, TagEffects |
| Moving and camera | FlightControls, OverheadCamera, Actions, Focus |
| Screens | MainMenu, Creator, Hud, Prompts, InventoryScreen, LifeScreen, ProfileScreen, NoRobloxBars |
| City | CitizenMoves, CitizenFade, LivingClient, LifePoses, WorldSounds |
| Loading | Preload, MoodFacePreload |
| Test tools | DevBar, DevFlightPreview, StreamCounter, TestingStats |

One more LocalScript belongs to the Demolisher, a test tool in `StarterPack`.

**How they work together:** mostly through attributes on the player or character. `InMenu` is set by the menu and creator and read by eight scripts. `Flying` is set by FlightControls and read by seven. Also `Creating`, `MenuDone`, `LookReady`, `Loaded`, `Running` and `InCombat`.

**Buttons:** `ContextActionService` with priority numbers. The main menu is 6000, a block while you're stunned is 4500, and fight buttons are lower.

**Camera:** `OverheadCamera` picks a shot (explore, run, fight, fly) and glides to it. The menu, creator, focus and new fight take over by running later in the frame.

**UI:** built in code, not in StarterGui. `MaskUI` has the shared fonts, colours, panels and bars.

## 6. The two fights
**Street fight** (`CombatControls` and `Server/Combat`)
1. You press punch. Your side plays the clip at once and sends the move's name and who you're aiming at.
2. The server checks you may attack, then watches for someone in reach until the moment the punch lands.
3. The server decides the hit, damage and reaction, and tells your side.
4. Your side waits up to 0.24 s for that answer before it counts the punch as a miss.

Numbers live in `Combat/Moves`. `Tags` are short labels such as "slowed" or "held" that any script can add. Tackles and floor fights are in `Server/Pins`.

**Free-flow fight** (`FlowFight`, `FlowFightServer`, `FlowFight/Config`)
A separate system with its own enemies, not the city's people. **Your side decides whom you hit** and reports it ("Strike", "Grab", "Throw", "Finish"). The server moves the enemies, picks who attacks, and applies damage. So the two fights make opposite choices about who decides.

It has counters, grabs, throws, knockouts, wall finishers, heavy enemies and slow motion. It shares `Tags`, `Ragdoll`, `MoveTracks` and the effects with the street fight, but has its own dodge, movement, targeting and button code.

## 7. Animations
Clips are made by code (the `*Moves` builders in `ServerStorage`), kept as KeyframeSequences in `ServerStorage.Animations`, and uploaded by hand. Players only download light copies without keyframes (`ReplicatedStorage.Animations`), made by `ServerStorage.ClipStore`. Ten copies keep their keyframes: four menu poses and the six clips that are not uploaded yet. The uploaded ID is an attribute on each clip. In Studio, a clip that hasn't been uploaded still plays; in the published game it doesn't.

A few scripts read the keyframes themselves: the main menu (frozen poses), `FlowFightServer` and `Living/Actor`. Everything else only needs the ID.

`ServerStorage.SceneViewer` is a Studio tool for watching clips and setting up scenes and sounds.

## 8. What works and what doesn't

| Works in Studio playtests | Partly there | Not built |
|---|---|---|
| Menu and character creator | Free-flow fight: test arena only | The story, dialogue and choices |
| Street fighting, knockouts, looting | Factions and powers: shells with placeholders | Police |
| Flying and wall smashing | Hero profile: works, but few ways to go up | Day and night: the clock runs, lights don't react |
| Diner, shop, gym, street life | City: 63 lots, many are empty shells | Traffic (car models exist) |
| Training, job, snacks, sleep | Saving: written but off | Mutant enemies (designs are done) |

The owner has tested most of this in the published game on a controller (2026-12-22). Main problem found: citizens walk into light poles and doors, get stuck, and open doors from too far away.

## 9. Problems we already know about
**Should be fixed before anyone else plays**
- `LiveTesting` is on, so in the published game any player can press F2 and use the developer commands.
- The server size is 60, for a singleplayer game. Strangers could end up in one city, and the city's systems aren't designed around that.

**Structure**
- No single starter on the player's side; the start order is luck and waiting.
- `FlowFight` (2,550 lines), `FlowFightServer` (1,560), `Server/Combat` (1,291) and `CombatControls` (1,228) are too big.
- The two fights duplicate code and disagree about who decides a hit.
- Several scripts change the same things: five have their own colour effect, two set your walking speed, about ten server scripts set the citizens', and four set the camera's field of view.
- `ReplicatedStorage` has about 25 loose modules with UI, effects and rules mixed.
- Test tools sit among game scripts.

**Speed**
- Fixed on 2026-12-22: `ReplicatedStorage` held about 125,700 objects, nearly all of them keyframes. It is now about 3,200. The copy in `code/` was made just before this change.
- Fast flying dropped to 22 to 41 frames per second in one recorded session.

**Safety net**
- No automated tests. Every check is a manual playtest.
- Few systems recover by themselves if one module fails to start.

A six-step plan for the structure is in `notes/plan-framework-2026-12-22.md`. If you want your own opinion first, read it last.

## 10. Where to start reading
1. `code/ServerScriptService/Server/Main.server.luau`: how the server fits together
2. `code/ReplicatedStorage/Combat/Moves.luau` and `Tags.luau`: the shared fight rules
3. `code/ServerScriptService/Server/Combat.luau` and `code/StarterPlayer/StarterPlayerScripts/CombatControls.client.luau`: the street fight
4. `code/StarterPlayer/StarterPlayerScripts/FlowFight.client.luau`: the biggest file
5. `code/ServerScriptService/Server/Population.luau`, `Civilians.luau` and `Living.luau`: the citizens
6. `code/StarterPlayer/StarterPlayerScripts/OverheadCamera.client.luau`: the camera

`code/place-tree.txt` lists what else is in the place. Files ending in `.client.luau` run for the player, `.server.luau` on the server, and plain `.luau` are modules. `code/ServerStorage/` holds only building tools, so skip it unless you're looking at animations or the map.
