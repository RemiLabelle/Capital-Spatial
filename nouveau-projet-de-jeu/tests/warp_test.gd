extends SceneTree
## Tests of the time warp as it plays, fades and is shown in a window:
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/warp_test.gd
## Views are disabled, so only advance() moves them and each picture belongs to an exact moment;
## only test_the_warp_moves_on_its_own_each_frame lets a view run on real frames, as in the game.
## A test also fails when the engine logged an error or a warning while it ran, its frees included,
## and anything logged after the last test fails the file.
## Quits with 1 if a test fails or never reported.

const VIEW := preload("res://assets/space/warp/warp_view.tscn")
const TUNNEL := preload("res://assets/space/warp/warp_tunnel.tscn")
const LoggedErrors := preload("res://tests/logged_errors.gd")
const TESTS := [
	"test_before_play_the_view_is_opaque_black",
	"test_play_runs_the_whole_warp_once_and_says_when_it_is_gone",
	"test_the_picture_fades_to_fully_transparent",
	"test_what_is_behind_shows_through_the_fade",
	"test_playing_again_while_it_plays_changes_nothing",
	"test_playing_after_it_is_gone_plays_it_again",
	"test_editing_the_durations_mid_run_changes_nothing",
	"test_a_long_hitch_still_ends_the_warp_once",
	"test_every_instance_has_its_own_warp",
	"test_the_backdrop_covers_wide_and_tall_views",
	"test_the_view_may_hold_children_without_a_shader",
	"test_the_warp_moves_on_its_own_each_frame",
	"test_a_render_scale_stored_before_entering_the_tree_is_applied",
	"test_changing_the_render_scale_of_a_ready_view_resizes_its_picture",
	"test_a_view_taken_out_of_the_tree_fits_again_when_it_is_back",
	"test_resizing_the_view_resizes_its_picture",
	"test_the_render_size_follows_the_picture",
]
const STEP := 1.0 / 60.0
const END_STEP := 552 # the default run lasts 9.2 s: 552 steps of 1/60 s
const RUN_STEPS := 600 # more than a whole run
const OPAQUE := Vector2i(255, 255)

var failed := false
var reported := []
var logged := LoggedErrors.new()


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): print("FAIL  watchdog"); quit(1))
	OS.add_logger(logged)
	var grey := ColorRect.new()
	grey.color = Color(0.5, 0.5, 0.5)
	grey.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(grey)
	await run(test_before_play_the_view_is_opaque_black)
	await run(test_play_runs_the_whole_warp_once_and_says_when_it_is_gone)
	await run(test_the_picture_fades_to_fully_transparent)
	await run(test_what_is_behind_shows_through_the_fade)
	await run(test_playing_again_while_it_plays_changes_nothing)
	await run(test_playing_after_it_is_gone_plays_it_again)
	await run(test_editing_the_durations_mid_run_changes_nothing)
	await run(test_a_long_hitch_still_ends_the_warp_once)
	await run(test_every_instance_has_its_own_warp)
	await run(test_the_backdrop_covers_wide_and_tall_views)
	await run(test_the_view_may_hold_children_without_a_shader)
	await run(test_the_warp_moves_on_its_own_each_frame)
	await run(test_a_render_scale_stored_before_entering_the_tree_is_applied)
	await run(test_changing_the_render_scale_of_a_ready_view_resizes_its_picture)
	await run(test_a_view_taken_out_of_the_tree_fits_again_when_it_is_back)
	await run(test_resizing_the_view_resizes_its_picture)
	await run(test_the_render_size_follows_the_picture)
	for name in TESTS:
		if not reported.has(name):
			print("FAIL  %s  (no result: script error)" % name)
			failed = true
	var late := logged.take()
	if not late.is_empty():
		print("FAIL  after the last test  (%s)" % late.trim_prefix("; "))
		failed = true
	quit(1 if failed else 0)


