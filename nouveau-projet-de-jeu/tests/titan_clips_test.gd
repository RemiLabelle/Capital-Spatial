extends "res://tests/cutscene_harness.gd"
## Tests of the Titan's clips (assets/space/titan/titan.glb, built by blender/scripts/titan_clips.py), its Throttle and
## the pilot scene whose hands reach the controls (assets/space/titan/titan_pilot_controls.tscn).
## The model rests with its gear up and its turbines horizontal; it sits parked (gear down, turbines vertical), so the
## cutscene never shows the gear pop out only to fold back: `parked` and `parked_hatch_*` hold the parked pose, and
## `take_off` folds the gear, then swings the turbines back to the rest pose.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/titan_clips_test.gd
## It steps frames (test_parked_then_take_off_in_a_playback_track), so it needs --fixed-fps 60.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.
## A clip is sampled by seeking its player with the parts first put in a pose the clip must undo: a part the clip does
## not key then stays there and fails, so each held part needs a track of its own.

const TITAN := preload("res://assets/space/titan/titan.tscn")
const PILOT := preload("res://assets/space/titan/titan_pilot.tscn")
const CONTROLS := "res://assets/space/titan/titan_pilot_controls.tscn"
const TESTS := [
	"test_old_clips_unchanged",
	"test_rest_pose",
	"test_parked_holds_the_parked_pose",
	"test_parked_hatch_clips_move_only_the_hatch",
	"test_take_off_runs_from_parked_to_rest",
	"test_take_off_gear_folds_before_the_engines_turn",
	"test_parked_then_take_off_in_a_playback_track",
	"test_throttle_exists",
	"test_controls_scene_moves_only_the_braces",
	"test_right_wrist_on_the_throttle",
]
const PLAYER := "Model/AnimationPlayer"
const GEAR := "Model/LandingGear"
const ENGINES := ["Model/EngineFrontLeft", "Model/EngineFrontRight", "Model/EngineRearLeft", "Model/EngineRearRight"]
const HATCH := "Model/Hatch"
const FPS := 30.0 # the clips' keys: one a frame at 30 a second, the first at 1/30
const GEAR_UP := 0.56 # the model's rest pose: gear up...
const GEAR_DOWN := 0.0 # ...and parked: gear down
const ENGINE_DOWN := Quaternion(0.7071068, 0.0, 0.0, 0.7071068) # a turbine vertical: 90° about X
const HATCH_OPEN := Quaternion(0.854, 0.0, 0.0, 0.52) # as the hatch_open clip ends (checked to 1e-3)
const EPSILON := 1e-3 # metres, and rotation components
# The three clips already on the model, with their length and what they move.
# Each track is a part's name and its type: a position or a rotation track. The paths run from the model's root.
const OLD_CLIPS := {
	"gear_down": {"length": 1.5333, "tracks": ["LandingGear position"]},
	"engines_down": {"length": 2.5333, "tracks": [
		"EngineFrontLeft rotation", "EngineFrontRight rotation", "EngineRearLeft rotation", "EngineRearRight rotation"]},
	"hatch_open": {"length": 2.0333, "tracks": ["Hatch rotation"]},
}
const NEW_LENGTHS := {"parked": 1.0, "parked_hatch_open": 2.0333, "parked_hatch_close": 2.0333, "take_off": 4.5}
# take_off: the gear is folded at GEAR_UP_AT seconds; the turbines have not turned this many degrees by then.
const GEAR_UP_AT := 1.5333
const ENGINES_START_AT := 1.5
const ENGINES_END_AT := 4.0333
const TURN_LIMIT := 10.0
# Godot thins each track's keys on import, and a clip and its mirror are thinned differently: a mirrored clip may differ
# from the other played backward by this many degrees, and a turbine's angle may wander this much against its direction.
const ANGLE_EPSILON := 0.3 # degrees
const MIRROR_EPSILON := deg_to_rad(ANGLE_EPSILON)
# The playback track: `parked` from 0, `take_off` from TAKE_OFF_AT seconds, in frames of the fixed fps 60.
const TAKE_OFF_AT := 2.0
const FRAMES := 60
const PLAYBACK_FRAMES := 240
# The Throttle: the cockpit's lever at the pilot's right hand, in the Titan's frame, as the brief names it, and where
# the pilot scene goes there (entry_ship.tscn's placement, as tests/seated_pose_test.gd): his origin is his seat.
const SEAT_IN_TITAN := Vector3(-0.62, 1.695, -2.0)
const WRIST_EPSILON := 0.01
const SKELETON := "Astronaut/MainCharacter/Skeleton3D"
const PLAYER_OF_PILOT := "Astronaut/AnimationPlayer"
const MODIFIER := "Astronaut/MainCharacter/Skeleton3D/SeatedPose"
const BRACES := ["LeftHandBrace", "RightHandBrace"]


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	for test: String in TESTS:
		await run(Callable(self, test))
	finish(TESTS)


