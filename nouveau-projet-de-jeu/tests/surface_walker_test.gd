extends SceneTree
## Tests of the preview walker in the surface scenes of Ève and Adam, headless:
## godot --headless --path . -s tests/surface_walker_test.gd [-- eve adam]
## Each test loads the planet's surface scene afresh, drives its Walker with the InputMap's move actions or moves it
## by hand, and lets physics run in real time. Quits with 1 if a test fails.

const PLANETS := ["eve", "adam"]
const SURFACE := "res://%s_surface.tscn"
const WALKER := "res://tools/surface_walker.tscn"
const SEA_LEVEL := 0.0 # Ève's, in the land's frame
const STILL := 0.2 # how far from where it was left the walker may stand
const WALKED := 10.0 # metres in 2 s at 5 m/s
const WALKED_SLACK := 1.5
const SWIM := 2.0 # metres per second
const SWIM_SLACK := 0.3
const FLOAT_EYE := 0.3 # a swimmer's eye above the surface
const FLOAT_SLACK := 0.1
const BACK_WITHIN := 1.0 # seconds to come back to Arrival once out of the play area
const DRIFT := 1.0 # metres per second the flicker test moves the walker at
# Ève's spots, (x, ground, z) or (x, z) in the land's frame. Found on the ground the land stands on
# (surfaces.layout.ground_height of surfaces.eve.LAYOUT, from blender/scripts' venv), with no prop within 3 m:
# - OCEAN: deep water in the play area; the ground stays at -12 for 4 m west.
# - SHALLOWS: the lagoon's edge off the south beach, 0.5 m deep: on a 0.1 m grid, the points of the beach under the
#   sea (0 to 3 m off the waterline) at 0.5 m, the one with the gentlest ground within 0.5 m.
# - BAND (Review Focus 3): found the same way at 0.9 m, off the west beach. Due west the sea deepens, 0.125 m a metre:
#   0.84 m deep at BAND_SHALLOW, 1.09 m at BAND_DEEP.
# - COAST (Review Focus 1): a straight line from deep water, in through the south-east pass, across the lagoon and up
#   the main island's beach, from a 1 m point within 8 m of the pass's mouth, deeper than 6.5 m, to the main island's
#   sand 1 to 4 m in from the waterline. On it and 0.35 m either side, wherever the ground is higher than -1.8 (a
#   swimmer's feet are at -1.4), it rises at most 0.64 m a metre (33 degrees, under the walker's 45), steepest where
#   it crosses the edge of the south-east port's ground. No solid prop is within 1.5 m of the 20 s walk (the reef's
#   corals stand by its outer wall), which ends on the terrace past the runway. From COAST_FROM the ground is at -12
#   for 6 m, -2.4 in the pass at 11 m, -1.4 at 17 m, 1.0 m deep at 19 m and dry at 21 m; COAST_TO is the sand at 0.9.
const OCEAN := Vector3(-20, -12, -50)
const SHALLOWS := Vector3(-18.8, -0.5, 35.2)
const BAND := Vector3(-53.2, -0.9, 15.4)
const BAND_SHALLOW := Vector3(-52.7, -0.84, 15.4)
const BAND_DEEP := Vector3(-54.7, -1.09, 15.4)
const COAST_FROM := Vector2(20, 41)
const COAST_TO := Vector2(5, 22)
const COAST_TIME := 20.0
# - ISLAND_SWIMS (Review Focus 1 on the small islands): [from, toward], each from water a swimmer swims in toward a
#   small island's middle: due west from (55, -43) and (55, 41), and from each island's side that faces the main
#   island. The mesh folds the islands' 2.5 m beach into one cell, so most of their shore is a wall from under the sea
#   up to 0.3 to 1.2 m above it; due west of graphite it reaches the 1.2 m terrace within 0.4 m.
const ISLAND_SWIMS := [[Vector2(55, -43), Vector2(39.5, -43)], [Vector2(55, 41), Vector2(39.5, 41)],
	[Vector2(25.2, -35.1), Vector2(39.5, -43.3)], [Vector2(30.3, 25.2), Vector2(39.5, 41.2)]]
