extends SceneTree
## Tests of the checkpoint routes that move the vehicles and people of the city (scripts/routes):
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --headless --path . --fixed-fps 240 -s tests/route_test.gd
## --fixed-fps 240 is required: the checks measure speeds from where the followers stand frame by frame, which shows
## their own speed only when the frames are all one length. Real frames are not, on a busy machine.
## Each test builds a tiny scene in code, lets it play sped up, and checks what a camera would see.
## Prints one line per check and quits with 1 if one fails.

const FOLLOWER := "res://scripts/routes/CheckpointFollower.cs"
const VEHICLE := "res://scripts/routes/VehicleRoute.cs"
const NPC := "res://scripts/routes/NpcRoute.cs"
const GARBAGE_METER := "res://tests/GarbageMeter.cs"
const SPEED_UP := 8.0
const TIMING_SPEED_UP := 2.0 # checks of durations need short frames
const FPS := 240 # the --fixed-fps the tests run at: frames of 1/30 s of game time at SPEED_UP, 1/120 s at TIMING_SPEED_UP
# CheckpointFollower.RouteEndMode
const LOOP := 0
const PING_PONG := 1
const RESTART := 2
const STOP := 3
const ON_MARKER := 0.001 # metres: closer than this, the follower stands on the marker
const STILL := 0.0001 # m/s: slower than this between two frames, the follower stands still
## Where each stand-in clip puts the bone of the stand-in skeleton (see npc_body): far apart, so a blend shows.
const CLIP_POSE := {"Idle": 0.0, "Walk": 20.0, "Work": 10.0, "Talk": 30.0}
const WINDOW := Vector2i(1152, 648) # the game's window (project.godot)
const FOV := 75.0 # a Camera3D's default vertical field of view (degrees)

var failed := false
var output := OutputLog.new()


## Turns the camera round in its own _process, after every node of a lower process priority: as a camera controller or a
## cutscene player placed late in the scene would.
class LateCameraCut extends Node:
	var camera: Camera3D
	var turn_round := false
	var turned := false

	func _init() -> void:
		process_priority = 1 << 30

	func _process(_delta: float) -> void:
		if turn_round:
			camera.global_transform = Transform3D(Basis(Vector3.UP, PI), camera.global_position)
			turn_round = false
			turned = true


## Counts the changes of its place a node sees: each one of its parent's too.
class TransformWatcher extends Node3D:
	var changes := 0

	func _init() -> void:
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			changes += 1


## What Godot prints as errors and warnings: what a designer reads in the Output panel.
class OutputLog extends Logger:
	var errors: Array[String] = []
	var warnings: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		var text := code if rationale == "" else "%s: %s" % [code, rationale]
		if error_type == ERROR_TYPE_WARNING:
			warnings.append(text)
		else:
			errors.append(text)

	func clear() -> void:
		errors.clear()
		warnings.clear()


func _initialize() -> void:
	OS.add_logger(output)
	if not await runs_at_fixed_fps():
		quit(1)
		return
	await set_speed_up(SPEED_UP)
	# Headless, the window is 64 px: the people's size on screen would not be the game's. (Set before the first frame,
	# the window's own start would undo it.)
	root.size = WINDOW
	await test_stop_mode_stays_on_the_last_marker()
	await test_loop_comes_back_after_one_lap_without_stopping()
	await test_loop_closed_by_repeating_the_first_marker()
	await test_ping_pong_comes_back_to_the_first_marker()
	await test_restart_jumps_from_the_last_marker_to_the_first()
	await test_waits_last_as_long_as_set()
	await test_start_checkpoint_offset_and_delay()
	await test_people_starting_on_a_stop_act_there_first()
	await test_one_spot_routes_stay_and_act()
	await test_empty_and_missing_checkpoints()
	await test_stops_exactly_on_a_corner_marker()
	await test_corners_slow_down_to_the_grip_and_stay_rounded()
	await test_vehicles_face_where_they_go_and_pitch_on_slopes()
	await test_npcs_face_with_their_front_and_stay_upright()
	await test_yaw_and_height_offsets()
	await test_face_marker_when_stopped()
	await test_follow_distance_keeps_the_gap_behind_a_stop()
	await test_followers_with_other_corners_keep_the_gap()
	await test_followers_keep_the_gap_across_the_start_of_a_loop()
	await test_queued_followers_stand_still()
	await test_ping_pong_warns_of_a_second_follower()
	await test_npc_walks_works_and_idles()
	await test_npcs_go_from_their_action_straight_to_walking()
	await test_followers_stop_at_every_stop_whatever_the_frame_length()
	await test_followers_reach_a_far_stop_with_very_short_frames()
	await test_npcs_never_idle_between_walking_and_their_action()
	await test_npcs_start_their_clip_at_their_phase()
	await test_npcs_keep_clip_time_whatever_the_frames()
	await test_npc_with_no_walk_speed_still_walks()
	await test_npcs_blend_from_clip_to_clip_for_their_blend_time()
	await test_npcs_stand_up_before_they_turn_out_of_a_stop()
	await test_far_npcs_animate_at_their_far_rate()
	await test_far_npcs_update_on_different_frames()
	await test_far_npcs_seen_large_animate_every_frame()
	await test_far_npcs_in_a_large_window_animate_every_frame()
	await test_off_screen_npcs_hold_their_pose_until_seen()
	await test_npcs_seen_after_a_late_camera_cut_show_their_pose_at_once()
	await test_npcs_partly_in_view_animate()
	await test_npcs_just_out_of_view_animate_within_their_margin()
	await test_npcs_in_two_viewports_follow_their_own_camera()
	await test_one_animation_player_is_driven_by_one_npc()
	await test_npcs_play_a_one_shot_action_again()
	await test_npcs_hand_back_an_animation_player_they_leave()
	await test_npcs_make_no_garbage_frame_after_frame()
	await test_people_standing_still_are_not_moved_again()
	await test_npcs_queue_close_and_walk_side_by_side()
	await test_engine_power_only_on_models_that_use_it()
	await test_vehicles_bank_into_turns()
	await test_bank_smoothing_sets_how_fast_the_lean_follows()
	await test_vehicles_given_one_hover_phase_bob_in_step()
	await test_playing_off_freezes_the_follower()
	await test_route_settings_changed_in_play_wait_for_the_next_run()
	await test_marker_freed_in_play_is_passed_without_error()
	await test_npc_settings_survive_saving()
	await test_followers_warn_of_setting_mistakes()
	Engine.time_scale = 1.0
	OS.remove_logger(output)
	quit(1 if failed else 0)


func test_stop_mode_stays_on_the_last_marker() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(10, 0, 0), Vector3(10, 0, 10)])
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "Speed": 6.0, "CornerRadius": 2.0})
	var frames := await record([car], 9.0)
	var last := markers[2].global_position
	var end: Vector3 = frames[-1].pos[0]
	var arrived := first_frame(frames, func(f): return f.pos[0].distance_to(last) < 0.05)
	var drift := 0.0
	for f in frames:
		if f.t >= frames[-1].t - 2.0:
			drift = maxf(drift, f.pos[0].distance_to(end))
	check(arrived >= 0 and frames[arrived].t <= 7.0 and end.distance_to(last) <= 0.05 and drift <= 0.0001,
			"test_stop_mode_stays_on_the_last_marker",
			"arrived after %.2f s, ends %.4f m from the last marker, moved %.5f m in the last 2 s"
			% [frames[arrived].t if arrived >= 0 else INF, end.distance_to(last), drift])
	await free_stage(stage)


func test_loop_comes_back_after_one_lap_without_stopping() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0), Vector3(20, 0, 20), Vector3(0, 0, 20)])
	var speed := 8.0
	var accel := 4.0
	var car := add_follower(stage, FOLLOWER, markers,
			{"EndMode": LOOP, "Speed": speed, "Acceleration": accel, "CornerRadius": 3.0, "CornerGrip": 0.0})
	var length := 4.0 * (20.0 - 2.0 * 3.0) + 4.0 * fillet_length(3.0)
	var expected := length / speed + speed / (2.0 * accel) # a lap at cruise, plus the time lost getting up to speed
	var frames := await record([car], expected * 1.3)
	var start: Vector3 = frames[0].pos[0]
	# Where it passes closest to its start, between two frames, so long frames do not hide it.
	var closest := INF
	var lap := INF
	for i in frames.size() - 1:
		var a: Vector3 = frames[i].pos[0]
		var b: Vector3 = frames[i + 1].pos[0]
		var p := Geometry3D.get_closest_point_to_segment(start, a, b)
		if frames[i].t > expected * 0.5 and p.distance_to(start) < closest:
			closest = p.distance_to(start)
			var along := a.distance_to(p) / a.distance_to(b) if a != b else 0.0
			lap = lerpf(frames[i].t, frames[i + 1].t, along)
	var slowest := INF
	for i in frames.size() - 1:
		if frames[i].t > speed / accel + 0.5:
			slowest = minf(slowest, measured_speed(frames, i, 0))
	check(closest < 0.3 and absf(lap - expected) <= expected * 0.05 and slowest >= speed * 0.9,
			"test_loop_comes_back_after_one_lap_without_stopping",
			"back %.2f m from its start after %.2f s (expected %.2f s); slowest %.2f m/s after starting (cruise %.1f)"
			% [closest, lap, expected, slowest, speed])
	await free_stage(stage)


## A loop may list its first marker again at the end: that last checkpoint is the end of the lap, and its wait counts.
func test_loop_closed_by_repeating_the_first_marker() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0), Vector3(20, 0, 20), Vector3.ZERO])
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": LOOP, "Speed": 8.0, "TurnRate": 1000.0,
			"WaitTimes": PackedFloat32Array([0.0, 1.0, 0.0, 1.0])})
	var frames := await record([car], 20.0)
	var corner := time_on(frames, 0, markers[1].global_position)
	var start := time_on(frames, 0, markers[0].global_position)
	var laps := 0
	for i in range(1, frames.size()):
		var arrived: bool = frames[i].pos[0].distance_to(markers[0].global_position) < ON_MARKER
		if arrived and frames[i - 1].pos[0].distance_to(markers[0].global_position) >= ON_MARKER:
			laps += 1
	check(laps >= 1 and absf(start - laps * 1.0) <= 0.3 and corner >= laps * 1.0 - 0.3,
			"test_loop_closed_by_repeating_the_first_marker",
			"%d laps: stood %.2f s on the repeated first marker (1 s a lap) and %.2f s on checkpoint 1 (1 s a lap)"
			% [laps, start, corner])
	await free_stage(stage)


func test_ping_pong_comes_back_to_the_first_marker() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(15, 0, 0), Vector3(30, 0, 0)])
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": PING_PONG, "Speed": 8.0, "TurnRate": 360.0})
	var frames := await record([car], 16.0)
	var first := markers[0].global_position
	var far := first_frame(frames, func(f): return f.pos[0].distance_to(markers[2].global_position) < ON_MARKER)
	var far_time: float = frames[far].t if far >= 0 else INF
	var back := first_frame(frames, func(f): return f.t > far_time and f.pos[0].distance_to(first) < ON_MARKER)
	check(far >= 0 and back >= 0, "test_ping_pong_comes_back_to_the_first_marker",
			"at the far end after %.2f s, back on the first marker after %.2f s"
			% [far_time, frames[back].t if back >= 0 else INF])
	await free_stage(stage)


## StartCheckpoint is only for the very first start: the jump always lands on checkpoint 0, and waits there.
## The second car's route, 30 m away, has a wait on checkpoint 0.
func test_restart_jumps_from_the_last_marker_to_the_first() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0), Vector3(20, 0, 20)])
	var waiting_route := place_markers(stage, [Vector3(0, 0, 30), Vector3(20, 0, 30), Vector3(20, 0, 50)])
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": RESTART, "Speed": 8.0, "StartCheckpoint": 1,
			"WaitTimes": PackedFloat32Array([0.0, 0.0, 0.5])})
	var waiting := add_follower(stage, FOLLOWER, waiting_route, {"EndMode": RESTART, "Speed": 8.0, "StartCheckpoint": 1,
			"WaitTimes": PackedFloat32Array([1.0, 0.0, 0.5])})
	var frames := await record([car, waiting], 8.0)
	var first := markers[0].global_position
	var last := markers[2].global_position
	var jump := first_frame(frames, func(f): return f.pos[0].distance_to(first) < ON_MARKER)
	var from: Vector3 = frames[jump - 1].pos[0] if jump > 0 else Vector3.INF
	var between := 0
	for f in frames:
		var p: Vector3 = f.pos[0]
		if distance_to_segment(p, last, first) < 1.0 and p.distance_to(first) > 2.0 and p.distance_to(last) > 2.0:
			between += 1
	check(jump > 0 and from.distance_to(last) < ON_MARKER and between == 0,
			"test_restart_jumps_from_the_last_marker_to_the_first",
			"started on checkpoint 1, back on the first marker after %.2f s, the frame before it was %.4f m from the last; %d frames between them"
			% [frames[jump].t if jump > 0 else INF, from.distance_to(last), between])
	first = waiting_route[0].global_position
	var stay := time_on(frames, 1, first)
	var facing := []
	for f in frames:
		if f.pos[1].distance_to(first) < ON_MARKER:
			facing.append((-f.basis[1].z).normalized().dot((waiting_route[1].global_position - first).normalized()))
	check(absf(stay - 1.0) <= 0.15 and lowest(facing) > 0.999, "test_restart_waits_at_the_first_marker_after_the_jump",
			"stood %.3f s on the first marker after the jump (WaitTimes[0] = 1 s), worst -Z · way to go %.4f"
			% [stay, lowest(facing)])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


