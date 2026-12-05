extends SceneTree
## Tests of FlyingCarModes, which switches the small and sport flying cars between hover and drive mode:
## godot --headless --path . --fixed-fps 60 -s tests/flying_car_modes_test.gd
## --fixed-fps is required: the test counts real frames. 30 and 144 pass too. Above 30 frames a second, every test of
## a car runs a second time with the game slowed down to 30 game frames a second (Engine.time_scale): there a landing
## moves the body furthest in a frame, so a change of mind is hardest to keep smooth.
## Each test plays calls on a fresh car with real frames, as a game does, and watches what a player sees: how far
## the body moves over each wheel in one frame (its springs show only near full drive mode, as the car's shaders
## draw them), how far the wheels turn in one frame, how soon they answer a call, which animations play, where the
## car comes to rest, and that no call logs an error.
## Quits with 1 if a test fails.

const Modes := preload("res://assets/flying_cars/flying_car_modes.gd")
const SHADER_SETTINGS := "res://assets/flying_cars/car_settings.gdshaderinc"
const CARS := ["small_car", "sport_car"]
## A change of mind may move the body over a wheel at most this much faster in a frame than a plain landing does.
## Measured: exactly as fast, at 20 to 144 frames a second. The 2% is a margin.
const SLACK := 1.02
## drive_mode may move at most this many frames' worth of the turn in one frame. When the turn takes over from a
## landing cut short, its 0.3 s blend holds drive_mode for one frame, then moves it two frames' worth.
const STEP_FRAMES := 2.5
## After a call the wheels start to move toward its mode within this many frames, plus the frames of its wait if it
## has to wait for the springs of a landing cut short. A call shows from the second frame after it.
const ANSWER_FRAMES := 3
## A plain landing must move the body at least this fast (m/s) at its fastest frame: it only says that the landing
## moves the body. Measured: about 0.47 m/s on both cars.
const LANDING_SPEED := 0.18
## The game frame rate at which a landing moves the body furthest in a frame, among those the test runs at.
const SLOWEST_FPS := 30.0

var failed := false
var fps := 0.0 # the game frames a second the tests run at: the measured --fixed-fps, then SLOWEST_FPS
var springs_show := 0.0 # the drive_mode from which the shaders show the springs, read from the shader
var errors := Errors.new()
var car: MeshInstance3D
var player: AnimationPlayer
var wheels := {} # per wheel: x and the z of its axle
var seen := {} # what the last run showed


## Collects what the engine logs as an error, so that a test can say no call logged one.
class Errors extends Logger:
	var list: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			_error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		list.append("%s %s (%s:%d)" % [code, rationale, file.get_file(), line])

	func take() -> Array[String]:
		var out := list.duplicate()
		list.clear()
		return out


func _initialize() -> void:
	Engine.physics_jitter_fix = 0.0 # it would make the first frames of --fixed-fps longer or shorter
	OS.add_logger(errors)
	var measured := await measured_frame_rate()
	if measured == 0.0:
		check(false, "the test runs at a fixed frame rate", "the frames differ in length: run it with --fixed-fps 60")
		quit(1)
		return
	fps = measured
	test_the_shaders_show_the_springs_where_the_helper_expects()
	for rate in ([measured, SLOWEST_FPS] if measured > SLOWEST_FPS else [measured]):
		fps = rate
		Engine.time_scale = measured / rate # a frame then lasts 1 / rate of game time
		print("%d game frames a second" % fps)
		for kind in CARS:
			fresh_car(kind)
			wheels = find_wheels(car.mesh)
			var turn := frames_of("wheels_pivot")
			var landing := frames_of("road_landing")
			await play([Modes.to_drive])
			var plain := seen.duplicate()
			await test_a_trip_to_the_road_turns_the_wheels_then_lands(kind, plain, turn + landing)
			await test_the_way_back_to_hover_only_turns_the_wheels(kind, turn)
			await test_a_call_the_car_already_follows_changes_nothing(kind, plain, turn, landing)
			await test_a_car_set_part_way_turns_from_where_its_wheels_are(kind, turn)
			await test_a_change_of_mind_never_jumps_and_answers_at_once(kind, plain, turn, landing)
			await test_a_waiting_car_follows_the_speed_of_its_animations(kind, plain, turn)
			await test_a_waiting_car_can_leave_the_scene_pause_or_be_freed(kind, turn)
			var logged := errors.take()
			check(logged.is_empty(), "test_no_call_logs_an_error", "%s: %s" % [kind, logged.slice(0, 3)])
	Engine.time_scale = 1.0
	fps = measured
	await test_a_car_without_animations_is_refused()
	if car:
		car.free()
	OS.remove_logger(errors)
	quit(1 if failed else 0)


