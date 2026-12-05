# Motion in outer space: design

Date: 2026-12-04. Size: a small change. Approved in the conversation.

## Why

`outer_space.tscn` is beautiful but feels dead: the sky is one still picture, the 143 big front rocks of the
belt do not move at all, and the others take one to eight minutes to turn once. The scene needs a discreet
sense of motion.

## Approaches

Three propositions were rendered as videos from the scene's own camera and from inside the belt:

- **A, Calm sky**: the painted stars twinkle, a few added stars pulse gently, short white shooting stars.
  The belt stays in place: front rocks lean, the others bob and tumble faster.
- **B, Turning belt**: the whole belt travels around the map. Strong pulsing stars with long rays, long
  golden shooting stars.
- **C, Comet night**: a comet, groups of shooting stars, breathing light clouds, plus A and B's belt motions.

Picked: **A's sky, and a belt that combines A's local motion with B's travel.** A's sky is the most discreet
and does not compete with the moving belt.

## Goals

1. The whole belt travels around the centre of the map: one lap in about 27 minutes (2.2 laps per hour).
   The colliders of the front rocks travel with it and push what they touch.
2. The big front rocks (the ones that do not spin) lean slowly by up to 4 degrees, one lean in 21 to 40 s.
   Their colliders do not lean: up to about 1.2 m off at the tips of the biggest rocks.
3. The other rocks bob up and down by up to 0.8 m (one bob in 14 to 33 s) and tumble 3 times faster than before.
   Rocks move in their own rhythms, and the belt was laid out with as little as 0.3 m between rocks. So where
   neighbours are close, a rock leans or bobs less, and no two rocks can ever meet. Each rock's share of its
   motion (its room) is the alpha of its MultiMesh colour. 2,207 of 2,493 rocks keep all of it; 258 spinning
   rocks bob less (10 do not bob) and 28 front rocks lean less (down to 40 %). After a change to the bob, the
   lean or the rocks' places, `tools/fit_rock_rooms.gd` gives every rock its room again.
4. The stars painted in the panorama twinkle; some barely change, others a lot.
5. About one cell in ten of a 10-degree grid holds an added star with cross rays that pulses every 4 to 8.5 s,
   drawn like the bright stars of the picture.
6. Short, thin, white shooting stars, from above or below the belt. The sky is split into 6 sectors around
   the player; each one gets one per 16 s. Measured: from the scene camera a whole one falls about every 24 s;
   counting the ones that only cross the edge of the view, one passes every 7.5 to 11 s. The rate is set in
   `space_environment.tres`.

## Non-goals

No comet, no breathing light clouds, no dust glitter (they were in proposition C).

## Anti-goals

- Nothing may jump when Godot restarts the shader clock (TIME) every hour.
- No flicker, no visible cost on the Compatibility renderer.
- No motion strong enough to pull the eye away from the planets.

## Constraints

- Renderer: GL Compatibility, Godot 4.7.2.
- Shader motion uses whole numbers of cycles per hour, like the rocks' spin and Adam's storms already do.
- The boundary wall stays still: it is a full ring, so the rocks can slide along it.

## Builder's calls

- The belt is turned by a small script on `AsteroidBelt`; `SolidRocks` becomes an `AnimatableBody3D`
  so that the physics engine moves what it touches.
- Tests (each with a small window: the headless renderer keeps no rock data): the colliders stay on their
  drawn rocks while the belt turns, at the right speed, and push what they touch; every rock has room for its
  motion (tests/rock_room.gd, phase free); rocks lean, bob, and stay put without room; nothing jumps at the
  hourly clock restart; the sky moves, calmly, with shooting stars wherever the player looks.