const ISLAND_TIME := 10.0 # seconds each swim may take
const OUT_FOR := 0.5 # seconds it stays out of the sea, on the island's floor, once out
# Where each planet's walker is sent out of the play area: Ève's sea at x = 70, and Adam's east crevasse (its floor
# at -26.5); the north edge has no crevasse by the volcano.
const OUTSIDE := {"eve": Vector3(70, 0, 0), "adam": Vector3(64, 0, 0)}

var failures := 0


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for planet in only:
		expect("The arguments", planet in PLANETS, "%s is not one of %s" % [planet, PLANETS])
	for planet in PLANETS:
		if only.is_empty() or planet in only:
			await test_standing(planet)
			await test_walking(planet)
			if planet == "eve":
				await test_swimming()
				await test_wading()
				await test_climbing_out()
				await test_climbing_onto_the_small_islands()
				await test_no_flicker()
			await test_coming_back(planet)
	print("FAILED: %d problem(s)" % failures if failures else "PASSED")
	quit(1 if failures else 0)


func expect(label: String, condition: bool, problem: String) -> void:
	if not condition:
		failures += 1
		printerr("%s: %s" % [label, problem])


## The planet's surface scene, at the origin and in the tree; null, and a failure, if it has no walker.
func spawn(planet: String) -> Node3D:
	var scene: Node3D = load(SURFACE % planet).instantiate()
	root.add_child(scene)
	await physics_frame
	var walker := scene.get_node_or_null("Walker") as CharacterBody3D
	expect(planet.capitalize() + "Surface", walker != null and walker.scene_file_path == WALKER,
		"has no Walker instancing " + WALKER)
	if walker == null:
		scene.free()
		return null
	return scene


func despawn(scene: Node) -> void:
	for action in ["move_forward", "move_backward", "move_left", "move_right"]:
		Input.action_release(action)
	scene.free()
	await physics_frame


func seconds(time: float) -> void:
	for tick in roundi(time * Engine.physics_ticks_per_second):
		await physics_frame


func walker_of(scene: Node3D) -> CharacterBody3D:
	return scene.get_node("Walker")


func land_of(scene: Node3D) -> Node3D:
	return scene.get_node("Land")


func arrival_of(scene: Node3D) -> Node3D:
	return land_of(scene).get_node("Runway").find_child("Arrival", true, false)


func eye_of(walker: CharacterBody3D) -> Camera3D:
	return walker.get_node("Camera3D")


## Puts the walker's feet at `at`, in the land's frame, facing `toward`, standing still.
func place(scene: Node3D, at: Vector3, toward: Vector3) -> void:
	var land := land_of(scene)
	var walker := walker_of(scene)
	walker.global_transform = Transform3D(Basis.looking_at(land.global_basis * toward), land.global_transform * at)
	walker.velocity = Vector3.ZERO


func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Dropped at Arrival and left alone, it stays on the floor where it was.
func test_standing(planet: String) -> void:
	var scene := await spawn(planet)
	if scene == null:
		return
	var walker := walker_of(scene)
	var arrival := arrival_of(scene)
	await seconds(2.0)
	var label := "%s's walker left at Arrival" % planet.capitalize()
	expect(label, walker.is_on_floor(), "is not on the floor")
	expect(label, walker.global_position.distance_to(arrival.global_position) <= STILL,
		"stands at %s, not at Arrival's %s" % [walker.global_position, arrival.global_position])
	await despawn(scene)


