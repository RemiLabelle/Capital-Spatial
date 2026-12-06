extends "res://tests/cutscene_harness.gd"
## Tests of the opening cutscene's parts (scripts/cutscenes, assets/cutscenes/opening): the subtitles for now.
## Windowed, because it reads label rects at three window sizes, which a headless run does not lay out.
## dotnet build "Nouveau projet de jeu.sln"
## godot --path . --resolution 1152x648 --fixed-fps 60 -s tests/opening_parts_test.gd
## Frame-stepping: it must run with --fixed-fps 60. The harness it extends fails a test on what the engine logs, and
## quits with 1 if a test fails or never reported.

const SUBTITLES := "res://assets/cutscenes/opening/subtitles.tscn"
const TESTS := [
	"test_empty_line_hides",
	"test_shows_speaker_and_line",
	"test_subtitles_fit_other_aspects",
	"test_subtitles_wrap_instead_of_clipping",
	"test_clears_on_gameplay",
]
# GameState's values, as GDScript passes them.
const GAMEPLAY := 0
const CUTSCENE := 1
const LONGEST := "Après tout ce que tu as fait pour nous, je ne vois personne d'autre."
const BASE_SIZE := Vector2i(1152, 648)
const MAX_WIDTH_SHARE := 0.7
const MIN_BOTTOM_SHARE := 0.12
# Float slack on rects that are exactly at a share.
const EPSILON := 0.5

var subtitles: CanvasLayer


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	await run(test_empty_line_hides)
	await run(test_shows_speaker_and_line)
	await run(test_subtitles_fit_other_aspects)
	await run(test_subtitles_wrap_instead_of_clipping)
	await run(test_clears_on_gameplay)
	finish(TESTS)


func test_empty_line_hides() -> void:
	await set_up_subtitles()
	subtitles.Speaker = "Eve"
	subtitles.Line = "Bonjour."
	await process_frame
	await process_frame
	var shown := visible_labels()
	subtitles.Line = ""
	await process_frame
	await process_frame
	var hidden := visible_labels()
	check(not shown.is_empty() and hidden.is_empty(), "test_empty_line_hides",
		"visible labels with a line %d, with none %d" % [shown.size(), hidden.size()])
	tear_down_subtitles()


func test_shows_speaker_and_line() -> void:
	await set_up_subtitles()
	var line := "« Tu viens ? » dit-il ; elle hésite…"
	subtitles.Speaker = "Éve"
	subtitles.Line = line
	await process_frame
	await process_frame
	var speaker := label("Speaker")
	var text := label("Line")
	check(speaker.visible and text.visible and speaker.text == "ÉVE" and text.text == line
		and speaker.get_theme_font_size("font_size") < text.get_theme_font_size("font_size")
		and speaker.get_theme_color("font_color").is_equal_approx(Color("33E6FF"))
		and text.get_theme_color("font_color").is_equal_approx(Color.WHITE)
		and text.get_theme_constant("outline_size") == 2
		and text.get_theme_font_size("font_size") == 26 and speaker.get_theme_font_size("font_size") == 20,
		"test_shows_speaker_and_line", "speaker '%s' (%s, size %d), line '%s' (size %d, outline %d)"
		% [speaker.text, speaker.visible, speaker.get_theme_font_size("font_size"), text.text,
			text.get_theme_font_size("font_size"), text.get_theme_constant("outline_size")])
	tear_down_subtitles()