func test_waits_last_as_long_as_set() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(10, 0, 0), Vector3(20, 0, 0)])
	var car := add_follower(stage, FOLLOWER, markers,
			{"EndMode": STOP, "Speed": 6.0, "WaitTimes": PackedFloat32Array([0.0, 1.5, 0.0])})
	# A stop on a straight line has nothing to turn: even a very slow turn rate adds no time to the wait.
	var slow_route := place_markers(stage, [Vector3(0, 0, 10), Vector3(7, 0, 17), Vector3(14, 0, 24)])
	var slow := add_follower(stage, FOLLOWER, slow_route,
			{"EndMode": STOP, "Speed": 6.0, "TurnRate": 0.1, "WaitTimes": PackedFloat32Array([0.0, 1.5, 0.0])})
	var frames := await record([car, slow], 9.0)
	var stay := time_on(frames, 0, markers[1].global_position)
	var slow_stay := time_on(frames, 1, slow_route[1].global_position)
	check(absf(stay - 1.5) <= 0.15 and absf(slow_stay - 1.5) <= 0.15, "test_waits_last_as_long_as_set",
			"stood %.3f s on the marker, %.3f s with TurnRate 0.1°/s (set 1.5 s)" % [stay, slow_stay])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


func test_start_checkpoint_offset_and_delay() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(10, 0, 0), Vector3(20, 0, 0), Vector3(30, 0, 0)])
	var car := add_follower(stage, FOLLOWER, markers,
			{"EndMode": STOP, "StartCheckpoint": 1, "StartOffset": 3.0, "StartDelay": 1.0})
	var frames := await record([car], 2.0)
	var expected := Vector3(13, 0, 0)
	var placed: Vector3 = frames[0].pos[0]
	var left := first_frame(frames, func(f): return f.pos[0].distance_to(expected) > ON_MARKER)
	var leave_time: float = frames[left].t if left >= 0 else INF
	check(placed.distance_to(expected) < 0.01 and absf(leave_time - 1.0) <= 0.15, "test_start_checkpoint_offset_and_delay",
			"placed at %s (expected %s), left after %.3f s (delay 1 s)" % [placed, expected, leave_time])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## A follower that starts on a stop (a checkpoint with a wait, StartOffset 0) stands there as at that stop: facing its
## marker and playing its action from the first frame, for StartDelay in place of the stop's wait. Then it turns and walks
## on. The stop's own wait counts when it comes back.
func test_people_starting_on_a_stop_act_there_first() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(6, 0, 0)])
	markers[0].rotation_degrees.y = 180.0 # it faces +Z there, 90° from the way to go
	var npc := add_follower(stage, NPC, markers, {"EndMode": PING_PONG, "StartDelay": 2.0, "FaceMarkerWhenStopped": true,
			"WaitTimes": PackedFloat32Array([3.0, 0.5]), "Actions": PackedStringArray(["Work", ""])}, npc_body())
	var frames := await record([npc], 20.0, see_animation)
	var start := markers[0].global_position
	var left := first_frame(frames, func(f): return f.pos[0].distance_to(start) > ON_MARKER)
	var delay := frames.filter(func(f): return f.t < 1.95)
	var acting := delay.filter(func(f): return f.seen[0][0] == "Work").size()
	var facing := lowest(delay.map(func(f): return f.basis[0].z.dot(Vector3.BACK)))
	var later := frames.slice(maxi(left, 0))
	var back := first_frame(later, func(f): return f.pos[0].distance_to(start) < ON_MARKER)
	var stay := 0.0 # seconds of Work once back
	for i in range(maxi(back, 0), later.size() - 1):
		if later[i].seen[0][0] == "Work":
			stay += later[i + 1].t - later[i].t
	check(left > 0 and absf(frames[left].t - 3.0) < 0.1 and acting == delay.size() and facing > 0.999
			and back > 0 and absf(stay - 3.0) < 0.15, "test_people_starting_on_a_stop_act_there_first",
			"left the start after %.2f s (StartDelay 2 s, 0.25 s to end Work, a quarter turn at 120°/s); played Work in %d of the %d frames of the delay, facing its marker (%.4f); came back and worked %.2f s (its wait 3 s)"
			% [frames[left].t if left > 0 else INF, acting, delay.size(), facing, stay])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## A route of one checkpoint, or of checkpoints all on one spot, keeps an NPC there acting, whatever the end mode.
func test_one_spot_routes_stay_and_act() -> void:
	var stage := new_stage()
	var cases := {
		"Loop": [[Vector3(5, 0, 0)], {"EndMode": LOOP}],
		"Loop with a wait": [[Vector3(5, 0, 5)], {"EndMode": LOOP, "WaitTimes": PackedFloat32Array([2.0])}],
		"Stop": [[Vector3(5, 0, 10)], {"EndMode": STOP}],
		"PingPong": [[Vector3(5, 0, 15)], {"EndMode": PING_PONG}],
		"Restart": [[Vector3(5, 0, 20)], {"EndMode": RESTART}],
		"two markers on one spot": [[Vector3(5, 0, 25), Vector3(5, 0, 25)], {"EndMode": STOP}],
	}
	output.clear()
	var npcs := []
	for case: String in cases:
		var markers := place_markers(stage, cases[case][0])
		var actions := PackedStringArray()
		for marker in markers:
			actions.append("Talk")
		npcs.append(add_follower(stage, NPC, markers, cases[case][1].merged({"Actions": actions}), npc_body()))
	var frames := await record(npcs, 2.0, see_animation)
	for n in npcs.size():
		var spot: Vector3 = cases.values()[n][0][0]
		var away := 0.0
		var clips := {}
		for i in range(1, frames.size()):
			away = maxf(away, frames[i].pos[n].distance_to(spot))
			clips[frames[i].seen[n][0]] = true
		check(away < ON_MARKER and clips.keys() == ["Talk"], "test_one_spot_route_stays_and_acts (%s)" % cases.keys()[n],
				"farthest %.4f m from its marker, played %s" % [away, clips.keys()])
	check(output.errors.is_empty(), "test_one_spot_routes_print_no_error", "errors: %s" % [first_lines(output.errors)])
	await free_stage(stage)


## Empty slots of Checkpoints are skipped, a start past the end starts on the first one, and no route means no move.
func test_empty_and_missing_checkpoints() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3(0, 0, 30), Vector3(10, 0, 30), Vector3(20, 0, 30)])
	output.clear()
	var parked := Node3D.new()
	parked.position = Vector3(3, 0, 40)
	var none := add_follower(stage, FOLLOWER, [], {"EndMode": STOP}, parked)
	# WaitTimes go by Checkpoints index: the 30 s wait belongs to the empty slot and is never used.
	var holed := add_follower(stage, FOLLOWER, [markers[0], null, markers[2]],
			{"EndMode": STOP, "WaitTimes": PackedFloat32Array([0.0, 30.0, 0.0])})
	var past := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "StartCheckpoint": 9, "StartDelay": 10.0})
	var frames := await record([none, holed, past], 7.0)
	var parked_drift := 0.0
	var off_line := 0.0
	for i in frames.size():
		parked_drift = maxf(parked_drift, frames[i].pos[0].distance_to(Vector3(3, 0, 40)))
		off_line = maxf(off_line, distance_to_segment(frames[i].pos[1], markers[0].position, markers[2].position))
	var end: Vector3 = frames[-1].pos[1]
	check(parked_drift == 0.0, "test_follower_without_checkpoints_stays_put", "moved %.4f m" % parked_drift)
	check(end.distance_to(markers[2].position) < ON_MARKER and off_line < ON_MARKER,
			"test_empty_checkpoint_slots_are_skipped",
			"ends %.4f m from the last marker, strays %.4f m from the line between the two set ones" % [
				end.distance_to(markers[2].position), off_line])
	var placed_off := 0.0
	for f in frames:
		placed_off = maxf(placed_off, f.pos[2].distance_to(markers[0].position))
	check(placed_off < ON_MARKER, "test_start_checkpoint_past_the_end_starts_on_the_first",
			"stood up to %.4f m from the first marker during its start delay" % placed_off)
	check(output.errors.is_empty(), "test_empty_and_missing_checkpoints_print_no_error", "errors: %s" % [first_lines(output.errors)])
	await free_stage(stage)


## A stop keeps its corner sharp, so the follower stands on the corner marker itself, not on the rounded line.
func test_stops_exactly_on_a_corner_marker() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0), Vector3(20, 0, 20)])
	var car := add_follower(stage, FOLLOWER, markers,
			{"EndMode": STOP, "CornerRadius": 4.0, "WaitTimes": PackedFloat32Array([0.0, 1.0, 0.0])})
	var frames := await record([car], 8.0)
	var corner := markers[1].global_position
	var nearest := INF
	for f in frames:
		nearest = minf(nearest, f.pos[0].distance_to(corner))
	var stay := time_on(frames, 0, corner)
	check(stay >= 0.9, "test_stops_exactly_on_a_corner_marker",
			"stood %.2f s within %.3f m of the corner marker (wait 1 s), came %.5f m close" % [stay, ON_MARKER, nearest])
	await free_stage(stage)


func test_corners_slow_down_to_the_grip_and_stay_rounded() -> void:
	var limit := sqrt(3.0 * 4.0)
	var gripped := await corner_run(3.0)
	var free := await corner_run(0.0)
	check(gripped.speed <= limit + 0.3 and gripped.closest > 1.0 and gripped.closest < 4.0,
			"test_corners_slow_down_to_the_grip_and_stay_rounded",
			"%.2f m/s at the apex (limit %.2f), passes %.2f m from the corner marker" % [gripped.speed, limit, gripped.closest])
	check(free.speed >= 8.0 * 0.97, "test_corners_keep_cruise_speed_without_grip",
			"%.2f m/s at the apex (cruise 8)" % free.speed)


func test_vehicles_face_where_they_go_and_pitch_on_slopes() -> void:
	var stage := new_stage()
	var flat := place_markers(stage, [Vector3.ZERO, Vector3(30, 0, 0)])
	var slope := place_markers(stage, [Vector3(0, 0, 10), Vector3(20, 5, 10)])
	var settings := {"EndMode": STOP, "BankAngle": 0.0, "HoverAmplitude": 0.0}
	var car := add_follower(stage, VEHICLE, flat, settings)
	var climber := add_follower(stage, VEHICLE, slope, settings)
	var frames := await record([car, climber], 3.0)
	var uphill := Vector3(20, 5, 0).normalized()
	var facing := []
	var pitch := []
	for i in frames.size() - 1:
		if measured_speed(frames, i, 0) > 0.5:
			facing.append((-frames[i + 1].basis[0].z).normalized().dot(Vector3.RIGHT))
		if measured_speed(frames, i, 1) > 0.5:
			pitch.append((-frames[i + 1].basis[1].z).normalized().dot(uphill))
	check(lowest(facing) > 0.999, "test_vehicles_face_where_they_go",
			"%d moving frames, worst -Z · travel direction %.5f" % [facing.size(), lowest(facing)])
	check(lowest(pitch) > 0.999, "test_vehicles_pitch_with_the_slope",
			"%d moving frames, worst -Z · uphill direction %.5f" % [pitch.size(), lowest(pitch)])
	await free_stage(stage)


func test_npcs_face_with_their_front_and_stay_upright() -> void:
	var stage := new_stage()
	var flat := place_markers(stage, [Vector3.ZERO, Vector3(30, 0, 0)])
	var slope := place_markers(stage, [Vector3(0, 0, 10), Vector3(20, 5, 10)])
	var walker := add_follower(stage, NPC, flat, {"EndMode": STOP})
	var climber := add_follower(stage, NPC, slope, {"EndMode": STOP})
	var frames := await record([walker, climber], 3.0)
	var facing := []
	var upright := []
	for i in frames.size() - 1:
		if measured_speed(frames, i, 0) > 0.3:
			facing.append(frames[i + 1].basis[0].z.normalized().dot(Vector3.RIGHT))
		if measured_speed(frames, i, 1) > 0.3:
			upright.append(frames[i + 1].basis[1].y.normalized().dot(Vector3.UP))
			facing.append(frames[i + 1].basis[1].z.normalized().dot(Vector3.RIGHT))
	check(lowest(facing) > 0.999 and lowest(upright) > 0.9999, "test_npcs_face_with_their_front_and_stay_upright",
			"%d moving frames, worst +Z · travel direction %.5f, worst up · world up %.6f on the slope"
			% [facing.size(), lowest(facing), lowest(upright)])
	await free_stage(stage)


