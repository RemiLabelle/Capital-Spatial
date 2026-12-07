extends SceneTree
## Tests of the surface scenes of Ève and Adam, and of their entry from space, headless:
## godot --headless --path . -s tests/surface_scenes_test.gd [-- eve adam]
## Each surface scene is loaded alone, at the world's origin, then again elsewhere: the three zones of the GDD are
## loaded together, so nothing in a scene may depend on where it stands. Quits with 1 if a test fails.

const PLANETS := ["eve", "adam"]
const SURFACE := "res://%s_surface.tscn"
const LAND := "res://assets/surface/%s_land.tscn"
const SKY := "res://assets/surface/%s_sky.tres"
const SPACE := "res://assets/space/%s/%s.tscn"
# GDD table 8, in order.
const RESOURCES := {"eve": ["cobalt", "graphite", "iron", "oil"], "adam": ["iron", "lithium", "oil", "phosphate"]}
const ELSEWHERE := Vector3(1000, 0, -500)
const DEPOSIT_LOT := Vector2(4, 4)
const RUNWAY_LOT := Vector2(14, 8) # along the runway's X
const HOUSE_LOT := Vector2(5, 5)
const LOT_REACH := 1.0 # the ground is level this far past a pad's lot
const FLAT := 0.1
const PLAYER_RADIUS := 0.3
const PLAYER_HEIGHT := 1.8
const STANDING := 0.15 # how far from a prop's origin the ground under it may be
const PLAY_AREA := Vector2(120, 120)
const SEA_LEVEL := {"eve": 0.0} # in the land's frame; Adam has no sea
const ENTRY_RADIUS := 50.0
# The open level ground, from the planets' layouts: every point of a 6 m grid over the play area where the layout
# says the ground is open and level (layout.open_ground) and its ground mesh (layout.ground_height) is at the
# layout's height to 1 mm, grouped by that height: [level, points (x, z)]. The open-ground points left out are those
# within a cell of its edge, where the mesh's triangles lean down to the beach, the dunes or a ramp. Computed with
# blender/scripts/surfaces (eve.LAYOUT, adam.LAYOUT) from that folder's venv.
const OPEN_GROUND := {
	"eve": [
		[1.5, [ # the main island's terrace
			Vector2(-42, 0), Vector2(-42, 6), Vector2(-42, 12), Vector2(-42, 18), Vector2(-36, 0), Vector2(-36, 6),
			Vector2(-36, 12), Vector2(-36, 18), Vector2(-36, 24), Vector2(-30, -6), Vector2(-30, 0), Vector2(-30, 6),
			Vector2(-30, 12), Vector2(-30, 18), Vector2(-30, 24), Vector2(-24, -12), Vector2(-24, -6),
			Vector2(-24, 6), Vector2(-24, 12), Vector2(-24, 18), Vector2(-24, 24), Vector2(-18, -12),
			Vector2(-18, -6), Vector2(-18, 6), Vector2(-18, 12), Vector2(-18, 18), Vector2(-18, 24),
			Vector2(-12, -12), Vector2(-12, -6), Vector2(-12, 0), Vector2(-12, 6), Vector2(-12, 12),
			Vector2(-12, 18), Vector2(-12, 24), Vector2(-6, -12), Vector2(-6, -6), Vector2(-6, 0), Vector2(-6, 6),
			Vector2(-6, 12), Vector2(-6, 18), Vector2(0, -6), Vector2(0, 0), Vector2(0, 6), Vector2(0, 18),
			Vector2(6, -12), Vector2(6, 0), Vector2(6, 6), Vector2(6, 12), Vector2(12, -12), Vector2(12, -6),
			Vector2(12, 0),
		]],
		[1.2, [ # the small islands' tops
			Vector2(30, -48), Vector2(30, -42), Vector2(30, 36), Vector2(30, 42), Vector2(36, -54), Vector2(36, -42),
			Vector2(36, -36), Vector2(36, 30), Vector2(36, 36), Vector2(36, 42), Vector2(36, 48), Vector2(42, -48),
			Vector2(42, -42), Vector2(42, -36), Vector2(42, -30), Vector2(42, 36), Vector2(42, 42), Vector2(42, 48),
			Vector2(48, -42), Vector2(48, -36), Vector2(48, 42),
		]],
	],
	"adam": [
		[0.0, [ # the plateau's top
			Vector2(-12, 6), Vector2(-12, 12), Vector2(-12, 18), Vector2(-6, 6), Vector2(-6, 18), Vector2(0, 6),
			Vector2(0, 18), Vector2(6, 6), Vector2(6, 12), Vector2(6, 18), Vector2(12, 6), Vector2(12, 12),
			Vector2(12, 18),
		]],
		[-1.5, [ # the reg
			Vector2(-30, 12), Vector2(-30, 18), Vector2(-30, 24), Vector2(-30, 30), Vector2(-24, 6),
			Vector2(-24, 24), Vector2(-24, 30), Vector2(-24, 36), Vector2(-18, 0), Vector2(-18, 6), Vector2(-18, 24),
			Vector2(-18, 30), Vector2(-18, 36), Vector2(-18, 42), Vector2(-12, 0), Vector2(-12, 30),
			Vector2(-12, 36), Vector2(-12, 42), Vector2(-6, 0), Vector2(-6, 30), Vector2(-6, 36), Vector2(-6, 42),
			Vector2(0, 0), Vector2(0, 30), Vector2(0, 36), Vector2(0, 42), Vector2(6, 0), Vector2(6, 30),
			Vector2(6, 36), Vector2(6, 42), Vector2(12, 0), Vector2(12, 30), Vector2(12, 36), Vector2(12, 42),
			Vector2(18, 0), Vector2(18, 6), Vector2(18, 12), Vector2(18, 18), Vector2(18, 24), Vector2(18, 30),
			Vector2(18, 42), Vector2(24, 6), Vector2(24, 12), Vector2(24, 18), Vector2(24, 24), Vector2(24, 30),
			Vector2(24, 36), Vector2(24, 42), Vector2(30, 6), Vector2(30, 12), Vector2(30, 18), Vector2(30, 24),
			Vector2(30, 36),
		]],
		[-2.5, [ # the salar
			Vector2(30, -12), Vector2(30, -6), Vector2(36, -18), Vector2(36, -12), Vector2(36, -6), Vector2(42, -18),
			Vector2(42, -12), Vector2(42, -6), Vector2(42, 0), Vector2(48, -12), Vector2(48, 0), Vector2(54, -12),
			Vector2(54, -6),
		]],
	],
}

