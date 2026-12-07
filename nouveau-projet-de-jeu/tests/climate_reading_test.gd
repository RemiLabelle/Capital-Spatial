extends "res://tests/climate_harness.gd"
## Tests of what an effect reads of its place at Play(), on the sandstorm, whose reading is any effect's: the zone's
## ground heights, props left out; the side the sea lies on and the shore angle that turns the event frame's +X toward
## it; the palms in reach; and that an effect with no surface reads nothing, without a word. The tidal wave, which also
## reads the shore's patch, shows it under a turned root:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_reading_test.gd
## and again with --rendering-driver opengl3_angle. Heights are in metres above the effect's root.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_zone_heights_match_the_ground",
	"test_the_sea_lies_south_of_eve_spawn_4",
	"test_the_shore_angle_turns_x_seaward",
	"test_the_palms_in_reach_are_found",
	"test_no_surface_reads_nothing_quietly",
	"test_props_never_enter_the_map",
	"test_the_patch_matches_the_ground_under_a_turned_root",
	"test_the_patch_texture_holds_the_models_heights",
	"test_a_second_run_on_a_surface_reuses_its_faces",
	"test_the_patch_is_read_over_the_first_half_second",
	"test_seeking_past_the_reading_gives_the_stepped_frame",
]
const KIND := "sandstorm"
const WAVE := "tidal_wave"
## The shore's patch, sent to the wave's water: 120 × 80 cells of 1.25 m, a texel each. PATCH_POINTS seeded cells are
## checked, under a root turned TURNED_ROOT rad.
const PATCH_CELLS := Vector2i(120, 80)
const PATCH_POINTS := 40
const TURNED_ROOT := 0.3 # rad
const SEA_TOLERANCE := 1e-4 # m
const ZONE_CELLS := 36 # along x and along z, of 1 m, centred on the root
const HALF_ZONE := 17.5 # m: the zone's outermost cell centres stand this far from its root along x and z
const POINTS := 20
const AFTER := 600.0 # s: past Gone
const READ_BY := 0.5 # s of run time: the patch is read in full by then
const SEEK_AT := 11.0 # s: a second into the wave's crash, when the wave is drawn
const SHORE_AZIMUTH := -0.8 # rad
const SEED := 20261206
const HEIGHT_TOLERANCE := 0.05 # m
const RELIEF := 0.5 # m: the dune's points span at least this much height, so that a flat reading cannot pass
const SEA_SIDE := 25.0 # degrees
const TURN_TOLERANCE := 1e-4
const EVE_SPAWNS := ["ClimateSpawn1", "ClimateSpawn2", "ClimateSpawn3", "ClimateSpawn4", "ClimateSpawn5",
		"ClimateSpawn6"]
const PALM := "res://assets/surface/palm/palm_eve.tscn"
const PALM_MESH := "PalmEve"
const REACH := 30.0 # m from the effect's root to a palm's origin
const BOTTOMLESS := -1000.0 # m: a cell no ground covers
const FOUND := ["environment", "sun", "sea"]
const ROCK := "Land/Scenery/Rock20"
const ROCK_HEIGHT := 0.3 # m: the rock's top stands at least this far above the ground under its cell


func _initialize() -> void:
	begin()
	await run(test_zone_heights_match_the_ground)
	await run(test_the_sea_lies_south_of_eve_spawn_4)
	await run(test_the_shore_angle_turns_x_seaward)
	await run(test_the_palms_in_reach_are_found)
	await run(test_no_surface_reads_nothing_quietly)
	await run(test_props_never_enter_the_map)
	await run(test_the_patch_matches_the_ground_under_a_turned_root)
	await run(test_the_patch_texture_holds_the_models_heights)
	await run(test_a_second_run_on_a_surface_reuses_its_faces)
	await run(test_the_patch_is_read_over_the_first_half_second)
	await run(test_seeking_past_the_reading_gives_the_stepped_frame)
	finish(TESTS)


