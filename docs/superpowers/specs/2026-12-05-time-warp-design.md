# Time warp: design

Date: 2026-12-05. Size: a small change (one new, self-contained scene; nothing else in the game changes).
Approved in the conversation.

## Why

The game needs a fast-travel cut scene. This scene is the warp itself. The cut scene shows it through a
SubViewport and calls one method. The warp speeds up, travels, slows down, then fades away completely so that
what is behind it shows through.

## Approaches

**The look.** Four browser previews were played side by side: A classic streaks, B snap jump, C wormhole
tunnel and D starbow. **Picked: C, wormhole tunnel.**

**The build.** Three ways to draw C were designed and probed on a scratch project with Godot 4.7.2
Compatibility, on native OpenGL and on ANGLE (RTX 3060). They were then judged for fidelity to the preview,
renderer cost and testability:

- **One per-pixel canvas shader on a ColorRect.** It had the most faithful travel frame. It cost 2.1 to 4.2 ms
  GPU at 1080p, 17 to 35 times the others, and its radial morph turned the gathering into a hollow vortex.
- **A 3D scene: Camera3D with MultiMesh streaks.** It was the cheapest at 0.12 ms. But Compatibility's 3D path
  crushes faint light (ALBEDO 0.05 reads back as 8/255; the 2D path gives 13), and it needs the most setup.
- **GPUParticles2D with a stateless process shader.** It was the closest to the preview at 0.24 ms. But the
  particle system adds lifecycle settings and a transform-feedback pass that do nothing here.

**Picked, by all three judges:** the particles design's stateless star maths, drawn with a
MultiMeshInstance2D. The probe drew the same picture at 0.23 ms at 1080p, on native GL and on ANGLE.

## Glossary

- **Warp**: the whole effect; one run is one `play()`.
- **Phase**: idle → form → travel → unravel → fade → gone. Idle is before `play()`; gone is after the fade.
- **Tunnel**: how much tube there is, from 0 (loose stars) to 1 (every star on the tube wall).
- **Travelled**: the distance flown, the integral of speed. **Spin angle**: how far the tube has turned.
- **Far end**: the point the tube runs to. **Sway**: its slow drift around the centre.
- **Streak**: a star drawn from where it is (head) to where it was 0.05 s earlier (tail). On the spinning
  tube the tail also trails the spin: its angle is 0.1 s of spin behind the head's.
- **Host**: the scene that holds the warp in a SubViewport for the cut scene.

## Goals

1. **Idle.** Before `play()`, about 1,000 stars drift slowly toward the viewer at 0.35 units/s: small white
   dots with faint tinted halos, on opaque black.
2. **One run.** `play()` runs the warp once:
   - **Form, 2.4 s.** Speed goes from 0.35 to 18.2 units/s (cubic ease-in). Each star slides in a straight line
     from its spot onto the tube wall (radius 0.42) at its own angle (smoothstep). The tube spins up to
     0.9 rad/s and the streaks lengthen. The glows tint by thirds of the wall: teal `#2fe0c8`, blue `#4f86ff`,
     violet `#a565ff`. Ten faint rings (`#5f8dff`) rush along the walls. A white-violet core glows at the far
     end, which sways (sin 0.9 t × 10 % of the width, cos 0.7 t × 8 % of the height). Each point follows the
     sway by (depth / 5)^1.5.
   - **Travel, 3.2 s.** The full tube at constant speed.
   - **Unravel, 2.2 s.** Speed eases out (cubic) back to 0.35. The tube comes apart (smoothstep) and its spin
     dies with it.
   - **Fade, 1.4 s.** The whole picture fades to fully transparent (smoothstep).
   - **Gone.** Every pixel of the SubViewport is (0, 0, 0, 0), and the warp hides itself.
3. **`finished`.** It is emitted exactly once per run, on the frame the picture is gone.
4. **Retrigger.** `play()` during a run does nothing, and `play()` after gone plays it again from the start.
   Two runs with the same calls draw identical frames.
5. **Durations.** The phase durations can be edited in the inspector, each at least 0.05 s. A run keeps the
   durations it started with.
6. **Respawn.** A star that comes back far away gets a new spot, angle and brightness, as in the preview, so
   no lane repeats during travel.

## Non-goals

No sound, camera shake or concepts A, B and D. The cut scene itself is not part of this: what sits behind the
warp and when to call `play()`.

## Anti-goals

- **No jumps.** Nothing jumps at a phase boundary, when the distance wraps, or when Godot restarts `TIME`
  every hour (no warp shader reads `TIME`).
