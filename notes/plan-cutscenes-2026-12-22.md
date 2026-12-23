# Plan: cutscenes (2026-12-22)

Plan only, nothing built. The style below is a proposal until you say yes.

**Your goal:** never cheap. Fluid camera, fluid and reactive animation, an art style of its own, something people don't expect on Roblox. Low poly is the limit, so it has to look like a choice.

**Your direction (2026-12-22, second message):** think bigger. We can't win on detailed maps or realistic effects, so everything we do have has to **pop**: fluid animation, real cinematography, colour, and later the lighting.

- **Scenes are scripted. Nothing has to come from the game.** If a shot needs its own model, broken wall, prop, face, animation or whole room, we make it for that shot only, and it only has to look right from that camera.
- **Use what our game is good at as the spectacle:** buildings coming apart, cars thrown through them, flying through clouds, people sent through walls.
- **Ambitious first, then honest.** We try the big version. What doesn't work or doesn't look good gets changed, not hidden.
- Same idea for the UI: it moves, reacts and is fun to look at.

## Why the NBO ones felt slow and cheap
From your comments and the notes in the old chats:

| Problem | What we do instead |
|---|---|
| The camera drifted between points and had no reason to move | Every shot has one job, and the camera moves because something happens |
| The fight reused the game's own attack clips, one after the other | Scene clips are made for that shot and that camera angle |
| Recycled game effects | Effects are made for the scene, few and big |
| Slow motion only stretched time | Slow motion needs a wind-up before it and a hard hit after it |
| The place's normal light was used, or barely changed | Each scene has its own light |
| Everything was built, then shown to you at the end | You see it at every stage, starting with rough boards |

The big one: detail was added before the shots worked. If a shot is boring with grey boxes, effects won't save it.

## The style: "hard light, big shapes"
Low poly looks cheap when it is evenly lit and shown up close. It looks designed when it is about silhouette, light and colour.

1. **One strong light per shot.** Deep shadow, a bright rim on the character. Never flat daylight.
2. **Two colours per scene.** One for the world, one for the thing that matters. The leak has its own colour, and you only see it when it matters.
3. **Silhouettes first.** You can tell what is happening from the outline alone.
4. **Big against small.** A tiny you against a huge hole, drill rig or mutant.
5. **Close-ups on hands, feet and objects.** Block faces can't carry a long close-up. A hand crushing a doorknob can. Faces get about a second, for one change of expression.
6. **Something close to the lens.** Fence, pipe, dust or a shoulder in the foreground gives depth.
7. **Breaking things is our spectacle.** Real walls, glass and floors come apart, using the destruction we already have.

## The camera
- It has weight: it starts late, overshoots a little and settles.
- It reacts: a hit kicks it, a fall drags it down, a blast pushes it back.
- It is never still and never drifts for no reason. A slow push only when tension is building.
- Shots last 1 to 3 seconds in action, up to 5 in quiet moments.
- Cut in the middle of a movement, not after it.
- Wide lens close up for power, long lens for tension.
- **No cut into or out of a scene when we can help it:** the game camera flies into the first shot, and the last shot becomes the game camera again.

## The animation
- Every move: wind-up, fast action, overshoot, settle. The fast part takes only a few frames.
- Hips lead, then chest, then arms and head. Never the whole body at once.
- Held poses are never frozen: breathing, weight shifts, hands.
- Everyone in shot reacts, not only the person acting.
- Made for the camera: a pose only has to look right from that angle.
- Fluid all the way through. On the biggest hits, one or two held frames for punch.

## Fight scenes
You play the fights. A cutscene does what you can't: the entrance, one huge exchange, the finish. No fixed time limit any more (it was 6 seconds). The rule is **one big idea per beat**: a scene can have several beats, as long as each one shows something new (through the wall, the car, the drop from the sky). A beat that only repeats punches goes. Long hand-to-hand choreography is still the hardest thing to make look good, so big actions carry these scenes, not many small ones.

## Three sizes
| Size | Length | Example |
|---|---|---|
| **Moment** | 2 to 5 s, no black bars, goes straight back to play | The doorknob crumples |
| **Scene** | 10 to 25 s | The light |
| **Talk** | You stay in control, the camera frames both people | Rosa, Marcus, June |

## Episode 1 (under a minute in total)
The script has one cutscene today. I'd add three short ones.

| What | Size | The idea |
|---|---|---|
| **The light** | Scene, 18 s | The floor goes, you fall, everything changes |
| **The doorknob** | Moment, 3 s | Close on your hand. A normal turn. Metal folds like paper. Hold on your fingers |
| **Dez sweeps the shelf** | Moment, 4 s | Low camera on the floor as the jars land around it, Dez's boots behind |
| **The rumble** (ending) | Moment, 8 s | Windows shake down the whole Row, one by one towards you, then the title |

### Test scene: "The light", shot by shot
| Time | Shot | Camera |
|---|---|---|
| 0:00 | Your boot. A crack runs under it and past it | On the floor, starts as the game camera dropping down |
| 0:02 | You look down, then at Dez. You shove Dez clear | Whips with the shove |
| 0:04 | Silence. The floor hangs for half a second, then drops | From straight above, you in the middle of the cracks |
| 0:05 | You fall, slabs falling with you, light below | Falls with you and slowly rolls |
| 0:09 | You hit a ledge. Dust. Light creeps over your hand | Hand close up, everything else dark |
| 0:12 | From far away: you, tiny, over the glowing source | Very wide, still for the first time |
| 0:14 | The beam breaks loose above. Your eyes open | Fast push to your face |
| 0:15 | The beam comes at the lens. The light floods in | It hits the camera |
| 0:16 | White, then black. One heartbeat | |
| 0:18 | Birds. Your ceiling. You're in control | The eyes open as the game camera |

The place exists already: `HalvardSite` has `CrackedFloor`, `Beam`, the pit and the glowing source, all made to move. It uses your own character's look.

## How we make each one
You say yes or no after every step, so nothing goes far in the wrong direction.

1. **Boards:** one simple drawing per shot, with timing.
2. **Grey version:** real camera and timing, stand-in poses, no effects. **It has to be exciting here already.**
3. **Animation:** clips made for each shot.
4. **Light and effects.**
5. **Sound and rumble:** ask before adding any sound. Rumble comes from the same timeline, so it's on time.
6. **Final look in motion**, on your controller.

## What has to be built
- **One cutscene player:** a timeline for camera, clips, lights, effects, slow motion, sound and rumble. It hides the HUD, turns the controls off, quiets the city, puts everything back if anything fails, and can be skipped by holding Circle.
- **A camera track in the Scene Viewer**, so you can scrub through a scene in Studio without playing the game.
- It uses what we have: `SlowMo`, `Effects`, `Rumble`, `Concussion`, `Walls`, the story cast and the map markers.
- It runs on the player's side only, because the game is singleplayer.

## Order
1. Player plus the grey version of "The light".
2. Finish "The light" completely. It sets the bar for everything after it.
3. The three moments.
4. Later episodes use the same player and rules.

## Examples from you
Two or three clips are enough, any game, film or Roblox scene, 10 to 30 seconds each. Best as video files, because I look at them frame by frame. For each one, say **what** you like: camera, light, animation or pace. We copy the technique, never the scene.

## Still to decide
- The style above: yes, no, or what to change.
- The three extra moments in Episode 1.
- Black bars in Scenes (proposed: yes, thin ones; none in Moments).