## YawOffset is the Y rotation that turns the model to face -Z: 90 for a model whose front is +X.
## HeightOffset lifts the follower above its markers.
func test_yaw_and_height_offsets() -> void:
	var stage := new_stage()
	var lane := place_markers(stage, [Vector3(0, 2, 0), Vector3(0, 2, -30)])
	var raised_lane := place_markers(stage, [Vector3(10, 2, 0), Vector3(10, 2, -30)])
	var sideways := add_follower(stage, VEHICLE, lane,
			{"EndMode": STOP, "YawOffset": 90.0, "BankAngle": 0.0, "HoverAmplitude": 0.0})
	var raised := add_follower(stage, FOLLOWER, raised_lane, {"EndMode": STOP, "HeightOffset": 1.5})
	var frames := await record([sideways, raised], 3.0)
	var facing := []
	var worst_height := 0.0
	for i in frames.size() - 1:
		if measured_speed(frames, i, 0) > 0.5:
			facing.append(frames[i + 1].basis[0].x.normalized().dot(Vector3.FORWARD))
		worst_height = maxf(worst_height, absf(frames[i].pos[1].y - 3.5))
	check(lowest(facing) > 0.999, "test_yaw_offset_90_puts_the_models_plus_x_in_front",
			"%d moving frames, worst +X · travel direction %.5f" % [facing.size(), lowest(facing)])
	check(worst_height < 0.0001 and frames[-1].pos[1].z < -1.0, "test_height_offset_lifts_the_follower",
			"height off marker height + 1.5 m by up to %.5f m while travelling to z = %.1f" % [worst_height, frames[-1].pos[1].z])
	await free_stage(stage)


func test_face_marker_when_stopped() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(10, 0, 0), Vector3(20, 0, 0)])
	markers[1].rotation_degrees.y = 180.0 # its forward (-Z) now points to +Z, across the way
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "TurnRate": 720.0,
			"WaitTimes": PackedFloat32Array([0.0, 2.0, 0.0]), "FaceMarkerWhenStopped": true})
	var frames := await record([car], 8.0)
	var stop := markers[1].global_position
	var on := frames.filter(func(f): return f.pos[0].distance_to(stop) < ON_MARKER)
	var facing := []
	for f in on:
		if f.t > on[0].t + 0.3 and f.t < on[-1].t - 0.3:
			facing.append((-f.basis[0].z).normalized().dot(Vector3.BACK))
	var after: float = (-frames[-1].basis[0].z).normalized().dot(Vector3.RIGHT)
	check(lowest(facing) > 0.99 and after > 0.999, "test_face_marker_when_stopped",
			"during the wait -Z · marker forward %.4f; after it, -Z · travel direction %.4f" % [lowest(facing), after])
	await free_stage(stage)


func test_follow_distance_keeps_the_gap_behind_a_stop() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(30, 0, 0), Vector3(60, 0, 0)])
	var gap := 6.0
	var braking := 4.0
	var settings := {"EndMode": STOP, "Speed": 8.0, "Braking": braking, "WaitTimes": PackedFloat32Array([0.0, 3.0, 0.0]),
			"FollowDistance": gap}
	var leader := add_follower(stage, FOLLOWER, markers, settings.merged({"StartOffset": 10.0}))
	var follower := add_follower(stage, FOLLOWER, markers, settings)
	var frames := await record([leader, follower], 20.0)
	var smallest := INF
	var queued := -1.0
	var hardest := 0.0
	for i in range(1, frames.size() - 2):
		var between: float = frames[i].pos[0].x - frames[i].pos[1].x
		smallest = minf(smallest, between)
		var leader_waits: bool = frames[i].pos[0].distance_to(markers[1].global_position) < ON_MARKER
		if leader_waits and measured_speed(frames, i - 1, 1) < 0.001 and measured_speed(frames, i, 1) < 0.001:
			queued = between
		hardest = maxf(hardest, -measured_acceleration(frames, i, 1))
	check(smallest >= gap - 0.3 and queued >= gap - 0.3 and queued <= gap + 0.5,
			"test_follow_distance_keeps_the_gap_behind_a_stop",
			"stood %.2f m behind the waiting leader, never closer than %.2f m (follow distance %.1f)" % [queued, smallest, gap])
	# Coming up to the queue it brakes as set, not from cruise speed to nothing at the last moment.
	check(hardest <= braking * 1.1, "test_follow_distance_brakes_smoothly_into_the_queue",
			"hardest braking %.2f m/s² (Braking %.1f m/s²)" % [hardest, braking])
	await free_stage(stage)


## Followers on one route compare places on the same line even when their own paths differ: another corner
## radius, or a stop that keeps a corner sharp for one of them. The queue then stands FollowDistance behind.
func test_followers_with_other_corners_keep_the_gap() -> void:
	var gap := 6.0
	var cases := {
		"same settings": [{}, {}],
		"only the leader stops at the corner": [{"WaitTimes": PackedFloat32Array([0.0, 0.1, 0.0])}, {}],
		"other corner radii": [{"CornerRadius": 8.0}, {"CornerRadius": 2.0}],
	}
	for case: String in cases:
		var run := await queue_run(cases[case][0], cases[case][1], gap)
		check(absf(run.queued - gap) <= 0.3 and run.closest >= gap - 0.3,
				"test_followers_with_other_corners_keep_the_gap (%s)" % case,
				"queued %.2f m behind the leader, never closer than %.2f m (follow distance %.1f)" % [run.queued, run.closest, gap])


## On a loop the follower behind sees the leader waiting at checkpoint 0 across the end of the lap, with paths of
## different corner radii. Checkpoint 0 is on a straight: across a sharp corner the straight line between two
## followers is shorter than the gap along the path, which is what FollowDistance keeps.
func test_followers_keep_the_gap_across_the_start_of_a_loop() -> void:
	var stage := new_stage()
	var markers := place_markers(stage,
			[Vector3.ZERO, Vector3(10, 0, 0), Vector3(10, 0, 20), Vector3(-10, 0, 20), Vector3(-10, 0, 0)])
	var gap := 6.0
	var both := {"EndMode": LOOP, "Speed": 8.0, "FollowDistance": gap,
			"WaitTimes": PackedFloat32Array([5.0, 0.0, 0.0, 0.0, 0.0])}
	var leader := add_follower(stage, FOLLOWER, markers, both.merged({"CornerRadius": 6.0, "StartOffset": 15.0}))
	var follower := add_follower(stage, FOLLOWER, markers, both.merged({"CornerRadius": 2.0}))
	var frames := await record([leader, follower], 18.0)
	var closest := INF
	var queued := -1.0
	for i in range(1, frames.size() - 1):
		closest = minf(closest, frames[i].pos[0].distance_to(frames[i].pos[1]))
		var leader_waits: bool = frames[i].pos[0].distance_to(markers[0].global_position) < ON_MARKER
		if leader_waits and held(frames, i, 1, markers):
			queued = frames[i].pos[0].distance_to(frames[i].pos[1])
	check(absf(queued - gap) <= 0.3 and closest >= gap - 0.3, "test_followers_keep_the_gap_across_the_start_of_a_loop",
			"queued %.2f m behind the leader waiting on checkpoint 0, never closer than %.2f m (follow distance %.1f)"
			% [queued, closest, gap])
	await free_stage(stage)


## A follower held still behind the follower ahead stands: an NPC idles, a car shows its stopped engine.
func test_queued_followers_stand_still() -> void:
	var stage := new_stage()
	var lane := place_markers(stage, [Vector3.ZERO, Vector3(6, 0, 0), Vector3(12, 0, 0)])
	var road := place_markers(stage, [Vector3(0, 0, 20), Vector3(30, 0, 20), Vector3(60, 0, 20)])
	var people := {"EndMode": STOP, "WaitTimes": PackedFloat32Array([0.0, 4.0, 0.0]), "FollowDistance": 1.5,
			"Actions": PackedStringArray(["", "Work", ""])}
	var cars := {"EndMode": STOP, "WaitTimes": PackedFloat32Array([0.0, 4.0, 0.0]), "FollowDistance": 6.0,
			"EnginePowerMoving": 1.0, "EnginePowerStopped": 0.25, "HoverAmplitude": 0.0}
	add_follower(stage, NPC, lane, people.merged({"StartOffset": 3.0}), npc_body())
	var npc := add_follower(stage, NPC, lane, people, npc_body())
	add_follower(stage, VEHICLE, road, cars.merged({"StartOffset": 10.0}), engine_car())
	var car := add_follower(stage, VEHICLE, road, cars, engine_car())
	var frames := await record([npc, car], 8.0, func(node: Node3D):
			return see_animation(node) if node == npc else [node.get_instance_shader_parameter("engine_power")])
	var npc_queued := {}
	var car_queued := {}
	for i in range(1, frames.size() - 1):
		if held(frames, i, 0, lane):
			npc_queued["%s@%.2f" % frames[i].seen[0]] = true
		if held(frames, i, 1, road):
			car_queued[frames[i].seen[1][0]] = true
	check(npc_queued.keys() == ["Idle@1.00"], "test_npc_queued_behind_another_idles",
			"held behind the working NPC, plays %s" % [npc_queued.keys()])
	check(car_queued.keys() == [0.25], "test_car_queued_behind_another_shows_its_stopped_engine",
			"held behind the waiting car, engine_power %s (stopped value 0.25)" % [car_queued.keys()])
	await free_stage(stage)


## Two followers on one PingPong route would meet head-on: Godot says so.
func test_ping_pong_warns_of_a_second_follower() -> void:
	var stage := new_stage()
	var alone := place_markers(stage, [Vector3(0, 0, 10), Vector3(20, 0, 10)])
	var shared := place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0)])
	output.clear()
	add_follower(stage, FOLLOWER, alone, {"EndMode": PING_PONG})
	add_follower(stage, FOLLOWER, shared, {"EndMode": PING_PONG})
	var quiet := output.warnings.duplicate()
	add_follower(stage, FOLLOWER, shared, {"EndMode": PING_PONG, "StartOffset": 10.0})
	var warned := output.warnings.filter(func(w: String): return "PingPong" in w)
	check(quiet.is_empty() and warned.size() == 1, "test_ping_pong_warns_of_a_second_follower",
			"warnings with one follower per route: %s; after a second joined one: %s" % [quiet, warned])
	await free_stage(stage)


## Speed scales are checked on every walking frame, speeding up and slowing down too, against the speed a camera
## measures; footsteps (a key of the Walk clip) count how often the clip really plays.
func test_npc_walks_works_and_idles() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(6, 0, 0), Vector3(12, 0, 0), Vector3(18, 0, 0)])
	var speed := 2.0
	var walk_speed := 1.3
	var body := npc_body()
	var started := []
	body.get_node("AnimationPlayer").animation_started.connect(func(clip: StringName): started.append(String(clip)))
	var npc := add_follower(stage, NPC, markers, {"EndMode": STOP, "Speed": speed, "WalkAnimationSpeed": walk_speed,
			"WaitTimes": PackedFloat32Array([0.0, 2.0, 2.0, 0.0]), "Actions": PackedStringArray(["", "Work", "", ""])}, body)
	var frames := await record([npc], 18.0, see_animation)
	var walking := 0
	var bad_walk := ""
	var working := 0
	var bad_work := ""
	var idling := 0
	var bad_idle := ""
	for i in range(1, frames.size() - 1):
		var clip: String = frames[i].seen[0][0]
		var scale: float = frames[i].seen[0][1]
		var before := measured_speed(frames, i - 1, 0)
		var after := measured_speed(frames, i, 0)
		var still := before < STILL and after < STILL
		if before > 0.1 and after > 0.1:
			walking += 1
			var expected := central_speed(frames, i, 0) / walk_speed
			if clip != "Walk" or absf(scale - expected) > 0.02 * expected + 0.01:
				bad_walk = "%s at speed_scale %.3f for %.3f (%.3f m/s)" % [clip, scale, expected, expected * walk_speed]
		elif still and frames[i].pos[0].distance_to(markers[1].global_position) < ON_MARKER:
			working += 1
			if clip != "Work":
				bad_work = clip
		elif still and frames[i].pos[0].distance_to(markers[2].global_position) < ON_MARKER:
			idling += 1
			if clip != "Idle":
				bad_idle = clip
	check(walking > 0 and bad_walk == "", "test_npc_walks_at_the_right_speed_scale",
			"%d walking frames%s" % [walking, "" if bad_walk == "" else ", one played " + bad_walk])
	check(working > 0 and bad_work == "", "test_npc_plays_its_action_at_a_stop",
			"%d frames waiting at the Work stop%s" % [working, "" if bad_work == "" else ", one played " + bad_work])
	check(idling > 0 and bad_idle == "", "test_npc_idles_at_a_stop_without_action",
			"%d frames waiting at the stop without action%s" % [idling, "" if bad_idle == "" else ", one played " + bad_idle])
	var expected_starts := ["Walk", "Work", "Walk", "Idle", "Walk", "Idle"]
	check(started == expected_starts, "test_npc_starts_each_clip_once_per_change",
			"clips started: %s (expected %s)" % [started, expected_starts])
	# One footstep per walk cycle: 18 m at 1.3 m per cycle, plus at most one more while each walk blends out.
	var steps: float = body.get_node("Steps").position.x
	var cycles := 18.0 / walk_speed
	check(steps >= cycles - 1.0 and steps <= cycles + 3.0, "test_npc_footsteps_once_per_walk_cycle",
			"%d footsteps for %.1f walk cycles" % [steps, cycles])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## People leave a stop on whatever frame their wait ends, even right at its end: they go from their action straight