## The shaders and FlyingCarModes must agree on where the springs start to show: the helper waits for them to hide.
## The tests below draw the body with the shader's own number.
func test_the_shaders_show_the_springs_where_the_helper_expects() -> void:
	var code := (load(SHADER_SETTINGS) as ShaderInclude).code
	var found := RegEx.create_from_string("float springs_shown\\(float mode\\) \\{ return smoothstep\\(([0-9.]+), 1\\.0, mode\\); \\}").search(code)
	springs_show = found.get_string(1).to_float() if found else Modes.SPRINGS_SHOW
	check(found != null and springs_show == Modes.SPRINGS_SHOW, "test_the_shaders_show_the_springs_where_the_helper_expects",
		"springs_shown() in car_settings.gdshaderinc starts at %s, FlyingCarModes.SPRINGS_SHOW is %s" % [found.get_string(1) if found else "(not found)", Modes.SPRINGS_SHOW])


func test_a_trip_to_the_road_turns_the_wheels_then_lands(kind: String, plain: Dictionary, frames: int) -> void:
	check(plain.anims == ["wheels_pivot", "road_landing"] and absi(plain.frames - frames) <= 3 and at_rest(1.0) and plain.move * fps > LANDING_SPEED,
		"test_a_trip_to_the_road_turns_the_wheels_then_lands",
		"%s: %s in %d frames, then at rest on the road; the landing moves the body up to %.4f m in a frame (%.2f m/s)" % [kind, plain.anims, plain.frames, plain.move, plain.move * fps])


func test_the_way_back_to_hover_only_turns_the_wheels(kind: String, turn: int) -> void:
	fresh_car(kind)
	await play([Modes.to_drive, "rest", Modes.to_hover])
	check(seen.since_last == ["wheels_pivot"] and absi(seen.frames_since_last - turn) <= 3 and at_rest(0.0), "test_the_way_back_to_hover_only_turns_the_wheels",
		"%s: %s in %d frames, then at rest in hover mode, no landing" % [kind, seen.since_last, seen.frames_since_last])


func test_a_call_the_car_already_follows_changes_nothing(kind: String, plain: Dictionary, turn: int, landing: int) -> void:
	var D := Modes.to_drive
	var H := Modes.to_hover
	var P := "wheels_pivot"
	var L := "road_landing"
	var cases := { # first drive_mode, the calls, all the animations seen, those seen after the last call
		"to_hover on a car that never drove": [0.0, [10, H], [], []],
		"to_hover again once it hovers": [0.0, [D, "rest", H, "rest", 10, H], [P, L, P], []],
		"to_drive again once it rests on the road": [0.0, [D, "rest", 10, D], [P, L], []],
		"to_drive again a third into the turn": [0.0, [D, turn / 3, D], [P, L], [P, L]],
		"to_drive again a third into the landing": [0.0, [D, turn + landing / 3, D], [P, L], [L]],
		"to_hover again a third into the way back": [0.0, [D, "rest", H, turn / 3, H], [P, L, P], [P]],
	}
	var bad := []
	for name in cases:
		fresh_car(kind, cases[name][0])
		await play(cases[name][1])
		var mode := 0.0 if cases[name][1][-1] == H else 1.0
		if not (seen.anims == cases[name][2] and seen.since_last == cases[name][3] and smooth(plain, turn) and at_rest(mode)):
			bad.append("%s: %s then %s, body %.4f m and drive_mode %.4f in a frame" % [name, seen.anims, seen.since_last, seen.move, seen.step])
	# a key held down calls the same function every frame
	fresh_car(kind)
	await play(held(D, turn + landing + 10))
	if not (seen.anims == [P, L] and smooth(plain, turn) and at_rest(1.0)):
		bad.append("to_drive held through a whole trip: %s, body %.4f m and drive_mode %.4f in a frame" % [seen.anims, seen.move, seen.step])
	await play(held(H, turn + 10))
	if not (seen.anims == [P] and smooth(plain, turn) and at_rest(0.0)):
		bad.append("to_hover held all the way back: %s, drive_mode %.4f in a frame" % [seen.anims, seen.step])
	check(bad.is_empty(), "test_a_call_the_car_already_follows_changes_nothing", "%s: %d cases and two held keys %s" % [kind, cases.size(), bad])


