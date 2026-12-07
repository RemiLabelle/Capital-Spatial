extends "res://tests/cutscene_harness.gd"
## Tests of the opening cutscene as the game hosts it (assets/cutscenes/opening/opening.tscn, intro.tscn,
## scripts/game/IntroLevel.cs) with its stub timeline: the scene's structure as slide 29 lays it out, the run from
## the first frame to the hand-over, the level change under the warp, the skip, the trigger, the input, the stall,
## being freed, and the frame times. Each test makes its own intro.tscn, with both levels.
## dotnet build "Nouveau projet de jeu.sln"
## godot --path . --resolution 1152x648 --fixed-fps 60 -s tests/opening_flow_test.gd
## Windowed, for test_no_slow_frame_at_the_swap, which reads frame times on a drawn window. The same file runs headless
## (godot --headless --path . --fixed-fps 60 -s tests/opening_flow_test.gd): every other test runs, and that one
## prints SKIP, which neither passes nor fails it.
## Frame-stepping: it must run with --fixed-fps 60. The harness it extends fails a test on what the engine logs, and
## quits with 1 if a test fails or never reported.

const INTRO := "res://intro.tscn"
const OPENING := "res://assets/cutscenes/opening/opening.tscn"
const PROBE := "res://tests/CutsceneProbe.cs"
const CONTROLLER := "res://scripts/cutscenes/CutsceneController.cs"
const TESTS := [
	"test_structure_per_slide_29",
	"test_flow",
	"test_trigger_plays_it",
	"test_cue_heard_once",
	"test_skip_reaches_the_same_ending",
	"test_input_only_after_the_ending",
	"test_warp_and_timeline_agree_after_a_stall",
	"test_freed_mid_run_and_double_play",
	"test_no_slow_frame_at_the_swap",
	"test_warmup_leaves_nothing_behind",
	"test_arrival_has_room_among_the_rocks",
	"test_pad_deck_clears_the_roof",
	"test_the_cars_named_are_hidden_in_the_city",
]
# GameState's values, as GDScript passes and reads them.
const GAMEPLAY := 0
const CUTSCENE := 1
const FPS := 60 # --fixed-fps
# The hand-over's keys (Task 12's stub tail), in seconds after the `roof` marker the real timeline puts them behind it, and the
# warp's own length (WarpTimeline.total()). They are read from the scene in _initialize: Tasks 13 to 15 move the marker.
const TAIL_LENGTH := 38.0
const WARP_FROM_ROOF := 24.8
const CUE_FROM_ROOF := 27.8
const WARP_OFF_FROM_ROOF := 34.0
const WARP_LENGTH := 9.2
var roof := 0.0
var STUB_LENGTH := 14.0 # the timeline's length, roof + TAIL_LENGTH
var WARP_AT := 1.0
var CUE_AT := 4.0
var WARP_OFF_AT := 10.2
# The animation's track types it must use now (property and method keys). The finished timeline also holds audio
# playback and animation playback tracks, and this list gets them when they are keyed.
const TRACK_TYPES: Array[int] = [Animation.TYPE_VALUE, Animation.TYPE_METHOD, Animation.TYPE_AUDIO, Animation.TYPE_ANIMATION]
# test_flow: the camera hand-over's tolerance, 1 mm and 0.1 degree.
const POSITION_EPSILON := 0.001
const ANGLE_EPSILON := 0.1
# The frames a run may take from its start to its end, with the first drawn frame and the warm-up before it.
const RUN_FRAMES := 7500 # the whole opening is 98.7 s, 5922 frames
# The levels' names in the host, and the node the belt scene's root is called.
const CITY := &"city"
const BELT := &"belt"
# The trigger's body: its radius in metres, its layer bit, another layer's, and where it waits outside the trigger.
const BODY_RADIUS := 0.5
const LAYER_1 := 1
const FAR := Vector3(0, 400, 0)
# test_input_only_after_the_ending: how far the Titan must have gone along its nose, in metres, after
# INPUT_FRAMES frames of move_forward.
const INPUT_FRAMES := 40
const MOVED_AT_LEAST := 1.0
# test_no_slow_frame_at_the_swap: the longest frame allowed, in milliseconds, and how many frames after the hand-over
# it still looks at (the ship camera's pull-out starts there).
const SLOWEST_FRAME_MS := 33.0
const FRAMES_AFTER_HANDOVER := 90
# test_arrival_has_room_among_the_rocks: Arrival's place and heading (the belt's rim at 325 m from the map's centre, at
# 48 degrees, 8 m above its plane, looking along the rim), and what the probe measured there, pinned a little under.
const ARRIVAL_AT := Vector3(217.4675, 8.0, 241.5221)
const ARRIVAL_YAW_DEGREES := -48.0
const ARRIVAL_EPSILON := 0.01
const ROCK_STRIDE := 20 # floats per instance in a rock MultiMesh's buffer: 12 of transform, 4 of colour, 4 of custom data
const ROCK_BOB := 0.8 # asteroid_rock_material's bob_metres, which a spinning rock adds to its reach
const BELT_LAPS_PER_HOUR := 0.7 # outer_space.tscn's
const CHECKED_BELT_SECONDS := [0.0, 10.0, 20.0, 30.0] # the belt has turned this long since it joined the tree
const NEAREST_ROCK_AT_LEAST := 12.0 # the brief; measured 16.4
const PINNED_NEAREST_ROCK := 16.0
const LANE_LENGTH := 80.0
const PINNED_LANE_CLEARANCE := 7.5 # measured 8.0 m between the 80 m lane and the nearest rock's surface
const CONE_HALF_ANGLE_DEGREES := 35.0 # the 70 degree field of view
const CONE_RANGE := 60.0
const PINNED_ROCKS_IN_CONE := 9
const WALL_INNER_FACE := 346.0
const LANE_END_INSIDE := 338.0
# test_pad_deck_clears_the_roof: the pad's deck top and place, and the roof under its 12.5 m deck.
const PAD_AT := Vector3(196, 102.2, -366)
const DECK_RADIUS := 12.5
const ROOF_GRID := 1.0
const ROOF_MARGIN := 0.2

