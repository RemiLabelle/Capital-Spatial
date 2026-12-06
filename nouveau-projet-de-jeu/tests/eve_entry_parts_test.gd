extends "res://tests/cutscene_harness.gd"
## Tests of the Eve entry cutscene's parts (scripts/cutscenes), each built in code on its own: the timing helper and
## the cinema overlay so far.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/eve_entry_parts_test.gd
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.
## _initialize() runs the tests in the order of TESTS: a new test is its name added there and a function of that name.

const OVERLAY := "res://scripts/cutscenes/CinemaOverlay.cs"
const PROBE := "res://tests/CutsceneProbe.cs"
const METER := "res://tests/GarbageMeter.cs"
const TESTS := [
	"test_position_reads_the_timeline",
	"test_overlay_idle_does_not_process",
	"test_overlay_applies_every_frame_in_a_run",
	"test_bars_frame_239",
	"test_overlay_maps_values",
	"test_overlay_layers_hidden_at_zero",
	"test_overlay_clears_on_gameplay",
	"test_overlay_freed_then_state_change_is_safe",
]
# GameState's values, as GDScript passes and reads them.
const GAMEPLAY := 0
const CUTSCENE := 1
const FPS := 60 # --fixed-fps
const EPSILON := 1e-6

# test_position_reads_the_timeline's clip and where it is sought to, in seconds; how many reads its garbage is counted
# over.
const CLIP_LENGTH := 3.0
const SEEK_TO := 2.0
const READS := 100

# The overlay's rects, in the order they are drawn, and the HUD's canvas layer, which the overlay draws above.
const RECTS := ["Flash", "TopBar", "BottomBar", "Black"]
const HUD_LAYER := 10
# A tinted flash at half strength.
const FLASH := Color(0.45, 0.88, 1, 0.5)
# test_overlay_applies_every_frame_in_a_run's fade from 0 to 1, in frames; a few more allowed for it to end.
const RAMP_FRAMES := 30
const SPARE_FRAMES := 5
# The bars: the picture's aspect they make, then each bar's share of the height by window, as [window, its aspect
# (width over height), the share], within SHARE_EPSILON. VIEW is the window the bars are measured in, in pixels: a
# SubViewport, since the headless window is 64×64; there each bar may be off by PX pixels.
const TARGET_ASPECT := 2.39
const BARS := [
	["16:9", 16.0 / 9.0, 0.1281],
	["16:10", 16.0 / 10.0, 0.1653],
	["4:3", 4.0 / 3.0, 0.2211],
	["21:9", 21.0 / 9.0, 0.0119],
	["32:9", 32.0 / 9.0, 0.0],
	["1x1", 1.0, 0.2908],
]
const SHARE_EPSILON := 1e-4
const ASPECT_EPSILON := 1e-5
const VIEW := Vector2i(1152, 648)
const VIEW_BAR_SHARE := 0.1281 # VIEW is 16:9
const PX := 1.0


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	for test: String in TESTS:
		await run(Callable(self, test))
	finish(TESTS)


# --- CutsceneTiming ---


## 0 with no timeline, and with one that has no animation assigned (reading the position would log an error); else
## where it stands, sought from a stop or playing. Playing, as every frame of a run reads it, it makes no garbage.
func test_position_reads_the_timeline() -> void:
	var probe = load(PROBE).new()
	var meter = load(METER).new()
	var unset: float = probe.TimelinePosition(null)
	var timeline := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = CLIP_LENGTH
	library.add_animation(&"clip", clip)
	timeline.add_animation_library(&"", library)
	root.add_child(timeline)
	var unassigned: float = probe.TimelinePosition(timeline)
	timeline.assigned_animation = &"clip"
	timeline.seek(SEEK_TO, true)
	var sought: float = probe.TimelinePosition(timeline)
	timeline.play(&"clip")
	await process_frame
	var is_playing := timeline.is_playing()
	var playing: float = probe.TimelinePosition(timeline)
	var playing_at := timeline.current_animation_position
	var reading: int = -meter.AllocatedBytes() + meter.AllocatedBytes()
	var before: int = meter.AllocatedBytes()
	for read in READS:
		probe.TimelinePosition(timeline)
	var made: int = meter.AllocatedBytes() - before - reading
	check(unset == 0.0 and unassigned == 0.0 and sought == SEEK_TO and is_playing and playing == playing_at
		and made == 0, "test_position_reads_the_timeline", "no timeline %s, nothing assigned %s, sought to %s: %s;"
		% [unset, unassigned, SEEK_TO, sought] + " playing %s: %s (its position %s), %d reads made %d bytes"
		% [is_playing, playing, playing_at, READS, made])
	timeline.free()


# --- CinemaOverlay ---


