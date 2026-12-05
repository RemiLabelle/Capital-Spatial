extends Logger
## Counts the errors and warnings the engine logs, script errors included, so that a test fails on
## them instead of only printing them. A test file adds one with OS.add_logger() and calls take()
## as each test checks, again once the test has freed its views, and once after the last test. The
## engine may log from any thread, hence the lock.

var _count := 0
var _lock := Mutex.new()


func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
		_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	_lock.lock()
	_count += 1
	_lock.unlock()


## What was logged since the last take(), as words for a test's line: empty when nothing was.
func take() -> String:
	_lock.lock()
	var count := _count
	_count = 0
	_lock.unlock()
	return "" if count == 0 else "; the engine logged %d errors or warnings" % count
