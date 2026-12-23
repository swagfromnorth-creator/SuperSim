# Plan: bigger free-flow fights and enemies (2026-12-22)

Your call: use Batman: Arkham Knight as the reference. We borrow how fights work (rhythm, counters, enemy types that need different answers), never names, characters, moves or looks.

Step 1 is built in the J test fight (see RECAP.md for what was checked). The rest is a proposal.

## What makes that kind of fight work, and what we have

| Idea | Before today | Plan |
|---|---|---|
| Hits flow from person to person | Yes, 3 strikes | 12 strikes, never the same twice in a row (step 1) |
| Good timing beats mashing | No | Press as a hit lands: next one is faster and harder (step 1) |
| A long streak pays off | Only a counter | Faster strikes, then a one-hit knockout at 8 (step 1) |
| Enemies that need a different answer | All the same | Types (step 1, then 3) |
| Several attack at once | One at a time | Two or three together (step 1) |
| The group feels alive | They circle | Taunts (step 1), then helping friends up, losing their nerve |
| Fighting with the place | No | Walls, tables, cars (step 4) |

## Enemy types

| Type | What they do | Your answer | Step |
|---|---|---|---|
| Regular | Swings you can catch | Anything | 1 |
| Blocker | Guards from the front; your punches bounce off | Guard-breaking kick, or catch their swing | 1 |
| Heavy | Bigger, shrugs off punches; swing can't be caught (red warning) | Dodge it or kick them, then hit while they're open | 1 |
| Knife | Fast slashes that can't be caught | Dodge back, several in a row | 3 |
| Bat or pipe | Long reach | Catch it and take the weapon | 3 |
| Tackler | Charges from outside the circle | Dodge sideways | 3 |
| Thrower | Bottles and bins from far away | Catch and throw back | 3 |
| Leader | Gets the others up, makes them braver | Take out first | 3 |

Ep 2 enemies stay human. The mutants reuse this later: Husk = heavy, Skitter = dodger, Howler = leader that has to be interrupted.

## Several at once, one counter each (your call, 2026-12-22; built in step 1)
Two or three swing at the same moment with the same counter timing. Press counter once per attacker before the swing lands: the first gets the full counter, the rest are held where they are and hit one after the other. Anyone you didn't answer still hits you. Group swings are 0.1 s longer per extra attacker. Heavies only attack alone.

## Grabs on Circle (built 2026-12-22 in the test fight; RECAP.md has what it does now, below is the original plan)
The grab becomes the heavy centre of the fight. It takes the place that the cape stun has in Arkham Knight (Circle opens people up), but ours is hands on: you take hold of someone, and the stick plus a button picks the move.

**What the references do** (GTA 6 from one fan guide read in full and search summaries of others, not Rockstar; the guides disagree on some inputs):
- Arkham Knight: Circle stuns everyone right in front; some enemies shrug off punches but not this; three quick ones on one person stun much longer; a stun opens up a fast beating.
- GTA 6: hold a grab button, then stick direction + attack picks the move; tapping and holding attack differ; front and rear grabs have their own moves; pressing grab again with a direction throws them, and the throw changes near walls, railings and water; a kick that doubles someone over leads into its own grab; some moves need a weakened target; tapping continues on the floor.

**Ours:**
1. **Circle, tap:** lunge and grab, up to about 8 studs. Opens Blockers. Heavies need two or three before the hold takes.
2. **While holding (about 2.5 s, then they break loose):** you can walk, slowly, dragging them. They are between you and the others: someone else's swing hits them instead.
3. **Square + stick** (relative to the person you hold):

| Stick | Tap Square | Hold Square (weightier, slower) |
|---|---|---|
| None | Short body shots, up to 3 | Headbutt |
| Forward | Knee to the belly | Drive them back into whatever is behind |
| Back | Pull into an elbow | Lift and slam (uses `BodySlam`) |
| Left / right | Swing them round and hook | Hip throw to that side, into other enemies |

4. **Circle again + stick:** throw them that way. Hits others like bowling pins. Near a wall, table, railing or car it becomes a move with that thing.
5. **Behind them** (after a dodge, or by swinging them round): choke, back slam, knee to the back.
6. **Triangle while holding:** counter the others without letting go (kick the attacker, or turn your hostage into it).
7. **Combos into a grab:** guard-breaking kick, body shot or uppercut, then Circle = its own faster start. **Out of a grab:** any throw or slam leads straight into the next strike, and the streak carries on.
8. **Strength:** at Ep 1 you throw people a few studs; with more Strength one-handed lifts, through windows, heads through walls (already planned). Hard throws can kill, as decided.

**Size:** 9 grab moves to start with (the table plus one throw), as matched pairs: about 18 clips, plus holding, dragging and breaking loose (6 clips). Existing `Grab`, `GrabHold`, `Held`, `BodySlam`, `BodySlammed`, `Headbutt` and `Knee` can be reused or redone heavier. Rear and wall moves are a second batch.

**The kick** moved to L1 / C (2026-12-22). Not built from this list: walking while holding, using them as a shield, holding Square, Triangle while holding, moves with tables, railings and cars.

**Decided (your calls, 2026-12-22):**
- Tap Circle to grab.
- The others try to help the person you hold, but only if they are teammates (`FlowBarge`; it knocks you off them unless you counter or finish first).
- A grab has to be a strong way to take people out when used well.
- Throws hand over to the ragdoll at the clip's `Release` marker. More throw power lifts them off the ground.
- Dragging someone along and throwing them is a separate move, made later (the walking clip `GrabDrag` exists).

**What a grab is for (proposed):** it is the answer to people punches don't work on. It ignores guards, does big damage without needing a streak, and turns one person into a weapon against the rest. The price: you are slower, and their friends come for you.

**Clips made (`ServerStorage.FlowMoves3`):** gut punch, knee, hook (keep hold); headbutt, elbow drop, hip throw (put them down); sling throw, overhead hurl; suplex from behind; drag, broken loose, a friend's shoulder charge. `BodySlam` stays the lift and slam.

**Still to decide:** should the old combat (Ep 1) get the same grab menu? (Proposed: yes, fewer moves; it's the same hands.)
## Build order (each one playable)
1. **Test fight:** 12 strikes, timed hits, streak and knockout, guard-breaking kick, Blocker and Heavy, attacks in pairs, taunts, waves that get harder.
   **Grabs** (section above) come next if you say yes: moves first in the Scene Viewer, then in the test fight.
2. **Real people:** the new fight works on the actual citizens and gangs in the city, not on test copies. This is the big one: free flow has its own copies, health and rules, and has to use the street fight's (alive, knocked, dead; reactions; walls; loot).
3. **More enemies:** knife, bat, tackler, thrower, leader. Needs weapon models and about 12 new clips.
4. **The place:** finishers against walls, tables, railings and cars; needs paired clips.
5. **Two-person moves:** catching two at once with its own animation (today they're hit one after the other). Plan: `plan-fight-animations-2026-12-22.md`.
6. **Ep 2 lock:** free flow unlocks with heightened senses, and the senses meter from `plan-old-combat-2026-12-22.md`.

Real on-screen warnings and the streak counter wait for the new UI look (mockup first). The test uses plain labels.

## Goes with
- `plan-npc-variety-2026-12-22.md`: fighter types for ordinary citizens in the old combat. When step 2 is done, one list of types should serve both.
