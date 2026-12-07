extends "res://tests/climate_harness.gd"
## What the climate effects cost, against the budget of the design (docs/superpowers/specs/2026-12-06-climate-events-design.md,
## "Budget"). It draws, so it runs with the GUI build, not headless, with vsync off:
## dotnet build "Nouveau projet de jeu.sln"
## godot --path . --resolution 1920x1080 -s tools/climate_cost.gd [--rendering-driver opengl3_angle]
## Nothing else may use the GPU while it runs. The harness's Engine.time_scale 0 holds Ève's sea still, so an effect
## moves only through Advance().
##
## Drawing cases: for each, the render time (renderer cpu and gpu) and the wall clock of a frame with the effect shown, and
## of the same view with it hidden, over ROUNDS rounds of FRAMES frames after SETTLE_FRAMES settled ones, the two variants
## alternating; the medians, and what the effect adds. The effect's sky tint stays in both variants (hiding the effect
## leaves the tinted Environment), so a frame that writes the sky shows its radiance bake in the effect's frames only
## through the Advance() it makes. A case that moves the clock hovers it, each frame by HOVER s one way then back, so
## that the effect does its per-frame work and the sky is written when the mood changes; the held case moves nothing.
## The Play() frame: Play() itself on the wall clock and the frame drawn after it, over PLAY_RUNS runs of a fresh effect.
## The reading: PlaceReading's read of the place, which Play() makes once, on a fresh effect each time.
## The budget's figures are printed beside what was measured. The wall clock deltas of the ANGLE run are the ones held to it.

const WAVE_SPAWN_NAME := "ClimateSpawn4"
const STORM_SPAWN_NAME := "ClimateSpawn1"
const WARNING := 10.0 # s: both events' warning, W of the budget
const STORM_AT := WARNING + 10.0 # s: the sandstorm, well into its active phase
const WAVE_AT := WARNING + 0.78 # s: the wave at the crash, its face high over the beach
const STORM_HOVER := 0.1 # s
const WAVE_HOVER := 0.005 # s
const BEACH_X := -2.9 # m: the beach eye's distance inland of the waterline (the crest is on it at WAVE_AT), along the shore frame's x
const BEACH_LOOK_HEIGHT := 4.0 # m above the sea: where the beach eye looks on the crest
const INSIDE := Vector3(-4.0, 1.7, 3.0) # m: the eye inside the zone, from the sandstorm's centre
const INSIDE_LOOK := Vector3(-10.0, 0.5, 0.0) # m: where it looks from there, upwind
const SETTLE := 60 # frames drawn before each timing
const FRAMES := 300
const ROUNDS := 3
const PLAY_RUNS := 6
const READING_RUNS := 12
const BAND_FRAMES := 32 # frames of 1/60 s: a little past the 0.5 s by which the patch is read
const AFTER := 600.0 # s: past Gone
const BUDGET_EYE := 0.3 # ms of gpu, from 28 m at eye level
const BUDGET_INSIDE := 0.5 # ms of gpu, inside the zone
const BUDGET_BEACH := 0.6 # ms of gpu, on the beach facing the wave (ruling AD: the patch's own per-pixel work is 0.54)
const BUDGET_ANGLE := 0.5 # ms of wall clock on ANGLE
const BUDGET_PLAY_STORM := 8.0 # ms of frame time
const BUDGET_PLAY_WAVE := 9.0 # ms of frame time (ruling AD)
const BUDGET_READING := 4.0 # ms

var viewport: RID
var table := []


func _initialize() -> void:
	begin()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await process_frame # the window takes its size
	print("%s, %s, %s, window %s, vsync off, %s build" % [RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version(), RenderingServer.get_current_rendering_driver_name(),
		DisplayServer.window_get_size(), "Debug" if OS.is_debug_build() else "Release"])
	await eve()
	await adam()
	report()
	quit(0)