## At the centres of POINTS seeded cells of the zone round a dune, the height read matches a ray's hit on the ground
## body. The centres are where the reading samples the ground: between them its bilinear lookup cuts across the dune's
## creases by up to 0.07 m (measured), which is the 1 m grid's resolution, not an error of the reading.
## Guard: the points span at least RELIEF of height.
func test_zone_heights_match_the_ground() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, "ClimateSpawn1")
	storm.Play()
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var worst := 0.0
	var lowest := INF
	var highest := -INF
	for i in POINTS:
		var cell := Vector2i(random.randi_range(0, ZONE_CELLS - 1), random.randi_range(0, ZONE_CELLS - 1))
		var point := Vector2(cell) - Vector2.ONE * HALF_ZONE
		var ground := ground_under(storm, point)
		worst = maxf(worst, absf(storm.ReadingHeightAt(point) - ground))
		lowest = minf(lowest, ground)
		highest = maxf(highest, ground)
	check(worst <= HEIGHT_TOLERANCE and highest - lowest >= RELIEF, "test_zone_heights_match_the_ground",
			"%d cell centres spanning %.2f m of ground: the reading is off by %.4f m at worst" % [POINTS,
			highest - lowest, worst])
	surface.free()


## On Ève the sea lies south of ClimateSpawn4, on the lagoon's side, and north of ClimateSpawn1.
func test_the_sea_lies_south_of_eve_spawn_4() -> void:
	var surface := await new_surface("eve")
	var sides := {"ClimateSpawn4": Vector2(0.0, 1.0), "ClimateSpawn1": Vector2(0.0, -1.0)}
	var ok := true
	var seen := []
	for spawn: String in sides:
		var storm := new_effect(surface, KIND, spawn)
		storm.Play()
		var seaward: Vector2 = storm.ReadingSeaward()
		var off := rad_to_deg(absf(seaward.angle_to(sides[spawn])))
		ok = ok and is_equal_approx(seaward.length(), 1.0) and off <= SEA_SIDE
		seen.append("%s: seaward %s, %.1f degrees off %s" % [spawn, seaward, off, sides[spawn]])
	check(ok, "test_the_sea_lies_south_of_eve_spawn_4", "; ".join(seen))
	surface.free()


## At every Ève spawn the shore angle turns the event frame's +X onto the seaward vector, before Play() (where the
## harness's place_eye reads it) and after, alike.
func test_the_shore_angle_turns_x_seaward() -> void:
	var surface := await new_surface("eve")
	var ok := true
	var seen := []
	for spawn: String in EVE_SPAWNS:
		var storm := new_effect(surface, KIND, spawn)
		var before: float = storm.ReadingShoreAngle()
		storm.Play()
		var angle: float = storm.ReadingShoreAngle()
		var seaward: Vector2 = storm.ReadingSeaward()
		var turned := Basis(Vector3.UP, angle) * Vector3.RIGHT
		var miss := turned.distance_to(Vector3(seaward.x, 0.0, seaward.y))
		ok = ok and miss <= TURN_TOLERANCE and before == angle
		seen.append("%s: %.4f rad (%.4f before Play()) turns +X to %s, %.6f from seaward %s" % [spawn, angle, before,
				turned, miss, seaward])
	check(ok, "test_the_shore_angle_turns_x_seaward", "; ".join(seen))
	surface.free()


## At Ève's ClimateSpawn4 the palms read are the PalmEve meshes of every palm in the surface within REACH of the root.
## Guard: some palms are in reach, and some are not.
func test_the_palms_in_reach_are_found() -> void:
	var surface := await new_surface("eve")
	var storm := new_effect(surface, KIND, "ClimateSpawn4")
	storm.Play()
	var found: Array = storm.ReadingPalms()
	var palms := surface.find_children("*", "", true, false).filter(
			func(node: Node) -> bool: return node.scene_file_path == PALM)
	var near := palms.filter(
			func(palm: Node3D) -> bool: return palm.global_position.distance_to(storm.global_position) <= REACH)
	var wanted := near.map(func(palm: Node) -> Node: return palm.get_node(PALM_MESH))
	var same := found.size() == wanted.size() and wanted.all(func(mesh: Node) -> bool: return found.has(mesh))
	check(same and not wanted.is_empty() and wanted.size() < palms.size(), "test_the_palms_in_reach_are_found",
			"read %s; %d of the %d palms stand in reach: %s" % [names(found), wanted.size(), palms.size(),
			names(wanted)])
	surface.free()


