extends SceneTree
## Tests of the settlement buildings and their vehicles, headless:
## godot --headless --path . -s tests/building_models_test.gd [-- house extractor ...]
## Each scene is instanced the way BuildingFactory will. A colonist is a capsule 0.3 m in radius and 1.8 m tall,
## and the point of its drill is 0.45 m ahead of it. Quits with 1 if a test fails.

const COLONIST_RADIUS := 0.3
const COLONIST_HEIGHT := 1.8
const DRILL_REACH := 0.45
const VEIN_RADIUS := 1.9 # the deposit is 4 m wide
const LOT_MARGIN := 0.05
const LOT_FILL := 0.7
const METAL_CAP := 0.35
const DOWN_MARKERS := ["CapsuleSocket", "LandingSpot", "Exhaust"]
const COLONIST_MARKERS := ["Door", "WorkSpot", "WorkSpot1", "WorkSpot2", "Boarding"]
const SEATS := ["Seat1", "Seat2", "Seat3", "Seat4"]
const ASSETS := [
	{"name": "house", "lot": Vector2(5, 5), "height": 7.5, "lowest": 0.0, "triangles": 3000, "markers": ["Door"], "planets": ["eve", "adam"]},
	{"name": "storage", "lot": Vector2(6, 6), "height": 8.0, "lowest": 0.0, "triangles": 3000, "markers": [], "planets": ["eve", "adam"]},
	{"name": "extractor", "lot": Vector2(4, 4), "height": 6.0, "lowest": 0.0, "triangles": 3000, "markers": ["WorkSpot1", "WorkSpot2"], "planets": ["eve", "adam"]},
	{"name": "refinery", "lot": Vector2(6, 6), "height": 9.0, "lowest": 0.0, "triangles": 3000, "markers": ["WorkSpot"], "planets": ["eve", "adam"]},
	{"name": "delivery_dock", "lot": Vector2(8, 8), "height": 11.0, "lowest": 0.0, "triangles": 3000, "markers": ["CapsuleSocket"], "planets": ["eve", "adam"]},
	{"name": "receiving_dock", "lot": Vector2(8, 8), "height": 8.0, "lowest": 0.0, "triangles": 3000, "markers": ["LandingSpot"], "planets": ["eve", "adam"]},
	{"name": "port", "lot": Vector2(6, 10), "height": 6.0, "lowest": -2.5, "triangles": 3000, "markers": ["Berth", "Boarding"], "planets": ["eve"]},
	{"name": "hangar", "lot": Vector2(8, 8), "height": 5.0, "lowest": 0.0, "triangles": 3000, "markers": ["ShuttleBay", "Boarding"], "planets": ["adam"]},
	{"name": "research_center", "lot": Vector2(8, 8), "height": 8.0, "lowest": 0.0, "triangles": 3000, "markers": [], "planets": ["eve", "adam"]},
	{"name": "port_boat", "lot": Vector2(2.2, 5.2), "height": 2.5, "lowest": -0.6, "triangles": 1500, "markers": SEATS, "planets": [""]},
	{"name": "hangar_shuttle", "lot": Vector2(2.4, 4.6), "height": 2.6, "lowest": 0.0, "triangles": 1500, "markers": SEATS, "planets": [""]},
	{"name": "cargo_capsule", "lot": Vector2(2.6, 2.6), "height": 6.0, "lowest": 0.0, "triangles": 1500, "markers": ["Exhaust"], "planets": [""]},
	{"name": "ground", "folder": "surface", "lot": Vector2(220, 220), "height": 4.34, "lowest": -40.0, "triangles": 20000, "markers": [], "planets": ["eve", "adam"], "collision": "mesh"},
	{"name": "runway", "folder": "surface", "lot": Vector2(14, 8), "height": 1.0, "lowest": 0.0, "triangles": 1500, "markers": ["ShipPad", "Arrival"], "planets": ["eve", "adam"], "collision": "boxes", "walked_on": true},
	{"name": "iron_deposit", "folder": "surface", "lot": Vector2(4, 4), "height": 0.5, "lowest": 0.0, "triangles": 1500, "markers": [], "planets": [""], "collision": "boxes", "walked_on": true},
	{"name": "oil_deposit", "folder": "surface", "lot": Vector2(4, 4), "height": 0.5, "lowest": 0.0, "triangles": 1500, "markers": [], "planets": [""], "collision": "boxes", "walked_on": true},
	{"name": "graphite_deposit", "folder": "surface", "lot": Vector2(4, 4), "height": 0.5, "lowest": 0.0, "triangles": 1500, "markers": [], "planets": [""], "collision": "boxes", "walked_on": true},
	{"name": "cobalt_deposit", "folder": "surface", "lot": Vector2(4, 4), "height": 0.5, "lowest": 0.0, "triangles": 1500, "markers": [], "planets": [""], "collision": "boxes", "walked_on": true},
	{"name": "phosphate_deposit", "folder": "surface", "lot": Vector2(4, 4), "height": 0.5, "lowest": 0.0, "triangles": 1500, "markers": [], "planets": [""], "collision": "boxes", "walked_on": true},
	{"name": "lithium_deposit", "folder": "surface", "lot": Vector2(4, 4), "height": 0.5, "lowest": 0.0, "triangles": 1500, "markers": [], "planets": [""], "collision": "boxes", "walked_on": true},
	{"name": "palm", "folder": "surface", "lot": Vector2(5, 5), "height": 8.0, "lowest": -0.3, "triangles": 1000, "markers": [], "planets": ["eve"], "collision": "boxes"},
	{"name": "bush", "folder": "surface", "lot": Vector2(2, 2), "height": 1.4, "lowest": -0.2, "triangles": 600, "markers": [], "planets": ["eve"], "collision": "none"},
	{"name": "coral", "folder": "surface", "lot": Vector2(2, 2), "height": 1.0, "lowest": -0.3, "triangles": 800, "markers": [], "planets": ["eve"], "collision": "boxes"},
	{"name": "rock", "folder": "surface", "lot": Vector2(3, 3), "height": 2.0, "lowest": -0.5, "triangles": 400, "markers": [], "planets": ["eve", "adam"], "collision": "boxes"},
	{"name": "neon_sign", "folder": "surface", "lot": Vector2(4, 1.2), "height": 4.5, "lowest": 0.0, "triangles": 300, "markers": [], "planets": [""], "collision": "boxes"},
	{"name": "spire", "folder": "surface", "lot": Vector2(4, 4), "height": 6.0, "lowest": -1.0, "triangles": 600, "markers": [], "planets": ["adam"], "collision": "boxes"},
	{"name": "dry_shrub", "folder": "surface", "lot": Vector2(1.5, 1.5), "height": 1.0, "lowest": -0.15, "triangles": 500, "markers": [], "planets": ["adam"], "collision": "none"},
	{"name": "salt_flat", "folder": "surface", "lot": Vector2(32, 20), "height": 0.03, "lowest": 0.0, "triangles": 3000, "markers": [], "planets": ["adam"], "collision": "none"},
	{"name": "supply_drop", "folder": "surface", "lot": Vector2(3, 3), "height": 2.5, "lowest": 0.0, "triangles": 800, "markers": [], "planets": ["adam"], "collision": "boxes"},
	{"name": "repair_kit", "folder": "pickups", "lot": Vector2(0.8, 0.45), "height": 0.55, "lowest": 0.0, "triangles": 400, "markers": [], "planets": [""], "collision": "none"},
	{"name": "volcano", "folder": "surface", "lot": Vector2(30, 30), "height": 21.0, "lowest": 0.0, "triangles": 4000, "markers": [], "planets": ["adam"], "collision": "mesh"},
	{"name": "iron_drop", "folder": "pickups", "lot": Vector2(1.0, 0.8), "height": 0.6, "lowest": 0.0, "triangles": 400, "markers": [], "planets": [""], "collision": "none"},
	{"name": "plastic_drop", "folder": "pickups", "lot": Vector2(0.6, 1.0), "height": 0.45, "lowest": 0.0, "triangles": 400, "markers": [], "planets": [""], "collision": "none"},
]
const VEHICLES := ["port_boat", "hangar_shuttle", "cargo_capsule"]
# An asset entry may also say "folder" (default: vehicles or buildings), "collision" ("boxes", "mesh" or "none";
# default: none for a vehicle, boxes otherwise) and "walked_on" (true for a pad too low for a ray at chest height:
# a ray comes down onto its centre instead).
# A deposit (an asset named *_deposit) takes an extractor snapped to its centre at each of its four turns: its
# colonists stand on its vein, VEIN_THICKNESS thick, and its relief stands only farther than RELIEF_CLEAR from its
# centre, no higher than RELIEF_HEIGHT.
const VEIN_THICKNESS := 0.05
const RELIEF_CLEAR := 2.05
const RELIEF_HEIGHT := 0.5
# Where each vehicle goes, and which way it leaves: [building, planet, marker, vehicle, way out (in the marker's axes), distance].
const BERTHS := [
	["delivery_dock", "eve", "CapsuleSocket", "cargo_capsule", Vector3.UP, 14.0],
	["delivery_dock", "adam", "CapsuleSocket", "cargo_capsule", Vector3.UP, 14.0],
	["receiving_dock", "eve", "LandingSpot", "cargo_capsule", Vector3.UP, 14.0],
	["receiving_dock", "adam", "LandingSpot", "cargo_capsule", Vector3.UP, 14.0],
	["port", "eve", "Berth", "port_boat", Vector3.FORWARD, 8.0],
	["hangar", "adam", "ShuttleBay", "hangar_shuttle", Vector3.FORWARD, 8.0],
]

