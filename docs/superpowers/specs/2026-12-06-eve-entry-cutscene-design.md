# Eve entry cutscene: design

Date: 2026-12-06. Status: reviewed by the user, who picked one flat sea for the world. Size: a project-sized change.
New: the course's audio, game-state and cutscene classes (three autoloads and a bus layout); one cutscene scene with
about twenty small C# components and seven plasma shaders plus a cloud shader; tests and tools. Changed: `project.godot` (autoloads, one
render-layer name) and two shared quality tools (one option each). Nothing else in the game changes.

## Why

The hero flies the Titan into Eve's atmosphere. The game needs that moment as a short cutscene: him in his
astronaut suit in the cockpit, the ship wrapped in plasma, the punch through the clouds, then the island ahead. It
is also the course project's cutscene, so it is written in C# on the course's patterns
(`C:\Users\Remi\Downloads\note_jeu\slides.pdf`, « Audio, animation et cinématiques », slides 10 to 29) as tightly
as possible. Where the slides and the GDD disagree, the slides win (the user's instruction).

## What the player sees

One continuous camera move, 15.2 s, Neon-cyan plasma, letterboxed to 2.39:1. Times are the preview's.

| Beat | Time (s) | What happens |
| --- | --- | --- |
| Open | 0.0 – 0.6 | Fade in from black on his face through the canopy, from outside (fov 16). Soft cyan cockpit light. |
| Push-in | 0.6 – 2.5 | A slow push toward his face. He idles in his seat. |
| Alarm | 2.5 – 3.4 | He startles (2.5), the alarm sounds (2.65), he braces (2.6 – 3.4), the first plasma licks the nose, a whoosh (3.0), the crackle start effect (3.35). |
| Swing | 3.3 – 6.8 | The camera swings out around the nose as the fire builds: sheath, tail, sparks. Crackles at 5.0 and 7.4. Front three-quarter view at 6.8. |
| Pull-out | 6.8 – 9.6 | A wide chase. Full heat from 8.4. |
| Swoop | 9.6 – 10.45 | The camera rolls and follows the dive into the clouds. Whoosh 9.7, boom 10.45. |
| Punch | 10.36 – 11.4 | A cyan-white flash, full white 10.53 – 11.0; the fire goes out under the white; it clears by 11.4. Whoosh 11.2. |
| Reveal | 11.4 – 14.3 | Below the clouds, gliding toward the island. |
| Out | 14.3 – 15.2 | Fade to black; the sound fades. |

It plays once, when the Titan first enters Eve's atmosphere (said when the concepts were shown). Later entries
must take under 2 s (GDD), so they are not this cutscene.

## Approaches

**The look.** Three in-engine previews with sound were rendered as mp4s: A « Meteor » (an edit of wide shots),
B « Pilot's seat » (mostly in the cockpit), C « One take » (no cuts). **Picked: C.** Its contact sheet (two frames a
second) is committed beside this document as the reference: `2026-12-06-eve-entry-concept-C-sheet.png`. The
preview's sources stay in `.superpowers/eve-entry-preview/` (git-ignored); they render C again when needed.

**The build.** Three ways were offered:

- **Port it and clean it up. Picked.** Bring the pieces C uses into the game, write the course classes as on the
  slides, make the effects small C# components with their shaders, commit the timeline as an `opening` animation
  edited in Godot, and fix the flaws. Side-by-side frames prove the port matches the preview.
- Rebuild from scratch with the mp4 as reference: cleaner code, but it drifts from the picked look and redoes the
  tuning by eye.
- Port it but keep the Python generator: exact keys, but edits made in Godot are lost on regeneration, against the
  slides' rule that timing lives in the timeline.

## The world under the ship (the user's decision)

In the preview, the first 10.6 s fly over Eve's game model scaled up 300 times (a 9 km ball), and a flat "sky set"
takes over under the white flash. That small ball caused four flaws: the ground read as a toy planet with a hard
table-edge horizon, the haze colour could not match the glowing air, a star pulsed in the daylight sky, and the
ship's attitude jumped 20° under the white.

**Picked: one flat sea.** One sea to the horizon, the island, one cloud deck, one sun and Eve's day sky
(`eve_sky.tres`'s colours) from the first frame to the last. The four flaws go away by construction, the ship
really dives through the deck it comes out under, and the picture matches the surface the player lands on. The wide
shots lose the curved horizon and the peach glow of the air seen from above, knowingly. Not picked: keeping the
small planet and fixing each flaw on it.

## Glossary

- **Cutscene scene**: `eve_entry.tscn`, everything the cutscene needs, instanced in a level (slide 29).
- **Host**: the level the cutscene is instanced in (later, the space scene).
- **Timeline**: the scene's AnimationPlayer; **opening** is its one animation (slide 22). **RESET** is Godot's
  editor helper holding the idle values (see "Frame order and time").
- **Stage**: the part of the scene that is drawn: the world, the ship and the pilot. Hidden and inert until played.
- **Ship space**: the cutscene's own frame. The ship stays at its origin, nose toward -Z, up +Y; the camera is keyed
  in it. **The world moves**: the world is placed around the ship each frame from keyed altitude, distance and pitch.
- **Heat**: how hot the plasma is, 0 to 1. Every plasma part reads it from one place.
- **Flash**: the white (or tinted) full-screen layer. **Fade**: the black one. **Letterbox**: the bars.
- **Brace**: how far he grips and leans back, 0 to 1.
- **The ending**: what both a full run and a skip end with: the timeline at its last frame, `Gameplay` state, the
  gameplay camera current, the overlay clear, the stage inert, the `Finished` signal.
- **Seek equals play**: the picture and every keyed value at a moment are the same whether the timeline played to
  it at any frame rate or jumped to it.

## Goals

1. **The course classes as on the slides.** `AudioCue`, `AudioManager` (an autoload scene), `AudioPlayerPool`,
   buses Master, Music and SFX, `GameState { Gameplay, Cutscene }`, `GameManager`, `CameraManager` and
   `CutsceneController` read like slides 10 to 29, with only the deviations listed in "The course classes".
2. **One cutscene, one scene.** The root carries the `CutsceneController`; it has one Camera3D, one AnimationPlayer
   whose game animation is `opening`, and the Area3D trigger (slide 29). All four track types are used: property,
   method call, audio playback and animation playback (slide 19).
3. **Timing lives in the timeline.** No time, duration or beat is written in C#. The controller only orchestrates
   (slide 27). Every look parameter that changes over the cutscene is a keyed property.
4. **It matches C.** At each named moment in "Proof against the preview", the port's frame has the preview's beat,
   composition and colours, except where a listed fix changes it.
5. **C's flaws are fixed.** Each flaw in "What changes from the preview" has a fix and a test.
6. **Editable in Godot.** Scrubbing `opening` in the editor shows the cutscene (camera, world, plasma, overlay,
   pose). Saving the scene after scrubbing writes the same bytes as before.
7. **Seek equals play.** Every keyed value and every effect is a pure function of the timeline's position.
8. **It hands back cleanly.** After the ending the game is in `Gameplay`, the gameplay camera that was registered is
   current, the screen is not black or barred, the stage is hidden and inert, the loops are stopped, and `Finished`
   was emitted once.
9. **Skip.** `skip_cinematic` (Enter) during the cutscene leads to the same ending as watching it, and no sound
   starts after the skip.
10. **Inert until played.** Before the trigger fires, the cutscene shows nothing, plays nothing, has no collider in
    physics apart from its trigger, and leaves the host's environment, cameras and lights untouched. The one
    exception is its shader warm-up: ten drawn frames when it enters the tree (see "As built"), which the host covers
    with its loading screen (see "How it runs").
11. **Cost.** At 1920×1080 on the dev machine (RTX 3060), every named moment renders in at most 8.3 ms GPU on native
    OpenGL (median of 120 frames); the whole run holds 60 fps on ANGLE with vsync off; the cutscene's C# allocates
    0 bytes per frame. **No hitch:** no frame of the run takes over 33 ms, frames under full black included, on GL
    and on ANGLE, on the first run after Godot's shader cache was emptied (a fresh `user://` folder; the GPU
    driver's own cache is not cleared), once the warm-up has run. This is the climate design's measure.

## Non-goals

Flying the Titan in space, placing the cutscene in the space scene, the switch to the surface scene, saving that it
was seen, suspending the player's controls (the player will read `GameManager.IsGameplay`), feeding the HUD, music,
dialogue or subtitles, concepts A and B, the GDD's intro cinematic.

## Anti-goals

- **No global state touched.** No `GD.Seed`; no effect draws from the engine's random generator (the slide's
  `GD.RandRange` in `AudioPlayerPool` stays: it reads the generator, it never reseeds it). No shared `.tres` is
  edited at run time. The world environment is never written.
