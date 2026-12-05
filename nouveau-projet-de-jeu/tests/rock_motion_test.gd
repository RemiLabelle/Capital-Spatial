extends SceneTree
## Tests of the slow motion of the belt's rocks, with a window:
## godot --path . --resolution 640x360 --fixed-fps 60 -s tests/rock_motion_test.gd
## One real rock of the belt at a time is drawn alone, with a copy of its own material, in front of an
## orthographic camera, while the game plays 10 times faster. Its pictures show whether it moved.
## Quits with 1 if a test fails.

const BELT := preload("res://assets/space/belt/asteroid_belt.tscn")
const SPEED_UP := 10.0
const GAME_SECONDS := 45.0 # longer than the slowest bob (33 s) and the slowest lean (40 s)
const PICTURES := 30
const FRAME_METRES_PER_SCALE := 8.0 # the picture is 8 rock scales high

var failed := false
var camera := Camera3D.new()
var picture_size: Vector2i # of the pictures watch() takes


func _initialize() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(camera)
	var belt: Node3D = BELT.instantiate()
	Engine.time_scale = SPEED_UP

	var still := draw_alone(belt, func(custom: Color) -> bool: return custom.a == 0.0 and custom.g > 0.0)
	sun.look_at_from_position(camera.position, still.position)
	var masks: Array[PackedByteArray] = await watch()
	still.queue_free()
	test_rocks_that_do_not_spin_lean(masks)

	var spinning := draw_alone(belt, func(custom: Color) -> bool: return custom.a != 0.0)
	spinning.material_override.set_shader_parameter("spin_strength", 0.0)
	sun.look_at_from_position(camera.position, spinning.position)
	masks = await watch()
	spinning.queue_free()
	test_spinning_rocks_bob_even_when_spin_is_turned_off(masks, spinning.get_meta("scale"))

	still = draw_alone(belt, func(custom: Color) -> bool: return custom.a == 0.0 and custom.g > 0.0, 0.0)
	sun.look_at_from_position(camera.position, still.position)
	var still_masks: Array[PackedByteArray] = await watch()
	still.queue_free()
	spinning = draw_alone(belt, func(custom: Color) -> bool: return custom.a != 0.0, 0.0)
	spinning.material_override.set_shader_parameter("spin_strength", 0.0)
	sun.look_at_from_position(camera.position, spinning.position)
	masks = await watch()
	test_a_rock_with_no_room_stays_put(still_masks, masks)

	belt.free()
	quit(1 if failed else 0)


## A still rock leans one way and back: its outline moves. (Its shading would also change if only its
## normals turned, so the outline is what is checked.) Measured at 640 x 360: 93 of 204 outline pixels
## move when the rock leans, 13 when only its normals turn.
func test_rocks_that_do_not_spin_lean(masks: Array[PackedByteArray]) -> void:
	var first := masks[0]
	var outline := outline_length(first)
	var most := 0
	for mask in masks:
		var moved := 0
		for i in mask.size():
			moved += int(mask[i] != first[i])
		most = maxi(most, moved)
	check(most > outline / 4, "test_rocks_that_do_not_spin_lean",
			"up to %d pixels of the rock's outline move; the outline is %d pixels long" % [most, outline])


## With spin_strength at 0 (its comment says: no rock spins), a spinning rock no longer turns, but it still
## floats up and down by bob_metres, and it does not start leaning like the still rocks.
func test_spinning_rocks_bob_even_when_spin_is_turned_off(masks: Array[PackedByteArray], scale: float) -> void:
	var metres_per_pixel := scale * FRAME_METRES_PER_SCALE / picture_size.y
	var heights: Array[float] = []
	for mask in masks:
		heights.append(height_of_rock(mask) * metres_per_pixel)
	var bob: float = load("res://assets/space/asteroids/asteroid_rock_material.tres").get_shader_parameter("bob_metres")
	var travel: float = heights.max() - heights.min()
	check(travel > bob, "test_spinning_rocks_bob_even_when_spin_is_turned_off",
			"the rock goes up and down by %.2f m in %d s (bob_metres %.2f, so up to %.2f)" % [travel, GAME_SECONDS, bob, 2.0 * bob])


