extends SceneTree
## Tests of the asteroid belt:
## godot --path . --resolution 64x64 -s tests/belt_test.gd
## It needs a window: without one (--headless) Godot keeps no rock positions in the MultiMeshes.
## Prints one line per test and quits with 1 if one fails.

const BELT := preload("res://assets/space/belt/asteroid_belt.tscn")
const RockRoom := preload("res://tests/rock_room.gd")
const LAPS_PER_HOUR := 2.2 # one lap in about 27 minutes
const GAME_SECONDS := 100.0
const SPEED_UP := 10.0

var failed := false


func _initialize() -> void:
	await test_every_rock_has_room_for_its_motion()
	var belt: Node3D = BELT.instantiate()
	root.add_child(belt)
	# Godot reads the time scale once per frame: change it, then wait for the next frame before counting.
	Engine.time_scale = SPEED_UP
	await process_frame
	await physics_frame
	var start := drawn_rocks(belt)
	var seconds := await run_game_seconds(GAME_SECONDS)
	var end := drawn_rocks(belt)

	test_belt_travels_one_lap_in_27_minutes(start, end, seconds)
	test_colliders_travel_with_their_rocks(belt, end)
	await test_a_rock_pushes_what_it_touches(belt)
	test_bobbing_rocks_are_not_culled_too_early(belt)
	quit(1 if failed else 0)


## Neighbouring rocks lean and bob in their own rhythms, so each one needs room for its whole motion
## where its neighbours are close: its room (the alpha of its colour) cuts its bob or lean down.
## Checked on a belt standing still, with tests/rock_room.gd. tools/fit_rock_rooms.gd sets the rooms.
func test_every_rock_has_room_for_its_motion() -> void:
	var still_belt: Node3D = BELT.instantiate()
	still_belt.set_script(null) # it stays where it is, and its colliders stay in the physics space
	root.add_child(still_belt)
	await physics_frame
	await physics_frame
	var room := RockRoom.new(still_belt)
	var clashes := room.clashes()
	var detail := "%d pairs of rocks can meet" % clashes.size()
	if not clashes.is_empty():
		detail += ", such as %s. After a change to bob_metres, lean_degrees or the rocks, run tools/fit_rock_rooms.gd" % ", ".join(clashes.slice(0, 3))
	check(clashes.is_empty(), "test_every_rock_has_room_for_its_motion", detail)
	test_most_rocks_keep_their_whole_motion(room)
	still_belt.free()


## Cutting every rock's room to 0 would also keep them apart: most rocks must keep all their motion.
func test_most_rocks_keep_their_whole_motion(room: RockRoom) -> void:
	var whole := 0
	var least := 1.0
	for rock in room.rocks:
		whole += int(rock.room >= 1.0)
		least = minf(least, rock.room)
	var detail := "%d of %d rocks keep all their motion; the most crowded keeps %d %%" % [whole, room.rocks.size(), roundi(100.0 * least)]
	if whole < 0.85 * room.rocks.size():
		detail += ". The belt is too crowded for this bob_metres or lean_degrees"
	check(whole >= 0.85 * room.rocks.size(), "test_most_rocks_keep_their_whole_motion", detail)


func test_belt_travels_one_lap_in_27_minutes(start: Array, end: Array, seconds: float) -> void:
	var angle := TAU * LAPS_PER_HOUR * seconds / 3600.0
	var allowed := 0.01
	var worst := 0.0
	for i in start.size():
		var expected: Vector3 = start[i].origin.rotated(Vector3.UP, angle)
		worst = maxf(worst, expected.distance_to(end[i].origin))
	check(worst <= allowed, "test_belt_travels_one_lap_in_27_minutes",
			"%d rocks, farthest from its place: %.3f m (allowed %.3f m, travel %.1f m)" % [start.size(), worst, allowed, angle * 350.0])


func test_colliders_travel_with_their_rocks(belt: Node3D, rocks: Array) -> void:
	var still: Array[Vector3] = []
	for rock in rocks:
		if rock.spin == 0.0:
			still.append(rock.origin)
	var worst := 0.0
	var colliders := belt.get_node("SolidRocks").get_children()
	for collider: CollisionShape3D in colliders:
		var nearest := INF
		for origin in still:
			nearest = minf(nearest, origin.distance_to(collider.global_position))
		worst = maxf(worst, nearest)
	check(colliders.size() > 100 and worst <= 0.01, "test_colliders_travel_with_their_rocks",
			"%d colliders, farthest from a drawn rock: %.3f m" % [colliders.size(), worst])


