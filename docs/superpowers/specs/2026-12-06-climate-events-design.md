# Climate events: design

Date: 2026-12-06. Size: a project. It adds four effect scenes and the kit they share, and makes a few changes
outside them (see "Changes outside the effects"):

- a shared look include and a cut for Ève's sea;
- a spawn marker for the eruption on Adam;
- two checks in `surface_scenes_test.gd`;
- the model's unit-test projects.
Status: the looks and the build approaches were picked in the conversation. The user approved this document
on 2026-12-06, with its calls and its three open assumptions.

## Why

The GDD (section 5.3, tables 5, 6 and 16) makes natural disasters the game's only enemies. Each event has three
states: Warning (10 s), Active, then Dissipation (3 s). The GDD says what an event does: the damage, a red zone,
a HUD message and a repair kit. It says nothing about how an event looks. These scenes are that look.

Gameplay will place a scene at a spawn point and call `Play()`. The player then sees:

- the warning coming in;
- the event at its height;
- the event ending, leaving nothing behind.

The player is never hurt. An event on the other planet is only announced on the HUD, but its scene still runs
there, because both planets keep simulating (GDD p.5).

## Approaches

**The looks.** Several concepts per event were played side by side in a browser preview. The picks are below.
The preview is the reference for every number in the look:
`docs/superpowers/specs/2026-12-06-disaster-fx-concepts.html`.

| Event | Picked concept | In the preview's source |
|---|---|---|
| Sandstorm | Wall of sand | `SAND[0]`, lines 367-376 |
| Tidal wave | The great wave | `WAVE[0]`, lines 402-414 |
| Eruption | Ash and fire: the user's mix of two concepts | `MIX` = `ERUPT[1]` + `ERUPT[2]`, lines 462-491 and 539-542 |
| Cyclone | Spiral rainbands | `CYC[1]` with its cloud table `DECK`, lines 510-523 and 545-546 |

The other concepts were rejected. The user turned down an earlier cyclone because its clouds were "aligned
almost too perfectly". The picked one gives each cloud its own size, height, flattening and offset, and its
outer clouds turn more slowly.

**The build.** Three ways were weighed: Godot particle nodes, baking the motion in Blender, and stateless
drawing. The user chose **stateless**, as in the time warp. A pure timeline gives the phase and progress for
any clock value. Low-poly meshes and sprites are placed by shader maths from uniforms, and no climate motion
reads `TIME`. The only exception is the sea's own normal waves, which the water patch shares (see Anti-goals). Inside that choice, two questions were probed on throwaway copies of the project on 2026-12-06 (RTX
3060, 1920×1061, native GL unless marked ANGLE).

**1. How an event tints the sky, fog and light.**

- **A. A run copy of the planet's Environment (picked).** It is tinted every frame and put back at the end.
  - Cost: +0.07 ms GPU, all of it the sky's radiance update. Any sky colour or Sun energy change triggers that
    update. Fog and ambient changes alone cost nothing.
  - On ANGLE the cost cannot be measured as GPU time; the wall clock showed no change (−0.01 ms).
  - It draws the whole picked mood: an ochre or slate sky, thicker haze, a dimmer sun.
- **B. A haze layer drawn by the effect, reading the depth texture.** +0.125 ms GPU on native GL, but +5.5 ms
  per frame on ANGLE because of the depth copy. Rejected.
- **C. Fog and light only, with the sky left alone.** Free only if the Sun's energy is left alone too; dimming
  the Sun costs the same +0.07 ms as A. The picked sky colour is lost. Rejected.
  - Tinting the sky without the fog (another variant) left a seam at the horizon. This is why the haze must
    always be written in all three places at once.

**2. How an event fits the real ground.** The ground matters for the disc on slopes, the flood, the ash
blanket, the fissures, the lava river, the side the sea is on, and the palms nearby.

- **A. Read the place once, when `Play()` is called (picked).** The ground's own collision faces give a grid of
  heights; the seaward side comes from those heights; the palms within reach are found in the scenery. From
  then on the picture is a function of the clock and that reading. It works at any spawn point, including
  future ones.
  - The conversation said "rays". A check found that rays from C# cost 7-17 ms per reading, so the faces
    replaced them (see "Reading the place").
- **B. Bake it into the land scenes at build time.** Rejected: it works only at the existing markers and ties
  the effects to the surface generator.

**Measured loads** (increase over the same view without the effect, native GL):

