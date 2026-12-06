# Life in the city of Neon: moving vehicles and real NPCs

## Intent

`neon_city.tscn` looks good but nothing moves. The client wants:

1. Every static vehicle on a pre-programmed route. A C# script takes an array of `Marker3D` checkpoints. The markers are plain nodes in the scene. Every variable of the route is exported, so the whole route can be changed from the Inspector.
2. The five NPC models the team made (`assets/characters/npc_elder`, `npc_hauler`, `npc_mechanic`, `npc_miner`, `npc_scientist`) in place of the block figures built into the city models. They walk checkpoint routes the same way as the cars, and they work, talk and so on, each in a fitting part of the city.

Goal: the city looks alive from every camera, and a designer can change any route or action without touching code.
Non-goals: AI, pathfinding, physics collisions between moving things. Routes are laid out so they never cross unless a signal phase separates them, which is how real crossings avoid collisions. The client will film a cutscene at the crossing: the light cycle can be frozen in any phase from the Inspector.
Anti-goals: cars that run a red light or drive through walls, people who float or walk through walls, a car appearing or vanishing where a camera can see it, Godot saving changes to the scene because a tool script moved something in the editor.

## Glossary

- **Checkpoint**: a `Marker3D` under `Routes/<route name>` in the scene. Its position is a point of the route. Its rotation is the facing for a stop (when `FaceMarkerWhenStopped` is on).
- **Route**: the ordered `Checkpoints` array of a follower. Several followers can share one route.
- **Path**: the smooth line built from a route. Corners are rounded with `CornerRadius`. A checkpoint with a wait is a **stop**, and its corner stays sharp so the follower stops exactly on the marker.
- **Follower**: a vehicle (`VehicleRoute`) or an NPC (`NpcRoute`) moving along a path.
- **Action**: the animation an NPC plays while it waits at a stop (for example `Work` or `Talk`).
- **End mode**: what happens at the last checkpoint. **Loop** joins the last checkpoint back to the first. **PingPong** turns around. **Restart** stops, then jumps back to the first checkpoint; this is only for ends that no camera sees, such as inside a tunnel. **Stop** stays there.

## Approaches considered

- **A. Marker3D checkpoints + one shared C# follower, with a thin vehicle class and a thin NPC class (picked).** The client asked for exactly this. It gives one movement logic for cars and people ("the same way as the cars move"), and pure path math that can be tested.
- B. `Path3D` + `PathFollow3D`. Godot's own tool, but the client asked for Marker3D arrays and exported C# variables. It also cannot hold waits or actions per point.
- C. Baked `AnimationPlayer` tracks per vehicle. Hard to change from the Inspector, and the opposite of what was asked.

## The C# part (scripts/routes/)

The C# project (`Nouveau projet de jeu.csproj` + `.sln`) is written from Godot 4.7.2's own template: `Godot.NET.Sdk/4.7.2`, `net8.0`, configurations Debug, ExportDebug and ExportRelease. `--build-solutions` does not create it.

- `RoutePath.cs`: pure, no node. It turns points into a polyline with rounded corners. It is closed for Loop, and corners at stops stay sharp. It also gives an arc-length table, `Sample(distance)` → position and tangent, the distance of each checkpoint along the path, and the corner radius at each sample.
- `SpeedProfile.cs`: pure. It gives the highest speed allowed at each distance from `Speed`, from the corners (√(`CornerGrip` × radius)) and from the stops (0). A backward pass applies `Braking` and a forward pass applies `Acceleration`. For PingPong it is computed for both directions.
- `CheckpointFollower.cs` (`[Tool]`, `Node3D`): the base. It handles the state (moving, waiting, finished), end modes, start position, waits, keeping a gap behind the next follower on the same route, and drawing the path in the editor. In the editor it never moves its node, and the preview line is a child with no owner, so it is never saved.
- `VehicleRoute.cs`: it banks flying cars into turns and adds a hover bob. It sets the instance shader parameter `engine_power` (moving or stopped value) only when the model already uses it, so props do not take any of the 256 instance-parameter slots.
- `TrafficSignal.cs` (`[Tool]`, `Node`): the light cycle of the crossing. Phases: avenue green, yellow, all red, boulevard green, yellow, all red. Exported: the green, yellow and all-red durations, `StartPhase`, `Playing` (off = frozen in `StartPhase`, for the cutscene), and the lamp nodes of each direction (Go, Wait and Stop meshes of TrafficLight to TrafficLight4, shown and hidden). It answers whether a group (`NorthSouth` = the avenue, `EastWest` = the boulevard) may go.
- `StopLine.cs` (`[Tool]`, `Marker3D`): a checkpoint that belongs to a signal and a group. It is still a Marker3D, so it goes in the same `Checkpoints` array. A follower brakes to stop on it while its group may not go. Once a follower is too close to stop comfortably, it goes on through the yellow, as drivers do. The all-red time clears the crossing: at least v/(2·Braking) + (crossing length + car length)/v − yellow time. Slow followers such as people on foot need more: a line's `CrossingLength` (0 for cars) makes a follower start across only if, at its speed, it is over before the crossing traffic gets green (`TrafficSignal.TimeBeforeCrossTraffic`).
- `NpcRoute.cs`: it plays Walk while moving, with `SpeedScale = speed / WalkAnimationSpeed`, Idle at a stop with no action, and the checkpoint's action during the wait. A route of one checkpoint means the NPC stays there and plays that action forever.