## Outside a run (Gameplay) it processes only on the frame after a setter stored a new value.
func test_overlay_idle_does_not_process() -> void:
	var overlay = add_overlay(root)
	await process_frame
	var idle: bool = overlay.is_processing()
	overlay.Fade = 0.5
	var woken: bool = overlay.is_processing()
	await process_frame
	var black := rect(overlay, "Black").color.a
	var after: bool = overlay.is_processing()
	overlay.Fade = 0.5
	var same_value: bool = overlay.is_processing()
	var state: int = game().State
	check(state == GAMEPLAY and not idle and woken and absf(black - 0.5) <= EPSILON and not after and not same_value,
		"test_overlay_idle_does_not_process", "in state %d: processing after an idle frame %s; Fade 0.5 switches it"
		% [state, idle] + " on %s, a frame later black %s and processing %s; the same value again switches it on %s"
		% [woken, black, after, same_value])
	overlay.free()


## In a run the overlay processes every frame, so what a timeline (priority 0) keys is on screen that same frame, even
## with the timeline after it in the tree; a setter switching processing on would be one frame late (the frame's
## process list is fixed before the pass). Back in Gameplay it clears and stops processing a frame later.
func test_overlay_applies_every_frame_in_a_run() -> void:
	var stage := Node.new()
	root.add_child(stage)
	var overlay = add_overlay(stage)
	var timeline := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	library.add_animation(&"ramp", make_ramp())
	timeline.add_animation_library(&"", library)
	stage.add_child(timeline)
	await process_frame # the overlay's first frame: from here it idles
	game().SetState(CUTSCENE)
	timeline.play(&"ramp")
	var fades := []
	var late := [] # frames whose black did not show that frame's Fade
	var idle := [] # frames after which the overlay was not processing
	for frame in RAMP_FRAMES + SPARE_FRAMES:
		await process_frame
		var fade: float = overlay.Fade
		fades.append(fade)
		if absf(rect(overlay, "Black").color.a - fade) > EPSILON:
			late.append(frame)
		if not overlay.is_processing():
			idle.append(frame)
		if not timeline.is_playing():
			break
	var ordered := fades.duplicate()
	ordered.sort()
	var ramped: bool = fades.size() >= RAMP_FRAMES and fades == ordered and fades.front() < 1.0 and fades.back() == 1.0
	game().SetState(GAMEPLAY)
	await process_frame
	var values := values_of(overlay)
	var shown_after := shown(overlay)
	var processing: bool = overlay.is_processing()
	check(late.is_empty() and idle.is_empty() and ramped and values == [0.0, 0.0, 0.0] and shown_after.is_empty()
		and not processing, "test_overlay_applies_every_frame_in_a_run",
		"%d frames of Fade %s to %s, rising %s; frames late %s, not processing %s; a frame after Gameplay: Flash alpha,"
		% [fades.size(), fades.front(), fades.back(), ramped, late, idle]
		+ " Fade, Letterbox %s, rects shown %s, processing %s" % [values, shown_after, processing])
	stage.free()


## Each bar's share at odd windows. Narrower than 2.39:1, the picture between the bars is 2.39:1 (checked without
## dividing: aspect = 2.39 × (1 - 2 × share)); as wide or wider, no bars. Never negative, across a sweep too.
## BarShare is static: GDScript reaches it through an instance, never put in the tree.
func test_bars_frame_239() -> void:
	var overlay = load(OVERLAY).new()
	var wrong := []
	var shares := []
	for bar: Array in BARS:
		var aspect: float = bar[1]
		var share: float = overlay.BarShare(aspect, TARGET_ASPECT)
		shares.append("%s %.4f" % [bar[0], share])
		var framed := absf(aspect - TARGET_ASPECT * (1.0 - 2.0 * share)) <= ASPECT_EPSILON \
			if aspect < TARGET_ASPECT else share == 0.0
		if absf(share - bar[2]) > SHARE_EPSILON or not framed:
			wrong.append(bar[0])
	var negative := []
	for quarters in range(1, 33):
		var aspect := quarters / 4.0
		if overlay.BarShare(aspect, TARGET_ASPECT) < 0.0:
			negative.append(aspect)
	check(wrong.is_empty() and negative.is_empty(), "test_bars_frame_239",
		"shares %s; wrong %s; negative at aspects %s of 0.25 to 8" % [shares, wrong, negative])
	overlay.free()


## In a 1152×648 window: the flash shows its colour, the black its Fade, and at Letterbox 1 a bar of a 2.39:1 picture
## at the top and the bottom, full width, black.
func test_overlay_maps_values() -> void:
	var view := SubViewport.new()
	view.size = VIEW
	root.add_child(view)
	var visible_rect := view.get_visible_rect()
	var overlay = add_overlay(view)
	overlay.Flash = FLASH
	overlay.Fade = 0.3
	overlay.Letterbox = 1.0
	await process_frame
	var flash := rect(overlay, "Flash").color
	var black := rect(overlay, "Black").color
	var top := rect(overlay, "TopBar")
	var bottom := rect(overlay, "BottomBar")
	var bar := VIEW_BAR_SHARE * VIEW.y
	var bars_ok := top.color == Color.BLACK and bottom.color == Color.BLACK \
		and top.get_rect().position == Vector2.ZERO and bottom.get_rect().end.is_equal_approx(Vector2(VIEW)) \
		and top.size.x == VIEW.x and bottom.size.x == VIEW.x \
		and absf(top.size.y - bar) <= PX and absf(bottom.size.y - bar) <= PX
	check(visible_rect == Rect2(Vector2.ZERO, Vector2(VIEW)) and flash.is_equal_approx(FLASH)
		and Color(black, 1.0) == Color.BLACK and absf(black.a - 0.3) <= EPSILON and bars_ok and shown(overlay) == RECTS,
		"test_overlay_maps_values", "visible rect %s; flash %s, black %s; top bar %s, bottom bar %s (each %.1f px"
		% [visible_rect, flash, black, top.get_rect(), bottom.get_rect(), bar] + " tall); shown %s" % [shown(overlay)])
	view.free()


