# Plan: hero profile, flying through people, controller feel (2026-12-22)

Status: **hero profile built and playtested in Studio 2026-12-22 (Shed for everyday changes). Flying through people and controller feel: plan only.** Mockup: `mockups\hero-profile.html`. All numbers are starting guesses. The idea of a behaviour rating comes from GTA 6's criminal profile; names, art and rules here are our own.

## 1. The hero profile
One hidden score, 0 to 100, for **what you really did**. It counts even if nobody saw. What people *think* you did stays separate (gossip and relationships, already built). The four endings need both: The Golden Lie is a bad profile with a good name.

You never see the number, only the title, the mask and how people treat you.

| Level | Title | Score | How the city treats you |
|---|---|---|---|
| 1 | **Lifeline** | 85+ | People point you to trouble, open doors and cover for you. Cops look away more. Least money. |
| 2 | **Guardian** | 65-84 | Friendly, small discounts, fewer 911 calls |
| 3 | **Wildcard** (start) | 40-64 | Nobody is sure about you |
| 4 | **Menace** | 15-39 | People back off, pay up and call 911. Villain jobs open, more money. |
| 5 | **Too Far Gone** | under 15, held | Locked for good. Most villain money. No friendly city. |

- **No flickering:** once you change level, you need 3 more points to change back.
- **Locking:** Menace never locks by itself. Drop under 15 and the mask starts cracking. Hurt innocent people on 3 more game days while you're there and it locks. You get a warning pop-up on each of them. Climbing back over 15 stops it.

### What moves it
| Down | Points | Up | Points |
|---|---|---|---|
| Hit someone who did nothing | -3 | Get someone out of danger | +8 |
| Knock them out | -6 | Stop a mugging or a fight | +6 |
| Stomp someone on the floor | -8 | Take down someone attacking others | +3 |
| Hurt inside a building you flew through | -4 each | Help someone up | +3 |
| Kill | -25 | Story choices | up to 15 either way |

- **Good people count double** when you hurt them (see section 2).
- **Self-defense and enemies cost nothing.** Going on after they're down does.
- **Making it right:** help up someone you hurt and you get half of it back.
- **No farming:** the same good deed again on the same day counts half, then a quarter.

### The pop-up
Plays when your level changes, once you're out of danger (never in the middle of a fight or a dive).
1. Your current mask appears at the top.
2. It shakes, then changes into the new one. You like **Shed** and **Turn** most (2026-12-22); one of them is for everyday changes:
   - **Shed** (suggested): worse, the old face falls off and shows what was under it; better, pieces fly up and build a new face.
   - **Turn:** a solid head spins and a different face looks back.
   - **Too Far Gone has its own** (about 6.5 s): the mask turns its back on you as the colour drains, silence, then it whips round, pieces of one side fall off for good and that eye goes out.
   - **Lifeline has its own** (about 6 s): the mask lifts and spins while gold pieces fly in and lock on, then its eyes open and the light breaks out.
3. The new title appears. About 4 seconds in total, no box and no narration.
4. The controller matches: a warm double pulse going up, a crack and a slow thud going down.

Hold **D-pad left** (free today; keyboard: P) for the full page: mask, title, the five levels, your latest deeds, and what people say about you.

## 2. Flying through buildings with people in them
### Who counts
| Kind | Who | Profile |
|---|---|---|
| Good | Nurses, doctors, Rosa, June, Ada, your friends, about 15% of the city | Down, double |
| Regular | Everyone else | Down |
| Bad | Attackers, Halvard's crew, gangs, mutants | Nothing |

If bad and innocent people share a building, only the innocent ones count.

### What happens
1. **You break the first wall.** The server works out which building it is and lists everybody inside.
2. **Each wall you break,** it checks the line you flew:

| Where they are | What happens to them |
|---|---|
| In your path (about 4.5 studs) | Thrown along with you, knocked out, then injured |
| By a hole (about 9 studs) | Hit by rubble: knocked down, then holding an arm, dizzy or crawling |
| Elsewhere in the building | Duck, scream, run out |

