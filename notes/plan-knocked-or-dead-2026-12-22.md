# Plan: knocked out or dead? (2026-12-22)

**Decided and built 2026-12-22 (your answers; they replace what is below):** no breathing or stirring clips. Knocking someone out flashes the screen yellow. Killing drains the colour and sound, and the body stays completely still. One kill never drops your level (the third can), and Too Far Gone also needs six. Accidental kills are fine. Later: holding to kill (grab, neck snap), and people dying when you fly into occupied buildings. Bystanders, faces and the pool are still only ideas.

You can kill NPCs in the open world now, and the "has died" text is gone. This is how you'd know the difference without text. Planning only, nothing here is built.

**Goal:** you know which one it is within a second, from the hit itself. A minute later you can still tell from across the street, just by looking at the body.

## How it works today
- **Knocked out:** health at 0. They lie there 12 s, then get up injured.
- **Dead:** you keep hitting someone who is already knocked out (about 50 more damage, so 3 stomps). They never get up.
- Both look the same on the floor. That's the problem.

## 1. The moment it happens

| | Knocked out | Dead |
|---|---|---|
| Body | Goes limp, then rolls a little or lifts a hand | One last jolt, then nothing moves |
| Screen | Like now: a short freeze, sometimes slow motion | Colour drains for about 1.5 s and everything goes quiet |
| Controller | One short thump | One long pulse that fades out |
| Sound | Hit and grunt, like now | The hit, then near silence. No grunt |

The dead version should feel bad, not like a reward: no slow motion, no gold, nothing on the combo counter.

## 2. The body afterwards

| | Knocked out | Dead |
|---|---|---|
| Movement | Chest rises and falls, a hand or foot moves now and then | Completely still |
| Face | Eyes shut, pained | Eyes open, blank |
| Floor | Nothing | A small low-poly pool that grows slowly, then stops (off with the "Blood" setting) |
| Later | Stirs at 9 s, up at 12 s | Stays |

Breathing against no movement at all is the main sign. It works from far away, with blood off and with sound off.

## 3. What people around you do

| | Knocked out | Dead |
|---|---|---|
| Bystanders | Watch, film, say something | Freeze for a moment, then run |
| Friends | Help them up | Kneel by the body |
| Your hero profile | A small change | A big change, and the mask turns if your level drops |

The 911 plan (`plan-police-2026-12-22.md`) can use the same difference later.

## 4. A warning before you kill
You should never kill someone by accident while mashing buttons.
- When someone is out cold, the first extra hit makes them curl up and raise a hand. That's the warning.
- The next hit that would kill needs the button **held** for about half a second. The camera moves closer while you hold. Let go and nothing happens.
- Only when you're not in a fight with someone else, so it never slows down a brawl. During a fight, hits on people who are out simply can't kill.

## Build order
1. Breathing against stillness, and the last jolt. This alone solves most of it.
2. The screen and controller moment.
3. The warning and the hold.
4. Bystanders.
5. Faces, together with the mood faces you already planned.
6. The pool.

Needs your OK first: any new sound, and uploading new clips. There's no new UI, so no mockup is needed.

## Still to decide
- Does one kill take you straight to Menace? It seemed to in your video at 2:08. (Proposed: no. One kill drops you a level, three make you Menace, unless it's someone from the story.)
- Do bodies stay? (Proposed: until you're about 200 studs away.)
- Is the hold in step 4 right, or should killing stay as quick as it is now?