## move_forward held 2 s walks it about 10 m ahead, the way Arrival faces.
func test_walking(planet: String) -> void:
	var scene := await spawn(planet)
	if scene == null:
		return
	var walker := walker_of(scene)
	var start := walker.global_position
	Input.action_press("move_forward")
	await seconds(2.0)
	Input.action_release("move_forward")
	var moved := flat(walker.global_position - start)
	var ahead := flat(-arrival_of(scene).global_basis.z).normalized()
	var label := "%s's walker" % planet.capitalize()
	expect(label, absf(moved.length() - WALKED) <= WALKED_SLACK,
		"walked %.2f m in 2 s, not %.0f" % [moved.length(), WALKED])
	expect(label, moved.dot(ahead) >= 0.95 * moved.length(), "walked %s, not ahead along %s" % [moved, ahead])
	await despawn(scene)


## In Ève's deep water it swims at 2 m/s, its eye 0.3 m above the surface.
func test_swimming() -> void:
	var scene := await spawn("eve")
	if scene == null:
		return
	var walker := walker_of(scene)
	var sea := land_of(scene).global_position.y + SEA_LEVEL
	place(scene, Vector3(OCEAN.x, SEA_LEVEL - 1.0, OCEAN.z), Vector3.LEFT)
	await seconds(0.5)
	var label := "Eve's walker in the ocean"
	expect(label, walker.is_swimming(), "does not swim in %.0f m of water" % -OCEAN.y)
	Input.action_press("move_forward")
	await seconds(0.5)
	var start := walker.global_position
	var eyes := []
	for tick in Engine.physics_ticks_per_second:
		await physics_frame
		eyes.append(eye_of(walker).global_position.y - sea)
	Input.action_release("move_forward")
	var speed := flat(walker.global_position - start).length()
	expect(label, absf(speed - SWIM) <= SWIM_SLACK, "swims at %.2f m/s, not %.0f" % [speed, SWIM])
	expect(label, eyes.min() >= FLOAT_EYE - FLOAT_SLACK and eyes.max() <= FLOAT_EYE + FLOAT_SLACK,
		"holds its eye from %.2f to %.2f m above the surface, not %.1f" % [eyes.min(), eyes.max(), FLOAT_EYE])
	await despawn(scene)


## In 0.5 m of water it wades: it walks on the bottom.
func test_wading() -> void:
	var scene := await spawn("eve")
	if scene == null:
		return
	var walker := walker_of(scene)
	place(scene, SHALLOWS + Vector3.UP * 0.05, Vector3.FORWARD)
	await seconds(1.0)
	var label := "Eve's walker in the lagoon's shallows"
	var feet := walker.global_position.y - land_of(scene).global_position.y
	expect(label, not walker.is_swimming(), "swims in %.1f m of water" % -SHALLOWS.y)
	expect(label, walker.is_on_floor() and absf(feet - SHALLOWS.y) <= STILL,
		"stands at %.2f, not on the bottom at %.2f" % [feet, SHALLOWS.y])
	await despawn(scene)


## Review Focus 1: a swimmer heading for a beach climbs out onto it and walks on, out of the sea.
func test_climbing_out() -> void:
	var scene := await spawn("eve")
	if scene == null:
		return
	var walker := walker_of(scene)
	place(scene, Vector3(COAST_FROM.x, SEA_LEVEL - 1.0, COAST_FROM.y),
		Vector3(COAST_TO.x - COAST_FROM.x, 0, COAST_TO.y - COAST_FROM.y))
	Input.action_press("move_forward")
	await seconds(COAST_TIME)
	Input.action_release("move_forward")
	var feet := walker.global_position.y - land_of(scene).global_position.y
	expect("Eve's walker swimming for the beach", walker.is_on_floor() and not walker.is_swimming()
		and feet > SEA_LEVEL, "after %.0f s it is at %s: on the floor %s, swimming %s" % [COAST_TIME,
		walker.global_position, walker.is_on_floor(), walker.is_swimming()])
	await despawn(scene)


