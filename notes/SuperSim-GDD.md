# SuperSim: Master Design Document
Version 1.0, 2026-12-16. **This is THE design document.** Every system, number, rule, script and plan for the game lives here.

**Engine:** Roblox, Luau `--!strict`, R6 characters. One Studio place.

**Status labels:**
- **[BUILT]**: in the place and playtested.
- **[BUILT-UNTESTED]**: in the place, not checked in play.
- **[SHELL]**: placeholder code that the real system will replace.
- **[PLANNED]**: decided, not built.
- **[IDEA]**: wanted, not decided.

All numbers in this document come from the live scripts on 2026-12-16. If code and doc disagree, fix one of them the same day.

---

## 0. How to use this document
- Every new feature gets a section here before it is built. Plan first, then animations, then systems.
- Every tuning number lives in a named constant at the top of its script (`local UPPER_CASE = ...`). The tables here mirror those constants.
- Working rules, followed every time:
  1. Small tested steps, one feature per change.
  2. Back up the scripts a step touches to `ServerStorage.ScriptBackup_<date>_<step>` before changing them.
  3. Playtest after every step, and write down what's left untested.
  4. Never save, publish or upload unless the user asks.
  5. Only one playtest at a time: take `playtest.lock` in the shared notes folder first, and delete it afterwards.
  6. Each parallel session owns its own scripts. Changes to someone else's scripts are written as notes.
- **Originality rule:** SuperSim is inspired by MDickie's sandbox games and by the open-world brawlers of Rockstar-style games. No names, characters, art, music, levels or UI from any existing game. A HUD draft was rejected for looking like another game's.

---

## 1. Vision

### 1.1 Pitch
You start as a nobody in a city of 300 people who remember you. You get beaten nearly to death, and you wake up with powers. Whether a hero or a villain put you there decides your side. Train two bodies (the civilian one and the super one), take jobs, make friends and enemies, fight, grab, slam and tackle, punch through buildings, and take over turf.

### 1.2 Pillars
1. **A living city:** citizens with names, jobs, moods, memories, gossip and routines. The quality goal is RDR2 / GTA 6-level NPC realism, as far as Roblox R6 allows.
2. **A breakable city:** every building is made of voxels and can be broken (`workspace.demolishion`). Flying into a wall makes a hole.
3. **Fights with weight:** you can move while attacking (the feet-planted rule was dropped 2026-12-22), full-body weight, and hits that change what happens next (stagger, daze, knockdown, ragdoll).
4. **Chaos you cause:** grabs turn into slams, a running grab is a tackle into a pin, bodies fly, and witnesses spread the story.
5. **Who you become:** your origin, your side, your loyalty, your reputation, your stats and your powers.
6. **Tons of moves**, sandbox style: the Moves list is meant to grow without limit.

### 1.3 Audience and platform
- Roblox players on PC (keyboard and mouse), console and controller (first-class, Phase 1), and touch (supported through CAS buttons).
- Sessions: drop-in open world. Data is saved per player.

---

## 2. World

### 2.1 City layout [BUILT]
- The grid is 8 × 8 cells of 250 studs (2000 × 2000 studs), centred on the origin. `Districts.at(pos)` gives `cell = floor(pos/250) + 5`.
- `Workspace.City` holds about 35,000 instances in 64 `CityLot`s.
- Counts of tagged parts: 30,016 `Destroyable`, 248 `Ground`, 3 `Interior`, 1 `Home`.

| District | Cells x | Cells z | Starting turf | Status |
|---|---|---|---|---|
| Campus | 1–3 | 1–2 | Neutral | planned |
| Park | 4–5 | 1–2 | Neutral | planned |
| The Heights | 6–8 | 1–2 | Neutral | planned |
| **Old Town** | 1–4 | 3–5 | Neutral | **BUILT first**: flats, diner, gym, shop |
| Downtown | 5–6 | 3–5 | Heroes | planned |
| Eastgate | 7–8 | 3–5 | Heroes | planned (clinic) |
| Factory Row | 1–4 | 6–8 | Villains | planned |
| The Docks | 5–8 | 6–8 | Villains | planned (Pier 9) |

- **Turf:** who holds a district is an attribute on the `Districts` module (the name without spaces), so every player sees changes live. How turf is won is still a NEXT note in Factions [SHELL].
- **Build order rule:** finish one district properly before starting the next.

### 2.2 Places and jobs (Server.Config.Places)

| id | Name | Jobs | Notes |
|---|---|---|---|
| diner | The Copper Kettle | Cook, Server, Dishwasher | Old Town, built |
| clinic | Eastgate Clinic | Doctor, Nurse, Receptionist | planned |
| gym | Ironworks Gym | Trainer, Boxer, Cleaner | Old Town, built |
| station | Ward 4 Station | Officer, Detective, Dispatcher | planned |
| paper | The Morning Lantern | Reporter, Editor, Photographer | planned (ties into the tabloid HUD) |
| shop | Corner Goods | Shopkeeper, Cashier | "late": hires people who were out of work, 8 per late place |
| docks | Pier 9 | Loader, Crane Operator, Guard | planned |

### 2.3 Destruction [BUILT]
- **Module:** the user's own `Workspace.demolishion` (with `subdivide_function`, `config`, `physic`, `mesh`). It's a voxel module and the user keeps improving it.
- **Building rules (DestructibleKit):**
  - Breakable pieces are plain Parts tagged `Destroyable`. They are anchored, touching, and never overlapping.
  - Foundations are tagged `Ground`.
  - No decals on breakable parts.
  - Buildings never touch each other.
  - Most buildings can be entered, because NPCs live and work in them.
- **Builders:** `ServerStorage.DestructibleKit` (302 lines) and `ServerStorage.TownKit` (146 lines, which also sets up prompts).
- **Backup:** `ServerStorage.MapBackup_2026_12_16`.
- **Dev tool:** `ServerScriptService.DevDemolishServer` with the `ReplicatedStorage.DevDemolish` remote, `VOXEL = 2`.
- **[PLANNED]** Flying into a building punches a hole. Super-strength throws break walls. Debris and dust go on top of the module. Civilians react to smashed walls (an Incidents source).

### 2.4 World tags (CollectionService)
- **Destruction:** `Destroyable`, `Ground`.
- **Lots and rooms:** `CityLot`, `Interior`, `Home`.
- **Navigation:** `NavWalkZone` (3), `NavSafeSpot` (6), `NavDoorLink` (3), `NavBlocker` (2).
- **Doors:** `Door` (4).
- **Gym equipment:** `Barbell` (3), `Treadmill` (3), `HeavyBag` (2), `Trainer` (8).
- **Home:** `Bed` (1).
- **Diner:** `SnackFridge` (1).
- **Shop job:** `StockBoxes`, `StockShelf`.
- **Props:** `Prop` (10).

### 2.5 Time [PLANNED]
- A game clock with day and night, about 24 real minutes per day.
- A `Day` attribute already exists (set by Life). It drives shifts, lunch, going home and lighting.

---

## 3. The player

### 3.1 Character
- R6.
- **Important:** the character's PrimaryPart is the **Head**. Always use `humanoid.RootPart` for position and anchoring.
- Jumping is turned off (`SetStateEnabled(Jumping, false)`).
- There is no PlayerModule in this place. Movement keys live in `StarterPlayerScripts.Actions`.