## gear_down, engines_down and hatch_open keep their length and the tracks they had: each moves only its own part.
func test_old_clips_unchanged() -> void:
	var titan: Node3D = TITAN.instantiate()
	var player: AnimationPlayer = titan.get_node(PLAYER)
	var wrong := []
	for clip: String in OLD_CLIPS:
		if not player.has_animation(clip):
			wrong.append("%s missing" % clip)
			continue
		var animation := player.get_animation(clip)
		var tracks := []
		for track in animation.get_track_count():
			var kind := "position" if animation.track_get_type(track) == Animation.TYPE_POSITION_3D 				else "rotation" if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D else "other"
			tracks.append("%s %s" % [animation.track_get_path(track), kind])
			if animation.track_get_key_count(track) < 2:
				wrong.append("%s: %s has %d key" % [clip, tracks[-1], animation.track_get_key_count(track)])
		tracks.sort()
		var wanted: Array = OLD_CLIPS[clip]["tracks"].duplicate()
		wanted.sort()
		if tracks != wanted:
			wrong.append("%s tracks %s, wanted %s" % [clip, tracks, wanted])
		if absf(animation.length - OLD_CLIPS[clip]["length"]) > EPSILON:
			wrong.append("%s length %.4f, wanted %.4f" % [clip, animation.length, OLD_CLIPS[clip]["length"]])
	var ends := []
	if player.has_animation("gear_down") and player.has_animation("engines_down") and player.has_animation("hatch_open"):
		pose(titan, GEAR_UP, Quaternion.IDENTITY, Quaternion.IDENTITY)
		show_clip(player, "gear_down", 0.0)
		ends.append(titan.get_node(GEAR).position.y)
		show_clip(player, "gear_down", 10.0)
		ends.append(titan.get_node(GEAR).position.y)
		show_clip(player, "engines_down", 10.0)
		ends.append(angle_of(titan.get_node(ENGINES[0]).quaternion, ENGINE_DOWN))
		show_clip(player, "hatch_open", 10.0)
		ends.append(angle_of(titan.get_node(HATCH).quaternion, HATCH_OPEN))
		if absf(ends[0] - GEAR_UP) > EPSILON or absf(ends[1] - GEAR_DOWN) > EPSILON or ends[2] > EPSILON \
				or ends[3] > EPSILON:
			wrong.append("ends %s" % [ends])
	titan.free()
	check(wrong.is_empty(), "test_old_clips_unchanged", "wrong: %s; gear start/end, engines, hatch ends: %s" % [wrong, ends])


## The model as imported rests with its gear up, its turbines horizontal and its hatch shut.
func test_rest_pose() -> void:
	var titan: Node3D = TITAN.instantiate()
	var state := state_of(titan)
	titan.free()
	check(is_rest(state), "test_rest_pose", "state %s" % [state])


## `parked` loops, lasts a second, and on every frame has the gear down, every turbine vertical and the hatch shut,
## whatever pose the parts were in when it began.
func test_parked_holds_the_parked_pose() -> void:
	var titan: Node3D = TITAN.instantiate()
	var player: AnimationPlayer = titan.get_node(PLAYER)
	var wrong := []
	var looping := false
	var length := 0.0
	var frames := 0
	var there := player.has_animation("parked")
	if there:
		var animation := player.get_animation("parked")
		looping = animation.loop_mode == Animation.LOOP_LINEAR
		length = animation.length
		for from_open in [false, true]:
			for frame in range(0, int(round(length * FPS)) + 1):
				if from_open:
					pose(titan, GEAR_UP, Quaternion.IDENTITY, HATCH_OPEN)
				else:
					pose(titan, GEAR_UP, Quaternion.IDENTITY, Quaternion.IDENTITY)
				show_clip(player, "parked", frame / FPS)
				frames += 1
				var state := state_of(titan)
				if not is_parked(state, false):
					wrong.append("%.3f s (from %s): %s" % [frame / FPS, "open" if from_open else "rest", state])
					break
	titan.free()
	check(there and looping and absf(length - NEW_LENGTHS["parked"]) < EPSILON
			and frames > 0 and wrong.is_empty(), "test_parked_holds_the_parked_pose",
		"clip there %s, looping %s, length %.4f, %d frames; wrong: %s" % [there, looping,
			length, frames, wrong.slice(0, 3)])