# The ending a full run leaves, as ending() reads it; a skip must leave the same.
const WATCHED_ENDING := {
	"state": GAMEPLAY,
	"transitions": ["Gameplay>Cutscene", "Cutscene>Gameplay"],
	"Finished": 1,
	"ship camera current": true,
	"level": BELT,
	"city freed": true,
	"player at Arrival": true,
	"player shown": true,
	"player in the game": true,
	"stage hidden": true,
	"stage inert": true,
	"overlay clear": true,
	"no subtitle": true,
	"warp hidden": true,
	"trigger inert": true,
	"warp tunnel gone": true,
	"warp viewport still": true,
	"no sound playing": true,
}

# The current test's intro and what watches it: the probe on the game state, one entry per Finished, the city's
# instance (to see it freed), the cutscene camera's last transform while the state was Cutscene, and the ship camera's
# first one after, for test_flow.
var intro: Node3D
var probe
var finished := []
var city: Node
var cutscene_camera_last := Transform3D()
var ship_camera_first := Transform3D()
var titans_sampled := 0
var titans_both_drawn := 0
var cue_heard := []


func _initialize() -> void:
	begin()
	var packed_root: Node = (load(OPENING) as PackedScene).instantiate()
	roof = (packed_root.get_node("Timeline") as AnimationPlayer).get_animation("opening").get_marker_time("roof")
	packed_root.free()
	STUB_LENGTH = roof + TAIL_LENGTH
	WARP_AT = roof + WARP_FROM_ROOF
	CUE_AT = roof + CUE_FROM_ROOF
	WARP_OFF_AT = roof + WARP_OFF_FROM_ROOF
	await process_frame # the autoloads are ready only from here
	await run(test_no_slow_frame_at_the_swap) # first: the shaders and shapes the other tests build are not there yet
	await run(test_structure_per_slide_29)
	await run(test_flow)
	await run(test_trigger_plays_it)
	await run(test_cue_heard_once)
	await run(test_skip_reaches_the_same_ending)
	await run(test_input_only_after_the_ending)
	await run(test_warp_and_timeline_agree_after_a_stall)
	await run(test_freed_mid_run_and_double_play)
	await run(test_warmup_leaves_nothing_behind)
	await run(test_arrival_has_room_among_the_rocks)
	await run(test_pad_deck_clears_the_roof)
	await run(test_the_cars_named_are_hidden_in_the_city)
	finish(TESTS)


## The scene as slide 29 lays it out: the controller on the root with its timeline, its one camera, its trigger and its
## start effect; the spec's tree and node names; the timeline's RESET holding what the scene is saved as; every track's
## path resolving; and the prop Titan being no second flyable ship.
func test_structure_per_slide_29() -> void:
	var scene: Node = load(OPENING).instantiate()
	root.add_child(scene)
	var problems := []
	if scene.get_script() == null or scene.get_script().resource_path != CONTROLLER:
		problems.append("the root's script is not CutsceneController")
	for path in ["Stage", "Stage/City/Taxi", "Stage/City/Hero", "Stage/City/Manager", "Stage/City/Driver",
			"Stage/City/RoofPad", "Stage/City/Pilot", "Stage/Ship", "Stage/Ship/Titan", "Stage/Ship/Titan/Pilot",
			"Arrival", "Camera", "Overlay", "Subtitles", "Warp", "Warp/WarpView", "LevelCue", "Sound", "Trigger",
			"Timeline"]:
		if not scene.has_node(path):
			problems.append("no node " + path)
	if not problems.is_empty():
		check(false, "test_structure_per_slide_29", "; ".join(problems))
		scene.free()
		return
	var timeline: AnimationPlayer = scene.get_node("Timeline")
	var camera: Node = scene.get_node("Camera")
	var trigger: Area3D = scene.get_node("Trigger")
	problems.append_array(node_types_problems(scene))
	if scene.get("_timeline") != timeline or scene.get("_camera") != camera or scene.get("_trigger") != trigger:
		problems.append("the controller's _timeline, _camera or _trigger is not the scene's Timeline, Camera or Trigger")
	if scene.get("_startEffect") == null or scene.get("_startEffect").Stream == null:
		problems.append("no start effect cue with a stream")
	if scene.find_children("*", "Camera3D", true, false) != [camera]:
		problems.append("the scene does not hold exactly one Camera3D, the cutscene's")
	if trigger.collision_mask != LAYER_1 or not trigger.monitoring:
		problems.append("the trigger does not watch layer 1")
	var wired := trigger.body_entered.get_connections().any(func(connection: Dictionary) -> bool:
		return connection.callable.get_object() == scene)
	if not wired:
		problems.append("the trigger's body_entered is not connected to the controller")
	var animations := Array(timeline.get_animation_list())
	animations.sort()
	if animations != ["RESET", "opening"]:
		problems.append("the timeline's animations are %s, not RESET and opening" % [animations])
	if problems.is_empty():
		problems.append_array(timeline_problems(scene, timeline))
	if problems.is_empty():
		problems.append_array(prop_titan_problems(scene))
	if problems.is_empty():
		problems.append_array(sound_problems(scene))
	check(problems.is_empty(), "test_structure_per_slide_29",
		"the controller, one camera, trigger, timeline (opening %.1f s, RESET); tree, tracks and prop Titan checked%s"
		% [timeline.get_animation("opening").length if timeline.has_animation("opening") else -1.0,
			"" if problems.is_empty() else "; " + "; ".join(problems)])
	scene.free()


## A full run: Cutscene, the cutscene camera current, the end, Gameplay, the ship camera current, Finished once, the
## belt shown and the city gone, the Titan at Arrival, the stage inert and nothing drawn or sounding; and the ship
## camera's first frame is the cutscene camera's last.
func test_flow() -> void:
	await start_intro()
	var in_cutscene := await wait_for_state(CUTSCENE)
	var camera_current: bool = cutscene_camera().current
	var timeline_before: float = probe.TimelinePosition(timeline())
	var frames_run := await run_to_gameplay()
	# From a second before the end to a second after it, on every frame: never two Titans drawn, one pilot in the player's.
	for i in FPS:
		await process_frame
		sample_titans()
	var end := ending()
	var gap := camera_gap(cutscene_camera_last, ship_camera_first)
	var camera_ok: bool = gap[0] <= POSITION_EPSILON and gap[1] <= ANGLE_EPSILON
	var player_pilots: int = player().find_children("Pilot", "Node3D", true, false).size()
	# The trigger is inert after the run: a layer-1 body entering it does not play the opening again.
	var body := add_body(LAYER_1)
	await move([body], trigger().global_position)
	await frames(10)
	var not_again: bool = game().State == GAMEPLAY and probe.Transitions.size() == 2
	body.free()
	check(in_cutscene and camera_current and timeline_before < 1.0 and end == WATCHED_ENDING and camera_ok
			and frames_run > 0 and titans_sampled > FPS and titans_both_drawn == 0 and player_pilots == 1 and not_again,
		"test_flow",
		("%d frames sampled around the end, two Titans drawn on %d of them, %d pilot in the player's Titan; a body in the "
		+ "trigger after the ending starts nothing (%s); "
		+ "Cutscene reached %s with the cutscene camera current %s at %.2f s; run over after %d frames; ending %s; "
		+ "the ship camera's first frame is %.3f mm and %.3f degrees from the cutscene camera's last")
		% [titans_sampled, titans_both_drawn, player_pilots, not_again, in_cutscene, camera_current, timeline_before,
			frames_run, end, gap[0] * 1000.0, gap[1]])
	await tear_down_intro()


