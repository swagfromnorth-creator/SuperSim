# Plan: police and 911 (2026-12-22)

Status: **plan only, nothing built.** Numbers are starting guesses. "Your call" marks what you have decided; the rest is proposed.

## Decided (your calls)
- A witness calls 911. You can try to talk them down (it might fail), hit them or scare them. Hitting or scaring adds to your wanted level if someone else sees.
- People you have a good relationship with don't call.
- One police department.
- Sometimes a cop can't be talked down. Cops shoot, and chase on foot or by car.
- Halvard can come after the police (later).
- Explosions are planned after this, as effects, tested first on cars and car health.

## Wanted level (hidden, 0-100)
Shown through sirens, radio chatter and how people look at you. No meter.
Name it `Wanted` in code: "heat" already means fight intensity (`FightHeat`).

| Seen | Adds |
|---|---|
| Self-defense | 5 |
| Shove, breaking property | 10 |
| Excessive force, threatening a caller | 15 |
| Unprovoked attack, hitting a caller | 30 |
| Attacking someone down or running | 35 |
| Attacking an officer | 40 |

It drains when no officer has seen you for a while.

## The 911 call
1. A witness sees it (the Incidents system already does noticing).
2. Good relationship: no call.
3. They back off and take out a phone (the Phone animation exists). About 6 seconds.
4. Stop it: **L2 talk** (chance from wanted level, your reputation, their mood), **hit**, or **scare**.
5. The call lands. Police head to where you were last seen.

## Officers
| Wanted | Response | Weapons |
|---|---|---|
| 1-24 | Maybe one walks past | None out |
| 25 | One officer questions you (L2) | Holstered |
| 50 | Two or three, on foot and by car | Drawn, shouting; shoot if you attack |
| 75+ | More cars | Shoot on sight |

Using a power on a person or attacking an officer makes them shoot at any level.
**Talking a cop down:** works best at 25. Fails for certain after you hit an officer.
**Arrest:** when you're down, or if you give up (stand still, hold L2). Costs money and time; you walk out of the station. You never die, and officers are only ever knocked out.

## What has to be made
| Part | Needs |
|---|---|
| Witness caller | Call logic, L2 answers, interrupted-call reaction |
| Officers | Model (copy of Whitlock, a few faces), patrol, run, climb round obstacles |
| Arrest | Aim, order, cuff and led-away animations (paired) |
| Gun | Low-poly model; holster, draw, aim, shoot, reload, pistol-whip animations |
| Shooting | Hit check, wall check, misses, flash and tracer in Effects, your hit reactions, Toughness lowers damage |
| Sounds | Gunshot, siren, radio: licensed Pro Sound Effects only, pick list first |
| Police car | Seats (it has none yet), driving on the road grid, doors, getting in and out, lights, chasing |
| Station | A building, spawn point, release spot |
| Saving | Wanted level and arrest record |

## Build order (each one playable)
1. Wanted level and the 911 call, with a test readout in Studio.
2. One officer arrives on foot and questions you.
3. Foot chase, arrest, release at the station.
4. Guns: animations first, then shooting.
5. Police car drives to the call; officers get out.
6. Car chases.
7. Later: more NPC reactions, then Halvard (nets, batons), then explosions and car health.

## Still to decide
- Where the station goes (proposed: the edge of Old Town).
- Can Sam Whitlock be the officer who sometimes lets you off? (Proposed: yes.)
