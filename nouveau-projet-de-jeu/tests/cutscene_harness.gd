extends SceneTree
## The harness every cutscene test extends: warp_harness.gd's pattern without its warp view and grey backdrop.
## A test file's _initialize() calls begin(), awaits one process_frame (the autoloads are ready only from then on),
## awaits run() for each test, then calls finish(TESTS).
## A test also fails when the engine logged an error or a warning while it ran, its frees included,
## and anything logged after the last test fails the file.
## After each test, and before quitting, it drains the .NET finalizers on the main thread: a scene a test frees leaves
## wrappers of the resources it shared for the finalizer thread to dispose, and the next test's instancing fetches the
## same cached resources at the same moment ("Handle is not initialized"); and at quit the engine would shut down with
## wrappers left to dispose ("ObjectDB instances were leaked" after the verdict). It also removes its logger first.
## Under coverlet (unit-tests/tools/crap.py --godot) it writes the coverage hits before quitting.
## Quits with 1 if a test fails or never reported.

const LoggedErrors := preload("res://tests/logged_errors.gd")

var failed := false
var reported := []
var logged := LoggedErrors.new()


## Arms the watchdog and counts what the engine logs from now on.
func begin() -> void:
	create_timer(300.0).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	OS.add_logger(logged)


## Runs one test, then waits a frame so that anything it queued is freed too. What the engine logged
## after the test's check, while it freed its nodes, fails that same test on a line of its own.
func run(test: Callable) -> void:
	await test.call()
	await process_frame
	fail_if_logged(func(late: String) -> String: return "FAIL  %s  (after its check%s)" % [test.get_method(), late])
	drain_finalizers()


## After the last test: every name in tests that never reported fails, and so does anything logged
## since the last test.
func finish(tests: Array) -> void:
	fail_unreported(tests)
	fail_if_logged(func(late: String) -> String: return "FAIL  after the last test  (%s)" % late.trim_prefix("; "))
	OS.remove_logger(logged)
	logged = null
	drain_finalizers()
	load("res://tests/CoverageFlush.cs").new().Flush()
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


## Runs every pending .NET finalizer now, on this thread.
func drain_finalizers() -> void:
	load("res://tests/CutsceneProbe.cs").new().DrainFinalizers()


## The start effect's pool player stops: a playback still on at quit() leaks.
func stop_effects() -> void:
	for player: Node in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer3D:
			player.stop()


## Waits until the Eve entry scene's Warmup has compiled the shaders (at once when it already has): a test that adds
## the real eve_entry.tscn awaits this before it checks or plays anything. A headless run waits one frame for it.
func await_warmup(scene: Node) -> void:
	var warmup := scene.get_node("Warmup")
	if not warmup.Done:
		await warmup.WarmedUp
		await process_frame # the continuation runs inside the signal's emission: a free there frees its emitter
