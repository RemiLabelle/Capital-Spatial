extends SceneTree
## Tests of the moving sky, with a window:
## godot --path . --resolution 320x180 --fixed-fps 60 -s tests/sky_test.gd
## Six cameras look around the player, at the horizon, while the game plays 8 times faster for 120 s.
## Only the sky and the sun are kept: the belt and the planets would hide parts of it.
## Quits with 1 if a test fails.

const SCENE := preload("res://outer_space.tscn")
const VIEWS := 6
const SIZE := Vector2i(640, 360) # each degree of sky gets about a third of what it gets on a 1920 x 1080 screen
const SPEED_UP := 8.0
const GAME_SECONDS := 120.0
const TWINKLE_SECONDS := 6.0
# Measured: between two frames 1/7.5 s apart, twinkling stars change a pixel by at most 80 (of 255);
# a shooting star by 96 to 255.
const SHOOTING_STAR_CHANGE := 90.0

var failed := false


func _initialize() -> void:
	var scene: Node3D = SCENE.instantiate()
	for hidden in ["AsteroidBelt", "Eve", "Adam"]:
		scene.get_node(hidden).free()
	root.add_child(scene)
	var views := look_around(scene)
	var black := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	Engine.time_scale = SPEED_UP

	var frames_per_second := Engine.get_physics_ticks_per_second() / SPEED_UP
	var before: Array[Image] = await take_pictures(views)
	var darkest := before.map(small_copy)
	var brightest := before.map(small_copy)
	var sky_light: Array[float] = []
	var lit_frames: Array[PackedInt32Array] = []
	lit_frames.resize(VIEWS)
	for frame in roundi(GAME_SECONDS * frames_per_second):
		var now: Array[Image] = await take_pictures(views)
		var light := 0.0
		for v in VIEWS:
			if now[v].compute_image_metrics(before[v], false).max > SHOOTING_STAR_CHANGE:
				lit_frames[v].append(frame)
			light += now[v].compute_image_metrics(black, false).mean
			if frame < TWINKLE_SECONDS * frames_per_second:
				keep_extremes(small_copy(now[v]), darkest[v], brightest[v])
		sky_light.append(light)
		before = now

	test_the_painted_stars_twinkle(darkest, brightest)
	test_the_sky_stays_calm(sky_light)
	test_shooting_stars_fall_now_and_then_wherever_the_player_looks(lit_frames, frames_per_second)
	quit(1 if failed else 0)


func test_the_painted_stars_twinkle(darkest: Array, brightest: Array) -> void:
	var changing := 0
	var total := 0
	for v in VIEWS:
		var low: PackedByteArray = darkest[v].get_data()
		var high: PackedByteArray = brightest[v].get_data()
		for i in range(0, low.size(), 4):
			total += 1
			if maxi(high[i] - low[i], maxi(high[i + 1] - low[i + 1], high[i + 2] - low[i + 2])) > 25:
				changing += 1
	check(changing > total / 200, "test_the_painted_stars_twinkle",
			"%d of %d pixels change by more than 10 %% in %d s" % [changing, total, TWINKLE_SECONDS])


func test_the_sky_stays_calm(sky_light: Array[float]) -> void:
	var low: float = sky_light.min()
	var high: float = sky_light.max()
	check(high - low < 0.02 * high, "test_the_sky_stays_calm",
			"the light of the whole sky changes by %.2f %%" % [100.0 * (high - low) / high])


## A shooting star changes pixels a lot for a few frames in a row; one second without ends it.
func test_shooting_stars_fall_now_and_then_wherever_the_player_looks(lit_frames: Array[PackedInt32Array], frames_per_second: float) -> void:
	var counts: Array[int] = []
	for v in VIEWS:
		var falls := 0
		var last := -1000
		for frame in lit_frames[v]:
			if frame - last > frames_per_second:
				falls += 1
			last = frame
		counts.append(falls)
	check(counts.min() >= 2 and counts.max() <= 20, "test_shooting_stars_fall_now_and_then_wherever_the_player_looks",
			"in %d s, shooting stars seen looking each way: %s" % [GAME_SECONDS, counts])


func look_around(scene: Node3D) -> Array[SubViewport]:
	var views: Array[SubViewport] = []
	for v in VIEWS:
		var view := SubViewport.new()
		view.size = SIZE
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var eye := Camera3D.new()
		eye.fov = 75.0
		eye.far = 1500.0
		eye.rotation.y = TAU * v / VIEWS
		view.add_child(eye)
		scene.add_child(view)
		views.append(view)
	return views


func take_pictures(views: Array[SubViewport]) -> Array[Image]:
	await process_frame
	await RenderingServer.frame_post_draw
	var pictures: Array[Image] = []
	for view in views:
		var picture := view.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		pictures.append(picture)
	return pictures


## Every fourth pixel each way: enough stars to see them twinkle, and quick to go through.
func small_copy(picture: Image) -> Image:
	var copy := picture.duplicate()
	copy.resize(SIZE.x / 4, SIZE.y / 4, Image.INTERPOLATE_NEAREST)
	return copy


func keep_extremes(picture: Image, darkest: Image, brightest: Image) -> void:
	var now := picture.get_data()
	var low := darkest.get_data()
	var high := brightest.get_data()
	for i in now.size():
		low[i] = mini(low[i], now[i])
		high[i] = maxi(high[i], now[i])
	darkest.set_data(darkest.get_width(), darkest.get_height(), false, darkest.get_format(), low)
	brightest.set_data(brightest.get_width(), brightest.get_height(), false, brightest.get_format(), high)


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	failed = failed or not ok
