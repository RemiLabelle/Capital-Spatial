# Eve entry cutscene Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The Titan's entry into Eve's atmosphere as a 15.2 s one-take cutscene (the picked concept C, Neon-cyan
plasma, over one flat sea), built in C# on the course slides' patterns: the audio, game-state and camera managers
as autoloads, and one cutscene scene whose `opening` animation holds all the timing.

**Architecture:**
- **Course skeleton.** The slides' classes (`AudioCue`, `AudioManager` + `AudioPlayerPool`, `GameState`,
  `GameManager`, `CameraManager`, `CutsceneController`), three autoloads and a bus layout.
- **Components.** Small `[Tool]` C# nodes, each owning one look: camera, overlay, flight world, cloud deck, seated
  pose, ship buffet and seven plasma parts under one `EntryPlasma` hub. Keyed setters store; each component applies
  once per frame after the timeline; everything that moves on its own reads the timeline's position.
- **Scene.** `eve_entry.tscn`: the controller at the root, a `Stage` (world + ship) hidden until played, the camera,
  the overlay, the sound players, the trigger and the `Timeline` AnimationPlayer (`opening`, `RESET`).

**Tech Stack:** Godot 4.7.2 .NET (C#, net8.0, Godot.NET.Sdk 4.7.2), GL Compatibility on native OpenGL and ANGLE,
Jolt; GDScript `SceneTree` tests with small C# helpers; ffmpeg for sounds and renders.

**Spec:** `docs/superpowers/specs/2026-12-06-eve-entry-cutscene-design.md` (read it first; this plan argues from it).

**Deferred to the user:** the design's footrest branch (if a frame shows his feet, model a faceted footrest in
`titan.blend`). The Titan's model source is not in the repo, so Task 11 stops and asks instead of building it.

## Global Constraints

- **Where.** A worktree `.claude/worktrees/eve-entry` on branch `worktree-eve-entry` (the name the session's
  worktree tool gives it), made from `origin/main` (44ef98b or later) with superpowers:using-git-worktrees. Its
  first commit holds the design, its sheet
  (`docs/superpowers/specs/2026-12-06-eve-entry-concept-C-sheet.png`) and this plan, copied from the main checkout.
  The main checkout (with its uncommitted `project.godot` and untracked mp4s) is never written to.
- **Paths.** Godot and git commands run from `nouveau-projet-de-jeu/` in the worktree; paths below are relative to
  it unless they start with `docs/`, `unit-tests/` or a drive.
- **Tools.**
  - `$G` = `C:\Users\Remi\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe`.
  - `$FF` = `C:\Users\Remi\Downloads\ffmpeg-7.1.1-essentials_build\bin\ffmpeg.exe`.
  - Python is `py -3.12`. The slides are `C:\Users\Remi\Downloads\note_jeu\slides.pdf` (read with mingw64
    `pdftotext -layout`; never copied into the repo).
- **Preview (read only).** `P` = `C:/Users/Remi/Downloads/jeux-3d-02-esc-remilabelle/.superpowers/eve-entry-preview/cutscene`.
  Its scene is `P/concept_c/concept_c.tscn`. Preview frames for comparison are cut from
  `C:/Users/Remi/Downloads/jeux-3d-02-esc-remilabelle/docs/superpowers/specs/2026-12-06-eve-entry-concept-C-one-take.mp4`
  (30 fps, 1280×720) with `$FF -ss <t> -i <mp4> -frames:v 1 <png>`, into a scratch folder.
- **Build and import.** `dotnet build "Nouveau projet de jeu.sln" -nologo -v q` before every Godot run;
  `$G --headless --path . --import` after creating any script, shader, scene or resource. Commit the `.uid` files.
- **Namespaces.** `CapitalSpatial.Audio` (`scripts/audio`), `CapitalSpatial.Game` (`scripts/game`),
  `CapitalSpatial.Cutscenes` (`scripts/cutscenes`), `CapitalSpatial.Cutscenes.Plasma` (`scripts/cutscenes/plasma`).
  File-scoped. Test helpers in `tests/` stay in the global namespace, like `GarbageMeter.cs`.
- **Slide classes** keep the slides' code and style (`private`, `[Export] private`, `?`, `null!`), with
  `#nullable enable` on line 1 of every slide class except `GameState.cs` (its only deviation is the namespace); the
  only deviations are the spec's table "The course classes".
- **Every other C# file** follows the repo: no `private` keyword; `_camelCase` fields; exports are public
  auto-properties or properties with a backing field, under `[ExportGroup]`, each with a `///` line giving meaning,
  unit and special values; units in the range hint suffix (`suffix:m`, `suffix:°`, `suffix:s`); `[Tool] [GlobalClass]`
  on designer-facing nodes; mistakes in `_GetConfigurationWarnings`; `StringName`s cached in `static readonly`
  fields; no `?` annotations (Nullable stays off); lines up to about 120 columns.
- **Frame order and time.**
  - Keyed setters store the value. In the editor (`Engine.IsEditorHint()` and inside the tree) they also apply at once.
  - At run time each component applies once per frame in `_Process`, with `ProcessPriority =
    CutsceneTiming.AfterTimeline` (100) set in `_Ready`. The `Timeline` keeps priority 0.
  - Anything that moves on its own reads the timeline's position through an exported `AnimationPlayer Timeline`
    and `CutsceneTiming.Position(Timeline)` (Task 3), which gives 0 when the timeline is unset or has no assigned
    animation: reading `CurrentAnimationPosition` then logs an engine error. No component adds up `delta`. No
    `GD.Seed`, `GD.Randf`, `GD.Randi`, `GD.RandRange` (except the slide's line in `AudioPlayerPool`), `Time.Get*` or
    `DateTime` in `scripts/cutscenes`.
  - Outside a run nothing of the cutscene processes. Components under `Stage` are covered by its disabled process.
    `Camera` and `Overlay`, outside `Stage`, have no clock. During a run they process every frame: in the game they
    subscribe to `GameManager.Instance.StateChanged` in `_Ready`, as slide 25's `CameraManager` does (every autoload's
    `_Ready` runs before any `_Ready` of a main scene's nodes, so the slide's `GameManager`, which sets `Instance` in
    `_Ready`, has done so when the preview, run as the main scene, subscribes; in `_EnterTree` it would find it null),
    and call `SetProcess(true)` on `Cutscene`, which `PlayOpening` raises before `Play`, so both are in the frame's
    process list before the timeline's first write. In `_ExitTree` they unsubscribe and call `RequestReady()`, so a
    node that leaves the tree and comes back subscribes again, and never twice; the overlay builds its rects on the
    first `_Ready` only. Outside a run their setters call `SetProcess(true)` when they store a
    new value, and `_Process` calls `SetProcess(false)` after applying only when no run is on
    (`!IsInstanceValid(GameManager.Instance) || GameManager.Instance.State != GameState.Cutscene`). Why: Godot fixes
    a frame's process list before the pass, so a node switched on by a keyed setter during the Timeline's step
    first runs on the next frame; toggling per value would apply the camera and overlay on alternate frames only.
  - No light under `Stage` is shown or hidden during a run, and no omni or spot light casts shadows: lights fade by
    energy only. Which light types are present picks the shader variants, and a variant first drawn mid-run
    stalls that frame (see "Engine facts").
- **Editor rule.** Drawn effects are internal children (`AddChild(node, false, InternalMode.Front)`, no `Owner`)
  built in `_Ready`, with materials `Duplicate()`d from the exported template the scene saves. Changes to another
  scene's nodes (the Titan's cabin lights and cockpit materials, collider removal) happen only when
  `!Engine.IsEditorHint()`.