## Review Focus 1 on the small islands: a swimmer heading for one climbs its shore's wall out of the sea and stands
## on the island, out of the water, for OUT_FOR.
func test_climbing_onto_the_small_islands() -> void:
	for swim: Array in ISLAND_SWIMS:
		var scene := await spawn("eve")
		if scene == null:
			return
		var walker := walker_of(scene)
		var from: Vector2 = swim[0]
		var toward: Vector2 = swim[1]
		place(scene, Vector3(from.x, SEA_LEVEL - 1.0, from.y), Vector3(toward.x - from.x, 0, toward.y - from.y))
		Input.action_press("move_forward")
		var out := 0
		for tick in roundi(ISLAND_TIME * Engine.physics_ticks_per_second):
			await physics_frame
			var feet := walker.global_position.y - land_of(scene).global_position.y
			out = out + 1 if walker.is_on_floor() and not walker.is_swimming() and feet > SEA_LEVEL else 0
			if out >= roundi(OUT_FOR * Engine.physics_ticks_per_second):
				break
		Input.action_release("move_forward")
		expect("Eve's walker swimming from %s for %s" % [from, toward],
			out >= roundi(OUT_FOR * Engine.physics_ticks_per_second),
			"after %.0f s it is at %s: on the floor %s, swimming %s" % [ISLAND_TIME, walker.global_position,
			walker.is_on_floor(), walker.is_swimming()])
		await despawn(scene)


## Review Focus 3: left standing in 0.9 m of water it wades. Moved slowly to and fro across 1 m of water, never
## shallower than 0.8 m, it starts to swim once and does not stop.
func test_no_flicker() -> void:
	var scene := await spawn("eve")
	if scene == null:
		return
	var walker := walker_of(scene)
	var land := land_of(scene)
	place(scene, BAND + Vector3.UP * 0.05, Vector3.FORWARD)
	await seconds(0.5)
	var label := "Eve's walker in 0.9 m of water"
	expect(label, not walker.is_swimming(), "swims in %.1f m of water, standing" % -BAND.y)
	var was: bool = walker.is_swimming()
	var changes := 0
	var swam := was
	for end: Vector3 in [BAND_DEEP, BAND_SHALLOW, BAND_DEEP, BAND_SHALLOW]:
		var to := flat(land.global_transform * end)
		# The way at DRIFT, and a second more: physics may push it aside, and the loop must end.
		var ticks := ceili((flat(walker.global_position).distance_to(to) / DRIFT + 1.0)
			* Engine.physics_ticks_per_second)
		for tick in ticks:
			if flat(walker.global_position).is_equal_approx(to):
				break
			var at := walker.global_position
			var step := flat(at).move_toward(to, DRIFT / Engine.physics_ticks_per_second)
			walker.global_position = Vector3(step.x, at.y, step.y)
			await physics_frame
			changes += int(walker.is_swimming() != was)
			was = walker.is_swimming()
			swam = swam or was
		if not flat(walker.global_position).is_equal_approx(to):
			expect(label, false, "is at %s after %d frames, not at %s" % [walker.global_position, ticks, to])
			break
	expect(label, swam, "never swims, moved out to %.2f m of water" % -BAND_DEEP.y)
	expect(label, changes <= 1, "changes between swimming and wading %d times" % changes)
	await despawn(scene)


## Out of the play area, it is back at Arrival within 1 s, facing the way Arrival does.
func test_coming_back(planet: String) -> void:
	var scene := await spawn(planet)
	if scene == null:
		return
	var walker := walker_of(scene)
	var arrival := arrival_of(scene)
	place(scene, OUTSIDE[planet], Vector3.RIGHT)
	var back := false
	for tick in roundi(BACK_WITHIN * Engine.physics_ticks_per_second):
		await physics_frame
		if walker.global_position.distance_to(arrival.global_position) <= STILL:
			back = true
			break
	var label := "%s's walker sent to %s" % [planet.capitalize(), OUTSIDE[planet]]
	expect(label, back, "is at %s after %.0f s, not at Arrival" % [walker.global_position, BACK_WITHIN])
	expect(label, (-walker.global_basis.z).dot(-arrival.global_basis.z) >= 0.99, "does not face Arrival's -Z")
	await despawn(scene)