## parked_hatch_open and parked_hatch_close last as long as hatch_open; the hatch moves as in hatch_open, forward or
## reversed; the gear and the turbines stay parked on every frame.
func test_parked_hatch_clips_move_only_the_hatch() -> void:
	var titan: Node3D = TITAN.instantiate()
	var player: AnimationPlayer = titan.get_node(PLAYER)
	var wrong := []
	var frames := 0
	var reference := {} # hatch_open's hatch rotation at each frame, by frame number
	if player.has_animation("hatch_open"):
		var length := player.get_animation("hatch_open").length
		for frame in range(0, int(round(length * FPS)) + 1):
			show_clip(player, "hatch_open", frame / FPS)
			reference[frame] = titan.get_node(HATCH).quaternion
	var last: int = reference.size() - 1
	for clip: String in ["parked_hatch_open", "parked_hatch_close"]:
		if not player.has_animation(clip):
			wrong.append("%s missing" % clip)
			continue
		var animation := player.get_animation(clip)
		if absf(animation.length - NEW_LENGTHS[clip]) > EPSILON:
			wrong.append("%s length %.4f" % [clip, animation.length])
		for frame in reference.size():
			pose(titan, GEAR_UP, Quaternion.IDENTITY, Quaternion.IDENTITY)
			show_clip(player, clip, frame / FPS)
			frames += 1
			var state := state_of(titan)
			var hatch: Quaternion = state["hatch"]
			# hatch_open's key of frame f is at f / 30 s, the first at 1 / 30: its mirror about the clip's middle puts the
			# key of frame f at (last + 1 - f) / 30 s, the time before the first key holding the first
			var wanted: Quaternion = reference[frame] if clip == "parked_hatch_open" else reference[last + 1 - maxi(frame, 1)]
			if not is_parked(state, true):
				wrong.append("%s at %.3f s: %s" % [clip, frame / FPS, state])
				break
			if angle_of(hatch, wanted) > MIRROR_EPSILON:
				wrong.append("%s at %.3f s: hatch %s, wanted %s" % [clip, frame / FPS, hatch, wanted])
				break
	titan.free()
	check(frames > 0 and wrong.is_empty(), "test_parked_hatch_clips_move_only_the_hatch",
		"%d frames; wrong: %s" % [frames, wrong.slice(0, 3)])


## take_off lasts 4.5 s, starts as `parked` does, ends in the model's rest pose and holds it to its end; the hatch is
## shut throughout.
func test_take_off_runs_from_parked_to_rest() -> void:
	var titan: Node3D = TITAN.instantiate()
	var player: AnimationPlayer = titan.get_node(PLAYER)
	var wrong := []
	var length := 0.0
	var start := {}
	var end := {}
	var there := player.has_animation("take_off")
	if there:
		length = player.get_animation("take_off").length
		pose(titan, GEAR_UP, Quaternion.IDENTITY, HATCH_OPEN)
		show_clip(player, "take_off", 0.0)
		start = state_of(titan)
		for frame in range(0, int(round(length * FPS)) + 1):
			pose(titan, GEAR_DOWN, ENGINE_DOWN, HATCH_OPEN)
			show_clip(player, "take_off", frame / FPS)
			if angle_of(state_of(titan)["hatch"], Quaternion.IDENTITY) > EPSILON:
				wrong.append("hatch not shut at %.3f s" % (frame / FPS))
				break
		pose(titan, GEAR_DOWN, ENGINE_DOWN, HATCH_OPEN)
		show_clip(player, "take_off", length)
		end = state_of(titan)
		for beyond in [length, length + 3.0]:
			show_clip(player, "take_off", beyond)
			if not is_rest(state_of(titan)):
				wrong.append("not at rest at %.2f s: %s" % [beyond, state_of(titan)])
	titan.free()
	check(there and absf(length - NEW_LENGTHS["take_off"]) < EPSILON
			and is_parked(start, false) and is_rest(end) and wrong.is_empty(), "test_take_off_runs_from_parked_to_rest",
		"length %.4f; start %s; end %s; wrong: %s" % [length, start, end, wrong.slice(0, 3)])