## An effect under a bare Node3D finds no surface: its zone is bottomless, it finds no Environment, Sun, Sea or palm,
## the sea lies on +X, and nothing is logged. Guard: under Ève's surface the same effect finds the surface's own.
func test_no_surface_reads_nothing_quietly() -> void:
	var surface := await new_surface("eve")
	var held := new_effect(surface, KIND, "ClimateSpawn4")
	held.Play()
	var own := [surface.get_node("Environment"), surface.get_node("Sun"), surface.get_node("Land/Sea")]
	var found_there: Dictionary = held.ReadingFound()
	var guard := FOUND.map(func(key: String) -> Variant: return found_there.get(key)) == own
	surface.free()
	var bare := Node3D.new()
	root.add_child(bare)
	var storm: Node3D = load(EFFECT % [KIND, KIND]).instantiate()
	storm.process_mode = Node.PROCESS_MODE_DISABLED
	bare.add_child(storm)
	storm.Play()
	var corners := [Vector2.ZERO, Vector2(-HALF_ZONE, -HALF_ZONE), Vector2(HALF_ZONE, -HALF_ZONE),
			Vector2(-HALF_ZONE, HALF_ZONE), Vector2(HALF_ZONE, HALF_ZONE)]
	var heights := corners.map(func(point: Vector2) -> float: return storm.ReadingHeightAt(point))
	var found: Dictionary = storm.ReadingFound()
	var palms: Array = storm.ReadingPalms()
	var seaward: Vector2 = storm.ReadingSeaward()
	var nothing := found.size() == FOUND.size() and FOUND.all(
			func(key: String) -> bool: return found.has(key) and found[key] == null)
	check(guard and heights.all(func(height: float) -> bool: return height == BOTTOMLESS) and nothing
			and palms.is_empty() and seaward == Vector2(1.0, 0.0), "test_no_surface_reads_nothing_quietly",
			"under Ève it found %s; under a bare Node3D: heights %s, found %s, palms %s, seaward %s" % [
			"its own Environment, Sun and Sea" if guard else "%s" % found_there, heights, found, palms, seaward])
	bare.free()


## At Adam's ClimateSpawn3 the cell under Rock20 reads the ground's height, not the rock's.
## Guard: a ray from above meets the rock at least ROCK_HEIGHT above the ground there.
func test_props_never_enter_the_map() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, "ClimateSpawn3")
	storm.Play()
	var rock := storm.to_local((surface.get_node(ROCK) as Node3D).global_position)
	var cell := Vector2(floorf(rock.x) + 0.5, floorf(rock.z) + 0.5)
	var ground := ground_under(storm, cell)
	var top := first_hit_under(storm, cell)
	var read: float = storm.ReadingHeightAt(cell)
	check(absf(read - ground) <= HEIGHT_TOLERANCE and top - ground >= ROCK_HEIGHT, "test_props_never_enter_the_map",
			"the cell %s under Rock20 reads %.3f m; the ground is at %.3f m, the first thing a ray meets at %.3f m" % [
			cell, read, ground, top])
	surface.free()


