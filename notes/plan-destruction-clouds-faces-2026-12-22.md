# Destruction, clouds and expressions

Planning only. No gameplay changes or tagging yet.

## 1. Fix visible animation issues

Inspect the wave clip on the actual R6 rig from front and side. Check shoulder rotation, arm clearance, interpolation and blending with idle. Adjust the wave poses so the hand stays outside the torso throughout, then check both player and citizen playback. Any changed uploaded clip needs a new upload or version with approval.

## 2. Inventory the city before tagging

Survey the barbershop first, then one other furnished building. List parts and models by material, size, existing tags and intended behavior. Show a review list before applying tags. Avoid tagging an entire building or a character rig indiscriminately.

Proposed classes:

| Class | Examples | Behavior |
| --- | --- | --- |
| Fragile | Glass, bottles, mirrors | Break into brief material-matched fragments |
| Loose | Combs, towels, small decor | Move or scatter when hit |
| Furniture | Barber chairs, shelves, counters | Move, tip, or break in sections according to impact |
| Structure | Walls, columns, floors | Local holes and cracks; preserve foundations and surrounding structure |
| Solid | Protected boundaries, terrain | Stop or deflect with an appropriate impact |

Use explicit per-object overrides and existing Destroyable/Ground tags where appropriate. Inspect the existing demolition module's eligibility rules before settling on new tags. Give each object one clear owner so an entire shop never breaks from one small hit.

## 3. Make flight impacts believable

Trace the actual part hit by FlightControls. Classify it before choosing break, push, deflect or concussion. Test shop interiors at low and boosted speeds, grazing angles and head-on impacts. Resolve a break once, allow passage after clearance, and only apply concussion when a meaningful solid impact remains. Keep character and decorative non-colliders out of impact tests. Preserve server-authoritative destruction and repair behavior.

## 4. Build a high-quality demolition showcase

Start with a small furnished room and a wall section. Establish material-specific fracture shapes, debris sizes, dust, sound timing, glass behavior, impact marks, and how pieces settle. Keep the city rule that whole buildings do not collapse. Then prototype a car in a separate test area with body panels, glass, wheels, deformation and believable motion. Test repeated impacts, contact angles and repairs. Review in motion from several angles before scaling to the city. Prioritize visual and physical quality first, then profile and optimize while preserving the approved look.

## 5. Expand clouds (replaced by plan-clouds-2026-12-22.md)

Build on ReplicatedStorage.Clouds and its existing path opening and closure. Add varied cloud families, altitude bands, larger formations, wispy edges, drifting motion, lighting variation and distant layers across the map. Track flight paths through the volume, displace nearby puffs and leave a tunnel, then smoothly recover the original shape after the player passes. Support overlapping passes and avoid hard snaps. Preview density and visibility from ground, cruise and high flight. Keep effects local to the player.

## 6. Player expressions

Inspect the existing citizen faces and player appearance pipeline. Design compatible neutral, happy, angry, scared, hurt and tired faces using the chosen character's skin and style. Drive expressions from existing gameplay states, with short blends or swaps, cooldowns and neutral recovery. Preserve identity, accessories and saved appearance. Preview expressions and check respawns and creator transitions before deciding on additional art or uploads.

## Suggested order

1. Wave fix and verification.
2. Barbershop inventory and approved tagging rules.
3. Flight impact correction and furnished-room showcase.
4. Car demolition prototype and quality review.
5. Cloud expansion and recovery.
6. Player mood faces and integration.
7. Measure performance after the quality targets are approved, then optimize and retest.
