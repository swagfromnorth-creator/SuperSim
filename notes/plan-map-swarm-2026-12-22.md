# Plan: finish the map with a swarm of agents (2026-12-22)

Status: **wave 0 approved and wave 1 built 2026-12-22, wave 1 waiting for the user's look. Waves 2-6 not started; solve the stairs for NPCs first (see RECAP).** Builder rules: `map-kit-guide.md`. The samples came out at about 160 parts per floor, outside included, not 60-100: at that rate the city would be near 100,000 parts. Replaces the build order in `map-audit-and-plan-2026-12-21.md`.

**Your call:** build the map only, no scripts. NPC behaviour, jobs, opening doors and lights come later and use what we build here.

## What is there now (counted in Studio, 2026-12-22)
183 enterable buildings. All are empty inside except Lucky Ledger Pawn. The diner, shop, gym and your flat are separate from these and already furnished. The whole place is about 34,000 parts.

| District | Buildings | Floors you can reach | Floors with no stairs up |
|---|---|---|---|
| Old Town | 41 | 90 | 31 |
| Downtown | 17 | 56 | 42 |
| Eastgate | 37 | 81 | 6 |
| Docks | 34 | 54 | 0 |
| Factory Row | 26 | 51 | 0 |
| Campus | 10 | 33 | 0 |
| Heights | 16 | 34 | 9 |
| Park | 2 | 2 | 0 |
| **Total** | **183** | **401** | **88** |

Other gaps:
- No Halvard site and no dig under it. The yard behind Calder Row (Lot_4_4) is flat ground with crates.
- The alley isn't dressed.
- Calder Row can't be broken, and the three tall buildings behind it are solid blocks.
- Four blocked entrances: WhitecliffVilla, MarigoldVilla, TheSaltyBarnacle, Brickworth Lofts.
- Streets are bare: 16 lamp posts in the lots plus 7 on Calder Row, 2 bins, 1 dumpster. No hydrants, bus stops, traffic lights or parked cars.
- Doorways are open holes. Only 4 working doors exist.
- Most buildings are the same plain box with a flat roof.

## What we need to make

### 1. Shared kits (first, by one agent)
Without these, every agent invents its own chair and the city won't match.
- **Furniture kit**, about 70 low-poly pieces: home, kitchen, bathroom, shop, office, clinic, school, warehouse, bar. Seat, counter and bed heights copied from the diner, shop and flat so the existing animations fit.
- **Street kit:** streetlight, traffic light, hydrant, bin, dumpster, mailbox, bus stop, bench, planter, power pole, fence, parking bay.
- **Outside kit:** awnings, fire escapes, roof units, water tanks, vents, balconies, pitched roofs, porches, shop signs.
- **Doors:** a real door with its hinge marked, standing **open** so it blocks nobody until it is scripted.

### 2. Story places
| Place | Where | For |
|---|---|---|
| Halvard fence, drill rig, work lamps, dented steel door | Yard behind Calder Row | Ep 1 |
| The dig: ladder, tunnel, Dez's beam, the chamber | Under it | Ep 1, and deeper for Ep 5 |
| The alley, plus Kit's fire escape | Calder Row | Ep 1 |
| Sick neighbor's flat, June's flat, the stairs | Above the shop and flat | Ep 1, Ep 3 |
| Halvard offices and Dr. Varn's floor | Downtown tower | Ep 2, Ep 5 |
| Clinic with treatment rooms | Eastgate | Ep 3 |
| Union hall (Ada's meetings) | Old Town | Ep 4 |
| Ward 4 Station: desk, cells, office, car bay | Downtown | Police plan |

### 3. Every other building
| Level | Which | What it gets |
|---|---|---|
| **A. Full** | Story places, jobs, one-of-a-kind buildings (clinic, station, newspaper, library, Beacon Hall, The Foundry, Pier 9, fish market, chapel) | Own layout, own props |
| **B. Normal** | Shops, bars, workshops, houses, villas | Kit furniture, a layout picked from several, own colours and clutter |
| **C. Repeated** | Upper floors of apartments and offices, warehouses | 3 or 4 layouts per type, mirrored and recoloured |

Floors with no stairs: add stairs in houses and small apartment blocks. In the towers, the stairs end at a closed door and the floors above stay empty.

### 4. Ready for the scripts later
- **Markers:** the invisible parts saying "work here", "sit here", "sleep here", "run here when scared". Not scripts. They go in with the furniture, because adding them later means measuring every room twice.
- New markers get the tag `MarkerDraft`, not `Marker`. Scripts already running read `Marker`, so nothing changes in the game until we switch a district on.
- Moving things (doors, drawers, fridges, lamps) are separate models with the hinge or light marked. Lights are placed and switched off.
- Parked cars: marked bays only. Cars go in with the car step.

## Rules for every agent
1. Only your own lots. Nobody edits scripts, other lots or the kits.
2. Walls stay breakable: plain parts, touching, never overlapping, no pictures on them.
3. Furniture is not breakable for now, one model per piece, so a script can make it fall later.
4. Doorways, stairs and a 4-stud walking path stay clear. The sidewalk ring 103-108 studs from the lot centre stays clear.
5. Part limit: about 60-100 per floor on average (the diner uses 161, the pawn shop 197). That puts the whole city at roughly 60,000-75,000 parts.
6. No real brands. No two neighbours with the same front.
7. One building at a time. Work goes in the lot's model in a `Fitout` folder, so one bad building can be deleted without losing the rest.
8. No playtests, saving, publishing or uploads.

## The swarm
| Wave | Builders | Work |
|---|---|---|
| **0. Prep** | 1 | Backup, kits, four blocked doors, one finished sample shop, house and street corner. **You look and approve.** |
| **1. Episode 1** | 2 | Halvard site and dig; alley, flats and streets of Calder Row |
| **2. Old Town** | 3 | One per row of lots |
| **3. Downtown and Eastgate** | 4 | Two each |
| **4. Docks and Factory Row** | 4 | Two each |
| **5. Campus, Park, Heights** | 3 | One each |
| **6. Calder Row breakable** | 1 | Last and alone: living NPC routines already run inside it |

- **Every builder gets a separate checker** that didn't build it. It looks for clipping, wrong facing, blocked doors and paths, floating things, missing markers and part count. The builder fixes, the checker checks again.
- **Four builders at most at once.** They all share one Studio, so more would mostly wait in line.
- After each wave: a quick playtest for errors and frame rate, then **you save** (File > Save to Roblox) before the next wave.

## Before we start
- **Save the place.** Other chats' work in it may not be saved yet.
- **Studio is shared.** "Session planning" was playtesting while this was written. Building can go on during a playtest, but pictures of the map can't be taken. Waves need the playtest off for the checks.
- `StarterGui.CastSheet` covered the screen in the last audit. Hide it during picture checks.

## Not decided
- "Halverd Science Lab" on Campus is nearly the same name as Halvard. Make it Halvard's (a story clue) or rename it.
- Whether 60,000-75,000 parts runs well. Measured after wave 2, before the other districts are filled.
