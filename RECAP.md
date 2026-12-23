# SuperSim recap (2026-12-21)

Start here. It is for you and for the next Claude chat. Details are in `notes\` (the big one is `notes\SuperSim-GDD.md`) and in `Origin game design document.pdf`.

## The game
A singleplayer Roblox superhero story game, made from SuperSim (a life sim inspired by MDickie's games) merged with Origin (the story). Open world, living city, breakable buildings, weighty fights. Borrow mechanics only, never names, characters, art or move names from other games.

## The story
**Calder Row** is the neighborhood (the core of Old Town). Halvard Labs is buying it block by block, and what its drilling broke open is leaking. It changed you and is making neighbors sick. Halvard needs the Row emptied, and needs you as proof or as property.

**Origin night:** you take a late shortcut past a Halvard site, hear someone trapped and climb down. The floor gives way, light floods the chamber, a beam falls on you. You wake at home. Three days later a doorknob crumples in your hand.

**Player:** you pick the name and look (default name Wren Callahan). Your history with Marcus is fixed. Heroes save people (less money). Villains make more money and ruin their hero profile.

| Episode | Premise | Big choice |
|---|---|---|
| 1. Three Days | Dez pressures Rosa to sell | Protect the store, or follow Dez's crew to the Halvard site |
| 2. For Sale | Halvard offers you a job | Take it for inside access, or refuse for neighbors' trust |
| 3. Runoff | The sickness spreads (flight unlocks) | Go public, or get treatment quietly |
| 4. Notice to Vacate | Halvard moves to clear the block | Force, organize people, or cut a deal |
| 5. Calder Row | Go under the site to stop the leak | Expose Halvard, or seize, destroy or hand over the source |

**Episode 1 (10-15 min):** the store (Dez sweeps a shelf down: talk, grab his arm, film or slip out), one free afternoon (walk the Row, Marcus, June, a sick resident), night (Dez's crew returns, big choice). Release Episode 1 alone first. Draft script: `notes\episode1-script.md` (mostly gameplay, one short cutscene). Decided 2026-12-22: first-time players start straight in Episode 1, and story choices use the hold-L2 menu. The voice on the origin night is Dez, pinned under a frame; his brother, only starting to turn, carries you home and returns as the Husk in Ep 3 (decided 2026-12-22).

**Endings** (what you did vs what people think you did): The Row's Own, The Wanted One, The Golden Lie, The New Landlord.

**Cast:** Rosa Quintero (store owner, reading Halvard's offer), Marcus Reyes (oldest friend, sells gossip to Halvard), June Park (nurse who found you), Dez Harker (Halvard's man, can become an ally), Theo Banks (gym owner, eyesight failing), Ada Okafor (tenant organizer), Sam Whitlock (police), Kit Moreno (street artist, has footage of you), Dr. Celeste Varn (antagonist). Models are in `ServerStorage.StoryCast` (not placed in the game; place not saved yet): Rosa, Theo, Dez, DezBrother, Marcus, June, Kit, Whitlock, NeighborLate, NeighborSick, plus drill crew, Hero and Villain (Ada and Varn not built). The 2026-12-22 eight are Claude's looks, not yet approved. `episode1-cast.jpg` shows only the older ones.

**Your calls on the design:** people die only at major story moments; no romance yet; voice blips, no full voice acting; a mask after Episode 1; show titles and reactions, not numbers; limited free days.

**Mutants (decided 2026-12-21):** mutants are the new villains and replace most villains with powers. Same R6 skeleton, different 3D model; the bigger monsters are mutants. Human enemies such as thugs stay. The mutant designs are **done** (2026-12-22; Howler v2 is the current Howler). Not decided: whether the leak is the only source of powers. Blender models were suggested; Blender is not installed.

**Your powers (decided 2026-12-22):** Ep 1 strength and toughness, fighting with the old combat. The Strength stat allows more destruction, such as slamming heads through walls. Ep 2 heightened senses, which unlock free-flow fighting (the new fight). Quake is in (episode not confirmed; Ep 4 proposed). The "Charge" power was rejected. Ep 5 is Surge: the first use is a story moment; after that it is a huge boost for a short time in which you lose control. You keep every power once you have it, including after the story.

Flight is confirmed (Ep 3).

**Mutant lineup (liked 2026-12-22):** Husk (plating; Ep 3), Skitter (thin, long arms; Ep 3), Brute (one stone arm; Ep 4), Howler (scream; Ep 4), and one oversized boss with its own animations (Ep 5). Ep 1 shows only signs; Ep 2 enemies stay human. Small mutants are neighbors and are never killed. Skitters hunch to move and are really tall when they stand. Dez's brother is a Husk with his own design: Dez's hair and work jacket, plating through one side. Mockups: (private board) (Dez himself has no model yet).

**Still open:** when the source is revealed. The PDF says R15; the game is built in R6.

## Rules for building
- Small tested steps, one feature at a time, always keep a working version.
- Back up touched scripts to `ServerStorage.ScriptBackup_<date>_<step>`.
- Small things first, then big. All of an episode's assets before the episode.
- Fights: full-body weight. The "feet frozen during attacks" rule is dropped (2026-12-22, your call): you can move while attacking, with the legs matching so the feet don't slide. Show a mockup before building UI. Ask before uploading, publishing or adding sounds (licensed Pro Sound Effects only).
- Map: variety in every district, no clipping, markers drive NPCs; have a second agent check each fit-out.

## Where things stand
**Tested by you in the published game, on a controller (2026-12-22):** flying, wall smashing, street fighting, knockouts, looting, menu, character creator, diner, shop, gym, street life, training, job, snacks, sleep, free flow and clouds all work. This beats every older "not tried on a real pad" or "not checked in a published game" note about them below. You only play on a controller. (Things changed after your test still need a look.)
**Problems you found:**
- **Citizens' walking (open, next NPC job):** they walk into light poles and doors, get stuck a lot, and open doors from too far away. The movement system may be redone.
- **Creator (fixed 2026-12-22, playtested in Studio):** after picking one shirt or hat you couldn't pick another until you changed tabs. The button list was a weak table, so Lua forgot buttons that were still on screen. Backup `ServerStorage.ScriptBackup_2026_12_22_creatorpick`. Needs publishing.

**Next (your order, 2026-12-22):** clouds, wall smashing, combat, map and so on first; then Episode 1.
Status reports from earlier chats, not all re-checked.

- **Built:** saving (switched off for now), character creator, controller map, NPC walking/fleeing/chat/gossip, combat (old system), knockdowns, loot, destructible city rough draft (63 lots, mostly empty shells), Old Town diner, shop, gym and flat, pawn shop fit-out, citizen jobs (diner, shop, gym, street), main menu, flight (fly, boost, wall smashing).
- **New fight (test only, press J):** you chose it. Counters lock you in place, dodge added.
- **Controls:** Square punch, Triangle interact/counter, Circle grab, Cross twice = fly, or hold Cross (Space) while running to leap into flight at full speed (2026-12-22, `FlightControls`, backup `ServerStorage.ScriptBackup_2026_12_22_runningtakeoff`, not tried on a real pad; there is no plain jump), R2 run/boost, L2 focus, L1 down, D-pad right pockets.
- **Scene Viewer (Studio tool, 2026-12-21):** Plugins tab > SuperSim > Scene Viewer. Watch any clip with its partner, or set up NPC scenes (fights, diner, store, gym, street) without running the game. The tool is `ServerStorage.SceneViewer` (Data = pairs, props and furniture per clip; Scenes = ready-made ones; Sim; Stage); saved scenes go in `ServerStorage.ViewerScenes`. The plugin is only a loader (`tools\SuperSimSceneViewer.rbxmx`, copied to Roblox's local Plugins folder). New clips show up by themselves; add new pairs to `Data`.
- **Your own sounds in the Scene Viewer (2026-12-22):** the Sounds tab puts sounds on the clip or scene you're looking at: paste an ID, pick one of the game's or the earlier picks, or search Roblox (Pro Sound Effects only, unless switched off). Each has a time (drag the orange ticks on the play bar), volume, pitch, random pitch and volume, skip, stop after, fade, on/off, copy. "Game's sounds" can be switched off per clip. Clip sounds are kept in `ServerStorage.ViewerSounds`, scene sounds in the scene. Only the viewer plays them: once you like one, it still has to go into `ReplicatedStorage.Sounds`. Modules `Cues`, `SoundDesk`.
- **273 animations, all uploaded and linked (2026-12-22).** 93 were uploaded that day (78 new, 15 redone); all 273 uploads were compared with the clips in Studio and match, and all load in a playtest. The links are only kept once the place is saved. The IDs that the 15 redone clips had before are in `ServerStorage.AnimUploadLog_2026_12_22`. Rebuilding a clip with `StreetMoves` clears its `AssetId`, so it needs uploading again. Upload method: with the Studio setting "Allow Local Plugins To Create Assets" on, `AssetService:CreateAssetAsync` from `execute_luau`, then set `AssetId` and clear `UploadIsOld` on the clip in `ServerStorage.Animations`, then run `ClipStore.sync()`. Slower way: export the clip with `export_rbxm` to `upload\`, `upload_asset` (type Animation), then set the clip's `AssetId` attribute to `rbxassetid://<id>`.

