extends SceneTree
## Tests of how the time warp looks: small white stars at rest; while it travels, a spinning and
## swaying tube of coloured streaks with rings on its walls and a glowing far end:
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/warp_look_test.gd
## Views are disabled, so only advance() moves them and each picture belongs to an exact moment.
## The bounds come from measuring the spec's look in 480 x 270 pictures (1920 x 1080 for the core).
## Positions are in the picture's pixels, y pointing down; H is the picture's height.
## A test also fails when the engine logged an error or a warning while it ran, its frees included,
## and anything logged after the last test fails the file.
## Quits with 1 if a test fails or never reported.

const VIEW := preload("res://assets/space/warp/warp_view.tscn")
const LoggedErrors := preload("res://tests/logged_errors.gd")
const TESTS := [
	"test_idle_stars_are_small_white_dots",
	"test_stars_stretch_into_coloured_streaks",
	"test_the_far_end_glows_and_sways",
	"test_rings_rush_along_the_walls",
	"test_the_rings_sit_on_the_tube_wall",
	"test_the_tube_turns",
	"test_the_tails_trail_the_spin",
	"test_stars_come_back_at_new_spots",
	"test_nothing_jumps_when_the_distance_wraps",
	"test_the_rings_fit_the_loop",
	"test_a_frozen_moment_stays_still",
	"test_the_picture_does_not_depend_on_the_frame_rate",
	"test_every_uniform_the_tunnel_sets_is_in_its_shaders",
	"test_the_travel_core_is_as_white_as_the_preview",
]
const STEP := 1.0 / 60.0
const LIT := 64 # a pixel is lit when its brightest channel is above this
const WHITE := 245 # and white when its dimmest channel is at least this
const DIFFERENT := 8 # two pixels differ when one of their channels differs by more than this
## The hue bands of the tube's walls, in degrees.
const BANDS := [Vector2(150.0, 195.0), Vector2(200.0, 240.0), Vector2(245.0, 300.0)]
const TEAL := 0
const REC_709 := Vector3(0.2126, 0.7152, 0.0722)
## The spec's space, which warp_space.gdshaderinc draws: depths from NEAR (the eye) to FAR, and a
## point at depth z and distance d from the axis shows d / z * FOCAL view heights off it.
const NEAR := 0.08
const FAR := 5.0
const WALL := 0.42 # the tube's radius
const FOCAL := 0.5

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
	await run(test_idle_stars_are_small_white_dots)
	await run(test_stars_stretch_into_coloured_streaks)
	await run(test_the_far_end_glows_and_sways)
	await run(test_rings_rush_along_the_walls)
	await run(test_the_rings_sit_on_the_tube_wall)
	await run(test_the_tube_turns)
	await run(test_the_tails_trail_the_spin)
	await run(test_stars_come_back_at_new_spots)
	await run(test_nothing_jumps_when_the_distance_wraps)
	await run(test_the_rings_fit_the_loop)
	await run(test_a_frozen_moment_stays_still)
	await run(test_the_picture_does_not_depend_on_the_frame_rate)
	await run(test_every_uniform_the_tunnel_sets_is_in_its_shaders)
	await run(test_the_travel_core_is_as_white_as_the_preview)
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


func test_idle_stars_are_small_white_dots() -> void:
	var view: WarpView = await new_view()
	var image := await shot(view)
	var lit := lit_pixels(image)
	var saturated := where(image, is_saturated).size()
	check(lit >= 0.003 * pixels(image) and lit <= 0.03 * pixels(image) and saturated <= 0.05 * lit,
			"test_idle_stars_are_small_white_dots", "lit %s, %d of them saturated" % [share(lit, image), saturated])
	view.free()