## drive_mode can be set in the Inspector anywhere from 0 to 1. A call turns the wheels on from where they are.
func test_a_car_set_part_way_turns_from_where_its_wheels_are(kind: String, turn: int) -> void:
	var bad := []
	for start in [0.3, 0.5, 0.9, 1.0]:
		for call in [Modes.to_drive, Modes.to_hover]:
			fresh_car(kind, start)
			await play([10, call])
			var to_road: bool = call == Modes.to_drive
			var want: Array = ([] if start == 1.0 else ["wheels_pivot", "road_landing"]) if to_road else ["wheels_pivot"]
			if not (seen.anims == want and seen.step <= STEP_FRAMES / turn and at_rest(1.0 if to_road else 0.0)):
				bad.append("from %s %s: %s, drive_mode %.4f in a frame" % [start, "to_drive" if to_road else "to_hover", seen.anims, seen.step])
	check(bad.is_empty(), "test_a_car_set_part_way_turns_from_where_its_wheels_are",
		"%s: from drive_mode 0.3, 0.5, 0.9 and 1 (a parked car), each way %s" % [kind, bad])


func test_a_change_of_mind_never_jumps_and_answers_at_once(kind: String, plain: Dictionary, turn: int, landing: int) -> void:
	var D := Modes.to_drive
	var H := Modes.to_hover
	var plans := [[D, H], [H, D], [D, 1, H], [D, 1, H, 1, D], [D, "rest", 5, H, 1, D, 1, H],
		[D, 1, H, 1, D, 1, H, 1, D, 1, H, 1, D], [D, 2, H, 2, D, 2, H, 2, D, 2, H]]
	for f in range(0, turn, 3): # during the turn down, and during the turn back up
		plans.append([D, "rest", H, f, D])
		for later in [1, 3, 6, 24, "rest"]:
			plans.append([D, f, H, later, D])
			plans.append([D, "rest", H, f, D, later, H])
	for f in range(1, landing + 2): # at every frame of the landing
		for later in [1, 2, 3, 4, 5, 6, 12, 24, "rest"]:
			plans.append([D, turn + f, H, later, D])
			plans.append([D, turn + f, H, later, H])
		plans.append([D, turn + f, H])
		plans.append([D, turn + f, H, 1, D, 1, H])
	for f in [1, landing / 3, landing * 2 / 3]: # up from a landing, down again at each frame while its springs settle, then up
		for later in range(2, turn / 3):
			plans.append([D, turn + f, H, later, D, 1, H])
	var bad := []
	var fastest := 0.0
	var quickest := 0.0
	var slowest_answer := 0
	for plan in plans:
		fresh_car(kind)
		await play(plan)
		var to_road: bool = seen.last_call == D
		var lands: bool = seen.since_last.has("road_landing") == to_road
		fastest = maxf(fastest, seen.move)
		quickest = maxf(quickest, seen.step)
		slowest_answer = maxi(slowest_answer, seen.answer - answer_wait(turn))
		if not (lands and at_rest(1.0 if to_road else 0.0) and smooth(plain, turn) and answered(turn)):
			bad.append("%s: %s, body %.4f m and drive_mode %.4f in a frame, answered after %d frames (at most %d)"
				% [describe(plan), seen.anims, seen.move, seen.step, seen.answer, ANSWER_FRAMES + answer_wait(turn)])
	check(bad.is_empty(), "test_a_change_of_mind_never_jumps_and_answers_at_once",
		"%s: %d changes of mind each end at rest in the mode of the last call and land only on the way to the road; the body moves at most %.4f m a frame (a landing: %.4f), drive_mode at most %.4f (%.1f frames of the turn), and the wheels answer within %d frames of the call or of the end of its wait %s"
		% [kind, plans.size(), fastest, plain.move, quickest, quickest * turn, slowest_answer, bad.slice(0, 4) + ([] if bad.size() <= 4 else ["... %d more" % (bad.size() - 4)])])