## Its rects in draw order, none taking the mouse, on the canvas layer above the HUD's. Each shown while its amount is
## up, all hidden before any value and when Flash's alpha, Fade and Letterbox are back to 0.
func test_overlay_layers_hidden_at_zero() -> void:
	var overlay = add_overlay(root)
	var children: Array = overlay.get_children(true)
	var names := children.map(func(node: Node) -> String: return node.name)
	var ignore_mouse := children.all(func(node: Node) -> bool:
		return node is ColorRect and (node as ColorRect).mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var layer: int = overlay.layer
	await process_frame
	var fresh := shown(overlay)
	overlay.Flash = FLASH
	overlay.Fade = 0.3
	overlay.Letterbox = 1.0
	await process_frame
	var up := shown(overlay)
	overlay.Flash = Color(FLASH, 0.0)
	overlay.Fade = 0.0
	overlay.Letterbox = 0.0
	await process_frame
	var at_zero := shown(overlay)
	check(names == RECTS and ignore_mouse and layer == HUD_LAYER + 1 and fresh.is_empty() and up == RECTS
		and at_zero.is_empty(), "test_overlay_layers_hidden_at_zero",
		"rects %s, all ignore the mouse %s, layer %d; shown before any value %s, with values %s, at 0 %s"
		% [names, ignore_mouse, layer, fresh, up, at_zero])
	overlay.free()


## Values set, a run, Gameplay: Clear() at once (Flash keeps its colour), and a frame later every rect hidden.
func test_overlay_clears_on_gameplay() -> void:
	var overlay = add_overlay(root)
	overlay.Flash = FLASH
	overlay.Fade = 0.3
	overlay.Letterbox = 1.0
	await process_frame
	var before := shown(overlay)
	game().SetState(CUTSCENE)
	await process_frame
	game().SetState(GAMEPLAY)
	var values := values_of(overlay)
	var flash: Color = overlay.Flash
	await process_frame
	var after := shown(overlay)
	check(before == RECTS and values == [0.0, 0.0, 0.0] and flash.is_equal_approx(Color(FLASH, 0.0))
		and after.is_empty(), "test_overlay_clears_on_gameplay", "shown before %s; on Gameplay Flash alpha, Fade, Letterbox %s, Flash %s;"
		% [before, values, flash] + " a frame later shown %s" % [after])
	overlay.free()


## Freed, then a run starts and ends: it no longer listens to the game state, so nothing is logged.
func test_overlay_freed_then_state_change_is_safe() -> void:
	var overlay = add_overlay(root)
	await process_frame
	overlay.free()
	game().SetState(CUTSCENE)
	game().SetState(GAMEPLAY)
	var state: int = game().State
	check(state == GAMEPLAY, "test_overlay_freed_then_state_change_is_safe",
		"freed, then Gameplay > Cutscene > Gameplay: state %d" % state)


## A CinemaOverlay named Overlay under parent, ready: its rects built, its first frame still to come.
func add_overlay(parent: Node) -> Node:
	var overlay: Node = load(OVERLAY).new()
	overlay.name = "Overlay"
	parent.add_child(overlay)
	return overlay


func rect(overlay: Node, rect_name: String) -> ColorRect:
	return overlay.get_node(rect_name) as ColorRect


## The names of the overlay's rects that are shown, in draw order.
func shown(overlay: Node) -> Array:
	return RECTS.filter(func(rect_name: String) -> bool: return rect(overlay, rect_name).visible)


## Flash's alpha, Fade and Letterbox.
func values_of(overlay: Node) -> Array:
	var flash: Color = overlay.get("Flash")
	return [flash.a, overlay.get("Fade"), overlay.get("Letterbox")]


## Overlay:Fade from 0 to 1, linear, over RAMP_FRAMES frames.
func make_ramp() -> Animation:
	var ramp := Animation.new()
	ramp.length = float(RAMP_FRAMES) / FPS
	var fade := ramp.add_track(Animation.TYPE_VALUE)
	ramp.track_set_path(fade, "Overlay:Fade")
	ramp.track_insert_key(fade, 0.0, 0.0)
	ramp.track_insert_key(fade, ramp.length, 1.0)
	return ramp


func game() -> Node:
	return root.get_node("GameManager")
