extends "res://tests/cutscene_harness.gd"
## The Eve entry cutscene's look, rendered: the preview scene is played to its run, then posed at a time with
## Timeline.seek(t, true) and paused, and read back from the window (480x270, so a pixel is value x 255). Shares of the
## frame are compared, never counts, so the preview's 1280x720 frames compare. It is also the first committed proof that
## the plasma shaders and the cloud puffs' shader compile on both drivers: the harness fails a test on anything the
## engine logs.
## dotnet build "Nouveau projet de jeu.sln"
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/eve_entry_look_test.gd
## godot --path . --resolution 480x270 --fixed-fps 60 --rendering-driver opengl3_angle -s tests/eve_entry_look_test.gd
## Not headless: a headless run draws nothing.

const PREVIEW := "res://assets/cutscenes/eve_entry/eve_entry_preview.tscn"
const TESTS := [
	"test_core_not_clipped",
	"test_fire_reads_over_cloud",
	"test_frozen_moment_is_still",
	"test_frame_rate_does_not_matter",
]
# Concept C's frame at 6.0 s, cut from its mp4 (30 fps, 1280x720, black bars included, like these renders) with
#   ffmpeg -ss 6.0 -i 2026-12-06-eve-entry-concept-C-one-take.mp4 -frames:v 1 6.0.png
# and counted with Pillow: the pixels with every channel >= 250: 86329 of 921600.
const PREVIEW_CLIPPED_6S := 0.093673
# The most of the frame that may be flat white at 6.0 s.
const MOST_CLIPPED := 0.03
const CLIPPED_FROM := 250
# The fire's colour: plasma cyan, hue 175 to 205 degrees, saturation at least 0.45, value at least 0.6.
const CYAN_HUE_FROM := 175.0
const CYAN_HUE_TO := 205.0
const CYAN_SATURATION := 0.45
const CYAN_VALUE := 0.6
const FIRE_AT := 10.0
# The fire's pixels must be this many times those of concept C's pure light on the same frame, which counts for no
# fewer than this share of the picture (so a frame with none of C's light still has a floor).
const FIRE_OVER_C := 3.0
const FIRE_FLOOR := 0.001
const PLASMA := "EveEntry/Stage/Ship/Body/Plasma"
const BOW_SHOCK := PLASMA + "/BowShock"
const HULL_GLOW := PLASMA + "/HullGlow"
# Every node that draws the fire: the shells, the wake, the head flare, the sparks and the hull glow (its light; its
# copies on the Titan's meshes are hidden separately). CanopyGlow and AlertLamp stay.
const FIRE_PARTS := [PLASMA + "/BowShock", PLASMA + "/Wake", PLASMA + "/Flare", PLASMA + "/Sparks", PLASMA + "/HullGlow"]
const HULL_COPY := "HullGlowCopy"
const SCRATCH := ".superpowers/sdd/2026-12-06-eve-entry-cutscene/scratch/t13"
# A frame that shows something: at least this share of its pixels is further from the median colour than this.
const BUSY_SHARE := 0.05
const BUSY_DISTANCE := 8
# Waiting for the run to start, in frames, and for a render to settle.
const START_FRAMES := 600
const SETTLE_FRAMES := 3
const STILL_AT := 5.0
const STILL_FRAMES := 10
# Two renders of one paused moment differ by 1 in a few dozen pixels and by 2 in one now and then, on both drivers
# (kept the same with the sparks, the wake, the pilot and the clouds each hidden in turn): the renderer is not bit-stable.
const STILL_TOLERANCE := 2
const RATE_AT := 8.5
const RATE_TOLERANCE := 2
const HEAD := "Head"
const TIMELINE := "EveEntry/Timeline"
const SKELETON := "EveEntry/Stage/Ship/Body/Pilot/Astronaut/MainCharacter/Skeleton3D"


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	await run(test_core_not_clipped)
	await run(test_fire_reads_over_cloud)
	await run(test_frozen_moment_is_still)
	await run(test_frame_rate_does_not_matter)
	finish(TESTS)


## The preview's frame at 6.0 s holds more than 3 % of flat white (the core of the fire, clipped): the design measured
## 10 to 13 %, so this proves the render is a real change from it. At 6.0 s the render holds at most 3 %.
func test_core_not_clipped() -> void:
	var preview := await start_run()
	var image := await frame_at(preview, 6.0)
	var share := clipped_share(image)
	var busy := busy_share(image)
	check(PREVIEW_CLIPPED_6S > MOST_CLIPPED and busy >= BUSY_SHARE and share <= MOST_CLIPPED, "test_core_not_clipped",
		"clipped %.4f of the frame (at most %.2f; the preview's %.4f); %.2f of it differs from its median colour"
		% [share, MOST_CLIPPED, PREVIEW_CLIPPED_6S, busy])
	await end_run(preview)