var failures := 0
var only: PackedStringArray


func _initialize() -> void:
	only = OS.get_cmdline_user_args()
	for planet in only:
		expect("The arguments", planet in PLANETS, "%s is not one of %s" % [planet, PLANETS])
	for planet in PLANETS:
		if only.is_empty() or planet in only:
			await test_surface(planet)
			await test_placed_elsewhere(planet)
			test_entry(planet)
	print("FAILED: %d problem(s)" % failures if failures else "PASSED")
	quit(1 if failures else 0)


func expect(label: String, condition: bool, problem: String) -> void:
	if not condition:
		failures += 1
		printerr("%s: %s" % [label, problem])


func root_name(planet: String) -> String:
	return planet.capitalize() + "Surface"


## The planet's surface scene, its root at `at`, in the tree; null if it has none.
func spawn(planet: String, at: Vector3) -> Node3D:
	var path := SURFACE % planet
	if not ResourceLoader.exists(path):
		expect(root_name(planet), false, "has no scene at " + path)
		return null
	var scene: Node3D = load(path).instantiate()
	scene.position = at
	root.add_child(scene)
	await physics_frame
	return scene


func despawn(scene: Node) -> void:
	scene.free()
	await physics_frame


func space() -> PhysicsDirectSpaceState3D:
	return root.get_world_3d().direct_space_state


func ray_hit(from: Vector3, to: Vector3) -> Dictionary:
	return space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