## The wheels move at the speed of the car's AnimationPlayer, which a game may change (a car in slow motion) or set to
## 0 (a car stopped in time). A to_drive that waits for the springs of a landing cut short waits as long as the wheels
## take to hide them, at any speed, even one that changes during the wait; and on a stopped car no call moves the body.
func test_a_waiting_car_follows_the_speed_of_its_animations(kind: String, plain: Dictionary, turn: int) -> void:
	var D := Modes.to_drive
	var H := Modes.to_hover
	var bad := []
	# slowed down for the change of mind, and back to full speed right after the call: the wheels answer at full speed
	for slow in [0.25, 0.1]:
		fresh_car(kind)
		await play([D, turn + 5, speed(slow), H, 1, D, speed(1.0)])
		if not (seen.since_last.has("road_landing") and at_rest(1.0) and smooth(plain, turn) and answered(turn)):
			bad.append("at speed %s, then 1 after the call: %s, body %.4f m and drive_mode %.4f in a frame, answered after %d frames (at most %d)"
				% [slow, seen.since_last, seen.move, seen.step, seen.answer, ANSWER_FRAMES + answer_wait(turn)])
	# stopped while it lifts off from a landing cut short, calls, then going again
	for calls in [[D, 10, D], [D, 10, H], [H]]:
		fresh_car(kind)
		await play([D, turn + 5, H, 1, speed(0.0)] + calls + [10, speed(1.0)])
		var to_road: bool = calls[-1] == D
		if not (seen.since_last.has("road_landing") == to_road and at_rest(1.0 if to_road else 0.0) and smooth(plain, turn)):
			bad.append("stopped, then %s: %s, body %.4f m and drive_mode %.4f in a frame" % [describe(calls), seen.since_last, seen.move, seen.step])
	check(bad.is_empty(), "test_a_waiting_car_follows_the_speed_of_its_animations",
		"%s: slowed to 0.25 and 0.1 then back to 1 during the wait; stopped, then D D, D H or H %s" % [kind, bad])


