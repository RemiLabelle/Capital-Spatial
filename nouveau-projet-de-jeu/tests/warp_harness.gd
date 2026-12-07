extends "res://tests/test_harness.gd"
## The harness that the warp's rendered tests, warp_test.gd and warp_look_test.gd, extend: the grey
## window behind their views, the views they make and the pictures they take. How a test passes, fails
## and prints its line comes from test_harness.gd.
## A test file's _initialize() calls begin(), awaits run() for each test, then calls finish(TESTS).

const VIEW := preload("res://assets/space/warp/warp_view.tscn")
const STEP := 1.0 / 60.0


## Arms the watchdog, counts what the engine logs from now on and puts a full-window grey
## (0.5, 0.5, 0.5) behind the views.
func begin() -> void:
	create_timer(300.0).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	OS.add_logger(logged)
	var grey := ColorRect.new()
	grey.color = Color(0.5, 0.5, 0.5)
	grey.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(grey)


## A new view on the whole window. By default it is disabled, so only advance() moves it.
## Both settings are made before add_child, as a scene that stores them would.
func new_view(render_scale := 1.0, mode := Node.PROCESS_MODE_DISABLED) -> WarpView:
	var view: WarpView = VIEW.instantiate()
	view.render_scale = render_scale
	view.process_mode = mode
	root.add_child(view)
	await process_frame
	return view


func shot(view: WarpView) -> Image:
	return await shot_of(view.get_node("Viewport"))


## The picture of the frame drawn after the last advance().
func shot_of(viewport: Viewport) -> Image:
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Counts steps rather than adding up seconds, which would overshoot by one step.
func run_to(warp: WarpTunnel, t: float) -> void:
	warp.play()
	go_on(warp, t)


func go_on(warp: WarpTunnel, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		warp.advance(STEP)


func pixels(image: Image) -> int:
	return image.get_width() * image.get_height()