Every setting is `[Export]`, grouped. Kept inside the code on purpose: the step length (1/60 s), the creep speed near a
stop (0.1 m/s), the pause between looks at a blocked Restart start (0.1 s), the look-ahead margin (2 m) and the map cell
(32 m). They are how the follower works, not how a route looks.

| Group | Fields |
|---|---|
| Route | `Checkpoints` (Marker3D[]), `EndMode`, `StartCheckpoint`, `StartOffset` (m), `StartDelay` (s), `Playing` |
| Motion | `Speed` (m/s), `Acceleration`, `Braking` (m/s²), `CornerRadius` (m), `CornerGrip` (m/s², 0 = no slowing in corners), `TurnRate` (°/s, turning on the spot at stops), `HeightOffset` (m), `YawOffset` (°: 0 for cars, which face -Z; 180 for characters, which face +Z) |
| Stops | `WaitTimes` (s, one per checkpoint, missing = 0), `FaceMarkerWhenStopped` |
| Traffic | `FollowDistance` (m, 0 = off), `LaneWidth` (m) |
| Editor | `ShowPathInEditor`, `PathColor` |
| Vehicle | `BankAngle` (°, highest lean), `BankSmoothing` (s the lean takes to follow a turn, 0 = at once), `HoverAmplitude` (m), `HoverFrequency` (Hz), `HoverPhase` (share of one bob it starts at, -1 = from where it is placed, so cars do not bob in step), `EngineParameter`, `EnginePowerMoving`, `EnginePowerStopped` |
| NPC | `Actions` (clip name per checkpoint), `IdleAnimation`, `WalkAnimation`, `WalkAnimationSpeed` (m/s), `BlendTime` (s), `AnimationPhase`, `FarAnimationHeight`, `FarAnimationRate`, `PauseAnimationOffScreen`, `OffScreenMargin`, `Animator` (AnimationPlayer, found on its own when empty) |

Godot 4.7.2 shows no tooltip for C# exports (its C# generators carry no documentation), so the `///` summaries do not
reach the Inspector. Mistakes show as warnings on the node instead (the yellow sign in the Scene dock), worked out again
when a marker or the node moves or a setting changes: an empty `Checkpoints` slot or a marker that is gone, no checkpoint
at all, `WaitTimes` or `Actions` longer than `Checkpoints`, a `StartCheckpoint` that is not a filled slot, two PingPong
followers on the same markers, a follower placed more than 0.5 m from where its route starts it (at run time it jumps
there), and for a person no `AnimationPlayer`, or an Idle, Walk or action clip its player does not have.

The route and its motion are read once, when a follower comes into play: its markers and their places, `EndMode`,
`WaitTimes`, `Speed`, `Acceleration`, `Braking`, `CornerRadius` and `CornerGrip`. Changed in play (the remote Inspector, a
script), they wait for the next run; every decision of the run uses the values it started with. `Playing` is read every
frame. A marker freed in play is still passed where it was.

