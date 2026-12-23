# Plan: NPC variety and more fighting back (2026-12-22)

Status: **plan only, nothing built.** Your calls: tons more variety, a lot more NPCs who fight back.

## Today (read from the scripts, not playtested)
- Fighters throw only `StreetJab` and `StreetCross`, plus a tackle if brave.
- Hit someone healthy and about 7 in 10 already fight back (worked out from `Brains`, before their fear of you).
- They turn to running as they lose health, and give up after 8 s with no hit landed or 40 studs.
- Strangers never join. Only friends of the victim do, three attackers at most.
- They chase at 15; you walk at 16.

`Combat.citizenPunch` takes any strike by name, so most new attacks are a choice made in `Brains`. To check per strike: it hits the player correctly and the citizen closes to the right distance.

## Fighter types
Each person gets one for life, from their number, job, age and look.

| Type | Share (guess) | How they fight |
|---|---|---|
| Brawler | 20% | Hooks, haymaker, headbutt; walks you down, rarely blocks |
| Boxer (gym people first) | 15% | Guard up, jab-cross-hook, steps out after |
| Street fighter | 15% | Low kick, knee, elbow, body shot |
| Grappler (big people) | 10% | Tackles, holds, ground fight |
| Scrapper | 20% | Wild single swings, misses often, gives up early |
| Protector | 5% | Jumps in for strangers, blocks your path |
| Runner | 15% | Runs, calls for help (later: calls police) |

## More people fighting
1. Strangers can join: protectors always, brawlers if you hit someone weak or keep going.
2. Attacker limit from 3 to 5. They still take turns.
3. Fighters stay in longer before running.
4. Chase speed above 16, varying by person.
5. Runners can come back with a friend.

## Variety
- **Openers:** shove, shout, square up, crack knuckles, or swing with no warning.
- **Mid-fight:** taunt, back off to breathe, circle, help a friend up.
- **Endings:** walk off, limp away, surrender, gloat.
- **Lines:** by type and by how they feel about you.
- **Memory:** someone you beat may start it next time they see you, or bring friends.
- Later: weapons from the street (bottle, chair, pipe).

## Build order (each one playable)
1. Fighter types choosing among the strikes that already exist.
2. Strangers joining, attacker limit, chase speed.
3. Openers, taunts and endings (new animations).
4. Grudges that come back.
5. Weapons.

## Notes
- New and `Move` street clips are not uploaded yet, so a published game would not show them properly.
- Touches `Brains` and `Combat`, the same files as street combat and police: one chat at a time.
- Test a five-on-one for frame rate and crowding.