func test_stars_stretch_into_coloured_streaks() -> void:
	var view: WarpView = await new_view()
	var idle := lit_pixels(await shot(view))
	run_to(view.warp, 4.0)
	var travel := await shot(view)
	var lit := lit_pixels(travel)
	var bands := band_pixels(travel)
	go_on(view.warp, 3.8)
	var back := await shot(view)
	var lit_back := lit_pixels(back)
	var saturated_back := where(back, is_saturated).size()
	var coloured := bands.all(func(count: int) -> bool: return count >= 0.02 * lit)
	var streaks := lit >= 0.15 * pixels(travel) and lit >= 10 * idle and coloured
	var stars := lit_back <= 2 * idle and saturated_back <= 0.05 * lit_back
	check(streaks and stars, "test_stars_stretch_into_coloured_streaks",
			"lit %d idle; at 4.0 s lit %s, of them teal, blue, violet %s; at 7.8 s lit %d, %d of them saturated"
			% [idle, share(lit, travel), bands, lit_back, saturated_back])
	view.free()


## The backdrop alone shows where the far end is; with the stars, the white core lags behind it,
## because only the farthest stars follow the whole sway.
func test_the_far_end_glows_and_sways() -> void:
	var view: WarpView = await new_view()
	show_stars(view, false)
	var calm := mean_luma_near(await shot(view), far_end(view, -INF))
	run_to(view.warp, 3.5)
	var alone_35 := white_centroid(await shot(view))
	show_stars(view, true)
	var all_35 := white_centroid(await shot(view))
	go_on(view.warp, 0.5)
	show_stars(view, false)
	var glow := mean_luma_near(await shot(view), far_end(view, 4.0))
	go_on(view.warp, 1.0)
	var image := await shot(view)
	var alone_50 := white_centroid(image)
	show_stars(view, true)
	var all_50 := white_centroid(await shot(view))
	var h := float(image.get_height())
	var far_35 := far_end(view, 3.5)
	var far_50 := far_end(view, 5.0)
	var on_far_end := alone_35.distance_to(far_35) <= 0.01 * h and alone_50.distance_to(far_50) <= 0.01 * h
	var swayed := alone_35.distance_to(alone_50) >= 0.15 * h
	var follows := (all_50 - all_35).dot(far_50 - far_35) / (far_50 - far_35).length_squared()
	check(glow > 150.0 and calm < 40.0 and on_far_end and swayed and follows >= 0.3 and follows <= 0.65,
			"test_the_far_end_glows_and_sways",
			("mean luma near the far end %.1f before play, %.1f at 4.0 s; backdrop's white centroid off the far end"
			+ " by %.4f H at 3.5 s and %.4f H at 5.0 s, %.4f H apart; with the stars it follows %.3f of the far end")
			% [calm, glow, alone_35.distance_to(far_35) / h, alone_50.distance_to(far_50) / h,
			alone_35.distance_to(alone_50) / h, follows])
	view.free()


func test_rings_rush_along_the_walls() -> void:
	var view: WarpView = await new_view()
	show_stars(view, false)
	var calm := ring_pixels(await shot(view), far_end(view, -INF)).size()
	run_to(view.warp, 4.0)
	var travel := await shot(view)
	var rings := ring_pixels(travel, far_end(view, 4.0)).size()
	check(rings >= 0.001 * pixels(travel) and calm == 0, "test_rings_rush_along_the_walls",
			"ring blue beyond 0.25 H of the far end: %d before play, %s at 4.0 s" % [calm, share(rings, travel)])
	view.free()


## Each ring sits on the tube's wall: ring k is at depth z = (k * ring_gap - travelled) mod
## (rings * ring_gap) + NEAR, so it shows as a circle of radius WALL / z * FOCAL around the far
## end's share of the sway at z. The depths come from what the tunnel sends; the radius is the
## spec's. A tube 10 % wider puts none of its rings there.
func test_the_rings_sit_on_the_tube_wall() -> void:
	var view: WarpView = await new_view()
	show_stars(view, false)
	run_to(view.warp, 4.0)
	var image := await shot(view)
	var circles := ring_circles(view)
	var near := 0.005 * image.get_height()
	var on_a_wall := func(at: Vector2) -> bool:
		return circles.any(func(circle: Array) -> bool: return absf(at.distance_to(circle[0]) - circle[1]) <= near)
	var rings := ring_pixels(image, far_end(view, 4.0))
	var on_rings := rings.filter(on_a_wall).size()
	check(rings.size() >= 0.001 * pixels(image) and on_rings >= 0.9 * rings.size(), "test_the_rings_sit_on_the_tube_wall",
			"at 4.0 s, %d of the %s ring blue pixels beyond 0.25 H of the far end lie within 0.005 H of a ring of radius 0.42 at its depth"
			% [on_rings, share(rings.size(), image)])
	view.free()