## Counts the frame, and counts it again if the prop Titan and the player's Titan are both drawn on it.
func sample_titans() -> void:
	titans_sampled += 1
	var prop: Node3D = opening().get_node("Stage/Ship/Titan")
	if prop.is_visible_in_tree() and player().is_visible_in_tree():
		titans_both_drawn += 1


func test_trigger_plays_it() -> void:
	await start_intro(false)
	await frames(30)
	var idle: int = game().State
	var timeline_idle: bool = not timeline().is_playing()
	var nothing_inside: bool = trigger().get_overlapping_bodies().is_empty()
	var body := add_body(LAYER_1)
	await move([body], trigger().global_position)
	var on_entering: int = game().State
	var camera_current: bool = cutscene_camera().current
	var playing: bool = timeline().is_playing()
	press_skip()
	await frames(4)
	body.free()
	await frames(3)
	var end := ending()
	check(idle == GAMEPLAY and timeline_idle and nothing_inside and on_entering == CUTSCENE and camera_current and playing
			and end == WATCHED_ENDING, "test_trigger_plays_it",
		("PlayOnStart false: state %d, the timeline still and no body in the trigger (%s) before the body; on entering state %d, cutscene camera "
		+ "current %s, timeline playing %s; after a skip the ending %s")
		% [idle, nothing_inside, on_entering, camera_current, playing, end])
	await tear_down_intro()


## The timeline asks for the belt once, 4 s in; the city is shown before and the belt after.
func test_cue_heard_once() -> void:
	await start_intro()
	var before_cue: Array = []
	var after_cue: Array = []
	var seen_at := -1.0
	await wait_for_state(CUTSCENE)
	await jump_to(CUE_AT - 2.0) # the cue is the tail's: the 85 s before it are test_flow's
	for i in RUN_FRAMES:
		await process_frame
		var at: float = probe.TimelinePosition(timeline())
		if game().State != CUTSCENE:
			break
		if levels().Current == CITY:
			before_cue.append(at)
		else:
			if seen_at < 0.0:
				seen_at = at
			after_cue.append(levels().Current)
	var heard := cue_heard.duplicate()
	var end := ending()
	check(heard == [BELT] and not before_cue.is_empty() and absf(seen_at - CUE_AT) < 0.1
			and after_cue.all(func(level: StringName) -> bool: return level == BELT) and end == WATCHED_ENDING,
		"test_cue_heard_once",
		"the cue heard %s; the city shown until %.2f s, the belt from %.2f s (the key is at %.1f s); ending %s"
		% [heard, before_cue.back() if not before_cue.is_empty() else -1.0, seen_at, CUE_AT, end])
	await tear_down_intro()


## Skipped at 0.5 s, 2 s, 5 s (the cue has fired) and half a second before the end, each ends as a watched run does:
## the method keys never needed, because the ending is the state at the end of the timeline and the host's answer to
## Gameplay.
func test_skip_reaches_the_same_ending() -> void:
	var results := []
	var all_same := true
	for skip_at: float in [0.5, 2.0, 5.0, 40.0, roof - 0.5, roof + 5.0, STUB_LENGTH - 0.5]:
		await start_intro()
		await wait_for_state(CUTSCENE)
		if skip_at > 5.0: # the early ones are run through, the later ones jumped to (a run is real time: 100 s)
			await jump_to(skip_at)
		while probe.TimelinePosition(timeline()) < skip_at and game().State == CUTSCENE:
			await process_frame
		var skipped_at: float = probe.TimelinePosition(timeline())
		press_skip()
		await frames(5)
		var end := ending()
		var same: bool = end == WATCHED_ENDING
		all_same = all_same and same
		results.append("%.2f s: %s%s" % [skipped_at, "same" if same else "DIFFERENT", "" if same else " " + str(end)])
		await tear_down_intro()
	check(all_same, "test_skip_reaches_the_same_ending", "skipped at 0.5, 2, 5, 40 (run through to 5 s, jumped to the others), %.1f, %.1f and %.1f s: %s"
		% [roof - 0.5, roof + 5.0, STUB_LENGTH - 0.5, "; ".join(results)])


## The Titan takes no input before the ending, in the city before the run starts or during it, and flies after.
func test_input_only_after_the_ending() -> void:
	await start_intro(false)
	var start_at: Vector3 = player().global_position
	Input.action_press("move_forward")
	await frames(INPUT_FRAMES)
	var idle_moved: float = player().global_position.distance_to(start_at)
	var idle_hidden: bool = not player().visible
	Input.action_release("move_forward")
	await tear_down_intro()

	await start_intro()
	await wait_for_state(CUTSCENE)
	start_at = player().global_position
	Input.action_press("move_forward")
	await frames(INPUT_FRAMES)
	var during_moved: float = player().global_position.distance_to(start_at)
	press_skip()
	await frames(4)
	var arrival: Transform3D = arrival_marker().global_transform
	await frames(INPUT_FRAMES)
	var along: float = (player().global_position - arrival.origin).dot(-arrival.basis.z)
	Input.action_release("move_forward")
	await tear_down_intro()
	check(idle_moved == 0.0 and idle_hidden and during_moved == 0.0 and along >= MOVED_AT_LEAST,
		"test_input_only_after_the_ending",
		("move_forward held %d frames: before the run the Titan moved %.3f m (hidden %s), during it %.3f m; "
		+ "after the ending it went %.2f m along its nose") % [INPUT_FRAMES, idle_moved, idle_hidden, during_moved, along])


