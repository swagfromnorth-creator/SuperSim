# Plan: the new cloud system (2026-12-22)

Your plan, with how each part would be made. Planning only, nothing built from this yet. It replaces section 5 of `plan-destruction-clouds-faces-2026-12-22.md`.

**Goal:** clouds are a major part of flying: formations you recognize, that react to you as if they were really there.

**Starting point:** your cloud bank (`CloudBankShowcase` V2, near 0, 285, 0) with layered billows, soft edges, pushing aside, recovery, vapor ribbons and boost rings. Around it, the 26 older low-poly clouds (`ReplicatedStorage.Clouds`).

**Seen in your video** (`gameplay-review-2026-12-22.md`): from a distance the bank looks great. Up close the big puffs look like faceted balls, your shadow on them is too sharp, and the older clouds look hard and blue next to it. The bank's code hasn't been reviewed yet (Studio was closed).

## 1. Cloud types and heights

| Type | Look | Height in studs (proposed) |
|---|---|---|
| Low clouds | Occasional, near rooftops | 100 to 160 |
| Fair-weather | Puffy, rounded, flat bottoms | 230 to 330 |
| Cloud banks | Wide, cover whole sections of sky | 260 to 340 |
| Towering | Huge columns to fly around | 220 to 600 |
| Storm | Dark underside, dense, dramatic outline | 250 to 550 |
| Wisps | Thin scattered strands | 450 and up |

Climbing then goes: rooftops, open air, the main cloud layer, above the clouds, thin wisps. Heights depend on the tallest building and how high you can fly; check both first.

## 2. Reacting to flight

You cruise at about 40 studs/s and boost to 110.

| | Slow | Fast | Boost |
|---|---|---|---|
| Opening | Mist parts around you | A tunnel along your path | A bigger opening |
| Surface | Shifts slightly | Edges curl outward | A ripple runs through nearby shapes |
| Behind you | Small wisps | Wake that lingers briefly | Dramatic trail |
| View | Clear | Light haze | Briefly hidden |

It should build up smoothly with speed, not switch between three modes.

## 3. Reforming

**How:** the cloud's shape never changes in memory. Your path is remembered as a list of short stretches, each with a width and a time. Every puff's place is its original spot plus the push from all stretches near it, and each push fades with time.

That gives your list almost for free:
- It always returns to exactly the original shape.
- Several passes add up naturally, with a limit so puffs don't fly off.
- Wisps drift back first, big sections last.
- 8 s for a slow pass, up to 25 s for a boosted one.
- Staying inside keeps the hole open around you.

## 4. Depth inside

- Dense middle, thin edges: how much you can see depends on how deep you are.
- Bright tops, cooler and darker undersides.
- Leaving a dense cloud: a short clearing effect.
- **Safety:** at boost speed your view is never hidden for more than about 1 second, and low clouds never hide a building you could hit.
- Uses the same screen effects as concussion, low health and slow motion, so they must take turns, not fight. Concussion and low health win.

## 5. A living sky

- Formations drift slowly, faster higher up, all in roughly the same direction.
- They stay in an area of their own, so a landmark cloud is still there later in the flight.
- Forming and fading takes minutes, and never happens close to you.
- Colours follow the clock. Day/night lighting isn't built (`plan-day-night-2026-12-22.md`), so clouds read the sun's direction and colour and will follow it by themselves once it is.
- Storm clouds are only looks for now: no rain, lightning or thunder (sounds need your OK).

## 6. Build order

**Changed 2026-12-22 (your call): effects first.** The clouds themselves don't have to look good yet; how they react does. Clouds come after the fights.

0. **Review your bank** in Studio: from the street, a rooftop, inside, and at full speed. Save pictures. Keep what works.
1. **Find why fast flying is slow.** In your video boosting dropped to 22 to 41 frames per second, also away from clouds. Otherwise the new effects get the blame.
2. **Flight interaction**, on your bank as it is: opening, curling edges, ripple, wake.
3. **Recovery:** repeated and crossing passes.
4. **Inside:** a white vignette around your screen (below), mist, visibility, clearing effect. You try it and approve the effects.
5. **Looks:** three excellent formations (your bank, a towering cloud, a group of puffy ones), depth and sunlight. You approve the look.
6. **World coverage:** heights, drift, all six types. The 26 older clouds go when this is better.
7. **Quality check:** street, rooftops, full speed.
8. **Optimization** without changing the approved look.

**The white vignette (your idea):**
- Soft white closes in from the edges of the screen when you enter a cloud. The deeper you are, the further in it comes; the middle always stays clear enough to steer.
- It moves a little, with wisps streaking outward when you're fast, so it looks like vapor and not like a filter.
- Leaving a cloud: it's blown off the edges in about half a second.
- Concussion, low health and slow motion win: while one of those shows, the white fades down.
- It counts towards the safety rule in section 4 (view never hidden for more than about 1 second at boost speed).
## How to keep it fast
- **Near** (about 250 studs): all puffs, soft edges, reacts to you.
- **Middle:** fewer, bigger puffs, no reactions.
- **Far:** a few large shapes that only drift.
- Only puffs near your path move. A cloud nobody touched costs almost nothing.
- Everything is only on the player's screen, with a hard limit on pieces.
- A "Clouds: full / light" setting if weaker devices need it.

## Done when
- You can name at least three clouds you'd use as landmarks.
- Three crossing passes leave three openings that close without a jump.
- No puff pops in or out while you look at it.
- The frame rate drops by no more than about 10% compared to no clouds (proposed).

## Still to decide
- Should storm clouds follow the story (for example gathering over the Row in Episodes 4 and 5) or just appear at random? (Proposed: story.)
- Can people on the street see the hole you made? It's a singleplayer game, so this only means NPCs looking up and pointing. (Proposed: later.)