The speed is a pure function of the distance along the path. Followers on one route therefore never catch up with each other, except behind a stop. `FollowDistance` covers that case. It also works across routes, as drivers keep their distance to any car ahead in their lane whatever its route: two routes are one lane where their paths run within half of the wider `LaneWidth` of the two, going the same way (less than 60° apart), compared at the height their followers travel at; there a follower keeps `FollowDistance` behind any follower ahead of it. Where the lanes join, followers take turns: one too close and fast to stop goes first, then the nearer one; the other keeps `FollowDistance` before the join until the first is in. A follower held before the join (by its delay, a stop or a red line) does not hold up the lane. A follower standing for good on one spot blocks any lane that passes over it. Each follower looks only at the followers of its own route near it (a grid of 32 m cells, filled once a frame, holding only routes with more than one follower) and at the followers of other routes whose paths share a lane with its own. Those lanes are worked out when a follower comes into the scene, never in play (paths whose boxes do not meet are skipped at once), so no frame pays for them. Followers going the other way or crossing are ignored: the signal separates crossing traffic, and head-on routes are a layout error.

### Animation level of detail (NPCs)

Skinning every person every frame cost about 3 ms on the GPU at the opening shot. So `NpcRoute` drives its `AnimationPlayer` itself (Manual mode) and skips work a camera would not show. Every setting is in the Inspector, group NPC:

- `AnimationPhase` (0..1): where in each clip the person starts it. People side by side with the same clip are then not in step. A new clip gets only the part of the frame spent doing what it shows, so it keeps time whatever the frame lengths.
- `FarAnimationHeight` (12 px): a person shorter than this on screen is animated only `FarAnimationRate` times a second. It is measured on screen, so it follows the camera's zoom and the window's size. 0 animates everyone every frame.
- `FarAnimationRate` (10 per second): each update plays all the time since the last one, so the clip keeps time. Far people update on different frames, not all on the same one.
- `PauseAnimationOffScreen` (on): out of the camera's view a person is not animated. The walk goes on. On the first frame back in view the pose is right again. Only the current camera of the person's own viewport counts: turn it off for a person seen through another camera (split screen, a SubViewport screen).
- `OffScreenMargin` (1 m): how far around the visible parts the view still counts, so a raised tool or an arm at the edge of the screen keeps moving.

No garbage a frame. Reading `AnimationPlayer.CurrentAnimation` makes a new StringName each time, and C# freed it in one go (10-17 ms frames now and then with 33 people). So a person keeps its own record of the clip, turns each action name into a StringName once, and the camera's view is worked out once a frame per viewport (`CameraView`). `test_npcs_make_no_garbage_frame_after_frame` checks 0 bytes over 16 s.

People turn on the spot at `TurnRate` (120°/s): fast enough to read as a turn, slow enough not to spin on planted feet.
Leaving a stop, a person first stands for `BlendTime` while its action (sitting, the tool) blends out into Idle, then
turns. A person's clips blend for `BlendTime`; the blend into Walk is stretched by the walk's speed scale, so setting off
from rest it lasts longer (0.66 s for 0.25 s at 1.5 m/s²).

`NpcAnimationPass` runs last (process priority `int.MaxValue`). The first person adds it under the root at run time; it is never saved in a scene. Each frame, after every node has moved, it advances the people queued that frame. So a camera moved or cut in any node's `_process` is seen in time, and the skeletons still update before the frame is drawn. One person drives one player; a person who leaves hands the player back to play by itself.

### Arrival at a stop (float rounding)

A follower's place is a float: the distance along its leg. `RouteLeg.NextStop` gives the next stop strictly ahead of it. So a follower must never be left on a stop's distance without arriving there: from that place the stop is behind it. It would drive through a loop's stop, or creep at 0.1 m/s on the end of a PingPong leg for good.

The rule, in `CheckpointFollower.Move`:

- A step arrives when the place it lands on, rounded as the place will be stored, reaches the stop: `_distance + step >= _distance + Ahead`. Comparing the step with the gap is not enough: a step a hair shorter than the gap can round onto the stop.
- The time left in the step after arriving is never below 0.
- A step too short to change the place in floats (under half the gap between two floats there) goes one float on. Near a stop a follower creeps at 0.1 m/s. 6 km along with 1 ms frames, that step is under half of the 0.49 mm gap, so it was lost, and the follower stood short of its stop for good. The cost: where steps are that short, it moves at least one float gap a frame. At city distances (under 2 km) and up to 1000 frames a second, this is under 0.12 mm and never shows.

