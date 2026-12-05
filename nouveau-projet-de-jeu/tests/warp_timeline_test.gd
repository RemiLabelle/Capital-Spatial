extends SceneTree
## The timeline of the time warp is pure maths, so it needs no window.
## godot --headless --path . -s tests/warp_timeline_test.gd
## Quits with 1 if a test fails or never reported.

const TESTS := [
	"test_the_phases_follow_each_other",
	"test_the_stars_speed_up_then_slow_back_down",
	"test_the_tube_forms_and_unravels",
	"test_the_picture_stays_until_the_fade_then_is_gone",
	"test_nothing_jumps",
	"test_the_stars_travel_as_fast_as_the_speed_says",
	"test_before_play_every_value_is_finite",
	"test_durations_cannot_be_shorter_than_a_twentieth_of_a_second",
	"test_finished_is_found_once_between_two_moments",
	"test_the_far_end_sways_only_with_the_tube",
]
const WIDE := 16.0 / 9.0
const DEFAULT_BOUNDARIES := [0.0, 2.4, 5.6, 7.8, 9.2]
const CUSTOM_BOUNDARIES := [0.0, 1.0, 3.0, 6.0, 10.0]

var failed := false
var reported := []


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	test_the_phases_follow_each_other()
	test_the_stars_speed_up_then_slow_back_down()
	test_the_tube_forms_and_unravels()
	test_the_picture_stays_until_the_fade_then_is_gone()
	test_nothing_jumps()
	test_the_stars_travel_as_fast_as_the_speed_says()
	test_before_play_every_value_is_finite()
	test_durations_cannot_be_shorter_than_a_twentieth_of_a_second()
	test_finished_is_found_once_between_two_moments()
	test_the_far_end_sways_only_with_the_tube()
	for name in TESTS:
		if not reported.has(name):
			print("FAIL  %s  (no result: script error)" % name)
			failed = true
	quit(1 if failed else 0)


func test_the_phases_follow_each_other() -> void:
	var later := [WarpTimeline.Phase.FORM, WarpTimeline.Phase.TRAVEL, WarpTimeline.Phase.UNRAVEL,
			WarpTimeline.Phase.FADE, WarpTimeline.Phase.GONE]
	var misses := []
	for set in [[WarpTimeline.new(), DEFAULT_BOUNDARIES], [custom_timeline(), CUSTOM_BOUNDARIES]]:
		var timeline: WarpTimeline = set[0]
		var bounds: Array = set[1]
		for i in 5:
			var before: int = WarpTimeline.Phase.IDLE if i == 0 else later[i - 1]
			if timeline.phase_at(bounds[i] - 1e-6) != before or timeline.phase_at(bounds[i] + 1e-6) != later[i]:
				misses.append("boundary %s" % bounds[i])
		if timeline.phase_at(timeline.total()) != WarpTimeline.Phase.GONE or timeline.phase_at(1e9) != WarpTimeline.Phase.GONE:
			misses.append("gone at the end")
	check(misses.is_empty(), "test_the_phases_follow_each_other", "misses: %s" % [misses])


func test_the_stars_speed_up_then_slow_back_down() -> void:
	var w := WarpTimeline.new()
	var misses := []
	for t in [-1.0, 0.0, 7.8, 8.5, 100.0]:
		expect(misses, w.level(WarpTimeline.Channel.SPEED, t), 0.35, "idle speed at %s" % t)
	expect(misses, w.level(WarpTimeline.Channel.SPEED, 1.2), 2.58125, "ease-in at half")
	expect(misses, w.level(WarpTimeline.Channel.SPEED, 2.4), 18.2, "top at 2.4")
	expect(misses, w.level(WarpTimeline.Channel.SPEED, 4.0), 18.2, "top at 4.0")
	expect(misses, w.level(WarpTimeline.Channel.SPEED, 6.7), 2.58125, "ease-out at half")
	if not strictly(w, 0.0, 2.4, 1.0):
		misses.append("speed does not rise over form")
	if not strictly(w, 5.6, 7.8, -1.0):
		misses.append("speed does not fall over unravel")
	check(misses.is_empty(), "test_the_stars_speed_up_then_slow_back_down", "misses: %s" % [misses])


func test_the_tube_forms_and_unravels() -> void:
	var w := WarpTimeline.new()
	var misses := []
	for pair in [[-1.0, 0.0], [0.0, 0.0], [1.2, 0.5], [2.4, 1.0], [4.0, 1.0], [5.6, 1.0], [6.7, 0.5], [7.8, 0.0], [100.0, 0.0]]:
		expect(misses, w.level(WarpTimeline.Channel.TUNNEL, pair[0]), pair[1], "tunnel at %s" % pair[0])
	check(misses.is_empty(), "test_the_tube_forms_and_unravels", "misses: %s" % [misses])


func test_the_picture_stays_until_the_fade_then_is_gone() -> void:
	var w := WarpTimeline.new()
	var misses := []
	for pair in [[-1.0, 1.0], [0.0, 1.0], [4.0, 1.0], [7.8, 1.0], [8.5, 0.5]]:
		expect(misses, w.level(WarpTimeline.Channel.OPACITY, pair[0]), pair[1], "opacity at %s" % pair[0])
	for t in [w.total(), 100.0]:
		if w.level(WarpTimeline.Channel.OPACITY, t) != 0.0:
			misses.append("opacity at %s is not exactly 0" % t)
	check(misses.is_empty(), "test_the_picture_stays_until_the_fade_then_is_gone", "misses: %s" % [misses])