var failures := 0
var only: PackedStringArray


func _initialize() -> void:
	only = OS.get_cmdline_user_args()
	for asset in ASSETS:
		for planet in asset.planets:
			if wanted(asset.name):
				await test_model(asset, planet)
	for berth in BERTHS:
		if wanted(berth[0]) or wanted(berth[3]):
			await test_vehicle_fits(berth[0], berth[1], berth[2], berth[3], berth[4], berth[5])
	for asset in ASSETS:
		if asset.name.ends_with("_deposit") and (wanted(asset.name) or wanted("extractor")):
			for turn in 4:
				for planet in ["eve", "adam"]:
					await test_extractor_fits_on_deposit(asset.name, planet, turn)
	print("FAILED: %d problem(s)" % failures if failures else "PASSED")
	quit(1 if failures else 0)


func wanted(asset_name: String) -> bool:
	return only.is_empty() or asset_name in only


func scene_path(asset_name: String, planet: String) -> String:
	var file := asset_name + ("_" + planet if planet else "")
	return "res://assets/%s/%s/%s.tscn" % [folder_of(asset_name), asset_name, file]


func entry(asset_name: String) -> Dictionary:
	for asset in ASSETS:
		if asset.name == asset_name:
			return asset
	return {}


func folder_of(asset_name: String) -> String:
	return entry(asset_name).get("folder", "vehicles" if asset_name in VEHICLES else "buildings")