## At 10.0 s, with the ship small over the white cloud deck, the fire still shows. Only the fire is measured: its
## pixels are the plasma-cyan ones of the frame that are not plasma cyan once the fire is hidden (shells, wake, head
## flare, sparks and hull glow invisible; CanopyGlow and AlertLamp stay), so the sea's own cyan does not count. The
## baseline is concept C's pure light on the same frame: the shells with Cover 0 and Rim 0. The preview's whole-frame
## cyan share at 10.0 s (0.167) is not used: it is the open sea between the clouds, not the fire.
func test_fire_reads_over_cloud() -> void:
	var preview := await start_run()
	var image_on := await frame_at(preview, FIRE_AT)
	var shock := preview.get_node(BOW_SHOCK)
	var cover: float = shock.Cover
	var rim: float = shock.Rim
	shock.Cover = 0.0
	shock.Rim = 0.0
	var image_c := await settled_frame()
	shock.Cover = cover
	shock.Rim = rim
	for path in FIRE_PARTS:
		preview.get_node(path).visible = false
	var copies := hull_copies(preview)
	var hull := preview.get_node(HULL_GLOW)
	hull.set_process(false) # it would show its copies again
	for copy in copies:
		copy.visible = false
	var image_off := await settled_frame()
	var rows := picture_rows(image_on)
	var picture_pixels := float((rows.y - rows.x + 1) * image_on.get_width())
	var on := fire_pixels(image_on, image_off, rows)
	var c_look := fire_pixels(image_c, image_off, rows)
	var needed := FIRE_OVER_C * maxf(c_look, FIRE_FLOOR * picture_pixels)
	save_frames(image_on, image_off, image_c)
	check(busy_share(image_on) >= BUSY_SHARE and not copies.is_empty() and on > 0 and on >= needed,
		"test_fire_reads_over_cloud",
		"fire pixels at %.1f s: %d as keyed, %d with Cover 0 and Rim 0 (C's pure light), %.0f needed (%.0fx that or %.1f %% of the %d-pixel picture)"
		% [FIRE_AT, on, c_look, needed, FIRE_OVER_C, FIRE_FLOOR * 100.0, picture_pixels])
	await end_run(preview)


## A paused moment is the same picture ten frames later, and the astronaut's clip did not run on after the pause.
func test_frozen_moment_is_still() -> void:
	var preview := await start_run()
	var first := await frame_at(preview, STILL_AT)
	var skeleton := preview.get_node(SKELETON) as Skeleton3D
	var bone := skeleton.find_bone(HEAD)
	var pose := skeleton.get_bone_pose(bone)
	for i in STILL_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var second := root.get_texture().get_image()
	var worst := worst_difference(first, second)
	var moved := skeleton.get_bone_pose(bone) != pose
	check(worst <= STILL_TOLERANCE and not moved and busy_share(first) >= BUSY_SHARE, "test_frozen_moment_is_still",
		"largest difference %d of 255 (at most %d) over %d frames; his head bone %s"
		% [worst, STILL_TOLERANCE, STILL_FRAMES, "moved" if moved else "stayed"])
	await end_run(preview)


## 8.5 s reached by frames of 1/30 s and by frames of 1/60 s is the same picture: nothing the cutscene draws depends on
## how its time was cut up. The frame time is scaled, since --fixed-fps fixes the step.
func test_frame_rate_does_not_matter() -> void:
	var images := []
	for scale in [2.0, 1.0]:
		Engine.time_scale = scale
		var preview := await start_run()
		var timeline := preview.get_node(TIMELINE) as AnimationPlayer
		var step: float = scale / 60.0
		while timeline.current_animation_position < RATE_AT - 0.5 * step:
			await process_frame
		images.append(await frame_at(preview, RATE_AT))
		await end_run(preview)
		Engine.time_scale = 1.0
	var worst := worst_difference(images[0], images[1])
	check(worst <= RATE_TOLERANCE and busy_share(images[0]) >= BUSY_SHARE, "test_frame_rate_does_not_matter",
		"largest difference %d of 255 (at most %d) between 30 and 60 frames a second" % [worst, RATE_TOLERANCE])