## One 0.5 s frame across the cue, in the warp: the timeline and the warp both take it whole, so when the timeline ends
## the warp is gone and the belt is shown, as after a run of ordinary frames.
func test_warp_and_timeline_agree_after_a_stall() -> void:
	await start_intro()
	await wait_for_state(CUTSCENE)
	await jump_to(CUE_AT - 2.0) # the stall is at the cue: the run before it is test_flow's
	while probe.TimelinePosition(timeline()) < CUE_AT - 0.2 and game().State == CUTSCENE:
		await process_frame
	var before: float = probe.TimelinePosition(timeline())
	var warp_playing_before: bool = warp_tunnel().is_playing()
	# The scale is read at a frame's start: the next frame takes 0.5 s, and the frame after it has taken it by its start.
	Engine.time_scale = 0.5 * FPS
	await process_frame
	Engine.time_scale = 1.0
	await process_frame
	var after: float = probe.TimelinePosition(timeline())
	var level_after_stall: StringName = levels().Current
	var end_frames := await run_to_gameplay()
	var warp_gone: bool = not warp_tunnel().is_playing() and not warp_tunnel().visible
	await frames(4)
	var end := ending()
	check(warp_playing_before and after - before > 0.4 and level_after_stall == BELT and warp_gone
			and end == WATCHED_ENDING, "test_warp_and_timeline_agree_after_a_stall",
		("the warp playing %s at %.2f s; one frame took the timeline to %.2f s and the level to %s; at the end the warp "
		+ "gone %s after %d frames; ending %s") % [warp_playing_before, before, after, level_after_stall, warp_gone,
			end_frames, end])
	await tear_down_intro()


## Freed mid-run: Gameplay and no error. A second Play during a run changes nothing, the timeline keeps its place and
## the state has one Cutscene in it.
func test_freed_mid_run_and_double_play() -> void:
	await start_intro()
	await wait_for_state(CUTSCENE)
	await seconds(2.0)
	var before: float = probe.TimelinePosition(timeline())
	intro.Play()
	intro.Play()
	await process_frame
	var after: float = probe.TimelinePosition(timeline())
	var transitions: Array = probe.Transitions.duplicate()
	await seconds(1.0)
	var later: float = probe.TimelinePosition(timeline())
	intro.free()
	var state: int = game().State
	var after_free: Array = probe.Transitions.duplicate()
	await frames(3)
	probe.Unwatch()
	check(after >= before and after - before < 0.1 and later > after and transitions == ["Gameplay>Cutscene"]
			and state == GAMEPLAY and after_free == ["Gameplay>Cutscene", "Cutscene>Gameplay"],
		"test_freed_mid_run_and_double_play",
		("two Plays at %.2f s left the timeline at %.2f s, then %.2f s a second later; transitions %s; "
		+ "after freeing the intro mid-run: state %d, transitions %s") % [before, after, later, transitions, state,
			after_free])


## From the frame before the cue to ninety frames after the hand-over, no frame takes over 33 ms, on a window.
func test_no_slow_frame_at_the_swap() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP  test_no_slow_frame_at_the_swap  (needs a window: run it without --headless)")
		reported.append("test_no_slow_frame_at_the_swap")
		return
	await start_intro()
	await wait_for_state(CUTSCENE)
	while probe.TimelinePosition(timeline()) < CUE_AT - 0.1 and game().State == CUTSCENE:
		await process_frame
	var slowest := 0.0
	var slowest_at := 0.0
	var counted := 0
	var after_handover := 0
	var last := Time.get_ticks_usec()
	while after_handover < FRAMES_AFTER_HANDOVER and counted < RUN_FRAMES:
		await process_frame
		var now := Time.get_ticks_usec()
		var took := (now - last) / 1000.0
		last = now
		counted += 1
		if took > slowest:
			slowest = took
			slowest_at = probe.TimelinePosition(timeline())
		if game().State == GAMEPLAY:
			after_handover += 1
	await tear_down_intro()
	check(slowest <= SLOWEST_FRAME_MS and after_handover == FRAMES_AFTER_HANDOVER, "test_no_slow_frame_at_the_swap",
		("%d frames from 0.1 s before the cue to %d after the hand-over: the slowest took %.1f ms at timeline %.2f s "
		+ "(limit %.0f ms); %s at %s") % [counted, FRAMES_AFTER_HANDOVER, slowest, slowest_at, SLOWEST_FRAME_MS,
			DisplayServer.get_name(), DisplayServer.window_get_size()])


## The warm-up (scripts/cutscenes/OpeningWarmup.cs) runs before the opening and takes its quads and its viewport with
## it: a few frames after the start, with the opening not playing, the camera holds no quad, the host holds no warm-up,
## the scene holds its own SubViewport only (the warp's), and the stage it copied is as it was, hidden and inert.
func test_warmup_leaves_nothing_behind() -> void:
	await start_intro(false)
	await frames(10)
	var warmups := intro.get_children().filter(func(child: Node) -> bool:
		return child.get_script() != null and child.get_script().resource_path.ends_with("OpeningWarmup.cs"))
	var quads := cutscene_camera().get_child_count()
	var viewports := intro.find_children("*", "SubViewport", true, false).size()
	var cutscene_untouched: bool = game().State == GAMEPLAY and not stage().visible 		and stage().process_mode == Node.PROCESS_MODE_DISABLED and not timeline().is_playing()
	check(warmups.is_empty() and quads == 0 and viewports == 1 and cutscene_untouched,
		"test_warmup_leaves_nothing_behind",
		("10 frames after the start: %d warm-ups left in the host, %d nodes on the camera, %d SubViewports in the host "
		+ "(the warp's one), stage and timeline untouched %s") % [warmups.size(), quads, viewports, cutscene_untouched])
	await tear_down_intro()