## A ship-sized ball floating in the flight plane, just in front of a front rock, is carried along
## by it, and never ends up inside a rock. It floats at 343 m from the centre: the rocks reach in
## to 340 m and the invisible wall starts at 346 m, so a ship can only touch them in between.
func test_a_rock_pushes_what_it_touches(belt: Node3D) -> void:
	var space := belt.get_world_3d().direct_space_state
	var face := Vector3.ZERO
	var ahead := Vector3.ZERO
	for collider: CollisionShape3D in belt.get_node("SolidRocks").get_children():
		var at := Vector3(collider.global_position.x, 0.0, collider.global_position.z).normalized() * 343.0
		ahead = Vector3(at.z, 0.0, -at.x).normalized() # the way the belt travels there
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + ahead * 12.0, at))
		if hit and hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape)) == collider:
			face = hit.position
			break
	var ball := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.5
	ball.add_child(shape)
	ball.gravity_scale = 0.0
	ball.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE # nothing slows a ship down in space
	ball.axis_lock_linear_y = true # like the ship, which stays in the flight plane
	belt.add_child(ball)
	ball.global_position = face + ahead * 0.6
	var from := ball.global_position
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = SphereShape3D.new()
	probe.shape.radius = 0.4 # a little smaller than the ball: touching is fine, being inside is not
	probe.exclude = [ball.get_rid()]
	var seconds := 0.0
	var times_inside := 0
	for step in 40:
		seconds += await run_game_seconds(0.5)
		probe.transform = Transform3D(Basis(), ball.global_position)
		times_inside += mini(space.intersect_shape(probe).size(), 1)
	var rock_travel := TAU * LAPS_PER_HOUR * seconds / 3600.0 * 343.0
	var ball_travel := from.distance_to(ball.global_position)
	check(face != Vector3.ZERO and ball_travel > rock_travel * 0.5 and times_inside == 0,
			"test_a_rock_pushes_what_it_touches",
			"rock face found at %s; the rock went %.1f m, the ball %.1f m; ball inside a rock %d times out of 40" % [face, rock_travel, ball_travel, times_inside])


## A bobbing rock leaves the culling box of its MultiMesh by up to bob_metres. The box must grow
## by that much, or a rock vanishes before it has left the screen.
func test_bobbing_rocks_are_not_culled_too_early(belt: Node3D) -> void:
	var too_small := 0
	var drawn := belt.get_node("Rocks").find_children("*", "MultiMeshInstance3D")
	var bob: Variant = drawn[0].material_override.get_shader_parameter("bob_metres")
	for rocks: MultiMeshInstance3D in drawn:
		if bob == null or rocks.extra_cull_margin < bob:
			too_small += 1
	check(bob != null and bob > 0.0 and too_small == 0, "test_bobbing_rocks_are_not_culled_too_early",
			"rocks bob %s m; %d of %d MultiMeshes keep a smaller margin" % [bob, too_small, drawn.size()])


## Where every drawn rock is in the world, and how fast it spins (0 = a front rock that does not spin).
func drawn_rocks(belt: Node3D) -> Array:
	var rocks := []
	for drawn: MultiMeshInstance3D in belt.get_node("Rocks").find_children("*", "MultiMeshInstance3D"):
		var mm := drawn.multimesh
		for i in mm.instance_count:
			rocks.append({
				"origin": (drawn.global_transform * mm.get_instance_transform(i)).origin,
				"spin": mm.get_instance_custom_data(i).a,
			})
	return rocks


## Lets the game play, sped up, for whole physics ticks. Returns the game seconds that went by.
## Call it right after a physics_frame signal; it returns at one too. That signal comes before the
## nodes' own _physics_process, so the belt has handled exactly the ticks counted here.
func run_game_seconds(seconds: float) -> float:
	var tick := SPEED_UP / Engine.physics_ticks_per_second
	var ticks := roundi(seconds / tick)
	var first := Engine.get_physics_frames()
	while Engine.get_physics_frames() - first < ticks:
		await physics_frame
	return ticks * tick


func check(ok: bool, name: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	failed = failed or not ok