Checks: `test_followers_stop_at_every_stop_whatever_the_frame_length` (200 frame lengths, 10 to 229 ms) and `test_followers_reach_a_far_stop_with_very_short_frames` (stops 6 km along, frames 0.4 to 1.1 ms: they are reached, and within 0.1 s of the same stops on a short path).

## What was built: the traffic

Every vehicle under `Traffic` has the `VehicleRoute` script and a route, except `Car12` and `Car14`. Those two small cars stand on their tyres on the plaza for good (drive mode, engine off). Mechanics work at them, so they have no route. Every route is a Loop or a PingPong: no vehicle ever jumps. 39 followers in all.

Ground (y 0, right-hand traffic, lanes 1.75 m and 5.25 m from the centre line). Cars turn round only deep in the closed tunnels (one U-turn 4.5 m before each end wall, outer lane to outer lane), in the Neon lobby, and on Car13's corner of the plaza.

| Route | Cars | Speed (m/s) | What it does |
|---|---|---|---|
| `BoulevardInner` | Car1, Car4, Car5, Car9 | 13, 12, 13.5, 12.5 | Both inner lanes, tunnel to tunnel. In each tunnel a waiting place: each car waits its own 1 to 2 s there, so cars that a red light gathered leave spread out. |
| `BoulevardOuter` | Car2, Car3, Car6 | 11 | Both outer lanes, tunnel to tunnel. All at one speed, so they keep their spacing. |
| `AvenueAndLobby` | Car10, Car7 | 10.5 | Down the avenue, round in the avenue tunnel (z -118), north through the crossing and the gate posts, round the lobby with 8 s at the doors, back out. Car7 starts 0.45 of a lap behind Car10. |
| `LobbyErrand` | Car8, Car11 | 11, 11.5 | East tunnel, west along the boulevard, right turn north at the crossing, round the lobby (4 s at the doors), down the avenue, round in its tunnel, right turn east. |
| `ParkedCarErrand` | Car13 | 12 | Parked on the plaza at the start. After 25 s it pulls out, drives to the west tunnel and the east tunnel, comes back and parks for 100 s. |

At the crossing cars only go straight on or turn right, outer lane to outer lane. There are no left turns. Cars to and from the lobby use the inner lanes: the barrier posts leave only those.

Sky and craft (loops at their own height, banking in the turns):

| Route | Vehicles | Height (m) | Speed (m/s) |
|---|---|---|---|
| `SkyBoulevardLow`, `Middle`, `High` | Car15/18/21/24, Car16/19/22/25, Car17/20/23/26 | 58, 66, 74 | 18, 20, 22 |
| `SkyWalkwayLow`, `Middle`, `High` | Car29/32, Car27/30/33, Car28/31 | 46, 52, 58 | 16, 17, 18 |
| `PatrolOverTheShaft`, `PatrolOverTheForecourt` | PatrolCraft, PatrolCraft3 | 76, 54 | 9, 5 |
| `PatrolOverTheWalkway` (PingPong) | PatrolCraft2 | 96 | 7 |
| `HaulerOverTheDepot`, `HaulerHigh` (PingPong) | CargoHauler, CargoHauler2 | 86, 130 | 7, 5 |
| `DroneByThePreview`, `DroneOverTheCrossing`, `DroneByTheWalkway` (PingPong, 12 m) | WatchDrone 1-3 | 12.5, 9, 13 | 2 |

The walkway sky lanes stay south of z -100, so no car ever comes between PreviewCamera and the telescreen. Four vehicles start away from where the city model placed them, each for a reason written in the kit (`MOVED` in `traffic_routes.py`): Car7, CargoHauler, Car24 and Car27.

Heights. A car rides 0.35 m over its markers (`HeightOffset`). The flying-cars work lowered the small and sport cars by their hover clearance (0.247 and 0.165 m). The merge keeps that: their `HeightOffset` is 0.103 and 0.185, so their bodies stay where that work put them.

### Signal timing

