extends "res://tests/climate_harness.gd"
## Tests of the kit every climate effect draws with: the slots' rule (climate_slots.gdshaderinc), the billows' light
## (billow.gdshaderinc), the fields (BillowField, SpriteField), the warning disc's mesh (WarningDisc), the uniforms an
## effect sends them, and every shader under res://assets/climate/ drawn with the zeros the editor sends:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_fields_test.gd
## and again with --rendering-driver opengl3_angle. Pictures are drawn in SubViewports of their own worlds, with no
## Environment; the uniforms' tests play a probe effect (tests/ClimateFieldProbe.cs) on Adam and on no surface.
## Each task that adds a climate shader re-runs this file: test_zero_uniforms_draw_nothing fails on a shader until
## real_node() knows the mesh it is drawn on.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_slots_match_the_rule",
	"test_zero_uniforms_draw_nothing",
	"test_no_climate_shader_divides_by_a_bare_uniform",
	"test_billows_face_the_sun",
	"test_no_climate_shader_reads_time_or_depth",
	"test_a_billow_field_lays_the_previews_icosahedron",
	"test_a_warning_disc_lays_the_previews_disc",
	"test_a_water_patch_lays_the_shore_grid",
	"test_a_sprite_field_sends_its_emitter",
	"test_shared_uniforms_reach_the_fields",
	"test_a_read_patch_is_sent",
	"test_with_no_surface_the_light_is_the_previews",
	"test_a_gone_run_sends_nothing",
]
const BILLOW_FIELD := "res://scripts/climate/BillowField.cs"
const SPRITE_FIELD := "res://scripts/climate/SpriteField.cs"
const FIELD_PROBE := "res://tests/ClimateFieldProbe.cs"
const FIELD_BOX := AABB(Vector3(-20.0, -5.0, -20.0), Vector3(40.0, 30.0, 40.0)) # ClimateFieldProbe.Box
const CLIMATE_SHADERS := "res://assets/climate"
const SEA_SHADERS := "res://assets/surface/sea"
const SPRITE_MIX := "res://assets/climate/common/sprite_mix.gdshader"
const SPRITE_ADD := "res://assets/climate/common/sprite_add.gdshader"

## The slots' rule, on a 512-slot field living 0.9 s and born 8 times a second at the storm's Strength.
const SLOT_PROBE := "res://tests/climate_slot_probe.gdshader"
const SLOTS := 512
const SLOT_LIFE := 0.9 # s
const SLOT_ACCEPT := 0.0140625 # 8 × 0.9 / 512
const STRENGTH := 1 # Strength's channel in the curve table's row 0
const SLOT_TIMES := [15.0, 31.0, 32.9] # s: the storm at its height, dissipating, and in its last tenth of a second
const FEWEST_ALIVE := 3 # slots alive at 15 s, at least: the guard that the sets compared hold something
const BIRTHS := Vector2(12.0, 20.0) # s: the births counted, from..to, while Strength is 1
const BIRTHS_WANTED := 64 # 8 a second for 8 s
const BIRTHS_SPREAD := 24

## The scan for bare divisors: the climate shaders declare well over this many uniforms.
const MOST_UNIFORMS := 40

## Every shader under CLIMATE_SHADERS drawn with zero uniforms, then with valid ones as the guard.
const NOT_DRAWN_ON_ZEROS := ["palm_bend.gdshader"] # the palm's own material, drawn by the scene's light
const SPRITE_SHADERS := ["sprite_mix.gdshader", "sprite_add.gdshader"]
const FIELD_INSTANCES := 64
const ZERO_VIEW := Vector2i(128, 128)
const ZERO_EYE := Vector3(0.0, 6.0, 14.0)
const ZERO_TARGET := Vector3(0.0, 2.0, 0.0)
const CHANGED_SHARE := 0.01 # of the pixels, at least, valid uniforms change
## What every climate shader is valid with: the storm's height, white curves, plain light, the sun overhead.
const SHARED_VALID := {&"run_time": 15.0, &"total": 33.0, &"light": 1.0, &"sun_dir": Vector3.UP, &"ambient": 0.52}
## A sprite field's own valid uniforms: 64 white billboards half a metre across, all alive, round the root.
const SPRITE_VALID := {
	&"life": 2.0, &"slots": 64.0, &"accept_scale": 1.0, &"rate_curve": 1, &"reach": 5.0, &"height": Vector2(1.0, 3.0),
	&"size0": 0.5, &"size1": 0.5, &"colour0": Vector3.ONE, &"colour1": Vector3.ONE, &"alpha": 1.0,
	&"fade_in": 100.0, &"fade_out": 100.0,
}
## The warning disc, drawn on a WarningDisc's own mesh. Its valid curves have Clearing (row 0, channel 2) at 0: white
## ones would say it has cleared away.
const DISC_SHADER := "warning_disc.gdshader"
const WARNING_DISC := "res://scripts/climate/WarningDisc.cs"
const UNCLEARED := Color(1.0, 1.0, 0.0, 1.0)
## The preview's disc (L304-308): 44 segments of 4 bands between its rings, two triangles each, its rim the band from
## RIM_FROM m, drawn at priority 2.
const DISC_CORNERS := 1056 # 44 segments × 4 bands × 6 corners
const RIM_CORNERS := 264 # 44 segments × 6 corners
const RIM_FROM := 14.45 # m
const DISC_PRIORITY := 2
## The sandstorm's wall, valid with uncleared curves and a table of 54 billows 3 m across, on a ring of 15 m, 5 m up,
## each of them out from its delay and half way between the two sands.
const WALL_SHADER := "sand_wall.gdshader"
const WALL_BILLOWS := 54
## The cyclone's deck, valid with uncleared curves and a table of 64 clouds 2 m across on a ring of 4 m, lowered by
## DECK_DROP from the deck's 24 m to about 2 m so that the zero test's camera sees them.
const DECK_SHADER := "cyclone_deck.gdshader"
const DECK_CLOUDS := 64
const DECK_DROP := -22.0 # m: each cloud's height offset
## The cyclone's shaft of light, drawn on cyclone.tscn's open cylinder, 3.4 m round and 1 m tall before the shader
## stretches it.
const SHAFT_SHADER := "cyclone_shaft.gdshader"
const SHAFT_RADIUS := 3.4 # m
## The eruption's ash blanket, drawn on an AshBlanket's own mesh (the warning disc's), valid with uncleared curves.
const BLANKET_SHADER := "ash_blanket.gdshader"
const ASH_BLANKET := "res://scripts/climate/AshBlanket.cs"
## The eruption's lava, drawn on a strip laid as LavaRibbon lays one: LAVA_POINTS points LAVA_LENGTH m along x, a pair
## of vertices each, NORMAL the way across, UV.x the share of the length and UV.y the side. It is valid with the
## eruption's phases at 15 s, where the river is open and still hot.
const LAVA_SHADERS := ["lava_core.gdshader", "lava_glow.gdshader"]
const LAVA_POINTS := 5
const LAVA_LENGTH := 16.0 # m
const LAVA_VALID := {&"phase_times": Vector3(10.0, 20.0, 3.0)}
const UNCLEARED_SHADERS := [DISC_SHADER, WALL_SHADER, DECK_SHADER, BLANKET_SHADER]
## The tidal wave's water, drawn on a WaterPatch's own grid laid over PATCH_FOOTPRINT, unturned, at the level 0 m. It
## draws only inside its patch's box, where the sea is cut: it is valid with PATCH_VALID, a box of 1 m cells over that
## footprint.
const PATCH_SHADER := "water_patch.gdshader"
const WATER_PATCH := "res://scripts/climate/WaterPatch.cs"
const PATCH_FOOTPRINT := Rect2(-20.0, -20.0, 40.0, 40.0)
const PATCH_VALID := {&"patch_box": Vector4(-20.0, -20.0, 1.0, 40.0), &"patch_rows": 40.0}
## A WaterPatch laid over the shore's footprint (PlaceReading.Patch's, in the shore frame), turned by SHORE_TURN, the sea
## SHORE_LEVEL m above the root. Its grid reaches SKIRT m past the footprint on every side; its lines lie FINE m apart
## within FINE_REACH m of the root along x and along z, COARSE m beyond, each span split evenly (so a gap is at most its
## spacing and more than SPLIT_SHARE of it). It is bounded from WATER_REACH.x to WATER_REACH.y m about the sea, and
## drawn at priority PATCH_PRIORITY.
const SHORE_FOOTPRINT := Rect2(-35.0, -50.0, 150.0, 100.0)
const SHORE_TURN := 0.3 # rad
const SHORE_LEVEL := 0.5 # m
const SKIRT := 10.0 # m
const FINE := 1.5 # m
const COARSE := 4.0 # m
const FINE_REACH := 25.0 # m
const SPLIT_SHARE := 0.9
const WATER_REACH := Vector2(-2.0, 12.0) # m
const PATCH_PRIORITY := 3