- **Shaders.** No `TIME`, `SCREEN_UV`, `VIEWPORT_SIZE` or `hint_depth_texture` in any shader under
  `assets/cutscenes/` (the game's `sea.gdshader`, used by the ocean material, is outside this rule). No negative int
  reaches `%`; hashes are `uint`; no function named `mix`; every divisor has a floor (`max(x, 1e-4)`);
  `smoothstep(lo, hi, x)` always with `lo < hi` (write `1.0 - smoothstep(lo, hi, x)` for a falling edge).
- **Haze.** One colour written three times: `sky_horizon_color` = `ground_horizon_color` = `fog_light_color`. No
  shared `.tres` is edited, in the editor or at run time.
- **Window.** `project.godot`'s window stays 1152×648; renders pass `--resolution`.
- **Values (spec).** Cutscene length 15.2 s. Trigger: a 50 m `SphereShape3D`, `collision_layer` 0, `collision_mask`
  1, `monitoring` on, `monitorable` off. Cabin render layer 20 named `cutscene_cabin`. Letterbox target 2.39. Loop
  silence -60 dB. Boom -2 dB. Buses: Master (`AudioEffectHardLimiter`, `ceiling_db` -1.5), Music (0 dB → Master),
  SFX (+1 dB → Master). Autoloads in this order: `AudioManager`, `GameManager`, `CameraManager`.
- **Scene paths** (every task uses these names; tracks are relative to `EveEntry`):

```
EveEntry                      CutsceneController   (assets/cutscenes/eve_entry/eve_entry.tscn)
├─ Warmup                     CutsceneWarmup
├─ Stage                      Node3D
│  ├─ World                   FlightWorld          (flight_world.tscn)
│  │  └─ Ground               Node3D
│  │     ├─ Land              eve_land.tscn        (its Sea hidden)
│  │     ├─ Ocean             MeshInstance3D       (PlaneMesh 40000 × 40000, ocean.tres)
│  │     ├─ Sun               DirectionalLight3D
│  │     └─ Clouds            CloudDeck
│  └─ Ship                    Node3D               (entry_ship.tscn)
│     └─ Body                 ShipBuffet
│        ├─ Titan             titan.glb
│        ├─ Pilot             titan_pilot.tscn: Astronaut (+ AnimationPlayer, MainCharacter/Skeleton3D/SeatedPose), Marks/*
│        └─ Plasma            EntryPlasma
│           ├─ BowShock  Wake  Flare  Sparks  HullGlow (HullLight)  CanopyGlow (KeyLight, FillLight)  AlertLamp (Lamp)
│           └─ ContactLight   OmniLight3D
├─ Camera                     CutsceneCamera       (environment = eve_entry_sky.tres)
├─ Overlay                    CinemaOverlay
├─ Sound                      Node: Hum Rumble Roar Wind (loops), Whoosh Crackle Alarm Boom (one-shots)
├─ Trigger                    Area3D (+ Shape)
└─ Timeline                   AnimationPlayer: "opening", "RESET"
```

- **Test files.** Each is a script in `tests/` with a `##` header giving its exact command, and extends
  `tests/cutscene_harness.gd` (Task 1). That harness is `tests/warp_harness.gd`'s pattern without its warp view
  and grey backdrop: `begin()` arms the 300 s watchdog and adds the `tests/logged_errors.gd` logger; `run(test)`
  awaits the test, then one `process_frame`, and fails it on anything logged meanwhile (its frees included);
  `check(ok, name, detail)` passes only when `ok` and `logged.take()` is empty, and prints the repo's
  `PASS  name  (detail)` / `FAIL  name  (detail)`; `finish(TESTS)` fails every name in `const TESTS` that never
  reported and anything logged after the last test, calls `load("res://tests/CoverageFlush.cs").new().Flush()`,
  and quits with 1 on any failure. `_initialize()` calls `begin()`, awaits one `process_frame` (see "Engine
  facts"), awaits `run()` for each test, then calls `finish(TESTS)`.
  - Scenes are `preload`ed as consts. C# is reached by path: `load("res://tests/CutsceneProbe.cs").new()`, nodes'
    exported members by their PascalCase names, the slide classes' private exports by `get("_timeline")`.
  - A share is checked as `count >= fraction * total`, never by dividing.
  - Anything measured on screen (bars, projected positions, frames) uses a `SubViewport` of the stated size,
    because a headless window is 64×64 stretched to a square: the overlay inside a 1152×648 `SubViewport` (the test
    first asserts its visible rect), projections through a `Camera3D` in a 1280×720 `SubViewport` that copies the
    `CutsceneCamera`'s fov, near, far and keep_aspect and takes the sampled transform (`city_traffic_test.gd`'s
    `make_views()`).
- **Headless tests:** `$G --headless --path . --fixed-fps 60 -s tests/<file>.gd` (fixed steps make a played run
  reproducible). **Rendered tests:** `$G --path . --resolution 480x270 --fixed-fps 60 -s tests/<file>.gd`, then the
  same with `--rendering-driver opengl3_angle`. Redirect with `2>&1` into one stream: split streams print engine
  errors out of order.
- **Engine facts.** Measured on 4.7.2 in scratch projects before this plan was written; rely on them.
  - *Tests.* Under `-s`, the autoloads are children of `root` in `_initialize` but not ready: every `Instance` is
    null and global transforms read as identity until the first `await process_frame`, so a test starts its work
    after it. A C# method returning `Task` is invisible to GDScript (calling it is a script error), and a C# `event`
    is not a signal (`connect("StateChanged", …)` logs an error), so tests go through `tests/CutsceneProbe.cs`. A
    C# `[Signal]` connects and can be awaited from GDScript. An exception in an `async void` method reaches the log
    (the logger fails the test); one in a discarded `Task` is lost. GDScript's `var x := node.Method()` on an
    untyped C# node does not compile: write `var x: int = …` or `var x = …`.
  - *Audio.* A player whose bus does not exist reads back `"Master"` and logs nothing. Headless audio runs on wall
    time, not frames: never assert that a sound ended after N frames. After audio tracks have played, a headless
    run can print "ObjectDB instances were leaked at exit" after `quit()`; that is after the verdict and is not a
    failure.
  - *Timeline.* Priority 100 sees the values the Timeline (priority 0) wrote that frame. `Seek(length, …)` while
    playing stops it without `animation_finished`. Every `Seek(x, true)` fires the latest method key and the latest
    audio key at or before `x` again, from a stop too; `Seek(x, true, true)` (update only) is meant to skip method,
    audio and animation-playback tracks (Task 2 proves it). Seeking the Timeline seeks the pilot's clip through the
    animation-playback track. After `stop()`, reading `current_animation_position` logs an error; after a natural
    finish it reads the length. The `ToSignal(…AnimationFinished)` continuation runs inside the signal emission.
    `mixer_applied` fires once per frame after the keys are written. Bezier tracks on `Node:Vector3Prop:x` and
    `Animation.value_track_interpolate` work on C# exports. SceneTree processes a copy of the process list taken
    before the frame: a node switched on by `SetProcess(true)` during the Timeline's step first runs next frame.
  - *Headless.* `RenderingServer.frame_post_draw` never fires and `Engine.get_frames_drawn()` stays 0;
    `DisplayServer.get_name()` is `"headless"`. Await `frame_post_draw` only in windowed tests.
    `PROJECTION_MATRIX[1][1]` is negative under Compatibility (-cot(fov/2)): take its `abs()` before flooring it.
  - *Editor.* `reset_on_save` applies RESET through the C# setters before writing and restores the scrubbed values
    after; internal children are not saved; a duplicated material leaves its saved template alone; a second save is
    byte-identical to the first. The first save of a hand-written scene rewrites bookkeeping only: the header's
    `uid` (and no `load_steps`), each `ext_resource`'s `uid`, a `unique_id` on each node, `libraries/ = …` instead
    of `libraries = {…}`, and every built-in property of a `SkeletonModifier3D` node at its default. To scrub, set
    `assigned_animation` before `seek(t, true)`. A headless save logs a dummy-renderer error from
    `servers/rendering/dummy/` (filter it, as `city_editor_test.gd` does).
  - *Compatibility rendering.* 3D output is not sRGB-encoded: a pixel is value × 255. Filmic, ACES and AgX tonemap
    on both drivers; Reinhard equals Linear unless `tonemap_white` > 1. Glow brightens a `BG_COLOR` background
    about 4× (keep the procedural sky background). `blend_premul_alpha` gives `ALBEDO + (1 − ALPHA) × dst` (ALBEDO
    is not multiplied by ALPHA). A MultiMesh placed by `INSTANCE_ID` in `vertex()` needs `custom_aabb` or it is
    culled. `Camera3D.environment` wins over a `WorldEnvironment`. Every `DirectionalLight3D` draws a sun disc in a
    procedural sky, along its +Z, unless its `sky_mode` is `LIGHT_ONLY`. Light cull masks work. GPU time reads 0
    on ANGLE always and on GL for a few frames.
  - *Titan.* `titan.glb`'s root holds `Hull`, `EngineFrontLeft`, `EngineFrontRight`, `EngineRearLeft`,
    `EngineRearRight`, `Hatch`, `Glass`, `Cockpit`, `LandingGear`, `PilotView`, the lights `CockpitLight`,
    `CorridorLight`, `DashboardLight`, and an imported `AnimationPlayer` (`engines_down`, `hatch_open`, `gear_down`).
    The preview's `Model/…` paths came from `titan.tscn`, which wraps the glb in a `Model` node; this cutscene
    instances the glb, so there is no `Model/`. The seat's collision box (`SeatLeftShape` in `titan.tscn`) reaches
    y 1.69; the visible cushion is the plane y = 1.567 in Titan space (the preview's `dev/clip_check.gd`).
  - *Astronaut.* Root `MainCharacterAstronaut`; `AnimationPlayer` (root_node `..`, autoplay `Idle`,
    `playback_default_blend_time` 0.25, ten looping clips, no RESET); `MainCharacter/Skeleton3D` (35 bones, an internal `PhysicalBoneSimulator3D` child) with the
    meshes `Body`, `Face`, `Helmet` on one Skin. A modifier's pose is visible only inside `modification_processed`;
    `skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)` runs the modifiers at once. CPU skinning:
    the sum over a vertex's four influences of `weight × (pose[bone of bind] × skin.get_bind_pose(bind)) × vertex`,
    in skeleton space.
  - *Shader warm-up.* A material compiles on its first draw (hundreds of ms on GL, seconds on ANGLE). The variant
    depends on which light types reach it (directional, omni, spot), omni/spot shadows, PSSM splits, fog on/off,
    fog mode, sun scatter, whether it is inside a positional light's range, shadow casting (for `vertex()`
    shaders) and MultiMesh instancing; light counts and values do not matter. One frame drawn in the run's exact
    state removes the stall. A cold Godot cache needs a fresh `user://`: no command-line flag exists, but
    `config/use_custom_user_dir=true` with a new `config/custom_user_dir_name` in a throwaway copy does it. NVIDIA's
    GL driver keeps its own cache (`%LOCALAPPDATA%/NVIDIA/GLCache`), so GL is never fully cold; ANGLE is.
- **Staging.** `git add` names every file; never `git add -A` or `git add .`.
- **Commits.** Imperative plain-English subject, no prefix, no period, at most 90 characters; a body with `Why:`,
  `What:` and `Proof:` (the commands run and their PASS counts); the trailer
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **The trigger is hit again.** The ship leaves and re-enters the trigger, or two bodies enter on the same frame.
   One run only. Task 2: `test_two_bodies_on_one_frame_play_once`, `test_trigger_plays_once_for_layer_one`.
2. **Skip at the edges.** Enter is pressed on the run's first frame, twice in a row, or after the ending. Each gives
   the one ending (or nothing after it), never a second `Finished`. Task 2: `test_skip_on_the_first_frame`,
   `test_skip_twice_ends_once`, `test_skip_outside_a_run_does_nothing`.
3. **One long frame.** A hitch of 2 s mid-run (a loading stall). Keys inside the jump fire once, the ending comes
   once. Task 10: `test_a_long_frame_ends_once`.
4. **Freed early.** The scene is freed before it ever plays, or on its warm-up frame. No state change, nothing
   logged. Task 2: `test_freed_before_playing_changes_nothing`; Task 16: `test_freed_on_the_warmup_frame`.
5. **Odd windows.** 4:3, 16:10, 21:9, 32:9 and a 1×1 window. The bars are never negative and make 2.39:1 when the
   window is narrower than that; none when it is wider. Task 3: `test_bars_frame_239`.

---

### Task 1: The course's audio and game-state managers

**Files:**
- Create: `scripts/audio/AudioCue.cs`, `scripts/audio/AudioManager.cs`, `scripts/audio/AudioPlayerPool.cs`,
  `assets/audio/audio_manager.tscn`, `default_bus_layout.tres`, `scripts/game/GameState.cs`,
  `scripts/game/GameManager.cs`, `scripts/game/CameraManager.cs`, `tests/CutsceneProbe.cs`,
  `tests/cutscene_harness.gd` (Global Constraints, "Test files")
- Modify: `project.godot` (`[autoload]`, the `C#` feature the editor adds, `[layer_names]` `3d_render/layer_20="cutscene_cabin"`)
- Test: `tests/game_flow_test.gd` (headless)

**Interfaces:**
- Produces (the slides' members, unchanged):
  - `AudioCue : Resource` [GlobalClass]: `AudioStream? Stream`, `float VolumeDb`, `float PitchVariation`.
  - `AudioManager : Node`: `static AudioManager Instance`, `[Export] private AudioStreamPlayer _musicPlayer`,
    `[Export] private AudioCue? _initialMusic`, `void PlayMusic(AudioCue? cue)`, `void StopMusic()`,
    `void PlayEffect(AudioCue? cue, Vector3 position)`. `EffectPoolSize = 8`; buses `"Music"`, `"SFX"`.
  - `AudioPlayerPool` (sealed, not a node): `AudioPlayerPool(Node owner, StringName bus, int size)`,
    `void Play(AudioCue? cue, Vector3 position)`; players are children of `owner`, in creation order.
  - `enum GameState { Gameplay, Cutscene }` (0, 1).
  - `GameManager : Node`: `static GameManager Instance`, `event StateChangedEventHandler? StateChanged`
    (`delegate void StateChangedEventHandler(GameState previous, GameState current)`), `GameState State`,
    `bool IsGameplay`, `void SetState(GameState next)`.
  - `CameraManager : Node`: `static CameraManager Instance`, `void RegisterGameplayCamera(Camera3D camera)`,
    `void Activate(Camera3D camera)`.
  - `CutsceneProbe : RefCounted` (tests only): `Godot.Collections.Array<string> Transitions` (entries
    `"Gameplay>Cutscene"`), `void Watch()`, `void Unwatch()`.

- [ ] **Step 1: Write the failing test** `tests/game_flow_test.gd`

  Tests (the autoloads are reached as `root.get_node("GameManager")` etc.):
  - `test_autoloads_exist_in_order`: the three nodes exist; their indices under `root` are increasing in the order
    AudioManager, GameManager, CameraManager.
  - `test_buses`: `AudioServer.get_bus_index("Music")` and `("SFX")` ≥ 0; both send to `"Master"`; SFX volume 1.0 dB,
    Music 0.0 dB; Master's effect 0 is an `AudioEffectHardLimiter` with `ceiling_db == -1.5`.
  - `test_music_player_on_music_bus`: `/root/AudioManager/MusicPlayer` is an `AudioStreamPlayer` with `bus == "Music"`.
  - `test_set_state_raises_once`: `probe.Watch()`; `SetState(1)`, `SetState(1)`, `SetState(0)` →
    `Transitions == ["Gameplay>Cutscene", "Cutscene>Gameplay"]`; `State == 0` and `IsGameplay`.
  - `test_camera_handover`: register camera A (current), `Activate(B)` → B current; `SetState(1)`, `SetState(0)` → A
    current.
  - `test_freed_gameplay_camera_is_ignored`: register A, free A, `Activate(B)`, cycle the state → B stays current,
    nothing logged.
  - `test_pool_uses_free_players_then_recycles_round_robin`: a cue with a 1 s generated `AudioStreamWav`;
    `PlayEffect` eight times at positions x = 0..7 → the eight `AudioStreamPlayer3D` children of AudioManager play,
    each at its x; a 9th at x = 8 lands on player index 1, a 10th at x = 9 on index 2 (the slide's `Acquire`).
  - `test_pool_ignores_null`: `PlayEffect(null, …)` and a cue with a null `Stream` change no player.
  - `test_pool_levels`: over 50 plays of a cue with `VolumeDb` -8 and `PitchVariation` 0.15, every player used has
    `VolumeDb == -8`, `MaxDb == -8`, `1 - 0.15 <= PitchScale <= 1 + 0.15`, `Bus == "SFX"`.

- [ ] **Step 2: Run it and see it fail**

  Run: `$G --headless --path . --fixed-fps 60 -s tests/game_flow_test.gd`
  Expected: exit 1 — `FAIL test_autoloads_exist_in_order` (no autoloads yet), the others unreported or failing.

- [ ] **Step 3: Write the slide classes**

  Copy each from its slide (10 to 16, 24 to 26), with only the spec's deviations: the namespace, `#nullable enable`,
  `using Godot;` and the class line around slide 25's members, and in `AudioPlayerPool.Play` the line
  `player.MaxDb = cue.VolumeDb;` right after `player.VolumeDb = cue.VolumeDb;`. `audio_manager.tscn` is slide 14:
  root `AudioManager` (script `AudioManager.cs`, `_musicPlayer` = `MusicPlayer`), child `MusicPlayer`
  (`AudioStreamPlayer`, bus `Music`). `default_bus_layout.tres` holds the three buses with the values above.
  `CutsceneProbe.Watch` subscribes a handler to `GameManager.Instance.StateChanged` that appends
  `$"{previous}>{current}"`.

- [ ] **Step 4: Register the autoloads**

  In `project.godot`: `[autoload]` `AudioManager="*res://assets/audio/audio_manager.tscn"`,
  `GameManager="*res://scripts/game/GameManager.cs"`, `CameraManager="*res://scripts/game/CameraManager.cs"`;
  `[layer_names]` `3d_render/layer_20="cutscene_cabin"`; keep the `C#` feature the editor adds. Build, import.

- [ ] **Step 5: Run the test and see it pass**

  Run: `$G --headless --path . --fixed-fps 60 -s tests/game_flow_test.gd` — Expected: every test PASS, exit 0.
  Also run `tests/hud_test.gd` headless: it still passes (the HUD's own `GameState` is untouched).

- [ ] **Step 6: Commit**

  ```bash
  git add project.godot default_bus_layout.tres assets/audio/audio_manager.tscn scripts/audio/*.cs scripts/audio/*.uid scripts/game/*.cs scripts/game/*.uid tests/CutsceneProbe.cs tests/CutsceneProbe.cs.uid tests/cutscene_harness.gd tests/cutscene_harness.gd.uid tests/game_flow_test.gd tests/game_flow_test.gd.uid
  git commit   # "Add the course's audio, game state and camera managers as autoloads"
  ```

### Task 2: The cutscene controller

**Files:**
- Create: `scripts/cutscenes/CutsceneController.cs`
- Modify: `tests/CutsceneProbe.cs`, `tests/game_flow_test.gd`

**Interfaces:**
- Consumes: Task 1's managers and `GameState`.
- Produces:
  - `CutsceneController : Node3D` (slide 28): `[Export] private AnimationPlayer _timeline`,
    `[Export] private Camera3D _camera`, `[Export] private AudioCue? _startEffect`, `public async Task PlayOpening()`,
    `public void PlayStartEffect()`; added: `[Export] private Area3D? _trigger`,
    `[Signal] public delegate void FinishedEventHandler();` (emitted as the last line of `PlayOpening`).
  - `CutsceneProbe`: `async void Play(Node controller)` (awaits `PlayOpening` and records; `async void` because
    GDScript cannot call a `Task` method), `bool Done`, `string Error`.

- [ ] **Step 1: Write the failing tests** in `tests/game_flow_test.gd`

  A helper builds a stub cutscene in code: a `Node3D` with `CutsceneController.cs`; children `Timeline`
  (`AnimationPlayer`, library `""` with `opening`, 0.5 s: a method key `PlayStartEffect` at 0.1, an audio key on a
  child `Sfx` at 0.2, a discrete key `Marker:visible` true at 0 and false at 0.5), `Camera` (`Camera3D`), `Trigger`
  (`Area3D`, 2 m sphere, mask 1, monitoring); `_timeline`, `_camera`, `_trigger`, `_startEffect` set with `set()`
  before `add_child`. A gameplay camera is registered first. Bodies are `CharacterBody3D` with a 0.5 m sphere shape,
  moved with `global_position` and two `physics_frame`s.
  - `test_play_opening_flow`: `probe.Play(stub)` → `State == 1` and the stub's camera current on the next frame;
    after 0.6 s of frames: `Done`, `Error == ""`, `Transitions == ["Gameplay>Cutscene", "Cutscene>Gameplay"]`, the
    gameplay camera current, `Finished` received once, `Marker.visible == false`.
  - `test_start_effect_plays_through_the_pool`: at 0.15 s an AudioManager player plays the cue's stream at the
    stub camera's global position.
  - `test_trigger_plays_once_for_layer_one`: a layer-1 body enters → a run; it leaves, the run ends, it re-enters →
    no second run (`Transitions.size() == 2` at the end).
  - `test_two_bodies_on_one_frame_play_once`.
  - `test_trigger_ignores_other_layers`: a body on layer 2 only → `State` stays 0.
  - `test_trigger_ignores_bodies_during_cutscene`: `SetState(1)` first → a body enters → the timeline does not play.
  - `test_skip_gives_the_same_ending`: run, at 0.05 s `Input.parse_input_event` an `InputEventAction`
    `skip_cinematic` pressed → within 2 frames: `State == 0`, `Finished` once, `Marker.visible == false`, the method
    key and the audio key never fired (no pool player started, `Sfx.playing == false`). If they fired, the
    update-only seek does not do what the engine documents: stop and report, do not work around it.
  - `test_skip_on_the_first_frame`, `test_skip_twice_ends_once`: the same ending, `Finished` once.
  - `test_skip_outside_a_run_does_nothing`: in `Gameplay`, skip → no state change, nothing logged.
  - `test_freed_mid_run_returns_to_gameplay`: run, free the stub at 0.2 s → `State == 0`, nothing logged.
  - `test_freed_before_playing_changes_nothing`.

- [ ] **Step 2: Run and see them fail** — `$G --headless --path . --fixed-fps 60 -s tests/game_flow_test.gd`; expected: the new
  tests FAIL (the script does not exist), Task 1's PASS.

- [ ] **Step 3: Write `CutsceneController.cs`**

  Slide 28's code plus, exactly:
  - `_Ready`: if `_trigger` is set, connect `BodyEntered` to `OnTriggerBodyEntered`.
  - `async void OnTriggerBodyEntered(Node3D body)`: return if already played or `!GameManager.Instance.IsGameplay`;
    mark played; `await PlayOpening();`.
  - `bool Running => IsInstanceValid(GameManager.Instance) && GameManager.Instance.State == GameState.Cutscene
    && _timeline.CurrentAnimation == "opening"` (the instance check covers the game quitting, which frees the
    autoloads too).
  - `_UnhandledInput(InputEvent e)`: if `Running` and `e.IsActionPressed("skip_cinematic")`,
    `_timeline.Seek(_timeline.CurrentAnimationLength - SkipLead, true, true)` and mark the input handled, with
    `const double SkipLead = 0.001` and a comment giving the reason. Seeking exactly to the end stops the timeline
    without `AnimationFinished`, so `PlayOpening` would never end. A plain `Seek(x, true)` fires the latest method
    and audio keys again, so the start effect and the last one-shots would sound after the skip. The update-only
    seek applies the value keys, and the timeline's next step reaches the end and emits `AnimationFinished` as if
    watched. `PlayOpening` then ends as on the slide.
  - `_ExitTree`: if `Running`, `GameManager.Instance.SetState(GameState.Gameplay)`.
  - `PlayOpening` gains one last line: `EmitSignal(SignalName.Finished);`.

  `CutsceneProbe.Play` casts to `CutsceneController`, awaits `PlayOpening()` in a try/catch, sets `Done` or `Error`.

- [ ] **Step 4: Run and see them pass** — same command; expected: all PASS, exit 0.

- [ ] **Step 5: Commit** — `CutsceneController.cs` (+ `.uid`), `tests/CutsceneProbe.cs`, `tests/game_flow_test.gd`:
  "Add the course's cutscene controller with its trigger, skip and Finished signal".

### Task 3: Timing constant and the cinema overlay

**Files:**
- Create: `scripts/cutscenes/CutsceneTiming.cs`, `scripts/cutscenes/CinemaOverlay.cs`
- Test: `tests/eve_entry_parts_test.gd` (headless; created here, grown by Tasks 4, 5, 7, 8, 9, 15 and 16)

**Interfaces:**
- Produces:

```csharp
public static class CutsceneTiming
{
    public const int AfterTimeline = 100;
    public static double Position(AnimationPlayer timeline);   // 0 if null, freed or no assigned animation
}

[Tool, GlobalClass] public partial class CinemaOverlay : CanvasLayer
// Layer = 11: one above the HUD's CanvasLayer (10), so the fade and the flash cover the HUD as well
{
    [Export] public Color Flash { get; set; }          // white or tinted; alpha = how much (C's Whiteout × WhiteTint)
    [Export(PropertyHint.Range, "0,1")] public float Fade { get; set; }        // black
    [Export(PropertyHint.Range, "0,1")] public float Letterbox { get; set; }   // bars in
    [Export(PropertyHint.Range, "1,4,0.01")] public float TargetAspect { get; set; } = 2.39f;
    public static float BarShare(float viewAspect, float targetAspect);       // each bar's share of the height
    public void Clear();                                                       // Flash.A, Fade, Letterbox to 0
}
```

  Its four `ColorRect`s (Flash, TopBar, BottomBar, Black; drawn in that order, `MouseFilter = Ignore`) are internal
  children, built on the first `_Ready` only. A rect whose amount is 0 is hidden. In the game it subscribes to
  `GameManager.Instance.StateChanged` in `_Ready` and unsubscribes in `_ExitTree`, which also calls `RequestReady()`
  so that a node that leaves the tree and comes back subscribes again; on `Cutscene` it calls `SetProcess(true)` and
  keeps processing for the whole run; on `Gameplay` it calls `Clear()` (it is still processing that frame, so the
  cleared values apply). Outside a run it processes only on frames after a setter stored a new value (Global
  Constraints, "Frame order and time"; the class comment gives that section's reason in one sentence).

- [ ] **Step 1: Write the failing tests**
  - `test_position_reads_the_timeline`: `Position(null)` = 0; an `AnimationPlayer` with nothing assigned → 0 and
    nothing logged; with `assigned_animation` set and `seek(2.0, true)` → 2.0.
  - `test_overlay_idle_does_not_process` (in `Gameplay`): after one frame with no setter called, `is_processing()`
    is false; after `Fade = 0.5`, one frame applies it and processing is off again.
  - `test_overlay_applies_every_frame_in_a_run`: `SetState(1)`; a sibling `AnimationPlayer` at priority 0, on its
    own Idle clock (not Manual), ramps `Fade` 0 → 1 over 30 frames; after each frame the black rect's alpha equals
    `Fade` (±1e-6) and `is_processing()` is true. Then `SetState(0)`: one frame later all values are 0, the rects
    hidden and `is_processing()` false.
  - `test_bars_frame_239`: `BarShare(16/9, 2.39)` = 0.1281 ± 1e-4; 16:10 → 0.1653; 4:3 → 0.2211; 21:9 → 0.0119;
    32:9 → 0; a 1×1 window (aspect 1) → 0.2908; never negative.
  - `test_overlay_maps_values` (the overlay inside a 1152×648 `SubViewport`, whose visible rect is asserted first):
    `Flash = Color(0.45, 0.88, 1, 0.5)` → the flash rect shows that colour; `Fade` 0.3 → the black rect's alpha 0.3;
    `Letterbox` 1 → each bar 0.1281 × 648 px tall (±1 px), at the top and the bottom.
  - `test_overlay_layers_hidden_at_zero`: all at 0 → the four rects are hidden.
  - `test_overlay_clears_on_gameplay`: values set, `SetState(1)`, `SetState(0)` → all 0, rects hidden.
  - `test_overlay_freed_then_state_change_is_safe`: free it, cycle the state → nothing logged.
- [ ] **Step 2: Run and see them fail** — `$G --headless --path . --fixed-fps 60 -s tests/eve_entry_parts_test.gd`.
- [ ] **Step 3: Implement** — `BarShare = max(0, (1 - viewAspect / targetAspect) / 2)`; the view aspect is the
  viewport's visible rect.
- [ ] **Step 4: Run and see them pass.**
- [ ] **Step 5: Commit** — "Add the cinema overlay: flash, fade and 2.39 letterbox at any aspect".

### Task 4: The cutscene camera

**Files:**
- Create: `scripts/cutscenes/CutsceneCamera.cs` (port of `P/stage/ShakeCamera.cs` without `HoldInWorld`)
- Modify: `tests/eve_entry_parts_test.gd`

**Interfaces:**

```csharp
[Tool, GlobalClass] public partial class CutsceneCamera : Camera3D
{
    [ExportGroup("Shot")]
    [Export] public Vector3 Eye { get; set; } = new(0, 2.5f, -8f);       // in the parent's space (ship space), m
    [Export] public Vector3 Target { get; set; } = new(0, 2.5f, 0);
    [Export(PropertyHint.Range, "-180,180,0.1,suffix:°")] public float Roll { get; set; }
    [ExportGroup("Shake")]
    [Export(PropertyHint.Range, "0,1")] public float Shake { get; set; }  // felt as its square
    [Export] public float ShakePhase { get; set; }                         // keyed; its slope is the shake speed
    [Export(PropertyHint.Range, "0,1,0.001,suffix:m")] public float ShakeMetres { get; set; } = 0.05f;
    [Export(PropertyHint.Range, "0,10,0.1,suffix:°")] public float ShakeDegrees { get; set; } = 2.2f;
    public Transform3D Shot();   // the transform in the parent's space; written to Transform once per frame
}
```

  Look-at with up = Y (Back when the view is within 1e-3 of vertical), then `Basis.RotatedLocal(Vector3.Back,
  DegToRad(Roll))`; the shake as `ShakeCamera.Place` computes it, with every time term replaced by `ShakePhase`, from
  its own `FastNoiseLite` (seed 11), scaled by `Shake * Shake`. Processing follows Global Constraints, "Frame order
  and time": in the game it subscribes to `GameManager.Instance.StateChanged` in `_Ready` (unsubscribes in
  `_ExitTree`, which also calls `RequestReady()` so that a node that leaves the tree and comes back subscribes
  again), processes for the whole run from `Cutscene`, and outside a run only on frames after a setter stored a new
  value.

- [ ] **Step 1: Write the failing tests**
  - `test_camera_looks_at_target`: Eye (1, 2, 3), Target (1, 2, 10) → `Transform.Origin == Eye`, `-Basis.Z` ≈ (0, 0, 1).
  - `test_camera_roll_turns_x_to_y`: Roll 90 → the new `Basis.X` ≈ the unrolled `Basis.Y`.
  - `test_camera_follows_its_parent`: parent at (100, 0, 0) turned 90° about Y → `GlobalTransform` ≈
    `parent.GlobalTransform * Shot()`.
  - `test_camera_shake_zero_is_exact`: Shake 0 at ShakePhase 0, 3.7 and 1000 → `Shot()` equals the unshaken one
    exactly.
  - `test_camera_shake_is_a_function_of_phase`: two cameras, same values → equal `Shot()`; ShakePhase 3.2 vs 3.2001 →
    positions within 1e-3 m.
  - `test_camera_straight_down_is_finite`: Eye (0, 10, 0), Target (0, 0, 0) → no NaN in `Shot()`.
  - `test_camera_idle_does_not_process`: as `test_overlay_idle_does_not_process`, with `Eye`.
  - `test_camera_applies_every_frame_in_a_run`: as `test_overlay_applies_every_frame_in_a_run`, with a sibling
    `AnimationPlayer` moving `Eye` over 30 frames: after each frame `Transform` equals `Shot()` for that frame's `Eye`
    (±1e-5) and `is_processing()` is true; after `SetState(0)` and one frame, `is_processing()` is false.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run and see them pass.**
- [ ] **Step 5: Commit** — "Add the cutscene camera: keyed eye, target, roll and phase-driven shake".

### Task 5: The flight world, the cloud deck and the sky

**Files:**
- Create: `scripts/cutscenes/FlightWorld.cs`, `scripts/cutscenes/CloudDeck.cs`,
  `assets/cutscenes/eve_entry/flight_world.tscn`, `cloud_puff.gdshader` (from `P/stage/cloud_puff.gdshader`),
  `cloud_puff.tres`, `ocean.tres`, `eve_entry_sky.tres` (all in `assets/cutscenes/eve_entry/`)
- Modify: `tests/eve_entry_parts_test.gd`

**Interfaces:**

```csharp
[Tool, GlobalClass] public partial class FlightWorld : Node3D
{
    [Export] public Node3D Ground { get; set; }
    [ExportGroup("Flight")]
    [Export(PropertyHint.Range, "0,5000,1,suffix:m")] public float Altitude { get; set; } = 900f;
    [Export(PropertyHint.Range, "-10000,10000,1,suffix:m")] public float Distance { get; set; }   // along the course
    [Export(PropertyHint.Range, "-90,90,0.1,suffix:°")] public float Pitch { get; set; }          // nose down is +
    [Export(PropertyHint.Range, "-180,180,0.1,suffix:°")] public float Heading { get; set; }
    [ExportGroup("Layout")]
    [Export(PropertyHint.None, "suffix:m")] public Vector2 IslandOffset { get; set; }   // island centre at Distance 0
    public Basis WorldBasis();          // Ry(Heading) · Rx(Pitch)
    public Vector3 GroundPosition();    // (IslandOffset.X, -Altitude, IslandOffset.Y + Distance)
    public static float PathPitch(float climb, float forward);   // degrees, atan2(-climb, forward)
}

[Tool, GlobalClass] public partial class CloudDeck : Node3D
{
    [Export] public ShaderMaterial PuffMaterial { get; set; }
    [Export] public DirectionalLight3D Sun { get; set; }   // its +Z (toward the sun, world space) reaches the puffs as sun_side
    [Export] public FlightWorld World { get; set; }        // for the lane: the course runs along x = -IslandOffset.X
    [ExportGroup("Deck")]   Count 800, Radius 2400 m, Centre (Vector2, m), BaseHeight 300 m, Thickness 70 m,
                            PuffSize 34 m, DeckSeed, ClearCentre (Vector2, m), ClearRadius 320 m,
                            LaneHalfWidth 200 m, LaneEnd (m of Distance, about 3100)
    [ExportGroup("Low")]    LowClouds (Vector3[], ground space, m: C's eleven, concept_c.tscn:679), LowSize 0.55 (× PuffSize)
    [ExportGroup("Dive")]   DiveCloud (Vector3, m), DiveSize 64.6 m (34 × 1.9), DiveSeed
    public Transform3D[] PuffTransforms();   // every puff, in the deck's space, deterministic
}
```

  - `FlightWorld` writes `Basis = WorldBasis()` and `Ground.Position = GroundPosition()` once per frame. In the game,
    its `_Ready` sets every `CollisionObject3D` below it to `ProcessMode = Disabled`, `DisableMode = Remove`.
  - `CloudDeck` ports `P/stage/CloudDeck.cs` (`AddCloud`, the puff mesh; deck heights `BaseHeight + rand × Thickness
    × 0.4`) and the dive cloud of `P/concept_c/OrbitClouds.cs:66-72` (three satellites at (70, 40), (150, −60),
    (10, 120) m, sized 0.8, 0.85, 0.7 × `DiveSize`). The deck and the dive cloud each draw from their own
    `RandomNumberGenerator`; the low clouds are placed by hand. It builds one internal `MultiMeshInstance3D` (placed
    by instance transforms, so no custom AABB) and leaves two places empty: the clearing (no deck cloud centre within
    `ClearRadius` of `ClearCentre`) and C's lane (no deck cloud centre within `LaneHalfWidth` of the course line
    x = −`World.IslandOffset.X` before the ship has flown `LaneEnd`), so the ship and the swoop camera meet no puff
    before the white. The burst group, `BurstFade` and `dissolve` are gone. Once per frame at `AfterTimeline` (and at
    once in the editor) it sets `sun_side` on its duplicated material to `Sun.GlobalBasis.Z`: the sun turns with
    the world's pitch. (Not through `MODEL_MATRIX` in the shader: it carries each puff's own turn and scale.)
  - `cloud_puff.gdshader`: the preview's, without `dissolve`, with `uniform vec3 sun_side` (world space) replacing
    the fixed `sky_side`. `cloud_puff.tres`: C's sky-deck look, which is the shader's defaults (cloud 0.97/0.98/1,
    belly 0.74/0.82/0.93, belly_light 0.5, sky_fill 0) under Eve's day ambient, with the near fade of C's orbit deck,
    which the dive went through: `near_fade_from` 3 m, `near_fade_to` 16 m.
  - `eve_entry_sky.tres`: background Sky with its own `ProceduralSkyMaterial` holding `eve_sky.tres`'s colours and
    curve; ambient as `eve_sky.tres`; fog on, depth 150 → 2600 m, `fog_light_color` = the haze (0.66, 0.84, 0.95),
    `fog_sky_affect` 0; the glow block of `P/stage/space_env.tres` (intensity 0.9, threshold 0.8: C's fire frames,
    3 – 10.6 s, were drawn under it); tonemapping (Task 13 picks the mode and may retune the glow).
  - `ocean.tres`: a `ShaderMaterial` on `res://assets/surface/sea/sea.gdshader` with `P/stage/sky_set.tscn:10-17`'s
    parameters and `waves_per_hour` 0: the game's sea moves its waves by `TIME`, and at 0 they hold still, so the
    picture stays a function of the timeline. Its `SCREEN_UV` and depth reads are for water depth, not a
    screen-stuck pattern; Task 19 records both as the one exception to the shader rules.
  - `flight_world.tscn`: the tree under `World` in "Scene paths"; `Land`'s `Sea` hidden through an editable-children
    override; `Sun` as C's sky-set sun (rotation (−0.8727, −1.0472, 0) rad, energy 0.45, colour (1, 0.96, 0.88),
    shadows with max distance 120 m; `concept_c.tscn:674-676` over `sky_set.tscn:40-45`) until Tasks 13 and 14 turn
    it, `sky_mode` Light and Sky (its disc shows along its +Z; it is the only `DirectionalLight3D` in the cutscene);
    `IslandOffset` = (190, −4193) (the island 1190 m ahead at 10.62 s, where C switched sets, and about 523 m at the
    end; Task 10 checks it against the converted `Distance`).

- [ ] **Step 1: Write the failing tests**
  - `test_world_places_ground`: Altitude 500, Distance 100, IslandOffset (190, -1190) → `Ground.Position` == (190,
    -500, -1090); Pitch 30 → `WorldBasis()` == `Basis(Vector3.Right, DegToRad(30))`; a point 1000 m ahead on the
    sea rises in view space (nose down).
  - `test_path_pitch`: `PathPitch(-100, 100) == 45`; `PathPitch(0, 290) == 0`; `PathPitch(50, 100)` < 0.
  - `test_world_colliders_out_of_physics`: `flight_world.tscn` added to the tree → every `CollisionObject3D` below has
    process mode Disabled and disable mode Remove; `can_process()` is false for each.
  - `test_deck_is_deterministic`: two decks with the same settings → identical `PuffTransforms()`; changing
    `DiveSeed` leaves the deck and low puffs identical.
  - `test_clearing_is_clear`; `test_lane_is_clear` (no deck cloud centre in the lane).
  - `test_sun_side_follows_the_world`: change `World.Pitch` by 20° → on the next frame the material's `sun_side`
    equals `Sun.GlobalBasis.Z` within 1e-5.
  - `test_cloud_uniforms_exist`: every parameter `CloudDeck` sets is declared in `cloud_puff.gdshader`.
  - `test_ocean_holds_still`: `ocean.tres` has `waves_per_hour` 0.
  - `test_sky_matches_eve_sky`: `eve_entry_sky.tres`'s sky colours and curve == `eve_sky.tres`'s; `fog_light_color`
    == `sky_horizon_color` == `ground_horizon_color`; the background is the procedural sky (glow would brighten a
    colour background about 4×).
  - `test_one_sun`: `flight_world.tscn` holds exactly one `DirectionalLight3D` (`eve_land.tscn`'s own included).
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run and see them pass**, and `tests/surface_scenes_test.gd` still passes (nothing shared changed).
- [ ] **Step 5: Commit** — "Add the cutscene's flight world: one sea, Eve's day sky and a seeded cloud deck".

### Task 6: The seated pilot

**Files:**
- Create: `scripts/cutscenes/SeatedPose.cs` (port of `P/stage/SeatedPose.cs`), `assets/space/titan/titan_pilot.tscn`
- Test: `tests/seated_pose_test.gd` (headless)

**Interfaces:**

```csharp
[Tool, GlobalClass] public partial class SeatedPose : SkeletonModifier3D
{
    [Export(PropertyHint.Range, "0,1")] public float Brace { get; set; }   // used as keyed: the easing is in the keys
    [ExportGroup("Marks")]
    [Export] public Node3D Seat, LeftFoot, RightFoot, LeftHandRest, RightHandRest, LeftHandBrace, RightHandBrace { get; set; }
    [ExportGroup("Pose")]
    // Recline 1°, BraceRecline 3°, FootPitch 8°, GripCurl 70°, RestFingers (0, -0.45, 1), BraceFingers (0, -1, 0.55)
}
```

  `titan_pilot.tscn` has its origin at the seat (the design: marks relative to his origin): `Astronaut`
  (`main_character_astronaut.tscn`, editable children) at (0, −0.675, 0) turned 180° about Y, `SeatedPose` under
  its `MainCharacter/Skeleton3D`, and `Marks` with the seven `Marker3D` at `P/stage/ship_rig.tscn:93-112`'s
  positions minus the seat's (−0.62, 1.695, −2.0): `Seat` at the origin. `entry_ship.tscn` (Task 9) places `Pilot`
  at (−0.62, 1.695, −2.0) in the Titan's frame. Instance overrides on the astronaut: his meshes on render layer 20
  only; his `AnimationPlayer`'s `autoplay` empty (the timeline's animation-playback track starts his clips) and
  `playback_default_blend_time` 0, so a clip change is a cut whether the timeline is played or sought (a blend
  would make the startle at 2.5 – 2.75 s differ between the two).

  Cleaned from the preview: no `SmoothStep` on `Brace`; fingers slerp from the clip's rotation to the curl by
  `Brace`; bones checked once at bind (one `GD.PushError` and the modifier stops if one is missing); the knee and
  elbow poles and the thumb's half curl become named constants; `ArmsFromClip` and its code removed; global poses
  from one per-frame cache instead of the recursive `GlobalOf`.

- [ ] **Step 1: Write the failing tests.** To sample a moment: `play(clip)`, `seek(t, true)` on his
  `AnimationPlayer`, set `Brace`, then `skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)`, which runs
  the modifiers at once and emits `modification_processed`; copy the 35 `get_bone_global_pose` values inside that
  handler (outside it the pose is the clip's). Skin on the CPU with the formula in "Engine facts". Await one
  `process_frame` before reading any global transform.
  - `test_modifier_in_place`: `titan_pilot.tscn` has a `SeatedPose` under the astronaut's Skeleton3D with all marks set.
  - `test_hips_on_the_seat`: for each of the nine acting clips (all ten but `Walk`) × Brace 0, 0.5, 1 × ten samples
    a second: the Hips bone's global origin is at the `Seat` mark within 1 mm.
  - `test_hands_and_feet_on_their_marks`: wrists at `lerp(Rest, Brace mark, Brace)` and ankles at the foot marks within
    1 cm.
  - `test_no_finger_snap`: no bone turns more than 2° between Brace 0 and 0.02 (same clip, same moment).
  - `test_clear_of_the_seat`: with the pilot placed at (−0.62, 1.695, −2.0) in the Titan's frame (as
    `entry_ship.tscn` places it), Body, Face and Helmet vertices skinned with the modified pose are no deeper than
    5 mm inside any of the Titan's collision shapes (read from `assets/space/titan/titan.tscn`, in the Titan's
    frame), except the seat boxes (`Seat*` but not `SeatBack*`): those are solid up to y 1.69, about 12 cm above the
    visible cushion, so a vertex inside one is measured against the cushion plane y = 1.567 instead and may sink at
    most 15 mm below it. The test's comment gives the plane and its source (Global Constraints, "Titan").
  - `test_clip_change_is_a_cut`: the astronaut's `AnimationPlayer` has `playback_default_blend_time` 0 and no
    autoplay in `titan_pilot.tscn`.