## Never a(4.5) - a(3.5): the mean sits near PI and wraps.
func test_the_tube_turns() -> void:
	var view: WarpView = await new_view()
	run_to(view.warp, 3.5)
	var before := teal_angle(await shot(view))
	go_on(view.warp, 1.0)
	var after := teal_angle(await shot(view))
	var turned := angle_difference(before, after)
	check(turned >= 0.45 and turned <= 1.35, "test_the_tube_turns",
			"teal turned %.3f rad from 3.5 to 4.5 s (mean angle %.3f, then %.3f)" % [turned, before, after])
	view.free()


## At top spin a streak's tail is where the wall was 0.1 s of spin before, 0.09 rad back, so the
## streaks lean off the radial lines. spin_rate moves nothing but the tails, so the same moment
## drawn with spin_rate 0 is the picture with untwisted tails, and the lean between the two is the
## twist's alone. It is positive for tails that trail the spin and grows with the twist: 0.0224 rad
## for 0.05 s of spin, 0.0448 for 0.1 s, 0.0900 for 0.2 s. So 0.03 to 0.065 rad holds the twist
## between about 0.07 and 0.145 s; tails that lead the spin lean the other way.
func test_the_tails_trail_the_spin() -> void:
	var view: WarpView = await new_view()
	run_to(view.warp, 4.0)
	var twisted := lean(await shot(view))
	view.warp.get_node("View/Stars").material.set_shader_parameter("spin_rate", 0.0)
	var untwisted := lean(await shot(view))
	var leaning := twisted - untwisted
	check(leaning >= 0.03 and leaning <= 0.065, "test_the_tails_trail_the_spin",
			"at 4.0 s the streaks lean %.4f rad off the radial lines, %.4f rad with untwisted tails: %.4f from the twist"
			% [twisted, untwisted, leaning])
	view.free()


## Idle, the stars drift STAR_SPAN in STAR_SPAN / IDLE_SPEED seconds: each one is back at the same
## depth, so without a fresh layout for each comeback the two pictures would be the same.
func test_stars_come_back_at_new_spots() -> void:
	var view: WarpView = await new_view()
	var first := await shot(view)
	view.warp.advance(WarpTunnel.STAR_SPAN / WarpTimeline.IDLE_SPEED)
	var again := await shot(view)
	var lit_first := lit_pixels(first)
	var lit_again := lit_pixels(again)
	var lit := lit_in_either(first, again)
	var moved := differing(first, again, lit).size()
	var shown := lit_first >= 0.003 * pixels(first) and lit_again >= 0.003 * pixels(again)
	check(shown and moved >= 0.5 * lit.size(), "test_stars_come_back_at_new_spots",
			"lit %s, then %s; %d of the %d pixels lit in either differ"
			% [share(lit_first, first), share(lit_again, again), moved, lit.size()])
	view.free()


## Idle, so only the distance moves. A loop that is not a whole number of layouts re-lays the stars
## when the distance wraps. Each compared frame must show its stars: black frames never change.
func test_nothing_jumps_when_the_distance_wraps() -> void:
	var wraps_at := WarpTunnel.LOOP / WarpTimeline.IDLE_SPEED
	var at_wrap := await step_change(wraps_at)
	var elsewhere := await step_change(10.0)
	var lit: Array = at_wrap.lit + elsewhere.lit
	var shown := lit.all(func(count: int) -> bool: return count >= 0.003 * at_wrap.pixels)
	check(shown and at_wrap.changed <= 2 * elsewhere.changed + 20, "test_nothing_jumps_when_the_distance_wraps",
			"%d pixels change in the step across the wrap at %.3f s, %d in a step at 10 s; lit %s of %d"
			% [at_wrap.changed, wraps_at, elsewhere.changed, lit, at_wrap.pixels])