### 3.2 Stats (Server.Stats) [BUILT, not saved yet]
- Strength, Stamina and Toughness, from 10 (`START`) to 100 (`MOST`), stored as attributes on the Player.
- `grown = (stat - 10) / 90`, so it runs from 0 to 1.
- `force` = 1 + grown(Strength). Multiplies strike damage.
- `struggle` = 1 + 0.6 × grown(Stamina). Multiplies each mash on the floor.
- `health` = round(100 + 100 × grown(Toughness)). Max health is 100 to 200.
- **Training:** `after = min(before + amount × (1.1 − before/100), 100)`, so it gets slower the better you are.

### 3.3 Needs and money (Server.Life) [BUILT]
- Energy (attribute `Energy`).
- Money: `START_MONEY = 20`.
- Training costs 2.5 energy per rep.
- **Snack:** costs $5, gives +30 energy and +15 health, 3 bites. You can carry 5 at most.
- **Shop job:** each box pays $4 and costs 3 energy.
- **Sleep:** in a `Bed`.
- Attributes used: `Busy` (training or asleep), `Carrying`, `Pose`.

### 3.4 Gyms and training (Life + LifeScreen) [BUILT]
- **A set** is 8 reps. Each rep is a timing bar.
- **Sweep time** (seconds for the bar to cross): Strength 1.35, Stamina 1.1, Toughness 1.2.
- **Window:** width 0.24 of the bar, narrowing to 0.15.
- **Gain per rep:** missed 0.04, good 0.2, perfect 0.4, put through `Stats.train`.
- **Rep time:** Strength 1.1, Stamina 0.7, Toughness 0.6 seconds.
- **Equipment and poses:**
  - Barbell → Strength, pose LiftHold.
  - Treadmill → Stamina, pose Run.
  - HeavyBag → Toughness, pose FightStance (`Life.Reps` HIT = 0.13 s).
- **Inputs:** Space, F, A or R2.
- **[PLANNED]** Two bodies: the civilian body (these stats) and the super body (power stats), trained separately at different places.

### 3.5 Origin, side and powers (Server.Factions + ReplicatedStorage.Powers) [SHELL]
- Attributes: `Origin`, `Side` (Hero, Villain or Neutral), `Power`, `Loyalty` (`START_LOYALTY = 50`).
- `OPPOSITE = {Hero ↔ Villain}`.
- Turf names: Heroes, Villains, Neutral.
- **Placeholder powers:** Brute ("Hits like a truck"), Swift, Ironhide. A move can need a power: `needs = { power = "Brute" }` in Moves.
- **[PLANNED] The origin story:**
  - You get beaten nearly to death; who did it (a hero or a villain) sets your side.
  - Heroes save civilians and other heroes.
  - Heroes can't simply fight heroes: they ask whose side you're really on (`mayAttack` is currently always true).
  - You can turn sides.
  - Turf is won by a rule not yet decided.

