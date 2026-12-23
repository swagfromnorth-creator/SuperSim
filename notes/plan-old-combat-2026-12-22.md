# Plan: harder old combat, counters, and when each style is used (2026-12-22)

Status: **plan only, nothing built.** Your calls: Ep 1 old combat, Ep 2 unlocks free flow; old combat gets harder, NPCs smarter, with counters that have no popups. The rest is proposed.

## Today
- NPCs in the world are citizens only. Free flow fights 4 test copies, apart from the real combat.
- Citizens throw only `StreetJab` and `StreetCross`, every 0.8-1.6 s.
- Hitting a citizen cancels their swing, so steady punching shuts them down.
- With fists up they block 60% of hits, none while staggered or swinging.
- You already have a perfect block (raised within 0.2 s: next attack 1.5x, unblockable) and a counter after dodging through a hit.

## When to use which (proposed)
- Old combat is the base, all game.
- From Ep 2, free flow is a short **senses** state. Clean blocks, dodges and counters in old combat fill it; you choose when to trigger it; getting hit drains it.
- Heavy enemies (and later the Brute) can't be flowed: you have to grab, slam and counter them.
- Police or witnesses seeing free flow counts as seeing a power.

So old combat earns free flow, and free flow is for crowds.

## Counters without popups
You read the body: a clear wind-up (0.4-0.6 s for NPC swings), a grunt later when sounds are approved.

| They do | You answer | What happens |
|---|---|---|
| Punch | Block just before it lands | Catch it, then punch or grab for the follow-up |
| Haymaker | Dodge | They overshoot; free hit on their back |
| Kick | Block just before it lands | Catch the leg: trip or shove |
| Grab or tackle (block fails) | Hit first, or dodge | Stuffed, or they stumble past |
| Anything, too early | | Your guard is open to a feint |

## Smarter NPCs
1. Can't be stun-locked: after two or three hits they cover up, shove or break away.
2. Block and dodge by skill; punish your misses.
3. Surround you; attackers come from the side and behind.
4. Grab you if you sit behind your guard.
5. Feint (skilled ones only).
6. Difficulty by person: most are poor fighters, a few are dangerous (fighter types in the NPC plan).

## Build order (each one playable)
1. Readable wind-ups and no stun-lock.
2. Punch counter, with its paired animations.
3. Fighter types (NPC variety plan).
4. Kick, haymaker and grab counters.
5. Surrounding, feints.
6. Senses meter and the Ep 2 lock on free flow.