## The rings come back to the same places when the distance wraps.
func test_the_rings_fit_the_loop() -> void:
	var rest := fposmod(WarpTunnel.LOOP, WarpTunnel.RING_GAP * WarpTunnel.RINGS)
	check(rest == 0.0, "test_the_rings_fit_the_loop",
			"the loop of %.2f leaves %.4f after whole spans of %d rings %.2f apart"
			% [WarpTunnel.LOOP, rest, WarpTunnel.RINGS, WarpTunnel.RING_GAP])


## Nothing but advance() moves the picture: not TIME, not the frame count. The moment must show its
## streaks: black frames never change.
func test_a_frozen_moment_stays_still() -> void:
	var view: WarpView = await new_view()
	run_to(view.warp, 4.0)
	var image := await shot(view)
	var lit := lit_pixels(image)
	var first := image.get_data()
	var same := 0
	for frame in 60:
		same += int((await shot(view)).get_data() == first)
	check(lit >= 0.15 * pixels(image) and same == 60, "test_a_frozen_moment_stays_still",
			"lit %s; %d of the next 60 frames are the same as the first" % [share(lit, image), same])
	view.free()


## The moment must show its streaks: black frames are always alike.
func test_the_picture_does_not_depend_on_the_frame_rate() -> void:
	var a: WarpView = await new_view()
	var b: WarpView = await new_view()
	var c: WarpView = await new_view()
	run_to(a.warp, 4.0)
	b.warp.play()
	for i in 96:
		b.warp.advance(1.0 / 24.0)
	c.warp.play()
	c.warp.advance(4.0)
	var at_60 := await shot(a)
	var lit := lit_pixels(at_60)
	var to_b := largest_difference(at_60, await shot(b))
	var to_c := largest_difference(at_60, await shot(c))
	check(lit >= 0.15 * pixels(at_60) and to_b <= 2 and to_c <= 2, "test_the_picture_does_not_depend_on_the_frame_rate",
			"at 4.0 s, lit %s at 60 fps; 24 fps differs by up to %d / 255, one step by up to %d / 255"
			% [share(lit, at_60), to_b, to_c])
	a.free()
	b.free()
	c.free()


## A name the shaders lack is set silently, and a uniform the tunnel never sends stays at its default.
func test_every_uniform_the_tunnel_sets_is_in_its_shaders() -> void:
	var view: WarpView = await new_view()
	var keys := view.warp.uniforms(Vector2(480, 270)).keys()
	var declared := {}
	for path in ["View/Backdrop", "View/Stars"]:
		for name in uniform_names(view.warp.get_node_or_null(path)):
			declared[name] = true
	var names := declared.keys()
	keys.sort()
	names.sort()
	check(keys == names, "test_every_uniform_the_tunnel_sets_is_in_its_shaders",
			"the tunnel sets %s, the shaders declare %s" % [keys, names])
	view.free()


## The preview, measured on a seeded render of its own code, has 0.2050 H.
func test_the_travel_core_is_as_white_as_the_preview() -> void:
	var view: WarpView = await new_view(4.0)
	run_to(view.warp, 4.0)
	var image := await shot(view)
	var radius := sqrt(where(image, is_white).size() / PI) / image.get_height()
	check(absf(radius - 0.205) <= 0.006, "test_the_travel_core_is_as_white_as_the_preview",
			"at 4.0 s in %s, the white is a disc of %.4f H" % [image.get_size(), radius])
	view.free()


## A new view on the whole window. It is disabled, so only advance() moves it. Both settings are
## made before add_child, as a scene that stores them would.
func new_view(render_scale := 1.0) -> WarpView:
	var view: WarpView = VIEW.instantiate()
	view.render_scale = render_scale
	view.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(view)
	await process_frame
	return view


## The picture of the frame drawn after the last advance().
func shot(view: WarpView) -> Image:
	await RenderingServer.frame_post_draw
	var image: Image = view.get_node("Viewport").get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Counts steps rather than adding up seconds, which would overshoot by one step.
func run_to(warp: WarpTunnel, t: float) -> void:
	warp.play()
	go_on(warp, t)


