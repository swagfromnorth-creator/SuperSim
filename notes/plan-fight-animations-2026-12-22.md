# Plan: redo the fight animations, group counters first (2026-12-22)

Your call: you don't like how people just wait to be hit in the double and triple counter. This is for the new fight (J).

**Built 2026-12-22 (steps 1 and 2):** Double A, plus the slap and stumble for everyone else (third attacker, or no room). Playtested in Studio: people stand still for 0.13 s at most. It ended up as 3 clips (`PairTurn`, `PairTurned`, `PairOops`) that work from any direction, because the scripts turn everybody. Slaps: `FlowSlapL`, `FlowSlapR`, `FlowSlapped`. Built by `ServerStorage.FlowMoves5`; numbers are `PAIR` and `PAST` in `FlowFight.Config`. Not uploaded yet. Next: you look at it, then doubles B and C.

## What's wrong today

Everyone you countered is locked in place with their punch slowed to 4% speed. You elbow the first one, then slide to each of the others and hit them.

| Who | Waits, if you press right away |
|---|---|
| 2nd person | about 1.0 s |
| 3rd person | about 1.5 s |

(Added up from the timings in `FlowFight.Config`. Your video at 3:24 shows about 1.3 s for the third person.)

**Also seen in your video** (`gameplay-review-2026-12-22.md`): attackers stand in one clump and hide each other, the "!" marks overlap, and the camera is far away. So the group counter also has to spread people out, and the camera moves in while it plays.

## The new version: one connected move

| Time from the catch | What happens |
|---|---|
| 0 to 0.12 s | You grab the first arm. Same as now. |
| 0.12 to 0.45 s | Time slows. You press counter for the others. Each press shows at once: you slap that punch aside and they stumble past you, off balance. Everyone moves to their place for the finish. |
| 0.45 s | The game counts who you answered and picks the move: single, double or triple. |
| 0.45 to about 1.4 s | One finish that hits everyone. |

The slow part is 0.26 s today. It gets longer only when others are swinging too.

**Rules**
- One press per attacker, like now. Anyone you don't counter still hits you.
- Nobody stands still for longer than 0.15 s. That is the test for "fixed".
- The move is picked by where they stand (in front, side, behind), and never the same one twice in a row.
- Press too late for the group move: you slap them aside and hit them quickly on their way past.
- Heavies still can't be countered.
- Each person counts 1 on the combo counter, at the moment they're hit.
- The last enemy still gets the slow motion.

## The moves

| | Move | Fits when |
|---|---|---|
| Double A | Pull the first one into the second one's punch, then drop the second | Second is in front or to the side |
| Double B | Bang their heads together | One on each side |
| Double C | Elbow the one in front, kick back into the one behind | One in front, one behind |
| Triple A | Swing the first one round by the arm into the other two | Room around you |
| Triple B | Duck so two hit each other, uppercut the third | Two on opposite sides |

**Clips:** 9 for the doubles (3 people each), 8 for the triples (4 people each), plus 3 shared ones: your slap to the left, your slap to the right, and their stumble past. **20 in total.**

## How it's made
- Each move is one choreography with a fixed spot for every person, all starting from the catch pose. People turn and step to their spot during the slow part, at most about 4 studs. Too far away: the game picks another move.
- Their feet step while they're moved, so nobody slides.
- Hits happen at markers in the clip, so sound, shake, damage and the counter stay together.
- No room (wall, car, fence): the slap and stumble, then quick hits. No freezing there either.
- If you get hit or someone leaves the fight halfway, everybody is let go cleanly.
- The Scene Viewer shows pairs today. It has to learn 3 and 4 people so you can judge the clips there.

## Build order
1. **Double A only**, in the Scene Viewer. You look at it.
2. Double A in the J fight, with the slap and stumble and the backup for no room. This alone removes the freezing for every group counter.
3. Doubles B and C.
4. Triples A and B.
5. The other fight animations you want redone (below).
6. Upload the new clips, after asking you.

**Checks at each step:** from 8 directions, near a wall, pressing early and late, with one person left unanswered, and while a Heavy is in the fight. Measure how long anyone stands still.

## The rest of the fight animations
You haven't said yet which others bother you. To choose from: the 12 strikes, the single counter (elbow and slam), dodges, grabs and throws, the 6 knockouts, wall finishers, the Heavy, getting hit, and the fighting stance. Best way: go through them in the Scene Viewer and give each one keep, fix or redo.

## Still to decide
- Can a group counter knock people out, or only put them on the floor? (Proposed: floor, so the knockout on R1 stays special.)
- Should the old combat in Episode 1 get a double counter? (Proposed: no. It's part of what the new fight gives you in Episode 2.)