## A to_drive that waits for the springs of a landing cut short belongs to the wheels: it waits while the car is out
## of the scene, follows the pause mode of the AnimationPlayer that moves them, and goes when the car is freed. More
## calls meanwhile pile nothing up, a saved scene stores none of it, and nothing of it is kept once it has looked.
func test_a_waiting_car_can_leave_the_scene_pause_or_be_freed(kind: String, turn: int) -> void:
	var D := Modes.to_drive
	var H := Modes.to_hover
	var waits := [D, turn + 5, H, 1, D] # back up during the landing, then to the road again before the springs hide
	var bad := []
	# out of the scene for a second, then back
	fresh_car(kind)
	await play(waits, false)
	root.remove_child(car)
	for i in fps:
		await process_frame
	root.add_child(car)
	await until_still()
	if not (seen.since_last.has("road_landing") and at_rest(1.0)):
		bad.append("taken out of the scene and back: %s, drive_mode %s" % [seen.since_last, param("drive_mode", 0.0)])
	# called while it is out of the scene
	fresh_car(kind)
	await play(waits.slice(0, -1), false)
	root.remove_child(car)
	await play([D, 30], false) # frames pass, the car does not take part
	root.add_child(car)
	await until_still()
	if not (seen.since_last.has("road_landing") and at_rest(1.0)):
		bad.append("to_drive while out of the scene: %s, drive_mode %s" % [seen.since_last, param("drive_mode", 0.0)])
	# a paused game: wheels paused with it wait with it; wheels that run through the pause land during the pause, whether
	# the whole car runs or only its AnimationPlayer
	for runs in ["", "the car", "its AnimationPlayer"]:
		fresh_car(kind)
		if runs == "the car":
			car.process_mode = Node.PROCESS_MODE_ALWAYS
		elif runs == "its AnimationPlayer":
			player.process_mode = Node.PROCESS_MODE_ALWAYS
		await play(waits, false)
		paused = true
		var mode: float = param("drive_mode", 0.0)
		if runs:
			await until_still()
			if not (seen.since_last.has("road_landing") and at_rest(1.0)):
				bad.append("%s running through a pause: %s, drive_mode %s" % [runs, seen.since_last, param("drive_mode", 0.0)])
		else:
			for i in turn: # a game that runs through its pause and keeps calling: one look waits, not one per call
				H.call(car)
				D.call(car)
				await process_frame
			if param("drive_mode", 0.0) != mode or get_processed_tweens().size() > 1:
				bad.append("paused, H and D every frame: drive_mode went from %s to %s, %d tweens wait" % [mode, param("drive_mode", 0.0), get_processed_tweens().size()])
		paused = false
		await until_still()
		if not (seen.since_last.has("road_landing") and at_rest(1.0)):
			bad.append("after the pause (%s): %s, drive_mode %s" % [runs if runs else "all paused", seen.since_last, param("drive_mode", 0.0)])
	# saved while it waits (from a pause menu): the car, written as text, carries no more metadata than a plain car (it
	# stays a plain node, with nothing of the helper on it), and it reads back and loads without an error
	var plain: Node = load("res://assets/flying_cars/%s.tscn" % kind).instantiate()
	var plain_metadata := saved(plain).count("metadata/")
	plain.free()
	fresh_car(kind)
	await play(waits, false)
	var text := saved(car)
	if text.count("metadata/") != plain_metadata:
		bad.append("saved while it waits: the car carries %d metadata, a plain car %d" % [text.count("metadata/"), plain_metadata])
	var loaded = str_to_var(text)
	if loaded is PackedScene:
		loaded.instantiate().free()
	else:
		bad.append("saved while it waits: the scene does not read back")
	await until_still()
	# a game that pauses every tween while the car waits (a global tween pause), then calls again: the car still goes
	fresh_car(kind)
	await play(waits, false)
	for tween in get_processed_tweens():
		tween.pause()
	await play([D])
	if not (seen.since_last.has("road_landing") and at_rest(1.0)):
		bad.append("every tween paused, then D: %s, drive_mode %s" % [seen.since_last, param("drive_mode", 0.0)])
	# the same, but the player changes their mind before the game plays its tweens again: the look it paused lets the
	# car be, and the car stays in hover
	fresh_car(kind)
	await play(waits, false)
	var paused_looks := get_processed_tweens()
	for tween in paused_looks:
		tween.pause()
	var play_them_again := func(_car: MeshInstance3D) -> void:
		for tween in paused_looks:
			tween.play()
	await play([D, H, 2, play_them_again])
	if seen.since_last.has("road_landing") or not at_rest(0.0):
		bad.append("every tween paused, then D and H, then played again: %s, drive_mode %s" % [seen.since_last, param("drive_mode", 0.0)])
	paused_looks.clear()
	# a look that has looked is let go at once: cars that wait again and again keep nothing
	fresh_car(kind)
	await play(waits, false)
	var looks := waiting_looks()
	await until_still()
	if looks.is_empty() or looks.any(func(look: WeakRef) -> bool: return look.get_ref() != null):
		bad.append("a look kept after it looked (%d looks seen waiting)" % looks.size())
	# freed while it waits: test_no_call_logs_an_error then sees whether that logged an error. Its look is let go by the
	# time another car waits, so cars that come and go keep nothing
	fresh_car(kind)
	await play(waits, false)
	looks = waiting_looks()
	car.free()
	car = null
	for i in turn:
		await process_frame
	fresh_car(kind)
	await play(waits, false)
	if looks.is_empty() or looks.any(func(look: WeakRef) -> bool: return look.get_ref() != null):
		bad.append("the look of a car freed while it waited is kept (%d looks seen waiting)" % looks.size())
	await until_still()
	check(bad.is_empty(), "test_a_waiting_car_can_leave_the_scene_pause_or_be_freed",
		"%s: out of the scene for a second, called out of the scene, paused, run through a pause by the car or by its AnimationPlayer, saved, every tween paused (then D, or D and H), let go after looking, freed %s" % [kind, bad])