## In take_off the gear is fully up by GEAR_UP_AT seconds and no turbine has turned TURN_LIMIT degrees before then; the
## turbines swing between ENGINES_START_AT and ENGINES_END_AT seconds and do not move outside them. The gear does not
## move once up, and the turbines only turn back (their angle never grows).
func test_take_off_gear_folds_before_the_engines_turn() -> void:
	var titan: Node3D = TITAN.instantiate()
	var player: AnimationPlayer = titan.get_node(PLAYER)
	var wrong := []
	var first_turn := -1.0 # the first moment a turbine has turned more than TURN_LIMIT degrees
	var gear_up_by := -1.0 # the first moment the gear is up
	if player.has_animation("take_off"):
		var previous_gear := -1.0
		var previous_angle := INF
		var length := player.get_animation("take_off").length
		for frame in range(0, int(round(length * FPS)) + 1):
			var at := frame / FPS
			pose(titan, GEAR_DOWN, ENGINE_DOWN, Quaternion.IDENTITY)
			show_clip(player, "take_off", at)
			var gear: float = titan.get_node(GEAR).position.y
			var angle := 0.0
			for engine: String in ENGINES:
				angle = maxf(angle, rad_to_deg(angle_of(titan.get_node(engine).quaternion, Quaternion.IDENTITY)))
			if gear_up_by < 0.0 and absf(gear - GEAR_UP) < EPSILON:
				gear_up_by = at
			if first_turn < 0.0 and rad_to_deg(angle_of(titan.get_node(ENGINES[0]).quaternion, ENGINE_DOWN)) > TURN_LIMIT:
				first_turn = at
			if gear_up_by >= 0.0 and absf(gear - GEAR_UP) > EPSILON:
				wrong.append("gear moves again at %.3f s: %.4f" % [at, gear])
			if gear < previous_gear - EPSILON:
				wrong.append("gear goes down at %.3f s" % at)
			if angle > previous_angle + ANGLE_EPSILON and previous_angle < INF:
				wrong.append("turbines turn the wrong way at %.3f s" % at)
			if at < ENGINES_START_AT - EPSILON and rad_to_deg(angle_of(titan.get_node(ENGINES[0]).quaternion,
					ENGINE_DOWN)) > ANGLE_EPSILON:
				wrong.append("turbine moves at %.3f s" % at)
			if at > ENGINES_END_AT + EPSILON and angle > ANGLE_EPSILON:
				wrong.append("turbine moves at %.3f s" % at)
			previous_gear = gear
			previous_angle = angle
	titan.free()
	check(gear_up_by >= 0.0 and gear_up_by <= GEAR_UP_AT + EPSILON and first_turn >= gear_up_by and wrong.is_empty(),
		"test_take_off_gear_folds_before_the_engines_turn",
		"gear up at %.3f s (wanted by %.4f); a turbine past %.0f° at %.3f s; wrong: %s"
		% [gear_up_by, GEAR_UP_AT, TURN_LIMIT, first_turn, wrong.slice(0, 3)])


## A driver player with an animation-playback track plays `parked` from its start and `take_off` from TAKE_OFF_AT. The
## gear is down on every frame before take_off starts and up once it has folded. A playback track starts the Titan's
## player a frame late, so the ship shows its rest pose (gear up) on the first frame unless the cutscene's setup has
## started `parked` and applied it (play, then advance(0)): with that setup no frame shows the gear up.
func test_parked_then_take_off_in_a_playback_track() -> void:
	var primed := await play_cutscene(true)
	var unprimed := await play_cutscene(false)
	var wrong := []
	for run: Array in [["primed", primed, 0], ["unprimed", unprimed, 1]]:
		var gears: Array = run[1]
		for frame in gears.size():
			var at: float = (frame + 1) / float(FRAMES) # the time of the driver after this frame
			if at < TAKE_OFF_AT - 0.05 and frame >= run[2] and absf(gears[frame] - GEAR_DOWN) > EPSILON:
				wrong.append("%s: gear %.3f at %.3f s" % [run[0], gears[frame], at])
				break
		if gears.size() != PLAYBACK_FRAMES or absf(gears[-1] - GEAR_UP) > EPSILON:
			wrong.append("%s: %d frames, gear %s at the end" % [run[0], gears.size(), gears.back() if not gears.is_empty() else "-"])
	check(wrong.is_empty() and primed.size() == PLAYBACK_FRAMES, "test_parked_then_take_off_in_a_playback_track",
		"primed: first gears %s; unprimed: first gears %s; wrong: %s" % [primed.slice(0, 2), unprimed.slice(0, 3), wrong.slice(0, 3)])


