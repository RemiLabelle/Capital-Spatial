# Opening Cutscene Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the game's opening cutscene (taxi, bill, walk, yes, roof launch, first person, warp, belt) as one
cutscene scene with one `opening` timeline on the course slides' classes, ending with the player flying the Titan
in third person.

**Architecture:** `opening.tscn` (root `CutsceneController`, one camera, one AnimationPlayer) is instanced in
`intro.tscn` beside a `LevelSwitcher` holding the city and the belt and the player Titan. Acting is Blender
one-shot clips placed by animation-playback tracks; small `[Tool]` C# components (`Subtitles`, `Glance`,
`HeldProp`, `LevelCue`) are keyed and keep no state. The level changes on a keyed cue under the opaque warp; on
`Gameplay` the Titan's own spring-arm camera eases out from the pilot's eyes.

**Tech Stack:** Godot 4.7.2 .NET (C#, net8.0), GL Compatibility, Jolt; Blender 5.2 (Python); ffmpeg for sounds
and renders; GDScript `SceneTree` tests.

**Spec:** `docs/superpowers/specs/2026-12-06-opening-cutscene-design.md` (read it first; the concept is
`docs/superpowers/specs/2026-12-06-opening-concept-C.mp4`, and its staging values are in the untracked
`nouveau-projet-de-jeu/preview_opening/director.gd`, functions `_concept_c`, `walk_and_talk`, `_departure`,
`_to_space`).

## Global Constraints

- Work in `C:\Users\Remi\Downloads\jeux-3d-02-esc-remilabelle\.claude\worktrees\opening`, branch
  `opening-cutscene`. Paths below are under `nouveau-projet-de-jeu/` unless they start with `docs/`.
- Godot: `C:\Users\Remi\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe`
  (`$GODOT`). Blender: `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe` (`$BLENDER`). ffmpeg:
  `C:\Users\Remi\Downloads\ffmpeg-7.1.1-essentials_build\bin\ffmpeg.exe` (`$FFMPEG`). Python is not on PATH: use
  Blender's Python for scripts.
- Before any test: `dotnet build "Nouveau projet de jeu.sln"`, then `$GODOT --headless --path . --import`.
  A headless test runs as `$GODOT --headless --path . -s tests/<name>.gd`; a windowed one drops `--headless` and
  adds `--resolution 1152x648`. Tests follow the repo's pattern (`extends SceneTree`, `check()`, `const TESTS`,
  `logged_errors.gd`, a watchdog; see `tests/game_flow_test.gd`); engine errors and warnings fail a test.
- The slide classes (`AudioCue`, `AudioManager`, `AudioPlayerPool`, `GameState`, `GameManager`, `CameraManager`,
  `CutsceneController`) and `CinemaOverlay`, `CutsceneCamera`, `CutsceneTiming`, `SeatedPose`,
  `titan_pilot.tscn` are used as they are and not edited.
- C# style: file-scoped namespaces (`CapitalSpatial.Cutscenes`, `CapitalSpatial.Game`, `CapitalSpatial.Ship`),
  no `private` keyword, `_camelCase` fields, exports as public auto-properties with a `///` line (meaning, unit),
  `[Tool] [GlobalClass]` on designer-facing nodes, keyed setters store and the node applies once per frame at
  `CutsceneTiming.AfterTimeline`, nothing accumulates deltas, about 120 columns.
- No time, duration or beat of the cutscene in C#. The controller knows no level, player, subtitle or volume.
- No run-time arm IK for gestures. `SeatedPose` on a seat's marks is allowed.
- Timeline keys sit on the 1/30 s grid; no track path ends in a resource; RESET holds the idle state.
- The dialogue is the spec's eighteen lines, word for word, with French typography (« », …, non-breaking spaces
  before : ? !).
- The city scene `neon_city.tscn`, `outer_space.tscn`, the warp's files and the project's main scene are not
  edited. The Titan's three existing clips and rest pose do not change.
- Commits name their files (never `git add -A` or `git add .`) and end with
  `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`.
- `preview_opening/` is throwaway and stays untracked.

## Review Focus

1. **The player presses Enter (skip) during the dip to black, mid-warp, or in the last second.** Expected: the same
   ending as watching, no warp, subtitle, bar or sound left. Pinned in Task 12 (`skip_reaches_the_same_ending`
   at 5 s, 60 s, 72 s, mid-warp and 0.5 s before the end).
2. **The window is not 16:9 or is resized during the run** (21:9, 4:3). Expected: subtitles stay inside the frame
   between the bars and wrap instead of clipping. Pinned in Task 3 (`subtitles_fit_other_aspects`).
3. **The player holds movement keys through the hand-over.** Expected: no input acts before `Gameplay`, the ship
   does not lurch on the first gameplay frame, and the pull-out is not broken by turning. Pinned in Task 10
   (`held_keys_start_gently`) and Task 11 (`pull_out_while_turning_stays_outside_hull`).