## Runs one test, then waits a frame so that anything it queued is freed too. What the engine logged
## after the test's check, while it freed its views, fails that same test on a line of its own.
func run(test: Callable) -> void:
	await test.call()
	await process_frame
	var late := logged.take()
	if not late.is_empty():
		print("FAIL  %s  (after its check%s)" % [test.get_method(), late])
		failed = true


func test_before_play_the_view_is_opaque_black() -> void:
	var view: WarpView = await new_view()
	var image := await shot(view)
	var black := black_pixels(image)
	check(alphas(image) == OPAQUE and black >= 0.9 * pixels(image), "test_before_play_the_view_is_opaque_black",
			"alpha %s, %d of %d pixels black" % [alphas(image), black, pixels(image)])
	view.free()


func test_play_runs_the_whole_warp_once_and_says_when_it_is_gone() -> void:
	var view: WarpView = await new_view()
	view.warp.play()
	var heard := finishing_steps(view.warp, RUN_STEPS)
	var image := await shot(view)
	check(ends_near(heard, END_STEP) and is_clear(image) and not view.warp.visible,
			"test_play_runs_the_whole_warp_once_and_says_when_it_is_gone",
			"finished on steps %s, picture clear %s, warp visible %s" % [heard, is_clear(image), view.warp.visible])
	view.free()


func test_the_picture_fades_to_fully_transparent() -> void:
	var seen := []
	var ok := true
	for moment in [[8.15, 214, 216], [8.5, 126, 129], [8.85, 39, 41]]:
		var view: WarpView = await new_view()
		run_to(view.warp, moment[0])
		var alpha := alphas(await shot(view))
		seen.append(alpha)
		ok = ok and alpha.x >= moment[1] and alpha.y <= moment[2]
		view.free()
	check(ok, "test_the_picture_fades_to_fully_transparent", "alpha from..to %s at 8.15, 8.5 and 8.85 s" % [seen])


func test_what_is_behind_shows_through_the_fade() -> void:
	var view: WarpView = await new_view()
	var before := median_red(await window_shot())
	run_to(view.warp, 8.5)
	var fading := median_red(await window_shot())
	view.warp.advance(1.0)
	var gone := median_red(await window_shot())
	check(before == 0 and absi(fading - 64) <= 2 and absi(gone - 128) <= 1, "test_what_is_behind_shows_through_the_fade",
			"median red of the window %d before play, %d at 8.5 s, %d when gone" % [before, fading, gone])
	view.free()


func test_playing_again_while_it_plays_changes_nothing() -> void:
	var a: WarpView = await new_view()
	var b: WarpView = await new_view()
	var heard_a := listen(a.warp)
	var heard_b := listen(b.warp)
	a.warp.play()
	b.warp.play()
	var same := []
	var done := 0
	for again in [60, 240, 500]:
		advance_both(a, b, again - done)
		b.warp.play()
		advance_both(a, b, 1)
		same.append((await shot(a)).get_data() == (await shot(b)).get_data())
		done = again + 1
	advance_both(a, b, RUN_STEPS - done)
	check(same == [true, true, true] and heard_a.size() == 1 and heard_b.size() == 1,
			"test_playing_again_while_it_plays_changes_nothing",
			"A and B alike one step after B played again at steps 60, 240, 500: %s; finished %d and %d times"
			% [same, heard_a.size(), heard_b.size()])
	a.free()
	b.free()


func test_playing_after_it_is_gone_plays_it_again() -> void:
	var view: WarpView = await new_view()
	view.warp.play()
	finishing_steps(view.warp, RUN_STEPS)
	view.warp.play()
	var playing := view.warp.is_playing()
	view.warp.advance(STEP)
	var alpha := alphas(await shot(view))
	var shown := view.warp.visible
	var heard := finishing_steps(view.warp, RUN_STEPS)
	# One step of the new run is already taken.
	check(playing and shown and alpha == OPAQUE and ends_near(heard, END_STEP - 1),
			"test_playing_after_it_is_gone_plays_it_again",
			"playing %s, visible %s, alpha %s, finished again on steps %s after the first" % [playing, shown, alpha, heard])
	view.free()