func root_name(asset_name: String, planet: String) -> String:
	return asset_name.to_pascal_case() + planet.capitalize()


func expect(model: String, condition: bool, problem: String) -> void:
	if not condition:
		failures += 1
		printerr("%s: %s" % [model, problem])


func spawn(asset_name: String, planet: String) -> Node3D:
	var path := scene_path(asset_name, planet)
	if not ResourceLoader.exists(path):
		expect(root_name(asset_name, planet), false, "has no scene at " + path)
		return null
	var model: Node3D = load(path).instantiate()
	root.add_child(model)
	await physics_frame
	return model


func despawn(nodes: Array) -> void:
	for node in nodes:
		if node:
			node.free()
	await physics_frame


func test_model(asset: Dictionary, planet: String) -> void:
	var model := await spawn(asset.name, planet)
	if model == null:
		return
	var label := root_name(asset.name, planet)
	expect(label, model.name == label, "the root is named %s" % model.name)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	expect(label, meshes.size() == 1, "has %d meshes, not one" % meshes.size())
	var body := model.get_node_or_null(label) as MeshInstance3D
	expect(label, body != null, "has no mesh named %s under its root" % label)
	if body:
		test_mesh(label, body, asset)
		test_markers(label, body, asset)
		test_solid(label, body, asset)
	await despawn([model])