4. **A slow frame or a lost-focus pause during the warp.** Expected: the warp and the timeline stay together and
   the belt is shown when the warp clears. Pinned in Task 12 (`warp_and_timeline_agree_after_a_stall`).
5. **The intro scene is freed or reloaded mid-cutscene, or the opening is asked to play twice.** Expected: the
   state returns to `Gameplay`, nothing leaks, and a second play does not start over the first. Pinned in Task 12
   (`freed_mid_run_and_double_play`).

---

### Task 1: Merge the Eve-entry tip and prove the base

**Files:** none created; Test: existing `tests/game_flow_test.gd`.

**Interfaces:** Produces: `SeatedPose` (exports `Seat`, `LeftFoot`, `RightFoot`, `LeftHandRest`, `RightHandRest`,
`LeftHandBrace`, `RightHandBrace`, `Brace`) and `assets/space/titan/titan_pilot.tscn` available on this branch.

- [ ] **Step 1:** `git merge worktree-eve-entry` (a local branch; do not fetch or push). Resolve nothing by
  guessing: if it conflicts, stop and report.
- [ ] **Step 2:** Build, import, run `tests/game_flow_test.gd`. Expected: PASS.
- [ ] **Step 3:** Check the spec's open assumptions that need no new code, in a throwaway script under
  `preview_opening/`: (a) an animation-playback track chains two clips of one AnimationPlayer with no rest-pose
  frame between them; (b) the Oublix roof is flat within 0.3 m over a 12 m disc at about (196, ·, −366), and note
  its height; (c) hiding a running `WarpView` and showing it again lets `warp.play()` run cleanly. Write the three
  results at the top of this plan under "Findings"; if one fails, stop and report.
- [ ] **Step 4:** Commit the merge and the findings.

### Task 2: `LevelCue` and `LevelSwitcher`

**Files:** Create `scripts/cutscenes/LevelCue.cs`, `scripts/game/LevelSwitcher.cs`; Test `tests/level_switch_test.gd`.

**Interfaces:** Produces:
- `LevelCue : Node` — `[Signal] Requested(StringName level)`; `public void Request(StringName level)` emits it.
- `LevelSwitcher : Node3D` — `[Export] Godot.Collections.Dictionary<StringName, PackedScene> Levels`;
  `[Export] StringName First`; `public StringName Current { get; }`; `public void Prepare()` (loads and
  instantiates every level, shows `First`); `public void Show(StringName level)` (no-op when it is `Current`).
  Only the current level is in the tree with its environment and lights; the one left is freed with `QueueFree`.

- [ ] **Step 1: Write the failing tests** with two tiny stub level scenes built in the test (each a Node3D with a
  WorldEnvironment and a DirectionalLight3D):
  `cue_emits_once_per_request`; `prepare_shows_first_only` (one WorldEnvironment in the tree);
  `show_swaps` (after `Show("b")`: `Current == "b"`, exactly one WorldEnvironment and one sun in the tree, level a
  freed within 3 frames); `show_current_is_a_no_op`; `show_unknown_logs_an_error_and_keeps_current`.
- [ ] **Step 2:** Run; expected FAIL (classes missing).
- [ ] **Step 3:** Implement both classes.
- [ ] **Step 4:** Run; expected PASS.
- [ ] **Step 5:** Commit.

### Task 3: `Subtitles`

**Files:** Create `scripts/cutscenes/Subtitles.cs`, `assets/cutscenes/opening/subtitles.tscn`; Test
`tests/opening_parts_test.gd` (new, shared by Tasks 3 – 5).

**Interfaces:** Produces: `Subtitles : CanvasLayer` (`[Tool] [GlobalClass]`) with keyed `string Speaker`,
`string Line`; an empty `Line` hides everything. It clears itself when `GameManager.StateChanged` goes to
`Gameplay` and unsubscribes in `_ExitTree`.

Look: bottom centre, the text block's bottom edge at 13 % of the height above the bottom (above a 2.39:1 bar at
16:9), at most 70 % of the width, wrapping; speaker in Neon cyan `#33E6FF` small caps above the line; line in
white with a 2 px dark outline; font size 26 at 648 px high, scaling with the height.

- [ ] **Step 1: Failing tests:** `empty_line_hides`; `shows_speaker_and_line`;
  `subtitles_fit_other_aspects` (at 1152×648, 1512×648 and 864×648, with the longest line
  « Après tout ce que tu as fait pour nous, je ne vois personne d'autre. », the label's rect is inside the
  viewport, at most 70 % wide, and its bottom is at least 12 % above the bottom); `clears_on_gameplay`.
- [ ] **Step 2 – 4:** Fail, implement, pass.
- [ ] **Step 5:** Commit.

### Task 4: `Glance`

**Files:** Create `scripts/cutscenes/Glance.cs`; Test `tests/opening_parts_test.gd`.