One `TrafficSignal`, `Roads/CrossingSignal`, drives the four traffic lights: `TrafficLight` and `TrafficLight3` face the avenue (`NorthSouth`), `TrafficLight2` and `TrafficLight4` the boulevard (`EastWest`).

| Phase | Time |
|---|---|
| Avenue green | 20 s |
| Avenue yellow | 3 s |
| All red | 4.5 s |
| Boulevard green | 20 s |
| Boulevard yellow | 3 s |
| All red | 4.5 s |

A full cycle is 55 s. The scene starts in avenue green (`StartPhase` 0, `StartTime` 0), so the boulevard cars wait at their lines for the first 27.5 s. The all red covers the slowest way out of the crossing: a right turn at corner speed.

Seven `StopLine` checkpoints stand 3 m before the painted lines, one per lane that comes into the crossing on a route: the four boulevard lanes (`BoulevardInner` CP05 and CP12, `BoulevardOuter` CP03 and CP06), the two avenue lanes from the south (`AvenueAndLobby` CP07, `LobbyErrand` CP19) and the inner lane from the lobby (`AvenueAndLobby` CP15). Routes that use the same lane share its line. A car too close to stop when its light turns yellow goes on, as drivers do.

## What was built: the people

All five NPCs keep Idle and Walk and have the same added clips, so any of them can be used anywhere: `Talk` (gestures while speaking), `Listen` (nods and shifts weight), `Sit` (on a seat 0.45 m high), `LookUp` (at a screen or the tower), and one `Work` clip for the trade, with its tool. The tool is a small mesh on an extra `Prop` bone under the right hand (the left hand for the scientist), scaled to 0.001 in every other clip. Miner: swings a pickaxe at a rock face. Mechanic: kneels and turns a wrench at wheel height. Hauler: lifts a crate onto a stack, holds it there, then takes it back down and sets it on the floor; the crate never vanishes. Scientist: taps a tablet and looks up between taps. Elder: reads a newspaper.

40 NPCs under `People`, each with the `NpcRoute` script and its checkpoints under `Routes/<name>`: 8 scientists, 4 mechanics, 7 miners, 11 haulers, 10 elders. 12 of them walk; the others stay at one place and play their action. The 3D block figures of the telescreen, MORDÉA, NUIBREF and ORBANE models were taken out. A person stands within 1 m of each of the 21 spots where they stood. The flat silhouettes in lit windows and the tram passengers stay: they are part of the facades.

| Place | Trade | Who, and what they do |
|---|---|---|
| Main walkway beside VULKHAR (y 8) | miner | `VulkharTalker` and `VulkharListener` walk the walkway side by side and talk at the far end; `ChimneyWatcher` walks to the far end and looks up at the chimneys. They are in PreviewCamera's opening shot, through the CONTRÔLE gate. |
| Quai 4 (y 8) | elder, hauler, miner | `BenchSitter1`, `BenchSitter2` sit on the benches; `QuaiWalker` sits, walks up the platform, looks up, comes back. `QuaiHauler` stacks crates. `RockBreaker` swings a pick at a block of ore. |
| MORDÉA terrace, the foundry canteen (y 6.4) | miner, hauler | At the high tables: `MordeaEater`, `MordeaDrinker`, a talking pair (`MordeaTalker`, `MordeaListener`). `MordeaLookout` looks up at the chimneys. |
| Neon tower forecourt, gate and lobby | scientist | A talking pair on the forecourt (`ForecourtTalker`, `ForecourtListener`). `GateWalkerWest` and `GateWalkerEast` work in the mouth of the gate and walk out to look up at the tower. `LobbyWalker` works at the console and the door panel of the lobby. |
| Telescreen catwalks (y 8) | scientist, mechanic | `TeleWatcher` looks up at the tower; `TeleTablet` reads a tablet; `TeleOperator` talks to `TeleFitter`. |
| Downtown sidewalks (y 0.15) | elder | `SidewalkElder` walks the south sidewalk east of the crossing, reads a paper by the vending machine and looks up. `BoulevardElder` sits on the bench west of the crossing, then walks to the walkway stairs and looks up. |
| NUIBREF ration machines | elder, hauler | A queue of three, two at the machines, `NuibrefReader` with a paper, `NuibrefGazer` looking up at the screen. |
| ORBANE depot apron | hauler | Four stackers at their crate stacks, `OrbaneLooker` looking into the depot, `OrbaneWalker` on the side balcony. |
| The plaza and KABELIN | mechanic | `Car12Fitter` and `Car14Fitter` kneel at the parked small cars with their wrench; `SpoolFitter` goes between two cable spools. |