func test_subtitles_fit_other_aspects() -> void:
	await set_up_subtitles()
	subtitles.Speaker = "Eve"
	subtitles.Line = LONGEST
	var problems := []
	var views := []
	for size in [BASE_SIZE, Vector2i(1512, 648), Vector2i(864, 648)]:
		root.size = size
		await process_frame
		await process_frame
		await process_frame
		var view := root.get_visible_rect().size
		views.append(view)
		var rect := label("Line").get_global_rect()
		var block: Rect2 = (label("Line").get_parent() as Control).get_global_rect()
		for r: Rect2 in [rect, block]:
			var inside: bool = r.position.x >= -EPSILON and r.position.y >= -EPSILON \
				and r.end.x <= view.x + EPSILON and r.end.y <= view.y + EPSILON
			if not inside or r.size.x > view.x * MAX_WIDTH_SHARE + EPSILON \
					or view.y - r.end.y < view.y * MIN_BOTTOM_SHARE - EPSILON:
				problems.append("%s: view %s rect %s" % [size, view, r])
		if rect.size.y < 1.0:
			problems.append("%s: line has no height" % size)
	root.size = BASE_SIZE
	await process_frame
	check(problems.is_empty(), "test_subtitles_fit_other_aspects", ("; ".join(problems) if not problems.is_empty()
		else "inside, at most 70%% wide, 12%% above the bottom; views %s" % [views]))
	tear_down_subtitles()


func test_clears_on_gameplay() -> void:
	await set_up_subtitles()
	var game = root.get_node("GameManager")
	game.SetState(CUTSCENE)
	subtitles.Speaker = "Eve"
	subtitles.Line = "Bonjour."
	await process_frame
	await process_frame
	var shown := visible_labels()
	game.SetState(GAMEPLAY)
	await process_frame
	await process_frame
	check(not shown.is_empty() and visible_labels().is_empty() and subtitles.Line == "" and subtitles.Speaker == "",
		"test_clears_on_gameplay", "visible labels before %d, after %d; line '%s'"
		% [shown.size(), visible_labels().size(), subtitles.Line])
	tear_down_subtitles()


func set_up_subtitles() -> void:
	subtitles = load(SUBTITLES).instantiate()
	root.add_child(subtitles)
	await process_frame


func tear_down_subtitles() -> void:
	root.size = BASE_SIZE # whatever a test did to the window
	root.get_node("GameManager").SetState(GAMEPLAY)
	subtitles.free()


func label(label_name: String) -> Label:
	return subtitles.find_child(label_name, true, false) as Label


func visible_labels() -> Array:
	return [label("Speaker"), label("Line")].filter(func(l: Label) -> bool: return l.is_visible_in_tree())


func test_subtitles_wrap_instead_of_clipping() -> void:
	await set_up_subtitles()
	subtitles.Speaker = "Eve"
	var cases := [
		[Vector2i(648, 648), LONGEST],
		[BASE_SIZE, LONGEST + " " + LONGEST],
	]
	var problems := []
	var details := []
	for case in cases:
		subtitles.Line = case[1]
		root.size = case[0]
		await process_frame
		await process_frame
		await process_frame
		var view := root.get_visible_rect().size
		var text := label("Line")
		var rect := text.get_global_rect()
		var lines := text.get_line_count()
		details.append("%s view %s: %d lines, rect %s" % [case[0], view, lines, rect])
		if lines < 2:
			problems.append("%s: only %d line" % [case[0], lines])
		if rect.position.x < -EPSILON or rect.position.y < -EPSILON or rect.end.x > view.x + EPSILON \
				or rect.end.y > view.y + EPSILON or rect.size.x > view.x * MAX_WIDTH_SHARE + EPSILON:
			problems.append("%s: rect %s outside or too wide" % [case[0], rect])
		if text.get_combined_minimum_size().y > rect.size.y + EPSILON:
			problems.append("%s: text needs %f high, rect %f" % [case[0], text.get_combined_minimum_size().y, rect.size.y])
		if view.y - rect.end.y < view.y * MIN_BOTTOM_SHARE - EPSILON:
			problems.append("%s: bottom %f from the bottom" % [case[0], view.y - rect.end.y])
	check(problems.is_empty(), "test_subtitles_wrap_instead_of_clipping",
		"; ".join(problems) if not problems.is_empty() else "; ".join(details))
	tear_down_subtitles()