## The ray's first hit on the ground, through any prop in the way, as a build ray tells the terrain from a prop.
func ground_hit(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var props: Array[RID] = []
	for tries in 16:
		var hit := space().intersect_ray(query)
		if hit.is_empty() or (hit.collider as Node).is_in_group("ground"):
			return hit
		props.append(hit.rid)
		query.exclude = props
	return {}


func test_surface(planet: String) -> void:
	var scene := await spawn(planet, Vector3.ZERO)
	if scene == null:
		return
	var label := root_name(planet)
	expect(label, scene.name == label, "the root is named %s" % scene.name)
	test_environment(label, planet, scene)
	test_sun(label, scene)
	var land := scene.get_node_or_null("Land") as Node3D
	expect(label, land != null and land.scene_file_path == LAND % planet, "has no Land instancing " + LAND % planet)
	if land:
		test_deposits(label, planet, land)
		test_runway(label, land)
		test_start_house(label, planet, land)
		test_scenery(label, land)
		test_areas(label, planet, land)
		test_open_ground(label, planet, land)
		if planet == "eve":
			test_eve_has_its_sea(label, land)
		if planet == "adam":
			test_adam_has_its_volcano(label, land)
	await despawn(scene)


## Review Focus 5: the GDD loads the three zones together, so the scene stands anywhere.
func test_placed_elsewhere(planet: String) -> void:
	var scene := await spawn(planet, ELSEWHERE)
	if scene == null:
		return
	var land := scene.get_node_or_null("Land") as Node3D
	if land:
		var label := "%s at %s" % [root_name(planet), ELSEWHERE]
		test_deposits(label, planet, land)
		var runway := land.get_node_or_null("Runway") as Node3D
		if runway:
			test_arrival(label, runway)
	await despawn(scene)


func test_environment(label: String, planet: String, scene: Node3D) -> void:
	var world := scene.get_node_or_null("Environment") as WorldEnvironment
	expect(label, world != null, "has no WorldEnvironment named Environment")
	if world == null:
		return
	var environment := world.environment
	expect(label, environment != null and environment.resource_path == SKY % planet, "does not use " + SKY % planet)
	if environment == null:
		return
	expect(label, environment.background_mode == Environment.BG_SKY and environment.sky != null
		and environment.sky.sky_material is ProceduralSkyMaterial, "has no procedural sky")
	# The haze is one colour, written three times in the .tres, which cannot share a value: the sky's horizon, the
	# ground's horizon under it and the fog. Then the far land fades into the sky with no seam.
	var sky := environment.sky.sky_material as ProceduralSkyMaterial if environment.sky else null
	if sky:
		var haze := environment.fog_light_color
		expect(label, sky.sky_horizon_color.is_equal_approx(haze) and sky.ground_horizon_color.is_equal_approx(haze),
			"its haze is not one colour: sky horizon %s, ground horizon %s, fog %s"
			% [sky.sky_horizon_color, sky.ground_horizon_color, haze])
	# By distance only: a fog by height would depend on where the scene stands.
	expect(label, environment.fog_enabled, "has no fog")
	expect(label, is_zero_approx(environment.fog_height_density), "has fog by height")
	expect(label, not environment.volumetric_fog_enabled, "has volumetric fog")


func test_sun(label: String, scene: Node3D) -> void:
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	expect(label, sun != null, "has no DirectionalLight3D named Sun")
	if sun:
		expect(label, sun.shadow_enabled, "its sun casts no shadows")
		expect(label, sun.global_basis.z.y > 0.0, "its sun does not shine down")


## Each deposit carries its resource, and the planet has exactly those of GDD table 8. Each is a pad.
func test_deposits(label: String, planet: String, land: Node3D) -> void:
	var deposits := land.get_node_or_null("Deposits")
	expect(label, deposits != null, "has no Deposits")
	if deposits == null:
		return
	var found := []
	for deposit: Node3D in deposits.get_children():
		var resource: String = deposit.get_meta("resource", "")
		expect(label, deposit.scene_file_path.get_file() == "%s_deposit.tscn" % resource,
			"%s says it is %s, and is %s" % [deposit.name, resource, deposit.scene_file_path])
		if not resource in found:
			found.append(resource)
		test_pad("%s's %s" % [label, deposit.name], deposit, DEPOSIT_LOT, deposit.find_child("Solid", true, false))
	found.sort()
	expect(label, found == RESOURCES[planet], "has deposits of %s, not %s" % [found, RESOURCES[planet]])


func test_runway(label: String, land: Node3D) -> void:
	var runway := land.get_node_or_null("Runway") as Node3D
	expect(label, runway != null, "has no Runway")
	if runway:
		test_pad(label + "'s runway", runway, RUNWAY_LOT, runway.find_child("Solid", true, false))
		test_arrival(label, runway)


func test_start_house(label: String, planet: String, land: Node3D) -> void:
	var spot := land.get_node_or_null("StartHouse") as Node3D
	expect(label, (spot != null) == (planet == "eve"), "has a StartHouse spot: %s, on %s" % [spot != null, planet])
	if spot:
		test_pad(label + "'s StartHouse", spot, HOUSE_LOT, null)


## A flat place to build on: a ray down onto its middle hits its `solid` (or the ground, for a spot), and the ground
## at its lot's corners plus LOT_REACH is level with its origin, within FLAT.
func test_pad(label: String, pad: Node3D, lot: Vector2, solid: Node) -> void:
	var at := pad.global_position
	var down := ray_hit(at + Vector3.UP * 3.0, at + Vector3.DOWN * 1.0)
	if solid:
		expect(label, down.get("collider") == solid, "a ray down onto it does not hit its Solid")
	else:
		expect(label, not down.is_empty() and (down.collider as Node).is_in_group("ground"),
			"a ray down onto it does not hit the ground")
	var heights := [at.y]
	for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var reach: Vector2 = corner * (lot / 2 + Vector2.ONE * LOT_REACH)
		var point := pad.global_transform * Vector3(reach.x, 0.0, reach.y)
		var hit := ground_hit(point + Vector3.UP * 3.0, point + Vector3.DOWN * 3.0)
		expect(label, not hit.is_empty(), "has no ground at its corner %s" % point)
		if hit:
			heights.append(hit.position.y)
	expect(label, heights.max() - heights.min() <= FLAT, "is not level: its origin and corners stand at %s" % [heights])


## A player capsule fits at Arrival, with ground under it. Only the land may block it: the walker stands there.
func test_arrival(label: String, runway: Node3D) -> void:
	var arrival := runway.find_child("Arrival", true, false) as Node3D
	expect(label, arrival != null, "has no Arrival")
	if arrival == null:
		return
	var feet := arrival.global_position
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = PLAYER_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (PLAYER_HEIGHT / 2 + 0.05))
	var land := runway.get_parent()
	var blocking := space().intersect_shape(query).filter(func(hit: Dictionary) -> bool:
		return land.is_ancestor_of(hit.collider))
	expect(label, blocking.is_empty(), "a player at Arrival is blocked")
	expect(label, not ray_hit(feet + Vector3.UP * 0.3, feet + Vector3.DOWN * 0.1).is_empty(),
		"Arrival stands on nothing")


