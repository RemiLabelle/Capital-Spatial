extends SceneTree
## The harness that the warp's rendered tests, warp_test.gd and warp_look_test.gd, extend: the grey
## window behind their views, the views they make, the pictures they take and the lines they print.
## A test file's _initialize() calls begin(), awaits run() for each test, then calls finish(TESTS).
## A test also fails when the engine logged an error or a warning while it ran, its frees included,
## and anything logged after the last test fails the file.
## Quits with 1 if a test fails or never reported.

const VIEW := preload("res://assets/space/warp/warp_view.tscn")
const LoggedErrors := preload("res://tests/logged_errors.gd")
const STEP := 1.0 / 60.0

var failed := false
var reported := []
var logged := LoggedErrors.new()


## Arms the watchdog, counts what the engine logs from now on and puts a full-window grey
## (0.5, 0.5, 0.5) behind the views.
func begin() -> void:
	create_timer(300.0).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	OS.add_logger(logged)
	var grey := ColorRect.new()
	grey.color = Color(0.5, 0.5, 0.5)
	grey.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(grey)


## Runs one test, then waits a frame so that anything it queued is freed too. What the engine logged
## after the test's check, while it freed its views, fails that same test on a line of its own.
func run(test: Callable) -> void:
	await test.call()
	await process_frame
	fail_if_logged(func(late: String) -> String: return "FAIL  %s  (after its check%s)" % [test.get_method(), late])


## After the last test: every name in tests that never reported fails, and so does anything logged
## since the last test.
func finish(tests: Array) -> void:
	fail_unreported(tests)
	fail_if_logged(func(late: String) -> String: return "FAIL  after the last test  (%s)" % late.trim_prefix("; "))
	quit(1 if failed else 0)


func fail_unreported(tests: Array) -> void:
	for name in tests.filter(func(test: String) -> bool: return not reported.has(test)):
		print("FAIL  %s  (no result: script error)" % name)
		failed = true


## When the engine logged something since the last take(), prints line's words for it and fails.
func fail_if_logged(line: Callable) -> void:
	var late := logged.take()
	if not late.is_empty():
		print(line.call(late))
		failed = true


## The engine prints what it logged above the test's line; the line only counts it.
func check(ok: bool, name: String, detail: String) -> void:
	var errors := logged.take()
	var passed := ok and errors.is_empty()
	print("%s  %s  (%s%s)" % ["PASS" if passed else "FAIL", name, detail, errors])
	reported.append(name)
	failed = failed or not passed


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