## to walking, never idling for a frame between. 40 people, each stopping 10 times along a straight line.
func test_npcs_go_from_their_action_straight_to_walking() -> void:
	var stage := new_stage()
	var clips := []
	for k in 40:
		var points := []
		for m in 11:
			points.append(Vector3(m * 3.0, 0, k * 10.0))
		var body := npc_body()
		var started := []
		clips.append(started)
		body.get_node("AnimationPlayer").animation_started.connect(func(clip: StringName): started.append(String(clip)))
		var waits := PackedFloat32Array()
		waits.resize(11)
		waits.fill(0.5)
		var actions := PackedStringArray()
		actions.resize(11)
		actions.fill("Work")
		add_follower(stage, NPC, place_markers(stage, points), {"EndMode": STOP, "WaitTimes": waits, "Actions": actions}, body)
	await record([], 40.0)
	var between := []
	for started: Array in clips:
		for i in range(1, started.size() - 1):
			if started[i - 1] == "Work" and started[i] != "Walk":
				between.append(started[i])
	var stops: int = clips.reduce(func(count, started): return count + started.count("Work"), 0)
	check(stops >= 400 and between.is_empty(), "test_npcs_go_from_their_action_straight_to_walking",
			"%d stops; clips between an action and walking: %s" % [stops, between])
	await free_stage(stage)


## A follower stands at every stop for its wait, whatever its frames: played frame by frame with 200 frame lengths from
## 10 to 229 ms, ten stops each. (A step a hair shorter than the gap to a stop could land on the stop itself in floats; the
## stop was then no longer ahead, and the follower went through it without stopping.)
func test_followers_stop_at_every_stop_whatever_the_frame_length() -> void:
	var stage := new_stage()
	var missed := []
	for k in 200:
		var points := []
		for m in 11:
			points.append(Vector3(m * 3.0, 0, k * 10.0))
		var waits := PackedFloat32Array()
		waits.resize(11)
		waits.fill(0.5)
		var markers := place_markers(stage, points)
		var follower := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "WaitTimes": waits, "Speed": 1.3,
				"Acceleration": 1.5, "Braking": 2.0, "CornerRadius": 0.5})
		follower.set_process(false) # played by hand below, with its own frame length
		var frame := 0.01 + k * 0.0011
		var stood := {} # stop index: seconds on it
		for i in ceili(50.0 / frame):
			follower._process(frame)
			for m in range(1, 10):
				if follower.global_position.distance_to(markers[m].global_position) < ON_MARKER:
					stood[m] = stood.get(m, 0.0) + frame
		var short := range(1, 10).filter(func(m): return stood.get(m, 0.0) < 0.5 - frame)
		if not short.is_empty():
			missed.append([snappedf(frame, 0.0001), short])
	check(missed.is_empty(), "test_followers_stop_at_every_stop_whatever_the_frame_length",
			"200 frame lengths, 9 stops of 0.5 s each; [frame (s), stops it did not stand on for their wait]: %s" % [missed])
	await free_stage(stage)


## Far along a path a follower reaches its stop as it does near the start of one, even with very short frames (0.4 to
## 1.1 ms, uneven). Played frame by frame from 5 m before the stop: the end of a PingPong leg, checkpoint 0 of a loop (the
## end of its lap) and the loop's last checkpoint, each about 6 km along its path, then on a path of a few tens of metres.
## Far along, it stands on the stop for its wait and gets there within 0.1 s of the near one. (Near a stop a follower creeps at 0.1 m/s. 6 km along,
## a step that short is under half the gap between two floats and was lost: the follower stayed short of its stop.)
func test_followers_reach_a_far_stop_with_very_short_frames() -> void:
	var stage := new_stage()
	var frames := [0.0009, 0.0004, 0.0011, 0.0006, 0.001, 0.0005, 0.0008, 0.0007]
	var wrong := []
	for kind in 3: # 0: the end of a PingPong leg, 1: checkpoint 0 of a loop, 2: the last checkpoint of a loop
		var arrived := []
		var stood := 0.0
		for side: float in [10.0, 3000.0]: # near, then far
			var lap := [Vector3.ZERO, Vector3(0, 0, -side), Vector3(20, 0, -side), Vector3(20, 0, 0)]
			var run: Array = [
				[[Vector3.ZERO, Vector3(0, 0, -2.0 * side)], {"EndMode": PING_PONG,
						"WaitTimes": PackedFloat32Array([1.0, 1.0]), "StartOffset": 2.0 * side - 5.0}, 1],
				[lap, {"EndMode": LOOP, "WaitTimes": PackedFloat32Array([1.0]), "StartOffset": -5.0}, 0],
				[lap, {"EndMode": LOOP, "WaitTimes": PackedFloat32Array([0.0, 0.0, 0.0, 1.0]), "StartCheckpoint": 3,
						"StartOffset": -5.0}, 3],
			][kind]
			var markers := place_markers(stage, run[0])
			var follower := add_follower(stage, FOLLOWER, markers, run[1])
			follower.set_process(false) # played by hand below
			var stop: Vector3 = markers[run[2]].global_position
			var first := INF
			stood = 0.0
			var t := 0.0
			var i := 0
			while t < 6.0:
				var frame: float = frames[i % frames.size()]
				follower._process(frame)
				t += frame
				i += 1
				if follower.global_position.distance_to(stop) < ON_MARKER:
					first = minf(first, t)
					stood += frame
			arrived.append(first)
		if stood < 1.0 - 0.0011 or absf(arrived[1] - arrived[0]) > 0.1:
			wrong.append([kind, snappedf(arrived[0], 0.001), snappedf(arrived[1], 0.001), snappedf(stood, 0.001)])
	check(wrong.is_empty(), "test_followers_reach_a_far_stop_with_very_short_frames",
			"[stop (0 PingPong end, 1 loop checkpoint 0, 2 loop last checkpoint), arrived near (s), arrived far (s), s on the far stop (wait 1 s)]: %s"
			% [wrong])
	await free_stage(stage)


## The same walk, played frame by frame with 200 frame lengths from 10 to 229 ms: whatever frame a stop starts or ends
## on, the person goes from walking to the action and back with no Idle between. (A frame could end turning on the spot
## by a tiny angle that is no turn at all: the person showed Idle for that frame.)
func test_npcs_never_idle_between_walking_and_their_action() -> void:
	var stage := new_stage()
	var npcs := []
	for k in 200:
		var points := []
		for m in 11:
			points.append(Vector3(m * 3.0, 0, k * 10.0))
		var body := npc_body()
		var waits := PackedFloat32Array()
		waits.resize(11)
		waits.fill(0.5)
		var actions := PackedStringArray()
		actions.resize(11)
		actions.fill("Work")
		var npc := add_follower(stage, NPC, place_markers(stage, points), {"EndMode": STOP, "WaitTimes": waits, "Actions": actions}, body)
		npc.set_process(false) # played by hand below, each with its own frame length
		npcs.append(npc)
	var expected := []
	for m in 10:
		expected.append_array(["Walk", "Work"])
	var wrong := []
	for k in npcs.size():
		var frame := 0.01 + k * 0.0011
		var player: AnimationPlayer = npcs[k].get_node("AnimationPlayer")
		var clips := [] # the clip of each frame, once per change
		for i in ceili(50.0 / frame):
			npcs[k]._process(frame)
			if clips.is_empty() or clips[-1] != String(player.current_animation):
				clips.append(String(player.current_animation))
		if clips != expected:
			wrong.append([snappedf(frame, 0.0001), clips.filter(func(c): return c != "Walk" and c != "Work")])
	check(wrong.is_empty(), "test_npcs_never_idle_between_walking_and_their_action",
			"%d frame lengths; [frame (s), clips other than Walk and Work] where the clips were not Walk, Work 10 times: %s"
			% [npcs.size(), wrong])
	await free_stage(stage)


## Two people on one spot playing the same clip, AnimationPhase 0 and 0.5, are half a clip apart from the very first
## frame, each in the pose of that clip: no blend in from the Idle their model autoplays, which would show them in step.
func test_npcs_start_their_clip_at_their_phase() -> void:
	var stage := new_stage()
	var spot := place_markers(stage, [Vector3.ZERO])
	var npcs := []
	for phase in [0.0, 0.5]:
		npcs.append(add_follower(stage, NPC, spot, {"Actions": PackedStringArray(["Work"]), "AnimationPhase": phase},
				autoplaying_npc_body()))
	await process_frame # the first frame the people are processed in
	var seen := npcs.map(see_pose)
	var apart := fposmod(seen[1][1] - seen[0][1], 1.0)
	var posed: bool = seen.all(func(s): return s[0] == "Work" and absf(s[2] - fposmod(s[1], 1.0)) < 0.001)
	check(absf(apart - 0.5) < 0.001 and posed, "test_npcs_start_their_clip_at_their_phase",
			"first frame: %s (clip, time, time shown by the pose; -1 = a blend), %.3f clip apart" % [seen, apart])
	await free_stage(stage)


## A clip starts when the person starts doing what it shows, even within a frame, and at the person's AnimationPhase: at
## a given game time two people are where they should be in their clip, whatever the frames. Two people, AnimationPhase 0
## and 0.5, wait 0.31 s and walk (Walk at speed scale 1). Played with frames of 1/60 s, then with a first frame of 0.5 s,
## at 2 s both are 1.69 s into Walk, plus their phase. (The time of a frame was all given to the new clip, and the phase
## only to the first clip: the clips depended on frame lengths, and people who set off together walked in step.)
## The same when a walker stops behind a person standing on its path (Walk to Idle with no stop): played with frames of
## 1/60 s and of 1/20 s, it is at the same time in Idle 12 s on.
## A WalkAnimationSpeed of 0 set from a script (the Inspector stops at 0.1) still plays Walk at a finite speed.
func test_npc_with_no_walk_speed_still_walks() -> void:
	var stage := new_stage()
	var npc := add_follower(stage, NPC, place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0)]), {"EndMode": STOP,
			"WalkAnimationSpeed": 0.0}, npc_body())
	var frames := await record([npc], 2.0, see_animation_time)
	var last: Array = frames[-1].seen[0]
	var scale: float = npc.get_node("AnimationPlayer").speed_scale
	check(last[0] == "Walk" and is_finite(last[1]) and is_finite(scale), "test_npc_with_no_walk_speed_still_walks",
			"plays %s at %s, speed scale %s" % [last[0], last[1], scale])
	await free_stage(stage)


func test_npcs_keep_clip_time_whatever_the_frames() -> void:
	var stage := new_stage()
	var plans := {"1/60 s": [], "0.5 s then 1/60 s": [0.5]}
	for plan: Array in plans.values():
		while plan.reduce(func(sum, f): return sum + f, 0.0) < 2.0 - 1e-6:
			plan.append(1.0 / 60.0)
	var seen := {}
	for plan_name: String in plans:
		var npcs := []
		for phase in [0.0, 0.5]:
			var z := seen.size() * 10.0 + npcs.size() * 3.0 # each in its own lane
			npcs.append(add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, z), Vector3(100, 0, z)]), {"EndMode": STOP,
					"StartOffset": 2.0, "StartDelay": 0.31, "Speed": 1.3, "WalkAnimationSpeed": 1.3, "Acceleration": 0.0,
					"AnimationPhase": phase}, npc_body()))
		seen[plan_name] = await play_by_hand(npcs, plans[plan_name])
	var expected := [["Walk", 0.69], ["Walk", 0.19]]
	var wrong := []
	for plan_name: String in seen:
		for k in 2:
			var got: Array = seen[plan_name][k]
			if got[0] != expected[k][0] or absf(got[1] - expected[k][1]) > 0.002:
				wrong.append([plan_name, k, got])
	var held := {}
	for frame in [1.0 / 60.0, 1.0 / 20.0]:
		var z := 50.0 + held.size() * 10.0
		var standing := add_follower(stage, NPC, place_markers(stage, [Vector3(10, 0, z)]), {}, npc_body())
		var walker := add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, z), Vector3(20, 0, z)]), {"EndMode": STOP},
				npc_body())
		var plan := []
		plan.resize(720 if frame < 0.02 else 240)
		plan.fill(frame)
		held[snappedf(frame, 0.0001)] = (await play_by_hand([walker, standing], plan))[0]
	var times: Array = held.values()
	check(wrong.is_empty() and times[0][0] == "Idle" and times[1][0] == "Idle" and absf(times[0][1] - times[1][1]) < 0.002,
			"test_npcs_keep_clip_time_whatever_the_frames",
			"at 2 s, AnimationPhase 0 and 0.5 (expected Walk at 0.69 and 0.19 s): %s; stopped behind a person, at 12 s: %s"
			% [seen, held])
	await free_stage(stage)


## Plays `people` by hand, frame after frame (`plan`: the frame lengths), then frees them. Returns [clip, its time] of each.
func play_by_hand(people: Array, plan: Array) -> Array:
	for person: Node in people:
		person.set_process(false)
	for frame: float in plan:
		for person: Node in people:
			person._process(frame)
	await process_frame # the animation pass plays what each person owes its clip
	await process_frame
	var seen := people.map(func(person): return see_animation_time(person))
	for person: Node in people:
		person.queue_free()
	return seen