## Adds the preview and waits, a frame at a time, until the run has started: the timeline plays `opening`. This holds
## whether the preview plays at once or after a warm-up.
func start_run() -> Node:
	var preview: Node = load(PREVIEW).instantiate()
	root.add_child(preview)
	var timeline := preview.get_node(TIMELINE) as AnimationPlayer
	var frames := 0
	while not (timeline.is_playing() and timeline.current_animation == "opening") and frames < START_FRAMES:
		await process_frame
		frames += 1
	return preview


## Poses the run at a time, pauses it, lets a render settle and reads the window back.
func frame_at(preview: Node, time: float) -> Image:
	var timeline := preview.get_node(TIMELINE) as AnimationPlayer
	timeline.seek(time, true)
	timeline.pause()
	for i in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## Lets a render settle after an edit to the scene (the plasma applies itself in _Process) and reads the window back.
func settled_frame() -> Image:
	for i in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## The hull glow's copies on the Titan's meshes (internal children, so found by walking the tree with them).
func hull_copies(node: Node) -> Array:
	var found := []
	for child in node.get_children(true):
		if child.name == HULL_COPY:
			found.append(child)
		found.append_array(hull_copies(child))
	return found


## The first and last row of the picture: the rows that are not entirely black (the rest are the letterbox bars).
func picture_rows(image: Image) -> Vector2i:
	var first := -1
	var last := -1
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.r8 > 2 or c.g8 > 2 or c.b8 > 2:
				if first < 0:
					first = y
				last = y
				break
	return Vector2i(first, last)


func is_plasma_cyan(c: Color) -> bool:
	var hue := c.h * 360.0
	return hue >= CYAN_HUE_FROM and hue <= CYAN_HUE_TO and c.s >= CYAN_SATURATION and c.v >= CYAN_VALUE


## The pixels, inside the picture, that are plasma cyan in `image` and are not once the fire is hidden (`without`).
func fire_pixels(image: Image, without: Image, rows: Vector2i) -> int:
	var count := 0
	for y in range(rows.x, rows.y + 1):
		for x in image.get_width():
			if is_plasma_cyan(image.get_pixel(x, y)) and not is_plasma_cyan(without.get_pixel(x, y)):
				count += 1
	return count


## The three frames of the fire test, for looking at: the scratch folder, when it exists (a checkout without it saves nothing).
func save_frames(on: Image, off: Image, c_look: Image) -> void:
	var folder := ProjectSettings.globalize_path("res://").path_join("../" + SCRATCH)
	if not DirAccess.dir_exists_absolute(folder):
		return
	on.save_png(folder.path_join("fire_10s_on.png"))
	off.save_png(folder.path_join("fire_10s_off.png"))
	c_look.save_png(folder.path_join("fire_10s_c_look.png"))


func end_run(preview: Node) -> void:
	preview.free()
	await process_frame


## The share of pixels with every channel at least 250.
func clipped_share(image: Image) -> float:
	var data := rgb(image)
	var count := 0
	for i in range(0, data.size(), 3):
		if data[i] >= CLIPPED_FROM and data[i + 1] >= CLIPPED_FROM and data[i + 2] >= CLIPPED_FROM:
			count += 1
	return float(count) / pixels_in(data)


## The share of pixels that lie further than BUSY_DISTANCE (in one channel) from the frame's median colour.
func busy_share(image: Image) -> float:
	var data := rgb(image)
	var median := []
	for channel in 3:
		var histogram := PackedInt32Array()
		histogram.resize(256)
		for i in range(channel, data.size(), 3):
			histogram[data[i]] += 1
		var seen := 0
		var level := 0
		while level < 255 and seen + histogram[level] < pixels_in(data) / 2.0:
			seen += histogram[level]
			level += 1
		median.append(level)
	var count := 0
	for i in range(0, data.size(), 3):
		if absi(data[i] - median[0]) > BUSY_DISTANCE or absi(data[i + 1] - median[1]) > BUSY_DISTANCE \
				or absi(data[i + 2] - median[2]) > BUSY_DISTANCE:
			count += 1
	return float(count) / pixels_in(data)


## The largest difference of any channel of any pixel, in 1/255; a size that differs is the largest there is.
func worst_difference(a: Image, b: Image) -> int:
	if a.get_size() != b.get_size():
		return 255
	var one := rgb(a)
	var two := rgb(b)
	var worst := 0
	for i in one.size():
		worst = maxi(worst, absi(one[i] - two[i]))
	return worst


## How many pixels a byte array of red, green, blue triples holds.
func pixels_in(data: PackedByteArray) -> float:
	return data.size() / 3.0


## The image's pixels as bytes, red, green, blue in turn.
func rgb(image: Image) -> PackedByteArray:
	var copy := image.duplicate() as Image
	copy.convert(Image.FORMAT_RGB8)
	return copy.get_data()