## A wave at Ève's ClimateSpawn4 whose root is turned TURNED_ROOT rad reads the shore's patch in its shore frame, the
## event frame turned by its shore angle, and sends it to its water as patch_heights, an Rh texture of PATCH_CELLS
## texels, one a cell of patch_box. At the centres of PATCH_POINTS seeded cells, the height sent matches a ray's hit on
## the ground body within HEIGHT_TOLERANCE, or is bottomless where the ray meets no ground. The sea_level sent is the
## Sea's height above the root. Guard: some of the cells lie on the ground and some past its edge.
func test_the_patch_matches_the_ground_under_a_turned_root() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE, "ClimateSpawn4")
	wave.rotate_y(TURNED_ROOT)
	wave.Play()
	wave.FinishReading() # the patch is read over the first frames; this reads what is left now
	var patch := wave.get_node_or_null("WaterPatch") as GeometryInstance3D
	var material: ShaderMaterial = patch.material_override as ShaderMaterial if patch else null
	var heights: Texture2D = material.get_shader_parameter(&"patch_heights") if material else null
	if heights == null:
		check(false, "test_the_patch_matches_the_ground_under_a_turned_root", "the wave's water was sent no patch")
		surface.free()
		return
	# The model's own heights, not a readback of the texture: a GPU readback is judged by the next test.
	var model: PackedFloat32Array = wave.ReadingPatchHeights()
	var box: Vector4 = material.get_shader_parameter(&"patch_box")
	var to_event := Basis(Vector3.UP, wave.ReadingShoreAngle())
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var worst := 0.0
	var on_ground := 0
	var past := 0
	var not_bottomless := 0
	for i in PATCH_POINTS:
		var cell := Vector2i(random.randi_range(0, PATCH_CELLS.x - 1), random.randi_range(0, PATCH_CELLS.y - 1))
		var shore := Vector2(box.x, box.y) + (Vector2(cell) + Vector2(0.5, 0.5)) * box.z
		var hit: Variant = ground_hit(wave, wave.to_global(to_event * Vector3(shore.x, 0.0, shore.y)))
		var read := model[cell.y * PATCH_CELLS.x + cell.x] if model.size() == PATCH_CELLS.x * PATCH_CELLS.y else NAN
		if hit == null:
			past += 1
			not_bottomless += 0 if read == BOTTOMLESS else 1
		else:
			on_ground += 1
			worst = maxf(worst, absf(read - (hit - wave.global_position.y)))
	var sea := surface.get_node("Land/Sea") as Node3D
	var level: float = material.get_shader_parameter(&"sea_level")
	var level_off := absf(level - (sea.global_position.y - wave.global_position.y))
	var shaped: Variant = model.size() == PATCH_CELLS.x * PATCH_CELLS.y
	check(shaped and worst <= HEIGHT_TOLERANCE and not_bottomless == 0 and on_ground > 0 and past > 0
			and level_off <= SEA_TOLERANCE, "test_the_patch_matches_the_ground_under_a_turned_root",
			("the patch is %s; %d cells on the ground are off by %.4f m at worst, %d of the %d past its edge are not"
			+ " bottomless; sea_level %.4f m is off the Sea's by %.6f m") % [
			"%d cells" % model.size() if shaped else "not 120 × 80 cells (%d)" % model.size(),
			on_ground, worst, not_bottomless, past, level, level_off])
	surface.free()


## The texture the wave's water is sent holds the heights the model read: an Rh image of PATCH_CELLS texels, every texel
## within HEIGHT_TOLERANCE of its cell (half-float rounding), the bottomless cells exactly bottomless. This is the one
## test that reads the texture back from the GPU, so it is the one a driver's readback fault shows in.
func test_the_patch_texture_holds_the_models_heights() -> void:
	if not await readback_is_faithful():
		# On this machine's ANGLE an Rh texture reads back clamped to 0..1 (a fresh texture of known values shows it, with
		# no project code in the way), so the texture cannot be judged here: the model-side tests above judge the heights.
		check(true, "test_the_patch_texture_holds_the_models_heights",
				"SKIPPED: this driver reads an Rh texture of known values back wrongly, so the readback proves nothing")
		return
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE, "ClimateSpawn4")
	wave.rotate_y(TURNED_ROOT)
	wave.Play()
	wave.FinishReading()
	var model: PackedFloat32Array = wave.ReadingPatchHeights()
	var image := patch_image(wave)
	var shaped: Variant = image != null and image.get_format() == Image.FORMAT_RH and image.get_size() == PATCH_CELLS \
			and model.size() == PATCH_CELLS.x * PATCH_CELLS.y
	var worst := 0.0
	var off := 0
	var bottomless := 0
	if shaped:
		for y in PATCH_CELLS.y:
			for x in PATCH_CELLS.x:
				var expected: Variant = model[y * PATCH_CELLS.x + x]
				var diff := absf(image.get_pixel(x, y).r - expected)
				bottomless += 1 if expected == BOTTOMLESS else 0
				if diff > HEIGHT_TOLERANCE:
					off += 1
				worst = maxf(worst, diff)
	check(shaped and off == 0 and bottomless > 0, "test_the_patch_texture_holds_the_models_heights",
			"the texture is %s; %d of %d texels differ from the model by more than %.2f m (%.3f m at worst); %d bottomless" % [
			"%d × %d Rh" % [image.get_width(), image.get_height()] if shaped else "missing or misshapen",
			off, PATCH_CELLS.x * PATCH_CELLS.y, HEIGHT_TOLERANCE, worst, bottomless])
	surface.free()


