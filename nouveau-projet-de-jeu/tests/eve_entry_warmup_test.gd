extends "res://tests/cutscene_harness.gd"
## The Eve entry cutscene's first run does not hitch: the preview loads, its Warmup compiles the shaders, and then the
## whole run plays with no frame over 33 ms, the frames under the opening black included. It needs a window and a
## cold shader cache, so it is run by tests/run_eve_entry_warmup_test.sh <godot>, which runs it on GL and on ANGLE,
## each on a new user dir. The command it runs, on a copy of the project:
## godot --path . --resolution 1920x1080 -s tests/eve_entry_warmup_test.gd
## (with --rendering-driver opengl3_angle for ANGLE). It prints the slowest five frames of the run.

const PREVIEW := "res://assets/cutscenes/eve_entry/eve_entry_preview.tscn"
const TESTS := ["test_first_run_has_no_hitch"]
# The longest a frame may take, in milliseconds (a 30 fps frame).
const MOST_MS := 33.0
# How many of the slowest frames are printed, and the fewest frames a whole run holds (15.2 s at 30 fps, less a margin).
const REPORTED := 5
const FEWEST_FRAMES := 400
# How long the whole run may take at most, in seconds: the 15.2 s opening and what a slow start adds.
const GIVE_UP_SECONDS := 60.0


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	await run(test_first_run_has_no_hitch)
	finish(TESTS)


## From WarmedUp to the cutscene's Finished, every frame lasts at most MOST_MS ms (the time between two process
## frames, with vsync off); the five slowest are in the line.
func test_first_run_has_no_hitch() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var preview: Node = load(PREVIEW).instantiate()
	root.add_child(preview)
	var scene := preview.get_node("EveEntry")
	var ended := []
	scene.connect("Finished", func() -> void: ended.append(true))
	var started := Time.get_ticks_usec()
	var warmup := scene.get_node("Warmup")
	if not warmup.Done:
		await warmup.WarmedUp
	var warm_ms := (Time.get_ticks_usec() - started) / 1000.0
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	var frames := []
	var last := Time.get_ticks_usec()
	while ended.is_empty() and (last - started) / 1.0e6 < GIVE_UP_SECONDS:
		await process_frame
		var now := Time.get_ticks_usec()
		var at: float = timeline.current_animation_position if timeline.is_playing() else -1.0
		frames.append([(now - last) / 1000.0, frames.size(), at])
		last = now
	var slowest := frames.duplicate()
	slowest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var listed := slowest.slice(0, REPORTED).map(func(frame: Array) -> String:
		return "%.1f ms (frame %d, at %.2f s)" % [frame[0], frame[1], frame[2]])
	var worst: float = slowest[0][0] if not slowest.is_empty() else 0.0
	check(not ended.is_empty() and frames.size() >= FEWEST_FRAMES and worst <= MOST_MS, "test_first_run_has_no_hitch",
		"%s: warm-up took %.0f ms; run finished %s over %d frames; the slowest five: %s; at most %.0f ms allowed"
		% [DisplayServer.get_name(), warm_ms, not ended.is_empty(), frames.size(), ", ".join(listed), MOST_MS])
	stop_effects()
	preview.free()