| Probe | GPU |
|---|---|
| Sandstorm at its peak, from 28 m at eye level | +0.02 ms |
| Sandstorm, standing inside the haze | +0.75 ms median, about +0.85 at its worst |
| Eruption at its peak, from eye level / from inside the zone | +0.03 / +0.06 ms |
| Cyclone at its peak, from eye level (measured on Adam, without the chop's water patch; the patch adds about +0.005 to +0.03 ms at eye level) | +0.014 ms |
| Tidal wave at the crash, from eye level | +0.03 ms |
| Wave face filling the screen, on the beach | +0.38 ms |
| Sea cut alone | 0 |

These probes also confirmed that the following work in Godot 4.7.2 Compatibility from C#:

- instance uniforms;
- `POSITION` written in a vertex shader;
- MultiMesh set up from C#;
- `SetShaderParameter` with cached `StringName` keys.

## Glossary

| Term | Meaning |
|---|---|
| **Event** | One climate event as gameplay sees it: kind, planet, spawn point, phases. |
| **Effect** | The scene that draws one event. One run is one `Play()`. |
| **Run** | One play-through. It keeps its own copy of the durations and of what it read from the place. |
| **Clock** | Seconds since `Play()`. Only `Advance(seconds)` moves it. |
| **Phase** | Idle → Warning → Active → Dissipating → Gone. Idle is before `Play()`; Gone is after dissipation. The middle three keep the names of the HUD branch's `EventPhase`. |
| **Zone** | The circle of 15 m radius the event strikes (GDD figure 1: « r. 15 m »). |
| **Root** | The effect's root node. It stands at the zone centre, on the ground. |
| **Event frame** | The root's local axes. The sandstorm's wind comes from the root's −X. |
| **Shore frame** | For the Ève events: the event frame turned about Y so that +X points out to sea. |
| **Build** | Envelope that rises linearly 0→1 over the warning, holds, and falls back to 0 over dissipation (the preview's `pre × (1 − dis)`). |
| **Strength** | Envelope that is 0 in the warning, rises over the first 1.5 s of Active (smoothstep), and falls over dissipation (smoothstep). This is the preview's `inten`. |
| **Clearing** | Envelope that is 0 until dissipation, then rises linearly 0→1 across it (the preview's `dis`). |
| **Mood** | The sky, haze, fog and light tint of an event. |
| **Reading** | What `Play()` reads from the place: a height map, the seaward direction, the palms in reach, and the Environment, Sun and Sea it will touch. |
| **Height map** | A small float texture of ground heights over the event's footprint. Shaders sample it. |
| **Billow** | A low-poly icosahedron (20 flat faces): a puff of sand, ash or cloud. |
| **Sprite** | A camera-facing, streaked or flat quad: haze, grit, flakes, sparks, rain. |
| **Field** | One MultiMesh of billows or sprites, with one shader. |
| **Slot** | One instance of a sprite field. It is reborn every `life` seconds; each birth is a **cycle**. |
| **Crest, draw-back, flood, chop** | The tidal wave's travelling crest, the sea drawing back before it, the standing water after it, and the cyclone's whitecap chop. |
| **Deck, eye, shaft** | The cyclone's turning cloud deck, its clear centre, and the pale light shaft in the eye. |
| **Column, cloud, blanket** | The eruption's ash column, the flat ash cloud over the zone, and the thin ash layer on the ground. |
| **River, fissure, spurt, crust** | The lava river from the crater to the zone; the cracks that branch through the zone; the points along a crack that spit sparks; the dark colour that hot lava cools to. |
| **Warning disc** | The translucent red zone of GDD table 6. |

## Goals

### Common to the four effects

1. **One call.** `Play()` runs the event once: Warning, Active, Dissipating, then Gone. `IsPlaying()` is true
   from `Play()` until Gone.
2. **Signals.**
   - `Finished` is emitted exactly once per run, on the frame the run reaches Gone.
   - `PhaseChanged(phase, seconds)` is emitted on entering each phase, with that phase's length (0 for Gone).
     Gameplay can forward it to the HUD (`EventPhaseChanged` on the HUD branch), mapping the phase by name.
   - A long hitch that skips a whole phase still emits each phase once, in order.
3. **Durations.** Each effect exports its three durations, each at least 0.05 s, with these defaults:

   | Event | Warning | Active | Dissipation | Source |
   |---|---|---|---|---|
   | Sandstorm | 10 s | 20 s | 3 s | GDD tables 5 and 6 |
   | Tidal wave | 10 s | 15 s | 3 s | GDD tables 5 and 6 |
   | Eruption | 10 s | 20 s | 3 s | borrowed from the sandstorm (the GDD gives none) |
   | Cyclone | 10 s | 15 s | 3 s | borrowed from the tidal wave (the GDD gives none) |

   A run keeps the durations it started with.
4. **Retrigger.** `Play()` during a run does nothing. `Play()` after Gone plays the event again from the start.
   Two runs with the same calls at the same place draw identical frames.
5. **Resume.** `Play()` followed by `Advance(s)` draws the moment `s` seconds into the run. A loaded save can
   resume an event this way; the GDD saves event timers.
6. **Placement.** The effect works wherever its root stands: no absolute positions, autoloads or global
   state. Two effects in two places, or in two loaded zones, are independent.
7. **The place.** On `Play()` the effect reads its place once (see Design: reading the place).
   - If it finds no Environment, Sun, Sea or palms, it plays without that part.
   - A missing piece never stops the run (GDD p.9: a missing animation does not block game logic).
8. **No leftovers.** At Gone:
   - nothing of the effect is drawn;
   - the WorldEnvironment holds its original Environment object again;
   - the Sun has its original energy;
   - the sea's cut is zero;
   - every palm has its original material.

   A frame taken before `Play()` and one taken after Gone are identical: byte for byte on native GL, within
   1/255 on ANGLE (see Tests). The same restore happens if the effect leaves the tree mid-run.
9. **Fixes to the preview.** The preview has leftovers and jumps. The build fixes them, not copies them. Each
   fix changes the picture only where the preview was wrong:
   - **`pre` never falls back to 0.** So the sand tint, the ash fall, the lava fountain, the crater smoke, the
     embers, the crater glows and the palm lean go on after the event. Every such use of `pre` becomes Build.
   - **The wave height jumps from 0 to 1 m at t = 3 s**, 97 m out to sea. It is multiplied by
     smoothstep(3, 3.5, t). From t = 3.5 s on, the preview's heights are kept exactly.
   - **The cyclone's chop and rain jump at the end of the warning.** Chop drops from 0.3 to 0; rain from 40/s
     to 0. Their warning terms become 0.3 × Build × (1 − Strength) and 40 × Build × (1 − Strength), so they
     hand over smoothly to the Active terms.
   - **The cyclone's clouds turn one way while its rain, leaves and palms turn the other.** All follow the
     clouds (see the cyclone goals).
   - **The sand billows pop in at `Play()`.** Their grow-in is offset by each billow's delay, so some start at
     70 % size. Their size is also multiplied by smoothstep(0, 1, t).
   - **Some things outlive the event:**
     - the ash column (full size forever);
     - the ash cloud (shrinks only to 50 %);
     - the blanket;
     - the crust;
     - the deck (shrinks to 40 %);
     - particles still in the air.

     They keep the preview's dissipation, then end over its last second: billows shrink to nothing, and
     sprites and flat layers fade to nothing. The lava cools over the first 2 s of dissipation instead of all
     3 s, so that the crust shows before it fades.

### Sandstorm: wall of sand (Adam)

All numbers are the preview's. Lines 367-376 give the exact formulas.

1. **Warning: the wall rolls in.** 54 sand billows in three layers of 18 start as a line 82-90 m upwind (the
   root's −X), spread across 66 m.
   - Each billow keeps its own height, size, phase and delay (0-1.6 s).
   - By the end of the warning every billow has reached a ring of radius 14-17 m around the zone: the wall.
   - The layers sit at about 1.7, 5.0 and 8.3 m above the ground, plus up to 1.2 m.
   - The radii are 2.6-4.4 m, so the wall's top is about 12-13 m up.
   - The billows' sizes, heights, phases, delays and colours come from the preview's own table. It is
     generated in C# with the preview's generator and seed (mulberry32, seed 1234), so each billow is the
     preview's billow (see "Fixed tables").
   - Colours run from `#cf9654` (bottom layer) to `#f1d89a` (top).
   - The billows grow in over 2.5 s, bob 0.5 m, pulse ±10 %, and turn slowly (yaw 0.25 rad/s).
   - The ring turns at 0.1 rad/s.
2. **Active: the storm.** Inside the zone:
   - **Haze:** soft ochre (`#d9a968`) discs 7-14 m wide at alpha 0.2, at 26 per second × Strength, drifting
     downwind at 3-6 m/s.
   - **Grit:** cream (`#f6e6c0`) streaks about 1.1-1.6 m long at 130 per second × Strength, at 12-18 m/s.
3. **Mood.** Ochre (`#d9a968`) with weight k = 0.12 × Build + 0.42 × Strength.
   - The fog thickens: the preview's density goes from 0.0058 to 0.0058 + 0.0022 × Strength.
   - The light drops to 1 − 0.3 k.
4. **Dissipation.** The billows shrink to nothing in place over 3 s, and the mood returns fully to Adam's sky.

### Tidal wave: the great wave (Ève)

The preview's sea lies toward +X. Here that is the shore frame. Each formula keeps the anchor it has in the
preview:

- **Sea-relative terms** (the draw-back, the crest) are anchored on the shoreline. The preview's shoreline,
  x = 1, maps to the real waterline.
- **Zone-relative terms** (the flood's mask, the warning disc, the whole cyclone) are anchored on the zone
  centre.

In the preview the zone centre stands 4 m inland of the shoreline. The Ève spawns sit on the waterline, so
here the two coincide. As a result the crest passes the zone centre 0.44 s earlier than in the preview:

| | Crest passes the zone centre | Crest height then |
|---|---|---|
| Preview | Active + 1.22 s | 6.8 m |
| Here | Active + 0.78 s | 7.8 m |

The wave breaks on the real beach, which matters more than its timing against the zone.

**The water's look.** The preview's water was a stand-in sea, like its terrain. The wave's water therefore
continues Ève's real sea. At rest it looks like the sea, within the small tolerance of the Water test, with the
same colours, grazing light and glints.
What the preview gives it is the motion, the turquoise face, the white crest and the foam.

1. **Warning: the draw-back and the swell.**
   - **Draw-back.** The sea draws back off the beach by up to 1.4 m between t = 0 and 7 s and stays there.
     - It is full strength up to 7 m out to sea and fades to nothing at 43 m.
     - It fades sideways as exp(−z²/480).
     - It returns between t = 9.5 and 11.5 s.
   - **Swell.** From t = 3 s a swell rises about 97 m offshore and travels in, reaching 7 m offshore at t = 10 s.
     - Its height grows from 1 to 8 m as in the preview: 2.4 m at t = 5, 5.2 m at t = 7, 7.6 m at t = 9, 8 m at
       t = 10.
     - Over its first half second (t = 3 to 3.5 s) it fades in from 0, instead of jumping to 1 m.
2. **Active: the crash.** One tall turquoise wall with a white crest breaks across the zone.
   - It travels landward at 9 m/s and falls to nothing over 3.4 s.
   - **Profile:** asymmetric Gaussian. The landward face has σ = 2.65 m, the seaward back σ = 6.32 m, and the
     sideways spread σ = 14.5 m. The face is steep on the shore side.
   - **Foam:** white foam on the crest band, a lighter foam on the back.
   - **Spray:** 170 per second of spray bits come off the crest from 0.4 s before to 3.3 s after the start of
     Active, with gravity −14.
   - **Mist:** 26 per second of soft mist.
3. **The flood.**
   - It rises from 0.6 s into Active and is full by 3 s: a water surface at 2.5 m ± 0.22 m above sea level,
     sloshing, with moving foam.
   - It covers everything within 11.5 m of the zone centre and fades out by 16 m.
   - It is about 1 m deep on Ève's 1.5 m terrace and 2.5 m at the waterline.
   - It drains over dissipation (smoothstep).
4. **Palms.** The palms in reach lean landward by a shear of 0.3 (about 17°) as the wave hits, peaking 1.4 s
   into Active with σ ≈ 0.7 s.
5. **Mood.** `#8fb7c4` with weight k = 0.2 × Strength. No fog change.
6. **The sea.** Inside the area the wave draws, Ève's own sea plane is cut away with a hard edge, where the
   patch is already plain sea, and the wave's water takes over.
   - At rest the two look the same within the Water test's small tolerance, so no seam shows.
   - Nothing visible changes when the cut is set at `Play()` or cleared at Gone.
7. **Under the water.** The flood stands above a standing player's eye on the strip of beach nearest the sea,
   and the crest passes over anyone in the zone. The water is drawn double-sided. From below it shows its
   underside in the sea's deep colour. There is no screen tint: the player is not affected (GDD p.7).

### Eruption: ash and fire (Adam, by the volcano)

The crater is the lava lake of `Land/Volcano`, at land (10, 16.1, −45). The zone is centred 36 m south of it, at
a new marker `EruptionSpawn` (see Design). The column's bend and the cloud's offset are given as shares of the
crater-to-zone distance, so that they fit this placement. In the preview that distance is 52.6 m.

1. **Sky: ash.**
   - **Column.** An ash column of 26 billows climbs out of the crater. Each billow rises continuously (cycle
     16.7 s), swirls outward, and bends toward the zone.
     - Colour runs from `#514a45` to `#6e655f`.
     - It reaches full height between t = 9 and 13 s.
   - **Cloud.** From t = 7 to 15 s it spreads into a flat cloud of 34 billows over the zone.
     - Layout: a Vogel disc of radius 24 m at 30 m up.
     - Billow radius 3.6-5.4 m, flattened to 0.55.
   - **Flakes.** Ash flakes sift down over the zone at 30 per second × Build + 170 per second × Strength. They
     start 19-24 m up and fall at 3-4.2 m/s.
   - **Blanket.** A thin ash blanket (`#8c857e`) builds on the ground to alpha 0.42 from t = 10 to 24 s. It stays
     thin enough for the fissures to show through.
2. **Ground: fire.**
   - **Fountain.** A lava fountain plays at the crater at 26 per second × Build + 70 per second × Strength, with
     gravity −12.
   - **Smoke.** Smoke puffs rise from the crater, at 1.2 per second × Build + 1.6 per second × Strength.
   - **Glow.** Additive orange glows sit over the crater.
   - **River.** A glowing river runs down the south face to the zone's north rim. It grows segment by segment
     from t = 0.5 s and reaches the zone at about t = 11 s.
     - Core 1.1 m wide; glow 3.6 m wide, pulsing.
   - **Fissures.** Five fissures fan out from the river's end through the zone.
     - Each is a random walk of up to 8 steps of 3.3 m, turning by up to ±0.45 rad a step. It stops before a
       point would fall more than 13.8 m from the centre.
     - The walk is the preview's own generator (mulberry32, seed 1454) run in C# on the real geometry, so the
       cracks have the preview's shapes.
     - They open from 12 % to 62 % of their length over the warning, and fully in the first 3 s of Active.
     - Their cores widen from 0.32 to 0.72 m, with a 2.2 m glow.
     - The points reached on steps 1, 4 and 7 of each walk (`pts[2]`, `pts[5]`, `pts[8]`) are spurts. The
       preview has 10. They spit sparks (8 per second each × Strength) and embers.
3. **Dissipation.**
   - The lava cools to crust (`#3a2a22`) over the first 2 s.
   - Cooling smoke puffs rise from the spurts.
   - The column keeps rising and the cloud shrinks toward half size, as in the preview.
   - Over the last second the billows shrink to nothing, and the blanket, crust and glows fade out, so that
     nothing remains at Gone.
4. **Mood.** `#6b5749` with weight k = 0.22 × Build + 0.4 × Strength.
   - The fog thickens by +0.0012 × Strength.
   - The light drops to 1 − 0.42 × Strength.
   - The dark sky is what makes the lava glow.
5. **Colours.** Lava and fire are orange: `#ff8a1f`, with highlights `#ffc94a`. No red (GDD 7.1).

### Cyclone: spiral rainbands (Ève)

The GDD gives no planet or numbers. As in the preview, it plays on Ève at the coastal spawns.

1. **Warning: the deck gathers.**
   - 64 dark flattened billows form a ragged deck in three spiral arms.
   - Each cloud has its own radial position, angular jitter (±0.75 rad), radial jitter (±4 m), height jitter
     (±2.75 m), size (1.5-4.35 m, mostly small), flattening (0.42-0.82) and shade (`#8a96a2` to `#65717d`).
   - This is the preview's `DECK` table, value for value. C# builds it with the preview's own sin hash in double
     precision and uploads it. A float32 shader hash could not reproduce it, and a different hash would give
     a different deck than the one the user picked.
   - Over the warning the deck draws inward from 1.7× its radius and lowers from 34 m to 24 m.
   - The inner clouds appear first; all have appeared by t = 6 s.
2. **Active: the storm.**
   - **Deck.** The deck turns round a clear eye at 0.55 rad/s at the inside and 0.385 rad/s at the outside.
   - **Shaft.** A pale shaft of light (`#fff4c8`, 6.8 m wide) stands in the eye.
   - **Rain.** Rain falls slanted along the turn at 400 per second × Strength, in a ring 4-17 m from the centre.
     A first rain of 40 per second × Build × (1 − Strength) starts during the warning and hands over smoothly.
   - **Splashes and leaves.** Splashes and torn leaves fly round.
   - **Sea.** The sea whitens with chop and whitecaps within 15 m, fading out by 27 m.
   - **Palms.** The palms thrash along the turn, by a shear of 0.16-0.44 at about 0.9 Hz, each with its own
     phase.
3. **Mood.** Slate (`#4d5a66`) with weight k = 0.26 × Build + 0.36 × Strength.
   - The fog thickens by +0.0012 × Strength.
   - The light drops to 1 − 0.42 × Strength − 0.15 × Build.
4. **Dissipation.** As in the preview, the deck spreads out to 1.6× and rises by 8 m while its clouds shrink to
   40 %. Over the last second they shrink to nothing. The rain and chop die away.
5. **One turning direction.** Clouds, rain, leaves and palms all turn the way the preview's clouds turn: toward
   decreasing angle in the event frame, which is counter-clockwise seen from above with north up. The user
   judged the deck, so the deck's direction is kept.
6. **Irregularity.** Every cloud keeps its own size, height, flattening and offset, and the outer clouds turn
   more slowly. No cloud may line up with its neighbours.

### Warning disc (all four)

GDD table 6: « Zone affichée en rouge translucide ». The disc and its rim are the preview's (lines 304-308,
600-601):

- 44 segments; the rim runs from 14.45 to 15 m; the colour is alert red `#ff3b30`.
- During the warning the fill pulses at alpha 0.25 ± 0.08 and the rim shows at 0.9.
- From 0.3 s before Active it settles to fill 0.07 and rim 0.38.
- It fades in over the first 0.4 s and fades out over dissipation.
- As in the preview, it lies 0.13 m above the ground or sea level, whichever is higher, and does not move with
  the water.
  - It follows the slope of the beach and the dunes, through the height map.
  - During the tidal wave it hovers over the drawn-back beach and shows faintly through the flood, as in the
    preview.

### Proof against the preview

Side-by-side frames, the game against the preview, at the same named moments, from the preview's eye-level
camera:

- the camera is 28 m from the zone centre at the preview's azimuth, 1.7 m above the ground;
- it looks at the zone centre 6.5 m up;
- the vertical field of view is 65.9°.

The preview's `window.__fx` hook can seek but has no camera control. Its frames are therefore taken after
clicking its "Player's eye" button, at its default azimuth. For the Ève events, the game camera applies that
azimuth in the shore frame.

The moments are, for each event:

| Moment | Clock |
|---|---|
| Mid-warning | 5 s |
| End of warning | W |
| Early active | W + 2 |
| Mid-active | W + A/2 |
| Early dissipation | W + A + 0.5 |
| After Gone | W + A + D + 1 |

## Non-goals

- Damage, `HealthComponent`, `ClimateEventFactory`, the schedule (4 min, then every 120 s ± 30 s), choosing
  spawn points, colonists fleeing, the HUD message and sound. These stay with gameplay, which calls `Play()`.
- The repair kit and its cyan beam. They are a pooled pickup (GDD tables 10 and 12), so the kit's own scene
  should carry its beam.
- Camera shake, or any effect on the player (GDD p.7: the player never undergoes the events).
- The rejected concepts.
- The stand-in terrain, buildings and colonists of the preview.

## Anti-goals

- **No jumps.** Nothing jumps at a phase boundary, at a slot's rebirth, or when Godot restarts `TIME` every
  hour. No climate motion reads `TIME`.
  - The one `TIME` reader is the sea's own normal waves. The water patch shares them with `sea.gdshader`
    through one include, so that it looks like the sea around it. They keep the sea's whole-cycles-per-hour
    rule.
- **No leftovers.** See goal 8. The shared `.tres` sky resources are never changed in place.
- **No cost.** See the budget below.
- **No frame-rate dependence.** The picture at a given clock value does not depend on how the clock got there.
  The one allowed lag: sky reflections settle within 10 frames after a sky change, because Godot spreads the
  radiance filtering over several frames.
- **No red** except the warning disc.
- **No depth texture.** No climate shader reads it. On ANGLE the depth copy costs about 5.5 ms per frame on
  Adam.
- **No garbage.** No per-frame allocation in the effects' C#. This is the project's rule, enforced in
  `route_test.gd` with `tests/GarbageMeter.cs`.

## Constraints

- **Engine.** Godot 4.7.2 .NET, GL Compatibility, with MSAA 3D at 2×. It must work on native OpenGL and on ANGLE.
- **Language.** Product code is C#, as the user asked. Shaders are `.gdshader`. Test runners and bench tools stay
  GDScript `extends SceneTree` files run with `-s`, because a C# script cannot be a `-s` main loop. That is the
  project's practice: `route_test.gd` and `hud_test.gd` drive C# from GDScript.
- **Build before running.** `dotnet build "Nouveau projet de jeu.sln"` must run before any headless or windowed
  `-s` run. `--headless --import` must run after adding scripts, shaders or scenes. The new `.uid` files are
  committed.
- **GLSL.**
  - No negative int ever reaches `%`: the NVIDIA driver returned −1 % 21 = 3.
  - Hashes and indices are `uint`.
  - No shader function is named `mix`.
- **The editor sends zero uniforms.** Every divisor and modulus in a shader has a floor, so a scene opened in the
  editor draws nothing rather than NaN.
- **MultiMesh.** A new MultiMesh's instance transforms are zero. They are set to identity, and every field gets
  a custom AABB.
- **Compatibility crushes faint light in 3D.** Effect meshes are `unshaded` and do their own flat Lambert, as
  the preview does. They take the sun direction and the mood's light factor as uniforms.
  - The exceptions are the water patch and the palms: they are lit by the scene exactly as the sea and the
    stock palms are, so that they match them.
- **ANGLE has no GPU timer.** `viewport_get_measured_render_time_gpu` returns 0 there, so no test depends on it.
- **Float textures.** Height maps and curve tables use half floats (`RH`, `RGBAH`). Those can be filtered on
  GLES3 and ANGLE; 32-bit float textures may not be.
- **The surfaces.**
  - Each surface root has `Environment` (WorldEnvironment), `Sun` (DirectionalLight3D) and `Land`.
  - The sky `.tres` is shared by every instance of a surface.
  - `tests/surface_scenes_test.gd` requires `resource_path` to be the `.tres`, and the haze to be one colour,
    written three times.
  - Ève's sea is one flat two-triangle plane with a shared material.
  - The palms are 45 separate instances of one imported material, which has no vertex shader.
- **One event per planet at a time** (GDD p.7). The mood assumes it is the only one tinting its world.
- **One world per zone.** The surfaces design assumes each zone gets its own 3D world, for example a
  SubViewport with `own_world_3d`. Two surfaces in one world would share one sky (only the first
  WorldEnvironment counts) and overlap at the origin. The effects assume their own world.
- **Physics is Jolt** (`project.godot`). The effects make no physics queries; see "Reading the place".
- **Transparent draw order.** Godot sorts transparent objects by `render_priority`, then by the distance to
  their AABB centre. The sea's AABB centre is the land's origin, so a sprite in front of the sea can be drawn
  first and covered by it. Fixed priorities, from first drawn to last:

  | Priority | What |
  |---|---|
  | 0 | Ève's sea (unchanged) |
  | 1 | The ash blanket (Adam only) |
  | 2 | The warning disc |
  | 3 | The water patch (`depth_draw_always`, `cull_disabled`) |
  | 4 | The river and fissure ribbons (Adam only) |
  | 5 | Alpha sprite fields |
  | 6 | Additive sprite fields |

  - The disc is drawn after the blanket, as in the preview.
  - The disc is drawn before the patch, so it shows faintly through the flood, as in the preview.
  - The patch writes depth, so sprites drawn after it are hidden behind the wave face, and spray or splashes
    under the water do not show through.
- **Flat shading.** Billows use per-face normals in the non-indexed icosahedron, divided by the flattening
  scale before they are normalised. If a shader uses `cross(dFdx(VERTEX), dFdy(VERTEX))` instead, it turns the
  normal toward the viewer first: in Compatibility it points away.
- **Swapping the sky.** The swap goes through `WorldEnvironment.Environment`, which pushes to `World3D` and
  overrides any direct `World3D` change. The copy is deep: `DuplicateDeep(Resource.DeepDuplicateMode.All)`,
  or the Sky and its material duplicated explicitly. `Duplicate(true)` copies only sub-resources local to the
  file, so a later move of the sky material to its own file would let the tint write a shared resource.
- **The palm's material** has no script API that returns its generated shader. `palm_bend.gdshader` is
  therefore a hand copy of Godot 4.7.2's BaseMaterial3D template for the palm's settings: albedo, ORM and
  light strips, metallic from B, roughness from G, emission with the Multiply operator, texture filter 2. A
  note names that template. The pixel-identity test catches an engine upgrade that changes it.
- **Ève's sea moves with `TIME`.** Its normal-only waves read `TIME`. Picture tests that compare frames taken
  at different moments set `Engine.time_scale = 0`, which freezes `TIME` in this project (`hour_wrap_test.gd`
  relies on the same link). They move the effect only through `Advance`.
- **Tools.** crapper, dryer and mutator do not read C#, `.gd` or `.gdshader`. The pure C# model uses the HUD
  branch's tooling instead: xUnit, coverlet, Stryker.NET, `crap.py` and `dry.py`. Shader and node code is
  mutated by hand against the Godot tests, as for the warp.

## Design

### Shape

Three layers:

1. **A pure model (C#, no Godot types).** It holds every decision about time and every number that C# needs:
   the timeline and its envelopes, the moods, the emitter tables, the wave's crest and flood, the lava paths,
   the palm leans, and the seaward direction.
2. **Thin C# nodes.** They read the place, own the run, turn the model's values into uniforms, and touch the
   world's Environment, Sun, Sea and palms through small parts that each know how to restore what they touched.
3. **Shaders.** They place every billow and sprite from `INSTANCE_ID`, the uniforms, the height map and a curve
   texture.

### Files

Under `nouveau-projet-de-jeu/`:

**`scripts/climate/model/`** (namespace `CapitalSpatial.Climate.Model`, `#nullable enable`, no Godot types):

| File | What it holds |
|---|---|
| `ClimatePhase.cs` | `Idle, Warning, Active, Dissipating, Gone`. |
| `EventTimeline.cs` | An immutable record of the three durations, each floored at 0.05 s. It provides `PhaseAt(t)`, `PhaseStart(phase)`, `PhaseLength(phase)`, `PhasesCrossed(before, after)` (for the signals), and the envelopes Build, Strength and Clearing. Only `PhaseAt` decides Gone. Phase ends equal the next phase's start, summed in one order, as the warp learned. |
| `Curves.cs` | Samples the envelopes, plus any per-event rate envelope, into a fixed table: 256 samples over the run, four channels. The node uploads it as the curve texture, so a shader can read an envelope at any past moment. |
| `Mood.cs` | A `MoodLook` (target colour, sky weight as Build and Strength coefficients, fog density added, light coefficients) and the planet's base preview density. `Frame(t, baseSky)` returns the sky top, haze, ground bottom, fog begin/end factor, sun factor and ambient factor. |
| `Rgb.cs` | A small colour value, with lerp. |
| `Emitter.cs` | One sprite or billow emitter, as the preview's particle defaults: peak rate, which envelope scales it, life, spawn shape (disc, annulus, point, segment points), height range, velocity ranges, gravity, size at birth and death, colour range, alpha, shape, orientation, fade-in and fade-out shares, and landing. `Slots = ceil(peak rate × life)`. |
| `Sandstorm.cs`, `TidalWave.cs`, `Eruption.cs`, `Cyclone.cs` | Each event's table: durations, mood, emitters, and the closed-form curves only that event has. Examples: the wave's crest position and height, draw-back and flood level; the deck's descent and spread; the column's growth and the cloud's spread. |
| `Seaward.cs` | From a height grid: the unit direction in which the ground falls below sea level. If none falls, the event frame's +X. |
| `LavaPaths.cs` | The river's 27 points and the five fissures' random walks, given the crater, the zone and a height lookup. They come from `PreviewRandom` with the preview's seed and draw order. The fissures stay inside 13.8 m of the centre, and their spurts are the points reached on steps 1, 4 and 7. |
| `PalmLean.cs` | The lean vector of a palm at a position and clock value, for the wave (one landward pulse) and the cyclone (tangential thrash), scaled by Build and Strength so that it is zero at Gone. |
| `PreviewRandom.cs` | The preview's two generators, ported exactly: mulberry32 (`rng(seed)`, preview line 159) and the sin hash in double precision (`hash(n)`, line 157). The fixed tables come from them (see "Fixed tables"). |
| `HeightRaster.cs` | Turns a list of triangles (plain floats) into a height grid over a box: each cell centre takes the height of the top triangle above it. Every cell no triangle covers is bottomless (−1000), with no caller flag, because the Adam footprints never leave the ground. |

**`scripts/climate/`** (namespace `CapitalSpatial.Climate`, Godot nodes, all `partial`):

| File | What it does |
|---|---|
| `ClimateEffect.cs` | The base `Node3D`. Its whole state is the clock, the time of `Play()` and the run: the timeline copy and the reading. It provides `Play()`, `IsPlaying()`, `Advance(seconds)` and the signals `Finished` and `PhaseChanged`. `_Process` calls `Advance(delta)`, so the node's process mode is honoured. `Advance` sends the uniforms, drives the parts, hides the root at Gone, then emits. `_ExitTree` restores. It exports the three durations and an optional `Surface` (Node3D); see "Reading the place". |
| `PlaceReading.cs` | Run at `Play()`. It takes the faces of the ground's collision shape (`ConcavePolygonShape3D.GetFaces()`, once per shape, in world space) and, for the eruption, the volcano's. `HeightRaster` turns the faces in the footprint into the height map, which becomes a texture and its box. It gets the seaward direction from `Seaward`, finds the palms in reach by walking `Land/Scenery`, and finds the Environment, Sun and Sea. |
| `SkyTint.cs` | Puts a run copy of the Environment in place through `WorldEnvironment.Environment` (a deep copy; see Constraints). Each frame it writes the mood: the three haze copies from one value, the sky top, the ground bottom, fog begin and end, the Sun's and the ambient's energy. It writes only values that changed. During a plateau it should then write nothing and skip the radiance update; that is expected but untested, and `climate_cost.gd` measures a held plateau to check it. `Restore()` puts the original object and energies back. |
| `SeaCut.cs` | Sets the Sea's `cut` and `cut_angle` instance uniforms to the water patch's outline (a hard edge; see Water). `Restore()` zeroes both. |
| `PalmBend.cs` | On each palm in reach it swaps in a bending `ShaderMaterial` that shares the palm's textures, and sets its `lean` instance uniform every frame. `Restore()` puts back the material that was there. |
| `ClimateWarmup.cs` | A small node that gameplay places in each surface at load, behind the loading screen. For one frame it draws every climate shader in the full list (see `assets/climate/`) in front of the active camera, then frees itself. Compatibility compiles a shader synchronously on its first draw: the palm shader froze the first frame for 0.7 s on GL and 2.2 s on ANGLE, and each unshaded climate shader for about 0.2 s. |
| `BillowField.cs`, `SpriteField.cs` | Build a MultiMesh of N instances of the icosahedron or quad (identity transforms, custom AABB, no shadow casting), and send that field's emitter or layout uniforms once and the clock each frame. |
| `WaterPatch.cs` | Builds the water grid in the shore frame: fine (1.5 m) near the zone, coarse (4 m) out to sea. |
| `Sandstorm.cs`, `TidalWave.cs`, `Eruption.cs`, `Cyclone.cs` | Subclasses of `ClimateEffect`. Each picks its model table and wires its parts. |

**`assets/climate/`**:

- **`common/`**
  - `climate_hash.gdshaderinc`: `uint` lowbias32.
  - `climate_place.gdshaderinc`: height-map lookup, curve-texture lookup, the clock.
  - `climate_slots.gdshaderinc`: slot maths; see below.
  - `climate_light.gdshaderinc`: flat Lambert with the mood's light.
  - `billow.gdshaderinc`: the billow's shading, with per-face normals.
  - `billow_slots.gdshader`: emitter billows, such as the crater smoke and the cooling smoke.
  - `sprite_mix.gdshader`, `sprite_add.gdshader`: emitter sprites and fixed sprites. The crater glows and
    the shaft read their positions from a uniform array.
  - `ribbon_mix.gdshader`, `ribbon_add.gdshader`: the river's and the fissures' cores and glows.
  - `warning_disc.gdshader`.
  - `water.gdshaderinc`, `water_patch.gdshader`.
  - `palm_bend.gdshader`.
  - The icosahedron mesh.
- **One folder per event:** `sandstorm/sandstorm.tscn`, `tidal_wave/tidal_wave.tscn`, `eruption/eruption.tscn`,
  `cyclone/cyclone.tscn`. Each event's fixed billow layouts are small shaders that include `billow.gdshaderinc`:
  - `sandstorm/sand_wall.gdshader`;
  - `eruption/ash_column.gdshader`, `eruption/ash_cloud.gdshader`;
  - `cyclone/deck.gdshader`.

  The eruption also has `eruption/ash_blanket.gdshader`.
- **The full list of climate shaders** is everything above plus `sea_look.gdshaderinc`'s users. It is the list
  that `ClimateWarmup` draws and that the wiring test walks.

**Changes outside the effects:**

- **`assets/surface/sea/`**
  - The sea's look moves into `sea_look.gdshaderinc`: the three normal waves (with their `TIME` rule) and the
    colour and alpha maths from a "water through" distance. `sea.gdshader` and the water patch both include
    it, so the patch at rest is the sea by construction.
  - `sea.gdshader` keeps its depth-texture read and passes that distance in.
  - It gains `instance uniform vec4 cut` (centre x, centre z, half sizes) and `instance uniform float
    cut_angle` (the shore frame's turn). Inside that box it discards, which gives a hard edge with no
    crossfade.
  - With `cut` at zero it draws exactly what it draws today: a pixel-identical test checks this.
  - `tools/sea_cost.gd`'s two text checks still pass. They look for the depth uniform and its read in
    `sea.gdshader`, which keeps them.
- `adam_surface.tscn` gains a `Marker3D` named `EruptionSpawn` at land (10, ground, −9).
  - It goes in the hand-kept surface scene, not in the generated land.
  - The GDD has no eruption spawn, so this is the hook gameplay will use.
- `tests/surface_scenes_test.gd` gains checks that `Land/Sea` (Ève) and `Land/Volcano` (Adam) exist. Today it
  pins `Environment`, `Sun`, `Land` and the ground's group, but not these two, and the effects look them up by
  name.
- **`unit-tests/`** (repo root):
  - `ClimateModel/ClimateModel.csproj` compiles `scripts/climate/model/**` by link, as `HudModel.csproj` does.
  - `ClimateModel.Tests/` holds the xUnit tests.
  - **The solution.** Both projects go in `unit-tests/UnitTests.sln`. The HUD branch's `crap.py` runs a bare
    `dotnet test` there, which fails if the folder holds two solutions.
    - If the HUD branch is on `main` when the build starts, `main` is merged in first and the projects are
      added to its solution.
    - If not, this branch creates `UnitTests.sln` with only the climate projects. Whichever branch merges
      second takes the union of the two (a known, small conflict).
  - **Shared tooling.** It is copied byte for byte from the HUD branch, so those files merge without a
    conflict: `.config/dotnet-tools.json`, `.gitignore`, `coverage.runsettings`, `tools/crap.py`,
    `tools/dry.py` and `tools/survivors.py`.
  - The climate Stryker settings live in their own file.

### The run

- **State.** `_clock` and `_playedAt` (+∞ before the first `Play()`), as in the warp. Run time is
  t = clock − playedAt.
- **Play.**
  - `Play()` does nothing while playing.
  - Otherwise it copies the durations into a new `EventTimeline` and reads the place.
  - It sets `_playedAt = _clock` and calls `Advance(0)`.
- **Advance.** `Advance(s)` in order:
  1. Moves the clock.
  2. Sends the uniforms: run time, the envelopes now, and the sun direction.
  3. Drives the tint, the sea cut and the palms.
  4. Sets `Visible = phase is Warning, Active or Dissipating`.
  5. Restores the world when the run reaches Gone.
  6. Emits `PhaseChanged` for every phase crossed and `Finished` once, in that order.
- **Values sent to shaders.** Run time is sent unwrapped; it stays under about 40 s. A shader never sees a
  negative run time: before `Play()` the root is hidden.
- **Curve texture.** The run's envelopes are sampled into a 256×1 `RGBAH` texture at `Play()`:
  - R = Build, G = Strength, B = Clearing, A = the event's own rate curve.
  - A shader reads an envelope at a past moment (a slot's birth) with `texture(curves, vec2(t / total, 0.5))`.
  - The model stays the only definition of every curve.

### Reading the place

- **Where to look.** The surface is the exported `Surface` node or, if unset, the nearest ancestor that has a
  `WorldEnvironment` child named `Environment`. From it the effect takes:
  - `Environment` (WorldEnvironment);
  - `Sun` (DirectionalLight3D);
  - `Land/Sea` (Ève);
  - for the eruption, `Land/Volcano`.

  These names are the surface scenes' own. `surface_scenes_test.gd` pins `Environment`, `Sun` and `Land`, and
  gains checks for `Land/Sea` and `Land/Volcano`.
- **Height map, from the ground's own faces.** No rays.
  - The faces are those of the `Solid` in the group `ground` (`ConcavePolygonShape3D.GetFaces()`), moved to
    world space. For the lava river, the volcano's `Solid` faces are added.
  - Why not rays: `IntersectRay` from C# costs 5-7 µs a ray, most of it building the result dictionary. The
    zone alone took 7-10 ms, and the zone with the patch 15-17 ms, with 0.7-3.7 MB of garbage.
  - Rasterising the faces gave the same heights in 4.5 ms in an unoptimised Debug build. `GetFaces` alone
    took 0.15 ms. Only the faces whose bounds touch the footprint are rasterised.
  - The grid is square, centred on the root, in the event frame: 1 m spacing over 36 × 36 m for the zone.
  - For the Ève events it also covers the water patch at 2.5 m spacing (see Water for its extent). Outside
    the ground's ±100 m the sea is bottomless.
  - Props never enter the map, since only the ground's faces are used. The heights, relative to the root, go
    into an `RH` texture with nearest filtering. The shader does its own bilinear lookup with `texelFetch`,
    so the result is the same on every driver (checked on both).
- **Seaward direction.** It comes from the heights (see `Seaward.cs`). The shore frame is set once from it.
- **Palms in reach.** The children of `Land/Scenery` whose `SceneFilePath` is
  `res://assets/surface/palm/palm_eve.tscn` and whose origin is within 30 m of the root: 45 nodes to check,
  microseconds.
  - Why not a shape query: with Jolt, a shape query returns one result per triangle touched. At the default
    32 results it found 0 of the 9 palms around Ève's first spawn.
- **Cost.** The reading runs once, synchronously, on the main thread, in `Play()`. It must cost at most 4 ms of
  CPU in the build the game ships (ExportRelease), measured on the largest footprint (Ève with the patch).

### Envelopes, slots and the closed forms

- **Particles as slots.** Every step-simulated particle system in the preview becomes a sprite field of
  N = ceil(peak rate × life) slots. Slot i has an offset oᵢ = (i + h(i)) / N × life, where h is a hash in
  [0, 1). At run time t:
  - If t < oᵢ, the slot has never been born and is hidden.
  - Otherwise its cycle is k = floor((t − oᵢ) / life), a `uint`, never negative. Its birth is
    b = oᵢ + k·life and its age is a = t − b.
  - It is alive in this cycle if hash(i, k) < rate(b) × life / N, where rate(b) is read from the curve
    texture at its birth. N slots each born once per `life` give N / life chances per second, so the expected
    birth rate is exactly rate(b) at every moment. Using rate(b) / peak instead would overshoot by
    N / (peak × life): 11 % for the sparks.
  - Every random value of one life is hash(i, k, salt).
  - Its position is p₀ + v₀·a + ½·g·a².
  - It dies early when it lands: when its height falls to 0.1 m (flakes) or 0.2 m (rain) above the ground or
    water under it, as in the preview. The heights come from the height map or the water function.
  - Its size and alpha follow the preview's `k = age / life` rules: fade-in and fade-out shares, size from s0
    to s1.
- **Particles do not match the preview one for one.** The preview's random stream cannot be reproduced. The
  match is statistical: the same rates, lives, speeds, sizes, colours and densities.
- **Fixed-count shapes are pure functions of t.** The wall, column, cloud, deck, river, fissures, glows, shaft,
  blanket and disc are placed as the preview places them, from the preview's formulas.
- **Fixed tables.** Wherever the preview draws a shape from a random table built once, the table is rebuilt in
  C# with the preview's own generator, seed and draw order, and uploaded as uniform arrays. The shaders never
  re-derive these. The tables:
  - the wall's 54 billows (mulberry32, seed 1234);
  - the river's wiggle and the fissures' walks (seed 1454);
  - the cyclone's `DECK` (the sin hash).
  
  Shapes that use the preview's stateless `hash(i)` directly (the cloud's sizes, the column's colours) use
  the same values from the same port. So every fixed shape is the preview's own, billow for billow.
- **Presence.** Every drawn element is multiplied by envelopes that reach exactly 0 at Gone. Lingering things
  end over the last second of dissipation, as goal 9 lists: billows shrink to nothing, and sprites and flat
  layers fade to nothing.

### The sky tint

The tint uses the preview's mix weights and target colours, applied to the game's own sky:

- sky top = lerp(base top, colour, k);
- haze = lerp(base haze, colour, 0.85 k), written to `sky_horizon_color`, `ground_horizon_color` and
  `fog_light_color` from one value;
- ground bottom = lerp(base ground bottom, colour, 0.85 k).

The fog:

- The preview's fog is exp² with a density. Ève and Adam use depth fog with a begin and an end.
- A denser fog brings every fog level closer by the ratio base density / (base density + added). The base
  densities are Adam 0.0058 and Ève 0.0052.
- So `fog_depth_begin` and `fog_depth_end` are both multiplied by that ratio. At the sandstorm's peak, Adam's
  fog end goes from 140 m to about 101 m.

The light:

- The Sun's `light_energy` and the ambient energy are multiplied by the mood's light factor.
- Effect meshes take the same factor. Their emissive share ignores it, as in the preview.

### Water

`water.gdshaderinc` holds one water height function, w(x, z, t) in the shore frame. It is the sum of:

- the preview's base ripples, scaled by Build, so that the patch is plain sea at `Play()` and at Gone;
- the draw-back;
- the crest;
- the flood (as a maximum);
- the chop.

It also returns a foam share. Each event sets the terms it uses: the cyclone sets only the chop.

- **Water patch.** Its vertex shader displaces the grid with w.
  - **At rest it is Ève's sea.** It includes `sea_look.gdshaderinc`, the same include as `sea.gdshader`: the
    same uniforms, colours, grazing light, alpha rule, roughness and three normal waves. The one difference:
    the "water through" distance comes from the water's depth above the height map, not from the depth
    texture.
  - **What the wave adds.** The face's thickness lifts the colour toward the preview's turquoise (`#63dccb`
    at the crest's thin top, `#1b7fb5` in the body). White foam is added on the crest, back and flood, as the
    preview's foam share.
  - **Footprint, in the shore frame.**
    - It reaches 35 m inland, so that the flood (to 16 m) and the crest's run-up are drawn at full strength.
      Inland at rest the patch lies under the ground and is not seen.
    - It reaches 115 m out to sea, so the swell's back (born 97 m out) is inside it, and 50 m to each side,
      where the crest's sideways falloff has dropped to under 2 cm.
    - Past the ground's ±100 m edge the height map is bottomless. The patch then draws the same opaque deep
      blue that the sea draws there (the sea's depth read sees the far plane).
  - **The edge.** Over the last 10 m inside its edge, the patch fades its motion and foam to zero: ripples,
    crest, draw-back and chop. It is flat and plain sea at the edge. The sea's cut is a hard edge exactly
    there.
    - No alpha crossfade: two half-transparent layers fading into each other let the background through in
      the middle, which leaves a lighter band. The probe saw it.
  - It is drawn double-sided (`cull_disabled`). From below, it shows its underside in the sea's deep colour.
    It writes depth (`depth_draw_always`) and draws at priority 3; see Constraints.
- **Other users of w.** The splashes and the spray landing use the same function, so they agree with the
  patch. The warning disc does not follow w: it stays 0.13 m above the ground or sea level, as in the preview.
- **Ève's sea.** It keeps drawing outside the cut. Its normal-only waves cannot rise, so everything that moves
  is in the patch.
- **Test.** At rest, with the cut set, the frame matches the stock sea from the eye camera and from 80 m above,
  within a small colour tolerance: the depth read and the height map differ slightly. No band or edge shows.

### Palms

- `palm_bend.gdshader` reproduces the palm's imported material (see Constraints for the template and its
  traps): albedo, ORM and light strips of 64×1, nearest filtering with mipmaps, per-pixel shading, emission by
  Multiply.
- A check showed it identical to the stock material for all 45 palms, shadows included, on both drivers. Leaning
  all 45 every frame cost +0.04-0.06 ms.
- It adds a shear by height: x′ = x + lean.x·y, z′ = z + lean.y·y, in world axes, with the palm's base as the
  origin.
- With lean 0 it must draw the palm pixel-identical to the stock material (tested).
- The swap happens only during a run, so outside events the palms are untouched.

### Budget

All figures are measured at 1080p with vsync off, on the dev RTX 3060, native GL, with the committed bench
`tools/climate_cost.gd` (in the pattern of `sea_cost.gd`).

| Case | Budget | Probe |
|---|---|---|
| Seen from 28 m at eye level, outside the zone, tint included | ≤ 0.3 ms GPU per event | about 0.1 ms |
| Anywhere the player can stand: inside the zone, on the beach facing the wave | ≤ 0.5 ms; on the beach facing the wave, ≤ 0.6 ms (ruling AD) | Sandstorm inside: about 0.8 ms, so it must come down. Wave face filling the screen: 0.38 ms, plus 0.07 ms of tint = 0.45 ms |
| Gone | 0 | Nothing drawn; the original Environment and Sun are back, so no radiance update |
| ANGLE, each event (wall clock) | ≤ +0.5 ms over the same view without it | |
| CPU, effect scripts per frame | ≤ 0.1 ms, no garbage | |
| CPU, `Play()` reading | ≤ 4 ms once, in the ExportRelease build | Rays: 7-17 ms, so faces instead. Faces: 4.5 ms in Debug |
| The `Play()` frame as a whole: reading, plus the sky copy's first radiance bake | ≤ 8 ms of frame time, once per run; the wave's, ≤ 9 ms (ruling AD). Native GL; on ANGLE the wave's is 11.5 ms (storm: 5.3 ms, measured), accepted as a one-off frame under 16.7 ms, **user to confirm** | The swap frame took 2.5-3.4 ms of wall clock and +1.4 ms GPU; the first swap in a process took 7.6 ms |
| First event after a cold shader cache, after `ClimateWarmup` has run | No frame over 33 ms on GL or ANGLE | Without the warm-up: 0.7 s (GL) and 2.2 s (ANGLE) for the palm shader alone |

To bring the sandstorm inside the zone under 0.5 ms, haze discs fade out as they near the camera, by distance
over their own radius. The thicker fog carries the look inside.

## Tests

**`unit-tests/ClimateModel.Tests`** (xUnit, outside Godot):

- **Timeline.**
  - Phases follow each other at default and custom durations.
  - The last moment of each phase is still in it.
  - Durations are floored at 0.05 s.
  - `PhasesCrossed` lists every phase once for any jump, including one from before `Play()` to after Gone.
- **Envelopes.**
  - Build, Strength and Clearing are continuous (|jump| < 1e-3 at every boundary).
  - They are exactly 0 at and after Gone.
  - Build rises linearly over the warning.
  - Strength takes 1.5 s to rise.
- **Curve table.** It matches the envelopes within half a sample.
- **Moods.** At named moments each event's sky top, haze, fog factor and light equal the preview's mood table
  applied to a known base. Example: sandstorm peak k = 0.54, light 0.838, fog end × 0.725.
- **Emitters.** Slot counts are right. The acceptance threshold times N / life equals the rate, so the
  expected birth rate is the preview's at every moment, including the sparks (7.2 per life on 8 slots).
- **Preview generators.** `PreviewRandom` gives the preview's first values for its seeds and its hash, checked
  against values taken from the preview in a browser.
- **Wave.**
  - The crest's position and height match the preview's samples: t = 5 → 2.4 m, t = 7 → 5.2 m, t = 9 → 7.6 m,
    t = 10 → 8 m, Active + 1 s → 7.4 m.
  - Its height is 0 at t = 3 and continuous, and from t = 3.5 equals the preview's exactly.
  - The flood level and draw-back match at named moments and are 0 at Gone.
- **Cyclone.**
  - The chop and rain rates are continuous at the end of the warning.
  - The deck table equals the preview's 64 entries, value for value.
  - All four motions turn the same way.
- **Seaward.** Synthetic grids give the right direction: beach to the south, east, or a corner; and none.
- **Height raster.**
  - The top triangle wins where two overlap.
  - An uncovered cell reads −1000 when it is sea, and the nearest covered height when it is land.
  - A cell exactly on a shared edge takes that edge's height.
  - Triangles outside the box are skipped.
- **Wall table.** It equals the preview's 54 billows (seed 1234), value for value.
- **Lava paths.**
  - On the preview's own geometry, with seed 1454, the port reproduces the preview's cracks: 6/7/9/7/5 points
    and 10 spurts.
  - On any geometry the fissures start at the river's end and stay inside 13.8 m, and spurts sit only on the
    points reached on steps 1, 4 and 7.
- **Palm lean.** It peaks where the preview's does and is 0 at Gone.
- **Mutation and CRAP.** Stryker.NET mutation score 100 % (the HUD's high threshold), with every survivor
  killed or argued in the commit. CRAP under 10 for every function. No duplicated block ranked 0.8 or above.

**Godot tests** (GDScript, windowed for pictures, at `--resolution 480x270 --fixed-fps 60`, on native GL and on
ANGLE). Picture tests run with `Engine.time_scale = 0`, so that Ève's sea holds still, and move the effects
only through `Advance`. One test runs at `time_scale` 1 with the node processing on its own, to cover the
game path.

- **`tests/climate_harness.gd`.** Shared helpers, as `warp_harness.gd`:
  - a watchdog;
  - the engine-error logger;
  - `new_surface(planet)`, with the Walker removed and the eye camera placed;
  - `new_effect(kind, spawn)`, which loads the C# script by path (`load("res://scripts/climate/Sandstorm.cs")`),
    not by global class name, so a stale class cache cannot break the parse;
  - `run_to(effect, t)`, which counts steps;
  - `shot()`;
  - colour and hue helpers;
  - `same_frame(a, b)`: byte equality on native GL; on ANGLE, at most 1/255 on any pixel. A radiance re-bake
    on ANGLE differs from the load-time bake by one least significant bit on a pixel, for good. Any Sun energy
    change causes it, even without the swap.
  - `agree_within_a_bit(a, b)`: at most 1/255 on any channel and at most 0.1 % of the pixels differing at all, on every
    driver, for the frames where the wave's disc and water overlap (not byte-stable even on GL).
- **`tests/climate_run_test.gd`.** For each of the four events:
  - **One run.**
    - `PhaseChanged` fires four times, in order, with the right lengths.
    - `Finished` fires once, after `PhaseChanged(Gone)`.
    - A hitch of `Advance(60)` still gives each signal once.
    - `IsPlaying()` is false before `Play()`, true from `Play()` up to the last step before Gone, and false
      from Gone on.
  - **The game path.** At `time_scale` 1, with the node processing on its own under `--fixed-fps 60`,
    `Finished` fires total × 60 ± 1 frames after `Play()`. This test compares no pictures.
  - **No leftovers.** At Gone the full frame is `same_frame` as the one before `Play()`, after a 10-frame
    settle. The Environment is the same object, the Sun's energy is equal, the sea's `cut` is zero, and every
    palm has its old material.
  - **Leaving mid-run.** Freeing the effect mid-run restores the same things.
  - **Retrigger.** `Play()` mid-run changes no frame. `Play()` after Gone replays identical frames.
  - **Frame rate.** 600 steps of 1/60 s, 250 of 1/25 s and one `Advance(10)` give frames within 2/255, each
    after a 10-frame settle.
  - **Frozen moment.** 60 frames without `Advance` are identical, after a 10-frame settle.
  - **Placement.** The effect gives the same picture relative to its root at two places on the same flat
    ground. Two effects in two surfaces, each surface in its own SubViewport with `own_world_3d`, are
    independent.
  - **Draw order.**
    - A sprite in front of the sea shows.
    - A sprite behind the wave face is hidden by it.
    - A spray bit or splash under the flood does not show through.
    - The warning disc shows faintly through the flood.
  - **Zero uniforms.** Every climate material drawn with its default (zero) uniforms, as the editor shows it,
    draws nothing and logs no error.
  - **The patch's edge.** At W + 2, with the crest up, no seam shows where the patch meets the sea, from the
    eye camera or from above.
  - **Wiring.** Every uniform a node sends exists in its shader. No climate shader contains
    `hint_depth_texture`. Only `sea_look.gdshaderinc` contains `TIME`.
- **`tests/climate_warmup_test.gd`.** Runs with the shader cache cleared (a fresh `user://` folder), on GL and
  on ANGLE. After `ClimateWarmup`, the first frames after `Play()` of each of the four events stay under 33 ms.
- **`tests/climate_look_test.gd`.** One check per goal, at named moments, from the eye camera. Each check first
  asserts that the frame is not trivial. Examples:
  - **Sandstorm.**
    - At t = 10 sand-coloured pixels form a closed band all round the zone.
    - At W + 10 the sky's mean colour has moved toward ochre by the mood's share.
    - At W + A + D + 1 the frame equals the pre-play frame.
  - **Wave.**
    - At t = 7 beach that was under water before `Play()` is dry.
    - At W + 0.8, at the zone centre, the crest's top stands 7.8 ± 0.5 m above the waterline (from its pixel
      height).
    - At W + 10 water covers the zone centre.
    - At W + A + D the zone is drained.
  - **Eruption.**
    - The river's orange reaches the zone by t = 11.
    - The fissure pixels' hue stays between 20° and 50° (orange, never red).
    - At W + A + 2 the fissures are dark crust.
  - **Cyclone.**
    - At t = 10 the deck sits at 24 ± 2 m (from its pixels' elevation angle).
    - The centre of the deck is lighter than the deck: the eye.
    - Rain streaks slant along the turn.
  - **All events.** Outside the warning disc, no pixel of the effect is alert red.
- **Sea, patch and palms.**
  - At `cut` = 0, `sea.gdshader` draws the sea pixel-identical to the stock sea.
  - At rest, with the cut set, the patch draws what the sea drew, within a small tolerance.
  - At lean 0, the bend material draws the palm pixel-identical to the stock palm.
- **`tests/surface_scenes_test.gd`** passes with the new marker and the sea change, and now pins `Land/Sea` and
  `Land/Volcano`.
- **Garbage.** A climate case in the `GarbageMeter` pattern: a running event allocates 0 bytes frame after
  frame.

**Tools (committed, not tests):**

- **`tools/climate_cost.gd`.** Measures the budget's cases and prints the medians. The numbers go in the commit
  messages, as the warp's did.
- **`tools/climate_frames.gd`.** Renders the eye-level frames at the named moments for the side-by-side proof.
  The matching preview frames are captured in a browser through the preview's `window.__fx` hook, at the same
  moments and camera. The pairs are shown to the user on one page.

**Hand-run proofs** (outside the repo, as the warp's):

- Shader mutants, each paired with the test it must fail. Examples:
  - drop Build in a rate;
  - flip the turn;
  - remove the floor on a divisor;
  - make the patch's edge keep its motion;
  - drop the patch's depth write.
- A refactor proof: byte-identical frames at the named moments.

## Calls made without the user

- **Phase names** match the HUD branch: Warning, Active, Dissipating. The effect adds Idle and Gone for its own
  lifecycle. The numbers do not match the HUD's enum: an enum signal argument reaches GDScript as a bare int.
  So gameplay maps phases by name when it forwards them to the HUD, and drops Gone.
- **The ground is read from its collision faces, not by rays**, to meet the 4 ms budget. The palms are found
  by walking `Land/Scenery`, not by a physics query.
- **A warm-up node** (`ClimateWarmup`) is the hook that keeps the first event from freezing. Gameplay places
  it at surface load.
- **Who tints the sky.** The effect touches the Environment, Sun, Sea and palms it found, and restores them. No
  other system should tint the sky during an event.
- **The eruption's place.** The zone is centred 36 m south of the crater, at a new `EruptionSpawn` marker in
  `adam_surface.tscn`. The lava there runs down the volcano's painted south flow (corner 24).
  - The river reaches the zone's north rim at about z = −24, past the volcano's foot at z ≈ −31.
  - The zone's south rim overlaps the plateau's north-east corner by about 2 m: the plateau's edge is 13 m
    south of the zone centre.
- **The preview's mood is applied to the game's sky.** The tint keeps the preview's target colours and weights
  but starts from the game's own sky colours, so the absolute colours differ from the preview's stand-in sky.
- **The cyclone's direction.** Everything turns the way its clouds turn.
- **No idle palm sway.** The game's palms are still outside events, so the preview's idle sway (0.03) is used
  only scaled by Build and Strength.
- **Eruption's column.** It keeps the preview's height, which passes above the cloud's edge. If the
  side-by-side frames show a visible gap from eye level, it is lowered to meet the cloud.
- **The wave's anchors.** The crest and draw-back are anchored on the real waterline. The flood, disc and
  cyclone are anchored on the zone centre. The crash therefore reaches the zone centre 0.44 s earlier than in
  the preview (see the tidal-wave goals).
- **The wave's water** continues Ève's real sea and takes only motion, face colour and foam from the preview.
  It is drawn double-sided, with no screen tint under water.
- **Fixed tables are the preview's own** (wall, river, fissures, deck), ported generator for generator.
- **The lava cools in 2 s, not 3**, so that the crust shows before the last second's fade.

## Open assumptions (please confirm while reading)

1. The eruption's durations (10/20/3 s) and the cyclone's (10/15/3 s) are borrowed. The cyclone plays on Ève at
   the tidal-wave spawns. The GDD gives none of these.
2. The eruption zone sits 36 m south of the crater, at the new `EruptionSpawn` marker. The preview had it at
   52.6 m on flat ground.
3. The repair kit and its beam belong to the kit's own pickup scene, not to these effects.

## Left to the builder

- The exact grid sizes, within the 4 ms reading budget.
- How each event's fixed layouts split into shader includes.
- Whether the river is a camera-facing ribbon (the preview's) or draped on the cone, whichever matches the
  preview better from eye level.
- The near-camera fade curve for the haze, within the 0.5 ms budget.
- The order of the build, inside the order the user set: sandstorm and tidal wave, then the eruption, then the
  cyclone.

## As built

Milestone 1 (the sandstorm and the tidal wave, with the kit they share) is built on branch `climate-fx`. The eruption and
the cyclone are milestone 2 and are not built; the kit keeps the hooks they will use (the curve table's second row, and
the transparent priorities reserved for the ash blanket and the ribbons).

### Budget, as measured

Measured once on a quiet machine (no other Godot process running) at 1080p, vsync off, RTX 3060, driver 560.94, with
`tools/climate_cost.gd` and the ExportRelease assembly (the Debug assembly swapped for it in a throwaway copy, as the
budget says "in the ExportRelease build"). Native GL, the GPU time each event adds:

| Case | Budget | Measured |
|---|---|---|
| Sandstorm, 28 m at eye level | ≤ 0.3 ms | +0.06 ms |
| Sandstorm, inside the zone | ≤ 0.5 ms | +0.25 ms |
| Wave, 28 m at eye level | ≤ 0.3 ms | +0.25 ms |
| Wave, on the beach facing the crest | ≤ 0.6 ms (ruling AD) | +0.57 ms (0.54 of it is the patch's own per-pixel work) |
| ANGLE, wall clock over the same view | ≤ +0.5 ms | wave eye +0.13, wave beach +0.47, sandstorm +0.04 to +0.05 |
| CPU, effect scripts per frame | ≤ 0.1 ms | +0.03 ms (sandstorm), +0.06 ms (wave) |
| `Play()` reading | ≤ 4 ms | zone and faces 2.25 ms (wave), 2.17 ms (storm); the wave's shore patch is read in bands over the first 0.5 s, 0.24 ms median and 1.98 ms worst a frame |
| `Play()` frame, later runs | ≤ 8 ms (wave ≤ 9 ms, ruling AD) | storm 5.8 ms, wave 8.4 ms |
| `Play()` frame, later runs, ANGLE (release assembly, 1080p, measured again after the final fixes) | ≤ 8 ms (wave ≤ 9 ms, ruling AD), stated for native GL | storm 5.3 ms, wave 11.5 to 11.7 ms: the wave is over its 9 ms and under 16.7 ms; **user to confirm** that this one-off frame is accepted |
| `Play()` frame, first use of a process | no bound | storm 10.6 ms, wave 24.5 ms on GL; on ANGLE storm 9.8 ms, wave 30.8 ms (24 to 33 ms across runs) |
| First event after a cold shader cache, after `ClimateWarmup` | no frame over 33 ms, **counted from `Play()`'s return**: the `Play()` frame itself is not under it (ruling AC), and `climate_warmup_test` bounds `Play()` at 150 ms | held on GL and ANGLE (`climate_warmup_test`) |

In the Debug assembly the CPU figures run about twice as high (reading 5.1 ms, wave `Play()` frame 9.4 ms), which is why the
budget names the release build. One figure is over on ANGLE: the wave's `Play()` frame is 11.5 to 11.7 ms there against its 9 ms (the budget's row says native GL;
the ANGLE figures are in the table). It is a one-off frame under 16.7 ms, which the user has yet to accept or refuse: until
they do it is an open leftover, not a met budget.

### Tests, as built

- **Model:** 119 xUnit tests, all passing (111 at the mutation run, plus the exact-zero theories and the 20 000-triple check
  that `Clearing(Total)` is 1 and `Build(Total)` 0 for any durations). Stryker.NET: 96.87 % (337 killed and 3 timed out of 351 tested), the same 11
  survivors argued equivalent (ruling E). Worst CRAP 8.0 over 45 methods. `dry.py`: no pair at 0.8 or above.
- **Godot, windowed, on native GL and on ANGLE, the same counts on both:** `climate_fields_test` 13, `climate_look_test` 22,
  `climate_reading_test` 11, `climate_run_test` 37, `climate_sea_test` 14, `climate_sky_test` 8, `climate_warmup_test` 4,
  `climate_harness_test` 6, `surface_scenes_test` 1, `warp_test` 22. `route_test` (headless, `--fixed-fps 240`, as its header says): 81.
  `test_the_new_sea_draws_the_stock_sea` is one of `climate_sea_test`'s 14.
- **Shader mutants** (hand-run, on a throwaway copy, each paired with the test that must fail):

  | Mutant | Test | Result |
  |---|---|---|
  | the rate's envelope → 1 in `slot_alive` (every sprite's, the Haze's included) | `test_the_haze_and_grit_wait_for_the_storm` | killed |
  | `slot_alive` ignores `accept_scale` | `test_slots_match_the_rule` | killed (512 slots drawn alive where the rule has 7) |
  | no floor on the curve lookup's divisor | `test_zero_uniforms_draw_nothing` | **survived**: a NaN or infinite coordinate reads the curve's edge texel on GL and on ANGLE, so the picture is the same. Killed by a new text scan, `test_no_climate_shader_divides_by_a_bare_uniform` |
  | no edge fade in `water_height` | `test_no_seam_at_the_patch_edge` | killed (93.8 % of places, 137/255 at worst) |
  | `depth_draw_never` on the patch | `test_a_sprite_behind_the_wave_is_hidden` | killed (65 pixels move behind the wave) |
  | no `(1 − Clearing)` in the disc | `test_the_disc_fades_out` | killed |
  | no Presence on sprites | `test_nothing_pops_at_gone` | killed (63.4 % of pixels jump at Gone) |
  | `SkyTint.Restore` skips the Sun | `test_gone_puts_the_sky_back` | **survived**: at Gone the last tint update already writes the Sun's full energy, so Restore's own line is redundant there. Killed by `test_freeing_the_effect_mid_run_puts_the_sky_back` (the Sun stays at 0.302 against 0.360), which frees the effect before Gone |
  | the sea cut ignores `cut_angle` | `test_a_cut_removes_the_sea_inside_its_box` | killed |

### Rulings that changed the design or the plan

Each is recorded, with its reasons, in the build ledger. One line each:

- **A.** The harness's `place_eye` calls `ReadingShoreAngle()` when the effect has it, else uses 0: the harness landed before the reading did.
- **B.** `SkyTint` exposes `Light`, the last computed mood light (1 before the first update); the base sends it as the `light` uniform, or 1 with no tint.
- **C.** `test_a_frozen_wave_stays_still` runs at `time_scale` 0 with the effect disabled; a climate shader that reads `TIME` is caught by the text scan, not by a picture.
- **D.** The side-by-side page is published as a private artifact without a stop: artifacts start private.
- **E.** The model's mutation score is 96.87 %, not 100 %: 11 survivors are named and argued equivalent (`>>` against `>>>` on a `uint`, edge comparisons at exactly 1e-9, the `Ceiling` widening).
- **F.** The model's `.cs.uid` files are committed with the first node task, as the project does.
- **G.** `Play()` ends with a zero-length frame from before the run (`Frame(run, -inf)`), not `Advance(0)`, so the Warning phase is signalled.
- **H.** From Gone on, `Advance` sends no uniforms and calls no `OnFrame`: a gone effect costs nothing.
- **I.** The turned-cut check uses centre (-18.71, 55), where both points are under water and on screen; the plan's centre put one on the beach.
- **J.** The sea-hue guard is 160 to 210 degrees: deep sea renders at 203 to 209.
- **K.** Task 9's cameras are an eye 1.7 m above `ClimateSpawn4` and one 80 m above at 60 degrees down.
- **L.** `wave()`'s bare `wavelength / pixel` stays unfloored: `pixel` comes from `fwidth`, not a uniform, and a floor would void the byte-identical proof.
- **M.** `sun_dir` points toward the Sun (`+Sun.GlobalBasis.Z`), not along its light (the plan's `-Z` pointed below the horizon).
- **N.** Per frame the base sends run time, calls `OnFrame`, then the parts, then the light, so light matches the same frame's sky tint.
- **O.** The wiring test asserts that every sent key is declared somewhere and every Configure or instance key on its target; shared keys an all-sprite event does not use reach nothing, by design.
- **P.** A pixel "moves toward red" when it comes 0.05 closer in RGB distance to `#ff3b30`: Adam's fogged sand is already saturated red.
- **Q.** The disc's eight sectors are those of its footprint on the ground, not of the frame.
- **R.** Every "above 0" guard uses a floor of 1e-5: ANGLE noise reaches 1e-7.
- **S.** The disc's alpha is `disc_alpha(t, rim)` in `warning_disc.gdshaderinc`, probed directly; the settle test could not tell a settled disc from the storm's fog.
- **T.** `test_the_wall_starts_far_upwind` frames x from -100 to 20 from about 52 m up, not 150 m (past Adam's fog end).
- **U.** `water_through` marches along the view ray through the patch's height map, not the brief's vertical depth over `|view.y|` (off on 35.5 % of pixels from the low eye).
- **V.** "The patch at rest is the sea" means at least 98.5 % of the frame within 6/255 of the stock frame from each of three cameras.
- **W.** The patch has a 10 m skirt past its footprint and discards outside `patch_box`: with 2x MSAA the sea's and the patch's discards left a half-pixel gap.
- **X, Z.** The seam test is enforced from two high cameras (reach 125 m and 90 m), at least 99 % of compared columns within 6/255, leaving out places where the stock sea already steps; the shore eye's seam is reported, not asserted (X was unsatisfiable from there).
- **Y.** `WaterPatch` copies the sea material's parameters at `Play()`, so `sea_material.tres` stays the one place the sea's look lives.
- **AA.** The flood applies only where `flood > 0 && flood > height` (not the plain `max`), and the turquoise lift starts above a rise threshold, so ripples do not tint the water or foam their troughs.
- **AB.** Five judgment calls of Task 17 are accepted: the crest measures 7.34 m; past x = 100 the edge wave is compared by its region's median; the draw-back is seen from the spawn looking at the lagoon; the frozen wave compares only dry pixels at `time_scale` 1; `settle()` is added to the sprite-behind-the-wave test.
- **AC.** The warm-up test times frames from `Play()`'s return; `Play()`'s own cost belongs to the `Play()` frame budget.
- **AD.** The tidal wave's beach budget is 0.6 ms of GPU and its `Play()` frame budget is 9 ms; every other budget stands. Reached after the user chose to optimise first: the patch's own per-pixel work is 0.54 ms of the beach figure, and the 4 ms reading was met by reading the zone at `Play()` and the shore patch in bands over the warning's first 0.5 s.

### Other deviations from the design as written

- The tidal wave's patch is read in row bands over the warning's first 0.5 s, not all at `Play()`, and the water and the
  sea's cut appear when the patch is whole (`ClimateEffect.PatchReadBy`). This is how the 4 ms reading and the 9 ms
  `Play()` frame were met (ruling AD).
- The water's view-ray march takes steps that follow the ground (0.5 of the ray's height over it, between 0.25 and 6 m, ending
  at 24 m of water, at most 64 steps), not a vertical depth (ruling U, then the cost work of Task 19b).
- The sandstorm's haze near fade is 1.0, as in the first placeholder; the budget held without tuning it.
- Gone effects send nothing and call nothing (ruling H), so a finished effect left in the tree costs nothing.
- `sun_dir` points toward the Sun (ruling M).

## Known leftovers

For the final review. None blocks the milestone's use; each is open.

- **The wave's flood frame is not byte-stable (resolved).** `test_a_wave_replays_the_same_frames` failed about one run in three
  on native GL. Measured with the same settled shot taken again with nothing advanced: where the wave's red disc and its
  water overlap (the flood, 20 s), two pixels, always the same two and always between the same two values, flip by 1/255
  between consecutive frames of one unchanged state. It happens in the first run as in the second, with shadows off, and only
  while both layers draw: it is the last bit of a blend on a rounding boundary, not real time (`time_scale` is 0 and nothing is
  advanced) and not run history. The tests now compare to within `agree_within_a_bit` (no channel off by more than 1/255 and
  at most 0.1 % of the pixels off at all) on every driver, which is what goal 4 can hold on this renderer; the wave's two
  tests passed 6 of 6 runs on GL after it, and on ANGLE.
- **ANGLE skips one readback.** `test_the_patch_texture_holds_the_models_heights` reads the patch's half-float texture back;
  ANGLE reads an Rh texture of known values back wrongly, so there the test reports SKIPPED. The rendered pictures still check
  the patch.
- **A thin ANGLE margin at rest.** `test_the_patch_at_rest_is_the_sea` holds 98.54 % on ANGLE against the 98.5 % bar (GL 98.67 %).
- **The crest's height margin.** `test_the_crest_stands_8_metres_at_the_zone` measures 7.34 m against 7.8 ± 0.5 (ruling AB): the 1.5 m
  grid cuts the apex, and from the side the crest reads 7.7 m. The margin is 0.04 m; a finer grid near the zone or a side-on
  camera would widen it.
- **Far-field glare at W + 4 (judged, kept).** From the shore eye at W + 4 (14 s) the wave's water on the right-hand sea reads
  visibly more agitated than the stock sea: over a 200 by 45 pixel patch of a 960 by 540 frame 37 % of the pixels differ from
  the stock frame by more than 20/255 in red (mean red 119 against 127). The cause is the preview's ripple term (`0.11 sin cos +
  0.05 sin`, scaled by Build, in `water.gdshaderinc`), not the water's shading: with Build set to 0 on the patch's material the same
  region differs on 1 % of its pixels (the sky tint's share), and a frame 0.6 s into the run is identical to the stock one. The
  ripples fade to flat only over the last 10 m of the patch's box (115 m seaward). It is the warning's trembling sea, as the
  preview draws it, so the shader is left as it is; the glints it makes at grazing angles are part of it.
- **The wave's `Play()` frame on ANGLE** is 11.5 to 11.7 ms (budget 9 ms, native GL); the storm's is 5.3 ms. Its first use in a
  process takes 24 to 33 ms (wave) and 9.8 ms (storm), the 33 ms bound of the warm-up counting from `Play()`'s return. The user is
  asked to accept the wave's one-off frame (under 16.7 ms) or to refuse it.
- **The wave's beach on ANGLE** adds +0.47 ms of wall clock against 0.5: thin.
- **The wave's timing** is 0.44 s ahead of the preview's at the zone centre (the anchors, as the design says).
- **Deferred minors from the build** (each is in the ledger with its task):
  - model: `Emitter.AcceptScale` is NaN when
    `PeakRate × Life ≤ 0`; `CurveTable.Sample` does not check `Total > 0`; `CrestHeight`'s `t < 3` guard holds the crest at 0
    until 3 s on a Warning shorter than that; `HeightRaster`'s edge-on handling relies on NaN weights being rejected;
    `WallTests` pins billows 0, 1 and 53 only, and the mood tests do not assert `GroundBottom`.
  - nodes: `_ExitTree` ends the tint but not the run (a node that leaves the tree and returns mid-run resumes untinted until Gone);
    nothing pins "writes only values that changed"; `WaterPatch.Build` returns silently with no patch and `Begin` can still
    make a `SeaCut` of an empty box; `PalmBend` takes textures from the first palm only and `SetInstanceUniform` runs per
    palm per frame even at lean 0; `ClimateWarmup` skips `palm_bend` silently if `PalmEve` is not found; the face cache is
    keyed by shape and evicts when two holders share a shape at different transforms; `ReadingAtPlay()` is public for the
    bench; the zone's extent and `Patch`, `PatchTexture`, `SeaLevel` under a turned root have no committed test.
  - shaders: the patch-box far corner is computed in `water_patch.gdshader` and `water.gdshaderinc`; the march's 64-step limit
    reads as deep water; the view-ray march costs up to 160 steps of 4 fetches before its early outs; `sand_wall`'s
    `eased(delay, W, t)` inverts when the warning is shorter than a billow's delay (up to 1.6 s); `sprite.gdshaderinc`
    holds a copy of the model's crest fall time (`CREST_FALL` 3.4); a shader must include `sea_look.gdshaderinc` before
    declaring anything named `place`; an undeclared instance uniform set from C# fails silently.
  - tests: nothing pins how `warning_disc.gdshader` calls `disc_alpha`; `SpriteField.Keys` repeats `Configure`'s key list; the
    slot test does not pin the random share of the slot offset; a few long lines in `climate_sea_test.gd` and
    `climate_fields_test.gd`; the moved-by-more-than-1/255 loop is written three times; the pixel helpers
    (`moved_by`, `share_within`, `changed_share`) belong in the harness; each `WarningDisc` builds its own identical
    1056-vertex mesh; the divisor floors are checked by a text scan, not by a picture, for the reason given in the
    mutants table.