func test_editing_the_durations_mid_run_changes_nothing() -> void:
	var view: WarpView = await new_view()
	view.warp.play()
	view.warp.advance(1.0)
	view.warp.timeline.travel_seconds = 10.0
	view.warp.timeline.fade_seconds = 0.05
	var heard := finishing_steps(view.warp, RUN_STEPS)
	# The first second is 60 steps.
	check(ends_near(heard, END_STEP - 60), "test_editing_the_durations_mid_run_changes_nothing",
			"finished on steps %s after the first second" % [heard])
	view.free()


func test_a_long_hitch_still_ends_the_warp_once() -> void:
	var view: WarpView = await new_view()
	var heard := listen(view.warp)
	view.warp.play()
	view.warp.advance(30.0)
	var image := await shot(view)
	check(heard.size() == 1 and not view.warp.visible and is_clear(image), "test_a_long_hitch_still_ends_the_warp_once",
			"finished %d times, warp visible %s, picture clear %s" % [heard.size(), view.warp.visible, is_clear(image)])
	view.free()


func test_every_instance_has_its_own_warp() -> void:
	var a: WarpView = await new_view()
	var b: WarpView = await new_view()
	run_to(a.warp, 8.5)
	b.warp.advance(8.5)
	var alpha_a := alphas(await shot(a))
	var alpha_b := alphas(await shot(b))
	var own_timelines := a.warp.timeline != b.warp.timeline
	check(own_timelines and alpha_a.x >= 127 and alpha_a.y <= 128 and alpha_b == OPAQUE,
			"test_every_instance_has_its_own_warp",
			"own timelines %s; at 8.5 s alpha from..to %s for A (played), %s for B (not played)"
			% [own_timelines, alpha_a, alpha_b])
	a.free()
	b.free()


func test_the_backdrop_covers_wide_and_tall_views() -> void:
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var tunnel: WarpTunnel = TUNNEL.instantiate()
	tunnel.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(tunnel)
	root.add_child(viewport)
	var seen := []
	for view_size in [Vector2i(2560, 1080), Vector2i(1080, 1920)]:
		viewport.size = view_size
		tunnel.advance(0.0)
		seen.append(alphas(await shot_of(viewport)))
	check(seen == [OPAQUE, OPAQUE], "test_the_backdrop_covers_wide_and_tall_views",
			"alpha from..to %s at 2560x1080 and 1080x1920" % [seen])
	viewport.free()


## The tunnel sends its values to the shaders drawn in its View. Something else put there, even
## ahead of them, drawn without a shader or not drawn at all, is left alone, and the picture is the
## one a plain view draws. The moment must show the warp: a picture that got no values is all black.
func test_the_view_may_hold_children_without_a_shader() -> void:
	var plain: WarpView = await new_view()
	var crowded: WarpView = await new_view()
	var sprite := Sprite2D.new()
	sprite.material = CanvasItemMaterial.new()
	var inside: Node2D = crowded.warp.get_node("View")
	for child in [Node.new(), Node2D.new(), sprite]:
		inside.add_child(child)
		inside.move_child(child, 0)
	for view in [plain, crowded]:
		view.warp.play()
		view.warp.advance(4.0)
	var image := await shot(plain)
	var same := image.get_data() == (await shot(crowded)).get_data()
	var black := black_pixels(image)
	check(same and black <= 0.75 * pixels(image), "test_the_view_may_hold_children_without_a_shader",
			"at 4.0 s, %d of %d pixels black; the same picture with a Node, a Node2D and a Sprite2D with a CanvasItemMaterial in the view: %s"
			% [black, pixels(image), same])
	plain.free()
	crowded.free()


