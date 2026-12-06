extends SceneTree
## What Ève's sea costs for reading the depth texture, the cost Task 12's ruling took on to hide the end of the ground:
## the time Ève's surface scene takes to draw a frame from each view of tools/surface_pictures.gd, with the sea as it
## is, and with the same sea reading no depth, so the renderer copies none. That sea is deep blue everywhere, as a
## fog-only sea would be. It draws, so it runs with the GUI build, not headless, with vsync off:
## godot --path . -s tools/sea_cost.gd [--resolution <width>x<height>]
## For each view it prints the mean milliseconds per frame with each sea, over ROUNDS rounds of FRAMES frames that
## alternate between them, as the wall clock and the renderer measure it, and their difference: the depth read's cost.

const Pictures := preload("res://tools/surface_pictures.gd")
const SURFACE := "res://eve_surface.tscn"
const DEPTH_UNIFORM := "uniform sampler2D behind_depth : hint_depth_texture, filter_nearest;"
const DEPTH_READ := "texture(behind_depth, screen_uv).r"
const FAR := "1.0" # read for the depth instead: what lies behind the sea is as far as the camera sees
const SETTLE_FRAMES := 60 # frames drawn before each timing, so a swapped-in shader is compiled and settled
const FRAMES := 300
const ROUNDS := 3


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var scene: Node3D = load(SURFACE).instantiate()
	root.add_child(scene)
	var sea := scene.get_node("Land/Sea") as MeshInstance3D
	var deep := sea.material_override as ShaderMaterial
	var code := deep.shader.code
	if code.count(DEPTH_UNIFORM) != 1 or code.count(DEPTH_READ) != 1:
		printerr("the sea's shader no longer reads its depth as DEPTH_UNIFORM and DEPTH_READ say: update them")
		quit(1)
		return
	var blind := deep.duplicate() as ShaderMaterial
	blind.shader = Shader.new()
	blind.shader.code = code.replace(DEPTH_UNIFORM, "").replace(DEPTH_READ, FAR)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await physics_frame
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	print("%s, %s, %d x %d, vsync off" % [RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version(), root.size.x, root.size.y])
	print("view: ms per frame with the depth read / without it = its cost (wall clock; renderer cpu, gpu)")
	var costs := []
	var views := Pictures.views_of(scene.get_node("Land"))
	for view: String in views:
		camera.global_transform = views[view]
		var reading := Vector3.ZERO
		var blind_to := Vector3.ZERO
		for i in ROUNDS:
			sea.material_override = deep
			reading += await frame_times(viewport) / ROUNDS
			sea.material_override = blind
			blind_to += await frame_times(viewport) / ROUNDS
		costs.append(reading - blind_to)
		print("%s: %s / %s = %s" % [view, shown(reading), shown(blind_to), shown(reading - blind_to)])
	var mean := Vector3.ZERO
	for cost: Vector3 in costs:
		mean += cost / costs.size()
	print("mean cost over the views: %s" % shown(mean))
	quit(0)


## The mean milliseconds per frame over FRAMES frames: (wall clock, renderer's cpu, renderer's gpu).
func frame_times(viewport: RID) -> Vector3:
	for frame in SETTLE_FRAMES:
		await process_frame
	var total := Vector3.ZERO
	var start := Time.get_ticks_usec()
	for frame in FRAMES:
		await process_frame
		total += Vector3(0.0, RenderingServer.viewport_get_measured_render_time_cpu(viewport),
			RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	total.x = (Time.get_ticks_usec() - start) / 1000.0
	return total / FRAMES


func shown(times: Vector3) -> String:
	return "%.3f (%.3f, %.3f)" % [times.x, times.y, times.z]