## Plays a cutscene of a driver player on a Titan: PLAYBACK_FRAMES frames; returns the gear's height after each. With
## `prime`, the Titan has started `parked` and applied it before the driver's first frame.
func play_cutscene(prime: bool) -> Array:
	var driver := AnimationPlayer.new() # first in the tree
	root.add_child(driver)
	var titan: Node3D = TITAN.instantiate()
	titan.name = "Titan"
	root.add_child(titan)
	var player: AnimationPlayer = titan.get_node(PLAYER)
	var gears := []
	if player.has_animation("parked") and player.has_animation("take_off"):
		var cutscene := Animation.new()
		cutscene.length = TAKE_OFF_AT + 4.5
		var track := cutscene.add_track(Animation.TYPE_ANIMATION)
		cutscene.track_set_path(track, NodePath("Titan/" + PLAYER)) # from the driver's root node, its parent
		cutscene.animation_track_insert_key(track, 0.0, &"parked")
		cutscene.animation_track_insert_key(track, TAKE_OFF_AT, &"take_off")
		var library := AnimationLibrary.new()
		library.add_animation(&"cutscene", cutscene)
		driver.add_animation_library(&"", library)
		if prime:
			player.play(&"parked")
			player.advance(0.0)
		driver.play(&"cutscene")
		for frame in PLAYBACK_FRAMES:
			await process_frame
			gears.append(titan.get_node(GEAR).position.y)
	driver.queue_free()
	titan.queue_free()
	await process_frame
	return gears


## The imported Titan has a Throttle, a Node3D under its model, in the cockpit at the pilot's right.
func test_throttle_exists() -> void:
	var titan: Node3D = TITAN.instantiate()
	var throttle: Node3D = titan.get_node_or_null("Model/Throttle")
	var at := Vector3.INF
	var found := throttle != null
	if found:
		at = throttle.position
	titan.free()
	check(found and at.distance_to(SEAT_IN_TITAN) < 1.0 and at.x > SEAT_IN_TITAN.x and at.y > SEAT_IN_TITAN.y,
		"test_throttle_exists", "Throttle at %s, the pilot's seat at %s" % [at, SEAT_IN_TITAN])


## titan_pilot_controls.tscn is titan_pilot.tscn but for the two brace marks: every other mark is where it was, and
## both brace marks have moved.
func test_controls_scene_moves_only_the_braces() -> void:
	if not ResourceLoader.exists(CONTROLS):
		check(false, "test_controls_scene_moves_only_the_braces", "%s does not exist" % CONTROLS)
		return
	var base: Node3D = PILOT.instantiate()
	var controls: Node3D = load(CONTROLS).instantiate()
	var moved := []
	var kept := []
	for mark: Marker3D in base.get_node("Marks").get_children():
		var other: Node3D = controls.get_node_or_null("Marks/" + mark.name)
		if other == null:
			kept.append("%s missing" % mark.name)
		elif other.position.is_equal_approx(mark.position):
			kept.append(str(mark.name))
		else:
			moved.append(str(mark.name))
	var scripted := controls.get_node_or_null(MODIFIER) != null and controls.get_node(MODIFIER).get_script() != null
	var base_marks: Array = base.get_node("Marks").get_children().map(func(m: Node) -> String: return m.name)
	base.free()
	controls.free()
	moved.sort()
	var wanted_moved := BRACES.duplicate()
	wanted_moved.sort()
	check(scripted and moved == wanted_moved and kept.size() == base_marks.size() - 2,
		"test_controls_scene_moves_only_the_braces", "moved %s, kept %s, SeatedPose kept %s" % [moved, kept, scripted])