## Arrival, as the opening scene holds it: where it is and which way it looks, that no rock is within 12 m of it for the
## first 30 s the belt turns, that the 80 m ahead are clear, and that rocks fill the view.
func test_arrival_has_room_among_the_rocks() -> void:
	var scene: Node = load(OPENING).instantiate()
	var arrival: Marker3D = scene.get_node("Arrival")
	var at: Vector3 = arrival.position
	var look: Vector3 = -arrival.transform.basis.z
	var yaw := rad_to_deg(arrival.rotation.y)
	var rocks := belt_rocks()
	var nearest := INF
	var lane := INF
	for turned_for: float in CHECKED_BELT_SECONDS:
		var turn := Basis(Vector3.UP, TAU * BELT_LAPS_PER_HOUR * turned_for / 3600.0)
		for rock in rocks:
			var centre: Vector3 = turn * rock[0]
			nearest = minf(nearest, at.distance_to(centre) - rock[1])
			var along := clampf((centre - at).dot(look), 0.0, LANE_LENGTH)
			lane = minf(lane, (centre - (at + look * along)).length() - rock[1])
	var in_cone := 0
	for rock in rocks:
		var to: Vector3 = rock[0] - at
		var gap: float = to.length() - rock[1]
		if gap > 0.0 and gap <= CONE_RANGE and to.normalized().dot(look) > cos(deg_to_rad(CONE_HALF_ANGLE_DEGREES)):
			in_cone += 1
	var lane_end := at + look * LANE_LENGTH
	var inside_wall := Vector2(lane_end.x, lane_end.z).length() < LANE_END_INSIDE and \
		Vector2(at.x, at.z).length() < WALL_INNER_FACE
	check(at.distance_to(ARRIVAL_AT) < ARRIVAL_EPSILON and absf(yaw - ARRIVAL_YAW_DEGREES) < ARRIVAL_EPSILON
			and arrival.rotation.x == 0.0 and arrival.rotation.z == 0.0
			and nearest >= PINNED_NEAREST_ROCK and nearest >= NEAREST_ROCK_AT_LEAST
			and lane >= PINNED_LANE_CLEARANCE and in_cone >= PINNED_ROCKS_IN_CONE and inside_wall,
		"test_arrival_has_room_among_the_rocks",
		("Arrival at %s looking %s (yaw %.2f degrees); %d rocks; nearest rock surface %.2f m over the belt's first 30 s "
		+ "(at least %.0f), the 80 m lane clear by %.2f m (pinned %.1f), %d rocks within %.0f m in a 70 degree cone "
		+ "(pinned %d), the lane inside the wall %s") % [at, look, yaw, rocks.size(), nearest,
			NEAREST_ROCK_AT_LEAST, lane, PINNED_LANE_CLEARANCE, in_cone, CONE_RANGE, PINNED_ROCKS_IN_CONE, inside_wall])
	scene.free()


## The pad's deck top stands above every step of the Oublix roof under its disc, and the pad is where the findings put it.
func test_pad_deck_clears_the_roof() -> void:
	var scene: Node = load(OPENING).instantiate()
	var pad: Node3D = scene.get_node("Stage/City/RoofPad")
	var pad_at: Vector3 = pad.position
	var city_scene: Node = load("res://neon_city.tscn").instantiate()
	var buildings: Node3D = city_scene.get_node("Buildings")
	var oublix: Node3D = city_scene.get_node("Buildings/OublixArchive")
	var highest := -INF
	var samples := 0
	var places := PackedVector3Array()
	for mesh: MeshInstance3D in oublix.find_children("*", "MeshInstance3D", true, false):
		var faces := mesh.mesh.get_faces()
		var to_city := oublix.transform * oublix.global_transform.affine_inverse() * mesh.global_transform \
			if false else oublix.transform * relative_to(oublix, mesh)
		for i in range(0, faces.size(), 3):
			places = PackedVector3Array([to_city * faces[i], to_city * faces[i + 1], to_city * faces[i + 2]])
			var top := roof_height_under_disc(places, pad_at)
			if top > -INF:
				samples += 1
				highest = maxf(highest, top)
	check(pad_at.is_equal_approx(PAD_AT) and samples > 0 and highest + ROOF_MARGIN <= pad_at.y,
		"test_pad_deck_clears_the_roof",
		("the pad at %s; the roof's highest point under its %.1f m disc %.2f m (from %d triangles), so the deck top is %.2f "
		+ "m above it (needs %.1f)") % [pad_at, DECK_RADIUS, highest, samples, pad_at.y - highest, ROOF_MARGIN])
	city_scene.free()
	scene.free()


# ---------------------------------------------------------------------------------------------------------- the scene

## Each tree node's type and script, as the spec's tree has them.
func node_types_problems(scene: Node) -> Array:
	var problems := []
	var expected := {
		"Stage": "Node3D", "Stage/City": "Node3D", "Stage/Ship": "Node3D", "Arrival": "Marker3D", "Camera": "Camera3D",
		"Overlay": "CanvasLayer", "Subtitles": "CanvasLayer", "Warp": "CanvasLayer", "LevelCue": "Node",
		"Sound": "Node", "Trigger": "Area3D", "Timeline": "AnimationPlayer",
	}
	for path in expected:
		if not scene.get_node(path).is_class(expected[path]):
			problems.append("%s is not a %s" % [path, expected[path]])
	for path in ["Camera", "Overlay", "Subtitles", "LevelCue"]:
		var script: Script = scene.get_node(path).get_script()
		var wanted: String = {"Camera": "CutsceneCamera.cs", "Overlay": "CinemaOverlay.cs", "Subtitles": "Subtitles.cs",
			"LevelCue": "LevelCue.cs"}[path]
		if script == null or not script.resource_path.ends_with(wanted):
			problems.append("%s does not run %s" % [path, wanted])
	if scene.get_node("Warp/WarpView").get_script().resource_path != "res://assets/space/warp/warp_view.gd":
		problems.append("Warp/WarpView is not the warp view")
	return problems