## What saving a node as a scene (a .tscn file) writes, as text.
func saved(node: Node) -> String:
	var scene := PackedScene.new()
	scene.pack(node)
	return var_to_str(scene)


## Weak references to the tweens that wait in the scene tree: they show whether anything still holds them.
func waiting_looks() -> Array:
	return get_processed_tweens().map(func(tween: Tween) -> WeakRef: return weakref(tween))


## FlyingCarModes drives only the small and sport car. A high-tech car has no animations: a call says so, once per
## call, and leaves the car as it is (the two errors below are expected).
func test_a_car_without_animations_is_refused() -> void:
	errors.take()
	var other: MeshInstance3D = load("res://assets/flying_cars/high_tech_car.tscn").instantiate()
	root.add_child(other)
	Modes.to_drive(other)
	Modes.to_hover(other)
	await process_frame
	var logged := errors.take()
	check(logged.size() == 2 and logged.all(func(e: String) -> bool: return "no AnimationPlayer" in e) and other.get_instance_shader_parameter("drive_mode") == null,
		"test_a_car_without_animations_is_refused", "high_tech_car: %s" % [logged])
	other.free()


# --- helpers ---------------------------------------------------------------------------------------------


## 1 / the length of a frame, or 0 if the frames differ in length (no --fixed-fps).
func measured_frame_rate() -> float:
	var lengths := []
	for i in 6:
		await process_frame
		lengths.append(root.get_process_delta_time())
	lengths.pop_front() # the frame that starts the clock
	if lengths.max() - lengths.min() > 1e-6:
		return 0.0
	return roundf(1.0 / lengths[0])


func fresh_car(kind: String, drive_mode := 0.0) -> void:
	if car:
		car.free()
	car = load("res://assets/flying_cars/%s.tscn" % kind).instantiate()
	root.add_child(car)
	if drive_mode != 0.0:
		car.set_instance_shader_parameter("drive_mode", drive_mode)
	player = car.get_node("AnimationPlayer")


func frames_of(animation: String) -> int:
	return int(round(player.get_animation(animation).length * fps))


## Plays a list of steps: Modes.to_drive or Modes.to_hover is a call, made on the car; any other Callable is something
## else the game does to the car; a number lets that many frames pass; "rest" waits until the player stops. Then, if
## `settle`, waits until it stops. Fills `seen`.
func play(steps: Array, settle := true) -> void:
	seen = {"anims": [], "since_last": [], "frames": 0, "frames_since_last": 0, "move": 0.0, "step": 0.0, "last": body(),
		"mode": param("drive_mode", 0.0), "last_call": Callable(), "mode_at_call": 0.0, "springs_at_call": Vector3.ZERO, "answer": -1,
		"moved_away": false, "playing": now_playing()}
	for step in steps:
		if step is Callable and (step == Modes.to_drive or step == Modes.to_hover):
			seen.since_last = []
			seen.frames_since_last = 0
			seen.last_call = step
			seen.mode_at_call = param("drive_mode", 0.0)
			seen.springs_at_call = param("suspension", Vector3.ZERO)
			seen.answer = -1
			seen.moved_away = false
			step.call(car)
		elif step is Callable:
			step.call(car)
		elif step is String:
			await until_still()
		else:
			for i in step:
				await frame()
	if settle:
		await until_still()


func held(call: Callable, frames: int) -> Array:
	var steps := []
	for i in frames:
		steps.append_array([call, 1])
	return steps


## A step that sets the speed of the car's AnimationPlayer, as a game in slow motion would.
func speed(scale: float) -> Callable:
	return func(c: MeshInstance3D) -> void: (c.get_node("AnimationPlayer") as AnimationPlayer).speed_scale = scale


func until_still() -> void:
	var n := 0
	while player.is_playing() and n < 3000:
		await frame()
		n += 1