func test_mesh(label: String, body: MeshInstance3D, asset: Dictionary) -> void:
	var mesh := body.mesh as ArrayMesh
	expect(label, mesh.get_surface_count() == 1, "has %d surfaces, not one" % mesh.get_surface_count())
	var indices := mesh.surface_get_array_index_len(0)
	var triangles := (indices if indices > 0 else mesh.surface_get_array_len(0)) / 3
	expect(label, triangles <= asset.triangles, "has %d triangles, more than %d" % [triangles, asset.triangles])
	test_material(label, mesh.surface_get_material(0) as BaseMaterial3D)
	var box := body.global_transform * body.get_aabb()
	var lot: Vector2 = asset.lot
	var inside := box.position.x >= -lot.x / 2 - LOT_MARGIN and box.end.x <= lot.x / 2 + LOT_MARGIN \
		and box.position.z >= -lot.y / 2 - LOT_MARGIN and box.end.z <= lot.y / 2 + LOT_MARGIN
	expect(label, inside, "leaves its lot of %s: %s" % [lot, box])
	expect(label, box.size.x >= LOT_FILL * lot.x and box.size.z >= LOT_FILL * lot.y, "fills too little of its lot: %s" % box.size)
	expect(label, box.end.y <= asset.height + LOT_MARGIN, "is %.2f m high, more than %.1f" % [box.end.y, asset.height])
	expect(label, box.position.y >= asset.lowest - LOT_MARGIN, "goes down to %.2f, lower than %.1f" % [box.position.y, asset.lowest])
	expect(label, box.position.y <= 0.01, "does not reach the ground: its lowest point is %.2f" % box.position.y)


func test_material(label: String, material: BaseMaterial3D) -> void:
	expect(label, material != null, "has no standard material")
	if material == null:
		return
	expect(label, material.albedo_texture != null, "has no colour palette")
	expect(label, material.emission_enabled and material.emission_texture != null, "has no light palette")
	# Every corner of a face reads the same palette point, so the GPU never picks a smaller mipmap inside a face:
	# nearest with mipmaps (what the glTF sampler gives, like the drill's) shows each square exactly too.
	var nearest := [BaseMaterial3D.TEXTURE_FILTER_NEAREST, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS]
	expect(label, material.texture_filter in nearest, "blurs its palette (filter %d)" % material.texture_filter)
	var metal := material.metallic_texture
	expect(label, metal != null, "has no metal palette")
	if metal and metal.get_image():
		var image := metal.get_image()
		for x in image.get_width():
			var value: float = image.get_pixel(x, 0)[material.metallic_texture_channel] * material.metallic
			expect(label, value <= METAL_CAP + 0.01, "slot %d is %.2f metal: it turns black in the levels" % [x, value])


func test_markers(label: String, body: MeshInstance3D, asset: Dictionary) -> void:
	var found := []
	for child in body.get_children():
		if child is Node3D and not child is CollisionObject3D:
			found.append(String(child.name))
	found.sort()
	var wanted_markers: Array = asset.markers.duplicate()
	wanted_markers.sort()
	expect(label, found == wanted_markers, "has markers %s, not %s" % [found, wanted_markers])
	for marker_name in asset.markers:
		var marker := body.get_node_or_null(NodePath(marker_name)) as Node3D
		if marker == null:
			continue
		var ahead := -marker.global_basis.z
		if marker_name in DOWN_MARKERS:
			expect(label, ahead.dot(Vector3.DOWN) > 0.99, "%s does not point down" % marker_name)
		else:
			expect(label, absf(ahead.y) < 0.01, "%s does not point level" % marker_name)
		if marker_name in COLONIST_MARKERS:
			test_colonist_fits(label, marker, marker_name)
		if marker_name.begins_with("WorkSpot") and asset.name == "extractor":
			test_drill_reaches_the_vein(label, marker)
		if marker_name in SEATS:
			var room := body.get_aabb().grow(0.05)
			expect(label, room.has_point(body.to_local(marker.global_position)), "%s is outside the vehicle" % marker_name)
		if marker_name == "Exhaust":
			expect(label, marker.global_position.y < 1.5, "the exhaust is %.2f m up, not at the base" % marker.global_position.y)