## A person goes from clip to clip in BlendTime: after each change of clip the pose is a blend of the two (the stand-in
## skeleton shows a pose of neither) for BlendTime, then the new clip's own. At BlendTime 0 the pose is never a blend.
## (A blend into Walk goes at the walk's speed scale, as the clip does: setting off from rest it takes longer. Those
## blends are left out of the longest.)
func test_npcs_blend_from_clip_to_clip_for_their_blend_time() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	var npcs := []
	for blend in [0.25, 0.0]:
		var z := npcs.size() * 5.0
		npcs.append(add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, z), Vector3(4, 0, z)]), {"EndMode": PING_PONG,
				"BlendTime": blend, "WaitTimes": PackedFloat32Array([1.0, 1.0]), "Actions": PackedStringArray(["Work", "Talk"])},
				npc_body()))
	var frames := await record(npcs, 12.0, see_pose)
	var results := []
	for n in npcs.size():
		var changes := 0
		var blends := [] # how long the pose stayed a blend after each change of clip: [seconds, the new clip]
		for i in range(1, frames.size() - 1):
			if frames[i].seen[n][0] != frames[i - 1].seen[n][0]:
				changes += 1
				blends.append([0.0, frames[i].seen[n][0]])
			if frames[i].seen[n][2] < 0.0 and not blends.is_empty():
				blends[-1][0] += frames[i + 1].t - frames[i].t
		var at_scale_1 := blends.filter(func(b): return b[1] != "Walk").map(func(b): return b[0])
		results.append({"changes": changes, "longest": at_scale_1.max() if at_scale_1 else 0.0,
				"total": blends.reduce(func(s, b): return s + b[0], 0.0)})
	check(results[0].changes >= 5 and absf(results[0].longest - 0.25) < 0.02 and results[1].changes >= 5 and results[1].total == 0.0,
			"test_npcs_blend_from_clip_to_clip_for_their_blend_time",
			"BlendTime 0.25: %d changes of clip, the longest blend %.3f s; BlendTime 0: %d changes, %.3f s of blend in all"
			% [results[0].changes, results[0].longest, results[1].changes, results[1].total])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## A person leaving a stop with a turn on the spot first ends its action: it stands still for BlendTime while Sit or Work
## blends out into Idle, then turns, in Idle (the stand-in skeleton shows a pure Idle pose all through the turn). Turning
## while still sitting or holding the tool looked like a turntable. Leaving a stop with no turn it walks off at once.
func test_npcs_stand_up_before_they_turn_out_of_a_stop() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(6, 0, 0)])
	markers[0].rotation_degrees.y = 180.0 # it works facing +Z there, 90° from the way to go
	var npc := add_follower(stage, NPC, markers, {"EndMode": PING_PONG, "FaceMarkerWhenStopped": true, "TurnRate": 120.0,
			"WaitTimes": PackedFloat32Array([1.0, 1.0]), "Actions": PackedStringArray(["Sit", "Work"])}, npc_body())
	var frames := await record([npc], 14.0, func(n): return see_pose(n) + [n.get("IsTurning")])
	var turning_out := 0
	var wrong := []
	var last_clip := "" # the last clip other than Idle: an action before a turn out, Walk before a turn in
	for i in range(1, frames.size()):
		var seen: Array = frames[i].seen[0]
		var before := last_clip # as it was before this frame: a turn in may end on the frame its action starts
		if seen[0] != "Idle":
			last_clip = seen[0]
		var turned: float = rad_to_deg(frames[i].basis[0].z.angle_to(frames[i - 1].basis[0].z))
		if not seen[3] or frames[i].pos[0].distance_to(frames[i - 1].pos[0]) > 1e-5 or turned < 0.01 or before == "Walk":
			continue # judged: frames that end still turning on the spot, out of a stop
		turning_out += 1
		if seen[0] != "Idle" or seen[2] < 0.0:
			wrong.append([snappedf(frames[i].t, 0.01), seen[0], "a blend" if seen[2] < 0.0 else "its own pose"])
	check(turning_out > 0 and wrong.is_empty(), "test_npcs_stand_up_before_they_turn_out_of_a_stop",
			"%d frames turning on the spot out of a stop; [time, clip, pose or degrees turned] of frames turning out of a stop in another pose than Idle's own: %s"
			% [turning_out, wrong.slice(0, 6)])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## People shorter on screen than FarAnimationHeight are animated FarAnimationRate times a second, really that often (on
## frames that do not land on a far step), and each update plays all the time since the last one: on its updates a far
## person's clip is at exactly a near one's time, and between them at most one far step behind; out of a blend their poses
## are alike. (In a blend Godot weighs the new clip as it stood before the update, so a far blend lags one far step: unseen
## on a body a few pixels tall.) Their walking does not change. A near person (50 px tall in the game's window), and a far
## one (4 px) with FarAnimationHeight 0 (off), are animated every frame, alike. They walk, stop, work and talk (PingPong).
func test_far_npcs_animate_at_their_far_rate() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	add_camera(stage, Vector3(0, 1.7, 5))
	var rate := 10.0
	var people := {"EndMode": PING_PONG, "WaitTimes": PackedFloat32Array([1.5, 1.5, 1.5]),
			"Actions": PackedStringArray(["Work", "Talk", "Work"]), "FarAnimationRate": rate}
	var npcs := []
	for place in [[-10.0, {}], [-200.0, {}], [-210.0, {"FarAnimationHeight": 0.0}]]: # near, far, far but off
		var markers := place_markers(stage, [Vector3(-6, 0, place[0]), Vector3(0, 0, place[0]), Vector3(6, 0, place[0])])
		npcs.append(add_follower(stage, NPC, markers, people.merged(place[1], true), npc_body()))
	var frames := await record(npcs, 12.0, see_bone)
	var updates := [0, 0, 0]
	var walked_apart := 0.0
	var off_time := 0.0 # the far clip's time on its updates against the near one's
	var off_pose := 0.0 # the far pose on its updates against the near one, out of blends
	var since_switch := 0.0 # clip time played since the clip last changed (a blend runs in clip time)
	var settled := 0.25 + 1.0 / rate # BlendTime and a far step of clip time after a change, a far blend is over
	var behind := 0.0 # how far the far clip is behind the near one (s)
	var other_clip := 0
	var unlike := 0 # frames the far one that is always animated differs from the near one
	for i in range(1, frames.size()):
		var seen: Array = frames[i].seen
		for n in 3:
			updates[n] += 1 if seen[n][2] != frames[i - 1].seen[n][2] else 0
		for n in [1, 2]:
			walked_apart = maxf(walked_apart, absf(frames[i].pos[n].x - frames[i].pos[0].x))
		var switched: bool = seen[0][0] != frames[i - 1].seen[0][0]
		since_switch = seen[0][1] if switched else since_switch + fposmod(seen[0][1] - frames[i - 1].seen[0][1], 1.0)
		if seen[1][2] != frames[i - 1].seen[1][2]:
			off_time = maxf(off_time, absf(seen[1][1] - seen[0][1]))
			if since_switch > settled:
				off_pose = maxf(off_pose, absf(seen[1][2] - seen[0][2]))
		other_clip += 1 if seen[1][0] != seen[0][0] else 0
		behind = maxf(behind, fposmod(seen[0][1] - seen[1][1] + 0.001, 1.0) - 0.001)
		unlike += 1 if absf(seen[2][2] - seen[0][2]) > 0.0001 else 0
	var steps := frames.size() - 1
	var expected: float = (frames[-1].t - frames[0].t) * rate
	# A frame as long as a far step or longer can hold two far steps: they make one update.
	var long_frames := range(1, frames.size()).filter(func(i): return frames[i].t - frames[i - 1].t >= 1.0 / rate).size()
	check(updates[1] >= expected - 1 - long_frames and updates[1] <= expected + 1 and off_time < 0.0001 and off_pose < 0.001
			and behind <= 1.0 / rate + 0.001 and other_clip == 0, "test_far_npcs_animate_at_their_far_rate",
			"far: %d pose changes in %d frames (%.1f expected, %d frames a far step long); on them its clip is %.5f s and, out of blends, its pose %.5f off a near one's; clip at most %.3f s behind, %d frames in another clip"
			% [updates[1], steps, expected, long_frames, off_time, off_pose, behind, other_clip])
	check(updates[0] == steps and updates[2] == steps and unlike == 0, "test_near_npcs_and_far_ones_without_lod_animate_every_frame",
			"pose changes in %d frames: near %d, far with FarAnimationHeight 0: %d, which differs from the near one in %d"
			% [steps, updates[0], updates[2], unlike])
	check(walked_apart < 0.0001, "test_far_npcs_walk_as_near_ones", "%.5f m apart along their paths" % walked_apart)
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## Far people are each animated at their own moment, not all on the same frame: eight far people side by side, whose far
## clocks start from where they were placed, are never more than three to update on one frame (frames as long as a
## quarter of a far step or longer, which a busy machine makes, are left out: they hold several people's updates).
func test_far_npcs_update_on_different_frames() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	add_camera(stage, Vector3(0, 1.7, 5))
	var rate := 4.0
	var npcs := []
	for k in 8:
		npcs.append(add_follower(stage, NPC, place_markers(stage, [Vector3(k - 4.0, 0, -200)]),
				{"Actions": PackedStringArray(["Work"]), "FarAnimationRate": rate}, npc_body()))
	var frames := await record(npcs, 6.0, see_bone)
	var most := 0
	var counted := 0
	var updates := 0
	for i in range(1, frames.size()):
		var updated := range(npcs.size()).filter(func(n): return frames[i].seen[n][2] != frames[i - 1].seen[n][2]).size()
		updates += updated
		if frames[i].t - frames[i - 1].t < 0.25 / rate:
			counted += 1
			most = maxi(most, updated)
	check(counted >= 50 and updates >= 8 * 20 and most <= 3, "test_far_npcs_update_on_different_frames",
			"%d updates of 8 far people in %d frames; at most %d on one frame (of %d short frames)"
			% [updates, frames.size() - 1, most, counted])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## How small counts on screen, whatever the lens: a person 205 m away through a zoomed camera (FOV 3°, 108 px tall in the
## game's window) is animated every frame, like a near one.
func test_far_npcs_seen_large_animate_every_frame() -> void:
	var stage := new_stage()
	var camera := add_camera(stage, Vector3(0, 1.7, 5))
	camera.fov = 3.0
	var npc := add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, -200)]), {"Actions": PackedStringArray(["Work"]),
			"FarAnimationRate": 4.0}, npc_body())
	var frames := await record([npc], 2.0, see_bone)
	var changes := range(1, frames.size()).filter(func(i): return frames[i].seen[0][2] != frames[i - 1].seen[0][2]).size()
	check(changes == frames.size() - 1, "test_far_npcs_seen_large_animate_every_frame",
			"%d pose changes in %d frames" % [changes, frames.size() - 1])
	await free_stage(stage)

## How small counts in pixels of the screen: a person 95 m away is 8 px tall in the game's window, animated at the far
## rate, and 16 px tall in a window twice as big (the 2D canvas stays the same size), animated every frame.
func test_far_npcs_in_a_large_window_animate_every_frame() -> void:
	var stage := new_stage()
	add_camera(stage, Vector3(0, 1.7, 5))
	var npc := add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, -90)]), {"Actions": PackedStringArray(["Work"]),
			"FarAnimationRate": 4.0}, npc_body())
	var changes := []
	for size in [WINDOW, WINDOW * 2]:
		root.size = size
		await process_frame
		var frames := await record([npc], 1.0, see_bone)
		changes.append([range(1, frames.size()).filter(func(i): return frames[i].seen[0][2] != frames[i - 1].seen[0][2]).size(),
				frames.size() - 1])
	root.size = WINDOW
	check(changes[0][0] < changes[0][1] / 2 and changes[1][0] == changes[1][1], "test_far_npcs_in_a_large_window_animate_every_frame",
			"[pose changes, frames]: game's window %s, twice as big %s" % [changes[0], changes[1]])
	await free_stage(stage)


## A person out of the camera's view is not animated at all, and has the right pose on the very first frame they come
## into view, a far one too (not only at its next far update). With PauseAnimationOffScreen off, a person out of view is
## animated every frame. All play Work from the same frame, behind the camera; then the camera turns round.
func test_off_screen_npcs_hold_their_pose_until_seen() -> void:
	var stage := new_stage()
	var camera := add_camera(stage, Vector3(0, 1.7, 5))
	var places := [[Vector3(3, 0, 20), false], [Vector3(0, 0, 20), true]] # the first is always animated
	for x in [-30.0, -10.0, 10.0, 30.0]: # far, each on its own far clock: one far update a second
		places.append([Vector3(x, 0, 200), true])
	var npcs := []
	for place in places:
		npcs.append(add_follower(stage, NPC, place_markers(stage, [place[0]]), {"Actions": PackedStringArray(["Work"]),
				"PauseAnimationOffScreen": place[1], "FarAnimationRate": 1.0}, npc_body()))
	await process_frame # their first frame: each starts its clip
	var unseen := await record(npcs, 2.0, see_bone)
	camera.global_transform = Transform3D(Basis(Vector3.UP, PI), camera.global_position) # now looking at them all
	await process_frame
	var seen := npcs.map(see_bone)
	var changes := []
	for n in npcs.size():
		changes.append(range(1, unseen.size()).filter(func(i): return unseen[i].seen[n][2] != unseen[i - 1].seen[n][2]).size())
	var apart := seen.slice(1).map(func(s): return snappedf(fposmod(s[2] - seen[0][2] + 0.5, 1.0) - 0.5, 0.00001))
	check(changes.slice(1).max() == 0 and apart.all(func(a): return absf(a) < 0.001), "test_off_screen_npcs_hold_their_pose_until_seen",
			"out of view, pose changes in %d frames: near %d, far %s; first frame in view, clip time apart from the one always animated: near %s, far %s"
			% [unseen.size() - 1, changes[1], changes.slice(2), apart[0], apart.slice(1)])
	check(changes[0] == unseen.size() - 1, "test_off_screen_npcs_without_pause_animate_every_frame",
			"%d pose changes in %d frames" % [changes[0], unseen.size() - 1])
	await free_stage(stage)