Every person keeps 1.5 m or more from the path of every ground vehicle, never stands on a roadway or in the crossing, and keeps the CONTRÔLE gate and its sign in view of the opening shot.

## The Inspector settings a designer will touch first

Select a car under `Traffic`, a person under `People`, or `Roads/CrossingSignal`.

- **Where a route goes**: move its `Marker3D` checkpoints under `Routes/<route>`. Add or remove one, then fix the follower's `Checkpoints` array. A route used by several followers changes for all of them.
- **Speed**: `Speed` (cars 10.5 to 13.5 on the ground, 16 to 22 in the sky). `Acceleration` and `Braking` (3 and 5 m/s² for cars).
- **Stops**: `WaitTimes`, one value per checkpoint (seconds). A follower that starts on a stop (`StartOffset` 0) stands there first, facing its marker and playing its action, for `StartDelay` in place of the stop's wait: the scene sets each walker's `StartDelay` to its first wait (plus its own delay). Later visits wait `WaitTimes`.
- **Where a follower starts**: `StartCheckpoint`, `StartOffset` (m along the path), `StartDelay` (s before it sets off; on a stop, the first wait there). This spreads followers that share a route. Place the node where its route starts it, or the editor warns.
- **Gaps**: `FollowDistance` (8 m on the ground, 15 m in the sky, 1.5 m for people).
- **The lights**: `NorthSouthGreenTime`, `EastWestGreenTime`, `YellowTime`, `AllRedTime`. For the cutscene: `Playing` off freezes the cycle in `StartPhase`, `StartTime` into it.
- **A person's action**: `Actions`, one clip name per checkpoint (`Work`, `Talk`, `Listen`, `Sit`, `LookUp`, or empty for Idle). `AnimationPhase` moves people with the same clip out of step.
- **Height**: `HeightOffset`. Cars ride 0.35 m over their markers (0.103 and 0.185 for the lowered small and sport cars); a sitter is lifted 0.015 m onto the bench.
- **The path preview**: `ShowPathInEditor`, `PathColor`.
- **Cost of the people**: `FarAnimationHeight`, `FarAnimationRate`, `PauseAnimationOffScreen` (see Animation level of detail).

## How the scene is made

The routes, the signal and the people were written by a Python kit (`build_scene.py` with the modules `traffic_routes.py` and `people.py`). The kit is not in the repository. Its merge step applied what the modules add onto the newest committed scene, so edits made by hand or by other work were kept (the lowered cars, Car12 and Car14 in drive mode). The scene now belongs to the editor: change it in the Inspector like any scene.

## Checks

Build the C# first (`dotnet build "Nouveau projet de jeu.sln"`). Each test prints one PASS or FAIL line per check and quits with 1 if one fails. Each runs from the project alone.

| Test | Command (from `nouveau-projet-de-jeu`) | What it checks |
|---|---|---|
| `route_test.gd` | `godot --headless --path . --fixed-fps 240 -s tests/route_test.gd` | Small scenes built in code: end modes, waits, start offsets, corner speeds, facing, gaps, queues, merging lanes, the people's clips and speed scale, the animation level of detail, no garbage. |
| `traffic_test.gd` | `godot --headless --path . --fixed-fps 240 -s tests/traffic_test.gd` | The light cycle, stop lines, yellow lights, gaps across routes. |
| `city_traffic_test.gd` | `godot --headless --path . --fixed-fps 60 -s tests/city_traffic_test.gd` (30 and 144 pass too) | The city's own traffic for minutes (34 checks): no car past its line on red, never both groups in the crossing, no vehicle in a building, a collider or another vehicle, no jump a camera sees, no left turn, sky cars at their height and never before the telescreen, Car13 leaves and parks again, the boulevard, the gate and the lobby never left empty, no bunching. |
| `city_people_test.gd` | `godot --headless --path . --fixed-fps 60 -s tests/city_people_test.gd` | The city's own people (13 checks, and the Restart check, skipped while no route restarts): a floor under every step, no wall, each trade in its area, clips and settings, stops, clear of every vehicle path while the traffic runs, the head count, the views, no crowding, walkers start at their first stop, people near each other out of step (40 m), no spin on the spot (125°/s at most, 1.5 s at most). Without `--fixed-fps 60` a slow frame of the machine becomes a long game step and the crowd check fails on it. |
| `npc_clips_test.gd` | `godot --headless --path . -s tests/npc_clips_test.gd` | Each NPC has its clips, they loop, the tool shows only in `Work`, and all through it. |
| `route_editor_test.gd`, `city_editor_test.gd` | `sh tests/run_route_editor_test.sh <godot>`, `sh tests/run_city_editor_test.sh <godot>` | In the editor, on a throwaway copy: the path preview is never saved, no follower moves, the signal shows its lamps, the warnings follow the edits, the first save of the city changes no traffic or people node and no node because of a route script, no follower of the city warns; a second save is byte for byte the first. |