## One billow lit by the sun overhead, seen from in front of it and from behind.
const BILLOW_PROBE := "res://tests/climate_billow_probe.gdshader"
const BILLOW_VIEW := Vector2i(160, 160)
const BILLOW_SIDES := [1.0, -1.0] # where the camera stands along z: in front of the billow, behind it
const BILLOW_ELEVATION := 25.0 # degrees above the billow's equator
const BILLOW_AMBIENT := 0.52
const GREY_TOLERANCE := 2.0 / 255.0
## The brief's pixels: faces 1 and 2 face 0.934172 up, faces 6, 8, 15 and 18 are upright.
const NAMED_FACES := {1: 0.881700, 2: 0.949045, 6: 0.519061, 8: 0.510760, 15: 0.511178, 18: 0.517151}
## The preview's icosahedron (L311-313): its corners' indices, face by face.
const ICOSAHEDRON_FACES := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
		[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5],
		[2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]

## The uniforms a run sends every material that declares them: the place's (once at Play(), and run_time every
## frame), the light's (sun_dir and ambient once, light every frame), and the patch's, only when the place's patch was
## read.
const PLACE_KEYS := [&"run_time", &"total", &"phase_times", &"curves", &"zone_heights", &"zone_box", &"zone_rows",
		&"shore_angle", &"sea_level"]
const LIGHT_KEYS := [&"sun_dir", &"ambient", &"light"]
const PATCH_KEYS := [&"patch_heights", &"patch_box", &"patch_rows"]
## A billow field's shader that declares every shared uniform but the patch's.
const SHARED_SHADER := """shader_type spatial;
render_mode unshaded;
#include "res://assets/climate/common/climate_place.gdshaderinc"
#include "res://assets/climate/common/billow.gdshaderinc"
void fragment() {
	ALBEDO = vec3(run_time + total + phase_times.x + curve(0, 0, run_time) + ground_at(vec2(0.0)) + shore_angle
		+ sea_level) * climate_lit(vec3(1.0), vec3(0.0, 1.0, 0.0), 0.0);
}
"""
const SHARED_AT := 1.75 # s: the probe's Strength is half way up, so a tint dims the light
const BEFORE_GONE := 2.5 # s: the probe dissipates from 2 to 3 s
const SPAWN := "ClimateSpawn1"
const ZONE_BOX := Vector4(-18.0, -18.0, 1.0, 36.0) # the zone's grid: min x, min z, step, columns
const ZONE_ROWS := 36.0
## The patch's grid, in the shore frame: 35 m inland to 115 m out and 50 m to each side, in 1.25 m cells.
const PATCH_BOX := Vector4(-35.0, -50.0, 1.25, 120.0)
const PATCH_ROWS := 80.0
const BOTTOMLESS := -1000.0 # m: the sea's level with no sea
const PREVIEW_SUN := Vector3(0.5, 0.75, 0.4) # toward the sun, unnormalised, where the preview's Adam has it
const OCHRE := Vector3(0xd9 / 255.0, 0xa9 / 255.0, 0x68 / 255.0)
const CREAM := Vector3(0xf6 / 255.0, 0xe6 / 255.0, 0xc0 / 255.0)
## SandstormLook.Haze as its field's uniforms, with the probe's near fade.
const HAZE := {
	&"life": 2.3, &"slots": 60.0, &"accept_scale": 26.0 * 2.3 / 60.0, &"rate_curve": 1, &"spawn": 0, &"reach": 14.0,
	&"along": 0.0, &"height": Vector2(0.6, 8.6), &"velocity_x": Vector2(3.0, 6.0), &"velocity_y": Vector2(0.4, 0.4),
	&"velocity_z": Vector2(-1.5, 1.5), &"gravity": 0.0, &"size0": 3.6, &"size1": 6.8, &"colour0": OCHRE,
	&"colour1": OCHRE, &"alpha": 0.2, &"shape": 1, &"facing": 0, &"streak_scale": 0.05, &"width": 0.05,
	&"fade_in": 3.0, &"fade_out": 2.0, &"spin": 0.0, &"near_fade": 0.25,
}
## SandstormLook.Grit, drawn additive, as its field's uniforms.
const SPARKS := {
	&"life": 0.6, &"slots": 78.0, &"accept_scale": 1.0, &"rate_curve": 1, &"spawn": 0, &"reach": 14.0,
	&"along": 0.0, &"height": Vector2(0.2, 5.2), &"velocity_x": Vector2(12.0, 18.0), &"velocity_y": Vector2(-1.0, 1.0),
	&"velocity_z": Vector2(-2.5, 2.5), &"gravity": 0.0, &"size0": 0.3, &"size1": 0.3, &"colour0": CREAM,
	&"colour1": CREAM, &"alpha": 0.7, &"shape": 0, &"facing": 2, &"streak_scale": 0.045, &"width": 0.05,
	&"fade_in": 8.0, &"fade_out": 3.0, &"spin": 0.0, &"near_fade": 0.0,
}