## A camera cut by a node processed after the people (a camera controller or a cutscene placed late in the scene): people
## who come into view show the right pose on the very frame of the cut, not their old pose for one frame. All play Work
## behind the camera, a near one and a far one; the first is always animated.
func test_npcs_seen_after_a_late_camera_cut_show_their_pose_at_once() -> void:
	var stage := new_stage()
	var camera := add_camera(stage, Vector3(0, 1.7, 5))
	var cut := LateCameraCut.new()
	cut.camera = camera
	stage.add_child(cut)
	var npcs := []
	for place in [[Vector3(3, 0, 20), false], [Vector3(0, 0, 20), true], [Vector3(0, 0, 200), true]]:
		npcs.append(add_follower(stage, NPC, place_markers(stage, [place[0]]), {"Actions": PackedStringArray(["Work"]),
				"PauseAnimationOffScreen": place[1], "FarAnimationRate": 1.0}, npc_body()))
	await record(npcs, 2.0)
	cut.turn_round = true
	await process_frame # the frame of the cut is over
	var seen := npcs.map(see_bone)
	var apart := seen.slice(1).map(func(s): return snappedf(fposmod(s[2] - seen[0][2] + 0.5, 1.0) - 0.5, 0.00001))
	check(cut.turned and apart.all(func(a): return absf(a) < 0.001), "test_npcs_seen_after_a_late_camera_cut_show_their_pose_at_once",
			"on the frame of the cut, clip time apart from the one always animated: near %s, far %s" % [apart[0], apart[1]])
	await free_stage(stage)


## What counts is the whole body (its visible parts), not where the person stands: one whose head is in view and whose
## feet are 1.5 m under the bottom of the view is animated every frame. The camera looks up so that the bottom of its
## view is level, 1.5 m up.
func test_npcs_partly_in_view_animate() -> void:
	var stage := new_stage()
	level_the_bottom_of_view(add_camera(stage, Vector3(0, 1.5, 5)))
	var npc := add_follower(stage, NPC, place_markers(stage, [Vector3.ZERO]), {"Actions": PackedStringArray(["Work"])}, npc_body())
	var frames := await record([npc], 1.0, see_bone)
	var changes := range(1, frames.size()).filter(func(i): return frames[i].seen[0][2] != frames[i - 1].seen[0][2]).size()
	check(changes == frames.size() - 1, "test_npcs_partly_in_view_animate",
			"head in view, feet out of it: %d pose changes in %d frames" % [changes, frames.size() - 1])
	await free_stage(stage)


## Just out of view, within OffScreenMargin (a raised arm, a tool, a shadow at the edge of the screen), a person is still
## animated: the bottom of the view is level 2.3 m up, over two people 1.8 m tall. The one with the default margin (1 m)
## is animated every frame; the one with OffScreenMargin 0.2 m holds its pose.
func test_npcs_just_out_of_view_animate_within_their_margin() -> void:
	var stage := new_stage()
	level_the_bottom_of_view(add_camera(stage, Vector3(0, 2.3, 5)))
	var npcs := []
	for place in [[Vector3(-1, 0, 0), {}], [Vector3(1, 0, 0), {"OffScreenMargin": 0.2}]]:
		npcs.append(add_follower(stage, NPC, place_markers(stage, [place[0]]),
				place[1].merged({"Actions": PackedStringArray(["Work"])}), npc_body()))
	var frames := await record(npcs, 1.0, see_bone)
	var changes := []
	for n in npcs.size():
		changes.append(range(2, frames.size()).filter(func(i): return frames[i].seen[n][2] != frames[i - 1].seen[n][2]).size())
	check(changes == [frames.size() - 2, 0], "test_npcs_just_out_of_view_animate_within_their_margin",
			"pose changes in %d frames: margin 1 m %d, margin 0.2 m %d" % [frames.size() - 2, changes[0], changes[1]])
	await free_stage(stage)


## People in two viewports (a SubViewport with its own world, as a picture in picture) are seen by the camera of their own
## viewport: each is in front of its own camera and behind the other one, and both are animated every frame.
func test_npcs_in_two_viewports_follow_their_own_camera() -> void:
	var stage := new_stage()
	add_camera(stage, Vector3(0, 1.7, 5)) # looks along -Z
	var picture := SubViewport.new()
	picture.own_world_3d = true
	picture.size = Vector2i(320, 240)
	stage.add_child(picture)
	var world := Node3D.new()
	picture.add_child(world)
	add_camera(world, Vector3(0, 1.7, 5)).rotate_y(PI) # looks along +Z
	var work := {"Actions": PackedStringArray(["Work"])}
	var npcs := [add_follower(stage, NPC, place_markers(stage, [Vector3(0, 0, -10)]), work, npc_body()),
			add_follower(world, NPC, place_markers(world, [Vector3(0, 0, 20)]), work, npc_body())]
	var frames := await record(npcs, 1.0, see_bone)
	var changes := []
	for n in npcs.size():
		changes.append(range(1, frames.size()).filter(func(i): return frames[i].seen[n][2] != frames[i - 1].seen[n][2]).size())
	check(changes == [frames.size() - 1, frames.size() - 1], "test_npcs_in_two_viewports_follow_their_own_camera",
			"pose changes in %d frames: in the main viewport %d, in the SubViewport %d" % [frames.size() - 1, changes[0], changes[1]])
	await free_stage(stage)


## Two people set to the same AnimationPlayer (of a model that is neither of them): only the first one plays it, so its
## clip keeps its speed (not twice as fast) and does not flicker between the two people's clips, and Godot says why the
## second one leaves it alone. Once the first one leaves the scene, the second one plays it.
func test_one_animation_player_is_driven_by_one_npc() -> void:
	await set_speed_up(TIMING_SPEED_UP)
	var stage := new_stage()
	output.clear()
	var model := npc_body()
	stage.add_child(model)
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	var first := add_follower(stage, NPC, place_markers(stage, [Vector3.ZERO]), {"Actions": PackedStringArray(["Work"]),
			"Animator": player})
	add_follower(stage, NPC, place_markers(stage, [Vector3(2, 0, 0)]), {"Actions": PackedStringArray(["Talk"]),
			"Animator": player})
	var frames := await record([model], 2.0, see_bone)
	var played := 0.0
	var clips := {}
	for i in range(1, frames.size()):
		played += fposmod(frames[i].seen[0][1] - frames[i - 1].seen[0][1], 1.0)
		clips[frames[i].seen[0][0]] = true
	var pace: float = played / (frames[-1].t - frames[0].t)
	var warned := output.warnings.filter(func(w: String): return "AnimationPlayer" in w)
	stage.remove_child(first)
	var after := await record([model], 1.0, see_bone)
	first.free()
	check(absf(pace - 1.0) < 0.02 and clips.keys() == ["Work"] and warned.size() == 1 and after[-1].seen[0][0] == "Talk",
			"test_one_animation_player_is_driven_by_one_npc",
			"%.3f s of clip a second, clips %s; warnings: %s; once the first one left: %s"
			% [pace, clips.keys(), warned, after[-1].seen[0][0]])
	await free_stage(stage)
	await set_speed_up(SPEED_UP)


## An action clip that does not loop is played again when it ends, for as long as the person stays at the stop.
func test_npcs_play_a_one_shot_action_again() -> void:
	var stage := new_stage()
	var body := npc_body()
	var player: AnimationPlayer = body.get_node("AnimationPlayer")
	player.get_animation("Work").loop_mode = Animation.LOOP_NONE
	var starts := []
	player.animation_started.connect(func(clip: StringName): starts.append(String(clip)))
	add_follower(stage, NPC, place_markers(stage, [Vector3.ZERO]), {"Actions": PackedStringArray(["Work"])}, body)
	await record([], 4.5)
	check(starts.size() >= 4 and starts.all(func(c): return c == "Work"), "test_npcs_play_a_one_shot_action_again",
			"a 1 s Work clip that does not loop, 4.5 s at the stop: clips started %s" % [starts])
	await free_stage(stage)


## A person given another AnimationPlayer at run time hands the old one back: it plays by itself again, as it did before
## the person took it over. So does a person that leaves the scene, with the player it drove.
func test_npcs_hand_back_an_animation_player_they_leave() -> void:
	var stage := new_stage()
	var model := npc_body() # a model the person does not stand in
	stage.add_child(model)
	var other: AnimationPlayer = model.get_node("AnimationPlayer")
	var body := npc_body()
	var first: AnimationPlayer = body.get_node("AnimationPlayer")
	var npc := add_follower(stage, NPC, place_markers(stage, [Vector3.ZERO]), {"Actions": PackedStringArray(["Work"])}, body)
	await record([], 0.5)
	npc.set("Animator", other)
	await record([], 0.5)
	var first_mode := first.callback_mode_process
	var first_from := first.current_animation_position
	await record([], 0.5)
	var first_on := fposmod(first.current_animation_position - first_from, 1.0)
	stage.remove_child(npc)
	await process_frame
	var other_mode := other.callback_mode_process
	var other_from := other.current_animation_position
	await record([], 0.5)
	var other_on := fposmod(other.current_animation_position - other_from, 1.0)
	npc.free()
	var idle := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	check(first_mode == idle and first_on > 0.1 and other_mode == idle and other_on > 0.1,
			"test_npcs_hand_back_an_animation_player_they_leave",
			"left for another: callback mode %d (1: plays by itself), played on %.2f s; after the person left the scene: mode %d, played on %.2f s"
			% [first_mode, first_on, other_mode, other_on])
	await free_stage(stage)


## People make no garbage frame after frame: C# frees garbage in one go, which makes a long frame now and then (10-17 ms
## measured in the city with 33 people). Twelve people walk, stop, work and talk near, far and behind the camera.
func test_npcs_make_no_garbage_frame_after_frame() -> void:
	var stage := new_stage()
	add_camera(stage, Vector3(0, 1.7, 5))
	for k in 12:
		var z: float = [-10.0, -150.0, 30.0][k % 3]
		var markers := place_markers(stage, [Vector3(k * 2.0, 0, z), Vector3(k * 2.0, 0, z - 4), Vector3(k * 2.0 + 1, 0, z - 8)])
		add_follower(stage, NPC, markers, {"EndMode": PING_PONG, "WaitTimes": PackedFloat32Array([0.5, 0.5, 0.5]),
				"Actions": PackedStringArray(["Work", "", "Talk"])}, npc_body())
	await record([], 24.0) # what is made once: first frames, the name of each action at its first stop (a full round)
	var meter: RefCounted = load(GARBAGE_METER).new()
	var reading: int = -meter.AllocatedBytes() + meter.AllocatedBytes() # what reading the meter itself makes
	var before: int = meter.AllocatedBytes()
	var frames := await record([], 16.0)
	var made: int = meter.AllocatedBytes() - before - reading
	check(made == 0, "test_npcs_make_no_garbage_frame_after_frame", "%d bytes in %d frames" % [made, frames.size()])
	await free_stage(stage)


## A person who stands still is not moved again each frame: moving a node moves all that is under it, and a person's
## skeleton and meshes are many (0.2 ms a frame for the city's people). A walking person moves every frame; one waiting
## at a stop, and one standing for good, never do while they stand.
func test_people_standing_still_are_not_moved_again() -> void:
	var stage := new_stage()
	var watchers := []
	var routes := [
		[[Vector3.ZERO, Vector3(400, 0, 0)], {"EndMode": STOP}],
		[[Vector3(0, 0, 5), Vector3(1, 0, 5), Vector3(5, 0, 5)], {"EndMode": STOP, "WaitTimes": PackedFloat32Array([0.0, 60.0])}],
		[[Vector3(0, 0, 10)], {"Actions": PackedStringArray(["Work"])}],
	]
	for route: Array in routes:
		var body := npc_body()
		var watcher := TransformWatcher.new()
		body.add_child(watcher)
		watchers.append(watcher)
		add_follower(stage, NPC, place_markers(stage, route[0]), route[1], body)
	await record([], 2.0)
	for watcher: TransformWatcher in watchers:
		watcher.changes = 0
	var frames := (await record([], 4.0)).size()
	var changes: Array = watchers.map(func(w: TransformWatcher): return w.changes)
	check(changes[0] >= frames - 1 and changes[1] == 0 and changes[2] == 0, "test_people_standing_still_are_not_moved_again",
			"in %d frames: walking moved %d times, waiting at a stop %d, standing for good %d" % [frames, changes[0], changes[1], changes[2]])
	await free_stage(stage)