route_test and traffic_test measure speeds and braking from where the followers stand frame by frame. That shows a follower's own speed only when every frame has one length. With real frames on a busy machine they saw 6 m/s² of braking from a follower that braked at 5. So both refuse to run at any rate but `--fixed-fps 240` (`test_runs_at_a_fixed_frame_rate`). The frame-length checks that need uneven frames play their frames by hand.

## Frame time

`neon_city.tscn` against the scene of main before this work (d2fdb57), 1600×900, vsync off, the city moved 1/60 s a frame. Means of 900 frames after 240 frames of warm-up, three runs each. RTX 3060, GL Compatibility.

| Camera | Scene | Wall | GPU | Render CPU | Scripts (_process) | Longest frame |
|---|---|---|---|---|---|---|
| PreviewCamera | main | 3.38 ms | 2.54 ms | 3.14 ms | 0.00 ms | 5.6 to 6.5 ms |
| PreviewCamera | city life | 6.40 ms | 3.85 ms | 4.52 ms | 1.15 ms | 12.6 to 19.1 ms |
| CrossingCamera | main | 1.68 ms | 1.55 ms | 1.48 ms | 0.00 ms | 2.9 to 3.7 ms |
| CrossingCamera | city life | 3.44 ms | 1.89 ms | 1.94 ms | 0.94 ms | 6.0 to 6.6 ms |

The main rows come from an earlier measurement on the same machine; the city rows were taken later, in turn with the city
as it was before the lanes moved to the start (below), on a busier machine: those runs differ by up to 0.6 ms of wall
time, so compare the script times. The city costs about 3 ms a frame at the opening shot and 1.8 ms at the crossing: far
under the 16.7 ms of 60 frames a second. The scene has 2635 nodes against 1976.

The start, from the same runs (600 frames from the first): the lanes shared by two routes are now worked out when the
followers come into the scene. The first frame takes 198 ms (101 ms when they were worked out on the first meeting), and
no later frame spends more than 18 ms in scripts (183 ms before, in the frame where the first followers met and built their lanes).
Before the move, the scripts took 1.42 ms at the opening shot and 1.04 ms at the crossing, and the crossing's longest
frame was 11.8 to 12.9 ms.

## Known limits

- No left turns at the crossing, and no lane changes on the boulevard: each car keeps its lane from tunnel to tunnel.
- Cars turn round in the tunnels, 4.5 m before the end wall. A camera inside a tunnel sees the U-turn (the wall reads "DEMI-TOUR AUTORISÉ : UNE FOIS").
- PreviewCamera looks along the walkway, 8 m up: it sees a ground car only a quarter of the time. Its life is the people and the sky cars.
- People do not avoid each other or the cars. They are laid out so they never need to: 1.5 m from every vehicle path, and people on one lane keep `FollowDistance`.
- Car12 and Car14 never drive: they are the mechanics' work.
- Changing the routes in bulk needs the kit, which is not in the repository. Small changes are made in the Inspector.
- A route changed while the game runs waits for the next run (see the C# part).
- Every person's tool mesh is skinned and drawn in every clip, hidden by its bone's scale outside `Work`. Keying the
  tool's visibility per clip would save about 0.4 ms of GPU at the opening shot, but Blender 5.2's glTF exporter writes no
  node visibility (`KHR_node_visibility`) for Godot to import.