## The tidal wave on Ève: its Play() frames and its reading, then the two cases.
func eve() -> void:
	var surface := await new_surface("eve")
	await warm_up(surface)
	var wave := new_effect(surface, "tidal_wave", WAVE_SPAWN_NAME)
	place_eye(wave, -0.8)
	await settle(SETTLE)
	await play_frames("wave", wave, BUDGET_PLAY_WAVE)
	await reading_times("wave", surface, "tidal_wave", WAVE_SPAWN_NAME)
	band_times("wave patch band", wave)
	wave.Play()
	go_on(wave, WAVE_AT)
	await settle(SETTLE)
	await compare("wave at W + 0.78, eye", wave, WAVE_HOVER, BUDGET_EYE)
	var to_world := Basis(Vector3.UP, wave.ReadingShoreAngle())
	var beach := wave.to_global(to_world * Vector3(BEACH_X, 0.0, 0.0))
	var crest := wave.to_global(Vector3(0.0, sea_height(surface, wave) + BEACH_LOOK_HEIGHT, 0.0))
	look(surface, Vector3(beach.x, ground_height(wave, beach) + EYE_HEIGHT, beach.z), crest)
	await compare("wave at W + 0.78, beach", wave, WAVE_HOVER, BUDGET_BEACH)
	surface.free()
	await process_frame


## The sandstorm on Adam: its Play() frames and its reading, then the three cases.
func adam() -> void:
	var surface := await new_surface("adam")
	await warm_up(surface)
	var storm := new_effect(surface, "sandstorm", STORM_SPAWN_NAME)
	place_eye(storm, 0.8)
	await settle(SETTLE)
	await play_frames("storm", storm, BUDGET_PLAY_STORM)
	await reading_times("storm", surface, "sandstorm", STORM_SPAWN_NAME)
	storm.Play()
	go_on(storm, STORM_AT)
	await settle(SETTLE)
	await compare("sandstorm at W + 10, eye", storm, STORM_HOVER, BUDGET_EYE)
	await compare("sandstorm held at W + 10, eye", storm, 0.0, BUDGET_EYE)
	var at := storm.to_global(INSIDE)
	look(surface, at, at + storm.global_basis * INSIDE_LOOK)
	await compare("sandstorm at W + 10, inside", storm, STORM_HOVER, BUDGET_INSIDE)
	surface.free()
	await process_frame


## A ClimateWarmup in the surface, which then draws its frames before anything else does.
func warm_up(surface: Node3D) -> void:
	var warmup: Node = load("res://scripts/climate/ClimateWarmup.cs").new()
	warmup.name = "ClimateWarmup"
	surface.add_child(warmup)
	await settle(SETTLE)


## The effect's frames with it shown and hidden, alternating over ROUNDS rounds; prints and records the medians. `hover` 0
## moves nothing. Each round's frames are timed from the one before.
func compare(label: String, effect: Node3D, hover: float, budget: float) -> void:
	var shown := {"wall": [], "cpu": [], "gpu": []}
	var hidden := {"wall": [], "cpu": [], "gpu": []}
	for _round in ROUNDS:
		effect.visible = true
		await run_frames(effect, hover, true, shown)
		effect.visible = false
		await run_frames(effect, hover, false, hidden)
	effect.visible = true
	var row := {"case": label, "budget": budget, "hover": hover}
	for key: String in ["wall", "cpu", "gpu"]:
		row[key + "_with"] = median(shown[key])
		row[key + "_without"] = median(hidden[key])
		row[key] = row[key + "_with"] - row[key + "_without"]
	table.append(row)
	print("%s: gpu %.3f / %.3f = %+.3f, cpu %.3f / %.3f = %+.3f, wall %.3f / %.3f = %+.3f ms (with / without = what it adds)" % [
		label, row.gpu_with, row.gpu_without, row.gpu, row.cpu_with, row.cpu_without, row.cpu, row.wall_with,
		row.wall_without, row.wall])


## SETTLE frames, then FRAMES timed ones, into `into`'s lists. A shown variant moves the effect's clock by `hover` and back.
func run_frames(effect: Node3D, hover: float, with_effect: bool, into: Dictionary) -> void:
	for i in SETTLE + FRAMES:
		if with_effect and hover > 0.0:
			effect.Advance(hover if i % 2 == 0 else -hover)
		var last := Time.get_ticks_usec()
		await process_frame
		if i >= SETTLE:
			into.wall.append((Time.get_ticks_usec() - last) / 1000.0)
			into.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport))
			into.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))