## Two runs of a wave on one surface read identical zone and patch heights (the model's, not a GPU readback), and the second builds no face set: the
## faces of each ground shape are kept from the first run (ReadingFaceBuilds counts the sets built). Guard: the first
## run did build some, and the zone is not flat. The surface's shapes are copied first, since the kept faces belong to
## the shape, which every instance of Ève shares: the copies have none yet.
func test_a_second_run_on_a_surface_reuses_its_faces() -> void:
	var surface := await new_surface("eve")
	for body in get_nodes_in_group("ground"):
		if surface.is_ancestor_of(body):
			for holder in body.get_children():
				if holder is CollisionShape3D and holder.shape is ConcavePolygonShape3D:
					holder.shape = holder.shape.duplicate()
	var wave := new_effect(surface, WAVE, "ClimateSpawn4")
	var builds_before: int = wave.ReadingFaceBuilds()
	wave.Play()
	wave.FinishReading()
	var first: PackedFloat32Array = wave.ReadingPatchHeights().duplicate()
	var zone_first := zone_heights(wave)
	var builds_first: int = wave.ReadingFaceBuilds() - builds_before
	wave.Advance(AFTER)
	wave.Play()
	wave.FinishReading()
	var second: PackedFloat32Array = wave.ReadingPatchHeights().duplicate()
	var builds_second: int = wave.ReadingFaceBuilds() - builds_before - builds_first
	var relief := 0.0
	for height in zone_first:
		relief = maxf(relief, absf(height - zone_first[0]))
	var same_patch: Variant = not first.is_empty() and first == second
	check(same_patch and zone_first == zone_heights(wave) and builds_first > 0 and builds_second == 0 and relief > 0.0,
			"test_a_second_run_on_a_surface_reuses_its_faces",
			"the first run built %d face sets and the second %d; patches %s; zone relief %.3f m" % [
			builds_first, builds_second, "equal" if same_patch else "differ", relief])
	surface.free()


## A wave's patch is read in row bands over the frames after Play(), and is whole by READ_BY s. Until it is whole the
## water is not laid, its heights are not sent and the sea is not cut; the moment the last row is read all three are
## there. Guards: the rows read never fall; the reading is seen part-way, over at least 3 frames; none of it is read at
## Play().
func test_the_patch_is_read_over_the_first_half_second() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE, "ClimateSpawn4")
	wave.Play()
	var states := [reading_state(wave, surface)]
	while wave.RunTime + STEP < READ_BY:
		wave.Advance(STEP)
		states.append(reading_state(wave, surface))
	wave.Advance(READ_BY - wave.RunTime)
	states.append(reading_state(wave, surface))
	var first: Dictionary = states[0]
	var last: Dictionary = states[states.size() - 1]
	var rises := 0
	var part_way := 0
	var falls := false
	var early_wiring := false
	var late_wiring := false
	for i in states.size():
		var state: Dictionary = states[i]
		var whole: bool = state.read == state.total and state.total > 0
		var wired: bool = state.sent and state.laid and state.cut
		early_wiring = early_wiring or (not whole and (state.sent or state.laid or state.cut))
		late_wiring = late_wiring or (whole and not wired)
		if state.read > 0 and not whole:
			part_way += 1
		if i > 0:
			falls = falls or state.read < states[i - 1].read
			rises += 1 if state.read > states[i - 1].read else 0
	check(first.read == 0 and first.total > 0 and last.read == last.total and not falls and rises >= 3
			and part_way >= 1 and not early_wiring and not late_wiring, "test_the_patch_is_read_over_the_first_half_second",
			("at Play() %d of %d rows are read, at %.1f s %d; %d frames read some, %d frames saw it part-way; rows fell: %s;"
			+ " wired before it was whole: %s; not wired once whole: %s") % [first.read, first.total, READ_BY,
			last.read, rises, part_way, falls, early_wiring, late_wiring])
	surface.free()


## The state of a wave's patch reading: the rows read of the rows it has, whether its heights were sent to its water,
## whether the water is laid (it has a mesh) and whether the Sea is cut.
func reading_state(wave: Node3D, surface: Node3D) -> Dictionary:
	var rows: Vector2i = wave.ReadingPatchRows()
	var water := wave.get_node(PATCH) as MeshInstance3D
	var cut: Variant = (surface.get_node(SEA) as GeometryInstance3D).get_instance_shader_parameter(&"cut")
	return {"read": rows.x, "total": rows.y, "sent": patch_image(wave) != null, "laid": water.mesh != null,
			"cut": cut is Vector4 and cut != Vector4.ZERO}