func _initialize() -> void:
	begin()
	await run(test_slots_match_the_rule)
	await run(test_zero_uniforms_draw_nothing)
	await run(test_no_climate_shader_divides_by_a_bare_uniform)
	await run(test_billows_face_the_sun)
	await run(test_no_climate_shader_reads_time_or_depth)
	await run(test_a_billow_field_lays_the_previews_icosahedron)
	await run(test_a_warning_disc_lays_the_previews_disc)
	await run(test_a_water_patch_lays_the_shore_grid)
	await run(test_a_sprite_field_sends_its_emitter)
	await run(test_shared_uniforms_reach_the_fields)
	await run(test_a_read_patch_is_sent)
	await run(test_with_no_surface_the_light_is_the_previews)
	await run(test_a_gone_run_sends_nothing)
	finish(TESTS)


## The probe draws a 512-slot field one pixel a slot with the sandstorm's own curves, a 256 × 2 texture of half
## floats. At 15, 31 and 32.9 s the slots drawn alive are those a port of the rule finds alive, from the curve table
## read back; at 15 s there are at least FEWEST_ALIVE. Sampled every half life from 12 s, the frames show 64 ± 24
## births (slot, cycle) from 12 to 20 s: 8 a second.
func test_slots_match_the_rule() -> void:
	var storm: Node3D = load(EFFECT % ["sandstorm", "sandstorm"]).instantiate()
	storm.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(storm)
	await process_frame # the root enters the tree after _initialize() starts: Play() does nothing outside it
	storm.Play()
	var curves: Texture2D = storm.RunCurves()
	var table: Image = curves.get_image() if curves else null
	var material := material_of_file(SLOT_PROBE, {&"curves": curves, &"total": 33.0, &"life": SLOT_LIFE,
			&"slots": float(SLOTS), &"accept_scale": SLOT_ACCEPT, &"rate_row": 0, &"rate_channel": STRENGTH})
	var view := new_view(Vector2i(SLOTS, 1), [Camera3D.new(), laid_field(SPRITE_FIELD, SLOTS, material)])
	var ok := table != null and table.get_format() == Image.FORMAT_RGBAH and table.get_size() == Vector2i(256, 2)
	var seen := ["the curves %s" % ("are 256 × 2 half floats" if ok else "are not 256 × 2 half floats")]
	for t: float in SLOT_TIMES:
		material.set_shader_parameter(&"run_time", t)
		var drawn := alive_slots(await shot_of(view))
		var rule: Array = rule_alive(table, t) if table else []
		ok = ok and drawn == rule and (t != SLOT_TIMES[0] or rule.size() >= FEWEST_ALIVE)
		seen.append("%.1f s: %d drawn alive, %d by the rule%s" % [t, drawn.size(), rule.size(),
				"" if drawn == rule else " (drawn %s, rule %s)" % [drawn, rule]])
	var births := {}
	var t := BIRTHS.x
	while table and t < BIRTHS.y + SLOT_LIFE:
		material.set_shader_parameter(&"run_time", t)
		for slot: int in alive_slots(await shot_of(view)):
			var offset := slot_offset(slot)
			var cycle := floori((t - offset) / SLOT_LIFE)
			var birth := offset + cycle * SLOT_LIFE
			if birth >= BIRTHS.x and birth < BIRTHS.y:
				births[Vector2i(slot, cycle)] = true
		t += SLOT_LIFE / 2.0
	ok = ok and absi(births.size() - BIRTHS_WANTED) <= BIRTHS_SPREAD
	seen.append("%d births from %.0f to %.0f s" % [births.size(), BIRTHS.x, BIRTHS.y])
	check(ok, "test_slots_match_the_rule", "; ".join(seen))
	view.free()
	storm.free()


## Each shader under res://assets/climate/ but the palm's, drawn on its real mesh with the zeros the editor sends,
## leaves the grey behind it as it was and logs nothing. Guard: the same node with valid uniforms changes at least
## CHANGED_SHARE of the pixels.
func test_zero_uniforms_draw_nothing() -> void:
	var shaders := shader_files(CLIMATE_SHADERS).filter(func(path: String) -> bool:
		return path.ends_with(".gdshader") and not NOT_DRAWN_ON_ZEROS.has(path.get_file()))
	var ok := not shaders.is_empty()
	var seen := []
	for path: String in shaders:
		var material := material_of_file(path, {})
		var node := real_node(path, material)
		if node == null:
			ok = false
			seen.append("%s: no mesh known to draw it on (add it to real_node)" % path.get_file())
			continue
		var camera := Camera3D.new()
		var view := new_view(ZERO_VIEW, [camera, node])
		camera.look_at_from_position(ZERO_EYE, ZERO_TARGET)
		node.visible = false
		var grey := await shot_of(view)
		node.visible = true
		var zero := await shot_of(view)
		var declared := declared_uniforms(material.shader)
		var valid := valid_uniforms(path)
		for key: StringName in valid:
			if declared.has(key):
				material.set_shader_parameter(key, valid[key])
		var changed := changed_share(grey, await shot_of(view))
		var untouched := same_frame(grey, zero)
		ok = ok and untouched and changed >= CHANGED_SHARE
		seen.append("%s: zeros leave the grey %s, valid uniforms change %.1f %% of it" % [path.get_file(),
				"untouched" if untouched else "changed", changed * 100.0])
		view.free()
	check(ok, "test_zero_uniforms_draw_nothing", "; ".join(seen))


## No climate shader divides by a bare uniform: the editor sends zeros, so each divisor of a uniform is floored (with
## max()). A picture cannot tell: a NaN or infinite coordinate reads the curve's edge texel on GL and on ANGLE, and a
## zero size draws nothing anyway, so a lookup with its floor removed draws what it drew. The scan reads the code, with
## its comments cut. Guards: it finds at least MOST_UNIFORMS uniforms, and it flags a divisor planted in a line.
func test_no_climate_shader_divides_by_a_bare_uniform() -> void:
	var files := shader_files(CLIMATE_SHADERS)
	var texts := files.map(code_of)
	var declaration := RegEx.create_from_string("uniform\\s+\\w+\\s+(\\w+)")
	var names := []
	for text: String in texts:
		for found in declaration.search_all(text):
			names.append(found.get_string(1))
	var bare := []
	for i in files.size():
		for divisor in bare_divisors(texts[i], names):
			bare.append("%s: / %s" % [files[i].get_file(), divisor])
	var planted := bare_divisors("float u = t / total;\nfloat v = t / max(total, 1e-3);", names)
	check(bare.is_empty() and names.size() >= MOST_UNIFORMS and planted == ["total"],
			"test_no_climate_shader_divides_by_a_bare_uniform", "%d files, %d uniforms; bare divisors %s; the planted one is found as %s" % [
			files.size(), names.size(), bare, planted])