### 3.5b Character customization: the civilian look [BUILT, first version]
The plan and the mockup history (v1 to v7, v7 approved) are in `plan-character-customization.md`.
- You make your civilian self once, on your first visit. **The Roblox avatar is turned off** for everyone (`Server.Appearance` sets `StarterPlayer.LoadCharacterAppearance = false` at server start).
- **Where:** the **rooftop of the Halloway Tenement** in Old Town (`Workspace.CreatorSet`) at sunset. The set holds invisible marks: `Stand` (where the preview stands), `CameraClose` (head shot for Face, Skin, Hair, Extras) and `CameraWide` (body shot for Top, Bottoms). The sunset light is client-only and is held every frame; the real light comes back on close.
- **Options are what the citizens wear.** At server start `Server.Appearance` copies `ServerStorage.CitizenLooks` (sorted by name, so the numbers stay stable) into `RS.Looks`:
  - Hair 300, Hat 72, Glasses 100 accessories, de-duplicated by mesh + texture;
  - Tops 300, Bottoms 300 (StringValues of Shirt/Pants templates);
  - Skins: 16 Color3Values sampled light → dark from the citizens' skin;
  - Rig: a plain R6 body for previews;
  - SetLook: the RemoteFunction.
  - Faces are the mood faces: the mild faces of neutral/happy/smug/tired (`LookKit.faces`). The face you pick is your resting face. (The first version's resting-mood row was removed; `mood` stays in old saves, unused.)
  - Hair colour: `hairColor` 0 = as worn, 1–11 = `LookKit.HAIR_COLORS`. A dye removes the hair texture and sets a flat colour (`LookKit.dye`).
  - Studio only: the `AlwaysInStudio` attribute on CreatorSet opens the creator on every playtest. TextService does not filter in Studio, so name refusals can only be tested in a published game.
- **`RS.LookKit`** (shared module):
  - name lists (copied from Server.Citizens);
  - `random`, `clean` (any table → valid look), `encode`/`decode`;
  - `apply(model, look)`, `face`, `wear`, plus `body`/`head` preview models.
  - Mood faces are tinted with `SpecialMesh.VertexColor = skin` and a white head colour.
- **Data:** the `Look` JSON attribute `{v=1, face, skin, hair, hairColor, top, bottoms, hat, glasses, first, last}`, saved with `Saves.keep("Look")`.
  - The server cleans every field, filters both names with TextService (PublicChat), and allows one change every 2 s.
- **Flow:**
  1. `Saves.whenLoaded`: if there's no look, the server sets `Creating = true` and anchors the root, then sets `LookReady = true`.
  2. Client `StarterPlayerScripts.Creator` opens; other ScreenGuis and the CoreGui are hidden.
  3. Go to Press → `SetLook` → the server saves, dresses and unanchors the player → a white flash and back to the street.
  4. Until a look exists, a character wears a stand-in look seeded from the UserId.
- **UI:** the v7 front page. Taped news clippings: masthead, Index (Inside This Issue), the page itself, By-line, Go to Press.
  - **Keys:**

    | Action | Keyboard | Controller |
    |---|---|---|
    | Previous / next page | Q / E | LB / RB |
    | Previous / next list page | ← / → | LT / RT |
    | Randomise | R | Y |
    | Roll a name | N | R3 |
    | Write a name | T | X |
    | Go to Press | G | Start |

    Drag or the right stick turns the preview. Key rings follow the last input type.
- **Not yet:**
  - the "print the front page" drop cinematic;
  - reopening it later (mirror / barber / clothes shop);
  - citizens dressed through LookKit;
  - a gamepad pass on selection (A picks the highlighted tile through GuiService selection; untested).

### 3.6 Saving (Server.Saves) [BUILT]
- DataStore `PlayerSave`, or `PlayerSave_Studio` in Studio. `VERSION = 1`.
- Autosaves every 120 s.
- A session lock that expires after 15 min. 5 load tries.
- Never saves after a failed load (the `SaveFailed` attribute is set). `Loaded` is set once loading finishes.
- **API:** `Saves.keep("Attr")` marks any player attribute to be saved.
- **To do:** save the stats.

---

## 4. Controls (full map)

| Action | Controller | Keyboard + mouse | Touch | Notes |
|---|---|---|---|---|
| Move | Left stick | WASD | thumbstick | |
| Camera | Right stick | mouse | drag | |
| Jog / run | hold R2 (light = jog, 0.6+ = run) | hold Shift | Run button toggle | jog only while locked on |
| Focus / lock on | L2 hold | RMB hold | | two modes, §6.1 |
| Switch target | right stick flick (\|x\| > 0.8) | Tab | | fight mode |
| Light | Square | LMB | | |
| Heavy / finisher | R1 | R | | F is the prompt key |
| Kick (hold 0.3 s = Sweep) | Triangle (only while locked on; becomes Counter with the new combat) | C | Kick button | |
| Block (hold) | L1 | Left Ctrl | Block button | goes away with the new combat; L1 becomes Powers |
| Dodge | Cross (only while locked on, or in the test fight) | Space | | |
| Grab / tackle | Circle | G | Grab button | muted in fights |
| Interact (prompts) | Triangle | E / F | tap prompt | muted in fights |
| Compliment / insult | hold L2, then Triangle / Circle | focus panel | | talk mode; Square still punches |
| Fly | double-tap Cross (0.32 s, `Controls.TWICE`) | V | | the first tap jumps; from the air there is no crouch |
| In the air | R2 boost, Cross up, L1 down, L1 twice = drop | Shift, Space, Ctrl, V = drop | | |
| Pockets (inventory) | D-pad right | | | hold Cross to eat; D-pad right or Circle closes |
| On the floor | any button = struggle | any key | tap | |

**Rule:** face buttons are taps, shoulder buttons are holds. L3 is empty. L1 + a face button is kept for four powers. [PLANNED]

**Context-action priorities:**
- 2000 is the default.
- 3200: KickPad and Dodge (locked on only).
- 3500: FightMute, which sinks Triangle (except the kick), Circle, E, Q and G while fight heat > 0.
- Prompts are hidden while fighting with `ProximityPromptService.MaxPromptsVisible = 0`. `Enabled` belongs to LifeScreen, Actions and the pin code, so it's never touched for this.

---

## 5. Camera (StarterPlayerScripts.OverheadCamera) [BUILT]
- **Free camera:**
  - pitch −28° (range −72° to −6°); distance 16 (8 to 32), zoom step 2.5;
  - follow 9, lead 0.08 s, 2.5° roll when strafing;
  - mouse 0.0035, stick 3.2, touch 0.006.
- **Shots** (the script steers to these when you're hands-off; manual input pauses steering for 1.2 s):
  - **idle** after 5 s standing still;
  - **gym:** 60° around, when near a `Barbell`, `Treadmill`, `HeavyBag` or `Bed`;
  - **fight:** 55° to the side, for 3.5 s after a swing or a hit, with an opponent within 18 studs;
  - **focus (talk):** frames the person you're talking to;
  - **lock:** `far = 0.78, tilt = 14, side = 2.6, lift = 1.9, fov = 74, speed = 3.5`.
    - Sits 18° from straight behind you. The aim point leans 35% toward the foe.
    - Heat tightens it: FOV −8 × heat, far −0.1 × heat.
    - Only pitch is player-controlled; yaw is steered.
    - Sets `RotationType = MovementRelative`.
- **Shake:** Knockdown 1.4. Other hurts 0.7, except GetUp, GetUpFast and Dazed.
- **Known issue:** in cramped rooms, props can block the view. It only avoids walls behind the camera.
- **[PLANNED]** Hit-feel shake for the attacker, and a KO slow-mo FOV punch (§6.10).

---

## 6. Combat

**Scripts:**
- **Server (authority):** `Server.Combat` (1229 lines) and `Server.Pins` (395).
- **Client:** `CombatControls` (898), `Focus` (589), `OverheadCamera` (405), and `RS.Combat.Fight` (client state).
- **Data:** `RS.Combat.Moves` (the one list of every move), `Attacks` (a frozen view of the strikes), `MovePlayer` (plays animations and sounds on any rig), `MoveTracks` (loads and caches tracks, and registers un-uploaded KeyframeSequences through `KeyframeSequenceProvider`).

**Remotes (RS.Combat):**

| Remote | Direction | Payload |
|---|---|---|
| Attack | C→S | `(name, lockedTarget?)`, or "Dive" / "DiveHit" |
| Play | S→all | show a move on a character |
| Hurt | S→victim | `(move, facing?, seconds?)`: Knockdown, GetUp, GetUpFast, Dazed, BlockHit, PerfectBlock, Dodged, GuardBreak, stun names, Smack |
| Landed | S→attacker | `(name, victim)` |
| Guard | C→S | `(up: boolean)` |
| Dodge | C→S | `()` |
| Pin, Struggle | both | grapple state and mashing |

**Old rule, dropped 2026-12-22 (since street combat step 1 it applies only to kicks and finishers):** feet are planted during an attack: `plant()` sets WalkSpeed, JumpHeight and JumpPower to 0 and AutoRotate off, reference-counted per humanoid. Animations are full-body.

### 6.0 Flow combat: the chosen replacement [TEST ONLY, being polished before the swap]

Decided 2026-12-21: the user finds the combat below "not fluid at all". The direction is our own mix: move from person to person through a crowd, with heavy matched hits, catches and slams. A Studio-only test exists beside the real combat, which is unchanged. The user has played it and chosen it (2026-12-21). When the polish is done it replaces directional strikes, the slow fight walk and random flinches; health, KOs, ragdolls, loot and floor pins stay.

| Part | Where |
|---|---|
| Rules, enemies, who attacks | `ServerScriptService.FlowFightServer` |
| Controls, leaps, camera, hit feel | `StarterPlayerScripts.FlowFight` |
| Every number | `ReplicatedStorage.FlowFight.Config` |
| Clips: 12 `Flow*` KeyframeSequences | `ReplicatedStorage.Animations`, built by `ServerStorage.FlowMoves` |

- **Start / end:** J or D-pad up. Four enemies in the yard behind Old Town (-55, -100); a new four arrive 3 s after the last falls.
- **Strike (Punch button):** leaps up to 18 studs to whoever the stick points at, or the nearest. Three linked strikes: straight, hook, boot that throws them. A press up to 0.4 s early is kept.
- **Crowd:** one attacker at a time, 0.9-1.8 s apart. The swing lands 0.7 s after it starts, with a "!" over the head.
- **Stuck in big moves:** a strike roots you (Rooted; chaining stays instant, and you can dodge or counter out). A counter locks everything (Committed): about 1 s for an elbow, 1.9 s for a slam. Then heavy feet: 20% speed for up to 1 s after a counter or the third strike, 40% for 0.5 s after a light strike.
- **Dodge (Space / Cross):** 6.5 studs in 0.32 s the way you push, back if you don't. Safe for 0.4 s.
- **Catch (right mouse / Triangle):** from 0.08 s into the swing until it lands, within 14 studs. It interrupts your own strike. Released = elbow (35). Still held after 0.2 s = body slam (60), which knocks back anyone within 6 studs.
- **Thrown bodies** knock over people they pass and are hurt by walls.
- **Feet:** you still can't walk during a move, but the move carries you.
- **Placeholders:** your health doesn't drop, the text is plain labels (not HUD art), only the player's own client sees the clips.
- **Not built:** momentum and finisher, dodge, powers, two attackers at once, PvP, real citizens.

#### 6.0a Signature [DECIDED]
Bodies as weapons + fights leave marks + combos, feeding each other: combos leave marks, marks open grabs, a grabbed body carries on the combo (drag, swing, throw, take a punch with it, slam). One attack button; the game picks the move from the situation. Strength decides how far and how easily. Not built yet; the feel comes first.

#### 6.0b Combat tags (`ReplicatedStorage.Combat.Tags`) [BUILT, live for the whole game]
`Tags.add(model, name, seconds, speed?)` returns a function that ends it early. Also `Tags.can(model)`, `Tags.speed(model)`, `Tags.has`, `Tags.clear`. Tags stack; the slowest wins; slowdowns ease off over their last 0.22 s.

| Tag | Can act | Walking speed |
|---|---|---|
| Slow | yes | 0.5, or as given |
| Rooted | yes | 0 |
| Committed (in a counter or slam) | no | 0 |
| Disabled | no | normal |
| Staggered | no | 0.35 |
| Held | no | 0 |
| Downed | no | 0 |

- "Can't act" blocks punch, heavy, block, grab, kick, dodge, run, focus, fly, interact, talk and pockets (`StarterPlayerScripts.TagEffects`, priority 4500). Stick, camera and menus still work. World prompts with their own key are not blocked, and a player already in the air keeps flying.
- Speed goes through `Fight.pace`. For NPCs, multiply WalkSpeed by `Tags.speed(model)`.
- Server tags replicate as attributes `Tag_<name>` and `TagSpeed_<name>`. Client tags are only seen by that client. The button block is client-side: the server must check `Tags.can` itself for anything that matters.

#### 6.0c Weight [BUILT in the test]
- Strikes: pull back, hang, snap. 0.18 / 0.20 / 0.30 s to impact, freezing 0.06 / 0.08 / 0.15 s; the third is lower and louder. A knockout freezes 1.8x longer. The victim shudders, the follow-through drags.
- After a strike: 40% speed for 0.5 s if you stop attacking. Chaining is never slowed.
- Catch: 0.26 s of slow motion with the camera pushing in; the rest of the crowd drops to 30% speed. Slam: strain, hang at the top, drop; the camera falls with them, floor dust, low thud.
- Being hit: buttons locked 0.42 s, then 35% speed for 0.9 s; streak lost.
- Camera: drifts towards your target, is knocked along each blow, tilts by strike. Honours NoShake; rumble honours NoRumble.

### 6.1 Focus and lock-on (Focus) [BUILT]
- **Talk mode** (no heat, and the target has no guard up):
  - reach 10, keep 14, cone 20°;
  - white marker; the compliment and insult panel;
  - pings the server every 1 s (`Life.Focus`);
  - attribute `Focusing`.
- **Fight mode** (heat > 0, or the target is hostile):
  - reach 16, keep 22, cone 50°;
  - red marker (225, 60, 50); attribute `LockedOn`;
  - other players can be targets; hostile targets (a Guard attribute, or the current target) get +1.5 score.
  - A swing turns talk mode into fight mode.
  - The lock drops when the target goes down.
  - A target within 6 studs is never dropped because of a blocked sight line (sight grace 0.5 s otherwise).
- **Facing:** turning is smoothed by `1 − exp(−dt × (16 − 9 × heat))`. It pauses while you're down.
- **Switching:** a right-stick flick or Tab picks the nearest target on that side (`nextTo`).

### 6.2 Fight heat (RS.Combat.Fight) [BUILT]
- Heat runs 0 to 1 and is mirrored to the `FightHeat` attribute (rounded up to 0.05).
- **Bumps:** swing +0.15, landed +0.35, hurt +0.45, locking onto a guarded target +0.25.
- **Cooling:** after 2.5 s it cools at 0.25/s, ×2 if nobody fighting is within 20 studs. Resets on respawn.
- **Pace:** WalkSpeed × (1 − (1 − 9/16) × heat), so 56% speed at full heat. Written only when it changes, and snapped back exactly at 0.
- **While heat > 0:** prompts are hidden and X, B, E, Q and G are muted.

### 6.3 The Moves list (RS.Combat.Moves) [BUILT]
- **Fields:**
  - `kind`: strike, reaction, dive, dodge…
  - `priority`: AnimationPriority name.
  - Timing and range: `hit` (s), `free` (s), `reach` (studs).
  - Damage: `damage` (to citizens), `toPlayer`.
  - Chains: `combo = {chain, index}`, `input = {"Button:dir"}`.
  - Effects: `stagger`, `down` (knockdown chance), `react` (the flinch played on a front hit), `unblockable`, `finisher`, `redaze` (s).
  - Requirements: `needs = {stats, power, side}`.
  - Stuns: `stun = "Front"/"Back"` (a random pool picked by `Moves.stun(side)`).
- **Helpers:**
  - `Moves.pick(button, dir)` looks a move up from its inputs, falls back to `button:neutral`, and asserts there are no duplicates.
  - `Moves.chains.Light = {Jab, Jab, Cross}`.
  - `Moves.canUse(player, name)` checks `needs`.
- **Cooldowns** (RS.Cooldowns):
  - ComboMax 3, then ComboRest 0.8 s.
  - Grab (tackle) 3.5 s.
  - The server accepts actions up to 15% early (`Lenience 0.85`) to allow for lag.
  - Only moves with a `combo` field count toward ComboMax.

#### Strike table (damage to players in brackets)

| Move | Input (locked) | hit | free | dmg (pl) | reach | stagger | down | react / notes |
|---|---|---|---|---|---|---|---|---|
| Jab | Light neutral/back, chain 1–2 | .11 | .24 | 10 (6) | 5 | 10 | 0 | |
| Cross | Light chain 3 | .17 | .34 | 18 (11) | 5 | 12 | 0 | HitFrontJaw |
| BodyShot | Light forward | .17 | .38 | 16 (10) | 4.5 | 18 | .05 | Gut; guard cost ×1.5 |
| HookLeft | Light left | .16 | .36 | 15 (9) | 4.5 | 14 | .1 | Jaw |
| HookRight | Light right, Heavy left/right | .19 | .42 | 20 (12) | 4.5 | 18 | .1 | Jaw |
| Overhand | Heavy neutral | .26 | .55 | 26 (16) | 5 | 22 | .3 | Reel |
| Uppercut | Heavy forward | .22 | .5 | 24 (15) | 4.5 | 22 | .3 | Jaw |
| Elbow | Heavy back | .14 | .34 | 20 (12) | 3.5 | 16 | .1 | Jaw |
| FrontKick | Kick neutral | .24 | .5 | 20 (12) | 5.5 | 16 | .2 | Gut |
| Knee | Kick forward | .2 | .42 | 18 (11) | 3.5 | 20 | .15 | Gut |
| LowKick | Kick left/right | .2 | .44 | 12 (7) | 4.5 | 12 | 0 | |
| PushKick | Kick back | .24 | .5 | 14 (8) | 5.5 | 14 | .35 | Reel |
| Sweep | Kick hold 0.3 s | .3 | .7 | 8 (5) | 4.5 | 10 | 1.0 | unblockable |
| Haymaker | Heavy neutral on a dazed target | .42 | .8 | 45 (25) | 5 | 0 | .85 | finisher, unblockable |
| Headbutt | Heavy forward on a dazed target | .2 | .5 | 30 (18) | 3.5 | 0 | .4 | finisher, unblockable, +1 s daze, never a knockdown |
| RightPunch / LeftPunch | Light/Heavy when not locked on | legacy | | | | 8 (default) | 0 | the old chain |

**Directions:**
- Read from the camera, so they match what you see on screen.
- `along = move · camLook`, `side = move · (camLook × Y)`, and the bigger of the two wins. A deadzone of 0.2 magnitude counts as neutral.

**Step-in:**
- A locked-on strike moves `clamp(gap − (reach − 1), 0, 2)` studs toward the target during the first `min(hit, 0.15)` seconds.
- The server gives the locked target a little extra: `reach + 0.75`, as long as they're in front (dot > 0).

**Server hit check (`_attack` → `_target`):**
- Targets must be in front within 60° (`FACING 0.5`) and within reach.
- Someone who was in front when the swing started can be hit from `CHASE` 1.5 studs further away.
- The fist stays dangerous for `LATE` 0.1 s after the hit frame.
- The locked target is preferred.
- Damage × `Stats.force`, × 1.5 for a counter.

### 6.4 Hit reactions [BUILT]
- **Citizens:**
  - They can't act for 0.45 s (`STAGGER`) after a hit.
  - A front hit plays the move's `react`, or a random front stun. A back hit plays a back stun, and they turn round 0.25 s later.
  - Push-back is 0.6 studs (`HIT_PUSH`), limited by walls.
- **Players:**
  - 0.3 s client stun.
  - The server won't stagger a player more often than every 0.8 s (`PLAYER_STUN_GAP`); in between, hits just play the Smack sound.
- **Stun pools:**
  - front: HitFront, HitFrontGut, HitFrontJaw, HitFrontReel;
  - back: HitBack, HitBackLurch, HitBackStumble.

### 6.5 Stagger and daze [BUILT]
- **Hidden meter:** max 60. Each hit adds the move's `stagger` (8 by default).
- It holds for 1.2 s after a hit, then drains 15/s.
- When full, the meter resets and the target is **Dazed**: 3 s for citizens, 1.6 s for players.
  - Shown with the `Dazed` attribute and the looping `Dazed` animation; `DazedOff` stops it.
  - The meter is shown on the `Stagger` attribute.
- **A dazed citizen:** `fight.busyUntil` is extended (Brains respects it), their guard drops, and any swing in progress is cancelled.
- **A dazed player:** planted on their own client, and the server refuses their attacks.
- **Finishers** only land on a dazed target, checked on the server. On the client, Heavy turns into "Finish" when the locked target has `Dazed`.
- Headbutt adds 1 s to the daze instead of starting a new one.

### 6.6 Knockdowns [BUILT]
- **Chance per hit that isn't a KO** (`Combat.knockChance`):
  - `move.down + stagger/60 × 0.3`;
  - +0.15 below 30% health;
  - +0.25 if dazed;
  - 0 if they got up less than 3 s ago (`NO_REDOWN`);
  - 0 on a blocked hit;
  - never from a Headbutt.
- **Citizen knockdown (`_knockCitizen`):**
  - They fall toward the direction with the most room (`roomToFall`, needs 5 studs), then ragdoll for 2.5–4 s.
  - Then they get up: `GetUp` from the back, or `GetUpFront` from the front (torso LookVector.Y < −0.4). `GET_UP_TIME` is 1.5 s, and they keep fighting afterwards.
  - The `KnockedDown` attribute is set; `LifeState` stays the same.
  - Hits on the floor still do damage. At 0 health it becomes a KO.
- **Player knockdown (`_knockPlayer`), by health left:**

| Health left | Fall | On the floor | Get-up | Total |
|---|---|---|---|---|
| > 60% | 0.5 s | 0.3 s | GetUpFast (GetUp ×2 speed, 0.75 s) | ~1.6 s |
| 30–60% | 0.7 s | 0.3 → 2.5 s (linear) | GetUp 1.5 s | 2.5–4.7 s |
| < 30% | 0.7 s | 2.5 s | GetUp 1.5 s | 4.7 s |

### 6.7 KO, injury, death and loot [BUILT]
- **Nobody dies in a fist fight:**
  - A player at 0 health gets a knockdown (health 5): 0.7 + 2.5 s down, then GetUp, then 1.5 s of safety, plus no new knockdown for 3 s.
  - A citizen at 0 health is `KnockedOut`. The citizen ragdoll is BallSocket joints (neck 32°/±22°, limbs 58°/±38°, friction 6) on the server's network.
  - After 12 s (`KO_RECOVER`) they get up `Injured` with 35 health (`HEALTH_AFTER_KNOCKDOWN`) and calm down.
- **Killing:**
  - 50 more damage on someone unconscious (`DOWN_KILL_DAMAGE`) kills them: `Dead`, and a notice "X has died".
  - Life states: Healthy → Injured → KnockedOut → Recovering → Dead.
  - Injured citizens use InjuredIdle and InjuredWalk.
- **Loot:**
  - You can loot someone KnockedOut or Dead within 9 studs, once (`Looted`).
  - Their pockets are seeded by citizen id: $4–28 and 0–2 items (Transit Token, Snack Bar, Pocket Comb, Old Receipt, Lucky Coin).
  - Items go into the player's `Inventory` folder as IntValues. A Snack Bar gets 3 bites.

### 6.8 Block, dodge and counter [BUILT]
- **Block:**
  - Hold L1 or LeftCtrl.
  - Feet planted, the looping `Block` animation, no attacking.
  - If held during a stun, the guard goes up as soon as it can.
- **Guard rules** (the same for players and for citizens with the `Guard` attribute):
  - Only front hits are blocked (dot > 0).
  - A blocked hit does 25% damage, can never KO (health stays ≥ 1), and adds stagger ÷ 3.
  - Guard meter 100. Costs: light 12, heavy 25, kick 22, body shot ×1.5. It refills 20/s after 1 s.
  - At 0 the guard breaks: 0.8 s stun, +40 stagger (often a daze), HitFrontReel. The meter comes back at 50.
  - Sweep, finishers and counters can't be blocked.
  - **Perfect block:** guard raised ≤ 0.2 s before the hit means no damage and a counter window.
- **Dodge:**
  - Space or A while locked on, costs 20 wind.
  - The stick picks left, right or back (neutral and forward go back).
  - 5 studs in 0.35 s, easing out, raycast so it stops at walls and people. Animations DodgeLeft, DodgeRight, DodgeBack.
  - The server gives 0.35 s of safety (`DODGE_SAFE`, allowing for lag), at most one dodge every 0.6 s.
  - A hit that lands during it misses and opens a counter.
- **Counter:**
  - For 0.7 s after a perfect block or a dodge through a hit, the next attack does ×1.5 and can't be blocked.
  - The client shows it through `Fight.counterUntil` and the `CounterAt` attribute.

### 6.9 Grapples, tackles and pins (Server.Pins + CombatControls) [BUILT]
- **Running grab = tackle (dive):**
  - Dive speed 30, dive time 0.5 s, reach 3.4. A tackle carries both people 4 studs.
  - The server believes a hit the client reports only if the two were within 11 studs (`DIVE_CLAIM`), with 0.35 s of grace (`DIVE_GRACE`).
  - Grab cooldown 3.5 s.
  - A miss plays DiveMiss, then a 0.9 s recovery.
- **Pin:**
  - Roots are 2.2 studs apart. A lying body needs 4.3 studs of floor.
  - Struggle bar: start 45, +3 per mash (counted at most every 0.085 s), +9 per hit. Drifts 2/s toward whoever is underneath. 14 s limit.
  - Each mash counts × `Stats.struggle`.
  - Punches on the floor: one every 0.48 s, landing 0.18 s in.
  - After landing, you have 0.6 s to press and stay on top (`DECIDE`).
  - Damage: tackle 10, top 7, under 5, thrown 8, finish 25.
  - Moves: Pin, PinHold, PinPunch L/R, PinRocked L/R, PinFinish, PinThrown; Pinned, PinnedPunch L/R, PinnedHit L/R, PinnedTurn, PinnedEscape, PinnedFinish.
  - On the floor, any button counts as a struggle.
- **Grab → slams [PLANNED, the user's rule]:**
  - A standing grab leads to slams. Animations Grab, GrabHold, GrabMiss, Held, BodySlam and BodySlammed already exist (GrabMoves).
  - The slam move set and its throw directions get designed here before they're built.
- **Citizens tackle too:** `TACKLE_COURAGE 50`, plus `BOLD +45` nerve after throwing someone off.

### 6.10 Hit feel [BUILT, sounds PLANNED]
- **Hitstop** (CombatControls `slowDown`, on `Landed`):
  - All playing tracks on the attacker and the victim freeze for 0.05 s (light), 0.09 s (heavy or kick, i.e. input starts with `Heavy` or `Kick`) or 0.14 s (finisher).
  - A track is only restored if nothing else changed its speed meanwhile.
- **Attacker shake** (OverheadCamera, on `Landed`): 0.35 light, 0.6 heavy/kick, 1.0 finisher. Victim shake on Hurt: Knockdown 1.4, others 0.7.
- **KO slow-mo:** when your hit leaves the victim `KnockedOut` or `Dead`, both of you play at 0.3 speed for 0.6 s.
  - CombatControls sets the player attribute `KOAt`.
  - OverheadCamera then narrows the FOV by 10° (`KO_PUNCH`), easing back over 0.6 s.
  - Player victims don't get the slow-mo yet: they have no LifeState.
- **Sounds [PLANNED]:** only licensed Pro Sound Effects IDs. A pick list goes to the user before anything is added.
- **Current sounds** (MovePlayer):
  - Swing (9120728815/883/9007), volume 0.35;
  - Smack (6 IDs), volume 0.8;
  - Thud (3 IDs), volume 1.6, on the Land and Slam markers.
  - Every strike whooshes by default.

### 6.11 Citizens in fights (Server.Brains, owned by the Phase 2 session) [BUILT]
- Tick 0.15 s.
- Flee at 18 for 7 s; chase at 15 (players walk at 16).
- Punch from 3.4 studs.
- Give up 40 studs away, or after 8 s without a hit landing. Return within 12 s. 4 path tries.
- At most 3 attackers on one player; they take turns 0.45 s apart.
- Guard up = `Guard` attribute (now a real block, §6.8).
- **[PLANNED]** Citizens use the new moves (direction strikes and kicks), block and dodge on purpose, finish people who are dazed, react when they're dazed themselves, and crowds watch fights.

---

## 7. Citizens (the living city)

### 7.1 Identity (Server.Citizens, Bodies) [BUILT]
- 300 citizens from `CitizenSeed = 20261`, so the same people exist in every server and `"npc:17"` is always the same person. Changing the seed, the count or the places changes who everyone is.
- Each has a first and last name, a job from the Places list, and a home.
- **Looks:** skin from 6 colours, shirt from 8, pants from 5, hair from 6, and a resting face (neutral, happy, smug, angry, sad, tired). Collision group `Citizens`.
- **Animations:** walk and idle are the Roblox standard R6 ones (180426354 and 180435571), with the walk made for 14.5 studs/s. Citizen walk speed is 8.
- **Attributes:** `CitizenId`, `Health`, `MaxHealth`, `Injured`, `LifeState`, `Activity`, `Mood`, `Face`, `Talking`, `Leaving`.

### 7.2 Population streaming (Server.Population, Config) [BUILT]
- A citizen gets a body within 320 studs of a player and loses it past 340.
- 20 bodies per player, 100 at most.
- In plain view, bodies only appear beyond 240 studs or disappear beyond 450, with a 1 s fade. Never closer than 70, unless the player just arrived.
- **Interiors:** filled within 80 studs, kept within 110, emptied after 20 s.
- **Timing:** tick 0.25 s, 6 spawns per tick, a body is removed after 4 ticks out of sight, a keep bonus of 40 stops flickering, and the way ahead is checked every 1.5 s.
- **Client side:** `CitizenFade` (0.8 s fade, always shown within 60 studs) and `StreamCounter` (debug).

### 7.3 Moving around (Server.Nav, Paths, Civilians.Walking, Trips; Phase 2 session) [BUILT]
- **Paths:** sidewalks are at Y 0.6.
- **Pathfinding (Nav):**
  - Only bodies within 180 studs of a player use pathfinding.
  - Paths are cached for 30 s on a 6-stud grid; "no way there" is cached for 5 s.
  - 2 new path calculations start per frame, 6 at most at once.
  - Helpers: `Workspace.NavHelpers` and the Nav tags; `Radius` and `Until` attributes.
- **Walking:**
  - Look 6 studs ahead; sidestep with 2.6 studs to pass; up to 3.5 studs off their line.
  - Pause every 30–80 s for 4–9 s.
  - Greet friends within 10 studs, again after 90 s.
  - Personal space: 3.2 studs, a line after 1.2 s, again after 20 s.
  - Turn speed 6.
- **Trips:**
  - Tick 0.1. Stuck after 4 s without getting closer.
  - **Flee:** to a safe spot within 140 studs, at most 75 s; calm down there for 8–16 s; calm routes avoid an incident for 45 s.
  - **Errands:** check every 2 s for a shop door within 12 studs; 20% chance; again after 90–180 s; stay 8–15 s; 70 s limit.
- **Client (`CitizenMoves`):** loops for Listen, Phone, Window, Watch, Film, Talk and Whisper. Glances at people within 14 studs, up to 65°, speed 5.

### 7.4 Noticing and reputation (Incidents, Gossip, Chats, Relationships, Main) [BUILT]
- **Incidents:**
  - Seen from 20 + 28 × severity studs.
  - Witnesses watch for 6–12 s from at least 14 studs away, and stay "buzzing" for 75 s.
  - Flying counts as an incident (14 high, 1 s).
- **Talking to the player (Main):**
  - Interact distance 16. Witness distance 30. They notice you within 25 and forget you beyond 40.
  - Shaken for 15 s; fear fades 0.25/s.
  - Hostile acts: insult, hit, knockout.
  - Reply after 0.7 s; a talk times out after 2.5 s; talk distance 22.
  - Cooldowns: Talk 1.5 s, TalkSamePerson 6 s.
- **Chats between citizens:**
  - Within 7 studs, every 40–90 s (first after 5–40 s).
  - 12% chance with strangers. 2.2–3.0 s between lines. Groups of up to 3.
- **Gossip:**
  - Up to 6 stories each, passed on at most 2 times, worth 55% less each retelling.
  - They hush when the person is within 18 studs ("Shh! That's them.").
  - Off-screen: every 20 s, up to 12 stories told.
  - The rumour ticker: at least 8 s apart, a repeat after 30 s (`Life.Rumour`).
- **Relationships:** up to 60 entries per person; witnesses get 50% of the effect.
- **Moods:** `MoodsValue` and `MoodsValue.Faces` (167 lines); faces are preloaded by `MoodFacePreload`.

### 7.5 Jobs and daily life [PLANNED, design in plan-jobs-and-activities.md]
- **Clock:** about 24 min per day; shifts, lunch, going home at night.
- **Old Town first:** the diner, gym and shop jobs work for real. Workers of places not built yet walk off toward their district.
- **Off work:** eat at the diner, the gym, hang out outside.
- **Players:** watch workers and talk to them. Ordering, buying and being trained come later.
- **Realism bar:**
  - Every activity has a start, loop variants and an end.
  - People line up on spots before acting; interruptions blend into reactions.
  - Heads look at things; carrying has weight; everyone moves a bit differently.
  - Props held in hands: trays, plates, mops, boxes. Stations react: stove, till, sink, shelves, bag.
  - Items are handed along: cook → server → customer → dishwasher.
  - Full detail near players only.
- **Build order:**
  - Stage A, animations first: the prop kit, the clip-set format, the preview stage, then animation batches, each approved by the user. About 120 clips.
  - Stage B, systems: clock, schedules, population by schedule, workstations, job animations, routines, shift change, places, reactions, performance.

---

## 8. Walk-up actions and the world (RS.Actions, Server.Actions, Doors) [BUILT]
- **How it works:**
  1. Tag a model or part (it needs a ProximityPrompt).
  2. Add an entry in `RS.Actions`.
  3. Call `Actions.bind(tag, {check, spot, effect, …})` on the server.
- The client walks up within 3.5 studs, gives up after 3.5 s (server: 5 s), turns in 0.22 s, and plays the animation. The server runs `effect` at the event time.
- **Remotes:** `Actions.Begin`, `Arrived`, `Finish`, `Push`. Attribute `Acting`.

| Tag | Anim | Length | Events | Step-in |
|---|---|---|---|---|
| Door | DoorPush | 0.9 | effect .42 | instant |
| SnackFridge | FridgeGrab (slices FridgeSnack) | 1.95 | open .35, prop 1.1, effect 1.15, close 1.6 | instant |
| Barbell | LiftGrip | 0.85 | effect .4 | .35 |
| Treadmill | StepUp | 0.9 | effect .5 | .45 |
| HeavyBag | — | 0.7 | effect .3 | .3 |
| Bed | — | 0.6 | effect 0 | |
| StockBoxes | PickUp | 1.0 | effect .42 | |
| StockShelf | PutAway | 0.9 | effect .4 | |

- **Doors:** close after 6 s; swing 0.35 s. Running into one (speed ≥ 12, 4 studs ahead) shoves it open in 0.18 s; the server allows 10 studs of reach.
- **Interrupts:** a hit stops DoorPush, FridgeSnack and PickUp.

---

## 9. UI / HUD (Hud, LifeScreen, Prompts, InventoryScreen, HudArt) [BUILT, art direction ongoing]
- **Direction: the "street tabloid".**
  - Built from PNG art: paper scraps and tape for stats, an ink stamp for money, a newspaper masthead for district and day, and a rumour ticker fed by gossip.
  - Always mock it up first and wait for approval. Ask before every image upload.
- **Decisions:**
  - The focus menu has no paper: right-aligned white text with a shadow and ink-ring keys.
  - The gazette (district, day, cash) has no paper: a blackletter title and cash printed straight onto the world ("option B").
  - The condition report, training log, interact slips and rumour ticker keep their paper.
- **Palette:** ink (22, 23, 27), paper (245, 240, 228). Turf colours: Heroes (140, 200, 255), Villains (255, 140, 120). Font Merriweather.
- **Hud:**
  - Shows for 6 s after a change.
  - The report card is 300 × 138.
  - "Eyes" witness meter: 5 eyes; Watch counts 1 and Film 1.3; within 60 studs, 4 attention opens every eye.
  - Ticker 780 × 40.
- **CombatControls chips:** Wind (shown when not full; "Winded").
- **Wind:** 100 max; drains 6/s jogging and 14/s running; refills 18/s; when you run out you walk until it's back to 25; a dodge costs 20.

---

## 10. Animation pipeline [BUILT]
- **All moves are KeyframeSequences built in code:**
  - `ServerStorage.MoveBuilder` (416 lines) plus move modules that return `function(B, rig) -> {name = KeyframeSequence}`: FightMoves, GrabMoves, TalkMoves, TrainMoves, CivilianMoves, ActionMoves.
  - The rig is `ServerStorage.CitizenLooks["npc:1"]`.
- **Poses:**
  - A pose is `{pitch, yaw, roll, x, y, z}` per part (Torso, Head, Right/Left Arm, Right/Left Leg).
  - +pitch swings a limb forward (and leans the torso back). +yaw turns left. −z is forward.
  - `B.Guard` is the guard pose.
  - Frame options include `plant`, which keeps a foot fixed and auto-shifts the torso so the lowest part rests on the floor.
  - A strike is Guard → WindUp (In) → Hit (Out, with a "Hit" marker) → Follow (InOut) → Recover (Linear).
- **Readback quirk:** Euler `(x, y, z)` reads back the same as `(180 − x, y + 180, z + 180)`.
- **Markers:** `Hit`, `Down` (the track holds on the floor until GetUp), `Land` and `Slam` (Thud sound).
- **Preview:** `ServerStorage.MovePreview`.
- **Playback:**
  - MoveTracks registers sequences with `KeyframeSequenceProvider`, so **they only play in Studio until uploaded**. Uploading about 120+ clips is a separate step, done only with the user's OK.
  - `MovePlayer.ENDS` lists which moves stop which others. `STAYS_DOWN` lists moves that end on the floor.
- **Current library (99 sequences):**
  - **Combat:** Block, BlockHit, BodyShot, Cross, Dazed, DodgeBack, DodgeLeft, DodgeRight, Elbow, FightStance, FrontKick, Haymaker, Headbutt, HookLeft, HookRight, Jab, Kick, Knee, LeftPunch, LowKick, Overhand, PushKick, RightPunch, Sweep, Uppercut.
  - **Reactions:** HitFront, HitFrontGut, HitFrontJaw, HitFrontReel, HitBack, HitBackLurch, HitBackStumble, Knockdown, GetUp, GetUpFront.
  - **Grapples:** Dive, DiveMiss, Tackle, Tackled, TackledBack, Grab, GrabHold, GrabMiss, Held, BodySlam, BodySlammed, Carry, and the Pin/Pinned families (19).
  - **Social:** Talk, Listen, Whisper, Shh, Laugh, Nod, Wave, Point, Dismiss, Flattered, Offended, Startled, Wary, Cower, Watch, Film, Phone, Window.
  - **Life:** Lift, LiftGrip, LiftHold, LiftFail, Run, StepUp, Sleep, DoorPush, DoorShove, FridgeSnack, PickUp, PutAway, InjuredIdle, InjuredWalk.

---

## 11. Technical architecture

### 11.1 Script map (live, excluding backups)

| Script | Lines | Role |
|---|---|---|
| SSS.Server.Main | 477 | boot, talking, witnesses, wiring |
| Server.Combat | 1229 | fights, damage, stagger, knockdown, block, dodge, loot |
| Server.Pins | 395 | tackles, pins, struggle |
| Server.Brains | 400 | citizen fight/flee AI |
| Server.Population | 381 | body streaming |
| Server.Nav | 450 | pathfinding cache |
| Server.Paths | 94 | sidewalk graph |
| Server.Bodies | 222 | citizen rigs and looks |
| Server.Citizens | 147 | seeded identities and jobs |
| Server.Civilians (+Shared 242, Walking 190, Incidents 193, Gossip 100, Chats 244, Trips 408) | 161 | civilian life |
| Server.Relationships | 194 | opinions and memories |
| Server.Life | 625 | needs, training, money, items, sleep |
| Server.Actions / Doors | 286 / 133 | walk-up actions, doors |
| Server.Saves | 205 | DataStore |
| Server.Factions | 135 | side, origin, loyalty, turf [SHELL] |
| Server.Stats | 43 | stat maths |
| Server.Config | 40 | seed, counts, streaming, places |
| SSS.DevDemolishServer | 43 | dev destruction tool |
| RS.Combat.Moves / Fight / MovePlayer / MoveTracks / Attacks | 297 / 94 / 196 / 85 / 13 | combat data and playback |
| RS.Cooldowns / Districts / Powers / Actions / HudArt / MoodsValue(+Faces) / Life.Reps | 17 / 50 / 34 / 35 / 229 / 131+167 / 63 | shared data |
| SPS.CombatControls | 898 | fighting input, wind, run, block, dodge |
| SPS.Focus | 589 | talk/fight focus and lock |
| SPS.OverheadCamera | 405 | camera shots |
| SPS.Hud / LifeScreen / Prompts / InventoryScreen / Actions | 405 / 277 / 214 / 208 / 231 | UI and movement |
| SPS.CitizenMoves / CitizenFade / LifePoses / MoodFacePreload / StreamCounter | 236 / 45 / 51 / 19 / 30 | citizen visuals |
| Workspace.demolishion (+4) | 82+343 | destruction (the user's module) |
| ServerStorage kits | MoveBuilder 416, DestructibleKit 302, TownKit 146, move modules | build tools, not run in game |

### 11.2 All remotes
- **Combat:** Attack, Play, Hurt, Pin, Struggle, Landed, Guard, Dodge.
- **Life:** Train, Notice, Interact, Speech, Focus, Rumour.
- **Actions:** Begin, Arrived, Finish, Push.
- **Dev:** DevDemolish.
- **Rule:** the server is the authority on damage, state and cooldowns. The client sends intent and plays things straight away for feel. The server accepts actions up to 15% early, and trusts hit reports only within set distances.

### 11.3 Attribute dictionary (who writes it)
- **Player and character:**
  - Stats and money: Strength, Stamina, Toughness, Energy, Money.
  - Activity: Busy, Carrying, Pose, Acting.
  - Movement: RunStamina, Running.
  - Fight: FightAt, FightHeat, Focusing, LockedOn, CounterAt, Stagger, GuardLeft, Dazed, Struggle.
  - Saves: Loaded, SaveFailed.
  - Factions: Side, Origin, Power, Loyalty.
  - Day.
- **Citizen model:**
  - Identity: CitizenId, Mood, Face.
  - Health: Health, MaxHealth, Injured, LifeState.
  - Fight: Guard, Dazed, Stagger, KnockedDown, Ragdolled, Looted.
  - Life: Activity, Talking, Leaving.
- **Items:** DisplayName, ItemId, BitesRemaining.
- **World:** Open (doors), Radius and Until (nav), and the Districts turf attributes.

### 11.4 Performance budgets
- 100 citizen bodies at most, 20 per player.
- AI ticks: Brains 0.15 s, Civilians 0.25 s, Trips 0.1 s.
- Pathfinding: 6 at once, 2 per frame.
- Ragdolls are server-owned.
- Full detail near players only.

### 11.5 Ownership (parallel sessions)
- **phase2-npc-movement:** Brains, Civilians.*, Population, Paths, NavHelpers.
- **phase3 combat:** Combat, Pins, RS.Combat, Cooldowns, CombatControls, Focus, OverheadCamera.
- Changes to another owner's scripts go to them as notes in the shared folder.

---

## 12. Roadmap
1. **Phase 1, controller support:** done.
2. **Phase 2, NPC movement and smarter civilians:** in progress. Walking, noticing, chatting and gossip are done.
3. **Phase 3, lock-on brawling:**
   - Steps 7–12 are done: lock-on and heat; direction punches; kicks; stagger, daze and finishers; knockdowns; block, dodge and counter.
   - Step 13, hit feel, is done apart from new sounds, which wait for the user's pick.
   - Next: citizens use the new combat (Phase 2 notes).
4. **Grab → slams** move set (§6.9).
5. **Jobs and daily life:** Stage A animations, then Stage B systems (§7.5).
6. **Tabloid HUD:** finish it with approved PNG art.
7. **Upload all animations**, only with the user's OK.
8. **Origin story, sides and loyalty**; hero vs hero questioning; turf takeover.
9. **Real powers** in place of the placeholders. The super body and its training. Flight that smashes buildings.
10. **Next districts,** one at a time: Downtown, Eastgate (clinic), Docks (Pier 9), Factory Row, Campus, Park, Heights. Then the station and the paper.
11. **Save the stats** and every new progression value with `Saves.keep`.

## 13. Open risks and known issues
- Nothing is uploaded, so live servers have no custom animations.
- Combat hasn't been played on a real controller (stick flick, L2 analogue, R1, Y, L1, A).
- The camera gets blocked in cramped rooms.
- Balance (stagger 60, knockdown chances, guard costs) needs real play.
- The face-down get-up, the dodges, Dazed and the finishers haven't been watched in motion.
- Brains re-raises the guard on its own schedule, so a broken guard may come back up too soon (a Phase 2 note).
- Stats aren't saved yet.

## 14. Glossary
- **Heat:** fight intensity, 0 to 1.
- **Stagger:** the hidden meter that leads to a daze.
- **Dazed:** out on their feet; finishers land.
- **Knocked:** floored, but not out.
- **KO:** KnockedOut.
- **Guard:** fists up (block).
- **Counter:** a boosted, unblockable hit after a perfect block or a dodge.
- **Body:** a citizen's spawned rig (citizens exist without one).
- **Turf:** who holds a district.
- **Shell:** placeholder code.
