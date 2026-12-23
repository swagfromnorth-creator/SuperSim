# Plan: street combat, before the powers (2026-12-22)

Status: **steps 1 to 3 built and playtested in Studio (2026-12-22); step 4 is next.** The findings below describe the fight before step 1 and come from reading the code. Numbers are starting guesses to tune by playing.

## The idea in one line
You're a normal person in a real street fight: punches have a shoulder behind them, bodies react to where they were hit, people stumble, grab each other, get tired and go down hard.

**Two fights, two feelings.** The street fight (before powers) is clumsy, heavy and close. The new fight (after powers) is fast and flashy. The gap between them is what makes getting powers feel good, so the street fight should not borrow the flashy parts.

## Why it feels light now
| What I found | What it feels like |
|---|---|
| Not locked on, the punch button only has 2 punches, left and right. The jab, cross and hooks need lock-on | Robotic, the same swing over and over |
| Punches land 0.11-0.26 s after the button, with a tiny wind-up | No weight loading up, and you can't see one coming |
| You snap round to face people instantly. The step-in only works locked on | Sliding and teleporting instead of stepping |
| Your feet are locked until each punch is over (the old rule, **dropped 2026-12-22**), and only a press in its last 0.2 s carries on the combo | Stop, start, stop, start |
| Every hit pushes them the same 0.6 studs, sliding, for the same 0.45 s | A jab and an overhand do nearly the same thing |
| Reactions are fixed clips, and the basic punches pick one at random | The head can snap the wrong way for the punch |
| A knockout goes limp with the same small push every time | They fall like a dropped puppet, not like someone who got hit |
| Enemies only swap between the 2 basic punches, plus a tackle | Every enemy fights the same |
| Hits have a bright flash and rings (added today for all fights) | Too comic-book for a street fight |

**Already good, so it stays:** kicks, block, perfect block, dodge, counters, stagger and daze, tackles and floor fights, getting up, and the server deciding what hits.

## 1. Weight: your punches
- **Slower to load, fast to land.** Jab about 0.18 s, cross 0.28 s, hooks 0.32 s, overhand 0.45 s. Hips and shoulders start the punch and the fist comes last.
- **Punch on the move.** You keep walking, circling or backing up while you throw. Quick punches barely slow you. Big ones carry you forward with your weight.
- **The legs match the movement.** The punch drives the hips, arms and head, and the legs keep stepping underneath. Standing still, the legs drive the punch too. That avoids feet sliding across the floor, which is why the old rule existed.
- **Follow-through.** A clean hit stops at the body. A miss carries you past and leaves you open.
- **A real first combo without lock-on:** jab, cross, hook. Lock-on still gives you the choice by direction.

## 2. Fluid: one motion instead of separate ones
- A press at **any** point in a punch is remembered, and the next one starts from where the last one ended, not from the guard pose.
- You turn into people over about 0.1 s instead of snapping.
- Block or dodge can cut off the end of a punch, but never the punch itself. Swinging is a commitment.
- You drift and circle in a fight stance, and you can punch, block and dodge from it without stopping.
- Getting hit slows and shoves you, but only a stumble or a knockdown takes away control.

## 3. Real: bodies that react
This is the biggest change, and it's what gives GTA-type fights their feel.
- **Hits bend the body where they land.** On top of the normal clip, the head, shoulders or hips get knocked in the direction of the punch, by how hard it was. No two hits look the same, and it needs no uploads.
- **Three sizes of reaction:** flinch (they can still swing), stumble (real steps back), reel (off balance, open).
- **Surroundings count:** stumbling into a wall or car stops them with a thud. Tripping over a kerb or bench puts them down.
- **Falls keep the momentum.** A hook spins them, an uppercut lifts the chin and drops them back, a push kick folds them. The limp body takes the speed and direction of the hit, and tries to catch itself first.
- **Pain shows:** the hurt-arm and dizzy clips I made earlier, blood on the face, slower guard.

## 4. Enemies who fight like people
- They use the full move list, by type: **brawler** (wild hooks and overhands), **boxer** (jabs, blocks, counters), **grabber** (tackles, clinches).
- **You can see it coming:** the shoulder drops back before a big swing, long enough to block or dodge.
- They back off when hurt, look for an opening, and some give up or run.

## 5. Getting tired
Punching, dodging and blocking use the wind you already have for running. When you're tired, punches are slower and weaker and your hands drop. That replaces the fixed 0.8 s pause after 3 punches, which feels like a rule and not like a body.

## 6. Grab
Circle up close: collar grab, then knee, headbutt, shove, or throw to the floor. Near a wall, their head goes into it. It only cracks at first. As Episode 1 makes you stronger, the same move breaks more, up to heads through walls. It needs paired animations, so it comes last.

## 7. Look and sound
- No flash or rings before powers. Small sweat and dust puffs, less blood per punch, more on a big one.
- No full freeze on contact. A very short slowdown of the arm and the body instead, so it feels like hitting something solid.
- Camera: closer and lower in a fight, a small push with the punch, much less shake.
- Sounds: swing, smack and thud exist. Cloth, body blows, grunts and shoe scuffs would help most. **You approve those first,** and they must be licensed.

## Order
Each step is playable on its own and backed up first.

| Step | What you'll feel | New animations |
|---|---|---|
| 1. Fluid: remembered presses, smooth turn, moving while you punch, jab-cross-hook without lock-on | Fights flow | **Done.** 3 new punches, 3 matched reactions, 25 walking versions. Also done early from step 2: every strike has its own stagger, slowdown and shove (the new fight's tags) |
| 2. Bodies react: directional hits, three reaction sizes, falls with momentum | Every hit looks different | **Done.** 9 made (stumbles and reels by direction, gut fold, wall hit). Not done: tripping over things for the player, hurt-arm and dizzy clips, blood on the face |
| 3. Reloaded punches and kicks with real wind-up and follow-through | Weight | **Done.** 13 redone, jab, cross and hook retimed, misses overcommit |
| 4. Tired instead of the forced pause, and the realistic look | Fights slow down and get messy | 1 tired stance |
| 5. Enemy types, visible wind-ups, giving up | Enemies feel like people | few, they share yours |
| 6. Grab and wall hits | GTA-type scraps | about 10, in pairs |
| 7. Handover to powers | The new fight unlocks in Episode 2, with your heightened senses | none |

New or redone clips have to be uploaded (with your OK) before they show in the published game.

**First test:** step 1 with one enemy in the street. If it isn't clearly better than now, we change the plan before going further.

## Your calls
1. **Feet.** Decided 2026-12-22: the frozen-feet rule is gone.
2. **How long is a fight?** My pick: 4-7 clean hits to drop a normal person, with a rare one-punch knockout from a clean big hit.
3. **Can you lose?** My pick: yes. Two people at once should be hard, and three should make you think about running.
