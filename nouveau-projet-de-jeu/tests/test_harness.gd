extends SceneTree
## What the rendered tests' harnesses (warp_harness.gd, climate_harness.gd) share: how a test passes or fails and
## the line it prints. A harness's begin() adds the logger with OS.add_logger(logged); a test file's _initialize()
## calls begin(), awaits run() for each test, then calls finish(TESTS).
## A test also fails when the engine logged an error or a warning while it ran, its frees included,
## and anything logged after the last test fails the file.
## Quits with 1 if a test fails or never reported.

const LoggedErrors := preload("res://tests/logged_errors.gd")

var failed := false
var reported := []
var logged := LoggedErrors.new()


## Runs one test, then waits a frame so that anything it queued is freed too. What the engine logged
## after the test's check, while it freed its nodes, fails that same test on a line of its own.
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