## People keep FollowDistance 1.5 m behind the person ahead, and share a lane only with paths within 0.6 m (LaneWidth
## 1.2): on sidewalk paths 0.8 m apart they walk past each other, side by side. Vehicles keep their own defaults.
func test_npcs_queue_close_and_walk_side_by_side() -> void:
	var stage := new_stage()
	var stop := {"EndMode": STOP, "WaitTimes": PackedFloat32Array([0.0, 30.0, 0.0])}
	var path := place_markers(stage, [Vector3.ZERO, Vector3(10, 0, 0), Vector3(20, 0, 0)])
	var waiting := add_follower(stage, NPC, path, stop.merged({"StartOffset": 4.0}), npc_body())
	var queued := add_follower(stage, NPC, path, stop, npc_body())
	var beside := place_markers(stage, [Vector3(0, 0, 0.8), Vector3(20, 0, 0.8)])
	var passing := add_follower(stage, NPC, beside, {"EndMode": STOP, "FollowDistance": 1.5}, npc_body())
	var car := add_follower(stage, VEHICLE, place_markers(stage, [Vector3(0, 0, 50), Vector3(1, 0, 50)]), {})
	var frames := await record([waiting, queued, passing], 25.0)
	var gap: float = frames[-1].pos[0].distance_to(frames[-1].pos[1])
	var passed: float = frames[-1].pos[2].x
	var car_settings := [car.get("LaneWidth"), car.get("FollowDistance")]
	check(absf(gap - 1.5) < 0.05 and passed > 19.9 and car_settings == [2.5, 0.0], "test_npcs_queue_close_and_walk_side_by_side",
			"queued %.2f m behind a waiting person; the one 0.8 m beside walked on to x %.2f (20); vehicle LaneWidth, FollowDistance: %s"
			% [gap, passed, car_settings])
	await free_stage(stage)


func test_engine_power_only_on_models_that_use_it() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(10, 0, 0), Vector3(20, 0, 0)])
	var car := engine_car()
	var prop := MeshInstance3D.new() # a part with a plain material: no engine_power
	prop.mesh = BoxMesh.new()
	car.add_child(prop)
	add_follower(stage, VEHICLE, markers, {"EndMode": STOP, "WaitTimes": PackedFloat32Array([0.0, 2.0, 0.0]),
			"EnginePowerMoving": 1.0, "EnginePowerStopped": 0.25, "HoverAmplitude": 0.0}, car)
	var frames := await record([car], 9.0, func(_node): return [
			car.get_instance_shader_parameter("engine_power"), prop.get_instance_shader_parameter("engine_power")])
	var moving := []
	var waiting := []
	var on_prop := {}
	for i in range(1, frames.size() - 1):
		var power: Variant = frames[i].seen[0][0]
		on_prop[frames[i].seen[0][1]] = true
		if measured_speed(frames, i - 1, 0) > 1.0:
			moving.append(power)
		elif measured_speed(frames, i - 1, 0) == 0.0 and frames[i].pos[0].distance_to(markers[1].global_position) < ON_MARKER:
			waiting.append(power)
	var moving_ok := moving.size() > 0 and moving.all(func(p): return p is float and is_equal_approx(p, 1.0))
	var waiting_ok := waiting.size() > 0 and waiting.all(func(p): return p is float and is_equal_approx(p, 0.25))
	check(moving_ok and waiting_ok and on_prop.keys() == [null], "test_engine_power_only_on_models_that_use_it",
			"moving: %s, waiting: %s, on the part without it: %s" % [unique(moving), unique(waiting), on_prop.keys()])
	await free_stage(stage)


func test_vehicles_bank_into_turns() -> void:
	var banked := await bank_run(20.0)
	var level := await bank_run(0.0)
	check(banked.most >= 10.0 and banked.most <= 20.5 and banked.inside, "test_vehicles_bank_into_turns",
			"leans up to %.2f° (bank angle 20°), toward the inside: %s" % [banked.most, banked.inside])
	check(level.through and level.most <= 0.1, "test_vehicles_without_bank_angle_stay_level",
			"went through the turn: %s, leans up to %.3f°" % [level.through, level.most])


## BankSmoothing is how long the lean takes to follow a turn: a short one leans into the turn sooner than a long one.
func test_bank_smoothing_sets_how_fast_the_lean_follows() -> void:
	var quick := await bank_run(20.0, 0.05)
	var slow := await bank_run(20.0, 2.0)
	check(quick.first + 0.3 < slow.first and slow.most >= 5.0, "test_bank_smoothing_sets_how_fast_the_lean_follows",
			"leans 5° at %.2f s with 0.05 s smoothing, at %.2f s with 2 s (up to %.1f°)" % [quick.first, slow.first, slow.most])


## Vehicles given one HoverPhase bob in step wherever they stand; left at -1, the phase comes from where they stand.
func test_vehicles_given_one_hover_phase_bob_in_step() -> void:
	var set := await hover_heights(0.25)
	var placed := await hover_heights(-1.0)
	var apart := func(h: Array) -> float:
		var most := 0.0
		for f in h: most = maxf(most, absf(f[0] - f[1]))
		return most
	var start: float = set[0][0]
	check(apart.call(set) < 0.0001 and apart.call(placed) > 0.02 and absf(start - 0.1) < 0.002, "test_vehicles_given_one_hover_phase_bob_in_step",
			"phase 0.25: %.4f m apart at most, starting at the top (%.3f m); phase from the place: %.3f m apart"
			% [apart.call(set), start, apart.call(placed)])


## Heights above their markers of two hovering vehicles standing 7.3 m apart for 3 s, both with the given HoverPhase.
func hover_heights(phase: float) -> Array:
	var stage := new_stage()
	var cars := []
	for x in [0.0, 7.3]:
		var markers := place_markers(stage, [Vector3(x, 0, 0), Vector3(x, 0, 40)])
		cars.append(add_follower(stage, VEHICLE, markers, {"EndMode": STOP, "StartDelay": 100.0, "HoverAmplitude": 0.1,
				"HoverFrequency": 0.5, "HoverPhase": phase, "BankAngle": 0.0}))
	var frames := await record(cars, 3.0)
	await free_stage(stage)
	return frames.map(func(f): return [f.pos[0].y, f.pos[1].y])


## The route and its motion are read once, when the follower comes into play: changed in play (a remote Inspector, a
## script), EndMode, Speed, Acceleration, Braking and WaitTimes do nothing until the next run. Before, a Stop route
## turned PingPong in play made the follower jump back to its start in one frame, one decision (a yellow light) read the
## new speed while the rest kept the old one, and a new wait counted at a stop the route already had.
func test_route_settings_changed_in_play_wait_for_the_next_run() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(40, 0, 0)])
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "Speed": 8.0, "Braking": 5.0})
	var stops := place_markers(stage, [Vector3(0, 0, 10), Vector3(20, 0, 10), Vector3(40, 0, 10)])
	var waiter := add_follower(stage, FOLLOWER, stops, {"EndMode": STOP, "Speed": 8.0,
			"WaitTimes": PackedFloat32Array([0.0, 1.5, 0.0])})
	await record([car, waiter], 1.0)
	car.set("EndMode", PING_PONG)
	car.set("Speed", 16.0)
	car.set("Braking", 0.5)
	car.set("Acceleration", 0.3)
	waiter.set("WaitTimes", PackedFloat32Array([0.0, 6.0, 0.0]))
	var frames := await record([car, waiter], 9.0)
	var fastest := 0.0
	for i in frames.size() - 1:
		fastest = maxf(fastest, measured_speed(frames, i, 0))
	var end: Vector3 = frames[-1].pos[0]
	var stay := time_on(frames, 1, stops[1].global_position)
	check(absf(fastest - 8.0) < 0.01 and end.distance_to(markers[1].global_position) < ON_MARKER and car.get("IsFinished")
			and absf(stay - 1.5) <= 0.15,
			"test_route_settings_changed_in_play_wait_for_the_next_run",
			"fastest %.2f m/s (8 set at the start, 16 in play, reached at 3 m/s² though 0.3 was set), ends at %s, finished: %s (Stop at the start, PingPong in play); stood %.2f s at a stop (1.5 s at the start, 6 s in play)"
			% [fastest, end, car.get("IsFinished"), stay])
	await free_stage(stage)


## A marker freed while the follower goes to it: it still stops where the marker was, facing its way, with no error
## (it used to throw when FaceMarkerWhenStopped asked the freed marker its facing).
func test_marker_freed_in_play_is_passed_without_error() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0), Vector3(40, 0, 0)])
	markers[1].rotation_degrees.y = 90.0
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP, "WaitTimes": PackedFloat32Array([0.0, 1.0, 0.0]),
			"FaceMarkerWhenStopped": true})
	await record([car], 0.5)
	var place: Vector3 = markers[1].global_position
	markers[1].free()
	var frames := await record([car], 12.0)
	var stood := frames.filter(func(f): return f.pos[0].distance_to(place) < ON_MARKER)
	var facing: Vector3 = -stood[0].basis[0].z if stood else Vector3.ZERO
	check(stood.size() > 0 and facing.dot(Vector3.RIGHT) > 0.999 and frames[-1].pos[0].distance_to(markers[2].global_position) < ON_MARKER,
			"test_marker_freed_in_play_is_passed_without_error",
			"stood %d frames where the freed marker was, facing %s (its way: +X), ends at %s" % [stood.size(), facing, frames[-1].pos[0]])
	await free_stage(stage)


func test_playing_off_freezes_the_follower() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(40, 0, 0)])
	var car := add_follower(stage, FOLLOWER, markers, {"EndMode": STOP})
	await record([car], 1.0)
	car.set("Playing", false)
	var frozen := await record([car], 1.0)
	car.set("Playing", true)
	var resumed := await record([car], 1.0)
	var drift := 0.0
	for f in frozen:
		drift = maxf(drift, f.pos[0].distance_to(frozen[0].pos[0]))
	var moved: float = resumed[-1].pos[0].distance_to(resumed[0].pos[0])
	check(drift == 0.0 and moved > 0.5, "test_playing_off_freezes_the_follower",
			"moved %.4f m while not playing, %.2f m once playing again" % [drift, moved])
	await free_stage(stage)


## The Inspector's warnings (the editor shows them on the node): each setting mistake gets one that names it, and a
## follower set up right gets none.
func test_followers_warn_of_setting_mistakes() -> void:
	var stage := new_stage()
	var a := place_markers(stage, [Vector3.ZERO, Vector3(20, 0, 0)])
	var b := place_markers(stage, [Vector3(0, 0, 10), Vector3(20, 0, 10)])
	var c := place_markers(stage, [Vector3(0, 0, 20), Vector3(20, 0, 20)])
	var d := place_markers(stage, [Vector3(0, 0, 30), Vector3(20, 0, 30)])
	var cases := {
		"none": add_follower(stage, FOLLOWER, a, {"WaitTimes": PackedFloat32Array([2.0, 0.0])}),
		"started along the route, none": add_follower(stage, FOLLOWER, c, {"StartCheckpoint": 1, "StartOffset": 6.0}),
		"PingPong beside a Loop, none": add_follower(stage, FOLLOWER, d, {"EndMode": PING_PONG}),
		"empty": add_follower(stage, FOLLOWER, [a[0], null, a[1]], {}),
		"no checkpoint": add_follower(stage, FOLLOWER, [], {}),
		"WaitTimes": add_follower(stage, FOLLOWER, a, {"WaitTimes": PackedFloat32Array([1.0, 1.0, 1.0])}),
		"StartCheckpoint": add_follower(stage, FOLLOWER, a, {"StartCheckpoint": 4}),
		"PingPong": add_follower(stage, FOLLOWER, b, {"EndMode": PING_PONG}),
		"placed": add_follower(stage, FOLLOWER, c, {}),
		"npc none": add_follower(stage, NPC, a, {"Actions": PackedStringArray(["Work", ""])}, npc_body()),
		"AnimationPlayer": add_follower(stage, NPC, a, {}),
		"Dance": add_follower(stage, NPC, a, {"Actions": PackedStringArray(["", "Dance"])}, npc_body()),
		"Actions": add_follower(stage, NPC, a, {"Actions": PackedStringArray(["", "", "Work"])}, npc_body()),
	}
	add_follower(stage, FOLLOWER, b, {"EndMode": PING_PONG})
	add_follower(stage, FOLLOWER, d, {})
	await process_frame
	cases["placed"].global_position += Vector3(0, 0, 5)
	var wrong := []
	for mistake: String in cases:
		var said: PackedStringArray = cases[mistake]._get_configuration_warnings()
		var ok := said.is_empty() if mistake.ends_with("none") else said.size() == 1 and mistake in said[0]
		if not ok: wrong.append("%s: %s" % [mistake, said])
	check(wrong.is_empty(), "test_followers_warn_of_setting_mistakes",
			"%d cases, each mistake named once, none when right%s" % [cases.size(), (": " + "; ".join(wrong)) if wrong else ""])
	await free_stage(stage)


## An NPC set to values that are the defaults of other followers keeps them through a save and a load.
func test_npc_settings_survive_saving() -> void:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(10, 0, 0)])
	var npc := add_follower(stage, NPC, markers, {"YawOffset": 0.0, "PitchWithSlope": true, "Speed": 8.0,
			"CornerRadius": 4.0, "Acceleration": 3.0, "Braking": 5.0, "FollowDistance": 0.0, "LaneWidth": 2.5})
	for node in stage.get_children():
		node.owner = stage
	var scene := PackedScene.new()
	scene.pack(stage)
	var copy: Node3D = scene.instantiate()
	var loaded: Node3D = copy.get_child(npc.get_index())
	var got := [loaded.get("YawOffset"), loaded.get("PitchWithSlope"), loaded.get("Speed"),
			loaded.get("CornerRadius"), loaded.get("Acceleration"), loaded.get("Braking"), loaded.get("FollowDistance"),
			loaded.get("LaneWidth")]
	check(got == [0.0, true, 8.0, 4.0, 3.0, 5.0, 0.0, 2.5], "test_npc_settings_survive_saving",
			"YawOffset, PitchWithSlope, Speed, CornerRadius, Acceleration, Braking, FollowDistance, LaneWidth after a save: %s"
			% [got])
	copy.free()
	await free_stage(stage)