## RESET holds the idle values, which are the scene's saved ones: the stage hidden and inert, the overlay clear, no
## subtitle, the warp hidden. Every track's path resolves to a node and a property; the stub's keys are where the brief
## has them; the property and method track types are in use.
func timeline_problems(scene: Node, timeline: AnimationPlayer) -> Array:
	var problems := []
	var reset := timeline.get_animation("RESET")
	var opening := timeline.get_animation("opening")
	var saved := {
		"Stage:visible": false, "Stage:process_mode": Node.PROCESS_MODE_DISABLED, "Warp:visible": false,
		"Overlay:Fade": 0.0, "Overlay:Letterbox": 0.0, "Subtitles:Line": "", "Subtitles:Speaker": "",
	}
	for path in saved:
		var track := reset.find_track(NodePath(path), Animation.TYPE_VALUE)
		var value: Variant = scene.get_node(String(NodePath(path).get_concatenated_names())).get(
			NodePath(path).get_concatenated_subnames())
		if track < 0:
			problems.append("RESET has no track for " + path)
		elif reset.track_get_key_value(track, 0) != saved[path] or value != saved[path]:
			problems.append("%s is %s in RESET and %s in the scene, not %s" % [path,
				reset.track_get_key_value(track, 0), value, saved[path]])
	if scene.get_node("Overlay").Flash.a != 0.0:
		problems.append("the overlay's flash is not clear")
	for animation in [reset, opening]:
		for track in animation.get_track_count():
			var path: NodePath = animation.track_get_path(track)
			var node := scene.get_node_or_null(NodePath(String(path.get_concatenated_names())))
			if node == null:
				problems.append("%s: no node for the path %s" % [animation.resource_name, path])
			elif animation.track_get_type(track) == Animation.TYPE_VALUE and path.get_subname_count() > 0 \
					and node.get(path.get_concatenated_subnames()) == null:
				problems.append("%s: no property for the path %s" % [animation.resource_name, path])
			elif animation.track_get_type(track) == Animation.TYPE_METHOD:
				for key in animation.track_get_key_count(track):
					if not node.has_method(animation.method_track_get_name(track, key)):
						problems.append("%s: no method %s on %s" % [animation.resource_name,
							animation.method_track_get_name(track, key), path])
	for type in TRACK_TYPES:
		var used := false
		for track in opening.get_track_count():
			used = used or opening.track_get_type(track) == type
		if not used:
			problems.append("opening has no track of type %d" % type)
	if not is_equal_approx(opening.length, STUB_LENGTH):
		problems.append("opening is %.2f s, not %.1f" % [opening.length, STUB_LENGTH])
	problems.append_array(stub_key_problems(opening))
	return problems


## The stub's keys, which are its whole content: stage on at 0 and off at the end, warp shown and played at 1.0, the
## level cue at 4.0, the warp hidden at 10.2, the prop Titan at Arrival and the camera at its PilotView from 4.0.
func stub_key_problems(opening: Animation) -> Array:
	var problems := []
	if not key_is(opening, "Stage:visible", 0.0, true) or not key_is(opening, "Stage:visible", STUB_LENGTH, false):
		problems.append("the stage is not keyed on at 0 and off at the end")
	if not key_is(opening, "Stage:process_mode", 0.0, Node.PROCESS_MODE_INHERIT) \
			or not key_is(opening, "Stage:process_mode", STUB_LENGTH, Node.PROCESS_MODE_DISABLED):
		problems.append("the stage's processing is not keyed on at 0 and off at the end")
	if not key_is(opening, "Warp:visible", WARP_AT, true) or not key_is(opening, "Warp:visible", WARP_OFF_AT, false):
		problems.append("the warp is not shown at %.1f and hidden at %.1f" % [WARP_AT, WARP_OFF_AT])
	if absf((WARP_OFF_AT - WARP_AT) - WarpTimeline.new().total()) > 0.001 or absf(WarpTimeline.new().total() - WARP_LENGTH) > 0.001:
		problems.append("the warp's keys are %.2f s apart but WarpTimeline.total() is %.2f" % [WARP_OFF_AT - WARP_AT,
			WarpTimeline.new().total()])
	if not key_is(opening, "Stage/City:visible", 0.0, true) or not key_is(opening, "Stage/City:visible", CUE_AT, false):
		problems.append("the city is not keyed shown at 0 and hidden at %.1f" % CUE_AT)
	var play := opening.find_track(^"Warp/WarpView/Viewport/WarpTunnel", Animation.TYPE_METHOD)
	if play < 0 or opening.track_get_key_count(play) != 1 or opening.method_track_get_name(play, 0) != &"play" \
			or not is_equal_approx(opening.track_get_key_time(play, 0), WARP_AT):
		problems.append("WarpView's warp.play() is not keyed once at %.1f" % WARP_AT)
	var cue := opening.find_track(^"LevelCue", Animation.TYPE_METHOD)
	if cue < 0 or opening.track_get_key_count(cue) != 1 or opening.method_track_get_name(cue, 0) != &"Request" \
			or opening.method_track_get_params(cue, 0) != [&"belt"] \
			or not is_equal_approx(opening.track_get_key_time(cue, 0), CUE_AT):
		problems.append("LevelCue.Request(belt) is not keyed once at %.1f" % CUE_AT)
	for property in ["Camera:Eye", "Camera:Target", "Stage/Ship:position", "Stage/Ship:rotation"]:
		var track := opening.find_track(NodePath(property), Animation.TYPE_VALUE)
		var keyed_at_cue := false
		for key in (opening.track_get_key_count(track) if track >= 0 else 0):
			keyed_at_cue = keyed_at_cue or is_equal_approx(opening.track_get_key_time(track, key), CUE_AT)
		if not keyed_at_cue:
			problems.append("%s is not keyed at %.1f" % [property, CUE_AT])
	return problems


func key_is(animation: Animation, path: String, time: float, value: Variant) -> bool:
	var track := animation.find_track(NodePath(path), Animation.TYPE_VALUE)
	if track < 0:
		return false
	for key in animation.track_get_key_count(track):
		if is_equal_approx(animation.track_get_key_time(track, key), time):
			return animation.track_get_key_value(track, key) == value
	return false