func test_nothing_jumps() -> void:
	var worst := 0.0
	for set in [[WarpTimeline.new(), DEFAULT_BOUNDARIES], [custom_timeline(), CUSTOM_BOUNDARIES]]:
		var timeline: WarpTimeline = set[0]
		for channel in [WarpTimeline.Channel.SPEED, WarpTimeline.Channel.TUNNEL, WarpTimeline.Channel.OPACITY]:
			for b in set[1]:
				worst = maxf(worst, absf(timeline.level(channel, b - 1e-6) - timeline.level(channel, b + 1e-6)))
	check(worst < 1e-3, "test_nothing_jumps", "largest jump %f" % worst)


func test_the_stars_travel_as_fast_as_the_speed_says() -> void:
	var w := WarpTimeline.new()
	var h := 1e-5
	var worst_travel := 0.0
	var worst_spin := 0.0
	for i in range(-20, 241):
		var t := i * 0.05
		var run := (w.travelled(100 + t + h, 100.0) - w.travelled(100 + t - h, 100.0)) / (2 * h)
		worst_travel = maxf(worst_travel, absf(run - w.level(WarpTimeline.Channel.SPEED, t)))
		var turn := (w.spin_angle(t + h) - w.spin_angle(t - h)) / (2 * h)
		worst_spin = maxf(worst_spin, absf(turn - w.spin_rate(t)))
	var misses := []
	if worst_travel >= 1e-3 or worst_spin >= 1e-3:
		misses.append("rates differ by %f (travel) and %f (spin)" % [worst_travel, worst_spin])
	expect(misses, w.area(WarpTimeline.Channel.SPEED, 9.2), 80.8675, "area of speed")
	expect(misses, w.spin_angle(9.2), 4.95, "spin angle at the end")
	check(misses.is_empty(), "test_the_stars_travel_as_fast_as_the_speed_says", "misses: %s" % [misses])


func test_before_play_every_value_is_finite() -> void:
	var w := WarpTimeline.new()
	var misses := []
	expect(misses, w.travelled(12.0, INF), 4.2, "travelled before play")
	if w.sway(-INF, WIDE) != Vector2.ZERO:
		misses.append("sway before play is %s" % w.sway(-INF, WIDE))
	expect(misses, w.spin_angle(-INF), 0.0, "spin angle before play")
	check(misses.is_empty(), "test_before_play_every_value_is_finite", "misses: %s" % [misses])


func test_durations_cannot_be_shorter_than_a_twentieth_of_a_second() -> void:
	var w := WarpTimeline.new()
	var misses := []
	w.form_seconds = 0.0
	expect(misses, w.form_seconds, 0.05, "form at 0")
	w.travel_seconds = -3.0
	expect(misses, w.travel_seconds, 0.05, "travel at -3")
	w.unravel_seconds = 0.0
	w.fade_seconds = 0.0
	expect(misses, w.total(), 0.2, "total of four minimums")
	check(misses.is_empty(), "test_durations_cannot_be_shorter_than_a_twentieth_of_a_second", "misses: %s" % [misses])


func test_finished_is_found_once_between_two_moments() -> void:
	var w := WarpTimeline.new()
	var misses := []
	var cases := [[9.1, 9.3, true], [w.total(), 9.3, false], [-INF, 0.0, false], [0.0, 50.0, true], [-INF, -INF, false]]
	for c in cases:
		if w.finished_between(c[0], c[1]) != c[2]:
			misses.append("%s to %s should be %s" % [c[0], c[1], c[2]])
	check(misses.is_empty(), "test_finished_is_found_once_between_two_moments", "misses: %s" % [misses])


func test_the_far_end_sways_only_with_the_tube() -> void:
	var w := WarpTimeline.new()
	var misses := []
	if not w.sway(4.0, WIDE).is_equal_approx(Vector2(sin(3.6) * 0.1 * WIDE, cos(2.8) * 0.08)):
		misses.append("sway at 4.0 is %s" % w.sway(4.0, WIDE))
	for t in [-1.0, 100.0]:
		if w.sway(t, WIDE) != Vector2.ZERO:
			misses.append("sway at %s is %s" % [t, w.sway(t, WIDE)])
	check(misses.is_empty(), "test_the_far_end_sways_only_with_the_tube", "misses: %s" % [misses])


func custom_timeline() -> WarpTimeline:
	var w := WarpTimeline.new()
	w.form_seconds = 1.0
	w.travel_seconds = 2.0
	w.unravel_seconds = 3.0
	w.fade_seconds = 4.0
	return w


## True when the speed keeps rising (sign 1) or falling (sign -1) in steps of 0.01 s from start to end.
func strictly(w: WarpTimeline, start: float, end: float, sign: float) -> bool:
	var steps := roundi((end - start) / 0.01)
	for i in steps:
		var a := w.level(WarpTimeline.Channel.SPEED, start + i * 0.01)
		var b := w.level(WarpTimeline.Channel.SPEED, start + (i + 1) * 0.01)
		if (b - a) * sign <= 0.0:
			return false
	return true


func expect(misses: Array, got: float, want: float, what: String) -> void:
	if not is_equal_approx(got, want):
		misses.append("%s: %s, wanted %s" % [what, got, want])


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	reported.append(name)
	failed = failed or not ok