func go_on(warp: WarpTunnel, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		warp.advance(STEP)


## Hidden stars leave the backdrop alone.
func show_stars(view: WarpView, shown: bool) -> void:
	view.warp.get_node("View/Stars").visible = shown


## Where the far end of the tube is at t: the centre, moved by the sway in view heights.
func far_end(view: WarpView, t: float) -> Vector2:
	var size := Vector2(view.get_node("Viewport").size)
	return size / 2.0 + view.warp.timeline.sway(t, size.x / size.y) * size.y


## One 1/60 s step of an idle view, from clock - 1/120 to clock + 1/120: how many pixels change, how
## many are lit in each of its two frames, and how many pixels a frame has.
func step_change(clock: float) -> Dictionary:
	var view: WarpView = await new_view()
	view.warp.advance(clock - STEP / 2.0)
	var before := await shot(view)
	view.warp.advance(STEP)
	var after := await shot(view)
	view.free()
	return {
		"changed": differing(before, after, centres(before)).size(),
		"lit": [lit_pixels(before), lit_pixels(after)],
		"pixels": pixels(before),
	}


func uniform_names(node: CanvasItem) -> Array:
	var list: Array = node.material.shader.get_shader_uniform_list() if node else []
	return list.map(func(uniform: Dictionary) -> String: return uniform.name)


func pixels(image: Image) -> int:
	return image.get_width() * image.get_height()


func share(count: int, image: Image) -> String:
	return "%d (%.2f %%)" % [count, 100.0 * count / pixels(image)]


## The centre of every pixel, row by row.
func centres(image: Image) -> Array:
	var all := []
	for i in pixels(image):
		all.append(Vector2(i % image.get_width() + 0.5, floorf(float(i) / image.get_width()) + 0.5))
	return all


func colour(image: Image, at: Vector2) -> Color:
	return image.get_pixelv(Vector2i(at))


## The centres of the pixels whose colour passes keep.
func where(image: Image, keep: Callable) -> Array:
	return centres(image).filter(func(at: Vector2) -> bool: return keep.call(colour(image, at)))


func lit_pixels(image: Image) -> int:
	return where(image, is_lit).size()


## How many lit pixels are teal, blue and violet.
func band_pixels(image: Image) -> Array:
	return range(BANDS.size()).map(func(band: int) -> int: return where(image, in_band.bind(band)).size())


## The centres of the pixels lit in a or in b.
func lit_in_either(a: Image, b: Image) -> Array:
	return centres(a).filter(func(at: Vector2) -> bool: return is_lit(colour(a, at)) or is_lit(colour(b, at)))


## The centres, among those given, of the pixels that differ between a and b.
func differing(a: Image, b: Image, among: Array) -> Array:
	return among.filter(func(at: Vector2) -> bool: return differ(colour(a, at), colour(b, at)))


## The sum of values, starting from zero (0.0 or Vector2.ZERO).
func total(values: Array, zero: Variant) -> Variant:
	return values.reduce(func(sum: Variant, value: Variant) -> Variant: return sum + value, zero)


func white_centroid(image: Image) -> Vector2:
	var white := where(image, is_white)
	return total(white, Vector2.ZERO) / float(white.size())


## Over the pixels within 0.06 H of point.
func mean_luma_near(image: Image, point: Vector2) -> float:
	var radius := 0.06 * image.get_height()
	var near := centres(image).filter(func(at: Vector2) -> bool: return at.distance_to(point) <= radius)
	return total(near.map(func(at: Vector2) -> float: return luma(colour(image, at))), 0.0) / near.size()


## The centres of the ring blue pixels farther than 0.25 H from the far end, out of the reach of
## its glow.
func ring_pixels(image: Image, far: Vector2) -> Array:
	var reach := 0.25 * image.get_height()
	return where(image, is_ring_blue).filter(func(at: Vector2) -> bool: return at.distance_to(far) > reach)


## Where the tube's rings are in the view's picture now, each as [centre, radius] in pixels, from
## the values the tunnel sends and the spec's space (see test_the_rings_sit_on_the_tube_wall).
func ring_circles(view: WarpView) -> Array:
	var size := Vector2(view.get_node("Viewport").size)
	var values := view.warp.uniforms(size)
	var circles := []
	for k in values.rings:
		var z: float = fposmod(k * values.ring_gap - values.travelled, values.rings * values.ring_gap) + NEAR
		var sway_share := pow(minf(z, FAR) / FAR, 1.5)
		circles.append([size / 2.0 + values.sway * sway_share * size.y, WALL / z * FOCAL * size.y])
	return circles


## The mean angle from the radial lines out of the view's centre to the streaks, beyond 0.25 H of
## the centre. A pixel's streak runs across its luma gradient, and it counts by the gradient's
## square. Lines have no direction, so their angles are averaged doubled.
func lean(image: Image) -> float:
	var centre := Vector2(image.get_size()) / 2.0
	var reach := 0.25 * image.get_height()
	var beyond := centres(image).filter(func(at: Vector2) -> bool: return at.distance_to(centre) > reach)
	var doubled := beyond.map(func(at: Vector2) -> Vector2: return doubled_lean(gradient(image, at), at - centre))
	return total(doubled, Vector2.ZERO).angle() / 2.0


## The angle from radial to the line across slope, doubled, as a vector as long as slope's square.
func doubled_lean(slope: Vector2, radial: Vector2) -> Vector2:
	return Vector2.from_angle(2.0 * (slope.angle() + PI / 2.0 - radial.angle())) * slope.length_squared()


## The luma gradient at the pixel centred at at, by central differences, clamped at the edges.
func gradient(image: Image, at: Vector2) -> Vector2:
	var pixel := Vector2i(at)
	var last := image.get_size() - Vector2i.ONE
	var across := luma(image.get_pixelv((pixel + Vector2i.RIGHT).clamp(Vector2i.ZERO, last)))
	across -= luma(image.get_pixelv((pixel + Vector2i.LEFT).clamp(Vector2i.ZERO, last)))
	var down := luma(image.get_pixelv((pixel + Vector2i.DOWN).clamp(Vector2i.ZERO, last)))
	down -= luma(image.get_pixelv((pixel + Vector2i.UP).clamp(Vector2i.ZERO, last)))
	return Vector2(across, down)


## The circular mean of the directions from the view's centre to the lit teal pixels.
func teal_angle(image: Image) -> float:
	var centre := Vector2(image.get_size()) / 2.0
	var teal := where(image, in_band.bind(TEAL))
	return total(teal.map(func(at: Vector2) -> Vector2: return (at - centre).normalized()), Vector2.ZERO).angle()


func largest_difference(a: Image, b: Image) -> int:
	var data_a := a.get_data()
	var data_b := b.get_data()
	var largest := 0
	for i in data_a.size():
		largest = maxi(largest, absi(data_a[i] - data_b[i]))
	return largest


func luma(c: Color) -> float:
	return REC_709.dot(Vector3(c.r8, c.g8, c.b8))


func brightest(c: Color) -> int:
	return maxi(c.r8, maxi(c.g8, c.b8))


func dimmest(c: Color) -> int:
	return mini(c.r8, mini(c.g8, c.b8))


func is_lit(c: Color) -> bool:
	return brightest(c) > LIT


func is_saturated(c: Color) -> bool:
	return is_lit(c) and brightest(c) - dimmest(c) > 0.4 * brightest(c)


func is_white(c: Color) -> bool:
	return dimmest(c) >= WHITE


func in_band(c: Color, band: int) -> bool:
	return is_lit(c) and is_within(c.h * 360.0, BANDS[band])


## True when value is from bounds.x to bounds.y.
func is_within(value: float, bounds: Vector2) -> bool:
	return value >= bounds.x and value <= bounds.y


func is_ring_blue(c: Color) -> bool:
	return c.b8 >= 20 and c.b8 > maxi(c.r8, c.g8)


func differ(a: Color, b: Color) -> bool:
	return maxi(absi(a.r8 - b.r8), maxi(absi(a.g8 - b.g8), absi(a.b8 - b.b8))) > DIFFERENT


## The engine prints what it logged above the test's line; the line only counts it.
func check(ok: bool, name: String, detail: String) -> void:
	var errors := logged.take()
	var passed := ok and errors.is_empty()
	print("%s  %s  (%s%s)" % ["PASS" if passed else "FAIL", name, detail, errors])
	reported.append(name)
	failed = failed or not passed