## The prop Titan is the model and one seated pilot: no flight, no camera rig, nothing that registers with the
## CameraManager, no body; the pilot's meshes are on render layer 20, which the cutscene camera leaves out at the pilot's
## view; and the Titan's own animation player is there for the timeline to play.
func prop_titan_problems(scene: Node) -> Array:
	var problems := []
	var titan: Node3D = scene.get_node("Stage/Ship/Titan")
	if titan is CollisionObject3D or titan.find_children("*", "CollisionObject3D", true, false).size() > 0:
		problems.append("the prop Titan has a physics body")
	if titan.get_script() != null:
		problems.append("the prop Titan runs a script")
	if titan.has_node("CameraRig") or not scene.get_node("Stage").find_children("*", "Camera3D", true, false).is_empty():
		problems.append("a camera is in the stage")
	if not titan.has_node("PilotView") or not titan.has_node("AnimationPlayer"):
		problems.append("the prop Titan has no PilotView or no AnimationPlayer")
	if scene.get_node("Stage/Ship").find_children("Pilot", "Node3D", true, false).size() != 1:
		problems.append("the ship does not hold exactly one pilot")
	var layer_20 := 1 << 19
	for mesh: MeshInstance3D in titan.get_node("Pilot").find_children("*", "MeshInstance3D", true, false):
		if mesh.layers != layer_20:
			problems.append("%s is on layers %d, not layer 20 only" % [mesh.name, mesh.layers])
	var cut_mask: int = 0
	var timeline: AnimationPlayer = scene.get_node("Timeline")
	var track := timeline.get_animation("opening").find_track(^"Camera:cull_mask", Animation.TYPE_VALUE)
	if track < 0:
		problems.append("the camera's cull_mask is not keyed for the pilot's view")
	else:
		cut_mask = int(timeline.get_animation("opening").track_get_key_value(track, 0))
		var at_time := timeline.get_animation("opening").track_get_key_time(track, 0)
		if (cut_mask & layer_20) != 0 or not is_equal_approx(at_time, CUE_AT):
			problems.append("the camera still draws layer 20 at the pilot's view from %.1f s" % at_time)
	return problems


## The Sound players: each with a stream, on SFX, none playing.
func sound_problems(scene: Node) -> Array:
	var problems := []
	var players := scene.get_node("Sound").get_children()
	if players.size() < 13:
		problems.append("only %d sound players" % players.size())
	for player in players:
		if not player is AudioStreamPlayer or player.stream == null or player.bus != &"SFX" or player.playing \
				or player.autoplay:
			problems.append("Sound/%s is not a silent SFX player with a stream" % player.name)
	return problems


# ---------------------------------------------------------------------------------------------------------- the run

## A fresh intro (PlayOnStart as given) in the tree, watched: the game state through the probe, Finished and the cue
## counted. Its first frame has been processed when this returns.
func start_intro(play_on_start := true) -> void:
	var gameplay_camera_before := root.get_viewport().get_camera_3d()
	intro = load(INTRO).instantiate()
	intro.PlayOnStart = play_on_start
	finished = []
	cue_heard = []
	cutscene_camera_last = Transform3D()
	ship_camera_first = Transform3D()
	titans_sampled = 0
	titans_both_drawn = 0
	probe = load(PROBE).new()
	probe.Watch()
	root.add_child(intro)
	city = levels().get_child(0)
	opening().connect("Finished", func() -> void: finished.append(true))
	opening().get_node("LevelCue").connect("Requested", func(level: StringName) -> void: cue_heard.append(level))
	await process_frame


func tear_down_intro() -> void:
	probe.Unwatch()
	if is_instance_valid(intro):
		intro.free()
	game().SetState(GAMEPLAY)
	await process_frame


## Waits for the game state to become the given one: up to a few seconds of frames, since the opening starts after the
## first drawn frame and the warm-up. True when it did.
func wait_for_state(state: int) -> bool:
	for i in 300:
		if game().State == state:
			return true
		await process_frame
	return false


## Moves the timeline to `at` s by a seek (twice, as the actors' own players take a position from the second), for the tests of the tail, which a run of 85 s would only delay.
func jump_to(at: float) -> void:
	timeline().seek(at, true)
	timeline().seek(at, true)
	await process_frame


## Steps frames until the hand-over, noting the cutscene camera's transform while the state is Cutscene and the ship
## camera's on the first frame after. Returns the frames it took, 0 if the run never ended.
func run_to_gameplay() -> int:
	for i in RUN_FRAMES:
		if game().State == CUTSCENE:
			cutscene_camera_last = cutscene_camera().global_transform
			if probe.TimelinePosition(timeline()) >= STUB_LENGTH - 1.0:
				sample_titans()
		elif game().State == GAMEPLAY and not probe.Transitions.is_empty():
			ship_camera_first = ship_camera().global_transform
			sample_titans()
			return i
		await process_frame
	return 0


## What a run leaves behind, to compare with WATCHED_ENDING.
func ending() -> Dictionary:
	var arrival := arrival_marker().global_transform
	var at := player().global_transform
	var overlay: Node = opening().get_node("Overlay")
	var sounds_playing := opening().get_node("Sound").get_children().filter(func(player: AudioStreamPlayer) -> bool:
		return player.playing)
	return {
		"state": game().State,
		"transitions": probe.Transitions.duplicate(),
		"Finished": finished.size(),
		"ship camera current": ship_camera().current and not cutscene_camera().current,
		"level": levels().Current,
		"city freed": not is_instance_valid(city),
		"player at Arrival": at.origin.distance_to(arrival.origin) <= POSITION_EPSILON \
			and rad_to_deg(at.basis.get_rotation_quaternion().angle_to(arrival.basis.get_rotation_quaternion())) <= ANGLE_EPSILON,
		"player shown": player().visible,
		"player in the game": player().process_mode != Node.PROCESS_MODE_DISABLED and player().collision_layer != 0
			and player().collision_mask != 0,
		"stage hidden": not stage().visible,
		"stage inert": stage().process_mode == Node.PROCESS_MODE_DISABLED,
		"overlay clear": overlay.Fade == 0.0 and overlay.Letterbox == 0.0 and overlay.Flash.a == 0.0,
		"no subtitle": opening().get_node("Subtitles").Line == "",
		"warp hidden": not opening().get_node("Warp").visible,
		"trigger inert": not trigger().monitoring,
		"warp tunnel gone": not warp_tunnel().is_playing() and not warp_tunnel().visible,
		"warp viewport still": warp_tunnel().get_viewport().render_target_update_mode != SubViewport.UPDATE_ALWAYS,
		"no sound playing": sounds_playing.is_empty(),
	}


## Position distance in metres and the angle in degrees between two transforms.
func camera_gap(a: Transform3D, b: Transform3D) -> Array:
	return [a.origin.distance_to(b.origin),
		rad_to_deg(a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))]


# ----------------------------------------------------------------------------------------------------- helpers

func game() -> Node:
	return root.get_node("GameManager")


func levels() -> Node:
	return intro.get_node("Levels")


func opening() -> Node:
	return intro.get_node("Opening")


func timeline() -> AnimationPlayer:
	return opening().get_node("Timeline")