## The game's path: nothing calls advance(), the frames do (1/60 s each under --fixed-fps 60).
func test_the_warp_moves_on_its_own_each_frame() -> void:
	var view: WarpView = await new_view(1.0, Node.PROCESS_MODE_INHERIT)
	var heard := listen(view.warp)
	view.warp.play()
	await frames(60)
	var playing := view.warp.is_playing()
	var alpha := alphas(await shot(view))
	await frames(END_STEP - 60 + 10)
	check(playing and alpha == OPAQUE and heard.size() == 1 and not view.warp.visible,
			"test_the_warp_moves_on_its_own_each_frame",
			"after 1 s playing %s and alpha %s; after %d frames finished %d times, warp visible %s"
			% [playing, alpha, END_STEP + 10, heard.size(), view.warp.visible])
	view.free()


## A scene that stores render_scale sets it before the view is in the tree. The tunnel first places
## itself for the SubViewport's default 512 x 512; at 2.0 the picture is 540 px tall, so it is only
## covered if resizing also advanced the warp. (At 0.5, 240 x 135, the first placement still covers it.)
func test_a_render_scale_stored_before_entering_the_tree_is_applied() -> void:
	var view: WarpView = await new_view(2.0)
	var viewport_size: Vector2i = view.get_node("Viewport").size
	var alpha := alphas(await shot(view))
	check(viewport_size == Vector2i(960, 540) and alpha == OPAQUE,
			"test_a_render_scale_stored_before_entering_the_tree_is_applied",
			"viewport %s, first picture alpha %s" % [viewport_size, alpha])
	view.free()


## A cut scene may change render_scale while the view is shown. The warp was placed for 270 px of
## height, so the 540 px picture is only covered if the change also advanced the warp.
func test_changing_the_render_scale_of_a_ready_view_resizes_its_picture() -> void:
	var view: WarpView = await new_view()
	view.render_scale = 2.0
	var viewport_size: Vector2i = view.get_node("Viewport").size
	var alpha := alphas(await shot(view))
	check(viewport_size == Vector2i(960, 540) and alpha == OPAQUE,
			"test_changing_the_render_scale_of_a_ready_view_resizes_its_picture",
			"viewport %s, next picture alpha %s" % [viewport_size, alpha])
	view.free()


## A cut scene may take its view out of the tree and keep it for later. Out of the tree there is no
## window to fit, so a new render scale and a resized window (its signal, sent by hand) must wait
## for the view to come back; then the picture fits the new scale and covers it.
func test_a_view_taken_out_of_the_tree_fits_again_when_it_is_back() -> void:
	var view: WarpView = await new_view()
	root.remove_child(view)
	view.render_scale = 2.0
	root.size_changed.emit()
	root.add_child(view)
	var viewport_size: Vector2i = view.get_node("Viewport").size
	var alpha := alphas(await shot(view))
	check(viewport_size == Vector2i(960, 540) and alpha == OPAQUE,
			"test_a_view_taken_out_of_the_tree_fits_again_when_it_is_back",
			"back at render scale 2.0: viewport %s, picture alpha %s" % [viewport_size, alpha])
	view.free()


## The view now covers the left half of the window, so its picture needs half the pixels.
## keep_offset is true: setting anchor_right alone would move the offset and keep the old size.
func test_resizing_the_view_resizes_its_picture() -> void:
	var view: WarpView = await new_view()
	view.set_anchor(SIDE_RIGHT, 0.5, true)
	var viewport_size: Vector2i = view.get_node("Viewport").size
	check(viewport_size == Vector2i(240, 270), "test_resizing_the_view_resizes_its_picture",
			"view %s, viewport %s" % [view.size, viewport_size])
	view.free()