- [ ] **Step 2: Run and see them fail** — `$G --headless --path . --fixed-fps 60 -s tests/seated_pose_test.gd`.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run and see them pass**; `tests/main_character_test.gd` still passes.
- [ ] **Step 5: Commit** — "Seat the astronaut in the Titan with a keyed brace".

### Task 7: The plasma hub and the bow shock

**Files:**
- Create: `scripts/cutscenes/plasma/PlasmaLook.cs`, `EntryPlasma.cs`, `PlasmaPart.cs`, `PlasmaTubeMesh.cs`,
  `BowShock.cs`; `assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc`, `bow_shock.gdshader`, `plasma_neon.tres`
- Modify: `tests/eve_entry_parts_test.gd`

**Interfaces:**

```csharp
[Tool, GlobalClass] public partial class PlasmaLook : Resource
{   // P/stage/PlasmaLook.cs without TrailLength, defaults kept (HullLightEnergy 4, CockpitLightEnergy 4: plasma_neon_c
    // relied on them); plasma_neon.tres = P/concept_c/plasma_neon_c.tres's values
    CoreColor, MidColor, EdgeColor, TailColor, SparkColor, CockpitLightColor (Color);
    NoiseScale, FlickerSpeed, FresnelPower, Brightness, HullLightEnergy, CockpitLightEnergy (float)
}

[Tool, GlobalClass] public partial class EntryPlasma : Node3D
{
    [Export] public PlasmaLook Look { get; set; }
    [Export] public AnimationPlayer Timeline { get; set; }
    [Export] public OmniLight3D ContactLight { get; set; }     // gets Look.MidColor
    [Export(PropertyHint.Range, "0,1")] public float Heat { get; set; }
    [Export(PropertyHint.Range, "0,4")] public float Brightness { get; set; } = 1f;   // C's BrightnessBoost
    public double Seconds { get; }  // CutsceneTiming.Position(Timeline): real seconds, for the lamp's blink and the sparks
    public float Clock { get; }     // Seconds × Look.FlickerSpeed: the flow, the hull flicker, the cabin surge
}

public abstract partial class PlasmaPart : Node3D
{   // the parent must be an EntryPlasma (configuration warning otherwise)
    protected EntryPlasma Plasma { get; }
    protected abstract void Apply();   // called once per frame at AfterTimeline, and at once from setters in the editor
    protected void SetShared(ShaderMaterial m);
    // core/mid/edge/tail colours, heat, fx_time = Clock, fx_seconds = Seconds, noise_scale,
    // brightness = Look.Brightness × Plasma.Brightness
}

[Tool, GlobalClass] public partial class PlasmaTubeMesh : PrimitiveMesh
{   // P/stage/PlasmaMeshes.cs's tube as a resource: ring j sits at u = (j / Rings)^1.6 along the length; its width is
    // lerp(StartWidth, EndWidth, √u); its height is width × lerp(HeightRatioFrom, HeightRatioTo, u)
    TipZ (m), Length (m), StartWidth, EndWidth (m), HeightRatioFrom, HeightRatioTo, AxisYFrom, AxisYTo (m), Sides, Rings;
    public float EndZ => TipZ + Length;
    // bow shock and inner shock: height ratio 0.62 → 0.62; wake: 0.72 → 0.9
}

[Tool, GlobalClass] public partial class BowShock : PlasmaPart
{
    [Export] public PlasmaTubeMesh Outer, Inner { get; set; }               // P's BowShock (-5.95, 8.6) and InnerShock (-5.45, 7.0)
    [Export] public ShaderMaterial OuterMaterial, InnerMaterial { get; set; }
    [Export] public Vector3 FacePoint { get; set; } = new(-0.62f, 2.38f, -1.95f);   // ship space, m
    [Export(PropertyHint.Range, "0,1")] public float FaceClear { get; set; }
    [Export(PropertyHint.Range, "0,1")] public float Cover { get; set; }
    [Export(PropertyHint.Range, "0,1")] public float Rim { get; set; }     // widens the fresnel rim (bias), FresnelPower unchanged
}
```

  - `bow_shock.gdshader`: the outside branch of `P/stage/plasma_sheath.gdshader` only (no inside-cockpit branch, no
    screen-band `front_clear`), `render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never,
    fog_disabled`; it writes `ALBEDO = light` and `ALPHA = cover * coverage`, so the pixel is
    `light + (1 − cover × coverage) × behind`: pure added light at `Cover` 0 (C's look), the fire over what is
    behind it at 1. `face_clear` removes fragments whose
    view ray is within a ragged cone around camera → `face_point` (ship space, through `MODEL_MATRIX`). It receives
    `tip_z` and `end_z` from the meshes instead of fixed numbers. `rim` (0..1) widens the rim without touching
    `fresnel_power`: the preview's fresnel term `f` becomes `mix(f, sqrt(f), rim)`, so `Rim` 0 is C's look.
  - `plasma.gdshaderinc`: the preview's, with its wrapped noise taking `int around`, and every caller passing
    `int(round(k * noise_scale))`; its ramp topped at `mid_color` with `core_color` only in the top 10 %.
  - The shells are internal `MeshInstance3D`s, hidden when `Heat <= 0.001`.

- [ ] **Step 1: Write the failing tests**
  - `test_plasma_uniforms_exist`: every parameter `PlasmaPart.SetShared` and `BowShock.Apply` set (`rim`
    included) is declared in `bow_shock.gdshader` or its include (parse `uniform <type> <name>`).
  - `test_no_heat_no_shells`: Heat 0 → both shells hidden; Heat 0.5 → shown.
  - `test_shells_enclose_the_hull`: for every ring of the outer shell, every vertex of the Titan's `Hull` mesh
    whose z is within 0.15 m of the ring's z lies inside the ring's ellipse with margin (ellipse value
    `(x/a)² + ((y − axis_y)/b)² ≤ 0.9`); the hull's overall box (x ±2.13, y 0.62 … 4.51, nose at z -5.1) is a
    description, not the test. Seam vertices of each ring coincide; normals are unit length.
  - `test_tube_rings`: a `PlasmaTubeMesh` with Rings 8: ring 4 sits at u = 0.5^1.6, its width is
    lerp(StartWidth, EndWidth, √u) and its height that width × lerp(HeightRatioFrom, HeightRatioTo, u), within 1 mm.
  - `test_wrapped_noise_counts_are_whole`: the include's wrapped calls all go through `int(round(`.
  - `test_clock_reads_the_timeline`: a timeline seeked to 2.0 → `Seconds == 2.0` and
    `Clock == 2.0 * Look.FlickerSpeed`; with `Look.FlickerSpeed` changed to 2, `Seconds` is still 2.0.
  - `test_brightness_is_the_product`: Look.Brightness 0.8, Plasma.Brightness 1.5 → the shells' `brightness` is 1.2.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run and see them pass.**
- [ ] **Step 5: Commit** — "Add the plasma hub and the bow shock, cleared around his face in the ship's space".

### Task 8: Wake, flare and sparks

**Files:**
- Create: `scripts/cutscenes/plasma/PlasmaWake.cs`, `HeadFlare.cs`, `PlasmaSparks.cs`;
  `assets/cutscenes/eve_entry/plasma/plasma_wake.gdshader`, `head_flare.gdshader`, `plasma_sparks.gdshader`
- Modify: `tests/eve_entry_parts_test.gd`

**Interfaces:**
- `PlasmaWake : PlasmaPart` — `Trail` (0..1), `Length` (m, 460), `Mesh` (`PlasmaTubeMesh`: P's wake, z 0.5 → 0.5 +
  Length, width 3.6 → 14, axis y 2.6), `Material`. Shader: `P/stage/plasma_wake.gdshader` without the far
  widen/boost and chase-camera terms; `axis_y` from the mesh.
- `HeadFlare : PlasmaPart` — `Size` (share of the screen height), `Near`, `Far` (m), `Material`. Shader:
  `P/stage/plasma_flare.gdshader` with its pull kept (the quad moves up to 12 m toward the camera,
  `pull = min(12, d / 2)`), sized by the depth it is drawn at: `quad_view = view_centre + toward_camera * pull`,
  half-size = `Size * (-quad_view.z) / max(abs(PROJECTION_MATRIX[1][1]), 1e-4)` (the `abs()` because that entry is
  negative under Compatibility, see Engine facts; a one-line comment in the shader says so), so `Size` is a share of the screen height
  (the preview's formula with `flare_size = Size * tan(fov / 2)`).
- `PlasmaSparks : PlasmaPart` — `Amount` (0..1), `Count` 180, `Lifetime` 1.2 s, `SpeedMin` 30 / `SpeedMax` 80 m/s,
  `Spread` 3°, `Seed` 99, `Material`. A `MultiMeshInstance3D` of `Count` quads; the shader places spark `i` from
  `INSTANCE_ID` and `fx_seconds` (real seconds, never `fx_time`): start point on the bow shock (from a `uint` hash
  of `i` and `Seed`), age = `mod(fx_seconds + phase(i) * Lifetime, Lifetime)`, position = start + direction(i) ×
  speed(i) × age along +Z; shown
  only when `hash(i) < amount`; streak length `max(2.2, speed / 60)` m. Its instances all sit at the origin
  until the shader moves them, so the `MultiMeshInstance3D` sets `custom_aabb` to the box the sparks can reach
  (the bow shock plus `Lifetime × SpeedMax` along +Z, widened by `Spread`); without it the whole set is culled
  whenever the ship's origin leaves the view.

- [ ] **Step 1: Write the failing tests**
  - `test_trail_amount_flare_zero_hide`: Trail 0, Amount 0, Size 0 → their instances hidden.
  - `test_sparks_box_holds_them`: the sparks' `custom_aabb` contains the start box of the bow shock and that box
    moved `Lifetime × SpeedMax` along +Z.
  - `test_part_uniforms_exist` (each part's parameters declared in its shader).
  - `test_sparks_have_no_simulation`: no `CPUParticles3D` or `GPUParticles3D` under `Plasma`.
  - `test_sparks_use_real_seconds`: at timeline 2.0 with `Look.FlickerSpeed` 1.3 and then 2, the sparks'
    `fx_seconds` is 2.0 both times; `plasma_sparks.gdshader` never reads `fx_time`.
  - `test_flare_keeps_the_pull`: `head_flare.gdshader`, spaces removed, contains `min(12` and divides by
    `max(abs(PROJECTION_MATRIX[1][1])`, never by a bare `PROJECTION_MATRIX[1][1]`
    (text scan; the size on screen is checked against the preview in Task 19).
- [ ] **Step 2–4:** fail, implement, pass.
- [ ] **Step 5: Commit** — "Add the plasma's wake, nose flare and stateless sparks".

### Task 9: Hull, canopy, alarm and buffet

**Files:**
- Create: `scripts/cutscenes/plasma/HullGlow.cs`, `CanopyGlow.cs`, `AlertLamp.cs`, `scripts/cutscenes/ShipBuffet.cs`;
  `assets/cutscenes/eve_entry/plasma/hull_glow.gdshader`, `canopy_glow.gdshader`;
  `assets/cutscenes/eve_entry/entry_ship.tscn`
- Modify: `tests/eve_entry_parts_test.gd`

**Interfaces:**
- Node names are the glb's own, relative to the `Titan` export (the `titan.glb` instance, whose meshes and lights
  are its direct children): `Hull`, `EngineFrontLeft`, `EngineFrontRight`, `EngineRearLeft`, `EngineRearRight`,
  `Hatch`, `Glass`, `Cockpit`, `CockpitLight`, `CorridorLight`, `DashboardLight`. The preview's `Model/` prefix
  (`P/stage/EntryFx.cs:13-16`) came from `titan.tscn` and is dropped. A name that is not found is an error, not a
  skip: `GD.PushError` once, and `_GetConfigurationWarnings` lists it.
- `HullGlow : PlasmaPart` — `Titan` (Node3D), `HullLight` (OmniLight3D, layer mask 1 only), `Material`. For each of
  `Hull`, the four engines and `Hatch`, an internal `MeshInstance3D` sharing that mesh, child of that node, with
  `hull_glow.gdshader` (inflated 2.5 cm; nose faces plus a side-and-top wrap; `blend_mix` tint, alpha = glow);
  the copies are hidden at `Heat <= 0.001`. Light energy = Heat² × `Look.HullLightEnergy` × flicker, where
  flicker = 0.7 + 0.3·noise(9·Clock) (no 23 Hz term).
- `CanopyGlow : PlasmaPart` — `Glow` (0..1), `CabinLights` (0..1, 1 = as built), `Titan`, `KeyLight`, `FillLight`
  (cull mask layer 20 only), `Material`. Glass glow from an internal copy of `Glass` with `canopy_glow.gdshader`
  (pattern in object space), hidden at `Glow <= 0.001` (C keys Glow 0.45 while Heat is 0, so Heat does not hide
  it). Key = Glow × `Look.CockpitLightEnergy` × surge(Clock), surge a pure function of `Clock` clamped 0.3 … 1;
  fill = Glow × `Look.CockpitLightEnergy` × 0.15 × clamp(0.7 + 0.45·noise(3·Clock, 500), 0.35, 1), on the same
  seeded noise as the key's surge, so the fill is out of step with the key as in the preview. In the game only:
  dims the Titan's `CockpitLight`, `CorridorLight`, `DashboardLight` and the duplicated emissive cockpit materials
  by `CabinLights`. The cockpit mesh's layer is not set in code (see `entry_ship.tscn`).
- `AlertLamp : PlasmaPart` — `Alert` (0..1), `BlinksPerSecond` 2, `Energy` 4, `Lamp` (OmniLight3D, cull mask layer
  20 only). Energy = Alert × square wave of `Plasma.Seconds × BlinksPerSecond` (on 1, off 0.08) × `Energy`.
- `ShipBuffet : Node3D` — `[Tool, GlobalClass]`, `Buffet` (0..1), `Timeline`; writes its own `Position` (noise ×
  0.06 m × Buffet²) and `Rotation` (noise × 0.9° × Buffet²) at 11 Hz of timeline time.
- `entry_ship.tscn`: `Ship` → `Body` (`ShipBuffet`) → `Titan` (`titan.glb`, no physics, editable children with
  `Cockpit`'s `layers = 524288` (layer 20 only) saved as an instance override, so the editor and the game both
  light the cabin from the cabin lights only), `Pilot` (`titan_pilot.tscn` at (-0.62, 1.695, -2.0), the seat),
  `Plasma` (`EntryPlasma`, `Look = plasma_neon.tres`) with the seven parts, `ContactLight` at (0, -1.5, -8) in
  Plasma space (range 90, `omni_attenuation` 0.8, `light_specular` 0, cull mask all but layer 20) and the lights
  as in `P/stage/ship_rig.tscn:196-228`.

- [ ] **Step 1: Write the failing tests**
  - `test_titan_parts_found`: every name above resolves under `entry_ship.tscn`'s `Titan`; after `_Ready`,
    HullGlow has built 6 internal copies and CanopyGlow 1; no error is logged.
  - `test_second_titan_unchanged`: `entry_ship.tscn` and a separate `titan.glb` instance in the tree; set Heat 1,
    Glow 1, CabinLights 0, run 10 frames → the separate Titan's cabin light energies and cockpit surface materials
    equal their values before.
  - `test_cabin_layers`: `entry_ship.tscn` instantiated but not added to the tree (no `_Ready` has run) →
    `Titan/Cockpit.layers == 524288`; then in the tree, the cockpit mesh and every astronaut mesh are on layer 20
    only; KeyLight, FillLight and AlertLamp's `Lamp` cull mask is layer 20 only; HullLight's is layer 1.
  - `test_zero_hides_the_glow`: Heat 0 → HullGlow's 6 copies hidden; Glow 0 → the glass copy hidden; Heat 0.5 and
    Glow 0.5 → shown.
  - `test_lamp_blinks_in_real_seconds`: Alert 1; sample the lamp's energy every 1/60 s of timeline time over 0–2 s
    with `Look.FlickerSpeed` 1.3 and then 2 → the energy changes level every 0.25 s ± 1/60 s in both runs.
  - `test_buffet_zero_is_still`: Buffet 0 → Body transform identity at any timeline position.
  - `test_lights_stay_shown`: at Heat 0 and at Heat 1 (Alert 0 and 1, Glow 0 and 1), every light under `Ship` is
    visible (its energy may be 0), and no `OmniLight3D` or `SpotLight3D` casts shadows.
  - `test_no_ship_physics`: no `CollisionObject3D` under `entry_ship.tscn`.
  - `test_part_uniforms_exist` extended to the hull and canopy shaders.
- [ ] **Step 2–4:** fail, implement, pass.
- [ ] **Step 5: Commit** — "Add the hull and canopy glow, the alarm lamp and the buffet; assemble the entry ship".

### Task 10: The scene, the sounds and the ported timeline

**Files:**
- Create: `assets/cutscenes/eve_entry/eve_entry.tscn`, `eve_entry_preview.tscn`, `sfx/*.wav` (the eight from
  `P/stage/sfx`, with `.import`), `cues/crackle.tres` (`P/stage/cues/crackle.tres`: -3 dB, pitch ±0.15),
  `scripts/cutscenes/CutscenePreview.cs`, `tools/make_eve_entry_sounds.sh` (from the preview's `tools/gen_sfx.sh`,
  taking `<ffmpeg> <output folder>`)
- Test: `tests/eve_entry_timeline_test.gd` (headless); modify `tests/game_flow_test.gd`

**Interfaces:**
- `CutscenePreview : Node` [GlobalClass] — `[Export] CutsceneController Cutscene`; calls `Cutscene.PlayOpening()`
  once the cutscene's `Warmup` has emitted `WarmedUp` (Task 16; at once while there is no `Warmup` node); when the
  user arguments (`OS.GetCmdlineUserArgs()`) contain `--quit-after-finished`,
  quits 0.3 s after `Finished`. Never placed in a game scene.
- The scene follows "Scene paths". `Timeline`: `reset_on_save` on, library `""` with `opening` (15.2 s) and `RESET`.
  `Camera` has `far = 40000` (C's; the default 4000 cuts the 40 km sea) and `environment = eve_entry_sky.tres`.
- The `Ship` instance has editable children, and its two timeline readers are set there:
  `Stage/Ship/Body:Timeline = NodePath("../../../Timeline")` and
  `Stage/Ship/Body/Plasma:Timeline = NodePath("../../../../Timeline")`. Every other component's `Timeline` export
  points at the same `Timeline`.

**Porting `opening`.** Write a throwaway converter (outside the repo) that reads `P/concept_c/concept_c.tscn`'s
animation and writes the new one. Every key time snaps to the 1/30 s grid by `floor(t × 30 + 0.5 − 1e-3) / 30`:
half frames round down, so a sound or an effect never comes later than in C. C's hair pairs (two keys of one
track under 1/30 s apart: the 10.619/10.62 pairs on Heat, FlareSize, BrightnessBoost, ContactLight, Trail, Sparks,
CockpitGlow, CabinLights, Alert and Buffet, tracks 26 and 29 – 37) do not merge: the earlier key goes to
`floor(t × 30) / 30` (10.619 → 10.6) and the later to the formula's frame (10.62 → 10.6333), each keeping its own C
value, so Heat steps 1.0 → 0 between 10.6 and 10.6333, under full white. Any other collision (two keys of one
track, merged tracks included, still on the same frame) becomes one key whose value is sampled from C's original
tracks at the snapped time. Whiteout's 10.45 and WhiteTint's 10.47 snap to 10.4333 and 10.4667 and stay two `Flash`
keys.

| Preview track (`tracks/N` in `concept_c.tscn`'s `opening`) | New track | Conversion |
| --- | --- | --- |
| SpaceSet EveScale, StarBrightness, SeaGlint, Course, Haze*, AutoDive, Dive, Active; SkySet Active, AutoDive, BurstCloudFade (0–8, 11–13, 17) | — | dropped |
| SkySet IslandOffset (14) | `World` property | (190, -4193): see Task 5 |
| SpaceSet Altitude (9), SkySet Altitude (15) | `Stage/World:Altitude` | the space set's keys, then the sky set's; the 278 → 250 m step at 10.62 becomes a blend over 10.4333 – 10.9; 6 to 10 keys, within 1 m of C's curve at every 1/60 s sample outside the blend |
| SpaceSet Travel (10, degrees), SkySet Travel (16, m) | `Stage/World:Distance` | 9000 m × (Travel − 30°) in radians up to 10.62 s (3003 m), then 3003 + the sky set's metres; 6 to 10 keys instead of 26, within 1 m of that curve at every 1/60 s sample |
| — | `Stage/World:Pitch` | `PathPitch` of the converted Altitude and Distance, keyed every 0.2 s, then thinned |
| Camera Eye, Target, fov, Roll, near, Shake (18–23) | `Camera:…` | as they are |
| Camera ShakeSpeed (24) | `Camera:ShakePhase` | its exact integral (C's ShakeSpeed is linear between keys and holds 8/s after 11.8 s), keyed every 1/30 s from 0 to 15.2 s, then thinned to within 0.01 |
| EntryFx FrontClear (25) | `…/Plasma/BowShock:FaceClear` | as is |
| EntryFx Heat, BrightnessBoost (26, 30) | `…/Plasma:Heat`, `…/Plasma:Brightness` | as are |
| FlareNear, FlareFar, FlareSize (27–29) | `…/Plasma/Flare:Near`, `:Far`, `:Size` | Near and Far as are; `Size` = FlareSize(t) ÷ tan(fov(t)/2), sampled every 1/30 s over 7.4 – 10.62 s (fov moves between FlareSize's keys), then thinned to within 1 % |
| ContactLight light_energy (31) | `…/Plasma/ContactLight:light_energy` | as is |
| Trail, Sparks, CockpitGlow, CabinLights, Alert (32–36) | `Wake:Trail`, `Sparks:Amount`, `CanopyGlow:Glow`, `CanopyGlow:CabinLights`, `AlertLamp:Alert` | as are |
| Buffet (37) | `Stage/Ship/Body:Buffet` | as is |
| Pilot clips (38), Brace (39) | `Stage/Ship/Body/Pilot/Astronaut/AnimationPlayer`, `…/Skeleton3D/SeatedPose:Brace` | clips as are; Brace's key times as are, and the preview's `SmoothStep` moves into the keys: every Brace key gets transition −2 (ease in-out) |
| — | `…/Plasma/BowShock:Rim` | none here (RESET 0); Task 13 keys it |
| Overlay Whiteout + WhiteTint (41, 42) | `Overlay:Flash` | one Color key at every time either had a key: tint × alpha = whiteout |
| Overlay Letterbox (40), Fade (43) | `Overlay:Letterbox`, `Overlay:Fade` | as are |
| Loops volume_db (44–47) | `Sound/Hum:volume_db` etc. | as are |
| — | `Sound/Hum:playing` etc. | discrete: true at 0, false at 15.2 |
| — | `Stage:visible`, `Stage:process_mode` | discrete: true / Inherit at 0, false / Disabled at 15.2 |
| method PlayStartEffect (48) | `.` | as is |
| audio BigBoom, Alarm, Whoosh, Crackle (49–52) | `Sound/Boom`, `Sound/Alarm`, `Sound/Whoosh`, `Sound/Crackle` | as are |

  A value track whose keys all hold its RESET value is dropped (C has 12 constant single-key tracks); a track
  holding one value that differs from RESET (`Overlay:Letterbox` 1 from 0 s) stays as one key at 0. This applies to
  value tracks in continuous or capture update mode; a discrete track's key is an event (a one-shot's `playing`
  false at 15.2 is allowed and needs no RESET track).
  `CutscenePreview` is run by no test and scored at 0 % coverage in Task 20: keep each of its methods at cyclomatic
  complexity ≤ 2 (split the warm-up wait, the argument check and the quit into small methods).

  `RESET` holds the idle state: `Stage` hidden and Disabled, every loop stopped at -60 dB, `Overlay` Flash alpha 0,
  Fade 0, Letterbox 0, `Heat` 0, every plasma amount 0, `Glow` 0, `Rim` 0, `CabinLights` 1, `Buffet` 0, `Brace` 0,
  the camera (except `Shake`, which is 0) and the world at their 0 s values. The loops and one-shots are `AudioStreamPlayer`s on bus `SFX`, no
  autoplay; their `volume_db` are the preview's (`Boom` -2). Beat markers on `opening`: open 0, alarm 2.5, swing
  3.3, pull_out 6.8, swoop 9.6, punch 10.36, reveal 11.4, out 14.3.

- [ ] **Step 1: Write the failing tests**
  - In `tests/eve_entry_timeline_test.gd`:
    - `test_structure`: one `Camera3D` (the `CutsceneCamera`, `far` 40000, `environment.resource_path ==
      "res://assets/cutscenes/eve_entry/eve_entry_sky.tres"`); exactly one `AnimationPlayer` whose `owner` is the
      `EveEntry` root (the `Timeline`), with exactly `opening` and `RESET`, `opening` 15.2 s long; every other
      `AnimationPlayer` belongs to an instanced sub-scene (the astronaut's, driven only by the animation-playback
      track, and the one imported with `titan.glb`, never played); every node with an exported `Timeline` property
      resolves it to `EveEntry/Timeline`; the trigger as in Global Constraints; no `CutscenePreview` in the scene.
    - `test_tracks_resolve`: every track's node path resolves, its property exists on that node (`get_indexed`),
      and no path ends inside a Resource.
    - `test_four_track_types`: value, method, audio and animation tracks are all present; method keys name methods the
      controller has; audio keys reference existing streams.
    - `test_keys_on_the_grid`: every key time × 30 is within 1e-4 of a whole number; no two keys of a track closer than
      1/30 s.
    - `test_fade_ends_black`: `Overlay:Fade` is 1 at 0 and at 15.2; the `Stage:visible` and loop `playing` keys are
      as in the table.
    - `test_reset_is_idle`: applying `RESET` gives the values listed above.
    - `test_loops_never_jump`: no loop `volume_db` changes more than 6 dB between two 1/60 s samples.
    - `test_island_where_c_had_it`: ahead = −(IslandOffset.y + Distance), the island's along-course distance in
      Ground space (its 190 m sideways offset and the altitude left out); with the converted `Distance` it is
      1190 ± 20 m at 10.6 s (where C switched sets) and 523 ± 30 m at 15.2 s.
    - `test_world_keys_are_few`: `Altitude` and `Distance` have 6 to 10 keys each and stay within 1 m of C's
      curves (computed in the test from C's keys, as in the table) at every 1/60 s sample outside 10.4333 – 10.9 s.
    - `test_shake_phase_is_the_integral`: `ShakePhase(15.2)` = 124.94 ± 0.01 and
      `ShakePhase(15.2) − ShakePhase(11.8)` = 27.2 ± 0.02 (the hold at 8/s after C's last key).
    - `test_brace_is_eased`: Brace at 3.0 s is 0.5 ± 0.02 and at 2.8 s ≤ 0.2.
    - `test_steps_under_the_white`: wherever two consecutive keys of a `Stage/…` or `Camera:…` track are one frame
      apart, the flash alpha is ≥ 0.95 at both keys. For the hair-pair tracks (`Plasma:Heat`, `Plasma:Brightness`,
      `ContactLight:light_energy`, `Wake:Trail`, `Sparks:Amount`, `CanopyGlow:Glow`, `CanopyGlow:CabinLights`,
      `AlertLamp:Alert`, `Body:Buffet`; not `Flare:Size`, which is sampled): the key at 10.6 equals C's value at
      10.619 and the key at 10.6333 C's value at 10.62 (±1e-4), with no key between C's previous key and 10.6
      (so `Heat` is 1.0 at 10.6 and 0 at 10.6333).
    - `test_no_constant_tracks`: no value track in continuous or capture update mode has keys that all equal its
      RESET value.
    - `test_no_light_toggles`: no track writes `visible`, `shadow_enabled` or `sky_mode` on a light, or
      `fog_enabled` anywhere (Global Constraints, "Frame order and time").
  - In `tests/game_flow_test.gd`, with the real scene inside a stub host (WorldEnvironment with
    `space_environment.tres`, a `DirectionalLight3D`, a registered gameplay camera):
    - `test_inert_until_played`: the host's `World3D.environment`, current camera and light unchanged; `Stage`
      hidden and not processing; `Camera` and `Overlay` not processing; no player under `Sound` playing; no
      `CollisionObject3D` of the scene in physics except `Trigger`. (Until Task 16 adds the warm-up; Task 16 then
      runs this test after the warm-up frame.)
    - `test_full_run_hands_back`: `probe.Play`, run 15.3 s of 1/60 s frames → `Gameplay`, the gameplay camera current,
      overlay clear, `Stage` hidden and Disabled, `Finished` once; within 2 frames of the ending no player under
      `Sound` is playing (if an audio-track one-shot is still sounding, key its `playing` false at 15.2 s); the host
      unchanged; then `test_inert_until_played`'s checks again (`Stage`, `Camera` and `Overlay` not processing, no
      collision object of the scene in physics except `Trigger`).
    - `test_a_long_frame_ends_once`: at 2.5 s, `Timeline.advance(2.0)` once (the path a 2 s frame takes), across
      the Alarm, the 3.0 s Whoosh and `PlayStartEffect` → `PlayStartEffect` ran exactly once (exactly one
      `AudioManager` pool player started); `Sound/Alarm` and `Sound/Whoosh` are playing after the advance (an
      audio-track start cannot be counted from GDScript; the method key is). Then play to the end: `Finished`
      once.
    - `test_skip_the_real_scene`: skip at 5 s → within 2 frames the ending; no loop or one-shot is playing on the
      next 30 frames; no `AudioManager` pool player started after the skip.
    - `test_second_land_unchanged`: a separate `eve_land.tscn` instance in the host keeps its `Sea` visible and its
      collision objects in physics through a whole run.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Generate the sounds, build the scene, convert the timeline.** `sh tools/make_eve_entry_sounds.sh
  "$FF" assets/cutscenes/eve_entry/sfx` must reproduce the preview's files byte for byte (`cmp` each against
  `P/stage/sfx/`): the noise sources are seeded, `aevalsrc`'s `random()` is deterministic, and the same ffmpeg
  7.1.1 build writes the same header.
- [ ] **Step 3b: Measure the swoop baseline** on the converted keys, before Tasks 11 and 12 change them: the largest
  on-screen move of any deck puff centre between two 1/30 s samples from 9.6 to 10.45 s (centres from
  `CloudDeck.PuffTransforms()` placed by the world, projected through the 1280×720 `SubViewport` camera of Global
  Constraints' measure rule). Write it into `eve_entry_timeline_test.gd` as `PREVIEW_SWOOP_PUFF_PX`, with a comment
  naming what it was measured on: "converted C keys" and the deck's parameters (`Count`, `Radius`, `BaseHeight`,
  `Thickness`, `ClearCentre`, `ClearRadius`, `LaneHalfWidth`, `LaneEnd`, `DiveCloud`, `DeckSeed`). If Task 12 moves the deck, re-measure
  with these same converted camera and world keys over the new deck before applying Task 12's test.
- [ ] **Step 4: Run and see them pass**; open `eve_entry_preview.tscn` with `$G --path . assets/cutscenes/eve_entry/eve_entry_preview.tscn`
  and watch it once.
- [ ] **Step 5: Commit** — "Build the Eve entry cutscene scene with C's timeline ported to the new parts".

### Task 11: Camera path fixes

**Files:** Modify `assets/cutscenes/eve_entry/eve_entry.tscn` (Camera tracks only), `tests/eve_entry_timeline_test.gd`.

Samples come from `Animation.value_track_interpolate` every 1/60 s, through `CutsceneCamera.Shot()` with the
interpolated values. Points on the pilot (head points, foot marks) are global positions read from the scene in the
tree, posed at the sample time: `Timeline.Seek(t, true)` from a stop (not update-only, which skips the
animation-playback track that sets his clip; the method and audio keys it fires are harmless here), then
`skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)` so `SeatedPose` runs at once (Engine facts). The
pilot's origin is the seat, so his local marks are never compared with ship-space points directly. On-screen tests
project through the 1280×720 `SubViewport` camera (Global Constraints' measure rule).

- [ ] **Step 1: Write the failing tests** (they fail on the ported keys; each message prints the worst moment)
  - `test_face_in_sight`: from 0.6 to 3.3 s, rays from the eye to five points on his posed head (the Head bone's
    global position and ±8 cm sideways and up) hit nothing in a trimesh built from the Titan's `Hull` and `Cockpit`
    meshes (`create_trimesh_shape()`, placed by their global transforms), the glass excluded.
  - `test_push_in_is_steady`: the eye's distance to the fixed face point `BowShock.FacePoint` (-0.62, 2.38, -1.95)
    in ship space (not the posed Head bone, whose startle at 2.5 s is his, not the camera's). From 0.8 to 3.1 s,
    at every 1/60 s sample the approach speed stays between 0.5× and 1.5× its mean over that span (no stop, no
    surge); from 0.6 to 3.3 s the distance never increases and `fov` never increases. Print the worst sample.
  - `test_eye_acceleration`: under 60 m/s² everywhere except 3.3 – 3.9 s.
  - `test_no_rubber_band`: from 6.8 to 10.4 s, take the eye's distance d to the ship at every 1/60 s sample. It
    rises to one farthest point and never rises again after it (one pull-out, no second one), and its second
    difference `(d[i+1] − 2·d[i] + d[i−1]) × 3600` stays ≥ −60 m/s² everywhere (no out-then-in turnaround sharper
    than 60 m/s²; C's is about −362 m/s² at 8.98 s). Print the worst sample.
  - `test_roll_rate`: `Roll` changes under 0.5° per 1/60 s.
  - `test_shake_quiet_on_his_face`: `Shake` ≤ 0.1 from 0 to 3.3 s.
  - `test_feet_hidden`: at every sample the two foot marks (global positions) are outside the frame or behind the
    hull trimesh; on failure it prints every moment they show.
- [ ] **Step 2: Run and see `test_face_in_sight`, `test_push_in_is_steady`, `test_eye_acceleration` and
  `test_no_rubber_band` fail.**
- [ ] **Step 3: Rekey** `Camera:Eye`, `Target`, `fov`, `Roll` (keep cubic value tracks; add or move keys; switch a
  property to Bezier only if keys cannot hold it, and then the whole track, one Bezier track per component, with
  the test sampler reading it through `Animation.bezier_track_interpolate`). Keep every beat's framing: compare with frames cut from the
  preview mp4 with `$FF` at the same times. Do not rekey the camera to hide his feet. If `test_feet_hidden` fails
  after this step, stop and ask the user with the moments it printed: the design's answer is a faceted footrest
  modelled in `titan.blend`, and the Titan's model source is not in the repo (see the header).
- [ ] **Step 4: Run and see them pass.**
- [ ] **Step 5: Commit** — "Keep the canopy strut off his face and smooth the camera's push-in and pull-out".

### Task 12: Flight and cloud fixes

**Files:** Modify `eve_entry.tscn` (World tracks), `flight_world.tscn` (deck layout), `tests/eve_entry_timeline_test.gd`.

- [ ] **Step 1: Write the failing tests**
  - `test_pitch_follows_the_path`: `|Pitch − PathPitch(dAltitude, dDistance)| ≤ 2°` at every 1/60 s sample where the
    flash alpha < 0.95.
  - `test_pitch_is_smooth`: `Pitch` changes under 1° per 1/60 s.
  - `test_white_before_the_puffs`: at every sample where the lens is within a puff's near-fade distance (the puff
    material's `near_fade_to` + the puff's radius, from `CloudDeck.PuffTransforms()` placed by the world at that
    moment), the flash alpha ≥ 0.95.
  - `test_into_and_out_of_the_deck`: the ship is inside the deck's height band at the punch (10.45 – 10.9 s) and below
    its lowest puff from 11.0 s; the dive cloud is under the ship's path at 10.45 s; the camera at 11.1 s is inside
    the clearing.
  - `test_sea_past_the_fog`: at every sample the ocean's edge is farther from the camera than fog end + 1000 m.
  - `test_swoop_puff_motion`: the same measure as `PREVIEW_SWOOP_PUFF_PX` (Task 10, through the same 1280×720
    `SubViewport` camera), between 1/60 s samples, is at most half of it.
- [ ] **Step 2: Run and see them fail** (the pitch blend and the stipple at least).
- [ ] **Step 3: Rekey and lay out** — move the flash ramp earlier or steeper if needed (the flash then reaches 0.95
  before the lens reaches a puff); place `DiveCloud`, `ClearCentre`, `BaseHeight`, `LaneEnd` so the tests hold, and
  note in each property's `editor_description` what it depends on. If the deck moved, re-measure
  `PREVIEW_SWOOP_PUFF_PX` first as Task 10 Step 3b says, and update its comment.
- [ ] **Step 4: Run and see them pass.**
- [ ] **Step 5: Commit** — "Fly one continuous path through the cloud deck, white before the puffs".

### Task 13: Fire fixes and the look test

**Files:**
- Modify: `eve_entry.tscn` (plasma, Cover, Rim and Glow keys), plasma shaders, `eve_entry_sky.tres` (tonemapping),
  `flight_world.tscn` (Sun), `tests/eve_entry_timeline_test.gd`
- Create: `tests/eve_entry_look_test.gd` (rendered). The preview's numbers are measured once in Step 1 and written
  into the test as constants, with the command that measured them.

- [ ] **Step 1: Measure the preview.** Cut the preview's frames at 6.0 and 10.0 s from the mp4 (Global Constraints).
  Count (a) pixels with every channel ≥ 250 at 6.0 s; write the share into `eve_entry_look_test.gd` as
  `PREVIEW_CLIPPED_6S`, with a comment giving the frame and the count. (b) The preview's whole-frame "plasma cyan"
  share at 10.0 s (hue 175° – 205°, saturation ≥ 0.45, value ≥ 0.6) is its open sea (0.167), not its fire, so it is not
  a constant: the fire test measures the fire alone against C's pure light on the same frame.
- [ ] **Step 2: Write the failing tests**
  - In `eve_entry_timeline_test.gd`: `test_glow_follows_the_fire`: `CanopyGlow:Glow` stays at its 0 s value until
    `Plasma:Heat` ≥ 0.3.
  - In `eve_entry_look_test.gd` (the preview scene; first wait one frame at a time until the run has started —
    `Timeline.is_playing()` with `current_animation == "opening"` — so it works whether the preview plays at once or
    after Task 16's warm-up; then `Timeline.Seek(t, true)` and `Pause()`, so the pilot's clip is posed too; 480×270; read back with `get_texture().get_image()`, whose pixels are value × 255; shares, not
    counts, so the preview's 1280×720 frames compare; a frame first asserted non-trivial: at least 5 % of pixels
    differ from the median colour):
    - `test_core_not_clipped`: `PREVIEW_CLIPPED_6S` > 3 % (the design measured 10 – 13 %, so the test proves a
      real change from C), and at 6.0 s at most 3 % of pixels have every channel ≥ 250.
    - `test_fire_reads_over_cloud`: three renders of the 10.0 s frame: ON (as keyed), OFF (the fire hidden: `visible =
      false` on BowShock, Wake, Flare, Sparks and HullGlow and its copies on the Titan; CanopyGlow and AlertLamp stay)
      and C_LOOK (as keyed, `BowShock` `Cover` 0 and `Rim` 0). F(X) = pixels that are plasma cyan in X and not in OFF,
      inside the picture (between the letterbox bars). F(ON) ≥ 3 × max(F(C_LOOK), 0.001 × the picture's pixels).
    - `test_frozen_moment_is_still`: two renders of 5.0 s, 10 frames apart, equal within 1/255, ocean shown (its
      waves are stopped by `waves_per_hour` 0, Task 5); the astronaut's Head bone pose is equal in both, so his
      clip did not run on after `Pause()`.
    - `test_frame_rate_does_not_matter`: 8.5 s reached at 30 fps and at 60 fps match within 2/255, ocean shown.
- [ ] **Step 3: Run and see them fail** (the rendered pair on both drivers).
- [ ] **Step 4: Fix** — `Cover` keys at the climax; a wider rim at 9.5 – 10.6 s keyed on `BowShock:Rim`
  (`FresnelPower` and `Brightness` stay); the hull's side-and-top wrap; the `Sun` turned so the sky behind the ship
  at 9.5 – 10.6 s is its darker side; the ramp capped at cyan; a tonemapper in
  `eve_entry_sky.tres` (Filmic, ACES or AgX all work in Compatibility on both drivers; Reinhard equals Linear at the
  default white); `CanopyGlow:Glow` keys moved after the first heat.
- [ ] **Step 5: Run and see them pass** on GL and ANGLE.
- [ ] **Step 6: Commit** — "Make the fire read over the clouds and keep its core off flat white".

### Task 14: The reveal

**Files:** Modify `eve_entry.tscn` (Ship rotation, camera keys from 11.4 s), `flight_world.tscn` (Sun),
`tests/eve_entry_timeline_test.gd`, `tests/eve_entry_look_test.gd`.

- [ ] **Step 1: Measure the preview's ship.** Cut the 13.0 s frame from the mp4 with `$FF` (Global Constraints).
  Write into `eve_entry_look_test.gd`, with the command used: `PREVIEW_SHIP_RECT_13S`, the box around the ship in
  that 1280×720 frame (read by eye, 10 px margin), and `PREVIEW_SHIP_LUMA_13S`, the mean Rec. 709 luma of the
  pixels inside the box whose colour differs from the median of the box's border pixels by more than 0.1 (the
  ship, not the sky around it).
- [ ] **Step 2: Write the failing tests**
  - `test_reveal_moves`: from 11.4 to 14.3 s (the reveal; the fade to black after it does not count) the ship's
    projected centre, through the 1280×720 `SubViewport` camera, moves ≥ 15 % of the frame width, and
    `Stage/Ship:rotation` z spans ≥ 5° (staying within ±10°).
  - `test_reveal_lit_side` (look test): at 13.0 s the angle between ship → sun (the `Sun`'s global +Z, the way
    toward the sun) and ship → camera is ≤ 100°; the port's ship box is its AABB projected into the 480×270 render
    plus the same scaled margin, and the same luma rule inside it gives a mean above `PREVIEW_SHIP_LUMA_13S`.
- [ ] **Step 3–4:** fail, rekey (drift and bank keys, the camera lagging rather than dolly-zooming, the Sun turned
  if needed), pass. If the Sun turns, the whole look test (`test_fire_reads_over_cloud` included) must still pass on
  GL and ANGLE.
- [ ] **Step 5: Commit** — "Let the ship drift and bank into the light at the reveal".

### Task 15: Seek equals play, no garbage, no global state

**Files:** Modify `tests/eve_entry_timeline_test.gd`, `tests/eve_entry_parts_test.gd`; any component that fails.

- [ ] **Step 1: Write the tests**
  - `test_seek_equals_play` (timeline test): at 1.0, 2.6, 3.5, 6.8, 9.8, 10.5, 12.5 s, record the camera
    `Transform`, the world's `Basis` and `Ground.Position`, the `Body` (`ShipBuffet`) transform, every plasma
    material's uniforms, the cloud puff material's uniforms, every light's energy, the overlay values, and the
    astronaut's 35 bone global poses (copied inside `modification_processed`, so `SeatedPose` is applied) — once by
    `Seek(t, true)` from a stop, and twice by playing from 0 with `Timeline.CallbackModeProcess` set to Manual and
    `Timeline.Advance(step)` called once per frame, at steps of 1/60 s and 1/30 s. In the played passes the
    astronaut's own `AnimationPlayer` is set to Manual too and advanced by the same step right after
    `Timeline.Advance(step)`, so his clip runs at the timeline's rate whatever the engine's delta (the components
    still apply in their own `_Process`, one frame later, so read after that frame). All equal within 1e-4, except
    the bone poses: within the largest change any bone makes over one step of its clip at that moment (the test
    measures it by seeking the clip alone), since a clip started by the track during play lags its seek by up to
    one step.
  - `test_no_garbage_per_frame` (parts test): written as `route_test.gd`'s `test_npcs_make_no_garbage_frame_after_frame`:
    measure what reading the meter costs (`reading = -meter.AllocatedBytes() + meter.AllocatedBytes()`), then play
    the whole scene at 1/60 s and take `made = AllocatedBytes() − before − reading` from the first frame after
    `PlayOpening` has returned (after the run's first frame) to the last frame before `AnimationFinished` (the
    15.2 s frame excluded); 0 bytes on the main thread. A comment in the test says why the ends are left out: they
    hold only the slide controller's one-off allocations (the `StringName` from `"opening"`, `ToSignal`'s awaiter,
    the async box, the signal's arguments), which the slide code fixes and which are not per-frame.
  - `test_no_global_state_in_code`: no file under `scripts/cutscenes` contains `GD.Seed`, `GD.Randf`, `GD.Randi`,
    `GD.RandRange`, `Time.Get` or `DateTime`; no shader under `assets/cutscenes` contains `TIME`, `SCREEN_UV`,
    `VIEWPORT_SIZE` or `hint_depth_texture`.
  - `test_global_rng_untouched`: `Timeline.Play("opening")` then `Seek(3.5, true, true)` (update only, so no method
    key fires; Task 2 proves it); `seed(7)`, read `randf()`; `seed(7)` again; play with Manual 1/60 s steps from
    3.5 to 4.5 s (no method key in that window, the plasma on: Heat 0.3 – 0.42, Sparks 0.55 – 0.6); `randf()`
    gives the same number. (The 3.35 s `PlayStartEffect` would draw from the global generator through the slide's
    `AudioPlayerPool`, which is exempt.)
- [ ] **Step 2: Run them; fix what fails.**
- [ ] **Step 3: Commit** — "Prove the cutscene is a pure function of the timeline and allocates nothing per frame".

### Task 16: Shader warm-up

**Files:**
- Create: `scripts/cutscenes/CutsceneWarmup.cs`, `tests/eve_entry_warmup_test.gd` (rendered),
  `tests/run_eve_entry_warmup_test.sh`
- Modify: `eve_entry.tscn` (the `Warmup` node), `tests/eve_entry_parts_test.gd`, `tests/game_flow_test.gd`,
  `tests/eve_entry_look_test.gd` (only if it needs the warm-up wait; it already waits for the run to start)

**Interfaces:**
- `CutsceneWarmup : Node` [GlobalClass] — `[Export] Node3D Stage`, `[Export] Camera3D Camera`,
  `[Export] Vector3 DrawPoint` (ship space, m; default the face point (-0.62, 2.38, -1.95), inside every light the
  cutscene adds and at least one of the Titan's cabin lights, so on layers 1 and 20 alike; no point can be inside
  both the Titan's CorridorLight and DashboardLight, and light counts do not pick variants),
  `[Signal] WarmedUp`, `bool Done`, `Material[] Gather()`.
- What it does, in the game only (in the editor `Done` is true at once):
  1. Waits for its parent's `ready`, so every internal child exists.
  2. `Gather()`: every distinct material under `Stage`, internal children included
     (`FindChildren("*", "GeometryInstance3D", true, false)`): `MaterialOverride`, the surface override materials
     and the mesh's surface materials, hidden instances included.
  3. Puts the run's render state in place for one frame: `Stage` shown (its process stays disabled), `Camera`
     current (its environment, fog and glow with it), every light as it is at RESET (shown, energy 0 is fine).
  4. Under `Stage/Ship`, at `DrawPoint`, one 0.01 m `QuadMesh` per material on layer 1 and one on layer 20, shadow
     casting on; a material drawn by a `MultiMeshInstance3D` is drawn on a one-instance `MultiMesh` instead
     (instancing is its own variant), with `custom_aabb` set.
  5. Awaits `RenderingServer.FramePostDraw` — or, when `DisplayServer.GetName() == "headless"`, one
     `GetTree().ProcessFrame`, since a headless run never draws and `FramePostDraw` never fires (Engine facts; say
     so in the class comment) — then, if still valid, frees the quads, hides `Stage`, makes the camera that was
     current before current again (if still valid), sets `Done` and emits `WarmedUp`.
- Hosting rule, added to the design's "As built" (Task 19): the warm-up compiles the variants for the light types
  present at load. A host light of another type (a spot light, a shadowed omni) that is on during the warm-up but
  hidden during the run leaves the run's variants cold, so the host hides its lights for the warm-up frame too.

- [ ] **Step 1: Write the failing tests**
  - Every test that adds the real `eve_entry.tscn` (here and Task 10's real-scene tests in `game_flow_test.gd`,
    `test_inert_until_played` included) awaits the scene's `Warmup.WarmedUp` (or reads `Done` if it already
    finished) before its checks or `probe.Play`; the one exception is `test_freed_on_the_warmup_frame`.
  - `test_warmup_gathers_every_material` (parts test): after `WarmedUp`, seek to 1.0, 6.8, 10.5 and 13.0 s; every
    material drawn at those moments by a `GeometryInstance3D` under `Stage` that is visible in the tree
    (`MaterialOverride`, else the surface override material, else the mesh's surface material) is in the set
    `Gather()` returned; every gathered material drawn at none of the four moments belongs only to instances hidden
    at all four (Land's `Sea` with `sea_material.tres`), so an unexplained extra still fails. `Gather()` keeps hidden
    instances.
  - `test_draw_point_in_every_light` (parts test): `DrawPoint` (in world space) is within `omni_range` of every
    `OmniLight3D` under `Stage` whose owner is not the `Titan` (titan.glb) instance — ContactLight, HullLight,
    KeyLight, FillLight, AlertLamp's `Lamp` — and within `spot_range` and the cone of every such `SpotLight3D`;
    and within `omni_range` of at least one of the Titan's own cabin lights. A comment says why the Titan's lights
    are treated apart (CorridorLight's and DashboardLight's ranges do not overlap; variants depend on light type,
    not count).
  - `test_warmup_restores` (game_flow test): with a host camera current, after `WarmedUp`: the host camera is current
    again, `Stage` hidden and not processing, no quad left under `Stage`; then `test_inert_until_played` passes.
  - `test_freed_on_the_warmup_frame` (game_flow test): free the scene on its first frame → nothing logged, state
    unchanged, the host camera current.
  - `tests/eve_entry_warmup_test.gd` (windowed, `--resolution 1920x1080`, vsync off): load `eve_entry_preview.tscn`,
    wait for `WarmedUp`, then the run: no frame over 33 ms (`Time.get_ticks_usec` between frames), frames under
    black included; print the slowest five with their times.
  - `tests/run_eve_entry_warmup_test.sh <godot>`: on a throwaway copy of the project (the editor runner's pattern),
    with `config/use_custom_user_dir=true` and a new `config/custom_user_dir_name` added to the copy's
    `project.godot` (a fresh `user://`, so Godot's shader cache is empty), runs the test on GL, then again on a new
    user dir with `--rendering-driver opengl3_angle`; deletes the user dirs and the copy. The GPU driver's own cache
    is left alone, as the design says: on NVIDIA GL that cache makes the GL run nearly warm, so ANGLE is the run
    that proves a cold start; the script's header says so.
- [ ] **Step 2–4:** fail, implement, pass on both drivers. Then re-run `tests/eve_entry_look_test.gd` on GL and
  ANGLE and every headless test file of Tasks 1 – 15: all pass with the warm-up in place.
- [ ] **Step 5: Commit** — "Warm the cutscene's shaders up when it loads, so the first run never hitches".

### Task 17: Editing in Godot without touching the file

**Files:**
- Create: `tests/eve_entry_editor_test.gd`, `tests/run_eve_entry_editor_test.sh` (the `run_city_editor_test.sh`
  pattern: a throwaway copy, `<godot>` as `$1`; unlike the city runner it keeps the copy when a second argument
  names its folder, so its saved files can be read)
- Modify: the four scenes (their canonical form), any component whose editor path dirties a file

- [ ] **Step 1: Write the test** — the one exception to Global Constraints "Test files": it does not extend
  `tests/cutscene_harness.gd` (whose logger would fail every check after a headless save's dummy-renderer error)
  and follows `tests/city_editor_test.gd` instead: extends `SceneTree`, quits with 1 when not run in the editor,
  arms a 300 s watchdog, awaits the editor being ready, adds its own `OutputLog` (warnings and errors from
  `servers/rendering/dummy/` left out), opens scenes with `EditorInterface.open_scene_from_path`, prints the repo's
  `PASS  name  (detail)` / `FAIL  name  (detail)` from its own `check()` (failing on `ok` false or an error logged
  since the last check), fails every name in `const TESTS` that never reported, and quits with 1 on any failure.
  `tests/logged_errors.gd` and `tests/cutscene_harness.gd` are not changed for it. In the headless editor: open
  `eve_entry.tscn`; set `Timeline.assigned_animation = "opening"`, then
  `seek(t, true)` at 0.5, 3.5, 6.8, 10.5, 13.0 s (letting 3 frames pass at each) and check that every kind of
  component applied: the camera's `Transform` changed; `World.Basis == WorldBasis()` and
  `Ground.Position == GroundPosition()`; a shell visible at 6.8; the Overlay's internal rects match its values (the
  black rect's alpha equals `Fade` at 0.5 s); a bone pose of the astronaut's `Skeleton3D` differs between 0.5 s
  (Idle) and 3.5 s (Surprised). Save twice; both saved files equal the committed file byte for byte; no error
  printed. Same for `entry_ship.tscn`, `flight_world.tscn`, `titan_pilot.tscn`.
- [ ] **Step 2: Put the scenes in canonical form.** Run `sh tests/run_eve_entry_editor_test.sh "$G" <scratch copy>`.
  The first save of a hand-written scene rewrites the editor's bookkeeping (see "Engine facts"). For each scene whose
  first save differs from the committed file only in that bookkeeping, copy the saved file from the scratch copy
  over the committed one. Any other difference is a real fault: fix it at its cause (a setter writing a saved
  property outside RESET's reach, a missing RESET track, an override the editor rewrites, an audio track leaving an
  `AudioStreamPolyphonic` in a one-shot player's `stream`).
- [ ] **Step 3: Run** `sh tests/run_eve_entry_editor_test.sh "$G"` again; every check passes. Re-run the headless
  tests of Tasks 1 – 16: the canonical files change no value.
- [ ] **Step 4: Commit** — "Prove the cutscene can be scrubbed in Godot without changing its files".

### Task 18: Tools and cost

**Files:**
- Create: `tools/eve_entry_frames.gd`, `tools/eve_entry_cost.gd`, `tools/render_eve_entry.sh`

- [ ] **Step 1: Write the tools**
  - `eve_entry_frames.gd` (`-s`, windowed): `-- <out folder> [times…]`; defaults to the proof's twelve moments; writes
    `t<seconds>.png` at the window's size.
  - `eve_entry_cost.gd` (`sea_cost.gd`'s pattern, vsync off): at each proof moment, the median GPU time of 120
    frames (`viewport_get_measured_render_time_gpu`, zero readings left out; on ANGLE it always reads 0, so it is
    reported as unavailable) and the median frame time. Then a whole-run pass: with every shader already compiled,
    vsync off and `Engine.max_fps` 0, play `opening` once from 0 s to the end, record every frame's wall time
    (`Time.get_ticks_usec` difference between process frames), leave the first frame out, and print the frame
    count, p100, p99 and every frame over 16.7 ms with its run time.
  - `render_eve_entry.sh <godot> <ffmpeg> <out.mp4>`: Movie Maker (`--write-movie`, `--fixed-fps 60`,
    `--resolution 1280x720`) on `eve_entry_preview.tscn -- --quit-after-finished`, then ffmpeg to H.264 (crf 18) with
    AAC sound.
- [ ] **Step 2: Measure** at `--resolution 1920x1080`: every moment ≤ 8.3 ms GPU on GL; on ANGLE
  (`--rendering-driver opengl3_angle`, the whole-run pass) every frame of the whole run under 16.7 ms, the run's
  first frame excepted. If a moment is over, the cheapest fixes in order: an opaque material for the far sea, fewer
  deck clouds beyond the fog, lower puff detail; a fix's files (`ocean.tres` or a new far-sea material,
  `flight_world.tscn`, `CloudDeck.cs`, `cloud_puff.tres` or `cloud_puff.gdshader`) join this task's files, and
  before committing re-run `tests/eve_entry_parts_test.gd`, `tests/eve_entry_timeline_test.gd`,
  `tests/eve_entry_look_test.gd` on GL and ANGLE, and `tests/run_eve_entry_editor_test.sh`, with their PASS counts in
  the commit body. If the ANGLE run still has frames over 16.7 ms, record its p100 and p99 in "As built" (Task 19)
  as a deviation from Goal 11. Write the numbers into the commit body.
- [ ] **Step 3: Commit** — "Add the cutscene's still, cost and mp4 tools; measure it at 1080p".

### Task 19: Proof against the preview, and "As built"

**Files:**
- Create: `docs/superpowers/specs/2026-12-06-eve-entry-proof.png`
- Modify: `docs/superpowers/specs/2026-12-06-eve-entry-cutscene-design.md` (an "As built" section)

- [ ] **Step 1:** Stills of the port at 0.3, 1.5, 2.6, 3.5, 5.0, 6.8, 8.5, 9.8, 10.4, 11.4, 12.5, 14.0 s at 1280×720
  (`tools/eve_entry_frames.gd`); the preview's from the mp4 at the same times; a sheet with the two side by side per
  row, the time on the left, at 640 px per frame (ffmpeg `hstack`/`vstack` + `drawtext`).
- [ ] **Step 2:** Check each row against the spec's "Proof against the preview": the listed differences, and nothing
  else that changes the beat, framing or palette. Fix or report any other difference.
- [ ] **Step 3:** Render the mp4 with `tools/render_eve_entry.sh` to a folder outside the repo.
- [ ] **Step 4:** Write "As built" in the design: what differs from the design and why, the measured cost, the
  test counts, and the answers to its "Open assumptions" (the engine facts in Global Constraints): the skip seeks
  to 1 ms before the end with an update-only seek; the warm-up shows the stage under its own camera for one frame
  and the hosting rule's extra sentence (Task 16); the GL run of the warm-up test is nearly warm because of the
  driver's cache. Also record: the ocean's exception to the shader rule (the game's `sea.gdshader` still reads
  `SCREEN_UV` and a depth texture, for water depth rather than a screen-stuck pattern; its `TIME` is stopped by
  `waves_per_hour` 0), a deviation from the design's no-screen-pattern test; the reading of "one AnimationPlayer"
  (one owned by the cutscene scene, the others inside instanced sub-scenes, Task 10); the footrest outcome (not
  needed, or the moments `test_feet_hidden` printed and what the user decided); and the ANGLE p100/p99 if Task 18
  recorded a deviation.
- [ ] **Step 5: Commit** — "Add the side-by-side proof of the Eve entry cutscene against concept C".

### Task 20: Make it right

**Files:** Modify `unit-tests/tools/crap.py`, `unit-tests/tools/godot_mutants.py`; any code the checks flag.

Steps 1 – 3 run from `unit-tests/` in the worktree: the tools resolve `HudModel/bin`, `coverage.runsettings` and
`../nouveau-projet-de-jeu` against the working folder (each script's header says so).

- [ ] **Step 1:** Give `crap.py` and `godot_mutants.py` a repeatable `--test <res path>` option (default
  `res://tests/hud_test.gd`), and `crap.py` a repeatable `--namespace <prefix>` option (default `CapitalSpatial.Hud.`):
  a class is kept if its name starts with any given prefix, and `CapitalSpatial.Hud.Model.` stays excluded. With
  several `--test`s, crap.py runs coverlet once per test and scores each method by its best coverage across the
  runs, so a method is judged on all the given tests together. When `--test` names anything other than the default
  `res://tests/hud_test.gd`, both tools put `--fixed-fps 60` before `-s` in their Godot command line (crap.py
  inside coverlet's `--targetargs`, godot_mutants.py in `passes`), the command the new tests' `##` headers give; the
  default HUD command stays unchanged. The HUD's commands keep working unchanged (run them once).
- [ ] **Step 2:** `py -3.12 tools/crap.py --godot "$G" --test res://tests/game_flow_test.gd --test
  res://tests/eve_entry_parts_test.gd --test res://tests/eve_entry_timeline_test.gd --test
  res://tests/seated_pose_test.gd --namespace CapitalSpatial.Audio.
  --namespace CapitalSpatial.Game. --namespace CapitalSpatial.Cutscenes.`: no new function over the HUD build's CRAP
  threshold (a narrower prefix than `CapitalSpatial.` keeps the HUD's Godot-side classes, which these tests never
  run, out of the score).
  `py -3.12 tools/dry.py ../nouveau-projet-de-jeu/scripts/cutscenes ../nouveau-projet-de-jeu/scripts/audio ../nouveau-projet-de-jeu/scripts/game`:
  no clone the HUD build would not accept.
- [ ] **Step 3:** First run each `--test` once through godot_mutants.py's command with no mutation, and fix any
  failure (a failing or timed-out baseline makes every mutant look killed). Then
  `py -3.12 tools/godot_mutants.py --godot "$G" --test <each test> <files>` over the controller,
  overlay, camera, world and the plasma hub; every surviving mutant is killed by a new assertion or written down as
  equivalent in the design's "As built".
- [ ] **Step 4:** Diff each slide class against its slide (normalised whitespace): only the spec's deviations remain.
- [ ] **Step 5:** Run every test of the repo (headless, rendered on both drivers, the editor tests, `dotnet test` in
  `unit-tests/`) and list the counts.
- [ ] **Step 6: Commit** — "Check the cutscene code for complexity, duplication and mutants".