func stage() -> Node3D:
	return opening().get_node("Stage")


func trigger() -> Area3D:
	return opening().get_node("Trigger")


func arrival_marker() -> Marker3D:
	return opening().get_node("Arrival")


func cutscene_camera() -> Camera3D:
	return opening().get_node("Camera")


func warp_tunnel() -> Node:
	return opening().get_node("Warp/WarpView/Viewport/WarpTunnel")


func player() -> Node3D:
	return intro.get_node("Player")


func ship_camera() -> Camera3D:
	return player().get_node("CameraRig/SpringArm3D/Camera3D")


func seconds(duration: float) -> void:
	await frames(roundi(duration * FPS))


func frames(count: int) -> void:
	for i in count:
		await process_frame


## Enter, through Input as a key press comes: Input hands it to _UnhandledInput at the next frame's start.
func press_skip() -> void:
	var skip := InputEventAction.new()
	skip.action = &"skip_cinematic"
	skip.pressed = true
	Input.parse_input_event(skip)


## A body on layer 1 waiting at FAR, outside the trigger.
func add_body(layers: int) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = layers
	body.position = FAR
	var sphere := SphereShape3D.new()
	sphere.radius = BODY_RADIUS
	var shape := CollisionShape3D.new()
	shape.shape = sphere
	body.add_child(shape)
	root.add_child(body)
	return body


## Puts the bodies there as a physics step starts, then waits the two steps the trigger takes to report them.
func move(bodies: Array, to: Vector3) -> void:
	await physics_frame
	for body: CharacterBody3D in bodies:
		body.global_position = to
	await physics_frame
	await physics_frame


## The belt's rocks as [centre, radius] pairs, at the belt's rest angle: a rock's centre is its instance's origin, its
## radius the mesh's farthest vertex times the instance's scale, plus the bob of a spinning rock. Read from the
## MultiMeshes' buffers, which a headless run keeps (get_instance_transform it does not).
func belt_rocks() -> Array:
	var belt: Node3D = load("res://assets/space/belt/asteroid_belt.tscn").instantiate()
	var rocks := []
	for drawn: MultiMeshInstance3D in belt.get_node("Rocks").find_children("*", "MultiMeshInstance3D", true, false):
		var multimesh := drawn.multimesh
		var reach := 0.0
		for point in multimesh.mesh.get_faces():
			reach = maxf(reach, point.length())
		var buffer := multimesh.buffer
		for i in multimesh.instance_count:
			var o := i * ROCK_STRIDE
			var scale := Vector3(buffer[o], buffer[o + 4], buffer[o + 8]).length()
			var spins := buffer[o + 19] != 0.0
			rocks.append([Vector3(buffer[o + 3], buffer[o + 7], buffer[o + 11]),
				reach * scale + (ROCK_BOB if spins else 0.0)])
	belt.free()
	return rocks


## The transform of `node` in `ancestor`'s own frame.
func relative_to(ancestor: Node3D, node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var step: Node = node
	while step != ancestor and step is Node3D:
		result = (step as Node3D).transform * result
		step = step.get_parent()
	return result


## The highest point of an upward-facing triangle over any grid point of the pad's deck disc, in metres, -INF where no
## grid point is under it.
func roof_height_under_disc(corners: PackedVector3Array, pad_at: Vector3) -> float:
	var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	if normal.y < 0.3:
		return -INF
	var highest := -INF
	var steps := int(DECK_RADIUS / ROOF_GRID)
	for ix in range(-steps, steps + 1):
		for iz in range(-steps, steps + 1):
			var x := pad_at.x + ix * ROOF_GRID
			var z := pad_at.z + iz * ROOF_GRID
			if Vector2(x - pad_at.x, z - pad_at.z).length() > DECK_RADIUS:
				continue
			var weights := barycentric(Vector2(x, z), Vector2(corners[0].x, corners[0].z),
				Vector2(corners[1].x, corners[1].z), Vector2(corners[2].x, corners[2].z))
			if weights.x >= 0.0 and weights.y >= 0.0 and weights.z >= 0.0:
				highest = maxf(highest, weights.x * corners[0].y + weights.y * corners[1].y + weights.z * corners[2].y)
	return highest


func barycentric(point: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	var v0 := b - a
	var v1 := c - a
	var v2 := point - a
	var denominator := v0.x * v1.y - v1.x * v0.y
	if absf(denominator) < 1e-9:
		return Vector3(-1, -1, -1)
	var v := (v2.x * v1.y - v1.x * v2.y) / denominator
	var w := (v0.x * v2.y - v2.x * v0.y) / denominator
	return Vector3(1.0 - v - w, v, w)


## The cars the host names (intro.tscn's HiddenInTheCity) are hidden and still in the level called "city", found by that
## name and not as the first child of Levels: with another level shown first, or the order of the children changed, the
## right cars are still the ones hidden; and the cars it does not name are left driving.
func test_the_cars_named_are_hidden_in_the_city() -> void:
	await start_intro(false)
	var named: Array = intro.HiddenInTheCity
	var by_name: Node = levels().Instance(&"city")
	var hidden := 0
	var wrong := []
	for path: NodePath in named:
		var car: Node3D = by_name.get_node_or_null(path) if by_name != null else null
		if car == null or car.visible or car.process_mode != Node.PROCESS_MODE_DISABLED:
			wrong.append(String(path))
		else:
			hidden += 1
	var others_driving := 0
	var others := 0
	if by_name != null:
		for car: Node3D in by_name.get_node("Traffic").get_children():
			if named.has(NodePath("Traffic/" + String(car.name))):
				continue
			others += 1
			if car.visible and car.process_mode != Node.PROCESS_MODE_DISABLED:
				others_driving += 1
	# a city that is not the first child: the host still finds it by its name (the level shown is whichever it is)
	var found_by_name: bool = by_name != null and by_name == city and by_name.name == city.name
	check(by_name != null and found_by_name and wrong.is_empty() and hidden == named.size() and named.size() > 0 and others > 0 and others_driving == others,
		"test_the_cars_named_are_hidden_in_the_city",
		"levels().Instance(\"city\") is the city: %s; of the %d cars named, %d are hidden and disabled (not: %s); of the %d the host does not name, %d are shown and driving"
		% [found_by_name, named.size(), hidden, str(wrong), others, others_driving])
	await tear_down_intro()
