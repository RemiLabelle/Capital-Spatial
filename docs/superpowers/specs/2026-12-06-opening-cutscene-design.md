# Opening cutscene: design

Date: 2026-12-06. Status: waiting for the user's approval. Size: a project.
New: one cutscene scene with one `opening` timeline, an intro level that hosts it, a taxi, a bill, a roof pad,
about a dozen acting clips made in Blender, a few small C# components, generated sounds, a minimal Titan flight
with its spring-arm camera, tests and tools. Changed: the Titan's import script and scene, the character `.blend`
files and their exports. The project's main scene is not changed.

## Why

The game opens on how the hero got the job: a taxi he cannot pay for, the manager who pays it, a walk under the
Neon tower, a yes he is not sure of, and the launch. It ends with the player holding the Titan's controls in the
asteroid belt. It is also the course's cutscene exercise, so it follows the procedure of
`C:\Users\Remi\Downloads\note_jeu\slides.pdf` (« Audio, animation et cinématiques », slides 10 to 29) as tightly
as possible, in C#, with the acting in Blender `.glb` clips. Where the slides and the GDD disagree, the slides win.

## What the player sees

Concept C « Sous la tour » (the user's pick): low wide angles under the giant NEON letters, small figures against
the glowing podium, a tilt up the tower. About 1 min 55. Times are concept C's, moved by the fixes; the builder
sets the final keys.

| Beat | About (s) | What happens |
| --- | --- | --- |
| Arrival | 0 – 4.6 | High and wide: the taxi, a yellow dot, glides to the kerb under the tower. |
| The fare | 4.6 – 14 | Low and wide. The driver stands by his taxi, the hero on the kerb. « Tour Néon. Vingt dollars. » He searches his pockets; nothing. « Évidemment. » |
| The manager | 14 – 17 | A silhouette against the tower's light walks straight to them while the hero tries « Je travaille ici, à la tour. Je peux… ». |
| The bill | 17 – 22 | « Laissez. C'est pour moi. » He takes a 20 $ bill from his jacket and hands it over; the driver takes it. « Merci, monsieur. » |
| The taxi leaves | 22 – 28 | The driver is back at the wheel; the taxi pulls out and away. The hero stares at the manager, who is still watching the taxi go. |
| « Marchons un peu. » | 28 – 31 | About a second after the taxi is gone, the manager turns to him and says it. |
| The walk | 31 – 63 | Side by side on the forecourt, far profile against the podium, closer two-shots and singles, the tilt up the tower on « La plus grande que Néon ait jamais lancée ». |
| The yes | 63 – 71 | They stop. « Alors, tu es partant ? » He hesitates (a look up the tower, a small one down, back to the manager). « … D'accord, je vais le faire. » |
| The roof | 71 – 86 | Dip to black. The Oublix roof, the tower behind. The Titan is parked: gear down, turbines vertical. He walks to it in his astronaut suit, up the hatch; the hatch closes. |
| Take-off | 86 – 98 | A camera that stays put and only turns. The turbines spool, the ship lifts straight up, the gear folds, the turbines swing to horizontal, it climbs away and disappears in the sky. |
| First person | 98 – 101 | A quick cut to his eyes: the dashboard, his hands on the controls, the sky darkening ahead. About 3 s. |
| Warp | 101 – 110 | The time warp (9.2 s, the game's `WarpView`). The level changes under it. |
| The belt | 110 – 113 | Rocks all around. « Wow… » The cutscene ends; the player has the controls. |
| After | then | The ship's own camera eases out from his eyes to third person (gameplay, not cutscene). |

### Dialogue (French; the manager says « tu »)

Lines marked * are the ones the user required; the rest was shown in the concepts and not objected to.

1. CHAUFFEUR : « Tour Néon. Vingt dollars. »
2. HÉROS : « Vingt… Oui. Une seconde. »
3. HÉROS : « Mon portefeuille… Il était là. »
4. CHAUFFEUR : « Évidemment. »
5. HÉROS : « Je travaille ici, à la tour. Je peux… »
6. DIRECTEUR : « Laissez. C'est pour moi. »
7. CHAUFFEUR : « Merci, monsieur. »
8. DIRECTEUR : « Marchons un peu. » *
9. DIRECTEUR : « Combien de missions as-tu menées pour Néon ? »
10. HÉROS : « J'ai arrêté de compter. »
11. DIRECTEUR : « Pas moi. Dix-sept. Et dix-sept fois, tu es revenu. »
12. DIRECTEUR : « Il en reste une. La plus grande que Néon ait jamais lancée. »
13. HÉROS : « De quoi s'agit-il ? »
14. DIRECTEUR : « C'est loin. Très loin. Le reste, tu l'apprendras là-bas. »
15. DIRECTEUR : « Après tout ce que tu as fait pour nous, je ne vois personne d'autre. »
16. DIRECTEUR : « Alors, tu es partant ? » *
17. HÉROS : « … D'accord, je vais le faire. » *
18. HÉROS : « Wow… » *

There are no voices: each line is a subtitle with the speaker's name, on screen while his talking clip plays.
A line stays at least 1.2 s plus 0.06 s a character; the listener's reaction starts before the line ends; no two
lines overlap; 0.3 to 1.2 s of air between lines, more before 4, 8, 16 and 17.

## Approaches

**The staging.** Three in-engine animatics were rendered (`2026-12-06-opening-concept-A.mp4`, `-B`, `-C`, beside
this document, uncommitted): A in the taxi with close-ups, B on the kerb in long takes, C under the tower in low
wide angles. **Picked: C, with five fixes** (see "The user's five fixes").

**The structure.** Three ways were offered:

- **One cutscene scene, one timeline. Picked.** The slides' model exactly: one scene, one controller, one camera,
  one `opening` animation. The city and the belt are levels beside it in a small intro scene; the timeline asks for
  the level change under the opaque warp and the host does it.
- Two cutscenes (city, then belt) chained by the level change: two controllers and a hand-over between them that no
  slide describes.
- The cutscene inside `neon_city.tscn`, changing scene at the warp: the timeline would be cut in two by
  `ChangeScene`, and the ending could not hand the camera back as slide 26 does.

**The acting.** Offered: Blender clips, or C# poses at run time. **Picked: Blender one-shot clips for every
gesture**, face included, checked for clipping when the characters are built; C# only places and aims (paths,
glances, the seat). The animatic's run-time arm reaches are what made the bill float.

## The user's five fixes

| Said | Cause in the animatic | Fix | Proof |
| --- | --- | --- | --- |
| The bill floats in the air | The bill followed one hand, then jumped to the other; the reaches were rough IK and the hands never met | A paired hand-over made in Blender: `PayBill` (manager) and `TakeBill` (driver), authored together at the staged distance so the hands meet. The bill is a prop held by a hand bone from the pocket to the pocket: the manager's bill hides and the driver's shows on the frame the fingers close | At the swap frame the two bills are within 1 cm and 5°; the bill is never drawn without a hand around it |
| His head nods too much when he hesitates; the chin goes through the collarbone | A run-time glance turned the whole head far up and down | A `Hesitate` clip: the eyes, lids and brows do the work; the head moves at most 6° up and 8° down from neutral. The run-time glance is limited (see "Glances") | The clipping check on every new clip; in Godot, with the glance at its limits, no face vertex inside the torso |
| The first-person clip looks like a bug | Half a second | About 3 s, and something happens in it: his hands push the throttle, the sky darkens, a hum rises, then the warp forms | The shot lasts at least 2.5 s before the warp starts |
| The taxi goes through lamp posts when leaving | It rose and flew west in a straight line through the lamps' arms | It pulls out along the road at driving height, on a keyed path that keeps 0.4 m from every lamp, traffic light, bollard, gantry, poster and vehicle | The taxi's box swept along its path against those meshes |
| The landing gear pops out just to fold back; the turbines never turn | The Titan's rest pose is gear up, turbines horizontal; the animatic played `gear_down` backwards from there | The parked pose (gear down, turbines vertical, hatch shut) is held from the first roof frame. Take-off order: spool, lift, gear folds once clear, turbines swing to horizontal as it accelerates away | On the first roof frame the gear is at its down position and the turbines at 90°; neither moves before lift-off; at the last frame both are at flight rest |

## Glossary

- **Cutscene scene**: `opening.tscn`. **Host**: `intro.tscn`, the level scene it is instanced in.
- **Timeline**: the cutscene's AnimationPlayer; **opening** is its one game animation; **RESET** holds the idle
  values.
- **Stage**: everything the cutscene draws: actors, taxi, bill, pad, its own Titan. Hidden and inert when idle.
- **Prop Titan**: the cutscene's own Titan (the model, no physics). **Player Titan**: the host's, which flies.
- **Arrival**: a Marker3D in the cutscene scene: where the prop Titan rests at the end, and so where the player
  Titan must be.
- **Level cue**: the cutscene's request to its host to show another level.
- **The ending**: what a full run and a skip both end with (goal 8).
- **Seek equals play**: every keyed value at a moment is the same whether the timeline played to it or jumped to it.

## Goals

1. **The slides' procedure.** `CutsceneController` on the root, one dedicated Camera3D, one AnimationPlayer whose
   game animation is `opening`, an Area3D trigger (slide 29). `PlayOpening` as on slide 28: `Cutscene` state, play,
   `CameraManager.Activate`, await the end, `Gameplay` state. The start effect goes through `AudioManager` with an
   `AudioCue`. All four track types are used: property, method call, audio playback, animation playback (slide 19).
2. **Timing lives in the timeline.** No time, duration or beat of the cutscene is in C#. Subtitles, cuts, paths,
   clips, glances, sounds, the fade and the level cue are keys.
3. **The controller only orchestrates** (slide 27). It knows neither the player, nor the levels, nor a volume.
4. **The story as asked**, in the order of "What the player sees", with the required lines word for word.
5. **Acting that reads without exaggeration.** Every line has a talking clip and a face; every listener reacts;
   no brow, lid or mouth shape goes past what the existing ten clips use.
6. **Nothing clips.** No body part goes through another, through another actor, the taxi, the bill, the Titan or
   the set, in any frame the camera sees.
7. **The five fixes**, each with its proof.
8. **A clean hand-over.** After the ending: `Gameplay` state; the Titan's gameplay camera current, at his eyes,
   easing out to third person; the belt level shown and the city gone; the player Titan exactly where the prop
   was; the stage hidden and inert; the screen neither black nor barred nor subtitled; no sound of the cutscene
   left; `Finished` emitted once. `skip_cinematic` (Enter) reaches the same ending.
9. **The player really has control.** From the ending, the movement keys fly the Titan; before it they do nothing.
10. **Third person for the rest of the game.** The ship's camera is a SpringArm3D rig; its pull-out from the eyes
    never passes through an opaque part of the ship or the pilot.
11. **No hitch.** No frame of the run takes over 33 ms at 1152×648 on the dev machine once the scene is loaded,
    the level change under the warp included.
12. **Editable in Godot.** Scrubbing `opening` in the editor shows the city part of the cutscene (actors, taxi,
    camera, subtitles). Saving after scrubbing changes nothing in the file.

## Non-goals

Voices and lip-sync to words; music; a canopy or doors that open on the taxi (nobody is seen getting in or out:
the cuts hide it); combat, mining, HUD or objectives in the belt; saving that the opening was seen; a menu; mapping
`Cutscene` to the HUD's states; the Eve-entry cutscene; a full flight model.

## Anti-goals

- A controller that grows: no level loading, no player reference, no subtitle text, no timers in it.
- Run-time arm IK for gestures (the floating bill).
- Faces pushed for effect: no cartoon surprise, no head-wagging.
- A camera that follows the ship at take-off. It stays where it is and only turns.
- A cut that changes his clothes in view. The suit change happens under the dip to black.
- Anything of the cutscene running, drawing or sounding outside a run.

## Constraints

- Godot 4.7.2 .NET (C#, net8.0), GL Compatibility, Jolt, window 1152×648. Compatibility has no Decal node: the
  taxi's markings are modelled.
- The slide classes exist on the Eve-entry branch (`worktree-eve-entry`) and are used as they are:
  `AudioCue`, `AudioManager`, `AudioPlayerPool`, `GameState`, `GameManager`, `CameraManager`,
  `CutsceneController` (with its trigger, `Finished`, skip and cut-off guard), plus `CinemaOverlay`,
  `CutsceneCamera`, `CutsceneTiming`, `SeatedPose` and `titan_pilot.tscn`. This work is on `opening-cutscene`,
  branched from it; it merges that branch's tip before using `SeatedPose`, and changes none of its files except
  where this document says so. That branch is still being built in another session (its tip today, 6cee57d, has
  `SeatedPose` and `titan_pilot.tscn` but no shader warm-up yet): the plan does the seat-dependent work last
  (driver at the wheel, pilot, first person, hand-over), merges the tip just before it, and writes its own
  warm-up if that branch still has none.
- The repo's C# style (as the Eve-entry design lists it): no `private` outside the slide classes, `_camelCase`
  fields, documented exports, `[Tool] [GlobalClass]` for designer-facing nodes, store-then-apply at
  `CutsceneTiming.AfterTimeline`, file-scoped namespaces.
- Characters share one rig (35 bones, `Face` with 24 shapes) and are built by
  `blender/scripts/main_character/`; a clip keyed in an outfit's `.blend` is carried to both outfits, and
  `checks.py` already tests clips for parts crossing (`parts_clear`, `face_clear`).
- The Titan's source is `blender/titan.blend`; its `.glb` has `hatch_open`, `gear_down`, `engines_down`, and its
  rest pose is gear up, turbines horizontal, hatch shut.
- `manager.blend` and `taxi_driver.blend` are in the repo, but only the hero's two outfits have a build script;
  the manager's and the driver's `.glb` were exported by hand.
- Tests are GDScript `SceneTree` scripts in `tests/`; engine errors fail a test. Commits name their files.

## Design

### Files

Under `nouveau-projet-de-jeu/` unless they start with `docs/`.

| Path | What |
| --- | --- |
| `intro.tscn` | The host: the levels, the cutscene, the player Titan. |
| `scripts/game/LevelSwitcher.cs` | Shows one level at a time from a named list; the swap costs no slow frame. |
| `scripts/game/IntroLevel.cs` | The host's few lines: start the opening, answer the level cue, place the player Titan at Arrival, make sure of the belt on `Gameplay`. |
| `assets/cutscenes/opening/opening.tscn` | The cutscene scene. |
| `assets/cutscenes/opening/opening_preview.tscn` | The host reduced to what a render or a test needs. |
| `scripts/cutscenes/LevelCue.cs` | A node with one method the timeline keys, `Request(StringName level)`, and one signal, `Requested`. |
| `scripts/cutscenes/Subtitles.cs` | A CanvasLayer showing the keyed `Speaker` and `Line`; empty means hidden. |
| `scripts/cutscenes/Glance.cs` | A `SkeletonModifier3D`: turns neck and head toward a keyed point by a keyed amount, within limits. |
| `scripts/cutscenes/HeldProp.cs` | Keeps a prop in a hand: follows a bone with a fixed grip offset (a BoneAttachment3D if that suffices). |
| `assets/vehicles/taxi/taxi.tscn`, `taxi_markings.glb` | The high-tech car with modelled markings and a seated-driver mark. |
| `assets/props/bill/bill_20.glb`, `bill_20.tscn` | The 20 $ bill. |
| `assets/props/launch_pad/launch_pad.glb`, `.tscn` | The roof pad. |
| `assets/characters/*/…glb` | Rebuilt with the new clips. |
| `blender/titan.blend`, `assets/space/titan/titan.glb`, `titan.tscn` | The parked and take-off clips and a throttle lever; the flight, the pilot and the camera rig on the player Titan. |
| `scripts/ship/TitanFlight.cs`, `ShipCamera.cs` | The minimal flight; the spring-arm camera and its pull-out. |
| `assets/cutscenes/opening/sfx/*.wav`, `cues/*.tres` | Generated sounds; the start effect's cue. |
| `blender/scripts/…` | The scripts that make the markings, the bill, the pad and the clips. |
| `tests/opening_*`, `tools/render_opening.sh`, `tools/make_opening_sounds.sh` | See "Tests" and "Tools". |

### The cutscene scene

```
Opening (Node3D, CutsceneController)  _timeline, _camera, _startEffect, _trigger
├─ Stage (Node3D)  idle: hidden, process disabled
│  ├─ City (Node3D)  keyed visible until the level cue
│  │  ├─ Taxi (taxi.tscn)  └─ Driver's seat mark
│  │  ├─ Hero (main_character_business.tscn)  + Glance
│  │  ├─ Manager (manager.tscn)  + Glance, Bill (in his right hand)
│  │  ├─ Driver (taxi_driver.tscn)  + Glance, SeatedPose, Bill (in his hand)
│  │  ├─ RoofPad (launch_pad.tscn)
│  │  └─ Pilot (main_character_astronaut.tscn)  the hero on the roof
│  └─ Ship (Node3D)  position and rotation keyed
│     └─ Titan (titan.glb, no physics)  └─ Pilot (titan_pilot.tscn)
├─ Arrival (Marker3D)
├─ Camera (CutsceneCamera)
├─ Overlay (CinemaOverlay)   Fade, Letterbox
├─ Subtitles (Subtitles)
├─ Warp (CanvasLayer)  └─ WarpView (warp_view.tscn)
├─ LevelCue (LevelCue)
├─ Sound (Node)  loops and one-shots, bus SFX
├─ Trigger (Area3D)
└─ Timeline (AnimationPlayer)  opening, RESET
```

The cutscene is laid out in the city's coordinates and is instanced at the host's origin. `City` and its keys
are placed for `neon_city.tscn` as it is today (taxi stop at about (104, road, −339.6) nose west; walk west along
z ≈ −344.2 and −345.15 from x ≈ 102; pad at about (196, 102.6, −366) on the Oublix roof, static camera at pad +
(15, 1.7, 12.5)). A test fails if the city moves under them (see "Tests").

### The host and the level change

`intro.tscn`: `Levels` (`LevelSwitcher`: `city` = `neon_city.tscn`, `belt` = `outer_space.tscn`), `Opening`,
`Player` (the player Titan, hidden and out of physics until the belt), and `IntroLevel` on the root.

- **Start.** An opening has nobody to walk into a trigger. The Area3D is in the scene and wired as slide 29 says,
  and a test plays the cutscene through it; in the game, `IntroLevel` calls the public `PlayOpening()` once the
  first frame is drawn.
- **The level cue.** A method key on the timeline, 3 s into the warp (fully opaque), calls
  `LevelCue.Request("belt")`. `IntroLevel` hears `Requested` and tells `LevelSwitcher`. The cutscene knows no
  level; the host knows no time.
- **Skip and safety.** A skip seeks without firing method keys, so the cue may never fire. On `Gameplay` the host
  makes sure the belt is the level shown, places the player Titan at `Arrival`, shows it and puts it in physics.
- **No slow frame.** Both levels are loaded before the opening starts. The builder measures the cheapest swap that
  keeps one WorldEnvironment and one sun active at a time (the belt kept ready out of the tree and added on the
  cue, or in the tree but hidden with its environment and lights off), frees the city over later frames, and warms
  the belt's and the Titan's shaders during the city part (the Eve-entry design's warm-up pattern).
- **While the cutscene runs** the host keeps city people and vehicles out of the picture's way: nobody on the
  forecourt strip the actors use, no vehicle on the taxi's path. The builder checks whether the city's traffic is
  the same on every run from load; if so the staging avoids it, and if not the host hides the routes that cross
  (`SidewalkElder`, `LobbyErrand`, the kerb-lane cars) for the run.
- **Where the belt is.** `Arrival` sits among the rocks of `outer_space.tscn` with a clear lane ahead: no rock
  within 12 m, rocks in view within 60 m, Eve or Adam in frame if it costs nothing. Before the warp ends the prop
  Titan is at `Arrival`, at rest, so the hand-over has no speed to match.

### Acting

**Clips (Blender).** New one-shot clips on the shared rig, each with its face keyed on the existing handles, built
into the characters' `.glb` by the existing scripts. Looping ones are named `<Clip>-loop`.

| Clip | Who | What |
| --- | --- | --- |
| `LeanWait-loop` | driver | Standing by his taxi, weight on one leg, an open hand toward the fare now and then. |
| `PocketSearch` | hero | Left hand to the inside jacket pocket, right hand to the trouser pocket, a pat on the chest; eyes down; the mouth tightens. Hands stop at the cloth. |
| `Caught` | hero | A small open-hand "wait" toward the driver, then the hands drop. For line 5. |
| `Unimpressed` | driver | A slow blink, chin a few degrees down, arms cross. For « Évidemment. » |
| `PayBill` | manager | Right hand into the jacket, out with the bill, offers it at chest height, lets go, hand back down. |
| `TakeBill` | driver | Uncrosses, takes the bill at the meeting point, a short nod, the bill to his pocket. |
| `WatchGo` | manager | Standing, a quarter turn to follow the taxi, hands behind his back; then the turn back to the hero. |
| `WalkTalk-loop`, `WalkListen-loop` | hero, manager | The walk with a talking face and one measured hand gesture; the walk with a listening face. Same stride as `Walk`. |
| `StopTurn` | hero, manager | The last two steps into a stop, turning to face each other. |
| `Ask` | manager | « Alors, tu es partant ? »: a small open hand, brows a little up, waits. |
| `Hesitate` | hero | Eyes up the tower, a breath, eyes down (head ≤ 8° down), back to the manager; lips press. No more than 6° of head up. |
| `Accept` | hero | « … D'accord, je vais le faire. »: a small nod (≤ 6°), shoulders settle, a tight half-smile. |
| `Board` | pilot | Up the hatch ramp: the walk, shortened and leaning a little into the slope. |
| (no clip) | pilot (seated) | His hands go to the controls through `SeatedPose`'s keyed `Brace`: see "The seats". |

The existing clips fill the rest (Idle, Talk, TalkSad for line 3, TalkAngry held low for line 4, TalkHappy for 7
and 11, Surprised kept short for « Wow… » if his face is seen, which in first person it is not).

**Restraint.** In the new clips no face handle goes past the largest value the same handle reaches in the ten
existing clips, and head pitch stays within ±8° except in `PocketSearch` (looking at his own pocket, ≤ 20°). A
Blender check enforces both.

**Clipping, at build time.** Every new clip passes `parts_clear` (hands, forearms, upper arms against torso, head,
thighs and each other) and `face_clear`, for each outfit that plays it. The pairs are checked together at the
staged distance: `PayBill` with `TakeBill` (hands and bill), the walkers side by side (the inner arms), the driver
against the taxi's body in `LeanWait-loop`.

**Placing (Godot).** Positions and facings are keyed on the timeline; clips are placed with animation-playback
tracks on each actor's own AnimationPlayer. Walk speed matches the clip's stride (a test bounds the foot slide).

**Glances.** `Glance` turns neck and head toward a keyed point by a keyed amount (0 to 1), shared 40/60 between
the two bones, limited to ±50° of yaw, 12° up and 8° down in total, and eased by the keys alone. It is what makes
the hero stare at the manager while the manager's follows the taxi, and the manager's turn to him a second after
it is gone. It reads the clock from the timeline and keeps no state.

**The seats.** The driver at the wheel when the taxi leaves and the pilot in the Titan sit with `SeatedPose`
(the Eve-entry branch's), on marks in `taxi.tscn` and with `titan_pilot.tscn`. In first person nothing of his
head or helmet is drawn; his arms, hands and legs are.

His hands on the controls use what `SeatedPose` already has, unchanged: its brace marks are put on the throttle
lever (right) and the yoke or armrest (left), and `Brace` is keyed from 0 to 1 in the first-person shot, so the
right hand goes from his thigh to the lever and closes on it. This is a hand landing on a fixed mark of his own
seat, which is what that pose is for; it is not a free gesture, so the ban on run-time arm IK for gestures stands.
If the cockpit has nothing lever-like at his right hand, a small throttle lever is modelled in `titan.blend`.

**Where the clips live.** All four characters share the rig, so there is one clip set: the new clips are keyed in
`manager.blend`, and every character carries all of them (the hero's two outfits through the existing build, which
already takes its clips from that file). The manager and the driver get a small build-and-export script of their
own in `blender/scripts/`, so their `.glb` no longer depend on a hand export; it must reproduce today's `.glb`
before any clip is added. The paired checks run on the two real characters, since the driver's proportions may
differ from the manager's: where they do, `TakeBill` is fitted to the driver.

### The taxi

`taxi.tscn` is `high_tech_car.tscn` plus `taxi_markings.glb`, made in Blender against the car's body in
`high_tech_car.blend`: a checker band along both flanks, « TAXI » on both sides and the rear, a lit roof sign, in
taxi yellow on the car's own paint. The car's paint is not overridden (its paint surface includes the seats).
The markings sit 2 to 5 mm off the body and a test checks none floats or sinks.

Its way in and its way out are keyed positions on the road at driving height. The way out pulls from the kerb
into the lane and runs west until it is out of the wide shot; see the fix's proof.

### The bill

`bill_20.glb`: a thin two-sided card, green, « 20 » large enough to read in the insert shot, no real currency
design. Two instances: one in the manager's right hand, one in the driver's, each held by `HeldProp` with the
grip offset the clip pair was authored for. Their `visible` is keyed: the manager's from the frame his hand
leaves the jacket to the hand-over frame, the driver's from that frame until his hand reaches his pocket.

### The roof and the take-off

- **Pad.** `launch_pad.tscn`, modelled in Blender in the city's style (a dark deck with a lit ring and a Neon
  mark), stands on the flat part of the Oublix roof and belongs to the cutscene's stage, so the city scene is not
  edited.
- **The Titan's clips.** Four clips are added in `titan.blend` and exported with the model: `parked` (gear down,
  turbines vertical, hatch shut, held), `parked_hatch_open` and `parked_hatch_close` (the hatch moving, the rest
  held parked), and `take_off` (from parked: the gear folds, then the turbines swing to horizontal). They reuse
  the existing clips' motion, reversed where needed. The existing three clips and the model's rest pose are
  unchanged, and `titan_import.gd` keeps every clip independent as today. If the export cannot be reproduced from
  the `.blend` without changing the model, the same four clips are composed in `titan_import.gd` instead.
- **Order on the timeline.** `parked` from the first roof frame. `parked_hatch_open` as he approaches; `Board`; he
  is hidden once inside; `parked_hatch_close`. Spool: the turbines' glow and sound rise for about 1.5 s. Lift: the
  ship rises on its vertical turbines about 4 m in 2.5 s. `take_off`: the gear folds as soon as it is 1.5 m up;
  the turbines swing as the nose lifts and the ship accelerates along its climb. It is a dot, then gone, about
  10 s after lift-off.
- **Camera.** One shot from boarding to gone: fixed position, aim keyed on the ship, a slow zoom allowed. The Neon
  tower stays in frame behind the pad until the ship leaves the frame's lower half.

### First person, the warp, the belt

- **First person.** A hard cut to `PilotView` of the prop Titan, about 3 s: the ship is still climbing (the sky
  ahead goes from city haze to dark), his right hand goes to the throttle and pushes it (the keyed brace), the hum rises. Then the warp starts.
- **Warp.** The `WarpView` is shown and started by timeline keys, and hidden by a key at its end, so a skip
  leaves no warp on screen. It runs on its own clock (9.2 s); the timeline's keys after it are placed from that
  length, and a test fails if the two drift apart.
- **Belt.** As the warp unravels the view is the cockpit again, rocks ahead. « Wow… » over 2 s. The timeline ends.

### The hand-over and the ship's camera

- `PlayOpening` ends as on slide 28: `Gameplay`. `CameraManager` makes the registered gameplay camera current.
- **`ShipCamera`** is the player Titan's rig: a pivot, a `SpringArm3D` (the ship excluded from its cast) and the
  Camera3D, registered with `CameraManager` in `_Ready` (slide 26). When the state goes from `Cutscene` to
  `Gameplay` it starts at `PilotView`, looking ahead, with the cutscene camera's fov, and eases over about 4.5 s
  to third person (about 17.5 m behind and 5 m above, looking ahead of the nose). Its path leaves the cabin
  through the canopy glass, then swings back and up, so it never crosses the hull or the pilot. The duration is an
  export of the camera: it is gameplay, not cutscene.
- **`TitanFlight`** on the player Titan: thrust and brake, yaw and pitch from the existing movement actions (more
  actions only if needed), gentle damping, `MoveAndSlide` against the rocks and the belt's wall. It reads
  `GameManager.Instance.IsGameplay` and does nothing otherwise.
- The player Titan carries the same `titan_pilot.tscn`, so the picture does not change at the hand-over.

### Subtitles, overlay, sound

- **Subtitles.** `Speaker` and `Line` are keyed strings (the text lives in the timeline). Bottom centre, above the
  lower bar, the speaker's name in Neon cyan, white text with a dark edge, readable at 1152×648.
- **Overlay.** `CinemaOverlay`: bars in from the first frame, a fade from black at the start, the dip to black
  between the yes and the roof (the suit change), bars out during « Wow… ». It clears itself on `Gameplay`.
- **Sound.** Generated with ffmpeg as the Eve-entry sounds are (the project has no sound library): city air, the
  taxi's hover and pull-away, steps on the forecourt, the bill, wind on the roof, the hatch, the spool, the
  lift-off roar fading with distance, the cockpit hum, the warp, a soft arrival tone. One-shots on audio tracks,
  loops keyed on and off, all on SFX. The start effect (the taxi settling at the kerb) is the cue played through
  `AudioManager.PlayEffect` by a method key, as slide 28 shows. Nothing sounds after the ending.

## Tests

- **`tests/opening_flow_test.gd`** (headless). Structure per slide 29; all four track types; every track path
  resolves. Through `CutsceneProbe`: `Cutscene` → cutscene camera → end → `Gameplay` → the ship camera current →
  `Finished` once. The trigger plays it. The level cue is heard once and the belt is shown; after a skip at 5 s,
  60 s and mid-warp the ending is the same (goal 8), the warp and subtitles are gone and no sound plays. Movement
  input moves the Titan after the ending and not before. Idle and after the ending, nothing of the stage is
  visible, processing or in physics.
- **`tests/opening_timeline_test.gd`** (headless, sampling the animation at 1/60 s).
  - Dialogue: the eighteen lines in order, the four required ones word for word; line lengths and gaps as in
    "Dialogue"; a talking clip on the speaker during each line.
  - The beats: the taxi is gone from frame at least 0.8 s and at most 1.5 s before the manager's glance leaves it;
    the roof shot's camera position is constant; first person lasts at least 2.5 s before the warp; the level cue
    falls where the warp is fully opaque; the keys after the warp match its length.
  - The Titan: parked pose on the first roof frame and unchanged until lift-off; gear folded and turbines level at
    the end; the hatch is shut before lift-off.
  - The taxi: its box swept along both paths keeps 0.4 m from the road-side meshes of the city and from vehicles.
  - The city has not moved: the kerb, the forecourt height, the Oublix roof under the pad and the tower behind it
    are where the keys assume.
  - Seek equals play for every keyed value outside the warp's own clock.
- **`tests/opening_acting_test.gd`** (headless, meshes skinned on the CPU as the seated-pose test does). Over the
  frames each actor is on screen, with clips, glances and seats applied: no actor's hands, arms or face inside his
  own torso or head; no actor inside another, the taxi or the Titan; feet within 2 cm of the ground and sliding
  under 3 cm a step; the bill within a closed hand in every frame it is visible and the two bills together at the
  swap; glance angles within limits.
- **Blender checks** (run by the character build): `parts_clear` and `face_clear` on the new clips; the restraint
  limits; the paired clips' hands meet within 5 mm.
- **`tests/opening_look_test.gd`** (windowed). Stills at each beat exist and are not black; the tower is in frame
  on the roof; subtitles inside the safe area; no frame of a full run over 33 ms.
- **`tests/ship_camera_test.gd`** (headless). Registers itself; starts at `PilotView`; ends at the third-person
  offset; the path's segment from the eyes crosses the glass only; the arm shortens against a rock.
- **By eye.** The builder renders the whole cutscene and looks at every beat before handing it over, and the
  user gets the mp4.

## Tools

`tools/render_opening.sh <godot> <ffmpeg> <out.mp4>` (Movie Maker, 60 fps, 1280×720, with sound);
`tools/make_opening_sounds.sh <ffmpeg>`.

## Calls made without you

1. **First person lasts about 3 s** before the warp (you first said half a second, then "longer").
2. **No voices: subtitles**, with the speaker's name.
3. **The extra lines** of the concepts stay (1 – 7, 9 – 15); the seventeen missions are an invention.
4. **The taxi's doors never open**; the cuts hide getting out and in. Its markings are modelled, since this
   renderer has no decals, and the car stays white with yellow taxi markings.
5. **The bill is an invented green « 20 »**, not a real banknote.
6. **The pad belongs to the cutscene**, not to `neon_city.tscn`.
7. **The opening starts by a call from the intro level**; the slides' trigger exists and is tested but nobody walks
   into it.
8. **Enter skips** to the same ending (the Eve-entry controller already does it).
9. **The Titan stops before « Wow… »**, so the player starts from rest.
10. **A pilot sits in the player's Titan** from then on (the same seated astronaut).
11. **The main scene is not changed**: `intro.tscn` is run on its own until you say the game starts there.
12. **Sounds are generated**, with their generator in `tools/`.
13. **Built on the Eve-entry branch**; whichever of the two lands second merges the other.
14. **His hands reach the controls through the seated pose's keyed brace**, not a Blender clip, and a throttle
    lever is added to the Titan if it has none.
15. **One clip set for all four characters**, keyed in `manager.blend`, and a build script for the manager and the
    driver, whose `.glb` were exported by hand until now.
16. **The Titan's parked and take-off clips are added in `titan.blend`**; its existing clips and rest pose stay.

## Open assumptions (checked first in the build)

- An animation-playback track can hold a composed `parked` clip and chain the others without a one-frame rest pose
  between them.
- The Oublix roof has a flat area large enough for the pad at the staged place, with the tower in the static
  camera's frame.
- `Glance` after `SeatedPose` on the driver, and after the clip on standing actors, gives the same pose by seek and
  by play.
- Hiding the WarpView by a key stops it cleanly, and a later run shows it again.
- The belt's rocks are still or slow enough near `Arrival` that the clear lane holds for the first seconds.
- The canopy glass gives the ship camera a way out that crosses no opaque triangle.

## Left to the builder

The exact keys and shot values (concept C's are the start: `preview_opening/director.gd`, untracked); the shapes
of the clips within their limits; how the clips are authored (keyed by script as `walk.py` does, or by hand);
which outfit files hold the manager's and the driver's new clips; the swap mechanism of `LevelSwitcher`; the
flight's feel and whether it needs more input actions; the sounds' recipes; whether `HeldProp` is needed over a
BoneAttachment3D; the pad's and the markings' exact look in the city's style.

## Left for later

Voices and music; the game starting on `intro.tscn`; the HUD during flight; a real flight model; reaching Eve and
the Eve-entry cutscene; the taxi's opening canopy.