func space() -> PhysicsDirectSpaceState3D:
	return root.get_world_3d().direct_space_state


func blocked(shape: Shape3D, where: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = where
	return not space().intersect_shape(query, 1).is_empty()


func ray_hit(from: Vector3, to: Vector3) -> Dictionary:
	return space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to))


func colonist_blocked_at(feet: Vector3) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = COLONIST_RADIUS
	capsule.height = COLONIST_HEIGHT
	return blocked(capsule, Transform3D(Basis.IDENTITY, feet + Vector3.UP * (COLONIST_HEIGHT / 2 + 0.05)))


func test_colonist_fits(label: String, marker: Node3D, marker_name: String) -> void:
	var feet := marker.global_position
	expect(label, not colonist_blocked_at(feet), "a colonist at %s walks into the building" % marker_name)
	if feet.y > 0.05:
		expect(label, not ray_hit(feet + Vector3.UP * 0.3, feet + Vector3.DOWN * 0.1).is_empty(), "%s stands on nothing" % marker_name)
	else:
		expect(label, feet.y > -0.05, "%s is under the ground" % marker_name)
	if marker_name == "Door":
		expect(label, not colonist_blocked_at(feet + marker.global_basis.z * 1.0), "a colonist cannot walk up to the door")


func test_drill_reaches_the_vein(label: String, spot: Node3D) -> void:
	var point := spot.global_position - spot.global_basis.z * DRILL_REACH
	expect(label, Vector2(point.x, point.z).length() <= VEIN_RADIUS, "the drill at %s misses the vein" % spot.name)
	expect(label, ray_hit(point + Vector3.UP * 0.25, point + Vector3.DOWN * 0.1).is_empty(), "the drill at %s hits the building" % spot.name)


func collision_of(asset: Dictionary) -> String:
	return asset.get("collision", "none" if asset.name in VEHICLES else "boxes")


func test_solid(label: String, body: MeshInstance3D, asset: Dictionary) -> void:
	var solids := body.find_children("*", "CollisionObject3D", true, false)
	var collision := collision_of(asset)
	if collision == "none":
		expect(label, solids.is_empty(), "asks for no collision and has a collider")
		return
	var lot: Vector2 = asset.lot
	var solid := body.get_node_or_null("Solid") as StaticBody3D
	expect(label, solid != null, "has no Solid body")
	expect(label, solids.size() == 1, "has %d colliders, not one Solid" % solids.size())
	if solid == null:
		return
	if collision == "mesh":
		var shapes := solid.find_children("*", "CollisionShape3D", true, false)
		expect(label, shapes.size() == 1 and shapes[0].shape is ConcavePolygonShape3D, "its Solid is not a concave mesh")
	if asset.name == "ground":
		expect(label, solid.is_in_group("ground"), "its Solid is not in the ground group")
	if asset.get("walked_on", false):
		var down := ray_hit(Vector3(0, asset.height + 1, 0), Vector3(0, -0.1, 0))
		expect(label, down.get("collider") == solid, "a ray down onto its centre does not hit it")
		return
	var chest := minf(1.2, asset.height * 0.5)
	var hit := ray_hit(Vector3(0, chest, lot.y / 2 + 3), Vector3(0, chest, -lot.y / 2))
	expect(label, hit.get("collider") == solid, "a ray at chest height from the front does not hit it")