func frame() -> void:
	await process_frame
	var playing := now_playing()
	var animation: String = playing[0]
	var again: bool = animation == seen.playing[0] and playing[2] == seen.playing[2] and playing[1] < seen.playing[1] - 0.0001 # started over
	for list in [seen.anims, seen.since_last]:
		if animation != "" and (list.is_empty() or list[-1] != animation or again):
			list.append(animation)
	seen.playing = playing
	seen.frames += 1
	seen.frames_since_last += 1
	var now := body()
	for key in now:
		seen.move = maxf(seen.move, absf(now[key] - seen.last[key]))
	seen.last = now
	var mode: float = param("drive_mode", 0.0)
	var to_road: bool = seen.last_call == Modes.to_drive
	if seen.answer < 0 and (mode > seen.mode if to_road else mode < seen.mode):
		seen.answer = seen.frames_since_last
	elif seen.answer < 0 and (mode < seen.mode if to_road else mode > seen.mode):
		seen.moved_away = true
	seen.step = maxf(seen.step, absf(mode - seen.mode))
	seen.mode = mode


## [the animation playing, how far into it in the direction it plays, that direction], or ["", 0, 0] when the player stops.
func now_playing() -> Array:
	if not player.is_playing():
		return ["", 0.0, 0.0]
	var position := player.current_animation_position
	var forward := player.get_playing_speed() > 0.0
	return [String(player.current_animation), position if forward else player.current_animation_length - position, 1.0 if forward else -1.0]


## The body never moved faster than in a plain landing, nor the wheels by more than STEP_FRAMES of the turn, in a frame.
func smooth(plain: Dictionary, turn: int) -> bool:
	return seen.move <= plain.move * SLACK and seen.step <= STEP_FRAMES / turn


## The frames the last call may wait: a to_drive on the way back up waits until the springs of a landing cut short
## are hidden, if they still move.
func answer_wait(turn: int) -> int:
	var waits: bool = seen.last_call == Modes.to_drive and seen.springs_at_call != Vector3.ZERO and seen.mode_at_call > springs_show
	return ceili((seen.mode_at_call - springs_show) * turn) if waits else 0


## The wheels moved toward the mode of the last call soon enough, unless they were there already and stayed.
func answered(turn: int) -> bool:
	var target := 1.0 if seen.last_call == Modes.to_drive else 0.0
	return (seen.mode_at_call == target and not seen.moved_away) or (seen.answer >= 0 and seen.answer <= ANSWER_FRAMES + answer_wait(turn))


## How far the body has sunk over each wheel, as the shaders draw it: the springs show from springs_show to 1.
func body() -> Dictionary:
	var springs: Vector3 = param("suspension", Vector3.ZERO)
	var shown := smoothstep(springs_show, 1.0, param("drive_mode", 0.0))
	var out := {}
	for key in wheels:
		out[key] = (springs.x - springs.y * wheels[key].y + springs.z * wheels[key].x) * shown
	return out


## Stopped in that mode with the springs at rest. A setting never written reads null: the shaders then use 0.
func at_rest(drive_mode: float) -> bool:
	return not player.is_playing() and param("drive_mode", 0.0) == drive_mode and param("suspension", Vector3.ZERO) == Vector3.ZERO


func param(name: String, none: Variant) -> Variant:
	var value = car.get_instance_shader_parameter(name)
	return none if value == null else value


## Where the four wheels stand: x from the middle of their turn, z from their axle (the corners that turn).
func find_wheels(mesh: ArrayMesh) -> Dictionary:
	var sums := {}
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var custom: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		for i in vertices.size():
			if custom[i * 4 + 2] == 0.0:
				continue
			var key := ("front " if vertices[i].z < 0.0 else "rear ") + ("right" if custom[i * 4] > 0.0 else "left")
			sums[key] = sums.get(key, Vector3.ZERO) + Vector3(custom[i * 4], vertices[i].z, 1.0)
	var out := {}
	for key in sums:
		out[key] = Vector2(sums[key].x, sums[key].y) / sums[key].z
	return out


func describe(plan: Array) -> String:
	return " ".join(plan.map(func(s): return ("D" if s == Modes.to_drive else "H" if s == Modes.to_hover else "(game)") if s is Callable else str(s)))


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%d game frames a second, %s)" % ["PASS" if ok else "FAIL", name, fps, detail])
	failed = failed or not ok