## A run taken to SEEK_AT in one Advance, which crosses the reading's READ_BY, draws the same frame as one stepped
## there frame by frame, and sends the same patch. A run played again does not keep the last one's water or cut while
## it reads. Guards: the water is laid and the sea cut in both.
func test_seeking_past_the_reading_gives_the_stepped_frame() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE, "ClimateSpawn4")
	place_eye(wave, SHORE_AZIMUTH)
	run_to(wave, SEEK_AT)
	var stepped := await settled_shot()
	var stepped_patch: PackedFloat32Array = wave.ReadingPatchHeights().duplicate()
	wave.Advance(AFTER)
	wave.Play()
	var replayed := reading_state(wave, surface)
	wave.Advance(SEEK_AT)
	var seeked := await settled_shot()
	var seeked_patch: PackedFloat32Array = wave.ReadingPatchHeights().duplicate()
	var state := reading_state(wave, surface)
	var same_patch: Variant = not stepped_patch.is_empty() and stepped_patch == seeked_patch
	check(same_frame(stepped, seeked) and same_patch and state.laid and state.cut
			and not replayed.laid and not replayed.cut,
			"test_seeking_past_the_reading_gives_the_stepped_frame",
			("the frames %s, the patches %s; the water is %s and the sea %s after the seek; at the second Play() the water"
			+ " is %s and the sea %s") % ["match" if same_frame(stepped, seeked) else "differ",
			"match" if same_patch else "differ", "laid" if state.laid else "not laid", "cut" if state.cut else "not cut",
			"laid" if replayed.laid else "not laid", "cut" if replayed.cut else "not cut"])
	surface.free()


## The wave's patch heights, as the image its water was sent; null when it was sent none.
func patch_image(wave: Node3D) -> Image:
	var patch := wave.get_node_or_null("WaterPatch") as GeometryInstance3D
	var material: ShaderMaterial = patch.material_override as ShaderMaterial if patch else null
	var heights: Texture2D = material.get_shader_parameter(&"patch_heights") if material else null
	return heights.get_image() if heights else null


## The zone's heights at POINTS cells along the event frame's x axis.
func zone_heights(effect: Node3D) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	for i in POINTS:
		heights.append(effect.ReadingHeightAt(Vector2(-HALF_ZONE + i, 0.0)))
	return heights


## The ground body's height under the event-frame point, through any prop, above the effect's root.
func ground_under(effect: Node3D, point: Vector2) -> float:
	return ground_height(effect, effect.to_global(Vector3(point.x, 0.0, point.y))) - effect.global_position.y


## The height of the first thing a ray from above meets at the event-frame point, above the effect's root.
func first_hit_under(effect: Node3D, point: Vector2) -> float:
	var at := effect.to_global(Vector3(point.x, 0.0, point.y))
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * RAY_REACH, at + Vector3.DOWN * RAY_REACH)
	var hit := effect.get_world_3d().direct_space_state.intersect_ray(query)
	return (-INF if hit.is_empty() else hit.position.y) - effect.global_position.y


## The names of the nodes' parents: Palm1, Palm2...
func names(nodes: Array) -> Array:
	return nodes.map(func(node: Node) -> String: return node.get_parent().name)


## True when a fresh Rh texture of known heights, negative and large ones among them, reads back as it was made: the
## driver's readback can be believed. On this machine's ANGLE it cannot (the values come back clamped to 0..1).
func readback_is_faithful() -> bool:
	var known := [-3.0, 1.5, 6.0, -1000.0]
	var image := Image.create(known.size(), 1, false, Image.FORMAT_RH)
	for i in known.size():
		image.set_pixel(i, 0, Color(known[i], 0.0, 0.0))
	var texture := ImageTexture.create_from_image(image)
	await settle(2)
	var back := texture.get_image()
	for i in known.size():
		if absf(back.get_pixel(i, 0).r - known[i]) > HEIGHT_TOLERANCE:
			return false
	return true