## Drives a car through a right angle (CornerRadius 4) and measures it at the point nearest the corner marker.
func corner_run(grip: float) -> Dictionary:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(30, 0, 0), Vector3(30, 0, 30)])
	var car := add_follower(stage, FOLLOWER, markers,
			{"EndMode": STOP, "Speed": 8.0, "Acceleration": 4.0, "CornerRadius": 4.0, "CornerGrip": grip})
	var frames := await record([car], 9.0)
	var corner := markers[1].global_position
	var nearest := 0
	for i in frames.size() - 1:
		if frames[i].pos[0].distance_to(corner) < frames[nearest].pos[0].distance_to(corner):
			nearest = i
	await free_stage(stage)
	return {"speed": measured_speed(frames, nearest, 0), "closest": frames[nearest].pos[0].distance_to(corner)}


## A leader that ends on C, 10 m ahead of a follower, around one right angle at B. Returns how far behind it the
## follower queues at the end, and the closest they came.
func queue_run(leader_settings: Dictionary, follower_settings: Dictionary, gap: float) -> Dictionary:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(30, 0, 0), Vector3(30, 0, 30)])
	var both := {"EndMode": STOP, "Speed": 8.0, "FollowDistance": gap, "TurnRate": 1000.0}
	var leader := add_follower(stage, FOLLOWER, markers, both.merged(leader_settings, true).merged({"StartOffset": 10.0}, true))
	var follower := add_follower(stage, FOLLOWER, markers, both.merged(follower_settings, true))
	var frames := await record([leader, follower], 14.0)
	var closest := INF
	for f in frames:
		closest = minf(closest, f.pos[0].distance_to(f.pos[1]))
	await free_stage(stage)
	return {"queued": frames[-1].pos[0].distance_to(frames[-1].pos[1]), "closest": closest}


## Whether node `node` stands still at frame i, held between checkpoints (on none of `markers`).
func held(frames: Array, i: int, node: int, markers: Array) -> bool:
	if measured_speed(frames, i - 1, node) >= STILL or measured_speed(frames, i, node) >= STILL:
		return false
	return markers.all(func(m: Marker3D): return frames[i].pos[node].distance_to(m.global_position) >= ON_MARKER)


## Drives a vehicle through a left turn and measures how far it leans, and to which side.
## "first": when it first leans 5°.
func bank_run(bank: float, smoothing := 0.3) -> Dictionary:
	var stage := new_stage()
	var markers := place_markers(stage, [Vector3.ZERO, Vector3(40, 0, 0), Vector3(40, 0, -40)])
	var car := add_follower(stage, VEHICLE, markers, {"EndMode": STOP, "Speed": 10.0, "CornerRadius": 10.0,
			"CornerGrip": 0.0, "BankAngle": bank, "BankSmoothing": smoothing, "HoverAmplitude": 0.0})
	var frames := await record([car], 13.0)
	var most := 0.0
	var inside := false
	var first := INF
	for f in frames:
		var up: Vector3 = f.basis[0].y.normalized()
		var forward: Vector3 = -f.basis[0].z
		var left := Vector3.UP.cross(Vector3(forward.x, 0, forward.z).normalized())
		var lean := rad_to_deg(up.angle_to(Vector3.UP))
		if lean >= 5.0: first = minf(first, f.t)
		if lean > most:
			most = lean
			inside = up.dot(left) > 0.0
	var through: bool = frames[-1].pos[0].distance_to(markers[2].global_position) < 0.05
	await free_stage(stage)
	return {"most": most, "inside": inside, "through": through, "first": first}


## Lets the game run for `seconds` of game time. Returns what a camera sees every frame:
## [{"t": game seconds, "pos": [one per node], "basis": [...], "seen": [see.call(node), ...]}]
## A frame shows the nodes after every delta counted in its "t".
func record(nodes: Array, seconds: float, see := Callable()) -> Array:
	var frames := []
	var t := 0.0
	while t <= seconds:
		await process_frame
		var frame := {"t": t, "pos": [], "basis": [], "seen": []}
		for node: Node3D in nodes:
			frame.pos.append(node.global_position)
			frame.basis.append(node.global_basis)
			frame.seen.append(see.call(node) if see.is_valid() else null)
		frames.append(frame)
		t += root.get_process_delta_time()
	return frames


## Checks that every frame lasts 1/FPS s of real time (--fixed-fps FPS). A follower moves in steps of at most 1/60 s,
## each at the speed it ends with: over frames of uneven length, where it stands frame by frame shows speeds and
## braking it never had (6 m/s² measured for 5).
func runs_at_fixed_fps() -> bool:
	Engine.physics_jitter_fix = 0.0 # it would make the first frames of --fixed-fps longer or shorter
	var lengths := []
	for i in 6:
		await process_frame
		lengths.append(root.get_process_delta_time() / Engine.time_scale)
	lengths.pop_front() # the frame that starts the clock
	var even := lengths.all(func(length: float): return absf(length - 1.0 / FPS) < 1e-6)
	check(even, "test_runs_at_a_fixed_frame_rate", "frames of %s s, 1/%d s wanted: --fixed-fps %d"
			% [lengths.map(func(length: float): return snappedf(length, 0.0001)), FPS, FPS])
	return even


func set_speed_up(factor: float) -> void:
	# Godot reads the time scale once per frame: change it, then wait for the next frame before counting.
	Engine.time_scale = factor
	await process_frame


## [clip, its time] of a person.
func see_animation_time(node: Node) -> Array:
	var player: AnimationPlayer = node.get_node("AnimationPlayer")
	return [String(player.current_animation), snappedf(player.current_animation_position, 0.0001)]


func see_animation(node: Node) -> Array:
	var player: AnimationPlayer = node.get_node("AnimationPlayer")
	return [String(player.current_animation), player.speed_scale]


func new_stage() -> Node3D:
	var stage := Node3D.new()
	root.add_child(stage)
	return stage


func free_stage(stage: Node3D) -> void:
	stage.queue_free()
	await process_frame


func place_markers(stage: Node3D, points: Array) -> Array[Marker3D]:
	var markers: Array[Marker3D] = []
	for point: Vector3 in points:
		var marker := Marker3D.new()
		stage.add_child(marker)
		marker.global_position = point
		markers.append(marker)
	return markers


## Gives `body` (a new Node3D when null) the follower script, its route and settings, then adds it to the stage.
func add_follower(stage: Node3D, script: String, markers: Array, settings: Dictionary, body: Node3D = null) -> Node3D:
	var follower := body if body else Node3D.new()
	follower.set_script(load(script))
	follower.set("Checkpoints", markers)
	for key: String in settings:
		follower.set(key, settings[key])
	stage.add_child(follower)
	return follower


## A body with a stand-in AnimationPlayer: looping 1 s clips with the names the NPC models use. The Walk clip
## has one footstep: a method key halfway that moves the child "Steps" 1 m along X, so Steps.x counts them.
## Each clip moves the one bone of the child "Skeleton" along X from CLIP_POSE[clip] to 1 m further over the clip, so
## the pose shows which clip plays and where in it (a blend of two clips shows a pose of neither).
func npc_body() -> Node3D:
	var library := AnimationLibrary.new()
	for clip: String in CLIP_POSE:
		var animation := Animation.new()
		animation.length = 1.0
		animation.loop_mode = Animation.LOOP_LINEAR
		if clip == "Walk":
			var track := animation.add_track(Animation.TYPE_METHOD)
			animation.track_set_path(track, NodePath("Steps"))
			animation.track_insert_key(track, 0.5, {"method": "translate", "args": [Vector3.RIGHT]})
		var bone := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(bone, NodePath("Skeleton:Hips"))
		animation.position_track_insert_key(bone, 0.0, Vector3(CLIP_POSE[clip], 0, 0))
		animation.position_track_insert_key(bone, 1.0, Vector3(CLIP_POSE[clip] + 1.0, 0, 0))
		library.add_animation(clip, animation)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.add_animation_library("", library)
	var steps := Node3D.new()
	steps.name = "Steps"
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton"
	skeleton.add_bone("Hips")
	var look := MeshInstance3D.new() # what a camera sees of the person: 1.8 m tall
	look.name = "Body"
	look.mesh = BoxMesh.new()
	look.mesh.size = Vector3(0.5, 1.8, 0.3)
	look.position.y = 0.9
	var body := Node3D.new()
	body.add_child(player)
	body.add_child(steps)
	body.add_child(skeleton)
	body.add_child(look)
	return body


## Like the NPC scenes: the model starts its Idle clip by itself, with their default blend.
func autoplaying_npc_body() -> Node3D:
	var body := npc_body()
	var player: AnimationPlayer = body.get_node("AnimationPlayer")
	player.autoplay = "Idle"
	player.playback_default_blend_time = 0.25
	return body


## [clip, its time, the bone's place along X]: what the stand-in skeleton shows.
func see_bone(node: Node) -> Array:
	var player: AnimationPlayer = node.get_node("AnimationPlayer")
	return [String(player.current_animation), player.current_animation_position,
			node.get_node("Skeleton").get_bone_pose_position(0).x]


## Tilts the camera up by half its field of view: the bottom of its view is then level, at the camera's height.
func level_the_bottom_of_view(camera: Camera3D) -> void:
	camera.rotation_degrees.x = camera.fov / 2.0


## The camera of the game, at `at`, looking along -Z.
func add_camera(stage: Node3D, at: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.global_position = at
	camera.make_current()
	return camera


## [clip, its time, where the pose puts the clip's time (-1 when the pose is no pose of that clip: a blend)]
func see_pose(node: Node) -> Array:
	var player: AnimationPlayer = node.get_node("AnimationPlayer")
	var clip := String(player.current_animation)
	var x: float = node.get_node("Skeleton").get_bone_pose_position(0).x - CLIP_POSE.get(clip, 0.0)
	return [clip, player.current_animation_position, x if x >= -0.0001 and x <= 1.0001 else -1.0]


## Like small_car.tscn, whose root is the mesh: its shader uses engine_power, set once already.
func engine_car() -> MeshInstance3D:
	var car := MeshInstance3D.new()
	car.mesh = BoxMesh.new()
	car.material_override = engine_material()
	car.set_instance_shader_parameter("engine_power", 0.5)
	return car


func engine_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = "shader_type spatial;\ninstance uniform float engine_power = 1.0;\nvoid fragment() { EMISSION = vec3(engine_power); }\n"
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


## Length of the rounded corner on a right angle: a quadratic Bezier cut `cut` metres before and after the corner.
func fillet_length(cut: float) -> float:
	var a := Vector3(-cut, 0, 0)
	var c := Vector3(0, 0, cut)
	var length := 0.0
	var previous := a
	for i in range(1, 401):
		var t := i / 400.0
		var p := a.lerp(Vector3.ZERO, t).lerp(Vector3.ZERO.lerp(c, t), t)
		length += previous.distance_to(p)
		previous = p
	return length


## Speed a camera would measure between frame i and the next one.
func measured_speed(frames: Array, i: int, node: int) -> float:
	var dt: float = frames[i + 1].t - frames[i].t
	return frames[i].pos[node].distance_to(frames[i + 1].pos[node]) / dt if dt > 0.0 else 0.0


## Speed at frame i, from the frames on both sides of it: exact while the speed changes at a steady rate, even when the
## two frames differ in length (a first frame is often long).
func central_speed(frames: Array, i: int, node: int) -> float:
	var before: float = frames[i].t - frames[i - 1].t
	var after: float = frames[i + 1].t - frames[i].t
	if before <= 0.0 or after <= 0.0:
		return 0.0
	var walked_before: float = frames[i - 1].pos[node].distance_to(frames[i].pos[node])
	var walked_after: float = frames[i].pos[node].distance_to(frames[i + 1].pos[node])
	return (before * before * walked_after + after * after * walked_before) / (before * after * (before + after))


## Change of speed per second around frame i + 1 (negative when braking).
func measured_acceleration(frames: Array, i: int, node: int) -> float:
	var dt: float = (frames[i + 2].t - frames[i].t) / 2.0
	return (measured_speed(frames, i + 1, node) - measured_speed(frames, i, node)) / dt if dt > 0.0 else 0.0


## Game seconds node `node` spends standing on `point`.
func time_on(frames: Array, node: int, point: Vector3) -> float:
	var seconds := 0.0
	for i in frames.size() - 1:
		if frames[i].pos[node].distance_to(point) < ON_MARKER:
			seconds += frames[i + 1].t - frames[i].t
	return seconds


func first_frame(frames: Array, test: Callable) -> int:
	for i in frames.size():
		if test.call(frames[i]):
			return i
	return -1


func distance_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))


## The smallest value, or -INF when there is none, so that a check on nothing fails.
func lowest(values: Array) -> float:
	return values.min() if values.size() > 0 else -INF


## The first line of each message: enough to name an exception without its whole stack.
func first_lines(messages: Array[String]) -> Array:
	return messages.map(func(m: String): return m.get_slice("
", 0).strip_edges())


func unique(values: Array) -> Array:
	var seen := {}
	for value in values:
		seen[value] = true
	return seen.keys()


func check(ok: bool, name: String, detail: String) -> void:
	if ok:
		print("PASS %s  (%s)" % [name, detail])
	else:
		print("FAIL %s: %s" % [name, detail])
	failed = failed or not ok