func test_the_render_size_follows_the_picture() -> void:
	var full := Vector2(1152, 648)
	var hd := Vector2i(1920, 1080)
	var got := [
		WarpView.render_size(full, full, hd, 1.0),
		WarpView.render_size(full, full, hd, 0.5),
		WarpView.render_size(Vector2(576, 648), full, hd, 1.0),
		WarpView.render_size(full, full, Vector2i.ZERO, 1.0),
	]
	var want := [Vector2i(1920, 1080), Vector2i(960, 540), Vector2i(960, 1080), Vector2i(1, 1)]
	check(got == want, "test_the_render_size_follows_the_picture", "sizes %s, wanted %s" % [got, want])


## A new view on the whole window. By default it is disabled, so only advance() moves it.
## Both settings are made before add_child, as a scene that stores them would.
func new_view(render_scale := 1.0, mode := Node.PROCESS_MODE_DISABLED) -> WarpView:
	var view: WarpView = VIEW.instantiate()
	view.render_scale = render_scale
	view.process_mode = mode
	root.add_child(view)
	await process_frame
	return view


func frames(count: int) -> void:
	for i in count:
		await process_frame


func shot(view: WarpView) -> Image:
	return await shot_of(view.get_node("Viewport"))


func window_shot() -> Image:
	return await shot_of(root)


## The picture of the frame drawn after the last advance().
func shot_of(viewport: Viewport) -> Image:
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Counts steps rather than adding up seconds, which would overshoot by one step.
func run_to(warp: WarpTunnel, t: float) -> void:
	warp.play()
	for i in roundi(t * 60.0):
		warp.advance(STEP)


func advance_both(a: WarpView, b: WarpView, steps: int) -> void:
	for i in steps:
		a.warp.advance(STEP)
		b.warp.advance(STEP)


## An array that grows by one each time the warp says it is finished.
func listen(warp: WarpTunnel) -> Array:
	var heard := []
	warp.finished.connect(func(): heard.append(true))
	return heard


## Advances the warp by steps of 1/60 s and returns the steps, counted from 1, on which it said it was finished.
func finishing_steps(warp: WarpTunnel, steps: int) -> Array:
	var now := [0]
	var heard := []
	var note := func(): heard.append(now[0])
	warp.finished.connect(note)
	for step in range(1, steps + 1):
		now[0] = step
		warp.advance(STEP)
	warp.finished.disconnect(note)
	return heard


func ends_near(heard: Array, step: int) -> bool:
	return heard.size() == 1 and absi(heard[0] - step) <= 1


func pixels(image: Image) -> int:
	return image.get_width() * image.get_height()


## How many pixels have each value, 0 to 255, of one channel: 0 red, 1 green, 2 blue, 3 alpha.
func histogram(image: Image, channel: int) -> Array:
	var counts := []
	counts.resize(256)
	counts.fill(0)
	var data := image.get_data()
	for i in range(channel, data.size(), 4):
		counts[data[i]] += 1
	return counts


## The lowest and the highest alpha in the image.
func alphas(image: Image) -> Vector2i:
	var counts := histogram(image, 3)
	var used := func(count: int) -> bool: return count > 0
	return Vector2i(counts.find_custom(used), counts.rfind_custom(used))


func black_pixels(image: Image) -> int:
	var data := image.get_data()
	var black := 0
	for i in range(0, data.size(), 4):
		black += int((data[i] | data[i + 1] | data[i + 2]) == 0)
	return black


## True when every pixel is (0, 0, 0, 0).
func is_clear(image: Image) -> bool:
	return image.get_data().count(0) == image.get_data().size()


## The red that half of the pixels are at or below.
func median_red(image: Image) -> int:
	var counts := histogram(image, 0)
	var red := 0
	var at_or_below: int = counts[0]
	while at_or_below * 2 < pixels(image):
		red += 1
		at_or_below += counts[red]
	return red


## The engine prints what it logged above the test's line; the line only counts it.
func check(ok: bool, name: String, detail: String) -> void:
	var errors := logged.take()
	var passed := ok and errors.is_empty()
	print("%s  %s  (%s%s)" % ["PASS" if passed else "FAIL", name, detail, errors])
	reported.append(name)
	failed = failed or not passed