- **No hidden clocks.** No `TIME` in the cutscene's shaders; no state carried from frame to frame in any effect;
  no wall clock.
- **No screen-stuck patterns.** No cutscene shader takes its pattern from `SCREEN_UV` or `VIEWPORT_SIZE`.
- **No leftovers.** Nothing of the cutscene processes, draws or sounds outside a run.
- **No scene churn.** The editor never saves values written by the cutscene's scripts.

## Constraints

- **Engine.** Godot 4.7.2 .NET (C#, net8.0), GL Compatibility, Jolt. Native OpenGL and ANGLE.
- **Window.** The project stays 1152×648 (the route and warp tests assume it). Renders use `--resolution`.
- **C# style.** The repo's style everywhere except the slide classes: no `private` keyword, `_camelCase` fields,
  exports as public auto-properties under `[ExportGroup]` with a `///` line giving the meaning, unit and special
  values, units in the range suffix, `[Tool] [GlobalClass]` for designer-facing nodes, mistakes shown through
  `_GetConfigurationWarnings`, cached `StringName`s, file-scoped namespaces, about 120 columns.
- **Nullable** stays off for the project; only files that need annotations say `#nullable enable`.
- **Shaders.** No negative int reaches `%`; hashes are `uint`; no function named `mix`; every divisor has a floor so
  a zero uniform draws nothing; `smoothstep` edges always in order.
- **Shared look rules.** The haze is one colour written three times (sky horizon = ground horizon = fog colour). A
  sky is never edited in place.
- **Tests** run as GDScript `SceneTree` scripts in `tests/`; C# a test needs goes in a small helper in `tests/`.
  Engine errors and warnings fail a test.
- **Staging.** Commits name their files; never `git add -A` or `git add .`.

## Design

### Where the work happens

Local `main` is 21 commits behind `origin/main`, which has the HUD and the `skip_cinematic` action. The work happens
in a worktree branched from `origin/main` under `.claude/worktrees/`; this document and the plan move there.

### Files

Paths are under `nouveau-projet-de-jeu/` unless they start with `docs/`.

| Path | What |
| --- | --- |
| `scripts/audio/AudioCue.cs`, `AudioManager.cs`, `AudioPlayerPool.cs` | Slides 10 – 16. Namespace `CapitalSpatial.Audio`. |
| `scripts/game/GameState.cs`, `GameManager.cs`, `CameraManager.cs` | Slides 24 – 26. Namespace `CapitalSpatial.Game`. |
| `scripts/cutscenes/CutsceneController.cs` | Slide 28 plus the trigger, skip and `Finished`. Namespace `CapitalSpatial.Cutscenes` (all of `scripts/cutscenes`). |
| `scripts/cutscenes/CutsceneTiming.cs` | One constant: the process priority every component applies at, after the timeline. |
| `scripts/cutscenes/Keyed.cs`, `CutsceneRun.cs`, `Warnings.cs`, `SeededNoise.cs` | The helpers the components share: a setter that stores a new value; what the camera and the overlay share about a run; the editor's configuration warnings; the seeded noise of every shake and flicker. |
| `scripts/cutscenes/CutsceneCamera.cs` | Camera from keyed eye, target, roll and shake. |
| `scripts/cutscenes/CinemaOverlay.cs` | Flash, fade and letterbox. |
| `scripts/cutscenes/FlightWorld.cs`, `CloudDeck.cs` | The world that moves; the cloud deck. |
| `scripts/cutscenes/SeatedPose.cs`, `ShipBuffet.cs` | The pilot's seated pose; the ship's shaking. |
| `scripts/cutscenes/plasma/*.cs` | `EntryPlasma`, `PlasmaPart` (the base of the parts), `PlasmaLook`, `PlasmaTubeMesh`, `BowShock`, `PlasmaWake`, `HeadFlare`, `PlasmaSparks`, `HullGlow`, `CanopyGlow`, `AlertLamp`, `TitanParts` (checks the Titan's nodes the glows read). Namespace `CapitalSpatial.Cutscenes.Plasma`. |
| `scripts/cutscenes/CutsceneWarmup.cs` | Draws every shader of the cutscene for ten frames (see "As built") when the scene enters the tree in the game, then frees what it drew and drains the finalizers (the climate design's `ClimateWarmup`). |
| `scripts/cutscenes/CutscenePreview.cs` | Preview helper: plays the cutscene when its scene starts; quits after `Finished` when asked. Never in a game scene (the `HudStandIn` precedent). |
| `assets/audio/audio_manager.tscn` | The autoload scene: root `AudioManager`, child `MusicPlayer` (slide 14). |
| `default_bus_layout.tres` | Master (hard limiter, ceiling -1.5 dB), Music (0 dB), SFX (+1 dB). |
| `assets/cutscenes/eve_entry/eve_entry.tscn` | The cutscene scene. |
| `assets/cutscenes/eve_entry/entry_ship.tscn` | The ship: the Titan, the pilot, `ShipBuffet` and the plasma, instanced by `eve_entry.tscn`. |
| `assets/cutscenes/eve_entry/eve_entry_preview.tscn` | The cutscene plus `CutscenePreview`, for renders and for watching it. |
| `assets/cutscenes/eve_entry/eve_entry_sky.tres` | The camera's environment: Eve's day sky (the colours of `eve_sky.tres`), fog 150 → 2600 m, glow, Linear output (no tonemapper). |
| `assets/cutscenes/eve_entry/cloud_puff.gdshader`, `cloud_puff.tres`, `ocean.tres` | Puffs; the ocean's material on the game's `sea.gdshader`. |
| `assets/cutscenes/eve_entry/plasma/*` | `plasma.gdshaderinc`, `bow_shock`, `plasma_wake`, `head_flare`, `plasma_sparks`, `hull_glow`, `canopy_glow` shaders; `plasma_neon.tres` (the one look). |
| `assets/cutscenes/eve_entry/sfx/*.wav`, `cues/crackle.tres` | The eight generated sounds; the start effect's cue. |
| `assets/space/titan/titan_pilot.tscn` | The seated pilot: the astronaut, his `SeatedPose` and its marks, placed from his seat. |
| `tests/*`, `tools/*` | See "Tests" and "Tools". `tests/run_eve_entry_gc_stress.sh` and `tools/eve_entry_tool_run.gd` (the start of the preview's run, shared by the frames and cost tools) are among them. |
| `unit-tests/tools/crap.py`, `godot_mutants.py`, `godot_tests.py` | `--test` (both) and `--namespace` (`crap.py`) repeat, each to name a test or a namespace prefix (defaults unchanged); `godot_tests.py` holds the HUD's test path and the fixed-fps rule they share. |
| `docs/superpowers/specs/2026-12-06-eve-entry-concept-C-sheet.png` | The reference. |

`project.godot` gains the three autoloads in this order (CameraManager's `_Ready` reads `GameManager.Instance`):
`AudioManager="*res://assets/audio/audio_manager.tscn"`, `GameManager="*res://scripts/game/GameManager.cs"`,
`CameraManager="*res://scripts/game/CameraManager.cs"`, and the 3D render layer 20 named `cutscene_cabin`. The `C#`
feature line the editor adds is committed with them.

### The course classes

Each is the slide's code, byte for byte apart from indentation and these deviations:

| Class | Slide | Deviations |
| --- | --- | --- |
| `AudioCue` | 10 | Namespace; `#nullable enable` (the slide's `?`). |
| `AudioManager`, `audio_manager.tscn` | 11 – 14 | Namespace; `#nullable enable`. |
| `AudioPlayerPool` | 15 – 16 | Namespace; `#nullable enable`; one line `player.MaxDb = cue.VolumeDb;`. At distance 0 (the slide's own start effect plays at the camera) a 3D player sounds at `MaxDb`, +3 dB, whatever the cue says; the preview measured -8 and -20 dB cues coming out alike. |
| `GameState` | 24 | Namespace. |
| `GameManager` | 25 | Namespace; `#nullable enable`; `using Godot;` and `public partial class GameManager : Node` around the members the slide shows. |
| `CameraManager` | 26 | Namespace; `#nullable enable`; `using Godot;` (the slide shows no `using`). |
| `CutsceneController` | 28 | Namespace; `#nullable enable`; `using` lines for `System.Threading.Tasks`, `CapitalSpatial.Audio`, `CapitalSpatial.Game` and `Godot` (the slide shows none). Additions, each because slide 29 or the GDD asks for it and no slide shows the code: `[Export] Area3D _trigger`, `_Ready` connecting `BodyEntered`, `OnTriggerBodyEntered`, which waits for the `Warmup` child (when there is one and it is not `Done`) before `PlayOpening`; `[Signal] Finished`, emitted after `SetState(GameState.Gameplay)`; skip; the cut-off guard. |

The namespaces are forced: the HUD already has `CapitalSpatial.Hud.Model.GameState` (seven states), and a global
`GameState` hides it and breaks `Hud.cs` (checked by compiling). The slides' `private` fields and `[Export] private`
stay in these classes only.

**The controller's additions.**
- **Trigger.** `OnTriggerBodyEntered` is `async void` and awaits `PlayOpening()`, so an exception reaches Godot's
  log instead of vanishing with a discarded task. It plays once per instance and only while
  `GameManager.Instance.IsGameplay`. When a child `CutsceneWarmup` named `Warmup` exists and is not `Done`, it first
  awaits its `WarmedUp`, then checks that the game is still in `Gameplay` and the node still in the tree, so a body
  that reaches the trigger during the load never starts a run on cold shaders.
- **Skip.** In `_UnhandledInput`, while its run is on, `skip_cinematic` seeks the timeline to its end. The timeline
  then finishes as if watched: the end keys apply, `AnimationFinished` fires, and the slide's `PlayOpening` ends
  normally.
- **Cut off.** If the scene leaves the tree during its run, `_ExitTree` sets `Gameplay`, so the game is never stuck
  in `Cutscene`.
- `PlayOpening` stays as on the slide (`async Task`). GDScript cannot call a `Task` method, so tests go through a C#
  helper, `tests/CutsceneProbe.cs`.

### Names: slides, GDD and HUD

| Here (slides) | GDD | HUD (`origin/main`) |
| --- | --- | --- |
| `CutsceneController` | CinematicDirector (5.6) | — |
| `GameState { Gameplay, Cutscene }` in `CapitalSpatial.Game` | Menu, Cinematic, Space, Planet, Paused, Victory, Defeat (table 12) | the GDD's seven, in `CapitalSpatial.Hud.Model` |
| Area3D trigger on entering | « Entrer dans l'atmosphère » on interact (E) | that prompt, inside the planet's area |
| Letterbox 2.39:1 in the cutscene's overlay | — | 78 px bars and « Passer » in `CinematicBars` |

Mapping `Cutscene` to the HUD's `Cinematic`, and choosing whose bars show, belong to the work that wires the HUD to
the game. `PlayOpening` is public, so a level that prefers the interact prompt can call it and leave the trigger off.

### The scene

```
EveEntry (Node3D, CutsceneController)  _timeline, _camera, _startEffect = cues/crackle.tres, _trigger
├─ Stage (Node3D)  idle: hidden, process disabled; keyed on at 0 and off at the end
│  ├─ World (FlightWorld)  Altitude, Distance, Pitch, Heading
│  │  └─ Ground (Node3D, placed by World)
│  │     ├─ Land (eve_land.tscn), Ocean (40 km plane, ocean.tres), Sun (DirectionalLight3D)
│  │     └─ Clouds (CloudDeck)
│  ├─ Ship (Node3D, at the origin; rotation keyed for small banks)
│  │  └─ Body (ShipBuffet)  Buffet
│  │     ├─ Titan (titan.glb, visual only: no body, no shapes)
│  │     ├─ Pilot (titan_pilot.tscn)  its AnimationPlayer and SeatedPose are keyed
│  │     └─ Plasma (EntryPlasma)  Look, Heat, Brightness
│  │        ├─ BowShock, Wake, Flare, Sparks, HullGlow, CanopyGlow, AlertLamp
│  │        └─ ContactLight (OmniLight3D: the fire's light on the clouds)
├─ Camera (CutsceneCamera)  environment = eve_entry_sky.tres
├─ Overlay (CinemaOverlay, CanvasLayer)
├─ Sound (Node)
│  ├─ Hum, Rumble, Roar, Wind  (AudioStreamPlayer, looping streams, bus SFX)
│  └─ Whoosh, Crackle, Alarm, Boom  (AudioStreamPlayer, bus SFX, played by audio tracks)
├─ Trigger (Area3D, sphere 50 m: Eve's AtmosphereEntry size; mask 1, the Titan's layer)
└─ Timeline (AnimationPlayer)  library "": opening, RESET
```

### How it runs

0. **Warm-up.** When the scene enters the tree in the game, `CutsceneWarmup` draws one small quad per cutscene
   shader in front of the current camera for ten drawn frames (see "As built"), under the scene's lights and the camera's environment, then
   frees them. Compatibility compiles a shader on its first draw (the climate design measured 0.2 s per unshaded
   shader, and 0.7 s on GL, 2.2 s on ANGLE, for a lit one), and a slow frame would also make the timeline skip
   ahead by its length. Warming up at load keeps every frame of the run on time.
1. **Idle.** The stage is hidden with its process disabled, the loops are stopped, the overlay draws nothing, and
   the trigger monitors. Nothing else of the cutscene is in physics: the Titan is the `.glb` alone, and at game
   start `FlightWorld` takes every `CollisionObject3D` under it out of physics (`DisableMode` Remove, process
   disabled), since `eve_land.tscn` brings its ground, rocks, deposits and two areas.
2. **Start.** A body on layer 1 enters the trigger while in `Gameplay`. `PlayOpening` (slide 28): `Cutscene` state,
   `Play("opening")`, `CameraManager.Activate(camera)`, then await `AnimationFinished`.
3. **The run.** The timeline drives everything. Its first keys show the stage, start the loops and set the fade to
   black. The method key at 3.35 s calls `PlayStartEffect` (the slide's), which plays the crackle cue through the
   `AudioManager` pool at the camera.
4. **The ending.** The last keys (15.2 s, under full black) hide the stage, disable its process and stop the loops.
   `AnimationFinished` → `SetState(Gameplay)` → `CameraManager` makes the registered gameplay camera current (slide
   26) → `CinemaOverlay`, which listens to `GameManager.StateChanged` (and unsubscribes in `_ExitTree`), clears the
   screen → `Finished`.
5. **Hosting rule** (for the later flight work). The cutscene never touches its host. The host loads it behind its
   loading screen, so the warm-up frames are not seen. While the state is `Cutscene`, the host hides its own world,
   lights and HUD (it hears `GameManager.StateChanged`, as `CameraManager` does); otherwise its sun would light the
   stage and draw a second sun disc in the sky. A host that changes scene on `Finished` does it under its own black.

### Frame order and time

- **Store, then apply once.** Keyed setters only store their value. Each component applies once per frame in
  `_Process` at `CutsceneTiming.AfterTimeline` (100), after the timeline (priority 0) has written the frame's keys.
  In the editor, setters also apply at once, so scrubbing shows the result without waiting for a frame.
- **One clock.** Anything that moves on its own (flicker, shake, buffet, the plasma's flow, the sparks) reads the
  timeline's position through an exported `Timeline` reference; nothing adds up deltas. The shake's speed is keyed
  as its integral, `ShakePhase`, so changing speed never jumps and a seek lands on the same phase.
- **Seek equals play** follows: every value at a moment is a function of the position alone.
- **Editor preview.** The components are `[Tool]`. Godot's `reset_on_save` applies RESET before saving, so the file
  always holds the idle values, never scrubbed ones; RESET is therefore the idle state (stage hidden, fade 0, heat 0,
  shake 0, cabin lights as built). Drawn effects live in internal children without an owner (the repo's
  `CheckpointFollower` pattern), with materials duplicated from the `.tres` the scene saves, so per-frame uniforms
  never reach the file. Changes to the Titan's own nodes (the cabin dimming) happen only in the game; the editor
  shows the cabin as built.

### The flight world

`FlightWorld` places `Ground` so that the ship, fixed at the origin, flies a straight course: the world turns by
`Heading` and `Pitch` (nose down is positive) and `Ground` sits at `(IslandOffset.x, -Altitude,
IslandOffset.y + Distance)`. Altitude and distance are metres. `Pitch` is keyed, not derived from the motion, and
a test holds it to the flight path (within 2°, while the flash is under 0.95).

The flight continues C's numbers: about 900 m and 290 m/s at the start, about 300 m and a 30° dive into the deck at
10.45 s, out under the deck by 11.0 s, then a glide from about 250 m to 170 m at 210 → 115 m/s toward the island.

- **Sea.** A 40 km plane with the game's `sea.gdshader` (C's sky set used the same); `eve_land`'s own 1 km sea is
  hidden by an instance override. The sea reaches past full fog in every frame, so its edge is never seen.
- **Sky and haze.** `eve_entry_sky.tres` on the camera: the colours of `eve_sky.tres`, which a test compares, and
  fog 150 → 2600 m in the haze colour. The world environment is never touched.
- **Clouds.** One `CloudDeck`: a deck around 300 m with a clearing where the camera comes out of the white, the dive
  cloud on the ship's path, and a few low clouds. Each group draws from its own seeded `RandomNumberGenerator`
  stream, so retuning one group does not move the others. Puffs are built into an internal MultiMesh child at ready
  (editor and game). The puff shader keeps C's near-fade and belly light; its sky-side light follows the sun instead
  of a fixed direction.
- **Sun.** One sun under `Ground`, placed so that the plunge has a darker background behind the ship and the reveal
  sees its lit flank.
- Dropped with the small planet: `StageSet`, `SpaceSet`, `SkySet`, `OrbitClouds`, `FlightPath`, the scaled
  `eve.tscn`, the air-shader copy, `space_env.tres`, the set switch and the burst clouds.

### The ship, the pilot and the seated pose

- **Ship.** `Ship` stays at the origin; its rotation is keyed only for small banks (±10°) at the reveal. `Body`
  carries `ShipBuffet`, which shakes it from the clock (`Buffet` keyed, 0 to 1). The Titan is `titan.glb` instanced
  directly, so it has no physics.
- **Cabin layer.** The cockpit mesh and the pilot's meshes are on render layer 20 (`cutscene_cabin`), set as
  instance overrides in the scenes. The cockpit's fire lights light layer 20 only; the hull's fire light lights
  layer 1 only.
- **Pilot.** `titan_pilot.tscn` holds the astronaut, his `SeatedPose` under the Skeleton3D, and the seat, foot and
  hand marks relative to his origin (the seat). His `AnimationPlayer` plays Idle, then Surprised at 2.5 s (an
  animation-playback track).
- **Seated pose.** He has no sitting clip. `SeatedPose` (a `SkeletonModifier3D`) puts his hips on the seat, his feet
  on the marks and his hands on his thighs or the armrests with two-bone IK, after his clip has posed him, so his
  face, spine and head keep the clip's acting. `Brace` (keyed) blends the hands toward the grip and closes the
  fingers. Cleaned from the preview: `[Tool]`; `Brace` used as keyed (the easing is in the keys); fingers blend from
  the clip's rotation (no snap at the first brace frame); bones checked once at bind; named constants; `ArmsFromClip`
  dropped.
- The preview's box pedals go unless a frame shows his feet (the builder checks the camera path); if one does, a
  faceted footrest is modelled in `titan.blend`.

### The plasma

`EntryPlasma` holds what all parts share: `Look` (`plasma_neon.tres`: C's palette), `Heat` and `Brightness` (C's
`BrightnessBoost`), and the clock. Each part reads them and drives its own material and lights.

| Part | Keyed | Draws |
| --- | --- | --- |
| `BowShock` | `FaceClear`, `Cover` | The outer and inner shells (`PlasmaTubeMesh`), outside view only. `FaceClear` clears a cone from the camera to his face, in the ship's space, with a ragged edge (replaces C's screen-band mask). `Cover` blends the fire over what is behind it (premultiplied alpha): 0 is C's pure light, 1 lets cyan read over white cloud. |
| `PlasmaWake` | `Trail` | The tail; its length is a property of the wake, not of the look. |
| `HeadFlare` | `Size`, `Near`, `Far` | The glare at the nose; its size is a share of the screen. |
| `PlasmaSparks` | `Amount` | Orange embers drawn by a MultiMesh shader from instance id and clock: no particle simulation, no seed, smooth at any frame rate. Streaks at least as long as a frame's travel. |
| `HullGlow` | — (Heat) | The hull's glow, nose faces and flanks, as an inflated copy of the hull meshes; plus the hull's fire light. Tints the white hull rather than adding to it. |
| `CanopyGlow` | `Glow`, `CabinLights` | The glass's glow (pattern on the glass, not the screen); the cockpit's key and fill lights; dims the Titan's cabin lights. |
| `AlertLamp` | `Alert` | The red alarm lamp blinking. |
| `ContactLight` | `light_energy` | A plain OmniLight3D; its colour comes from the look. |

`PlasmaTubeMesh` is a `[Tool]` `PrimitiveMesh` with its shape in the scene (tip, length, widths, rings), so the
shells show in the editor and their sizes reach the shaders as uniforms instead of being copied.

Cleaned from the preview: no `GD.Seed`, no particles; no node-lifetime clock or low-pass state; no 23 Hz hull
flicker (it strobed at 30 fps); 0 bytes per frame (cached names, no per-frame arrays); the inside-cockpit branch and
the wake's far and chase-camera logic dropped (C never uses them); the wrapped noise takes whole counts around the
tube (C's Neon scale put a seam down the starboard side); `smoothstep` edges in order; the colour ramp tops out at
saturated cyan and leaves white to a small tip; the five unused looks dropped.

### Camera

`CutsceneCamera` (C's `ShakeCamera`): keyed `Eye` and `Target` in ship space, `Roll` (degrees), `Shake` (0 to 1,
felt as its square) and `ShakePhase`; `fov` and `near` are keyed directly. It places itself in its parent's space,
so the cutscene works wherever the host puts it. The shake comes from its own seeded noise and is exactly zero at 0.
`HoldInWorld` and its link to the sets are dropped.

### Overlay

`CinemaOverlay` (a CanvasLayer): `Flash` is one colour whose alpha is the amount (C needed two tracks), `Fade` is
the black, `Letterbox` 0 to 1 brings in bars that make a 2.39:1 frame from whatever the window's aspect is (C's
share of the height was right only at 16:9). Layers at 0 are hidden, so they cost nothing. It clears itself when
the state returns to `Gameplay`.

### Sound

The eight generated sounds stay (the project has no other audio yet), with their generator in `tools/` taking the
ffmpeg path as an argument. The four loops are keyed `playing` (on at 0, off at the end) and `volume_db` (-60 dB is
silence); none autoplays. The four one-shots play from audio tracks; each player's `volume_db` is its only level.
The start effect is the one sound that goes through `AudioManager.PlayEffect` with its `AudioCue`, as slide 28
shows. All on the SFX bus. The boom keeps C's -2 dB.

### The timeline

The preview's `opening` is the starting point, ported track by track to the new names, then cleaned:

- Constant single-key tracks become plain properties (12 tracks in C).
- Every key sits on the 1/30 s grid, and no two keys of a track are closer than one frame. C's twenty 1 ms "hair"
  jumps under the white become one-frame steps, still under full white.
- The 48 baked sky-set keys become a few keys per track on `Distance` and `Altitude`; `Pitch` is keyed.
- Values derived in Python (the cloud clearing, the dive cloud's place) are noted in `editor_description` with what
  they depend on, and a test checks they still match the camera path.
- Beats are marked with animation markers (open, alarm, swing, pull-out, swoop, punch, reveal, out).
- No track writes into a resource: every path ends on a node property.

### What changes from the preview

| Flaw in C | Cause | Fix | Test |
| --- | --- | --- | --- |
| A canopy strut slides over his face, 2.2 – 2.85 s (told to you) | The eye and fov tracks' cubic curve overshoots its keys; Surprised lifts his head into it | Keys that keep the face segment on its line | Sight lines from the eye to his face clear the hull from 0.6 to 3.3 s |
| The fire barely reads over white clouds, 9.5 – 10.6 s (told to you) | Additive light over near-white adds nothing; side-on view shows a thin rim; dark flanks | `Cover` on the shells, a wider rim at the climax, flank glow, a darker background behind the plunge, day ambient | At 10.0 s, the fire's plasma-cyan pixels (cyan with the fire shown, not cyan with it hidden) number at least three times those of C's pure light with C's colours (shells at `Cover` 0 and `Rim` 0, `EdgeColor` (0.18, 0.3, 1), `CoreColor` (0.9, 0.97, 1) and the head flare at render priority 3, all put back afterwards) on the same frame |
| The push-in hitches (surge, stop, reverse) | Same curve | Same keys | The eye moves steadily toward his face from 0.6 to 3.3 s |
| A rubber-band pull-back, 8.5 – 9.45 s | A far key at 9.0 s between two nearer ones (300 m/s² turnaround) | One held far point or no reversal | The eye's acceleration stays under 60 m/s² outside the swing |
| The ship's attitude jumps 20° under the white | Two sets derived their dive differently | One world, `Pitch` keyed | Pitch changes under 1° per frame at 60 fps and follows the path |
| Dither stipple through the half-white | The camera enters the puffs' fade band before full white | Full white first | Flash ≥ 0.95 whenever a puff's near fade is active |
| The swoop strobes | 30 fps render, speed, a roll reversal | Render at 60 fps, a gentler roll | Roll rate under 0.5° per frame; puff motion on screen at most half the preview's |
| The first fire reads as light, 3.3 – 4.4 s | Screen-space mask and glass noise; the cockpit light rises before visible flames | Face clear and glass pattern in the ship's space; the cockpit light follows the heat | No `SCREEN_UV` patterns; `Glow` never exceeds its opening value until `Heat` ≥ 0.3 |
| The core clips flat white, 4.5 – 6.5 s (10 – 13 % of the frame) | Stacked additive layers, a ramp to white, no tonemapping | Ramp to cyan, tinting hull glow, the clouds' sunlit tops capped (`cloud_color`), Linear output | At 6.0 s at most 3 % of the frame at RGB ≥ 250 |
| Haze colour differs from the sky | A fixed fog colour under a glowing-air sky | One environment, one haze colour | Fog = sky horizon = ground horizon |
| A star pulses in the day sky | The space sky adds pulsing stars unscaled | No space sky | The environment's sky is Eve's day sky |
| A toy planet with a table-edge horizon | A 9 km ball | The flat sea (the user's pick) | The sea reaches past full fog in every frame |
| A low-energy reveal | A dolly zoom locks the ship in the frame; its dark side faces the camera | The ship drifts through the frame and banks a little; the sun lights the side we see | The ship's screen position moves ≥ 15 % of the width and it banks ≥ 5°; the lit flank faces the camera at 13.0 s |

The last five rows change the picture where you did not ask; they are listed again in "Calls made without you".

### Cleanups from the preview (no visible change)

The preview runner in the scene (it quit the game and reseeded); the world environment written at load and never
restored; sets that kept processing and colliding while hidden; resources duplicated and edited in code where a
saved `.tres` does; setters re-placing everything up to five times a frame; the camera writing its global transform
in cutscene space; the black and the bars left on screen at the end; the prop Titan's collision shapes re-synced
every frame; loops autoplaying at -60 dB from load; cue levels copied into players; dead code and magic numbers
(named constants or documented exports instead); hard-coded paths in tools.

## Tests

Each runs after `dotnet build "Nouveau projet de jeu.sln"` and an import, from `nouveau-projet-de-jeu/`, in the
repo's pattern (`extends SceneTree`, `check()`, `const TESTS`, `logged_errors.gd`, a watchdog).

- **`tests/game_flow_test.gd`** (headless).
  - The autoloads exist in order; the buses exist; `MusicPlayer` is on Music.
  - `SetState` raises `StateChanged(previous, current)` once, and nothing when the state does not change.
  - `CameraManager` hands the camera over and back, and ignores a freed gameplay camera.
  - The pool: a free player first; with all eight busy it recycles round-robin; a null cue or stream does nothing;
    pitch stays within the variation; `MaxDb` equals the cue's level; players on SFX.
  - The controller, through `tests/CutsceneProbe.cs`: `Cutscene` → camera current → (advance to the end) →
    `Gameplay` → gameplay camera current → `Finished` once.
  - The trigger: plays for a layer-1 body, once; not during `Cutscene`.
  - Skip: the same ending; no audio key or method key fires after it.
  - Freed mid-run: the state returns to `Gameplay`.
  - Inert until played, inside a stub host with a WorldEnvironment, a sun and a gameplay camera: the host's
    environment, camera and lights unchanged; nothing of the stage visible or processing; no collider of the
    cutscene in physics apart from the trigger. The same after the ending.
- **`tests/eve_entry_timeline_test.gd`** (headless; samples the committed animation every 1/60 s with
  `value_track_interpolate`, and by seeking the real scene).
  1. Structure: one Camera3D, one AnimationPlayer with `opening` and `RESET` only, the trigger; every track path and
     property resolves; no path ends in a resource; all four track types present; method keys name exposed methods;
     audio keys name existing streams.
  2. Keys on the 1/30 s grid, at least a frame apart.
  3. Flight: `Pitch` within 2° of the path while the flash is under 0.95; under 1° per frame everywhere.
  4. Camera: sight lines from the eye to his posed face clear the hull (a trimesh of the hull and cockpit meshes)
     from 0.6 to 3.3 s; the eye moves steadily toward him over that span; acceleration under 60 m/s² outside the
     swing (3.3 – 3.9 s); roll under 0.5° per frame; no out-then-in distance reversal sharper than that.
  5. Clouds: flash ≥ 0.95 whenever the lens is inside a puff's fade band; the dive cloud is under the ship at the
     punch; the clearing is where the camera leaves the white.
  6. Overlay: fade 1 at the start and the end; flash ≥ 0.95 over the steps under the white.
  7. Fire: `Glow` stays at its opening value until `Heat` ≥ 0.3.
  8. Sound: no loop volume jumps more than 6 dB in a frame.
  9. RESET holds the idle state.
  10. Seek equals play: every keyed value and every component's applied output (camera transform, world placement,
      material uniforms, light energies) at sampled moments are equal by seek, by playing at 30 fps and at 60 fps.
- **`tests/eve_entry_parts_test.gd`** (headless).
  - Every uniform a component sets is declared in its shader; zero heat, trail and amount hide their parts.
  - No `GD.Seed`, `GD.Randf`/`GD.Randi` or `Time.Get*` in `scripts/cutscenes`; no `TIME`, `SCREEN_UV`,
    `VIEWPORT_SIZE` or depth texture in the cutscene's shaders.
  - 0 bytes allocated per frame over the whole run (`GarbageMeter`).
  - A second Titan and a second `eve_land` instance are unchanged after a run (no shared resource edited).
  - Shell meshes enclose the hull on every ring; seam vertices meet; normals are unit length.
  - The wrapped noise's counts are whole for the look's scale.
  - Overlay bars give 2.39:1 at 16:9, 16:10 and 21:9; layers at 0 are hidden.
  - Camera: looks at the target, roll sign right, follows a moved and turned parent, shake exactly 0 at 0, same
    phase gives the same shake.
  - World: placement maths; building the deck twice gives the same transforms.
  - Sky: `eve_entry_sky.tres`'s sky colours equal `eve_sky.tres`'s; fog = sky horizon = ground horizon.
- **`tests/seated_pose_test.gd`** (headless). Nine acting clips × Brace 0, 0.5, 1 × ten samples a second, with the
  pose read in `ModificationProcessed` and the meshes skinned on the CPU: no vertex deeper than a few millimetres in
  the Titan's shapes (read from `titan.tscn`, with an allowance at the cushion); hips on the seat mark within 1 mm;
  wrists and ankles on their marks within 1 cm; no bone turns more than 2° between Brace 0 and 0.02; the modifier is
  in place.
- **`tests/eve_entry_look_test.gd`** (windowed, `--resolution 480x270 --fixed-fps 60`, then again with
  `--rendering-driver opengl3_angle`). A frozen moment stays still; the same moment at 30 and 60 fps matches within
  2/255; the clipped share at 6.0 s and the fire's cyan pixels at 10.0 s against C's pure light with C's colours; the reveal's lit flank.
- **`tests/eve_entry_warmup_test.gd`** (windowed, on GL and on ANGLE, with a fresh `user://` folder, as the
  climate warm-up test). Load the preview scene, let the warm-up run, play: no frame of the run over 33 ms. The
  warm-up's list holds every shader the cutscene's materials use (the wiring test walks the scene for them).
- **`tests/run_eve_entry_editor_test.sh <godot>`** (on a throwaway copy, the city editor test's pattern). Open the
  scene in the editor, scrub `opening` to several moments, save twice: both saves equal the committed file byte for
  byte.
- **Hand checks in the last task.** Each slide class diffed against its slide (only the listed deviations);
  `crap.py --godot`, `dry.py` and `godot_mutants.py` over the new C#, with the HUD build's thresholds.

## Tools

- `tools/eve_entry_frames.gd -- <out folder> [times...]`: stills at named moments (sorted, each a number), for the proof
  and for review; windowed, `--resolution 1280x720 --fixed-fps 60`.
- `tools/eve_entry_cost.gd`: GPU and CPU time at the named moments, in `sea_cost.gd`'s pattern; windowed, with
  `--resolution 1920x1080 --fullscreen` for an exact 1080p.
- `tools/render_eve_entry.sh <godot> <ffmpeg> <out.mp4>` (ffprobe beside ffmpeg, or on PATH): Movie Maker at 60 fps and 1280×720 through
  `eve_entry_preview.tscn`, muxed to mp4 with sound.
- `tools/make_eve_entry_sounds.sh <ffmpeg> <output folder>` (bash): regenerates the eight sounds.
- `tools/eve_entry_proof_sheet.sh <ffmpeg> <port folder> <C folder> <out.png> [times...]`: rebuilds the proof sheet from the two
  folders of stills (ffmpeg `hstack`, `vstack` and `drawtext`).

## Proof against the preview

A sheet with the preview's frame and the port's side by side at 0.3, 1.5, 2.6, 3.5, 5.0, 6.8, 8.5, 9.8, 10.4,
11.4, 12.5 and 14.0 s, committed beside this document with the build, plus the port's mp4 for you to watch. At each
moment the beat, the framing and the palette match, except:

- 2.6: the strut is clear of his face.
- 3.5: the fire is visible flames around the canopy, not a glow at the frame's edges.
- 5.0, 6.8: the core is cyan with a small white tip, not a flat white egg.
- 8.5, 9.8: a flat sea under haze to the horizon instead of the small planet; Eve's day sky.
- 10.4: the fire reads over the cloud.
- 12.5, 14.0: the ship has moved in the frame, banks slightly, lit side toward us.

## Calls made without you

1. **Fixes beyond the two you were told about**, each changing the picture a little: the push-in hitch, the rubber
   band, the stipple, the swoop strobe, the first fire, the white core, and a livelier reveal (the ship drifts and
   banks; the sun lights the side we see).
2. **Namespaces** on the slide classes, forced by the HUD's own `GameState`.
3. **Three small additions to the slides' code**: `MaxDb` in the pool; the trigger hookup, `Finished` and the
   cut-off guard in the controller.
4. **Skip with Enter** (`skip_cinematic`), because the GDD requires it and the HUD already shows « Passer ».
5. **The slides' trigger** (play on entering) over the GDD's interact prompt; the prompt stays possible.
6. **The runtime seated pose** over a Blender sitting clip: it keeps every acting clip on his face and was already
   checked against the seat. A one-shot startle clip in Blender (Surprised loops every 3.2 s) can come later.
7. **The cutscene's own 2.39:1 bars**, not the HUD's 78 px bars, until the HUD is wired.
8. **Renders at 60 fps**, the game's rate (the previews were 30).
9. **Generated sounds kept** as WAV, with their generator in `tools/`.
10. **The reference committed as C's contact sheet (1.6 MB)**; the three mp4s (23 MB) stay uncommitted.
11. **Editor preview through `[Tool]` and RESET**, so scrubbing shows the cutscene and saves stay clean.
12. **Not placed in the space scene yet**: there is no flight to trigger it; the hosting rule says what the host
    does.
13. **Work in a worktree from `origin/main`**; your checkout and its uncommitted `project.godot` stay as they are.
14. **Shader warm-up at load** (the climate design's pattern), measured on a cold Godot shader cache. Drawing one
    frame at load is the only exception to "inert until played"; holding the opening black longer instead would move
    every beat off C's timing.

## Open assumptions (checked first in the build)

- Autoloads are present when a test runs with `-s`; if not, the tests add the three autoload scenes themselves.
- Seeking the timeline to its end while it plays emits `AnimationFinished`; a seek fires no method or audio key.
- `CurrentAnimationPosition` follows the editor's scrubbing.
- `reset_on_save` applies RESET through the C# setters before the file is written.
- The AnimationPlayer (priority 0) writes its keys before nodes at priority 100 process.
- Compatibility does tonemapping (Filmic, ACES or AgX; the port keeps Linear) and `blend_premul_alpha` on both drivers.
- A warm-up under the scene's lights and environment compiles the variants the run uses (the warm-up test
  proves it or shows what to add).

## Left to the builder

The key values after the fixes, and whether a camera stretch needs Bezier tracks; component internals and shader
code; building the cloud deck at ready or baking it to a resource with a test (the `fit_rock_rooms` pattern); the
tonemapper; whether the far sea needs a
cheaper opaque material to meet the cost goal; the threshold of each "share of the preview's" check, measured on the
preview's own frames first; the WAV import mode.

## Left for later

Placing the cutscene at Eve in the space scene and following the hosting rule there; naming a physics layer for the
player's ship; changing to the surface scene on `Finished`; remembering that the entry was seen; mapping `Cutscene`
to the HUD's `Cinematic` and choosing one set of bars; the player reading `IsGameplay`.

## As built

### Shader warm-up (Task 16)

The warm-up differs from "one frame, two layers" in three ways, each forced by a measurement on a cold ANGLE shader
cache (the brief's mechanism alone left a 139 ms frame at 11.3 s, 63 ms at 2.2 s, 42 ms on the run's first frame and
about eight frames of 22 to 40 ms):

- **A third quad per material, beyond every light.** Besides layer 1 and layer 20 at DrawPoint, one quad on layer 1
  is drawn beyond twice the longest light range, on the same line of sight and the same size on the screen. A
  material drawn outside every positional light's range is a variant of its own (clouds, land and sea enter that
  state at 2.2 s and 11.3 s).
- **Ten drawn frames, not one.** The sky's reflection map is filtered one level per frame (about eight) and a cold
  ANGLE spends 20 ms or more on each. A headless run still waits one ProcessFrame.
- **One black canvas pixel**, for the canvas shader of the overlay: a host that draws no canvas item before the run
  (the preview) would compile it in the run's first frame (40 ms).

Hosting consequence: the opening shot is visible for those ten frames (22.3 s on a cold ANGLE cache, the last measured, under half a
second on GL, with a 1 px black pixel in the corner), so the host covers the picture from the scene's entering the
tree until `WarmedUp`. The class comment of `CutsceneWarmup` states this rule. Materials used as a
`MaterialOverlay` are gathered and drawn too.


### Shader warm-up: the cover and the cold numbers

The preview scene puts a black `Cover` (canvas layer 100) over the picture from the scene's entering the tree until
`WarmedUp`, so a render or a run never shows the opening shot while the ten warm-up frames draw. Measured on a cold
ANGLE shader cache: the warm-up takes 22.3 s (22.1 and 22.2 s in earlier runs) and the run's slowest frame is 12.0 ms
(16.2 and 13.6 ms earlier; the spread is the GPU being shared, and all are under 16.7 ms); on GL the warm-up takes
0.4 s and the slowest frame is 5.2 ms (6.4 and 5.2 ms earlier; the last numbers are with the Linear look). This corrects the design's earlier text, which says the
warm-up shows the stage for one frame (How it runs step 0, Goal 10 and the open assumption about one warm-up frame):
it is ten drawn frames. The GL run is nearly warm whatever
Godot's cache holds, because NVIDIA's driver keeps its own cache under `%LOCALAPPDATA%/NVIDIA/GLCache`; only the
ANGLE run proves a cold start.

### Proof against the preview

The sheet `2026-12-06-eve-entry-proof.png` has the port (left) and concept C (right) at the twelve moments. The port's
stills are `tools/eve_entry_frames.gd` run from the start in time order; each matches the same moment of the rendered
mp4 to within the codec (mean difference 1.5 to 5.7 of 255). The tool poses the run with `Timeline.seek`, so it is
meant to be run in increasing time: a run that seeked backwards (8.2 s, then 0.3 s) showed a flat grey frame at 0.3 s.

Rows that match the spec's allowed differences:

- **2.6 s** the strut is clear of his face; the camera does not slide sideways as C's does, so less of the corridor
  behind him is in view.
- **5.0, 6.8 s** the core is cyan with a small white tip.
- **5.0 to 9.8 s** a flat sea under haze and Eve's day sky, where C has the small planet and a dusk sky (C's dusk is
  its small planet's limb, which the "one flat sea" choice removed). The spec lists this at 8.5 and 9.8 s; ruled: the
  same change extends to 5.0 to 9.8 s, because the design removed the space sky for the whole run, so 5.0 to 8.2 s
  show a pale sky where C shows slate and orange.
- **10.4 s** the fire reads over the cloud: a cyan core and rim against the pale cloud (`test_fire_reads_over_cloud`).
- **12.5, 14.0 s** the ship has moved in the frame, banks slightly, and its lit side faces us
  (`test_reveal_lit_side`: mean luma 0.567 against C's 0.536, 36.6 degrees between the sun and the camera seen from
  the ship).

Differences beyond the list, and what was done:

- **Pull-out, 5.0 to 8.5 s.** The apex is 90 m, not C's 117 m: the camera's dynamics limits make C's out-and-back
  unreachable. The ship reads about 60 to 80 percent of C's size at 6.8 to 8.2 s. The port and C at 6.0, 6.8, 7.5 and 8.2 s
  were shown to the user side by side with the build. Ruled: this stands, as does the 10.4 s framing below, the same
  consequence of the eye's acceleration cap (no rubber band).
- **The pull-out from his face at 3.5 s** starts 0.1 to 0.15 s later than C's (ruled: this stands, the 3.5 s hold keeps the push-in
  steady): the eye's and fov's keys hold from
  3.1 to 3.5 s so the push-in stays steady to 3.3 s (`test_push_in_is_steady`). Dropping the 3.5 s key, or moving it
  to 3.4 s, makes that test fail (the eye starts to creep at 3.25 s), so the key stays: at 3.5 s the port is still close
  on his face where C is already drawing back.
- **Palette: Linear.** The look first used AgX at a saturation of 1.4, which greyed every frame from 8.5 s on against C
  (the port's inputs are C's colours: `eve_sky.tres`'s horizon (0.66, 0.84, 0.95), pinned by the parts test, so the grey was
  the tonemapper's, not the sky's). The look is now Linear (`eve_entry_sky.tres`: no tonemap mode, no adjustment), which
  gives C's colours. Linear clipped 6.5 percent of the frame at 6.0 s (the spec allows 3), mostly the clouds' sunlit
  tops and not the core, so `cloud_puff.gdshader`'s `cloud_color` went from (0.97, 0.98, 1.0) to (0.84, 0.85, 0.87):
  2.03 percent clipped on GL and 1.94 percent on ANGLE (`test_core_not_clipped`). Mean colours on the 1280 by 720 stills,
  the port with Linear against C (and, in brackets, the port with AgX): sky band at 11.4 s (193, 245, 252) against
  (194, 245, 252) (AgX (178, 207, 218)); at 12.5 s (163, 208, 241) S0.33 V0.95 against (171, 212, 240) S0.29 V0.94
  (AgX (154, 188, 208) S0.26 V0.82); at 14.0 s (140, 191, 238) against (137, 187, 236) (AgX (136, 179, 210)); the sea
  under the ship at 11.4 s (77, 157, 219) against (77, 156, 216) (AgX (78, 162, 203)), at 12.5 s (80, 125, 157)
  against (71, 125, 165) (AgX (72, 120, 145)), at 14.0 s (94, 153, 195) against (95, 170, 225) (AgX (93, 146, 172));
  the 6.8 s sky above the ship is Eve's day (169, 214, 242) where C has dusk slate (83, 91, 107), the listed sky change
  (AgX (159, 190, 206)). At 5.0 s the hull glow is a more saturated cyan than C's white-blue hull.
  The fire's cost: with Linear, C's own light shows over the cloud as in C, so the baseline of
  `test_fire_reads_over_cloud` rose (87 pixels under AgX, 161 on GL and 170 on ANGLE with C's colours). The shell's
  `cover_gain` in `bow_shock.gdshader` went from 2.0 to 1.0, which gave the most fire (0.5, 1, 2, 4 gave 496, 590, 520,
  299 pixels in the earlier experiment): 590 pixels as keyed on GL against 161 (483 needed) and 579 on ANGLE against
  170 (510 needed), so the bar of 3 times holds on both drivers and no deviation is recorded. It is well above AgX's
  431.
  The baseline of that test is C's pure light as C had it: besides `Cover` 0 and `Rim` 0 it sets the look's `EdgeColor` to
  C's (0.18, 0.3, 1), its `CoreColor` to (0.9, 0.97, 1) and the head flare's material render priority to 3 (Task 13
  made them cyan, a capped core and 0, and cyan edges count as fire even at `Cover` 0), then puts every value back.
- **10.4 s framing.** The ship is smaller (about 130 px wide against C's 190) and seen from above, with the clouds
  hazed blue, where C skims low beside a white cloud top. The dive cloud moved to (-190, 235, 1340) and its base
  height of 254 leaves a 3 m window (Task 12). The beat is the same.
- **The hull glow and the canopy.** The hull glow's side-and-top wrap is a new formula and the canopy shader dropped
  C's `heat_sheen`; at 3.5, 5.0 and 6.8 s both read as a cyan-lit hull and glass, without C's white-hot edges.
- **The thumb.** The left thumb that sticks out at Brace 1 (Task 6) is not seen in any close-up frame: at 3.4 and
  3.6 s the arms end below the frame, and later the dashboard hides them.
- **Sparks** repeat their path every 1.2 s of lifetime. The frames at 4.8, 6.0 and 7.2 s show 180 sparks, each at its
  own phase, and no repetition is visible: kept.
- **Wake threads**: 108 threads at a noise scale of 1.2 against C's 90 read as finer, softer streaks at 9.8 and
  10.4 s, of the same look.
- **A yaw snap** on the near-vertical shots: the mp4's frame-to-frame change from 8.0 to 11.8 s never exceeds 1.7
  times its median, so no jump.
- **The flame texture** differs from C's in its details because the port's noise uses an unsigned-integer hash; the
  look is the same.

### Cost

Task 18 measured, at 1920 by 1080 on GL, a median GPU time between 1.6 and 3.4 ms at every moment. On ANGLE the whole
run has a slowest frame of 15.39 ms and a 99th percentile of 12.5 ms, with no frame over 16.7 ms: no deviation from
Goal 11. Run again with the Linear look: p100 14.45 ms, p99 11.26 ms, 1728 frames, none over 16.7 ms. Movie Maker ignores `--resolution`, so `tools/render_eve_entry.sh` writes a temporary `override.cfg` to render
at 1280 by 720; the mp4 starts with about 11 covered black frames (0.18 s), so an mp4 time is the run's time plus
0.18 s.

### Tests

Counted from real runs at the end of the final review fixes: the timeline test 34, the parts test 68, the game flow
test 34, the seated pose test 11, the editor test 16, the warm-up test 2 (its runner, on GL and on ANGLE) and the look
test 5 (run on GL and on ANGLE). All pass. The rest of the repo's tests pass too (headless, windowed, the three editor
runners, and 179 unit tests with `dotnet test`), and the GC stress script gives 0 crashing runs of 40 (20 of each
test).

### Complexity, duplication and mutants (Task 20)

- **Tools.** `unit-tests/tools/crap.py` and `godot_mutants.py` take a repeatable `--test <res path>` (default
  `res://tests/hud_test.gd`); `crap.py` also a repeatable `--namespace <prefix>` (default `CapitalSpatial.Hud.`, with
  `CapitalSpatial.Hud.Model.` still left out). With several tests, coverlet runs once per test and a method's coverage
  is the best any test gave it; a test other than the default runs with `--fixed-fps 60`. The HUD runs are unchanged.
  `godot_mutants.py` runs a mutant's tests again (twice at most) when a test process crashed instead of failing, which
  the garbage-collector race below makes necessary.
- **Complexity.** The four cutscene tests with `Audio.`, `Game.` and `Cutscenes.` leave no method above the CRAP
  threshold of 10 (worst 10.0, which is not above it). To get there the long methods were split, and the code that
  eleven components repeated moved into three small helpers: `Keyed.Store` (a setter that stores a new value),
  `CutsceneRun` (`On`, `Unsubscribe`, `ShowAtOnce`, `Rest`: what the camera and the overlay share about a run) and
  `Warnings.Of` (the editor's configuration warnings). `CutsceneWarmup` keeps its asynchronous steps nested in one
  method, `HullGlow` and `BowShock` cache their materials; behaviour is unchanged (the tests above are the proof).
- **Duplication.** `dry.py` over `scripts/cutscenes`, `audio` and `game`: 0 pairs at 0.8 or above (it was 682 before the
  helpers).
- **Mutants.** `godot_mutants.py` ran over the controller, the overlay, the camera, the world, the plasma hub and the
  three helpers, with the four tests: 62 killed, 16 survived and 2 did not build. New assertions went after the
  survivors: the game applies a stored value on its next pass and not at once, what was set before a node is ready shows
  the moment it is, a collider nobody owns leaves physics too, a skip is consumed, the world's `Ground` warns. The files
  that had survivors ran again: 68 killed, 8 survived, 2 did not build. Of those 8, `FlightWorld.cs:140` then fell to
  the world test and `CutsceneRun.cs:30` to the editor test (each run by hand: the mutant tool does not run the editor).
  Still alive, and why:
  - `CinemaOverlay.cs:144` (`Visible = false` as `true`) and `:146` (`AddChild(rect, false, ...)` as `true`): equivalent.
    `_Ready` applies at once and `Apply` sets every rect's `Visible`; the third argument of `AddChild` only decides how
    the engine names a node that has no name, and each rect is named.
  - `CutsceneRun.cs:19` (`||` as `&&`, and `return false` as `true`): reached only in the editor or after the game has
    quit (the autoloads are gone); neither can be set up in a test without freeing an autoload. The editor test was
    run by hand under each (`||` as `&&`, `return false` as `true`) and passes with both, so they survive: the `&&` mutant
    differs from the code only when exactly one operand holds (the game up in the editor, or the game gone outside
    it), and the `true` mutant only makes an editor node ask for `_Ready` again, which builds nothing twice.
  - `EntryPlasma.cs:106` and `:107` (the editor's at-once pass over the contact light and the parts): equivalent for
    every observation but one made inside the same editor frame as a keyed change. The editor test now checks that the
    camera, the world and the ground are placed in the seek itself (it kills `CutsceneRun.cs:30` by hand), and that the
    shell shows in the seek; the parts' pass survived it, because each part also shows itself on its own keyed
    values.
- **Slides.** Each slide class was diffed against its slide, token by token. Only the deviations the table lists remain,
  plus two the table did not: `CameraManager` has `using Godot;`, and `CutsceneController` has the `using`s for
  `System.Threading.Tasks`, `CapitalSpatial.Audio`, `CapitalSpatial.Game` and `Godot` (they are in the table now).
- **A latent race at load, found on the way.** Godot's .NET glue swaps a RefCounted wrapper's GC handle between strong
  and weak as its native reference count moves, and the finalizer thread disposes wrappers that are garbage. A wrapper
  that C# drops while the native object lives (a `new QuadMesh()` handed to a `MeshInstance3D`, a glb `Mesh` fetched to
  be copied) is disposed on the finalizer thread, and if the main thread fetches or instances the same native object
  at that moment the handle is "not initialized" (`gchandle.is_released`, exit 132). It is not caused by per-frame
  reads of script Resources: the run allocates nothing, so no collection happens during it; the window is the load
  (instancing, each part's `Build`, the deck, the warm-up) and, in the tests, the next instancing of a scene a test
  freed. Two fixes. Every wrapper the plasma, the deck and the warm-up create or fetch and drop is kept in a field for
  the node's lifetime; and `CutsceneWarmup` drains the finalizers once on the main thread after its drawn frames
  (`GC.Collect(); GC.WaitForPendingFinalizers(); GC.Collect()`), before `WarmedUp`. The test harness drains them after
  every test and before quitting. `tests/run_eve_entry_gc_stress.sh` runs the timeline and parts tests 20 times each
  with `DOTNET_GCgen0size` at 40000 (or `$GEN0`). Before the fix: 0 crashes in 40 runs at 40000 and 17 in 40 at 20000
  (all in the timeline test, 17 of its 20). After: 0 in 40 at 40000 and 0 in 40 at 20000. The old code with only the
  harness's drain still crashed 1 run in 10 at 20000, so the kept wrappers matter too. The harness's drain also took
  the post-quit "ObjectDB instances were leaked" lines from 2 of 5 game-flow runs to 0 of 5.
- **Noise.** After quitting, a headless run may print `ObjectDB instances were leaked` and `resources still in use`
  (the game flow test, the editor runners, the ANGLE look run, which is known); the new `SeatedPose` test makes the
  component log its missing-mark errors on purpose, and the harness counts them.

### Answers to the open assumptions

- Under `-s` the autoloads are children of the root but not ready until the first `process_frame`: the tests await
  it, and do not add the autoloads themselves.
- Seeking to the timeline's end while it plays stops it without `AnimationFinished`. The skip therefore seeks to 1 ms
  before the end with an update-only seek (`Seek(length - 0.001, true, true)`): that seek applies the end state
  without firing the method and audio keys again, which a plain `Seek(x, true)` does, and the timeline then
  finishes by itself.
- The editor's scrubbing and `reset_on_save` go through the C# setters (the editor test proves it).
- The AnimationPlayer at priority 0 writes its keys before the nodes at priority 100 process: components read the
  values of the same frame.
- Compatibility tonemaps (Filmic, ACES and AgX) and blends with `blend_premul_alpha` on both drivers. The build first
  picked AgX at a saturation of 1.4 for the core (share of the frame clipped: Filmic 7.8 percent, ACES 9.9, Linear 6.5,
  AgX 0.9, 0.4 with the cyan cap); it greyed every frame against C, so the look is now Linear with the clouds' sunlit
  tops capped (see "Palette" under "Proof against the preview": 2.0 percent clipped).
- One warm-up frame was not enough: see "Shader warm-up (Task 16)" (ten frames, three quads per material). The GL run
  of the warm-up test is nearly warm because of the driver's cache.

### Other records

- **The ocean** is an exception to "no `SCREEN_UV` or depth texture in a shader under `assets/cutscenes/`": the game's
  `sea.gdshader` still reads `SCREEN_UV` and a depth texture, for the water's depth and not for a pattern stuck to
  the screen, and its `TIME` is stopped by `waves_per_hour` at 0. This deviates from the design's no-screen-pattern
  test, which covers the cutscene's own shaders. `cloud_puff.gdshader`'s 1e-20 floor on the facet normal is a
  justified exception to the divisor rule (the cross product is in square metres, about 1e-6 near the camera).
- **"One AnimationPlayer"** is read as one owned by the cutscene scene (`Timeline`); the pilot's and the Titan's own
  players live inside their instanced sub-scenes (Task 10).
- `Stage/World:Distance` is a Bezier track (8 keys, 0.43 m from C's path; no cubic grid track came within 1 m).
  `GameManager` stays as on slide 24 (`_Ready`); the camera and the overlay subscribe in `_Ready` and call
  `RequestReady()` on exit.
- `PREVIEW_SWOOP_PUFF_PX` is 69.55, measured at the keyed fov (Task 12). The still tolerance is 2/255 (renderer
  noise). The fire test compares the fire alone to C's pure light with C's colours.
- The editor writes the values components set on themselves (process priority 100, layers, the light colours derived
  from the look, Flare Near and Far): they are in the canonical scene files.
- `test_reveal_lit_side` was already satisfied before the reveal was rekeyed (the sun lit the flank), so the Sun was
  not turned.
- **Footrest: not needed.** `test_feet_hidden` passed: the hull hides both marks, so no model change was asked of the
  user.

### Final review fixes

The whole-branch review led to one fix wave. What a reader needs from it: the trigger now waits for the warm-up
(`CutsceneController` holds the run until `WarmedUp` when a `Warmup` child is still working, and the preview does
not wait for a warm-up that is done or absent); `CutsceneWarmup` drains the finalizers once after its drawn frames,
and the plasma, the deck and the warm-up keep every wrapper they drop in a field (see "A latent race at load");
`tests/run_eve_entry_gc_stress.sh` is the stress script for that race. The seated pose binds again once its marks or
bones appear, the shared seeded noise is `SeededNoise`, the plasma parts read their hub and clocks once a frame, and
the bow shock rebuilds a shell when its mesh or material changes. New tests came with each: the game flow test is now
34, the parts test 68, the timeline test 34, the seated pose test 11 and the editor test 16, the counts of the
verifier's run at the end of the wave. That run also kept the measures of the build: CRAP worst 10.0 over the
audio, game and cutscene namespaces, and no duplicated pair at 0.8 in `scripts/cutscenes`, `audio` and `game`. The tools were hardened: `render_eve_entry.sh` finds ffprobe beside ffmpeg or
on PATH and cleans up on a signal, `eve_entry_proof_sheet.sh` takes folders with spaces, `eve_entry_frames.gd` sorts
its times and rejects a non-number, the frames and cost tools share `eve_entry_tool_run.gd`, `crap.py` refuses
`--test` without `--godot` and retries a crashed run once, and `godot_mutants.py` runs the tests on the unmutated
code first and reports a mutant whose tests crash or time out as inconclusive.
