extends SceneTree
## Nothing in outer space may jump when Godot restarts the shader clock (TIME) after an hour.
## Every motion in the shaders must make a whole number of turns per hour for that.
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/hour_wrap_test.gd
## Quits with 1 if it fails. It plays the game very fast until just before the hour, then at normal
## speed. Only the shader clock moves things: the scripts of the scene are stopped, and every frame
## lasts exactly 1/60 s (--fixed-fps), so the same frames are compared on every run.

const SCENE := preload("res://outer_space.tscn")
const ROLLOVER := 3600.0 # rendering/limits/time/time_rollover_secs
const PROBE := 32 # pixels: the corner where a square shows TIME. The window shrinks it, so not smaller

var failed := false


func _initialize() -> void:
	var scene: Node3D = SCENE.instantiate()
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(scene)
	(scene.get_node("PreviewCamera") as Camera3D).make_current()
	root.add_child(clock_probe())

	var shot := await take_shot()
	while shot.time < ROLLOVER - 1.0:
		# Godot reads the time scale once per frame, so it slows down well before the hour.
		Engine.time_scale = clampf((ROLLOVER - 1.0 - shot.time) * 2.0, 1.0, 500.0)
		shot = await take_shot()
	Engine.time_scale = 1.0
	var shots: Array[Dictionary] = [await take_shot(), await take_shot()]
	while shots[-1].time > shots[-2].time:
		shots.append(await take_shot())

	var ordinary := 0 # the most pixels that change between two frames before the hour
	for i in range(shots.size() - 3, shots.size() - 13, -1):
		ordinary = maxi(ordinary, changed_pixels(shots[i - 1].image, shots[i].image))
	var at_wrap := changed_pixels(shots[-2].image, shots[-1].image)
	check(shots.size() >= 14 and at_wrap <= ordinary * 2 + 20, "test_nothing_jumps_when_the_shader_clock_wraps",
			"pixels that change: at most %d between two frames before the hour, %d across it (%.3f s -> %.3f s)"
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
	var image := root.get_texture().get_image()
	var c := image.get_pixel(1, 1)
	var time := c.r * 3600.0
	time += wrapf(c.g * 60.0 - time, -30.0, 30.0) # the minutes are more precise than the hours
	time += wrapf(c.b - time, -0.5, 0.5) # and the seconds more than the minutes
	return {"image": image, "time": time}


## How many pixels changed by more than 24 steps (out of 255) in a colour, outside the probe.
func changed_pixels(a: Image, b: Image) -> int:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			if x < PROBE and y < PROBE:
				continue
			var d := a.get_pixel(x, y) - b.get_pixel(x, y)
			if maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) > 24.0 / 255.0:
				count += 1
	return count


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	failed = failed or not ok
