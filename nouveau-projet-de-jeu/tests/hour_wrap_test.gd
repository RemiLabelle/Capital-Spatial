extends SceneTree
## Nothing in outer space may jump when Godot restarts the shader clock (TIME) after an hour.
## Every motion in the shaders must make a whole number of turns per hour for that.
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/hour_wrap_test.gd
## Quits with 1 if it fails. It plays the game very fast until just before the hour, then at normal
## speed. Only the shader clock moves things: the scripts of the scene are stopped, and every frame
## lasts exactly 1/60 s (--fixed-fps), so the same frames are compared on every run.
## It looks through the camera of the scene, and through six more cameras all around the player that
## see only the sky, at a larger size: the pulsing stars are small, and a jump of a few of them would
## be lost among the rocks, whose flat facets change pixels at once when an edge crosses them.

const SCENE := preload("res://outer_space.tscn")
const ROLLOVER := 3600.0 # rendering/limits/time/time_rollover_secs
const PROBE := 32 # pixels: the corner where a square shows TIME. The window shrinks it, so not smaller
const AROUND := 6
const AROUND_SIZE := Vector2i(640, 360)

var failed := false


func _initialize() -> void:
	var scene: Node3D = SCENE.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	(scene.get_node("PreviewCamera") as Camera3D).make_current()
	root.add_child(clock_probe())
	look_around(scene)

	var shot := await take_shot()
	while shot.time < ROLLOVER - 1.0:
		# Godot reads the time scale once per frame, so it slows down well before the hour.
		Engine.time_scale = clampf((ROLLOVER - 1.0 - shot.time) * 2.0, 1.0, 500.0)
		shot = await take_shot()
	Engine.time_scale = 1.0
	var shots: Array[Dictionary] = [await take_shot(), await take_shot()]
	while shots[-1].time > shots[-2].time:
		shots.append(await take_shot())

	for part in [[0, "the scene", 1], [1, "the sky all around", AROUND]]:
		var ordinary := 0 # the most sudden changes in a frame before the hour
		for i in range(shots.size() - 2, shots.size() - 12, -1):
			ordinary = maxi(ordinary, sudden_changes(shots[i - 2], shots[i - 1], shots[i], part[0], part[2]))
		var at_wrap := sudden_changes(shots[-3], shots[-2], shots[-1], part[0], part[2])
		check(shots.size() >= 14 and at_wrap <= ordinary * 2 + 20, "test_nothing_jumps_when_the_shader_clock_wraps (%s)" % part[1],
				"pixels that change suddenly: at most %d in a frame before the hour, %d across it (%.3f s -> %.3f s)"
				% [ordinary, at_wrap, shots[-2].time, shots[-1].time])
	quit(1 if failed else 0)


## A small square in the corner that shows TIME in its colour: red counts hours, green minutes, blue seconds.
func clock_probe() -> CanvasLayer:
	# The shader needs its code before the material goes on the square, or the square stays white.
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment() { COLOR = vec4(fract(TIME / 3600.0), fract(TIME / 60.0), fract(TIME), 1.0); }"
	var material := ShaderMaterial.new()
	material.shader = shader
	var square := ColorRect.new()
	square.size = Vector2(PROBE, PROBE)
	square.material = material
	var layer := CanvasLayer.new()
	layer.add_child(square)
	return layer


## Waits for the next drawn frame. Returns its picture and the TIME it was drawn at.
func take_shot() -> Dictionary:
	await process_frame
	await RenderingServer.frame_post_draw
	var images: Array[Image] = [root.get_texture().get_image()]
	for view in root.find_children("Around*", "SubViewport", true, false):
		images.append(view.get_texture().get_image())
	var c := images[0].get_pixel(1, 1)
	var time := c.r * 3600.0
	time += wrapf(c.g * 60.0 - time, -30.0, 30.0) # the minutes are more precise than the hours
	time += wrapf(c.b - time, -0.5, 0.5) # and the seconds more than the minutes
	return {"images": images, "time": time}


func look_around(scene: Node3D) -> void:
	for v in AROUND:
		var view := SubViewport.new()
		view.name = "Around%d" % v
		view.size = AROUND_SIZE
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var eye := Camera3D.new()
		eye.fov = 75.0
		eye.far = 1500.0
		eye.rotation.y = TAU * v / AROUND
		eye.cull_mask = 0 # the sky only
		view.add_child(eye)
		scene.add_child(view)


## How many pixels changed suddenly between the last two of three shots taken 1/60 s apart: by
## more than 24 steps (out of 255) more than between the first two. Smooth motion, even fast like a
## shooting star, changes a pixel about as much from one frame to the next; a jump does not.
## Only pictures first to first + count - 1 are looked at (0 = the scene, then the sky all around).
func sudden_changes(a: Dictionary, b: Dictionary, c: Dictionary, first_picture: int, count_pictures: int) -> int:
	var count := 0
	for n in range(first_picture, first_picture + count_pictures):
		var first: Image = a.images[n]
		var second: Image = b.images[n]
		var third: Image = c.images[n]
		for y in first.get_height():
			for x in first.get_width():
				if n == 0 and x < PROBE and y < PROBE:
					continue
				var p1 := first.get_pixel(x, y)
				var p2 := second.get_pixel(x, y)
				var p3 := third.get_pixel(x, y)
				var was := maxf(absf(p2.r - p1.r), maxf(absf(p2.g - p1.g), absf(p2.b - p1.b)))
				var now := maxf(absf(p3.r - p2.r), maxf(absf(p3.g - p2.g), absf(p3.b - p2.b)))
				if now - was > 24.0 / 255.0:
					count += 1
	return count


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	failed = failed or not ok