func test_vehicle_fits(building: String, planet: String, marker_name: String, vehicle: String, way_out: Vector3, distance: float) -> void:
	var label := "%s at %s" % [root_name(vehicle, ""), root_name(building, planet)]
	var host := await spawn(building, planet)
	var guest := await spawn(vehicle, "")
	if host == null or guest == null:
		await despawn([host, guest])
		return
	var marker := host.find_child(marker_name, true, false) as Node3D
	var guest_body := guest.get_node_or_null(root_name(vehicle, "")) as MeshInstance3D
	expect(label, marker != null and guest_body != null, "has no %s or no vehicle mesh" % marker_name)
	if marker and guest_body:
		var yaw := Basis(Vector3.UP, marker.global_basis.get_euler().y) if not marker_name in DOWN_MARKERS else Basis.IDENTITY
		var place := Transform3D(yaw, marker.global_position)
		var hull := guest_body.get_aabb().grow(-0.03)
		var shape := BoxShape3D.new()
		shape.size = hull.size
		var lifted := Transform3D(Basis.IDENTITY, hull.get_center() + Vector3.UP * 0.02)
		expect(label, not blocked(shape, place * lifted), "does not fit at %s" % marker_name)
		var out := (yaw * way_out).normalized()
		for step in range(1, int(distance / 0.5) + 1):
			if blocked(shape, Transform3D(Basis.IDENTITY, out * step * 0.5) * place * lifted):
				expect(label, false, "hits the building %.1f m on its way out" % (step * 0.5))
				break
		if marker_name in DOWN_MARKERS:
			expect(label, not ray_hit(marker.global_position + Vector3.UP * 0.3, marker.global_position + Vector3.DOWN * 0.1).is_empty(), "%s floats above the pad" % marker_name)
	await despawn([host, guest])


## The extractor snapped to the deposit's centre, turned `turn` quarter turns: a colonist at each work spot, standing
## on the vein, touches neither the deposit's Solid nor its relief, and nothing of the extractor lower than the relief's
## top reaches past RELIEF_CLEAR, into the corners where the relief stands.
func test_extractor_fits_on_deposit(deposit_name: String, planet: String, turn: int) -> void:
	var label := "%s on %s, turned %d degrees" % [root_name("extractor", planet), root_name(deposit_name, ""), turn * 90]
	var deposit := await spawn(deposit_name, "")
	var extractor := await spawn("extractor", planet)
	var vein: MeshInstance3D = (deposit.get_node_or_null(root_name(deposit_name, "")) as MeshInstance3D) if deposit else null
	var body: MeshInstance3D = (extractor.get_node_or_null(root_name("extractor", planet)) as MeshInstance3D) if extractor else null
	if vein == null or body == null:
		expect(label, deposit == null or extractor == null, "has no deposit mesh or no extractor mesh")
		await despawn([deposit, extractor])
		return
	# The relief has no collider of its own: here the deposit's whole mesh collides too, beside its Solid.
	var relief := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = vein.mesh.create_trimesh_shape()
	relief.add_child(shape)
	vein.add_child(relief)
	extractor.rotate_y(turn * PI / 2)
	await physics_frame
	for spot_name in ["WorkSpot1", "WorkSpot2"]:
		var spot := body.get_node_or_null(NodePath(spot_name)) as Node3D
		expect(label, spot != null, "has no %s" % spot_name)
		if spot:
			var feet := spot.global_position + Vector3.UP * VEIN_THICKNESS
			expect(label, not colonist_blocked_at(feet), "a colonist at %s, on the vein, is blocked" % spot_name)
	var reach := 0.0
	for point in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at: Vector3 = body.global_transform * point
		if at.y <= RELIEF_HEIGHT:
			reach = maxf(reach, Vector2(at.x, at.z).length())
	expect(label, reach <= RELIEF_CLEAR, "reaches %.2f m from the centre below %.1f m, into the relief's corners" % [reach, RELIEF_HEIGHT])
	await despawn([deposit, extractor])
