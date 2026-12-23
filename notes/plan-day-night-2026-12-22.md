# Plan: day/night cycle and lighting (2026-12-22)

Status: **plan only, nothing built.** Everything here is proposed.

## Today (read from Studio)
- `Server.Clock` already moves time: 1 game hour = 60 s, a day = 24 min, starts at 11:00. `Markers.isOpen` uses it for opening hours.
- Only the sun moves. No script changes colour, fog, brightness or lamps by time.
- Lighting has Sky, Atmosphere, Bloom, SunRays, DepthOfField. Latitude 75.
- 41 lights in the whole place and 77 neon parts. No streetlight system found.
- Not checked: how night looks (a playtest was running), and the Lighting technology setting.

## The looks
A client script (`LightingDirector`) blends between these by the hour.

| Time | Look |
|---|---|
| 05:00-07:00 Dawn | Pink to pale gold, low fog, lamps switching off |
| 07:00-17:00 Day | Clear, warm, long soft shadows |
| 17:00-20:00 Evening | Deep orange, windows and signs coming on |
| 20:00-23:00 Night | Blue shadows, warm pools under lamps |
| 23:00-05:00 Late night | Darker, more fog, few windows, eerie |

Night stays readable: you can always see who you're fighting.

## Lights
- Streetlights along Old Town sidewalks, some flickering, breakable.
- Windows: a share of them glow warm, changing through the night.
- Signs: diner, shop, gym, pawn shop light up when open.
- Halvard: cold white floodlights, so their places look different from the Row.
- Only lights near the player cast shadows (performance).

## Story control
- A scene can set the hour and a mood, then hand back to the clock.
- Episode 1: eerie late night (shortcut), morning (doorknob), afternoon (free time), night (Dez's crew), morning (Whitlock).
- Sleeping skips to morning.

## Gameplay (later)
- Darkness shortens how far witnesses see.
- Fewer people late at night, different ones out.
- Weather: rain with wet streets, fog.

## Build order (each one playable)
1. `LightingDirector` with the five looks. Show screenshots of each for your OK.
2. Streetlights in Old Town.
3. Windows and signs.
4. Story time control for Episode 1.
5. Weather, then the gameplay effects.

## Still to decide
- Day length: keep 24 minutes? (Proposed: 30-40, so evenings aren't rushed.)
- Does time run freely during an episode, or only move at story beats? (Proposed: story beats in episodes, free otherwise.)