func test_scenery(label: String, land: Node3D) -> void:
	var scenery := land.get_node_or_null("Scenery")
	expect(label, scenery != null and scenery.get_child_count() > 0, "has no Scenery")
	if scenery == null:
		return
	for prop: Node3D in scenery.get_children():
		var at := prop.global_position
		expect(label, not ground_hit(at + Vector3.UP * STANDING, at + Vector3.DOWN * STANDING).is_empty(),
			"%s has no ground within %.2f m of its foot at %s" % [prop.name, STANDING, at])


## The box of an Area3D's one CollisionShape3D, in the world's axes.
func box_of(area: Area3D) -> AABB:
	var shape := area.get_node_or_null("Shape") as CollisionShape3D
	if shape == null or not shape.shape is BoxShape3D:
		return AABB()
	var size: Vector3 = (shape.shape as BoxShape3D).size * shape.global_basis.get_scale()
	return AABB(shape.global_position - size / 2, size)


func test_areas(label: String, planet: String, land: Node3D) -> void:
	var play := land.get_node_or_null("PlayArea") as Area3D
	expect(label, play != null, "has no PlayArea")
	if play:
		var box := box_of(play)
		expect(label, Vector2(box.size.x, box.size.z).is_equal_approx(PLAY_AREA), "its PlayArea is %s" % box.size)
		var middle := box.get_center() - land.global_position
		expect(label, Vector2(middle.x, middle.z).is_zero_approx(), "its PlayArea is not centred: %s" % middle)
	var water := land.get_node_or_null("Water") as Area3D
	expect(label, (water != null) == SEA_LEVEL.has(planet), "has a Water area: %s, on %s" % [water != null, planet])
	if water:
		var top := box_of(water).end.y - land.global_position.y
		expect(label, is_equal_approx(top, SEA_LEVEL[planet]), "its Water's top is at %.2f, not the sea's" % top)