## A rock's room (the alpha of its colour) is the share of its lean or bob it may use, so that it never
## meets a close neighbour. With no room, a still rock does not lean and a spinning one does not bob.
func test_a_rock_with_no_room_stays_put(still_masks: Array[PackedByteArray], spinning_masks: Array[PackedByteArray]) -> void:
	var moved := 0
	for mask in still_masks:
		for i in mask.size():
			moved += int(mask[i] != still_masks[0][i])
	var heights: Array[float] = []
	for mask in spinning_masks:
		heights.append(height_of_rock(mask))
	var rows: float = heights.max() - heights.min()
	check(moved == 0 and rows < 0.5, "test_a_rock_with_no_room_stays_put",
			"the still rock's outline changes by %d pixels, the spinning rock goes up and down by %.1f pixels" % [moved, rows])


## Copies the first rock of the belt whose custom data is_wanted, alone, with its transform, a copy
## of its material and the given room, and points the camera at it from outside the map.
func draw_alone(belt: Node3D, is_wanted: Callable, room := 1.0) -> MultiMeshInstance3D:
	for drawn: MultiMeshInstance3D in belt.get_node("Rocks").find_children("*", "MultiMeshInstance3D"):
		var source := drawn.multimesh
		for i in source.instance_count:
			if not is_wanted.call(source.get_instance_custom_data(i)):
				continue
			var place := source.get_instance_transform(i)
			var scale := place.basis.get_scale().x
			var alone := MultiMesh.new()
			alone.transform_format = MultiMesh.TRANSFORM_3D
			alone.use_colors = true
			alone.use_custom_data = true
			alone.mesh = source.mesh
			alone.instance_count = 1
			# The node holds the place and the instance the turn and size: the shader sees the same rock.
			alone.set_instance_transform(0, Transform3D(place.basis, Vector3.ZERO))
			alone.set_instance_color(0, Color(1.0, 1.0, 1.0, room))
			alone.set_instance_custom_data(0, source.get_instance_custom_data(i))
			var rock := MultiMeshInstance3D.new()
			rock.multimesh = alone
			rock.material_override = drawn.material_override.duplicate()
			rock.position = place.origin
			rock.extra_cull_margin = 1000.0
			rock.set_meta("scale", scale)
			root.add_child(rock)
			var outward := Vector3(place.origin.x, 0.0, place.origin.z).normalized()
			camera.size = scale * FRAME_METRES_PER_SCALE
			camera.look_at_from_position(place.origin + outward * scale * 10.0, place.origin)
			return rock
	push_error("no rock of the belt has the wanted custom data")
	quit(1)
	return null


## Pictures of the rock over GAME_SECONDS, each kept as a mask: 1 where the rock is, 0 where the
## black background is (the rock is lit from the camera).
func watch() -> Array[PackedByteArray]:
	await process_frame
	var frames_between := roundi(GAME_SECONDS / SPEED_UP * Engine.get_physics_ticks_per_second() / PICTURES)
	var masks: Array[PackedByteArray] = []
	for p in PICTURES:
		for f in frames_between:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture_size = picture.get_size()
		var colours := picture.get_data()
		var mask := PackedByteArray()
		mask.resize(colours.size() / 3)
		for i in mask.size():
			mask[i] = int(maxi(colours[3 * i], maxi(colours[3 * i + 1], colours[3 * i + 2])) > 8)
		masks.append(mask)
	return masks


## Pixels of the rock that touch the background, left, right, above or below.
func outline_length(mask: PackedByteArray) -> int:
	var width := picture_size.x
	var length := 0
	for i in range(width, mask.size() - width):
		if mask[i] == 1 and (mask[i - 1] == 0 or mask[i + 1] == 0 or mask[i - width] == 0 or mask[i + width] == 0):
			length += 1
	return length


## Average row of the rock's pixels, counted from the bottom of the picture.
func height_of_rock(mask: PackedByteArray) -> float:
	var rows := 0.0
	var count := 0
	for i in mask.size():
		if mask[i] == 1:
			rows += picture_size.y - i / picture_size.x
			count += 1
	return rows / maxi(count, 1)


func check(ok: bool, test: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", test, detail])
	if not ok:
		failed = true