## One billow at yaw 0, lit by the sun overhead with ambient 0.52, light 1 and no emissive share: each face seen,
## from in front and from behind, reads grey_f·(0.52 + 0.48·max(n_f·up, 0)) within 2/255 on every pixel inside it,
## where grey_f = 0.9 + 0.1·hash(f). The faces the brief names are among those seen, and their values are the brief's.
func test_billows_face_the_sun() -> void:
	var material := material_of_file(BILLOW_PROBE, {&"sun_dir": Vector3.UP, &"ambient": BILLOW_AMBIENT,
			&"light": 1.0})
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	var view := new_view(BILLOW_VIEW, [camera, laid_field(BILLOW_FIELD, 1, material)])
	var read := {} # face → the values of the pixels inside it
	for side: float in BILLOW_SIDES:
		var elevation := deg_to_rad(BILLOW_ELEVATION)
		camera.look_at_from_position(Vector3(0.0, sin(elevation), side * cos(elevation)) * 5.0, Vector3.ZERO)
		material.set_shader_parameter(&"face_ids", true)
		var ids := await shot_of(view)
		material.set_shader_parameter(&"face_ids", false)
		var lit := await shot_of(view)
		for y in range(1, ids.get_height() - 1):
			for x in range(1, ids.get_width() - 1):
				var face := face_inside(ids, x, y)
				if face >= 0:
					var colour := lit.get_pixel(x, y)
					read[face] = read.get(face, []) + [colour.r, colour.g, colour.b]
	var ok := not read.is_empty()
	var seen := []
	for face: int in read:
		var wanted := billow_light(face)
		var worst := 0.0
		for value: float in read[face]:
			worst = maxf(worst, absf(value - wanted))
		ok = ok and worst <= GREY_TOLERANCE
		if worst > GREY_TOLERANCE or NAMED_FACES.has(face):
			seen.append("face %d reads %.6f off %.6f" % [face, worst, wanted])
	for face: int in NAMED_FACES:
		ok = ok and read.has(face) and absf(billow_light(face) - NAMED_FACES[face]) <= 1e-6
		if not read.has(face):
			seen.append("face %d not seen" % face)
	check(ok, "test_billows_face_the_sun", "%d faces seen; %s" % [read.size(), "; ".join(seen)])
	view.free()


## No file under res://assets/climate/ reads TIME or a depth texture: the effects move only by run_time, and a depth
## read costs ANGLE a copy of the depth buffer each frame. Of the sea's files only sea_look.gdshaderinc reads TIME, for
## its own waves. Guard: the scan finds at least the kit's eight files.
func test_no_climate_shader_reads_time_or_depth() -> void:
	var time := RegEx.create_from_string("\\bTIME\\b")
	var climate := shader_files(CLIMATE_SHADERS)
	var reading_time := climate.filter(func(path: String) -> bool: return time.search(text_of(path)) != null)
	var reading_depth := climate.filter(func(path: String) -> bool:
		return text_of(path).contains("hint_depth_texture"))
	var sea_time := shader_files(SEA_SHADERS).filter(func(path: String) -> bool:
		return time.search(text_of(path)) != null).map(func(path: String) -> String: return path.get_file())
	check(climate.size() >= 8 and reading_time.is_empty() and reading_depth.is_empty()
			and sea_time == ["sea_look.gdshaderinc"], "test_no_climate_shader_reads_time_or_depth",
			"%d climate files; reading TIME %s, a depth texture %s; of the sea's, reading TIME %s"
			% [climate.size(), reading_time, reading_depth, sea_time])


## A billow field of 3 lays three instances at the identity, bounds them by its box and casts no shadow. Its mesh is
## the preview's icosahedron, not indexed: 20 faces of 3 corners in the preview's order, each face's last two corners
## swapped so that Godot's clockwise front faces look out, with its outward normal on all three and the grey
## 0.9 + 0.1·hash(f).
func test_a_billow_field_lays_the_previews_icosahedron() -> void:
	var field: MultiMeshInstance3D = load(BILLOW_FIELD).new()
	field.Configure(3, FIELD_BOX)
	var laid := laid_as_asked(field, 3)
	var arrays := field.multimesh.mesh.surface_get_arrays(0) if field.multimesh and field.multimesh.mesh else []
	var ok := laid.is_empty() and arrays.size() == Mesh.ARRAY_MAX and arrays[Mesh.ARRAY_INDEX] == null
	var seen := [laid if laid else "laid as asked"]
	if ok:
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var preview := icosahedron_corners()
		var wrong := []
		for face in ICOSAHEDRON_FACES.size():
			var indices: Array = ICOSAHEDRON_FACES[face]
			var order := [indices[0], indices[2], indices[1]]
			var normal := face_normal(face)
			var grey := 0.9 + 0.1 * preview_hash(face)
			for k in 3:
				var at := face * 3 + k
				if corners.size() <= at or not corners[at].is_equal_approx(preview[order[k]]) \
						or normals[at].distance_to(normal) > 1e-3 or absf(colours[at].r - grey) > 1.0 / 255.0 \
						or colours[at].r != colours[at].g or colours[at].r != colours[at].b:
					wrong.append(face)
					break
		ok = corners.size() == 60 and wrong.is_empty()
		seen.append("%d corners; faces off the preview's: %s" % [corners.size(), wrong])
	check(ok, "test_a_billow_field_lays_the_previews_icosahedron", "; ".join(seen))
	field.free()


## A WarningDisc, once ready, lays the preview's disc: a mesh not indexed, of DISC_CORNERS corners, three a triangle.
## Each triangle of the rim, whose corners all lie RIM_FROM m or more from the centre, has alpha exactly 1 on its three
## corners; every other triangle has alpha exactly 0 on its three, the fill's outer corners at RIM_FROM among them. It
## draws with warning_disc.gdshader at priority DISC_PRIORITY and casts no shadow.
func test_a_warning_disc_lays_the_previews_disc() -> void:
	var disc: MeshInstance3D = load(WARNING_DISC).new()
	root.add_child(disc) # its _Ready builds the mesh and the material
	var arrays := disc.mesh.surface_get_arrays(0) if disc.mesh else []
	var ok := arrays.size() == Mesh.ARRAY_MAX and arrays[Mesh.ARRAY_INDEX] == null \
			and arrays[Mesh.ARRAY_COLOR] != null
	var seen := []
	if ok:
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var rim := 0 # the rim's corners at alpha 1
		var off := 0 # corners whose alpha is not their triangle's
		for first in range(0, corners.size(), 3):
			var nearest := INF
			for k in 3:
				nearest = minf(nearest, Vector2(corners[first + k].x, corners[first + k].z).length())
			var alpha := 1.0 if nearest >= RIM_FROM - 0.01 else 0.0 # a centimetre for the corners' rounding
			for k in 3:
				if colours[first + k].a != alpha:
					off += 1
				elif alpha == 1.0:
					rim += 1
		ok = corners.size() == DISC_CORNERS and rim == RIM_CORNERS and off == 0
		seen.append("%d corners, %d of the rim's at alpha 1, %d off their triangle's alpha" % [corners.size(), rim,
				off])
	else:
		seen.append("no mesh, an indexed one or one without colours")
	var material := disc.material_override as ShaderMaterial
	var drawn_by: String = material.shader.resource_path.get_file() if material and material.shader else "nothing"
	var priority := material.render_priority if material else -1
	ok = ok and drawn_by == DISC_SHADER and priority == DISC_PRIORITY \
			and disc.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seen.append("drawn by %s at priority %d, shadow casting %d" % [drawn_by, priority, disc.cast_shadow])
	check(ok, "test_a_warning_disc_lays_the_previews_disc", "; ".join(seen))
	disc.free()