## The ground's Solid is in the group "ground", and rays down on the open level ground meet it level.
func test_open_ground(label: String, planet: String, land: Node3D) -> void:
	var ground := land.get_node_or_null("Ground")
	var solid := ground.find_child("Solid", true, false) if ground else null
	expect(label, solid != null and solid.is_in_group("ground"), "its ground's Solid is not in the group ground")
	for group in OPEN_GROUND[planet]:
		var level: float = group[0]
		var heights := []
		for p: Vector2 in group[1]:
			var point := land.global_transform * Vector3(p.x, level, p.y)
			var hit := ground_hit(point + Vector3.UP * 5.0, point + Vector3.DOWN * 5.0)
			expect(label, hit.get("collider") == solid, "no ground under the open ground at %s" % p)
			if hit:
				heights.append(hit.position.y - land.global_position.y)
		if heights:
			expect(label, heights.max() - heights.min() <= FLAT and absf(heights.max() - level) <= FLAT,
				"the open ground at %.1f stands from %.3f to %.3f" % [level, heights.min(), heights.max()])


## The climate effects find Ève's sea by this name, and cut a hole in it through its instance uniforms.
func test_eve_has_its_sea(label: String, land: Node3D) -> void:
	expect(label, land.get_node_or_null("Sea") is MeshInstance3D, "has no MeshInstance3D at Land/Sea")


## The eruption finds Adam's volcano by this name, for the faces its lava runs down.
func test_adam_has_its_volcano(label: String, land: Node3D) -> void:
	expect(label, land.get_node_or_null("Volcano") is Node3D, "has no Node3D at Land/Volcano")


## The planet in space leads to its surface: a 50 m sphere whose metadata names its surface scene, which loads.
func test_entry(planet: String) -> void:
	var label := "%s's AtmosphereEntry" % planet.capitalize()
	var planet_scene: Node3D = load(SPACE % [planet, planet]).instantiate()
	root.add_child(planet_scene)
	var entry := planet_scene.get_node_or_null("AtmosphereEntry") as Area3D
	expect(label, entry != null, "is not an Area3D in " + SPACE % [planet, planet])
	if entry:
		var shapes := entry.find_children("*", "CollisionShape3D", true, false)
		var sphere: SphereShape3D = shapes[0].shape as SphereShape3D if shapes.size() == 1 else null
		expect(label, sphere != null, "has no one sphere")
		if sphere:
			var placed: Transform3D = (shapes[0] as Node3D).global_transform
			expect(label, is_equal_approx(sphere.radius * placed.basis.get_scale().x, ENTRY_RADIUS),
				"is %.1f m, not %.0f" % [sphere.radius * placed.basis.get_scale().x, ENTRY_RADIUS])
			expect(label, placed.origin.is_zero_approx(), "is not round the planet: %s" % placed.origin)
		var surface: String = entry.get_meta("surface", "")
		expect(label, surface == SURFACE % planet, "leads to %s, not %s" % [surface, SURFACE % planet])
		var scene := load(surface) as PackedScene if ResourceLoader.exists(surface) else null
		expect(label, scene != null and scene.can_instantiate(), "its surface scene %s does not load" % surface)
	planet_scene.free()
