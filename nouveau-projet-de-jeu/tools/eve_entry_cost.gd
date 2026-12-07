extends SceneTree
## What the Eve entry cutscene costs to draw (spec Goal 11: every frame of a 1080p run under 16.7 ms, the sea and the
## clouds under 8.3 ms of GPU). It draws, so it runs with the GUI build, not headless, with vsync off:
## godot --path . --resolution 1920x1080 -s tools/eve_entry_cost.gd
## godot --path . --resolution 1920x1080 --rendering-driver opengl3_angle -s tools/eve_entry_cost.gd
## First, at each of the proof's moments (the run posed there with Timeline.seek(t, true) and paused), the median GPU
## time of FRAMES frames (readings of zero left out; on ANGLE it always reads 0, so it is reported as unavailable) and
## the median wall time of a frame. Then a whole-run pass on a new preview, every shader already compiled: `opening`
## played once from 0 s to its end with Engine.max_fps 0, the wall time of every frame between process frames (the
## first left out), and the frame count, p100, p99 and every frame over 16.7 ms with its run time.

const PREVIEW := "res://assets/cutscenes/eve_entry/eve_entry_preview.tscn"
const TIMELINE := "EveEntry/Timeline"
const MOMENTS := [0.3, 1.5, 2.6, 3.5, 5.0, 6.8, 8.5, 9.8, 10.4, 11.4, 12.5, 14.0]
const FRAMES := 120
# Frames drawn after posing a moment before it is timed, so what it brings in is settled.
const SETTLE_FRAMES := 30
# Waiting for the run to start (the warm-up comes first), in frames.
const START_FRAMES := 3600
const BUDGET_MS := 16.7
const GPU_BUDGET_MS := 8.3


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame # the autoloads are ready only from here
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	print("%s, %s, %d x %d, vsync off" % [RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version(), root.size.x, root.size.y])
	var preview := await start_run()
	if preview == null:
		printerr("the run never started")
		quit(1)
		return
	var timeline := preview.get_node(TIMELINE) as AnimationPlayer
	print("moment: median gpu ms (budget %.1f), median frame ms, over %d frames" % [GPU_BUDGET_MS, FRAMES])
	var over := 0
	for time: float in MOMENTS:
		timeline.seek(time, true)
		timeline.pause()
		for i in SETTLE_FRAMES:
			await process_frame
		var measured := await measure(viewport)
		var gpu: float = measured.x
		var text := "unavailable (reads 0)" if gpu <= 0.0 else "%.2f" % gpu
		if gpu > GPU_BUDGET_MS:
			over += 1
		print("%5.1f s: gpu %s, frame %.2f" % [time, text, measured.y])
	print("moments over the gpu budget: %d" % over)
	preview.free()
	await process_frame
	preview = await start_run()
	if preview == null:
		printerr("the second run never started")
		quit(1)
		return
	await whole_run(preview)
	quit(0)


## Adds a preview and waits, a frame at a time, until its run has started (after its warm-up). Null when it never does.
func start_run() -> Node:
	var preview: Node = load(PREVIEW).instantiate()
	root.add_child(preview)
	var timeline := preview.get_node(TIMELINE) as AnimationPlayer
	var frames := 0
	while not (timeline.is_playing() and timeline.current_animation == "opening") and frames < START_FRAMES:
		await process_frame
		frames += 1
	return preview if timeline.is_playing() else null


## (median gpu ms with the zero readings left out, median wall ms of a frame) over FRAMES frames.
func measure(viewport: RID) -> Vector2:
	var gpu := []
	var wall := []
	var last := Time.get_ticks_usec()
	for frame in FRAMES:
		await process_frame
		var now := Time.get_ticks_usec()
		wall.append((now - last) / 1000.0)
		last = now
		var reading := RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		if reading > 0.0:
			gpu.append(reading)
	return Vector2(median(gpu), median(wall))


## Plays `opening` from the start to its end and prints the frame times of the whole run.
func whole_run(preview: Node) -> void:
	var timeline := preview.get_node(TIMELINE) as AnimationPlayer
	var times := []
	var at := []
	var last := Time.get_ticks_usec()
	var length := timeline.get_animation("opening").length
	while timeline.is_playing():
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		# After the last frame the timeline has stopped: reading its position then logs an error.
		at.append(timeline.current_animation_position if timeline.is_playing() else length)
		last = now
	# The run's first frame is left out: its time includes whatever the run started with.
	times = times.slice(1)
	at = at.slice(1)
	var sorted := times.duplicate()
	sorted.sort()
	var p99: float = sorted[mini(sorted.size() - 1, ceili(0.99 * sorted.size()) - 1)]
	print("whole run: %d frames (the first left out), p100 %.2f ms, p99 %.2f ms, budget %.1f ms"
		% [times.size(), sorted[-1], p99, BUDGET_MS])
	var late := 0
	for i in times.size():
		if times[i] > BUDGET_MS:
			late += 1
			print("  over: %.2f ms at run time %.3f s" % [times[i], at[i]])
	print("frames over %.1f ms: %d" % [BUDGET_MS, late])


func median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]