- **No leftovers.** The fade leaves no dark fringe or halo, and nothing remains once the warp is gone.
- **No cost.** It stays under about 0.3 ms GPU at 1080p on the dev machine, and nothing is drawn once it is
  gone.
- **No frame-rate dependence.** The picture at a given moment does not depend on the frame rate.

## Constraints

- **Engine.** Godot 4.7.2 .NET, GDScript only, GL Compatibility. It must work on native OpenGL and on ANGLE.
- **Resolution.** The project stretches `canvas_items` from 1152×648, so a full-screen `stretch = true`
  container renders at about 1152×648. The host sizes its SubViewport itself.
- **GLSL `%`.** No negative int operand ever goes to GLSL `%`: the NVIDIA driver returned -1 % 21 = 3.
- **Tools.** crapper, dryer and mutator do not read `.gd` or `.gdshader`. CRAP, duplication and mutation are
  handled by hand (see Builder's calls).

## Design

Under `nouveau-projet-de-jeu/assets/space/warp/`:

- **`warp_timeline.gd`** (Resource, pure). It holds the durations and one `locate(t)` that returns the phase
  and the progress in it. Each channel is a row of `[from, to, ease]` per phase: speed, tunnel, fade. It
  computes travelled (the closed-form integral of speed), the spin angle (0.9 × the integral of tunnel) and
  the sway. Every number of the look that is a decision lives here once.
- **`warp_tunnel.tscn`** (Node2D, `warp_tunnel.gd`). Its whole state is two numbers: `clock` and
  `played_at`. It offers `play()`, `is_playing()` and `signal finished`. Each frame it sends one dictionary
  of uniforms to both shaders, and it hides itself once the warp is gone.
  - **Backdrop.** A full-view quad with a canvas shader: black with alpha = fade, plus the rings (skipped when
    tunnel is 0) and the far-end glow.
  - **Stars.** A MultiMeshInstance2D of 1,000 unit quads. Its canvas vertex shader places each star from
    `INSTANCE_ID` and the uniforms (head, tail, widths, colour). Its fragment shader draws a round-capped glow
    line and a white core, and adds light without touching alpha.
- **`warp_view.tscn`** (the host). A transparent SubViewport sized from the window, with a render-scale export,
  shown by a container. The cut scene instances this; the tests do too.
- **Alpha.** Straight alpha. The backdrop writes black with alpha = fade, and the stars add light with alpha 0.
  The container's default blend then gives light × fade + behind × (1 − fade), which is the preview's fade.

## Tests

- **`tests/warp_timeline_test.gd`** (pure, headless). Each phase follows the last at the default and custom
  durations. Speed rises, holds, then falls. The tube forms then unravels, and the fade ends at exactly 0.
  Nothing jumps. The derivative of travelled equals speed. Before `play()` the stars drift at idle speed. A
  run keeps its durations, and `finished` can never be lost.
- **`tests/warp_test.gd`** (with a window, through `warp_view.tscn`, seeking straight to moments):
  - **One run.** It plays once and ends gone: `finished` fires once, total × 60 ± 1 frames after `play()`, and
    every pixel is 0.
  - **Retrigger.** `play()` mid-run changes nothing: side-by-side frames are identical. `play()` after gone
    plays it again.
  - **The look.** Idle stars are dots. In travel the streaks show all three hues. The far end glows and sways,
    and the tube turns.
  - **The fade.** Alpha follows the smoothstep.
  - **Stillness.** Nothing jumps when the distance wraps, and a frozen moment stays still.
  - **Wiring.** Two instances are independent, and every uniform the script sets exists in its shader.

## Builder's calls

- **Driver.** A pure function evaluated in `_process`, with no AnimationPlayer or Tween. The distance has to be
  integrated anyway, and a stateless function makes retriggering and the tests exact.
- **Hot core.** Godot has no max blend, so summed streaks make the travel core a little whiter than the
  preview's. At t = 4.0 at 1080p the white disc's equivalent radius is 0.2155 H against the preview's 0.205 H.
  The near streaks make that disc, so dimming only the far ones changes nothing (measured). One gain dims the
  streaks while the tube is there. It is tuned once so that the radius matches the preview's.
- **Resolution.** The host renders at window size by default, with a render scale for weaker machines.
- **Mutation and CRAP.** A sed mutation loop runs over `warp_timeline.gd` against the pure test, and a few
  hand-picked shader mutants run against the picture tests. Both are kept outside the repo. GDScript functions
  stay at a complexity of 2 or less where possible, and every branch above that gets a named test.