**2026-12-21, later:** R2 punching fixed in Studio (the likely cause is R2 also sending a mouse click; `Controls.isTriggerClick`; not tested on a real pad). `StarterPlayerScripts.Preload` downloads animations in the background (playtest: 196 loaded, 0 failed, about 15 s). Backup `ServerStorage.ScriptBackup_2026_12_22_r2_preload`. Needs publishing.

## To do
### Before publishing
1. Save: File > Save to Roblox.
2. Animations: **330 clips have upload IDs, 6 new ones (the double counter) don't**. The 57 newer clips from FlowMoves3, FlowMoves4 and CrowdMoves were uploaded on 2026-12-22. IDs are recorded in `ServerStorage.AnimUploadLog_2026_12_22_New`. Save the place to keep the links.
3. Flight, the new fight (J / D-pad up) and wall smashing are **no longer Studio-only** (2026-12-21, user's request; originals in `ServerStorage.ScriptBackup_2026_12_22_golive`). Not yet checked in a published game.

**2026-12-21, injured + Wary:** `InjuredIdle` and `InjuredWalk` redone (`ServerStorage.InjuredMoves`; old clips in `ServerStorage.AnimBackup_2026_12_21_injured`). Bystanders no longer replay Wary / Startled on every punch or falling wall: one reaction per event (`Civilians.Incidents` `_stillGoing`, `_gasp`; originals in `ServerStorage.ScriptBackup_2026_12_21_wary`). Playtest with 16 reported hits: 16 replays per person before, 1 after.

**2026-12-21, hurt + sick clips (made, not used by the game yet):** `HurtArmIdle`, `HurtArmWalk`, `DizzyIdle`, `DizzyWalk`, `HurtSitWall` (wall face 0.7 behind the root), `HurtCrawl` (made for 1.2 studs/s), `HelpUp` + `HelpedUp` (3 studs apart, face to face, ends in the InjuredIdle stance), `SickIdle`, `LSickChair`. Built by `ServerStorage.HurtMoves`; walks are made for 8 studs/s. Next: let `Server.Bodies` pick between the injuries, a help-up action for the player, and the sick residents for Episodes 1 and 3.

**2026-12-21, cars (models only, not in the city yet):** Sedan, Taxi, Police, Hatchback, Pickup, Van in `ServerStorage.Cars`, built by `ServerStorage.CarKit` (picture: `cars-2026-12-21.jpg`). Doors, glass, hood, wheels etc. each hang on one weld called `Hold` and have a `Tough` attribute; destroy `Hold` and the piece falls off. Seat and hero-grip attachments are on `Chassis`. Thrown at 120 studs/s in a playtest: nothing out of place.

**2026-12-22, effects (impacts, flight, fights; built and playtested in Studio):** `ReplicatedStorage.Effects`, low-poly and only on the player's screen, no uploads. Hits (flash, dust, ring, low-poly blood that splats), bodies and slams on the floor, take-off, three landing sizes by fall speed (size 3 needs a boosted dive), boost ring, trails and air streaks, wall and glass debris in the wall's own colour, cracks when a wall holds. Hooked into `FlightControls`, `FlowFight`, `OverheadCamera` (shake), `Combat.MovePlayer` and the new `FightEffects` (normal fights). Menu setting "Blood" (`NoBlood`). Limit of 700 pieces. Backup `ServerStorage.ScriptBackup_2026_12_21_effects`. No sounds. Check Roblox's age rating rules for blood before publishing.

### Code structure
**Reorganizing the code (planned 2026-12-22, not built, waiting for your yes):** `notes\plan-framework-2026-12-22.md`. One starter per side, folders, one owner for camera, speed, screen effects and buttons, the two fights split into shared parts, and fights decided on the player's side because it is singleplayer. Server size is still 60: set it to 1 on the Creator Hub.
**Before anyone else plays:** set `LiveTesting` to false on ReplicatedStorage; while it's on, every player in the published game can use the F2 commands. 
**Animations no longer weigh down the download (2026-12-22, built and playtested in Studio):** the full clips moved to `ServerStorage.Animations`; `ReplicatedStorage.Animations` now holds light copies with only the ID and settings (about 125,700 objects down to 3,200 in ReplicatedStorage). Nothing was deleted. After making, changing or uploading a clip: `require(ServerStorage.ClipStore).sync()` (opening the Scene Viewer does it too), and set `AssetId` on the clip in `ServerStorage.Animations`. Backups: `ServerStorage.ScriptBackup_2026_12_22_lightclips`, and every clip on disk in `backup\animations-2026-12-22.rbxm`. Not tried in a published game. `code\` was copied before this change.

### Main menu
**2026-12-22:** the main menu shows when you join. "Continue" is now **Play**: with a character it starts the game in your flat, without one it opens the creator first. It was hidden by a leftover test switch (`SkipMainMenu` on ReplicatedStorage; set it to true to skip the menu in playtests, **clear it before saving**). The rooftop shot comes from the attribute `WideShot` on `Workspace.CreatorSet` (update it if `CameraWide` moves). New Story still doesn't restart a save, and settings aren't saved (your call to leave both). Backup `ServerStorage.ScriptBackup_2026_12_22_menu`.

### Sounds
**2026-12-22:** fight sounds vary more in pitch (12-16% either way, was 8%) and loudness, and never play the same recording twice in a row (`Combat.MovePlayer`). Roblox's footsteps are silent while you fly (`FlightControls`). Backup `ServerStorage.ScriptBackup_2026_12_22_sound1`.
**Your picks are in (2026-12-22, playtested in Studio):** every recording and its volume is in `ReplicatedStorage.Sounds`; change sounds there. Hits sound by strike (kick, gut, heavy; bone crack on finishers), grunts by gender with each person's own pitch, blocks, grabs, falls, walls, gasps, flying (wind fades in with speed), breaking by material (heard from the hole, not the character), doors, shop bell, till and footsteps (`StarterPlayerScripts.WorldSounds`, replaces Roblox's). Scream dropped (your call); stomp stays silent; `MetalCrash` also plays for metal walls until cars are in. Backup `ServerStorage.ScriptBackup_2026_12_22_sound2`. **Scene Viewer** plays them in time with the clips (module `Noise`), with a Sound on/off button and a Sounds tab. **New brick smash (2026-12-22):** Rock Impact 7 or 1 with falling stones underneath (`BrickFall`); the old two were long rumbles with no hit at the start. Backup `ServerStorage.ScriptBackup_2026_12_22_sound3`. Next: your notes after listening, then clips can be adjusted to match. All candidates: `notes\sound-picks-2026-12-22.md` (`ServerStorage.SoundPicks`; F2, then `sound <group>`). Ambience is on hold (your call). To search the library: `AssetService:SearchAudio` with `Artist = "Pro Sound Effects"`.

### Try by hand
R2 running, Cross double-tap, Triangle compliments, rumble, the dodge, the newer job animations (sweep, pour, towel, newspaper, phone).

### Combat (agreed order)
**Street combat (before powers), step 1 built and playtested in Studio (2026-12-22):** plan in `notes\plan-street-combat-2026-12-22.md`. You keep walking while you punch or block; each strike has its own slowdown, stagger and shove (`Combat.Moves`: `pace`, `after`, `hurt`, `push`...; read with `Moves.weight`), applied with the new fight's `Combat.Tags`. Jab-cross-hook with or without lock-on, presses remembered 0.6 s, smooth turning, a step in to reach people. Fists-up citizens block 60% of hits, and none while staggered or swinging (before: every hit from the front). Kicks and finishers still plant the feet. Clips: `ServerStorage.StreetMoves` makes 3 punches, 3 reactions and 25 `<name>Move` versions (no legs, for walking). Backup `ServerStorage.ScriptBackup_2026_12_22_street1`. Not tried: a real pad, and the new fight (J) since this change.

**Step 2, bodies react (2026-12-22, built and playtested in Studio):** three sizes (flinch, stumble, reel) picked by `Combat.Reactions` from the strike's `power` (plus how groggy or hurt they are) and the direction they're knocked. `StarterPlayerScripts.BodyHits` bends the head, shoulders and hips on top of the clip (told by the `Combat.Impact` event). Walls stop a stumble with a thud (`HitWall`), low things and drops trip people, a kerb 35% of the time (these trips are citizens only). Knockouts and knockdowns keep the hit's speed (`fall` in `Combat.Moves`). Knockdowns are rarer on healthy people: about 11% for a hook, 14% for a front kick (was 25% and 31%). 9 new clips plus their `Move` versions. Backup `ServerStorage.ScriptBackup_2026_12_22_street2`. 
**Step 3, weight (2026-12-22, built and playtested in Studio):** 13 strikes redone in `ServerStorage.StreetMoves` (body shot, both hooks, overhand, uppercut, elbow, front kick, knee, low kick, push kick, sweep, haymaker, headbutt): load, hips, hit, follow-through. Street jab, cross and hook retimed slower. Hits now land at 0.16 s (jab) to 0.42 s (overhand), 0.56 s (haymaker). A miss carries you on and leaves you off balance (`miss` in `Combat.Moves`; citizens too). Elbow, knee and headbutt step in close (`apart`). Block or dodge cuts off the end of a landed punch. Three fast presses throw three punches. Old clips in `ServerStorage.AnimBackup_2026_12_22_street3`, scripts in `ServerStorage.ScriptBackup_2026_12_22_street3`. Next: step 4 (tiredness and the realistic look).

**Three NPC states + stomp (2026-12-22, built and playtested in Studio):** citizens are only ever `Alive`, `Knocked` or `Dead` (`citizen.status`, model attribute `LifeState`). Knocked = on the floor or getting up: 2.5-4 s if they have health left, 12 s if not (then they get up injured). Injured and dazed are conditions, not states. Any attack button stomps someone on the floor in front of you, unless someone there has their fists up or stands closer than the body. Stomp: 22 damage, camera shake and the body jolts, no sound, dust, blood, freeze or rumble; about 50 damage on someone with no health left kills. Also fixed: an error in `Server.Brains` that fights between two NPCs could trigger. Backup `ServerStorage.ScriptBackup_2026_12_22_states`. Not tried on a real pad.

**NPC fights end in a knockout (2026-12-22, playtested in Studio):** two citizens fighting used to stop as soon as one fell over, so nobody was ever knocked out. Now the other one waits for them to get up and carries on until someone is out cold (12 s) (`Server.Brains._fightNpc`). Your own hits on roaming people already knocked them out (4 of 4 in a test). Backup `ServerStorage.ScriptBackup_2026_12_22_brawlko`.

**Dev command bar (2026-12-22, Studio only):** press **F2** in a playtest and type `help` (our own, not Cmdr). Tab or right arrow finishes a word, Up/Down for earlier commands. `spawn`, `fight`, `brawl`, `clear`, `knock`, `kill`, `revive`, `state`, `health`, `hit <move>`, `anim <clip>`, `passive`, `crowd`, `god`, `heal`, `stat`, `money`, `time`, `tp`. Add commands in `Server.DevCommands`; the bar is `StarterPlayerScripts.DevBar`. The ` key can't be used: it opens Roblox's backpack.

**Free flow, step 1 (2026-12-22, built in the J test fight, tried on your pad):** plan in `notes\plan-freeflow-npcs-2026-12-22.md` (reference: how Arkham Knight's fights work, mechanics only). 12 strikes in quick / solid / big order, never the same twice in a row (the 9 punches from `ServerStorage.FlowMoves2` are in). Press once as a hit lands for a faster, harder strike; mashing doesn't give it. 8 in a row buys a one-hit knockout (R1 / R). Circle / C is a guard-breaking kick for now. Enemy types: Regular, Blocker (punches bounce off), Heavy (big, red warning, can only be dodged or kicked). Two or three swing at the same moment: counter once per attacker, anyone unanswered still hits you. Four waves, getting harder; enemies taunt. All numbers are in `ReplicatedStorage.FlowFight.Config`. Backup `ServerStorage.ScriptBackup_2026_12_22_freeflow1`. Still separate test enemies, not the city's people (step 2).

**Free flow, knockouts and new clips (2026-12-22, built in the J test fight, playtested in Studio):** 47 clips from `ServerStorage.FlowMoves3`, now uploaded and linked. All are paired in the Scene Viewer (groups Knockouts, Heavy, Grabs + floor).
- **Knockouts are in the fight:** 6 of them (`KnockA`-`KnockF`), picked at random, never the same twice in a row; slow motion before the last hit; nobody can interrupt; everyone else backs off about 12 studs and stays out of the camera's way (`C.KNOCKOUTS`). A Heavy only gets one at 120 health or less.
- **Heavy:** own stance, swipe, double-fist slam, two-hit combo, charge from far away, roar, and his own hurt and falling clips (`C.HEAVY`, `C.HEAVY_RUSH`). `HeavyToss` (picks you up and throws you) is in too.
- **Grab clips:** `GrabGut`, `GrabKnee`, `GrabHook`, `GrabButt`, `GrabElbow`, `GrabHip`, `GrabThrow`, `GrabHurl`, `GrabSuplex` (from behind), `GrabDrag`, `GrabBroken`, `FlowBarge` (a friend rushing in). Their half is `<name>Taken`.
- Blockers' legs move while they guard. New "!" (pops in, spikes, a ring closes on it as the swing lands; red for Heavy). Much less blood everywhere (only the hardest hits, a few drops). Backup `ServerStorage.ScriptBackup_2026_12_22_freeflow2`.

**Grabs, heavier Heavies, counter, menu lock (2026-12-22, built and playtested in Studio):**
- **Grab (Circle / G):** Square + stick hits them (none = gut, forward = knee, sides = hook; the 4th hit, or stick back, puts them down; R1 finishes), Circle throws (tap = sling, held = overhead). From behind it is a suplex. Throws use the ragdoll, go further with Strength, hurt whoever they hit, and hurt more into a wall. Friends rush in to free them. A Heavy shrugs off two grabs; the third holds. Numbers: `GRAB`, `GRABS`, `THROWS`, `BARGE` in `FlowFight.Config`. Dragging someone and throwing them is still a separate move for later.
- **The guard-breaking kick is now L1 / C**, once every 3 s. The old combat's kick rests 1.3 s (stomping someone on the floor isn't limited).
- **The test fight does real damage:** about 8 from regular enemies, 14 to 30 from a Heavy, who now knocks you off your feet 9 to 16 studs. Out of health = you stay down and the test ends (nobody dies). Nothing heals during the fight, not even between waves.
- **Combo counter (redone 2026-12-22, built and playtested in Studio):** `ReplicatedStorage.ComboCounter`, the first piece of the Mask UI in the game. Big number, a line that runs out in 3.5 s (orange near the end), eight triangles up to the knockout, gold when ready, hero-level colour on a well-timed hit. Backup `ServerStorage.ScriptBackup_2026_12_22_combo`. Not tried on a real pad.
- **Main menu:** every game control is off and the mouse is free (`InMenu` on the player, `Controls.inMenu`). Play turns them on and locks the camera.
- **Character creator:** own pad navigation (D-pad or left stick moves a red frame, Cross picks, Circle back, L1/R1 pages) and a smaller layout, most of all the gender page.
- **Walls and bowling (2026-12-22, playtested in Studio):** a Heavy knocking you into a wall cracks it and does 7 to 18 extra damage (more, the more of the flight the wall cuts off; `C.WALL`). People you throw into a wall crack it too. Someone thrown into others makes them go limp as well, and they can take more with them; a thrown Heavy hits a wider area and harder. A Heavy on his feet only falls to another Heavy (or if it finishes him) (`C.BOWL`). Fixed: the second hit of the Heavy's two-hit combo never landed. Only in the test fight: the old combat has no throws. Cracks fade; walls don't break. Backup `ServerStorage.ScriptBackup_2026_12_22_walls`. Not tried: throwing someone into a wall, a real pad.
- `Server.Ragdoll` is now its own module, shared by both fights. To test: attributes `TestWave` and `TestHeavy` (1-5) on `ReplicatedStorage.FlowFight`. Backup `ServerStorage.ScriptBackup_2026_12_22_freeflow3`.
- **In combat, concussion, breaking walls (2026-12-22, built and playtested in Studio):**
  - Attackers swinging together each do their own damage (three = 24, was 8). Dodge rests 1.1 s (`C.DODGE.cooldown`).
  - **In combat:** `Server.InCombat` sets the player attribute `InCombat` until 8 s after the last hit given or taken, and for the whole test fight. No slow healing (`StarterCharacterScripts.Health` replaces Roblox's), no snacks, no sleeping. After a knockout you get up with at least 35; losing a floor grapple used to give 60.
  - **Concussion** (`ReplicatedStorage.Concussion`, `hit(0 to 1)`): blur, washed-out colour, dark edges, sway, muffled sound. When you hit a wall in the test fight, in city fights and in flight. All sounds from `Sounds` now go through the sound group `World`.
  - **Breaking walls:** a thrown person, a charging Heavy or you can go through walls tagged `Destroyable`. How hard each material is: `ReplicatedStorage.Walls`; the hole: `Server.Smash` (flight uses it too). Old Town's walls only crack, so the test yard has a glass, a wood and a brick wall, new every wave.
  - **Dodged charge:** the Heavy runs on into the wall, loses 30 health and is dazed 3.6 s (`C.CRASH`). **You as the bowling ball:** `C.FLUNG`. Everyone you bowl over adds 1 to the combo counter.
  - **Helping up:** a regular pulls a knocked-out friend up (40 health, once each) unless you hit the helper or used a finisher (`C.HELP`).
  - Backup `ServerStorage.ScriptBackup_2026_12_22_immersion`. Not tried: a real pad, snacks and sleep while in combat, the 35 after a floor grapple.
- **Wall finishers and six small updates (2026-12-22, built and playtested in Studio):** 8 clips from `ServerStorage.FlowMoves4`, now uploaded and linked.
  - **Wall finishers:** a knockout (R1) with a wall within 6.5 studs of them uses the wall: face into it twice, kicked into it and beaten, or (weak walls only) kicked through it. Numbers: `WALL_KNOCKOUTS` in `FlowFight.Config`. Cracks disappear as soon as their wall breaks.
  - **Close dodge, locked:** dodging in the last 0.24 s slows time and your next hit does 1.75 times the damage (`C.CLOSE`). Unlockable moves are in `Server.Unlocks` (saved with the player). Nothing in the story gives it yet. To test: F2, `unlock closedodge` (`off` locks it).
  - **Low health** (under 30%, also in the city): dull colours, pulsing edges, heartbeat, you hold your ribs standing still. **Catching your breath** after a fight of 4 s or more. Both in `StarterPlayerScripts.FightBody`. The heartbeat is a real one from the Toolbox ("Heart Beat" by puszak, 9116795681; your call, the only sound not by Pro Sound Effects).
  - **Last enemy** goes down in slow motion (`C.LAST`; not when a throw finishes them). **Friendly fire** when you dodge out from between them (`C.FRIENDLY`). **Worn-out Heavy** at 35% health: limps, swings 35% slower, no charging (`C.WORN`). Waves now start 4.8 s after the last one.
  - **Slow motion only sometimes, and better (2026-12-22, your request):** `ReplicatedStorage.SlowMo`. Knockouts: about one in three, never two in a row; it winds down into the hit, crawls at 13% speed, then eases back, with warmer colours, muffled sound and slowed debris. Last enemy of a wave: about two in three (`chance` under `LAST` and `KNOCKOUT_SLOW` in `FlowFight.Config`). City knockouts: `KO_CHANCE` in `CombatControls`. The rest hit at full speed with a short freeze. Backup `ServerStorage.ScriptBackup_2026_12_22_slowmo`.
  - Backup `ServerStorage.ScriptBackup_2026_12_22_wallfinish`. Not tried: a real pad, a wall finisher on a Heavy or against Old Town's own walls.
Next: step 2 (real citizens in free flow), where the story unlocks the close dodge, NPC weapons (you want to plan them soon), first 12 combo moves, marks on bodies, body counters and strength levels. The old combat is **no longer to be swapped out** (2026-12-22): it is the Ep 1 fighting, and the new fight unlocks in Ep 2 (today it opens with J, not locked). Punch-sound pick list.

**Double counter (2026-12-22, built in the J test fight, playtested in Studio; your look is next):** two people swing, you counter both: the first is swung round into his friend's punch, then your right drops the friend. Anyone else who swings is slapped aside and stumbles past, so nobody stands waiting any more (0.13 s at most, was over 1 s). Watch it in the Scene Viewer: "Fight: double counter". **6 new clips, not uploaded yet, so a published game can't show them.** Plan and next moves (doubles B and C, triples): `notes\plan-fight-animations-2026-12-22.md`. Which other fight clips to redo is still open. Not tried: a real pad.

**Small fixes from your video (2026-12-22, playtested in Studio):** review in `notes\gameplay-review-2026-12-22.md`. Backup for these and the double counter: `ServerStorage.ScriptBackup_2026_12_22_video`.
- **Saving is off for now (your call):** everyone starts from nothing on every visit, so the creator opens each time. Turn it back on with `SAVING` at the top of `Server.Saves`; saves from before won't come back.
- Roblox's player list, health bar and tool bar are hidden (`StarterPlayerScripts.NoRobloxBars`). The Demolisher is now F2, `tool`.
- The "has died" text is gone. **Killing NPCs in the open world is allowed (your call).** Knocked out by you = the screen flashes yellow. Killed by you = the colour and sound drain, dark edges close in, and the body stays still (built 2026-12-22, `StarterPlayerScripts.Outcome`). No breathing clips (your call). Later, not now: a hold to kill (grab, neck snap), and people dying when you fly into occupied buildings.
- Flying hints show for 7 s on your first three flights, above the rumour bar. The frame rate is bottom left. The test fight's help line fades after 9 s.
- With your back to a wall the camera looks over you and you fade out. A well-timed hit is always light blue on the combo counter (it was red for Menace). New enemies fade in with their clothes on.
- **Still open:** fast flying drops to 22 to 41 frames per second, the "!" marks can overlap when a group attacks, and the map ends in a grey slab.

**Harder old combat (planned, not built):** `notes\plan-old-combat-2026-12-22.md` (your calls: old combat harder, smarter NPCs, counters with no popups).

### Cutscenes
Plan waiting for your yes: `notes\plan-cutscenes-2026-12-22.md`. **Your calls:** never cheap; fluid camera, fluid reactive animation, an own art style that suits low poly; not like NBO's (slow, stale camera). Proposed: "hard light, big shapes", three sizes (moment, scene, talk), and "The light" from Episode 1 as the test scene, starting with a grey version. You may send example clips.

### Demolisher, cars, effects
Plan waiting for your yes: `notes\plan-demolisher-2026-12-21.md` (one hit system with material strengths, voxels only around the hit, rubble and cracks, hero landing, wall combos, car throwing, traffic, blood, livelier NPCs). First step: hit system on one test building. Decided 2026-12-22: damage repairs once you are too far away, whole buildings never collapse, blood is low poly.

### Flight
Grab, carry and throw (a hard throw can kill). Effects are in.

**Bigger flying effects (2026-12-22, built and playtested in Studio):** backup `ServerStorage.ScriptBackup_2026_12_22_flightfx`. Numbers are at the top of each script.
- **Air** (`ReplicatedStorage.FlightEffects`): a shaking cone builds from 58 studs/s, bursts into big rings at 100, then a white trail stays in the sky for 8 s.
- **Street** (same script): under 16 studs up, paper, leaves and dust are dragged along; windows within 24 studs flash and rattle. People right under you duck (`DuckHat`), those further off brace and hold their hats (`WindBrace`) (`Civilians.Incidents._flyBy`). Both clips are from `ServerStorage.CrowdMoves` and are now uploaded and linked.
- **Clouds** (`ReplicatedStorage.Clouds`, shape `ReplicatedStorage.Lump`): 26 low-poly clouds at 235 to 420 studs. Flying through one leaves a hole along your path; it closes after 22 s once you're 110 studs clear.
- **Collected VFX:** `ServerStorage.VfxLibrary`, about 340 particles and beams in 13 folders, no scripts. Sources: `notes\vfx-library-2026-12-22.md`.
- The leak glow idea was turned down. Not tried: a real pad, a published game (check that the textures load there). No rattle sound (ask first).

### Story and map
- **Finish the whole map with a swarm of agents (your request, 2026-12-22):** build only, no scripts. Plan: `notes\plan-map-swarm-2026-12-22.md`. Wave 0 (samples) approved 2026-12-22. **Wave 1 (Episode 1's places) built 2026-12-22, waiting for you to look at it.** Pictures: `map-samples\` and `map-samples\episode1\`.
  - **Wave 1, all in `City.Lot_4_4`:** `HalvardSite` (fenced site behind the store, and the dig under it: landing, Dez's frame, ladder, brother's tunnel, chamber with the source; sealed door for Ep 5), `Calder Row Flats` (real flats above the store: sick neighbor, June, roommates, one sold; stairs at the back), `RowStreet` (alley, Kit's mural and fire escape, yard, street). 27 story markers (`Anchor` names in `notes\brief-map-wave1-2026-12-22.md`). Second agents checked both; their findings were fixed but not rechecked by them. Playtest: ladder can be climbed, no NPC ended up in the site.
  - **For the scripts:** the site is locked in by its fence, so the story must open `Surface.Gate` (slides south, `SlideDirection`). The collapse hole is covered by `CollapseCover`; the chamber floor is `CrackedFloor`.
  - **J test fight moved (2026-12-22, playtested in Studio):** its old spot is now inside the Halvard fence, so it starts in the open yard to the west (`FlowFight.Config` `ARENA`, -150, 0.7, -100). Keep that yard clear. Backup `ServerStorage.ScriptBackup_2026_12_22_arena`.
  - **Do before the big waves: stairs for NPCs.** The rough city's stairs stop NPC paths (tested on one house: 0 of 8). `MapKit.fixStairs` helps (8 of 8 to the first floor, only for paths with `AgentRadius` 1; the city uses 1.5), but the second flight is unreliable. June's and the sick neighbor's flats can be reached. Players are fine.
  - Frame rate not measured: Studio slows itself in the background. The whole map is 38,401 parts (was about 34,000).
  - Backups: `ServerStorage.MapBackup_2026_12_22_wave1`, and on disk `map-samples\backup-wave1-2026-12-22.rbxm`. Agents must set an undo point after each step (`ChangeHistoryService:SetWaypoint`): one Ctrl+Z wiped everything once (restored).
  - Kit: `ServerStorage.MapKit` (about 130 pieces, builds rooms and checks them); builder rules in `notes\map-kit-guide.md`.
  - Samples in `Lot_2_4`: Brass Button Barber (shop and flat), Copperfield Terrace No.1 (house), and the street corner. Checked by a second agent; its findings are fixed, but it hasn't rechecked them. Not walked through in a playtest.
  - The samples use about 160 parts per floor, outside included (the plan said 60-100). Decide on trimming before the big waves.
  - You like the samples except the trees. New ones made (approved 2026-12-22): `StreetTree` with `kind` maple, birch, locust, young, scraggly or pine. On the sample corner only; the city's older trees are unchanged.
  - Backup `ServerStorage.MapBackup_2026_12_22_swarm0` (tags are kept in the attribute `BackupTags`).
- The four blocked entrances are open (2026-12-22): WhitecliffVilla, MarigoldVilla, TheSaltyBarnacle, and Dray Lane Store (that was the blocked one, not Brickworth Lofts; its door is now on the alley).
- Then the rest of Old Town, then the other districts.
- Corner store step: you, Rosa and Dez with talk, hit, grab, slam, a strength meter and a profile log.

### Police and 911
Plan written, nothing built: `notes\plan-police-2026-12-22.md` (your calls: 911 call you can stop by talking, hitting or scaring; friends don't call; one department; cops shoot and chase on foot or by car). After it: **don't forget: more NPC reactions** (your request), then Halvard, then explosions (tested on cars and car health).

### NPC variety and fighting back
Plan written, nothing built: `notes\plan-npc-variety-2026-12-22.md` (your calls: much more variety, a lot more NPCs fighting back). First step: fighter types using the strikes that already exist.

### Day/night and lighting
Plan written, nothing built: `notes\plan-day-night-2026-12-22.md`. The clock already runs; lighting, streetlights and lit windows don't react to it yet.

### City life
Pawn shop NPCs, NPC homes, staff breaks, performance check, clock with day and night.

### Hero profile, flying through people, controller feel
**Hero profile built and playtested in Studio (2026-12-22); flying through people and controller feel are still only a plan:** `notes\plan-profile-flythrough-controller-2026-12-22.md`, `mockups\hero-profile.html`. Five proposed levels: Lifeline, Guardian, Wildcard, Menace, Too Far Gone; a mask changes when the level does. **Decided 2026-12-22:** Too Far Gone locks for good and closes the hero endings. You like the Shed and Turn animations most (one of them for everyday changes, Shed suggested); Too Far Gone and Lifeline have their own in the mockup. Built with Shed for everyday changes.
- **How it works:** `Server.Profile` keeps a hidden score (0 to 100, starts at 50, saved); `Profile.deed`, `choice` and `harm` change it. Screens: `StarterPlayerScripts.ProfileScreen` (pop-up; page: hold P / D-pad left), masks: `ReplicatedStorage.ProfileMask`. **Much slower since 2026-12-22 (your call):** a kill never drops your level until the third since the last change; Too Far Gone needs 6 kills in all plus three warned bad days under 15. About ten people beaten up for nothing = Menace. The mask changes next to the health bar if the HUD is showing, in the middle of the screen only if it isn't. To test: F2, `profile [0 to 100 | lock | warn | reset]`. Backup `ServerStorage.ScriptBackup_2026_12_22_profile`.
- **Missing:** the city has few ways to go up (only breaking up fights today); rescues, helping up and story choices still have to call `Profile.deed`. No sound, no effect on money or 911. Not tried: a real pad, saving between sessions.

### Story systems not built
Profile's effects on the story (the profile itself is built, see above), reputation, heat and police, origin sequence, powers, saving stats.

### Look and UI
**Every screen of the game in one page (2026-12-22):** `mockups\all-screens.html`, taken from the running game, to plan the UI revamp. World signs and posters aren't in it.

**HUD picked: Mask (2026-12-22).** Direction: simple and modern like GTA 6's UI, but for a superhero game with combos (inspiration only, own shapes). It replaces the tabloid style. The three HUDs you chose from: `mockups\hud-concepts.html`.

**UI cleanup (2026-12-22, built and playtested in Studio, needs saving and publishing):** the creator is rebuilt to match `mockups\ui-mask.html`: no boxes, big name, plain list, cut-corner tiles (12 per page), one row of buttons. Tiles pop in, the white edge glides between them, pages slide, and you turn a little when you pick something. L2/R2 turn the list you're on (hats or glasses). Controller shapes (✖ ○ □ △) are now drawn, not typed (`MaskUI.glyphs`), so the O is full size everywhere; Options is written out. To see controller buttons in a playtest without a pad: set `ForcePad` to true on ReplicatedStorage (Studio only; clear it afterwards). Backup `ServerStorage.ScriptBackup_2026_12_22_cleanui`. Not tried: a real pad, a published game. **Your direction:** low poly, so everything has to pop: fluid, dynamic, fun to look at.

**Mask UI is in the game (2026-12-22, built and playtested in Studio):** shared pieces in `ReplicatedStorage.MaskUI` (fonts, colours, key caps, bars, slants, `UI.news` for short lines at the top). Done: main menu, creator, HUD, prompts, talking hints and bubbles, pockets, gym, sleep, notices, flying hints, cooldowns, hero profile page. The HUD fades when nothing happens; H / D-pad down shows it. **Not built:** the powers and pockets wheel, and the story choice menu. Not seen in a test: the flying speed triangles and hints, the cooldown icons, pockets hiding during a fight (added last); a real pad. Screenshots from the Studio tool leave out signs that are always on top (prompts), so they look missing there. World signs and posters are unchanged. Mockup: `mockups\ui-mask.html`. Backup `ServerStorage.ScriptBackup_2026_12_22_maskui`.

Suits: the offer was to install Blender and model hood, helmet, pads and cape from your drawings.

**Live testing mode (2026-12-22):** ReplicatedStorage.LiveTesting attribute defaults true. GameModeSettings exposes testing(); creator AlwaysInStudio override also works in live testing, live testing uses PlayerSave_LiveTest, and TestingStats shows FPS. Set false in Studio and publish the place to change the default. Studio-only developer commands remain restricted. Story startup gating and additional performance tuning remain to be built.
LiveTesting now enables the F2 developer bar and existing commands in live servers. Commands are checked against the shared mode on invocation. Backup: ServerStorage.ScriptBackup_DevLive. Live test saves remain separate.

**Destruction, clouds and expressions:** planning only. See notes\plan-destruction-clouds-faces-2026-12-22.md for the wave fix, prop tagging audit, flight impacts, quality-first demolition and car showcase, dynamic clouds, and player mood faces.

**Cloud showcase (2026-12-22):** Added a large layered bank near (0, 285, 0) with thin underside wisps to ReplicatedStorage.Clouds. Backup in ServerStorage.ScriptBackup_CloudBank. Runtime confirmed cloud generation; visual flight review remains pending.

**New cloud system (planned, not built; next after the fights):** `notes\plan-clouds-2026-12-22.md`. **Effects first (your call): the clouds don't have to look good yet, how they react does.** Also a white vignette around the screen inside a cloud. Later: six cloud types, depth, drifting sky. The bank below is the starting point.

**Cloud bank showcase V2:** CloudBankShowcase replaces the earlier test bank and flat wisps. Layered billows, soft particle edges, speed-scaled displacement and recovery, vapor ribbons and boost rings. Runtime generation and simulated passes checked; fixed unsupported Beam transparency tweens afterward. Real flight visual review remains open.