## PLAY_RUNS runs of the effect: Play() on the wall clock, then the frame drawn after it (wall and gpu), then to Gone.
## The first run is the first of the process after the warm-up; the others are on a warm JIT.
func play_frames(label: String, effect: Node3D, budget: float) -> void:
	var calls := []
	var frames := []
	var gpus := []
	for _n in PLAY_RUNS:
		var started := Time.get_ticks_usec()
		effect.Play()
		var played := Time.get_ticks_usec()
		await process_frame
		var drawn := Time.get_ticks_usec()
		calls.append((played - started) / 1000.0)
		frames.append((drawn - started) / 1000.0)
		gpus.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		effect.Advance(AFTER)
		await settle(SETTLE)
	var rest_calls := calls.slice(1)
	var rest_frames := frames.slice(1)
	print("%s Play() frame: first %.1f ms (Play() %.1f ms, gpu %.2f); later median %.1f ms (Play() %.1f ms); all runs %s" % [
		label, frames[0], calls[0], gpus[0], median(rest_frames), median(rest_calls), ", ".join(frames.map(func(f): return "%.1f" % f))])
	table.append({"case": "%s Play() frame" % label, "first": frames[0], "first_call": calls[0], "later": median(rest_frames),
			"later_call": median(rest_calls), "budget": budget})


## The reading alone: what Play() makes of the place at once (the zone and the faces; a wave's patch is read later, in
## bands, see band_times), on a fresh effect each of READING_RUNS times (a played effect
## keeps its reading). The first is after the Play() runs above, so the assembly is warm.
func reading_times(label: String, surface: Node3D, kind: String, spawn: String) -> void:
	var times := []
	for _n in READING_RUNS:
		var fresh := new_effect(surface, kind, spawn)
		var started := Time.get_ticks_usec()
		fresh.ReadingAtPlay()
		times.append((Time.get_ticks_usec() - started) / 1000.0)
		fresh.free()
	print("%s reading: first %.2f ms, median %.2f ms, worst %.2f ms" % [label, times[0], median(times.slice(1)), maximum(times)])
	table.append({"case": "%s reading" % label, "first": times[0], "median": median(times.slice(1)), "worst": maximum(times),
			"budget": BUDGET_READING})


## The rest of the reading, which a wave makes in bands over the frames after Play(): the Advance() of each of BAND_FRAMES
## frames of 1/60 s, which take the patch's rows up to PatchReadBy. Its cost is the median and the worst of those frames.
func band_times(label: String, effect: Node3D) -> void:
	effect.Play()
	var times := []
	for _n in BAND_FRAMES:
		var started := Time.get_ticks_usec()
		effect.Advance(STEP)
		times.append((Time.get_ticks_usec() - started) / 1000.0)
	effect.Advance(AFTER)
	print("%s: median %.2f ms, worst %.2f ms, over %d frames (the Advance() of each, the patch's rows read in bands)" % [
		label, median(times), maximum(times), BAND_FRAMES])
	table.append({"case": label, "first": times[0], "median": median(times), "worst": maximum(times), "budget": BUDGET_READING})


## The table, as a markdown table for a commit message, with each measure against its budget.
func report() -> void:
	print("")
	print("| case | gpu with | gpu without | gpu adds | wall adds | cpu adds | budget | holds |")
	print("|---|---|---|---|---|---|---|---|")
	for row in table:
		if row.has("gpu"):
			var holds := "gpu %s" % ("yes" if row.gpu <= row.budget else "NO")
			if is_angle():
				holds = "wall %s" % ("yes" if row.wall <= BUDGET_ANGLE else "NO")
			print("| %s | %.3f | %.3f | %+.3f | %+.3f | %+.3f | %.1f | %s |" % [row.case, row.gpu_with, row.gpu_without,
					row.gpu, row.wall, row.cpu, row.budget, holds])
	for row in table:
		if row.has("later"):
			print("%s: first %.1f ms (Play() %.1f), later median %.1f ms (Play() %.1f), budget %.0f ms: %s" % [row.case,
					row.first, row.first_call, row.later, row.later_call, row.budget, "yes" if row.later <= row.budget else "NO"])
		elif row.has("median"):
			print("%s: first %.2f ms, median %.2f ms, worst %.2f ms, budget %.0f ms: %s" % [row.case, row.first,
					row.median, row.worst, row.budget, "yes" if row.median <= row.budget else "NO"])


func median(values: Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0


func maximum(values: Array) -> float:
	var top := 0.0
	for value: float in values:
		top = maxf(top, value)
	return top