## A WaterPatch laid over SHORE_FOOTPRINT, turned by SHORE_TURN, stands turned by it about the root's +Y, so that its
## model frame is the shore frame, and keeps the footprint for the sea's cut. Its mesh is a flat grid in that frame
## from SKIRT m outside the footprint on every side, its lines spaced as wrong_gaps() checks. Its box holds the grid
## from WATER_REACH.x to WATER_REACH.y m about the sea. Once ready it draws with water_patch.gdshader at priority
## PATCH_PRIORITY and casts no shadow.
func test_a_water_patch_lays_the_shore_grid() -> void:
	var patch: MeshInstance3D = load(WATER_PATCH).new()
	patch.Lay(SHORE_FOOTPRINT, SHORE_TURN, SHORE_LEVEL)
	root.add_child(patch) # its _Ready makes the material
	var corners: PackedVector3Array = patch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if patch.mesh \
			else PackedVector3Array()
	var laid := SHORE_FOOTPRINT.grow(SKIRT)
	var xs := grid_lines(corners, 0)
	var zs := grid_lines(corners, 2)
	var off := wrong_gaps(xs, laid.position.x, laid.end.x) + wrong_gaps(zs, laid.position.y, laid.end.y)
	var flat := Array(corners).all(func(corner: Vector3) -> bool: return corner.y == 0.0)
	var box := AABB(Vector3(laid.position.x, SHORE_LEVEL + WATER_REACH.x, laid.position.y),
			Vector3(laid.size.x, WATER_REACH.y - WATER_REACH.x, laid.size.y))
	var material := patch.material_override as ShaderMaterial
	var drawn_by: String = material.shader.resource_path.get_file() if material and material.shader else "nothing"
	var priority := material.render_priority if material else -1
	var ok: bool = (not corners.is_empty() and corners.size() == xs.size() * zs.size() and flat and off.is_empty()
			and patch.basis.is_equal_approx(Basis(Vector3.UP, SHORE_TURN)) and patch.Footprint == SHORE_FOOTPRINT
			and patch.custom_aabb.is_equal_approx(box) and drawn_by == PATCH_SHADER and priority == PATCH_PRIORITY
			and patch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(ok, "test_a_water_patch_lays_the_shore_grid",
			("%d corners on %d × %d lines, %s; lines off: %s; basis %s, footprint %s, box %s; drawn by %s at priority %d,"
			+ " shadow casting %d") % [corners.size(), xs.size(), zs.size(), "flat" if flat else "not flat", off,
			patch.basis, patch.Footprint, patch.custom_aabb, drawn_by, priority, patch.cast_shadow])
	patch.free()


## Configure gives a sprite field one instance a slot of its emitter, laid as asked, and a material of its own in its
## MaterialOverride: sprite_mix at priority 5, or sprite_add at priority 6 for an additive emitter. The material holds
## each emitter value as its uniform, accept_scale and slots among them, and the run lists each of those keys as set
## on the field's material; the field's shader declares every one.
func test_a_sprite_field_sends_its_emitter() -> void:
	var probe := new_field_probe(["Haze", "Sparks"])
	root.add_child(probe)
	probe.Play()
	var sent: Array = probe.SentUniforms()
	var ok := true
	var seen := []
	for name: String in ["Haze", "Sparks"]:
		var field: MultiMeshInstance3D = probe.get_node(name)
		var wanted: Dictionary = HAZE if name == "Haze" else SPARKS
		var laid := laid_as_asked(field, int(wanted[&"slots"]))
		var material := field.material_override as ShaderMaterial
		var shader := SPRITE_MIX if name == "Haze" else SPRITE_ADD
		var priority := 5 if name == "Haze" else 6
		var drawn_by := material.shader.resource_path if material and material.shader else "nothing"
		var declared := declared_uniforms(material.shader) if material and material.shader else []
		var wrong := []
		for key: StringName in wanted:
			var held: Variant = material.get_shader_parameter(key) if material else null
			if not same_value(held, wanted[key]) or not declared.has(key) \
					or not sent.has([key, field, "material"]):
				wrong.append("%s %s" % [key, held])
		var right := laid.is_empty() and drawn_by == shader and material.render_priority == priority \
				and wrong.is_empty()
		ok = ok and right
		seen.append("%s: %s, drawn by %s at priority %d%s" % [name, laid if laid else "laid as asked",
				drawn_by.get_file(), material.render_priority if material else -1,
				"" if wrong.is_empty() else ", off or not listed: %s" % ", ".join(wrong)])
	check(ok, "test_a_sprite_field_sends_its_emitter", "; ".join(seen))
	probe.free()


## On Adam at ClimateSpawn1, one step from Play() to 1.75 s: each place key reached the three fields' materials (found
## in their MaterialOverride) and each light key the billows' alone; no patch key was sent, since no patch was read. The
## billows hold the run's values: its curves (the same texture on every field), total, phase lengths and run time; the
## zone's grid, the shore angle and no sea; the direction toward the Sun in the probe's frame, the sandstorm's ambient,
## and the tint's light of this frame, which dims the Sun by the same factor (guard: it is below 1).
func test_shared_uniforms_reach_the_fields() -> void:
	var surface := await new_surface("adam")
	var probe := new_field_probe(["Haze", "Sparks", "Billows"])
	probe.position = surface.to_local(surface.get_node(SPAWNS + SPAWN).global_position)
	surface.add_child(probe)
	var sun: DirectionalLight3D = surface.get_node("Sun")
	var energy := sun.light_energy
	probe.Play()
	probe.Advance(SHARED_AT) # one step: a light sent before the tint's update would still be Play()'s, 1
	var reached := reached_counts(probe.SentUniforms())
	var wrong_counts := []
	for key: StringName in PLACE_KEYS + LIGHT_KEYS + PATCH_KEYS:
		var materials := 3 if PLACE_KEYS.has(key) else 1 if LIGHT_KEYS.has(key) else -1
		if reached.get(key, -1) != materials:
			wrong_counts.append("%s %d" % [key, reached.get(key, -1)])
	var billows: ShaderMaterial = probe.get_node("Billows").material_override
	var curves: Texture2D = probe.RunCurves()
	var toward_sun: Vector3 = (probe.global_basis.inverse() * sun.global_basis.z).normalized()
	var light: Variant = billows.get_shader_parameter(&"light")
	var zone: Texture2D = billows.get_shader_parameter(&"zone_heights")
	var wanted := {&"run_time": probe.RunTime, &"total": 3.0, &"phase_times": Vector3.ONE,
			&"zone_box": ZONE_BOX, &"zone_rows": ZONE_ROWS, &"shore_angle": probe.ReadingShoreAngle(),
			&"sea_level": BOTTOMLESS, &"sun_dir": toward_sun, &"ambient": 0.52}
	var wrong_values := []
	for key: StringName in wanted:
		if not same_value(billows.get_shader_parameter(key), wanted[key]):
			wrong_values.append("%s %s, not %s" % [key, billows.get_shader_parameter(key), wanted[key]])
	var same_curves := curves != null and ["Haze", "Sparks", "Billows"].all(func(name: String) -> bool:
		return (probe.get_node(name).material_override as ShaderMaterial).get_shader_parameter(&"curves") == curves)
	var zone_ok := zone != null and zone.get_size() == Vector2(36.0, 36.0)
	var dimmed: bool = light is float and light < 0.999 and absf(light - sun.light_energy / energy) <= 1e-5
	check(wrong_counts.is_empty() and wrong_values.is_empty() and same_curves and zone_ok and dimmed
			and toward_sun.y > 0.5, "test_shared_uniforms_reach_the_fields",
			"counts off: %s; values off: %s; one curve texture on every field %s; zone heights %s; light %s, the Sun at %.4f of its energy; toward the Sun %s"
			% [wrong_counts, wrong_values, same_curves, zone.get_size() if zone else "none", light,
			sun.light_energy / energy, toward_sun])
	surface.free()


## A run that read its place's patch, as the wave's does, sends the patch's grid once too: on Adam at ClimateSpawn1 the
## billows hold its heights (120 × 80 texels), its box and its rows.
func test_a_read_patch_is_sent() -> void:
	var surface := await new_surface("adam")
	var probe := new_field_probe(["Billows"])
	probe.ReadsPatch = true
	probe.position = surface.to_local(surface.get_node(SPAWNS + SPAWN).global_position)
	surface.add_child(probe)
	run_to(probe, SHARED_AT)
	var reached := reached_counts(probe.SentUniforms())
	var billows: ShaderMaterial = probe.get_node("Billows").material_override
	var heights: Texture2D = billows.get_shader_parameter(&"patch_heights")
	var held := [billows.get_shader_parameter(&"patch_box"), billows.get_shader_parameter(&"patch_rows")]
	var counts := PATCH_KEYS.map(func(key: StringName) -> int: return reached.get(key, -1))
	check(counts == [1, 1, 1] and heights != null and heights.get_size() == Vector2(120.0, 80.0)
			and same_value(held[0], PATCH_BOX) and same_value(held[1], PATCH_ROWS), "test_a_read_patch_is_sent",
			"%s reached %s materials; heights %s, box and rows %s" % [PATCH_KEYS, counts,
			heights.get_size() if heights else "none", held])
	surface.free()


## With no surface there is no Sun, no tint and no sea: the billows take the preview's sun, normalize(0.5, 0.75, 0.4),
## a light of 1, a bottomless sea and a shore angle of 0.
func test_with_no_surface_the_light_is_the_previews() -> void:
	var probe := new_field_probe(["Billows"])
	root.add_child(probe)
	run_to(probe, SHARED_AT)
	var billows: ShaderMaterial = probe.get_node("Billows").material_override
	var held := [billows.get_shader_parameter(&"sun_dir"), billows.get_shader_parameter(&"light"),
			billows.get_shader_parameter(&"sea_level"), billows.get_shader_parameter(&"shore_angle")]
	var wanted := [PREVIEW_SUN.normalized(), 1.0, BOTTOMLESS, 0.0]
	var ok := range(held.size()).all(func(i: int) -> bool: return same_value(held[i], wanted[i]))
	check(ok, "test_with_no_surface_the_light_is_the_previews",
			"sun_dir, light, sea_level and shore_angle hold %s, wanted %s" % [held, wanted])
	probe.free()


## From Gone on a run sends nothing and draws no frame: the step that crosses into Gone still says Gone and Finished,
## but leaves run_time where the last step before it put it and calls no OnFrame, and nor does any step after it.
## Guard: before Gone the run time followed the clock and frames were drawn.
func test_a_gone_run_sends_nothing() -> void:
	var probe := new_field_probe(["Billows"])
	root.add_child(probe)
	run_to(probe, BEFORE_GONE)
	var billows: ShaderMaterial = probe.get_node("Billows").material_override
	var time_before: float = probe.RunTime
	var before := [probe.Frames, billows.get_shader_parameter(&"run_time")]
	var heard := listen(probe)
	probe.Advance(10.0)
	var crossing := [probe.Frames, billows.get_shader_parameter(&"run_time")]
	var heard_crossing := heard.duplicate()
	probe.Advance(1.0)
	var after := [probe.Frames, billows.get_shader_parameter(&"run_time")]
	check(before[0] > 0 and before[1] == time_before and crossing == before and after == before
			and heard_crossing == [["Gone", 0.0], ["Finished"]] and heard == heard_crossing,
			"test_a_gone_run_sends_nothing",
			"[frames, run_time] at %.1f s %s, after the step into Gone %s, a step later %s; heard %s, then %s"
			% [BEFORE_GONE, before, crossing, after, heard_crossing, heard])
	probe.free()


## A ClimateFieldProbe, disabled so that only Advance() moves it, holding the fields named: "Haze" and "Sparks" are
## sprite fields; "Billows" is a billow field drawn by SHARED_SHADER.
func new_field_probe(names: Array) -> Node3D:
	var probe: Node3D = load(FIELD_PROBE).new()
	probe.process_mode = Node.PROCESS_MODE_DISABLED
	for name: String in names:
		var field: MultiMeshInstance3D = load(BILLOW_FIELD if name == "Billows" else SPRITE_FIELD).new()
		field.name = name
		if name == "Billows":
			var shader := Shader.new()
			shader.code = SHARED_SHADER
			var material := ShaderMaterial.new()
			material.shader = shader
			field.material_override = material
		probe.add_child(field)
	return probe


## A field of the script's, laid with `count` instances in FIELD_BOX and drawn by the material.
func laid_field(script: String, count: int, material: ShaderMaterial) -> MultiMeshInstance3D:
	var field: MultiMeshInstance3D = load(script).new()
	field.Lay(count, FIELD_BOX)
	field.material_override = material
	return field


## The node a climate shader is drawn on in its effect, with FIELD_INSTANCES instances for a field, drawn by the
## material; null for a shader this test does not know yet. A shader that includes billow.gdshaderinc is a billow
## field's. A task that adds a shader drawn on another mesh (the warning disc, the water patch, the ash blanket, the
## cyclone's shaft, the lava) adds it here.
func real_node(path: String, material: ShaderMaterial) -> GeometryInstance3D:
	if SPRITE_SHADERS.has(path.get_file()):
		return laid_field(SPRITE_FIELD, FIELD_INSTANCES, material)
	if text_of(path).contains("billow.gdshaderinc"):
		return laid_field(BILLOW_FIELD, FIELD_INSTANCES, material)
	if path.get_file() == DISC_SHADER:
		var disc: MeshInstance3D = load(WARNING_DISC).new()
		# A WarningDisc makes its own material when it is ready: the test's takes its place then.
		disc.ready.connect(func() -> void: disc.material_override = material, CONNECT_ONE_SHOT)
		return disc
	if path.get_file() == PATCH_SHADER:
		var patch: MeshInstance3D = load(WATER_PATCH).new()
		patch.Lay(PATCH_FOOTPRINT, 0.0, 0.0)
		# A WaterPatch, too, makes its own material when it is ready.
		patch.ready.connect(func() -> void: patch.material_override = material, CONNECT_ONE_SHOT)
		return patch
	if path.get_file() == BLANKET_SHADER:
		var blanket: MeshInstance3D = load(ASH_BLANKET).new()
		# An AshBlanket, too, makes its own material when it is ready.
		blanket.ready.connect(func() -> void: blanket.material_override = material, CONNECT_ONE_SHOT)
		return blanket
	if path.get_file() == SHAFT_SHADER:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = SHAFT_RADIUS
		cylinder.bottom_radius = SHAFT_RADIUS
		cylinder.height = 1.0
		cylinder.cap_top = false
		cylinder.cap_bottom = false
		var shaft := MeshInstance3D.new()
		shaft.mesh = cylinder
		shaft.material_override = material
		shaft.extra_cull_margin = 16384.0 # the shader stretches it up to the deck
		return shaft
	if LAVA_SHADERS.has(path.get_file()):
		return lava_strip(material)
	return null


## A straight lava strip in LavaRibbon.Lay's vertex layout, drawn by the material. Its NORMAL, the way the shader widens
## it, points up rather than across the ground, so that the strip stands facing the zero test's camera and its width
## shows: laid flat it would cover about 1 % of the frame, the guard's floor.
func lava_strip(material: ShaderMaterial) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in LAVA_POINTS:
		var share := float(i) / (LAVA_POINTS - 1)
		for side: float in [-1.0, 1.0]:
			vertices.append(Vector3((share - 0.5) * LAVA_LENGTH, ZERO_TARGET.y, 0.0))
			normals.append(Vector3.UP)
			uvs.append(Vector2(share, side))
	for i in LAVA_POINTS - 1:
		var a := 2 * i
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var strip := MeshInstance3D.new()
	strip.mesh = mesh
	strip.custom_aabb = FIELD_BOX
	strip.material_override = material
	return strip


## The uniforms the shader at path draws something with: SHARED_VALID, white curves (UNCLEARED for the disc and the
## wall, the deck and the blanket), and SPRITE_VALID for a sprite field, the wall's table for the wall, PATCH_VALID for
## the water, the deck's table for the deck or LAVA_VALID for the lava. A task whose shader needs more adds them here.
func valid_uniforms(path: String) -> Dictionary:
	var curves := Image.create_empty(4, 2, false, Image.FORMAT_RGBAH)
	curves.fill(UNCLEARED if UNCLEARED_SHADERS.has(path.get_file()) else Color.WHITE)
	var valid := SHARED_VALID.duplicate()
	valid[&"curves"] = ImageTexture.create_from_image(curves)
	if SPRITE_SHADERS.has(path.get_file()):
		valid.merge(SPRITE_VALID)
	if path.get_file() == PATCH_SHADER:
		valid.merge(PATCH_VALID)
	if path.get_file() == WALL_SHADER:
		var angles := PackedVector4Array()
		var looks := PackedVector4Array()
		for i in WALL_BILLOWS:
			angles.append(Vector4(TAU * i / WALL_BILLOWS, 15.0, 5.0, 3.0)) # angle, radius, height, size
			looks.append(Vector4(0.0, 0.0, 0.0, 0.5)) # phase, across, delay, shade
		valid[&"wall_a"] = angles
		valid[&"wall_b"] = looks
	if path.get_file() == DECK_SHADER:
		var placed := PackedVector4Array()
		var looks := PackedVector4Array()
		for i in DECK_CLOUDS:
			placed.append(Vector4(TAU * i / DECK_CLOUDS, 4.0, DECK_DROP, 2.0)) # angle, radius, height offset, size
			looks.append(Vector4(0.0, 0.6, 0.5, 0.0)) # s, flattening, shade, phase
		valid[&"deck_a"] = placed
		valid[&"deck_b"] = looks
	if LAVA_SHADERS.has(path.get_file()):
		valid.merge(LAVA_VALID)
	return valid


## What is wrong with how the field was laid, or "" when it holds `count` instances at the identity in FIELD_BOX and
## casts no shadow.
func laid_as_asked(field: MultiMeshInstance3D, count: int) -> String:
	var multimesh := field.multimesh
	if multimesh == null:
		return "no MultiMesh"
	var moved := range(multimesh.instance_count).filter(func(i: int) -> bool:
		return multimesh.get_instance_transform(i) != Transform3D.IDENTITY)
	if multimesh.instance_count != count or not moved.is_empty() or multimesh.custom_aabb != FIELD_BOX \
			or field.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return "%d instances (%d moved), box %s, shadow casting %d" % [multimesh.instance_count, moved.size(),
				multimesh.custom_aabb, field.cast_shadow]
	return ""


## The distinct values of the corners' coordinate `axis` (0 for x, 2 for z), to the millimetre, in order: a grid's lines.
func grid_lines(corners: PackedVector3Array, axis: int) -> Array:
	var lines := {}
	for corner in corners:
		lines[snappedf(corner[axis], 0.001)] = true
	var sorted := lines.keys()
	sorted.sort()
	return sorted


## What is off with grid lines laid from `from` to `to` m, or [] when the first and the last lie there, a line lies at
## each of ±FINE_REACH between them, and each gap is at most its spacing and more than SPLIT_SHARE of it: FINE within
## FINE_REACH of the root, COARSE beyond.
func wrong_gaps(lines: Array, from: float, to: float) -> Array:
	if lines.is_empty():
		return ["no lines"]
	var wrong := []
	if not is_equal_approx(lines.front(), from) or not is_equal_approx(lines.back(), to):
		wrong.append("from %.3f to %.3f, not %.1f to %.1f" % [lines.front(), lines.back(), from, to])
	for reach: float in [-FINE_REACH, FINE_REACH]:
		if from < reach and reach < to and not lines.any(func(line: float) -> bool: return is_equal_approx(line, reach)):
			wrong.append("no line at %.1f" % reach)
	for i in range(1, lines.size()):
		var gap: float = lines[i] - lines[i - 1]
		var spacing := FINE if absf((lines[i] + lines[i - 1]) / 2.0) < FINE_REACH else COARSE
		if gap > spacing + 1e-3 or gap <= SPLIT_SHARE * spacing:
			wrong.append("%.3f to %.3f" % [lines[i - 1], lines[i]])
	return wrong


## The file's text with its // comments cut.
func code_of(path: String) -> String:
	var kept := []
	for line in text_of(path).split("\n"):
		kept.append(line.split("//")[0])
	return "\n".join(kept)


## The names among `names` that `text` divides by or takes a modulus of, with nothing around them: `/ total` or
## `% slots`, with or without a member (`/ box.z`), not `/ max(total, 1e-3)`.
func bare_divisors(text: String, names: Array) -> Array:
	var found := []
	for hit in RegEx.create_from_string("[/%]\\s*(\\w+)\\b").search_all(text):
		if names.has(hit.get_string(1)):
			found.append(hit.get_string(1))
	return found


func declared_uniforms(shader: Shader) -> Array:
	return shader.get_shader_uniform_list().map(func(uniform: Dictionary) -> StringName: return uniform.name)


## Each [key, materials] entry of SentUniforms() as key → materials.
func reached_counts(sent: Array) -> Dictionary:
	var counts := {}
	for entry: Array in sent:
		if entry.size() == 2:
			counts[entry[0]] = entry[1]
	return counts


## Whether a uniform holds the value wanted: numbers within 1e-5, vectors approximately, anything else exactly.
func same_value(held: Variant, wanted: Variant) -> bool:
	if wanted is float:
		return (held is float or held is int) and absf(held - wanted) <= 1e-5
	if wanted is Vector2 or wanted is Vector3 or wanted is Vector4:
		return typeof(held) == typeof(wanted) and held.is_equal_approx(wanted)
	return typeof(held) == typeof(wanted) and held == wanted


## The slots a probe shot draws alive (white), in order.
func alive_slots(image: Image) -> Array:
	return range(image.get_width()).filter(func(x: int) -> bool: return image.get_pixel(x, 0).r8 > 127)


## The slots the rule finds alive at t, in order: slot i, offset oᵢ = (i + random(i, 0, 0)) / N × life, is in cycle
## k = floor((t − oᵢ) / life) from oᵢ on, and alive when random(i, k, 1) < Strength(birth) × accept_scale.
func rule_alive(table: Image, t: float) -> Array:
	return range(SLOTS).filter(func(slot: int) -> bool:
		var offset := slot_offset(slot)
		if t < offset:
			return false
		var cycle := floori((t - offset) / SLOT_LIFE)
		var birth := offset + cycle * SLOT_LIFE
		return climate_random(slot, cycle, 1) < curve_at(table, 0, STRENGTH, birth, 33.0) * SLOT_ACCEPT)


func slot_offset(slot: int) -> float:
	return (slot + climate_random(slot, 0, 0)) / SLOTS * SLOT_LIFE


## A row's channel of the curve table at t of a run of `total` seconds: linear between texel centres and held at the
## ends, as the shader's filtered read.
func curve_at(table: Image, row: int, channel: int, t: float, total: float) -> float:
	var x := clampf(t / total * table.get_width() - 0.5, 0.0, table.get_width() - 1.0)
	var left := floori(x)
	var right := mini(left + 1, table.get_width() - 1)
	return lerpf(table.get_pixel(left, row)[channel], table.get_pixel(right, row)[channel], x - left)


## climate_hash.gdshaderinc's climate_random, in GDScript's 64-bit ints kept to 32 bits.
func climate_random(id: int, cycle: int, salt: int) -> float:
	return (lowbias32(id ^ lowbias32(cycle ^ lowbias32(salt ^ 0x9e3779b9))) >> 8) / 16777216.0


func lowbias32(x: int) -> int:
	x ^= x >> 16
	x = times32(x, 0x7feb352d)
	x ^= x >> 15
	x = times32(x, 0x846ca68b)
	x ^= x >> 16
	return x


## a × b modulo 2^32, for a and b under 2^32, without the 64-bit product overflowing.
func times32(a: int, b: int) -> int:
	return (a * (b & 0xffff) + (((a * (b >> 16)) & 0xffff) << 16)) & 0xffffffff


## The face of the billow probe's id shot at (x, y), when every pixel round it shows the same face; else −1.
func face_inside(ids: Image, x: int, y: int) -> int:
	var face := face_at(ids, x, y)
	if face < 0:
		return -1
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if face_at(ids, x + dx, y + dy) != face:
				return -1
	return face


## The face a pixel of the id shot shows, whose red in 255ths is 100 + 5·face; −1 off the billow.
func face_at(ids: Image, x: int, y: int) -> int:
	var colour := ids.get_pixel(x, y)
	var face := (colour.r8 - 100) / 5
	if colour.g8 != 0 or colour.b8 != 0 or colour.r8 != 100 + 5 * face or face < 0 \
			or face >= ICOSAHEDRON_FACES.size():
		return -1
	return face


## What face f of a billow reads under the sun overhead: grey_f·(ambient + (1 − ambient)·max(n_f·up, 0)).
func billow_light(face: int) -> float:
	var grey := 0.9 + 0.1 * preview_hash(face)
	return grey * (BILLOW_AMBIENT + (1.0 - BILLOW_AMBIENT) * maxf(face_normal(face).y, 0.0))


## The outward unit normal of the preview's face f: its corners turn counter-clockwise seen from outside.
func face_normal(face: int) -> Vector3:
	var corners := icosahedron_corners()
	var indices: Array = ICOSAHEDRON_FACES[face]
	return (corners[indices[1]] - corners[indices[0]]).cross(corners[indices[2]] - corners[indices[0]]).normalized()


## The preview's twelve corners, on the unit sphere.
func icosahedron_corners() -> Array[Vector3]:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var corners: Array[Vector3] = []
	for corner: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1),
			Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		corners.append(corner.normalized())
	return corners


## The preview's hash(n): the fraction of sin(n·127.1 + 311.7)·43758.5453, in double precision.
func preview_hash(n: float) -> float:
	var s := sin(n * 127.1 + 311.7) * 43758.5453
	return s - floorf(s)


## The share of the pixels whose colour differs between a and b.
func changed_share(a: Image, b: Image) -> float:
	var from := a.get_data()
	var to := b.get_data()
	var changed := 0
	for i in range(0, from.size(), 4):
		if from[i] != to[i] or from[i + 1] != to[i + 1] or from[i + 2] != to[i + 2]:
			changed += 1
	return changed / (from.size() / 4.0)


func text_of(path: String) -> String:
	return FileAccess.get_file_as_string(path)
