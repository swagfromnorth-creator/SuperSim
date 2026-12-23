# Plan: a demolisher for a superhero game (2026-12-21)

Status: **proposal, waiting for your yes.** Only the car models are built. The numbers in the tables are starting guesses to tune by playing.

## The idea in one line
Everything that hits something (a fist, a body, a car, you landing) goes through **one hit system** that asks: how hard, how heavy, and what is it made of? The answer decides between a scuff, a crack, a hole or a breach.

## What it does today (tested in a playtest)
| Finding | Why it matters |
|---|---|
| Glass, brick and pillars all break the same | A thrown person can't smash the window and bounce off the pillar |
| Whatever is inside the blast is deleted | A clean hole with no rubble, so hits feel weightless |
| Any hit is all or nothing | No cracks, dents or half-broken walls |
| One hit on RiggersLoft (142 parts) set 133 of them loose and added 538 welds | The whole building becomes one physics object. That's slow, and bigger buildings make it worse |
| Each blast took 22-109 ms; frames spiked to 53-164 ms, with one 439 ms spike on the very first | You feel a hitch on the hit, which is the moment that has to feel best |

**Keep:** the voxel cutting. It works, and every building is already made for it. **Replace:** how it decides what breaks, the whole-building welding, and the deleting.

## 1. Strength: what breaks
Hit power = speed x weight. Each material has a crack point and a break point.

| Hit | Glass | Door, wood, plaster | Brick wall | Pillar | Steel pole |
|---|---|---|---|---|---|
| Punch or shove into it | cracks | dents | scuff | - | - |
| Head smashed into it | breaks | breaks | **cracks** | cracks | bends a little |
| Person kicked or thrown | breaks, they go through | breaks, they go through | cracks, they drop | cracks, they drop | bends, they wrap and drop |
| Person thrown at top strength | breaks | breaks | **hole, they go through** | big crack | bends |
| Car thrown | breaks | breaks | hole, it goes through | breaks | snaps |
| You flying at full speed | breaks | breaks | hole | breaks | snaps |

- **Hits use up power.** A car goes through the front window, through one wall, then stops in the next. That gives you cars through buildings without them flying forever.
- **Damage adds up.** Two cracks in the same spot make a hole, so slamming someone into the same wall again finally puts them through it.
- **Your strength level moves you across the table,** so getting stronger is something you can see.

## 2. Voxels: yes, but only where the hit lands
- Buildings stay as big, cheap parts until they're hit. Only the area around the hit is cut into chunks: small for glass, chunky for brick.
- The middle of the hole flies out as **rubble in the direction of the hit**. The rim stays, jagged and cracked.
- The server decides what broke. Rubble, dust and shards are only for show, drawn on your screen from a reused pool with a fixed limit.
- **Falling pieces:** after a hit, check what still touches the ground through solid parts. Only a piece that lost its support falls. The rest never moves, so no more welding the whole building.
- **Big work is spread over several frames,** starting with the part you're looking at.

## 3. Moves that use walls
Every one needs a wall check (what's behind them, how far, what material) and a matched pair of animations first.
1. **Head into wall:** grab near a wall. Crack mark, dust, they slide down it.
2. **Kick into wall:** they hit flat on their back, crack, drop. Weak wall: they go through.
3. **Through the window:** same kick, but it's glass.
4. **Against a car:** head on the hood, or thrown onto the roof. Dents, alarm.
5. **Hold and drag along the wall:** later.

## 4. Effects
| Effect | When |
|---|---|
| **Hero landing:** cracked floor, dust ring, small chunks pop up. Three sizes, by fall speed | dropping out of flight |
| Cracks: one set for floors, walls and glass, that grow with more damage | every hard hit |
| Dust and rubble coloured like the wall | holes |
| Glass shards | windows |
| Camera kick, a tiny freeze on contact, controller rumble | scaled to the hit |
| **Blood:** small and stylized (a spray, a few drops, marks on the face), with a setting to turn it off | hard hits |

More realistic blood can push the game into a higher Roblox age rating. Check Roblox's current content rules before deciding how much. Sounds need your approval and must be licensed.

## 5. Cars
**Built:** Sedan, Taxi, Police, Hatchback, Pickup and Van in `ServerStorage.Cars`, made by `ServerStorage.CarKit`. Doors, hood, windows, lights, bumpers and wheels are separate pieces, each with a `Tough` value for how hard a hit knocks it off. Seats fit the sitting pose, and there are marked spots for a hero to grab.

Next for cars:
1. **Parked cars** in the lots and along the streets, with random paint.
2. **Damage:** dents, broken windows, doors off, a wreck.
3. **Lift, carry and throw** (needs animations), then thrown through buildings.
4. **Traffic:** NPCs drive the road grid, keep a gap, stop at crossings, brake for people, and flee when a fight starts. Only near you, a small number at a time.

## 6. NPCs that feel alive
You said they don't feel real yet. My first picks, before adding anything big:
1. **Eyes and heads** follow whoever is talking, walking past or flying over.
2. **No two alike:** different walking speeds, postures and idles, and not all starting together.
3. **Smooth starts, stops and turns** instead of snapping.
4. **Hurt people stay hurt:** the new arm, dizzy, crawl and wall-sit clips, and bystanders who help someone up.
5. **They react to damage:** run from falling walls, cough in dust, film the hole, stand around a wreck.

Do a 10-minute watch of the street first and list what looks fake, so we fix what you actually see.

## Order
Each step is playable on its own and backed up first.

| Step | What you can do at the end |
|---|---|
| 1. Hit system + strengths, on one test building | Throw a person: the window breaks, the wall cracks, the pillar holds |
| 2. Rubble, cracks and dust | Holes look and feel heavy |
| 3. New support check, no whole-building welds | Same hits without the hitch. Goal: under 8 ms of work per frame |
| 4. Hero landing (effect **done** 2026-12-22) | Drop from flight and crack the street |
| 5. Head into wall, kick into wall | The first wall combos |
| 6. Car damage and throwing | A car through a building |
| 7. Traffic | NPCs driving |
| 8. Blood and polish (low-poly blood **done** 2026-12-22) | Age rating check before publishing |

The NPC work (section 6) can go between any of these.

## Your calls
1. **Does damage stay?** Decided: it repairs once you have gone too far away. No clock needed.
2. **Can a whole building collapse?** Decided: no, never.
3. **Do you pay for damage?** Still open. My pick: yes, in reputation. Heroes who wreck the Row lose trust.
