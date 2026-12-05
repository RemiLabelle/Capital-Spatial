# Motion in outer space: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give `outer_space.tscn` a discreet sense of motion: a travelling belt whose rocks lean, bob and tumble, and a sky whose stars twinkle and pulse, with shooting stars.

**Architecture:** One small GDScript on the belt turns the drawn rocks and their colliders together. Everything else lives in the two existing shaders, driven by `TIME` with whole numbers of cycles per hour.

**Tech Stack:** Godot 4.7.2 (.NET build, GDScript only), GL Compatibility renderer, Jolt physics.

**Spec:** `docs/superpowers/specs/2026-12-04-space-motion-design.md`

## Global Constraints

- Every motion driven by `TIME` uses a whole number of cycles per hour (`rendering/limits/time/time_rollover_secs` = 3600).
- Belt: 2.2 laps per hour. Front rocks lean up to 4 degrees, one lean in 21 to 40 s. Other rocks bob up to 0.8 m, one bob in 14 to 33 s, and tumble 3 times faster (`spin_strength` 3.0).
- Sky (proposition A): twinkle 0.8; pulsing stars in 10 % of 10-degree cells, rays 0.8, brightness 0.8; shooting stars: 6 sectors, 225 per hour per sector, 0.7 s, tail 9 degrees, brightness 0.8, tint (0.65, 0.82, 1.0).
- Godot is run from `C:\Users\mjose\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe` (alias `$G` below), from `nouveau-projet-de-jeu/`.

## Review Focus

1. A rock's lean and bob must not shake while the belt turns: their random phase may not come from the world position. Check frame by frame in the final video.
2. Bobbing rocks must not pop at the edge of the screen: the culling margin must cover the bob (`belt_test` checks it).
3. Nothing may jump when `TIME` wraps at 3600 s (`hour_wrap_test`).
4. A ship touching a front rock is pushed along, not stuck inside it: `SolidRocks` must be an `AnimatableBody3D` turned in `_physics_process`.
5. The sky must stay discreet: shooting stars are thin, short and rare (about one every 25 s in view). Check in the final video.

---

### Task 1: The belt travels, with its colliders

**Files:**
- Create: `nouveau-projet-de-jeu/assets/space/belt/asteroid_belt.gd`
- Modify: `nouveau-projet-de-jeu/assets/space/belt/asteroid_belt.tscn` (script on the root; `SolidRocks` becomes `AnimatableBody3D`; its `editor_description`)
- Test: `nouveau-projet-de-jeu/tests/belt_test.gd`

**Interfaces:**
- Produces: `asteroid_belt.gd` with `@export var laps_per_hour := 2.2` and `static func angle_after(seconds: float, laps_per_hour: float) -> float` (radians, in 0..TAU).

- [ ] **Step 1: Write the failing test** `tests/belt_test.gd` (`extends SceneTree`, quits with 1 on failure). With `Engine.time_scale = 10`, run 600 physics ticks (100 s of game time), then:
  - `test_belt_travels_one_lap_in_27_minutes`: every still rock drawn in `Rocks` (custom data w = 0) is at its start position turned around Y by `2.2 * TAU * t / 3600`, within one tick of travel plus 0.05 m.
  - `test_colliders_travel_with_their_rocks`: every `SolidRocks` collider origin is within 0.01 m of a still drawn rock.
- [ ] **Step 2: Run it and see it fail**: `$G --headless --path . -s tests/belt_test.gd` → FAIL, the rocks have not moved.
- [ ] **Step 3: Implement** `asteroid_belt.gd`: accumulate `delta` in `_physics_process` and set `rotation.y` of `Rocks` and `SolidRocks` to `angle_after(...)`. Change `SolidRocks` to `AnimatableBody3D`.
- [ ] **Step 4: Run it and see it pass.**
- [ ] **Step 5: Commit.**

### Task 2: The rocks lean, bob and tumble

**Files:**
- Modify: `nouveau-projet-de-jeu/assets/space/asteroids/asteroid_rock.gdshader` (uniforms `lean_degrees = 4.0`, `bob_metres = 0.8`)
- Modify: `nouveau-projet-de-jeu/assets/space/asteroids/asteroid_rock_material.tres` (`spin_strength = 3.0`)
- Modify: `nouveau-projet-de-jeu/assets/space/belt/asteroid_belt.gd` (`extra_cull_margin` of every rock MultiMeshInstance3D = the material's `bob_metres`)
- Test: `nouveau-projet-de-jeu/tests/hour_wrap_test.gd`, `nouveau-projet-de-jeu/tests/belt_test.gd`

**Interfaces:**
- Consumes: `asteroid_belt.gd` from Task 1.

- [ ] **Step 1: Write the tests.** `belt_test`: `test_bobbing_rocks_are_not_culled_too_early` (every MultiMeshInstance3D under `Rocks` has `extra_cull_margin >= bob_metres`, which is > 0). `hour_wrap_test` (with a window, 480x270, from `PreviewCamera`): a 4x4 probe in a corner encodes `TIME` (R = fract(TIME/3600), G = fract(TIME/60)); fast-forward with `Engine.time_scale` to 3599 s, then step at 1x; `test_nothing_jumps_when_the_shader_clock_wraps`: pixels changing by more than 24/255 between the last frame before the wrap and the first after it are at most 3 times as many as between two ordinary frames, plus 50.
- [ ] **Step 2: Run them and see `belt_test` fail** (no margin yet). `hour_wrap_test` passes today: prove it can fail by removing one `round()` from the new shader code in Step 3 and seeing it fail.
- [ ] **Step 3: Implement** lean (still rocks: custom w = 0) and bob (the others) in `vertex()`. The random phase of a rock comes from `INSTANCE_ID` and `MODEL_MATRIX[3].y` (both unchanged when the belt turns around Y).
- [ ] **Step 4: Run both tests; they pass.**
- [ ] **Step 5: Commit.**

### Task 3: The sky twinkles, pulses and drops shooting stars

**Files:**
- Modify: `nouveau-projet-de-jeu/assets/space/sky/space_sky.gdshader`
- Test: `nouveau-projet-de-jeu/tests/hour_wrap_test.gd` (already covers the sky)

- [ ] **Step 1: Implement** from the spike, keeping only A's parts: `twinkle`, `pulsing_stars`, `shooting_stars` (one per sector turn, no groups, no comet, no breathing, no time offset). Integer hashes (`uint`), so every GPU draws the same sky.
- [ ] **Step 2: Mutate one rate to a non-whole number and see `hour_wrap_test` fail; undo.**
- [ ] **Step 3: Run both tests; they pass.**
- [ ] **Step 4: Commit.**

### Task 4: Check and ship

- [ ] **Step 1:** Measure the frame time from `PreviewCamera` before and after (1920x1080, 600 frames, vsync off). The cost must stay small (under 0.5 ms on this RTX 3060).
- [ ] **Step 2:** Render the final 20 s video (same two shots as the propositions) and check Review Focus 1 and 5 on it.
- [ ] **Step 3:** Fix the spec: the collider of a leaning rock is up to 1.2 m off at the tips of the biggest rocks (not 0.6 m).
- [ ] **Step 4:** Commit and push to `main`.