**Interfaces:** Produces: `Glance : SkeletonModifier3D` (`[Tool] [GlobalClass]`) with keyed `Vector3 Target`
(global), `float Amount` (0 – 1). Constants: neck 40 % / head 60 %, yaw ±50°, 12° up, 8° down in total. Bones
`Neck`, `Head`. Pure function of the pose, `Target` and `Amount`.

- [ ] **Step 1: Failing tests** on `main_character_business.tscn` playing `Idle` at a fixed frame:
  `amount_zero_changes_nothing` (bone poses equal within 1e-5); `looks_at_target` (target 3 m ahead and 30° left:
  the head's forward is within 3° of the target direction); `clamps` (target straight up, straight down, and
  behind: total pitch ≤ 12° up and ≤ 8° down, yaw ≤ 50°, measured against the clip's pose);
  `same_inputs_same_pose` (apply twice, and after 10 frames at another target then back: equal);
  `chin_stays_out_of_collar` (target at the feet, `Amount` 1, face mesh skinned on the CPU: no face vertex inside
  the torso mesh; use the CPU skinning helper of `tests/seated_pose_test.gd`).
- [ ] **Step 2 – 4:** Fail, implement, pass.
- [ ] **Step 5:** Commit.

### Task 5: Props in Blender: bill, taxi markings, launch pad

**Files:** Create `blender/scripts/models/bill_20.py`, `taxi_markings.py`, `launch_pad.py` (the pattern of
`blender/scripts/models/repair_kit.py` and `blender/scripts/build.py`); outputs `assets/props/bill/bill_20.glb`
+ `bill_20.tscn`, `assets/vehicles/taxi/taxi_markings.glb` + `taxi.tscn`, `assets/props/launch_pad/launch_pad.glb`
+ `launch_pad.tscn`; `scripts/cutscenes/HeldProp.cs` only if a BoneAttachment3D cannot hold the grip offset;
Test `tests/opening_parts_test.gd`.

**Interfaces:** Produces:
- `bill_20.tscn`: root Node3D, origin at the gripped short edge's middle, long axis +Y, 0.156 × 0.066 m,
  two-sided, green, « 20 » on both faces; not a copy of any real banknote.
- `taxi.tscn`: root Node3D `Taxi`; child `Car` (`high_tech_car.tscn`, paint not overridden), `Markings`, and
  `DriverSeat` with the seven `SeatedPose` marks for the kerb-side front seat (start from the preview: car-local
  seat (0.42, ·, −0.45)). Nose −Z as the car.
- `launch_pad.tscn`: root Node3D, deck top at y = 0, 12.5 m radius, lit ring, Neon mark, city palette; a raised
  deck: a closed skirt reaches 9.5 m below the top (the roof under it is stepped, see Findings) with a few pylons
  or braces so it reads as built on the roof.

- [ ] **Step 1: Failing tests:** `bill_size_and_origin`; `taxi_markings_hug_the_body` (every marking vertex is
  2 to 5 mm from the nearest car-body triangle; markings exist on both flanks, the rear and the roof);
  `taxi_paint_untouched` (surface materials of `Car` equal `high_tech_car.tscn`'s); `pad_is_flat_and_sized`.
- [ ] **Step 2:** Run; FAIL.
- [ ] **Step 3:** Write the three model scripts (markings shrink-wrapped onto the body from
  `blender/high_tech_car.blend`: checker band on both flanks, « TAXI » both sides and rear, lit roof sign, taxi
  yellow `#FFC61A`), export, build the three scenes.
- [ ] **Step 4:** Run; PASS. Render one still of each next to a character (`preview_opening/`) and look at it.
- [ ] **Step 5:** Commit scripts, `.glb`, `.import`, scenes.

### Task 6: A build script for the manager and the driver

**Files:** Create `blender/scripts/main_character/build_cast.py`; Test `blender/scripts/tests/test_cast_build.py`.

**Interfaces:** Produces: `$BLENDER -b -P blender/scripts/main_character/build_cast.py` re-exports
`assets/characters/manager/manager.glb` from `blender/manager.blend` and
`assets/characters/taxi_driver/taxi_driver.glb` from `blender/taxi_driver.blend`, copying into the driver every
action of `manager.blend` it lacks, with the export settings of `export.py`.

- [ ] **Step 1: Failing test:** before any clip is added, the script's output has the same nodes, bones, meshes'
  vertex counts, blend-shape names and the ten clips with the same lengths as the committed `.glb` (compare
  through Blender's importer). Also print both characters' bone lengths and report whether the driver's arm and
  shoulder height differ from the manager's by more than 5 mm (Task 7 needs it).
- [ ] **Step 2 – 4:** Fail, implement, pass; `tests/npc_clips_test.gd` and `tests/main_character_test.gd` still pass.
- [ ] **Step 5:** Commit.

### Task 7: The acting clips

**Files:** Create `blender/scripts/main_character/acting.py` (keys the clips by script, as `walk.py` does) and
`blender/scripts/main_character/acting_checks.py`; Modify `blender/manager.blend`, `blender/taxi_driver.blend`,
both `blender/main_character_*.blend` and the four `.glb` (rebuilt); Modify `tests/npc_clips_test.gd`,
`tests/main_character_test.gd` (new clip names and loop flags).

**Interfaces:** Produces these clips on all four characters (lengths in seconds, ±0.1; loops end `-loop` in
Blender and import as looping): `LeanWait` loop 4.0; `PocketSearch` 4.4; `Caught` 2.4; `Unimpressed` 1.6;
`PayBill` 4.2 with marker frames `draw` (hand leaves jacket), `give` (fingers open); `TakeBill` 4.2, same clock
as `PayBill`, `give` on the same frame, `pocket` (hand reaches pocket); `WatchGo` 6.0 (quarter turn left by
1.0 s, held, turn back over the last 0.8 s); `WalkTalk` loop and `WalkListen` loop, 2 × the `Walk` cycle (2.13)
with the `Walk` stride; `StopTurn` 1.6 (ends facing 90° toward the partner: one variant turning left
`StopTurnLeft`, one right `StopTurnRight`); `Ask` 2.6; `Hesitate` 3.6; `Accept` 2.6; `Board` loop, the `Walk`
cycle for a 10° slope. Staging the pairs are authored for: manager and driver facing, 1.10 m between their
origins, meeting point 1.15 m above the ground midway; walkers 0.95 m apart side by side.

Content of each clip: the spec's "Acting" table. Restraint and clipping: the spec's limits.

- [ ] **Step 1: Write `acting_checks.py`** (run by the build; exits non-zero on a failure), using `checks.py`:
  `parts_clear` and `face_clear` on every new clip for each character and outfit; every face handle within the
  largest magnitude it has in the ten existing clips; head pitch within ±8° (`PocketSearch` ≤ 20° down,
  `Hesitate` ≤ 6° up and ≤ 8° down, `Accept` ≤ 6°); `PayBill`/`TakeBill` on the real manager and driver at the
  staged distance: right-hand grip points within 5 mm on `give`, no part of one inside the other; two walkers
  0.95 m apart in `WalkTalk`/`WalkListen`: inner arms never cross; `LeanWait` against the taxi body placed as in
  `taxi.tscn`; feet of `WalkTalk`/`WalkListen` match `Walk`'s foot positions within 5 mm at each contact.
- [ ] **Step 2:** Run the build with the checks and no clips; expected FAIL (clips missing).
- [ ] **Step 3:** Write `acting.py` and key the clips; rebuild the four characters (`build.py`, `build_cast.py`).
  If Task 6 found the driver's proportions differ, fit `TakeBill`'s hand target to the driver.
- [ ] **Step 4:** Checks PASS; the two Godot clip tests PASS with the new names. Render each clip front and side
  (`renders.py`'s pattern) into `preview_opening/` and look at every one: natural, restrained, nothing crossing.
- [ ] **Step 5:** Commit scripts, `.blend`, `.glb`, tests.

### Task 8: The Titan's parked and take-off clips and the throttle

**Files:** Modify `blender/titan.blend`, `assets/space/titan/titan.glb`, `assets/space/titan/titan_pilot.tscn`
only by an inherited scene (do not edit it: create `assets/space/titan/titan_pilot_controls.tscn` inheriting it,
with the brace marks moved); Create `blender/scripts/titan_clips.py`; Test `tests/titan_clips_test.gd`.

**Interfaces:** Produces on `titan.glb`'s AnimationPlayer: `parked` (1.0, looping, static), `parked_hatch_open`
(2.03), `parked_hatch_close` (2.03), `take_off` (4.5: gear folds 0 – 1.53, turbines swing 1.5 – 4.03; ends in the
rest pose). A node `Throttle` (a lever at the pilot's right hand; modelled only if the cockpit has none, else an
empty on the existing one). `titan_pilot_controls.tscn`: `RightHandBrace` on `Throttle`, `LeftHandBrace` on the
yoke or left armrest.

- [ ] **Step 1: Failing tests:** the three old clips' tracks and lengths unchanged and the rest pose unchanged
  (`LandingGear.y == 0.56`, engines' rotation identity, hatch shut); `parked` holds `LandingGear.y == 0`, the
  four engines at 90° about X, hatch shut, on every frame; `parked_hatch_*` move only the hatch and hold the rest
  parked; `take_off` starts in the parked pose, ends in the rest pose, the gear is fully up before the engines
  have turned 10°; playing `parked` then `take_off` through an animation-playback track shows no frame with the
  gear up before `take_off` starts; with `Brace` 1 the pilot's right wrist is within 1 cm of `Throttle`.
- [ ] **Step 2 – 4:** Fail; write `titan_clips.py` (adds the clips from the existing actions, reversed where
  needed, and the lever) and re-export with the settings that reproduce today's `.glb`; if they cannot be
  reproduced, compose the four clips in `titan_import.gd` instead and say so in the commit; pass. The Eve-entry
  tests still pass.
- [ ] **Step 5:** Commit.

### Task 9: Sounds

**Files:** Create `tools/make_opening_sounds.sh`, `assets/cutscenes/opening/sfx/*.wav`,
`assets/cutscenes/opening/cues/taxi_settle.tres` (`AudioCue`); Test `tests/opening_parts_test.gd`.

**Interfaces:** Produces WAVs (44.1 kHz, 16-bit, peaks ≤ −3 dBFS): loops `city_air`, `taxi_hover`, `roof_wind`,
`cockpit_hum`, `turbine_spool`; one-shots `taxi_settle`, `taxi_away`, `step_a`, `step_b`, `bill`, `hatch`,
`lift_off`, `warp`, `arrival`. Loops have loop points set in their `.import`.

- [ ] **Step 1: Failing test** `opening_sounds_exist_and_are_sane` (every file loads, format, peak, loops loop,
  the cue's stream is `taxi_settle`).
- [ ] **Step 2 – 4:** Fail; write the generator from ffmpeg's synthesis filters on the model of the Eve-entry
  generator in `tools/`; listen to each; pass.
- [ ] **Step 5:** Commit.

### Task 10: `TitanFlight`

**Files:** Create `scripts/ship/TitanFlight.cs`; Modify `assets/space/titan/titan.tscn` (script on the
CharacterBody3D root, the seated pilot `titan_pilot_controls.tscn` under `Model`); Modify `project.godot` only if
actions are added (`ship_pitch_up`, `ship_pitch_down`); Test `tests/titan_flight_test.gd`.

**Interfaces:** Produces: `TitanFlight : CharacterBody3D` with exports `MaxSpeed` 60 m/s, `Thrust` 18 m/s²,
`Brake` 24 m/s², `TurnRate` 55 °/s, `Damping` 0.4 /s. `move_forward`/`move_backward` thrust and brake,
`move_left`/`move_right` yaw, pitch on the new actions (W/S stay thrust). Does nothing unless
`GameManager.Instance.IsGameplay`.

- [ ] **Step 1: Failing tests:** `no_motion_in_cutscene` (input held in `Cutscene`: transform unchanged);
  `thrust_moves_along_the_nose`; `speed_is_capped`; `yaw_turns`; `stops_against_a_rock` (a static body ahead: no
  tunnelling); `held_keys_start_gently` (forward held from before `Gameplay`: speed after the first gameplay
  frame ≤ `Thrust` × delta × 1.5).
- [ ] **Step 2 – 4:** Fail, implement, pass. `tests/belt_test.gd` still passes.
- [ ] **Step 5:** Commit.

### Task 11: `ShipCamera`

**Files:** Create `scripts/ship/ShipCamera.cs`; Modify `assets/space/titan/titan.tscn` (rig `CameraRig` → 
`SpringArm3D` → `Camera3D`); Test `tests/ship_camera_test.gd`.

**Interfaces:** Produces: `ShipCamera : Node3D` on `CameraRig` with exports `Node3D PilotView`,
`SpringArm3D Arm`, `Camera3D Camera`, `float PullOutSeconds` 4.5, `Vector3 ChaseOffset` (0, 5.2, 17.5),
`Vector3 ChaseLookAt` (0, 2, −12), `float ChaseFov` 60, `float PilotFov` 70. Registers `Camera` with
`CameraManager.Instance.RegisterGameplayCamera` in `_Ready`. On `StateChanged` `Cutscene` → `Gameplay` it starts
at `PilotView` (looking along −Z, `PilotFov`) and eases to the chase view; the path leaves the cabin forward and
up through the canopy glass, then arcs back. The arm excludes the ship's body. Without a preceding cutscene it
is at the chase view.

- [ ] **Step 1: Failing tests:** `registers_itself`; `starts_at_pilot_view` (first gameplay frame: camera global
  transform equals `PilotView`'s within 1 mm and 0.1°, fov 70); `ends_at_chase`; `path_crosses_glass_only`
  (sample the path every 1/60 s; segments between samples intersect no triangle of `Hull`, `Cockpit`, engines or
  the pilot's meshes; trimesh built in the test); `pull_out_while_turning_stays_outside_hull` (same, with the
  ship yawing at `TurnRate`); `arm_shortens_against_a_rock`; `chase_view_without_cutscene`.
- [ ] **Step 2 – 4:** Fail, implement, pass.
- [ ] **Step 5:** Commit.

### Task 12: The scenes and the flow, with a stub timeline

**Files:** Create `assets/cutscenes/opening/opening.tscn`, `intro.tscn`, `scripts/game/IntroLevel.cs`,
`assets/cutscenes/opening/opening_preview.tscn`; Test `tests/opening_flow_test.gd`.

**Interfaces:** Consumes Tasks 2 – 5, 8, 10, 11 and `CutsceneProbe`. Produces:
- `opening.tscn` with the spec's tree and node names exactly (`Stage/City/{Taxi,Hero,Manager,Driver,RoofPad,Pilot}`,
  `Stage/Ship/Titan/Pilot`, `Arrival`, `Camera`, `Overlay`, `Subtitles`, `Warp/WarpView`, `LevelCue`, `Sound/*`,
  `Trigger`, `Timeline`). `Timeline` has `RESET` (idle: stage hidden and process-disabled, overlay clear, no
  subtitle, warp hidden) and a stub `opening` of 14 s holding only: stage on at 0 and off at the end, warp shown
  and `WarpView.warp.play()` called at 1.0, `LevelCue.Request("belt")` at 4.0, warp hidden at 10.2, the prop
  Titan at `Arrival` from 4.0, the camera at its `PilotView` from 4.0.
- `IntroLevel : Node3D` — exports `LevelSwitcher Levels`, `CutsceneController Opening`, `LevelCue Cue`,
  `Marker3D Arrival`, `TitanFlight Player`, `bool PlayOnStart` true. `_Ready`: `Levels.Prepare()`, player hidden
  and out of physics, then after the first drawn frame `await Opening.PlayOpening()`. On `Requested`:
  `Levels.Show(level)`. On `StateChanged` to `Gameplay`: `Levels.Show("belt")`, player at `Arrival`'s global
  transform, shown, in physics.
- `intro.tscn`: `Levels` (`city` = `neon_city.tscn`, `belt` = `outer_space.tscn`, `First` = `city`), `Opening`,
  `Player` (`titan.tscn`). `Arrival` is placed among the belt's rocks: no rock within 12 m, a clear lane 80 m
  ahead, rocks within 60 m in view (start from `_to_space` in the preview).

- [ ] **Step 1: Failing tests:** `structure_per_slide_29`; `flow` (`Cutscene` → cutscene camera current → end →
  `Gameplay` → ship camera current → `Finished` once → belt shown, city gone, player at `Arrival` within 1 mm,
  stage hidden and inert, overlay, subtitles and warp not drawing, no player in `Sound` playing);
  `trigger_plays_it` (`PlayOnStart` false; a layer-1 body enters `Trigger`); `cue_heard_once`;
  `skip_reaches_the_same_ending` (skip at stub times 0.5, 2.0, 5.0 and 0.5 s before the end; later re-timed in
  Task 15 to 5, 60, 72 s, mid-warp and end − 0.5); `input_only_after_the_ending`;
  `warp_and_timeline_agree_after_a_stall` (one 0.5 s frame during the warp: when the timeline ends the warp is
  gone and the belt is shown); `freed_mid_run_and_double_play` (free `intro` mid-run → `Gameplay`, no error; a
  second `PlayOpening` during a run does not restart the timeline; guard it in `IntroLevel`, not the controller);
  `no_slow_frame_at_the_swap` (windowed: no frame over 33 ms from the cue to the end).
- [ ] **Step 2:** Run; FAIL.
- [ ] **Step 3:** Build the scenes and `IntroLevel`. Choose the swap by measuring (belt kept out of the tree and
  added on the cue, or in the tree hidden with environment and lights off); warm the belt's and the Titan's
  shaders during the city part with the Eve-entry warm-up if the merged branch has it, else a small
  `OpeningWarmup` in `scripts/cutscenes/` on the same pattern (one small quad per material, one frame).
- [ ] **Step 4:** Run; PASS. Run `intro.tscn` by hand once: the stub plays, the warp shows, the ship flies.
- [ ] **Step 5:** Commit.

### Task 13: The timeline, part one: the city

**Files:** Modify `assets/cutscenes/opening/opening.tscn`; Create `tools/opening_keys.gd` (an editor script that
writes the `opening` animation's tracks from a table, run once per edit with
`$GODOT --headless --path . -s tools/opening_keys.gd`; the animation saved in the scene stays hand-editable, and
the tool is the record of how the first version was made); Test `tests/opening_timeline_test.gd`,
`tests/opening_acting_test.gd`.

**Interfaces:** Produces `opening` from 0 to the dip to black, with animation markers `arrival`, `fare`,
`manager`, `bill`, `leaves`, `marchons`, `walk`, `yes`, `roof`.

Staging (start values; adjust by eye, keep the tests): taxi in from the east to (104, road + 0.22, −339.6), nose
west; driver at kerb (105.0, −341.5), hero (102.9, −342.3), manager walks from (92, −366) to (103.9, −343.6),
then stands 1.10 m from the driver for the bill; walk lanes z = −344.2 (hero) and −345.15 (manager), west from
x ≈ 101.7 at the `Walk` stride speed; shots as `_concept_c`. Clips per beat: the spec's tables. Glances: hero →
driver, then pockets, then manager; manager → driver, then the taxi until it is out of frame, then the hero
0.8 – 1.5 s later, then « Marchons un peu. ». Bills: manager's visible from `draw` to `give`, driver's from
`give` to `pocket`. Taxi way out: from the kerb into the lane at about z = −336, west, at driving height.
Subtitles: lines 1 – 17 with the spec's timing rule. Sounds: `city_air`, hover, settle (the start effect, by a
method key on `PlayStartEffect`), steps on foot contacts, bill, `taxi_away`. Overlay: letterbox 1 from 0, fade
from black over 0.8 s, dip to black after line 17.

- [ ] **Step 1: Failing timeline tests:** `dialogue_in_order_and_verbatim` (lines 1 – 17 here; 18 in Task 14);
  `line_lengths_and_gaps` (each ≥ 1.2 s + 0.06 s per character, no overlap, gaps 0.3 – 1.2 s except before lines
  4, 8, 16, 17 where up to 3 s); `speaker_talks_during_his_line` (a `Talk*`, `WalkTalk`, `Ask`, `Accept`,
  `Caught`, `PocketSearch` or `Unimpressed` clip on the speaker); `manager_turns_after_the_taxi_is_gone` (the
  taxi leaves the frame 0.8 – 1.5 s before the manager's glance target leaves it; the hero's glance is on the
  manager over that whole span); `taxi_clears_the_street` (the taxi's box, grown 0.4 m, swept every 1/30 s along
  both paths, meets no triangle of `Roads/StreetLamp*`, `TrafficLight*`, `Bollard*`, `RoadGantry*`,
  `Signs/PosterStand*`, `Props/*`, nor a `Traffic` car's box at that time); `city_is_where_the_keys_assume`
  (kerb z, forecourt y 0.25, road y 0.2 within 2 cm; the forecourt strip of the walk is free of props);
  `keys_on_the_grid`; `no_track_ends_in_a_resource`; `reset_is_idle`; `seek_equals_play` (sampled moments: every
  keyed value and each actor's posed bones equal by seek and by play at 30 and 60 fps).
- [ ] **Step 2: Failing acting tests** over the frames each actor is in the camera's frustum, every 1/15 s, CPU
  skinning: `no_self_clipping` (hands, forearms, face against own torso and head); `no_actor_in_another_or_the_taxi`;
  `feet_on_the_ground_and_not_sliding` (within 2 cm; planted foot moves ≤ 3 cm); `bill_is_always_in_a_hand`
  (visible bill's grip edge within 2 cm of the holder's palm, fingers closed) and `bills_meet_at_the_swap`
  (≤ 1 cm, ≤ 5°); `glances_within_limits`; `nobody_from_the_city_in_the_way` (no `People` node within 1.5 m of an
  actor and none crossing between the camera and the actors; if the city's people or traffic differ between two
  runs from load, `IntroLevel` hides `SidewalkElder`, `LobbyErrand` and the kerb-lane cars for the run and the
  test checks that instead).
- [ ] **Step 3:** Run both; FAIL.
- [ ] **Step 4:** Write the keys. Render with `preview_opening/render.sh`'s method adapted to
  `opening_preview.tscn` and watch the part; fix what reads badly (pace, eyelines, framing) until it does.
- [ ] **Step 5:** Both tests PASS; `opening_flow_test` still passes (re-time its stub expectations to the markers).
- [ ] **Step 6:** Commit.

### Task 14: The timeline, part two: roof, take-off, first person, warp, belt

**Files:** Modify `assets/cutscenes/opening/opening.tscn`, `tools/opening_keys.gd`, `tests/opening_timeline_test.gd`,
`tests/opening_acting_test.gd`.

**Interfaces:** Produces the rest of `opening`, markers `take_off`, `first_person`, `warp`, `belt`, and the final
length.

Staging: pad on the Oublix roof at Task 1's measured place, Titan yaw 0 on it; static camera at pad +
(15, 1.7, 12.5), fov 46 easing to 30, aim keyed on the ship; pilot walks from pad + (6.5, 0, 9.5) to the ramp
foot + (0, 0, 8.6), then `Board` up to (0, 0.95, 3.4), hidden inside. Titan: `parked` from the first roof frame,
`parked_hatch_open` as he nears, `parked_hatch_close` once he is in, 1.5 s of spool (`turbine_spool`, engine glow
keyed), lift 4 m in 2.5 s straight up, `take_off` starting when it is 1.5 m up, then the climb along
(0.12, 0.74, −0.66) accelerating until it is under 2 px on screen, then hidden. First person: cut to the prop's
`PilotView`, 3.0 s, fov 70, the ship high over the city pitched up at dark sky, `Brace` 0 → 1 over 1.2 s,
`cockpit_hum` rising. Warp: shown and played by keys, `warp` sound; `LevelCue.Request("belt")` 3.0 s into it; prop
Titan at `Arrival` from the cue; warp hidden 9.2 s after its play key. Belt: 2.6 s; « Wow… » from 0.3 s into it
for 2.0 s; `arrival` tone; letterbox 1 → 0 over the last 1.0 s. The last keys hide the stage and stop the loops.

- [ ] **Step 1: Failing tests** (timeline): `line_18_is_wow`; `roof_camera_never_moves` (position constant from
  `roof` to `first_person`); `tower_behind_the_pad` (the Neon tower's box is in the frame until the ship passes
  the frame's vertical middle); `titan_parked_until_lift_off` (gear y 0, engines 90°, from `roof`'s first frame
  until the lift key; hatch shut before lift); `gear_before_turbines_and_rest_at_the_end`;
  `first_person_at_least_2_5_s` (from the cut to the warp's play key ≥ 2.5 s, ≤ 3.5 s);
  `cue_under_full_opacity` (the warp's opacity channel is 1 at the cue's time, read from `WarpTimeline`);
  `keys_after_the_warp_match_its_length` (warp hidden at play key + `WarpTimeline.total()` ± one frame);
  `prop_at_arrival_and_still_before_the_warp_clears`. (acting): the pilot's feet on the pad and the ramp, no part
  of him in the hatch or hull while boarding; in first person no head or helmet mesh is drawn by the cutscene
  camera and his right wrist reaches `Throttle`.
- [ ] **Step 2:** Run; FAIL.
- [ ] **Step 3:** Write the keys; set the final skip times in `opening_flow_test` (5, 60, 72 s, mid-warp,
  end − 0.5). Render and watch the part and the hand-over into the pull-out; fix until it reads.
- [ ] **Step 4:** All three opening tests PASS.
- [ ] **Step 5:** Commit.

### Task 15: Look, cost, render and hand-over

**Files:** Create `tests/opening_look_test.gd`, `tools/render_opening.sh`; Modify nothing else unless a check fails.

- [ ] **Step 1: Failing look test** (windowed, 1152×648): a still at each marker is not black and differs from
  the previous marker's; subtitles inside the area between the bars at each line's midpoint; a full run from
  `intro.tscn` has no frame over 33 ms after the first second; scrubbing is covered by
  `tests/run_opening_editor_test.sh` on the pattern of `run_city_editor_test.sh` (open, scrub to three markers,
  save twice: the file is unchanged).
- [ ] **Step 2 – 3:** Run, fix what fails, PASS.
- [ ] **Step 4:** Run every test in `tests/` and the Blender tests; all PASS. Diff `CutsceneController.cs` and
  the other slide classes against `worktree-eve-entry`: no change.
- [ ] **Step 5:** `tools/render_opening.sh $GODOT $FFMPEG docs/superpowers/specs/2026-12-06-opening-cutscene.mp4`
  (Movie Maker, 60 fps, 1280×720, with sound, through `opening_preview.tscn`, 8 s of flight after the ending so
  the pull-out is in it). Watch it whole against the spec's beat table and the five fixes; list anything that
  still reads badly in the hand-over message. The mp4 stays uncommitted.
- [ ] **Step 6:** Commit the test and the tool.

## Findings

- (a) PASS. An animation-playback track on a second AnimationPlayer keying `gear_down` at 0 and `hatch_open` at 1.5333 s
  (gear_down's length) chains the Titan's two clips with no rest-pose frame between them. Stepped frame by frame at
  60 fps (219 frames): `LandingGear` goes from y 0.56 down to 0.0004 and never rises again, it stays at its end pose
  across the boundary, and `Hatch` starts turning at frame 94 (boundary about frame 92). Checked with a throwaway
  scene script on the Titan model (`assets/space/titan/titan.glb`, AnimationPlayer at `AnimationPlayer`) run on real
  frames; `seek()` on the director does not apply the sub-player until its next processed frame.
- (b) The roof is stepped: y 93.4 to 101.9 under a 12 m disc at (196, -366) (113 samples, 1 m grid, centre y 101.69,
  median 99.5; levels 83.6, 89.0, 93.4, 96.9, 99.5 around it). Ruling: raised deck, top y = 102.2, closed skirt 9.5 m
  deep; neon_city.tscn is not edited and the pad stays at (196, -366). The best flat centre found (spread 0.000 over
  a 12 m disc) is y 89.0 at about (171, -373), 26 m away; the 93.4 terrace east of the pad is too small. Measured from
  the mesh triangles of `oublix_archive.glb` placed at (186, 0, -352) with identity rotation (top-most triangle
  height per grid point, no physics).
- (c) PASS. A `WarpView` in the tree, `warp.play()`, hidden mid-run for 30 frames, shown again, then `warp.play()`
  again: it keeps running and draws everywhere. After the run finishes, hide, show and `warp.play()` again plays and
  draws. The engine logged no errors or warnings, frees included. Checked in a windowed run
  (`--resolution 480x270 --fixed-fps 60`) with a throwaway script on the warp test harness.
- `game_flow_test` and the frame-stepping tests need `--fixed-fps 60`. The CPU skinning helpers `skinning()` and
  `skin()` live inside `tests/seated_pose_test.gd`, and there is no shader warm-up class in `scripts/cutscenes`.