3. **1.5 seconds after you leave,** it adds everything up **once**, whatever the number of walls. One flight can cost at most 20 points, so one mistake is never worth more than one level.
4. **The rest of the city reacts:** those people remember you, their friends hear about it, and 911 calls come in (when police are built).

**Nobody dies from a fly-through.** That keeps your rule that people die only at major story moments.

### Making it fair
You have to be able to know people are in there:
- Silhouettes in lit windows, and shouting as you get close.
- Heightened senses (Ep 2) show people through walls.
- An empty building costs no profile points. The people who own it are still angry.

### What the game needs first
- **Most of the 63 lots are empty shells.** Only places set up as interiors have people. Plan: when you fly towards a building, put 2 to 6 of the city's 300 people inside, out of sight.
- **Interiors fill when you're 80 studs from the door.** Boosting covers that in 0.7 seconds, so the distance has to grow with speed.
- Each building needs one marked volume, so "inside" is certain.
- Injured clips exist (`HurtArmIdle`, `HurtCrawl`, `DizzyWalk`, `HelpUp`) but the game doesn't use them yet.

## 3. Controller feel
### Today
Vibration is one flat buzz, copied in three scripts (`Haptics`, `FlowFight`, `FightBody`). Flying, walls, landings, slow motion, doors and jobs have none.

### What Roblox allows
- Yes: vibration with a shaped strength over time, looped or not.
- Not found in Roblox's documentation: adaptive triggers, the light bar, the pad's speaker.
- Left and right motors can't be told apart on PC, so nothing important may depend on it.

### One vibration system
`ReplicatedStorage.Rumble` replaces all three copies. Big hits push small ones aside, a steady hum sits underneath, and it stops in menus or when you put the pad down.

| Moment | Feel |
|---|---|
| Jab / heavy punch | A tick / a thump with a short tail |
| Knockout in slow motion | Builds as time slows, silence, then one deep hit |
| Perfect counter or close dodge | Two sharp ticks |
| Low health | Heartbeat in time with the sound |
| Taking off | Rises, then a kick |
| Flying | Faint wind that grows with speed; trembles before the burst |
| Air burst | One big hit, then almost nothing: you're through it |
| Wall | By material: glass crackles, wood snaps, brick is long and rough |
| **Hitting a person while flying** | A dull, heavy thud, unlike any wall. You should know. |
| Landing | Three sizes, like the effects |
| Profile up / down | Warm double pulse / crack and slow thud |

### Better controls
1. **Settings:** vibration off, low or full; stick sensitivity; inverted look; dead zone. Saved.
2. **Camera stick:** slow near the middle, fast at the edge.
3. **Soft targeting:** the camera slows slightly over whoever you'd hit. Can be turned off.
4. **Hold or press** for run and boost.
5. **Unplugged pad** pauses the game. Button hints switch as soon as you touch the other device.
6. **Test list on a real pad:** every "not tried on a real pad" item in the recap, one page to tick off.

F2 gets `rumble <name>` so you can feel each one, and `profile <0-100>`.

## Order
| Step | You can do at the end |
|---|---|
| 1. Vibration system | Feel every hit, wall and landing on your pad |
| 2. Profile: score, saving, pop-up, page | Do good or bad and see the mask change |
| 3. People inside buildings, and the fly-through count | Fly through a full building and see who you hurt |
| 4. Controller settings | Set it up how you like it |
| 5. The city reacts: prices, jobs, talk, 911 | Feel your title without opening the page |

## Your calls
1. **Does Too Far Gone lock for good?** Decided 2026-12-22: yes, and it closes the hero endings. Three warnings first (proposed). Still to work out: which of the four endings stay open.
2. **Names and the mask look** in the mockup.
3. **Loyalty** already exists in code (how much your side trusts you) but nothing uses it. My pick: leave it for story factions and keep the profile separate.