## With Brace at 1 the pilot's right wrist (the RightHand bone's origin: SeatedPose puts that bone, the wrist joint, on
## the RightHandBrace mark) is within WRIST_EPSILON of the Throttle, and so is the RightHandBrace mark itself; his left
## wrist is on the LeftHandBrace mark, which is on the Titan, within reach of the cockpit's furniture.
func test_right_wrist_on_the_throttle() -> void:
	if not ResourceLoader.exists(CONTROLS):
		check(false, "test_right_wrist_on_the_throttle", "%s does not exist" % CONTROLS)
		return
	var titan: Node3D = TITAN.instantiate()
	root.add_child(titan)
	var pilot: Node3D = load(CONTROLS).instantiate()
	pilot.position = SEAT_IN_TITAN
	root.add_child(pilot)
	await process_frame
	var throttle: Node3D = titan.get_node_or_null("Model/Throttle")
	var skeleton: Skeleton3D = pilot.get_node(SKELETON)
	var modifier: SkeletonModifier3D = pilot.get_node(MODIFIER)
	var player: AnimationPlayer = pilot.get_node(PLAYER_OF_PILOT)
	player.play("Idle")
	player.seek(0.0, true)
	modifier.set("Brace", 1.0)
	var wrist := []
	var copy := func() -> void:
		wrist.append(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin)
		wrist.append(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand")).origin)
	modifier.modification_processed.connect(copy, CONNECT_ONE_SHOT)
	skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	if modifier.modification_processed.is_connected(copy):
		modifier.modification_processed.disconnect(copy)
	var right_mark: Vector3 = pilot.get_node("Marks/RightHandBrace").global_position
	var left_mark: Vector3 = pilot.get_node("Marks/LeftHandBrace").global_position
	var right_miss := INF
	var left_miss := INF
	var mark_miss := INF
	if throttle != null and wrist.size() == 2:
		right_miss = wrist[0].distance_to(throttle.global_position)
		left_miss = wrist[1].distance_to(left_mark)
		mark_miss = right_mark.distance_to(throttle.global_position)
	pilot.queue_free()
	titan.queue_free()
	await process_frame
	check(right_miss <= WRIST_EPSILON and mark_miss <= WRIST_EPSILON and left_miss <= WRIST_EPSILON,
		"test_right_wrist_on_the_throttle", ("right wrist %.4f m from the Throttle, its mark %.4f m, left wrist %.4f m "
		+ "from its mark %s (most %.2f)") % [right_miss, mark_miss, left_miss, left_mark, WRIST_EPSILON])


## Puts the gear, the turbines and the hatch in a pose.
func pose(titan: Node3D, gear: float, engines: Quaternion, hatch: Quaternion) -> void:
	titan.get_node(GEAR).position.y = gear
	for engine: String in ENGINES:
		titan.get_node(engine).quaternion = engines
	titan.get_node(HATCH).quaternion = hatch


## Plays `clip` of the player and puts it at `at` seconds at once, as a seek in a cutscene does.
func show_clip(player: AnimationPlayer, clip: String, at: float) -> void:
	player.play(clip)
	player.seek(at, true)
	player.pause()


## The parts' state: the gear's height, each turbine's rotation and the hatch's.
func state_of(titan: Node3D) -> Dictionary:
	var engines := []
	for engine: String in ENGINES:
		engines.append(titan.get_node(engine).quaternion)
	return {"gear": titan.get_node(GEAR).position.y, "engines": engines, "hatch": titan.get_node(HATCH).quaternion}


## The angle in radians between two rotations.
func angle_of(a: Quaternion, b: Quaternion) -> float:
	return 2.0 * acos(minf(1.0, absf(a.normalized().dot(b.normalized()))))


func is_rest(state: Dictionary) -> bool:
	return state.has("gear") and absf(state["gear"] - GEAR_UP) < EPSILON \
		and state["engines"].all(func(q: Quaternion) -> bool: return angle_of(q, Quaternion.IDENTITY) < EPSILON) \
		and angle_of(state["hatch"], Quaternion.IDENTITY) < EPSILON


## Gear down and every turbine vertical, and, unless `hatch_free`, the hatch shut.
func is_parked(state: Dictionary, hatch_free: bool) -> bool:
	return state.has("gear") and absf(state["gear"] - GEAR_DOWN) < EPSILON \
		and state["engines"].all(func(q: Quaternion) -> bool: return angle_of(q, ENGINE_DOWN) < EPSILON) \
		and (hatch_free or angle_of(state["hatch"], Quaternion.IDENTITY) < EPSILON)
