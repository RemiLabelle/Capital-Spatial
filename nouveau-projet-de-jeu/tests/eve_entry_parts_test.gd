extends "res://tests/cutscene_harness.gd"
## Tests of the Eve entry cutscene's parts (scripts/cutscenes), each on its own, built in code or loaded from its file:
## the timing helper, the cinema overlay, the cutscene camera, the flight world with its cloud deck, sea and sky, and
## the plasma's hub with its parts (bow shock, wake, nose flare, sparks, and the hull and canopy glow, the alarm lamp
## and the ship's buffet, tested on entry_ship.tscn).
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/eve_entry_parts_test.gd
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.
## _initialize() runs the tests in the order of TESTS: a new test is its name added there and a function of that name.

const OVERLAY := "res://scripts/cutscenes/CinemaOverlay.cs"
const CAMERA := "res://scripts/cutscenes/CutsceneCamera.cs"
const WORLD := "res://scripts/cutscenes/FlightWorld.cs"
const PROBE := "res://tests/CutsceneProbe.cs"
const METER := "res://tests/GarbageMeter.cs"
const FLIGHT_WORLD := preload("res://assets/cutscenes/eve_entry/flight_world.tscn")
const PUFF_SHADER := preload("res://assets/cutscenes/eve_entry/cloud_puff.gdshader")
const PUFF_MATERIAL := preload("res://assets/cutscenes/eve_entry/cloud_puff.tres")
const OCEAN := preload("res://assets/cutscenes/eve_entry/ocean.tres")
const ENTRY_SKY := preload("res://assets/cutscenes/eve_entry/eve_entry_sky.tres")
const EVE_SKY := preload("res://assets/surface/eve_sky.tres")
const SEA_SHADER := "res://assets/surface/sea/sea.gdshader"
const PLASMA := "res://scripts/cutscenes/plasma/EntryPlasma.cs"
const PLASMA_PART := "res://scripts/cutscenes/plasma/PlasmaPart.cs"
const BOW_SHOCK := "res://scripts/cutscenes/plasma/BowShock.cs"
const TUBE := "res://scripts/cutscenes/plasma/PlasmaTubeMesh.cs"
const PLASMA_ASSETS := "res://assets/cutscenes/eve_entry/plasma/"
const BOW_SHOCK_SHADER := PLASMA_ASSETS + "bow_shock.gdshader"
const PLASMA_NEON := PLASMA_ASSETS + "plasma_neon.tres"
const WAKE := "res://scripts/cutscenes/plasma/PlasmaWake.cs"
const FLARE := "res://scripts/cutscenes/plasma/HeadFlare.cs"
const SPARKS := "res://scripts/cutscenes/plasma/PlasmaSparks.cs"
const WAKE_SHADER := PLASMA_ASSETS + "plasma_wake.gdshader"
const FLARE_SHADER := PLASMA_ASSETS + "head_flare.gdshader"
const SPARKS_SHADER := PLASMA_ASSETS + "plasma_sparks.gdshader"
const TITAN := preload("res://assets/space/titan/titan.glb")
const SHIP := "res://assets/cutscenes/eve_entry/entry_ship.tscn"
const HULL_SHADER := PLASMA_ASSETS + "hull_glow.gdshader"
const CANOPY_SHADER := PLASMA_ASSETS + "canopy_glow.gdshader"
const HULL_GLOW := "res://scripts/cutscenes/plasma/HullGlow.cs"
const CANOPY_GLOW := "res://scripts/cutscenes/plasma/CanopyGlow.cs"
const WARMUP := "res://scripts/cutscenes/CutsceneWarmup.cs"
const CLOUD_DECK := "res://scripts/cutscenes/CloudDeck.cs"
const TESTS := [
	"test_position_reads_the_timeline",
	"test_position_of_a_freed_timeline_is_zero",
	"test_overlay_idle_does_not_process",
	"test_ready_applies_what_was_set_before",
	"test_overlay_applies_every_frame_in_a_run",
	"test_bars_frame_239",
	"test_overlay_maps_values",
	"test_overlay_layers_hidden_at_zero",
	"test_overlay_clears_on_gameplay",
	"test_overlay_freed_then_state_change_is_safe",
	"test_camera_looks_at_target",
	"test_camera_roll_turns_x_to_y",
	"test_camera_follows_its_parent",
	"test_camera_shake_zero_is_exact",
	"test_camera_shake_is_a_function_of_phase",
	"test_camera_eye_on_target_looks_ahead",
	"test_camera_straight_down_is_finite",
	"test_camera_idle_does_not_process",
	"test_camera_applies_every_frame_in_a_run",
	"test_overlay_and_camera_listen_after_returning_to_the_tree",
	"test_world_places_ground",
	"test_path_pitch",
	"test_world_colliders_out_of_physics",
	"test_deck_is_deterministic",
	"test_clearing_is_clear",
	"test_lane_is_clear",
	"test_sun_side_follows_the_world",
	"test_cloud_uniforms_exist",
	"test_ocean_holds_still",
	"test_sky_matches_eve_sky",
	"test_sky_fog_and_glow",
	"test_one_sun",
	"test_plasma_uniforms_exist",
	"test_no_heat_no_shells",
	"test_shells_enclose_the_hull",
	"test_tube_rings",
	"test_wrapped_noise_counts_are_whole",
	"test_clock_reads_the_timeline",
	"test_brightness_is_the_product",
	"test_contact_light_takes_the_mid_color",
	"test_bow_shock_uniform_values",
	"test_bow_shock_rebuilds_a_new_shell",
	"test_part_follows_its_hub",
	"test_trail_amount_flare_zero_hide",
	"test_sparks_box_holds_them",
	"test_sparks_start_on_the_bow_shock",
	"test_part_uniforms_exist",
	"test_sparks_have_no_simulation",
	"test_sparks_use_real_seconds",
	"test_sparks_fade_in",
	"test_flare_keeps_the_pull",
	"test_wake_reaches_its_length",
	"test_titan_parts_found",
	"test_second_titan_unchanged",
	"test_cabin_layers",
	"test_zero_hides_the_glow",
	"test_hull_glow_reports_a_missing_name",
	"test_cabin_lights_apply_when_they_change",
	"test_lamp_blinks_in_real_seconds",
	"test_buffet_zero_is_still",
	"test_lights_stay_shown",
	"test_no_ship_physics",
	"test_warmup_gathers_every_material",
	"test_warmup_gathers_each_way_of_drawing",
	"test_draw_point_in_every_light",
	"test_no_garbage_per_frame",
	"test_no_global_state_in_code",
	"test_configuration_warnings",
]
# test_no_garbage_per_frame plays the whole opening, in seconds; the last frames it leaves out (the one that reaches the
# end, and the one before it, whose reading would still count the end's work).
const OPENING_LENGTH := 15.2
const END_FRAMES := 1.5
# test_no_global_state_in_code: what no cutscene script may call, and what no cutscene shader may read.
const CUTSCENE_SCRIPTS := "res://scripts/cutscenes"
const CUTSCENE_ASSETS := "res://assets/cutscenes"
const GLOBAL_CALLS := ["GD.Seed", "GD.Randf", "GD.Randi", "GD.RandRange", "GD.Randomize", "Random.Shared",
		"Time.Get", "DateTime", "OS.GetTicks", "Environment.TickCount", "Stopwatch"]
const GLOBAL_SHADER_NAMES := ["TIME", "SCREEN_UV", "VIEWPORT_SIZE", "hint_depth_texture"]
# test_warmup_gathers_every_material: the moments, in seconds, at which the materials drawn are read (the clouds, the
# plasma, the glows and the reveal are all on show at one of them).
const GATHER_TIMES := [1.0, 6.8, 10.5, 13.0]
const EVE_ENTRY := "res://assets/cutscenes/eve_entry/eve_entry.tscn"
# GameState's values, as GDScript passes and reads them.
const GAMEPLAY := 0
const CUTSCENE := 1
const FPS := 60 # --fixed-fps
const EPSILON := 1e-6

# test_position_reads_the_timeline's clip and where it is sought to, in seconds; how many reads its garbage is counted
# over.
const CLIP_LENGTH := 3.0
const SEEK_TO := 2.0
const READS := 100

# The overlay's rects, in the order they are drawn, and the HUD's canvas layer, which the overlay draws above.
const RECTS := ["Flash", "TopBar", "BottomBar", "Black"]
const HUD_LAYER := 10
# A tinted flash at half strength.
const FLASH := Color(0.45, 0.88, 1, 0.5)
# The run tests' ramps (make_ramp: the overlay's Fade from 0 to 1, the camera's Eye), in frames; a few more allowed
# for each to end.
const RAMP_FRAMES := 30
const SPARE_FRAMES := 5
# The bars: the picture's aspect they make, then each bar's share of the height by window, as [window, its aspect
# (width over height), the share], within SHARE_EPSILON. VIEW is the window the bars are measured in, in pixels: a
# SubViewport, since the headless window is 64×64; there each bar may be off by PX pixels.
const TARGET_ASPECT := 2.39
const BARS := [
	["16:9", 16.0 / 9.0, 0.1281],
	["16:10", 16.0 / 10.0, 0.1653],
	["4:3", 4.0 / 3.0, 0.2211],
	["21:9", 21.0 / 9.0, 0.0119],
	["32:9", 32.0 / 9.0, 0.0],
	["1x1", 1.0, 0.2908],
]
const SHARE_EPSILON := 1e-4
const ASPECT_EPSILON := 1e-5
const VIEW := Vector2i(1152, 648)
const VIEW_BAR_SHARE := 0.1281 # VIEW is 16:9
const PX := 1.0

# The camera's shots, in its parent's space, in metres: EYE looks at TARGET straight along +Z, and at OBLIQUE along
# no axis. ABOVE looks straight down at the origin, where up = Y gives no answer.
const EYE := Vector3(1, 2, 3)
const TARGET := Vector3(1, 2, 10)
const OBLIQUE := Vector3(4, 0, 10)
const ABOVE := Vector3(0, 10, 0)
# test_camera_follows_its_parent's parent: 100 m along X, turned 90° about Y.
const PARENT_AT := Vector3(100, 0, 0)
const PARENT_TURN := 90.0
# test_camera_shake_zero_is_exact's phases at Shake 0; at Shake 1, SHAKEN_PHASE must move the shot (the shake is on).
const ZERO_SHAKE_PHASES := [0.0, 3.7, 1000.0]
const SHAKEN_PHASE := 3.7
# test_camera_shake_is_a_function_of_phase: a buffeting shake read at PHASE and a hair later; the eye may move at
# most PHASE_STEP metres between the two.
const SHAKE := 0.6
const PHASE := 3.2
const NEXT_PHASE := 3.2001
const PHASE_STEP := 1e-3
const RUN_FRAMES := 5
# test_camera_applies_every_frame_in_a_run keys Eye from EYE_FROM to EYE_TO over RAMP_FRAMES frames, along X only;
# each frame's transform must be that frame's Shot() within TRANSFORM_EPSILON in every entry.
const EYE_FROM := Vector3(-3, 2.5, -8)
const EYE_TO := Vector3(3, 2.5, -8)
const TRANSFORM_EPSILON := 1e-5
# test_overlay_and_camera_listen_after_returning_to_the_tree: how many times they leave the tree and come back (twice,
# so that a return which listened twice over shows: the second leaving leaves a listener behind), and their names as
# add_overlay and add_camera give them.
const RETURNS := 2
const LISTENERS := ["Overlay", "Camera"]

# test_world_places_ground: the ship's height and the metres flown, in metres, where the island is at Distance 0 (right
# and ahead), and where they put the ground; then a dive and a turn, in degrees, and a point on the sea AHEAD metres
# ahead of the ship.
const ALTITUDE := 500.0
const DISTANCE := 100.0
const ISLAND_OFFSET := Vector2(190, -1190)
const GROUND_AT := Vector3(190, -500, -1090)
const PITCH := 30.0
const HEADING := 90.0
const AHEAD := 1000.0
const DEGREE_EPSILON := 1e-4
# test_sun_side_follows_the_world turns the world this much more nose down, in degrees; sun_side must then be the sun's
# +Z within SUN_EPSILON in each coordinate.
const PITCH_STEP := 20.0
const SUN_EPSILON := 1e-5
# The clearing and lane tests keep only the deck's own clouds, each shrunk to POINT_PUFF metres, so that each of its
# puffs is within CENTRE_SLACK metres of its cloud's centre; the dive cloud is sent FAR_AWAY (ground space, metres).
# test_deck_is_deterministic tells the dive cloud's puffs there by their x beyond FAR_X, and the low clouds' by their x
# below -FAR_X, after it moves every low cloud by LOW_AWAY.
const POINT_PUFF := 1e-3
const CENTRE_SLACK := 0.01
const FAR_AWAY := Vector3(100000, 240, 0)
const LOW_AWAY := Vector3(-100000, 0, 0)
const FAR_X := 50000.0
# The uniforms CloudDeck.cs sets on its puffs' material.
const DECK_UNIFORMS := ["sun_side"]
# The procedural sky's colours and curves that eve_entry_sky.tres takes from eve_sky.tres, then its ambient light.
const SKY_LOOK := ["sky_top_color", "sky_horizon_color", "sky_curve", "ground_bottom_color", "ground_horizon_color",
	"ground_curve"]
const AMBIENT := ["ambient_light_source", "ambient_light_color", "ambient_light_energy"]
# eve_entry_sky.tres's haze and glow: depth fog from 150 to 2600 m, full at 2600 m (in depth mode the density is the
# fog's strength at its end), the sky clear of it; and the glow of space_env.tres, which C's fire frames were drawn
# under. Floats within the engine's approximate equality: the resource stores them in single precision.
# The fog_mode setter resets fog_density (1.0 for depth, 0.01 for exponential), so the file writes it after the mode.
const HAZE_AND_GLOW := {
	"fog_enabled": true,
	"fog_mode": Environment.FOG_MODE_DEPTH,
	"fog_depth_begin": 150.0,
	"fog_depth_end": 2600.0,
	"fog_density": 1.0,
	"fog_sky_affect": 0.0,
	"glow_enabled": true,
	"glow_intensity": 0.9,
	"glow_hdr_threshold": 0.8,
}

# The uniforms PlasmaPart.SetShared sets on every plasma material, then those BowShock.Apply sets on its shells. The
# two scripts name a uniform only through a cached StringName, so test_plasma_uniforms_exist also reads those names
# from their files: SCRIPTS_UNIFORMS are the scripts whose names must all be here.
const SHARED_UNIFORMS := ["core_color", "mid_color", "edge_color", "tail_color", "heat", "fx_time", "fx_seconds",
	"noise_scale", "brightness"]
const BOW_SHOCK_UNIFORMS := ["fresnel_power", "tip_z", "end_z", "face_point", "face_clear", "cover", "rim"]
const SCRIPTS_UNIFORMS := [PLASMA_PART, BOW_SHOCK]
# The shells' names, as BowShock builds them: internal children, outer first.
const SHELLS := ["OuterShell", "InnerShell"]
# A heat at which the shells show; at 0 (up to 0.001) they hide.
const WARM := 0.5
# P's inner shock (PlasmaMeshes.InnerShock), in metres: its tip 0.35 m before the nose, 7 m long, 1.45 √7 + 0.05 m
# wide at its open end, its middle rising from 1.45 to 2.35 m. A tube's defaults are the outer shell, P's bow shock.
const INNER_SHELL := {"TipZ": -5.45, "Length": 7.0, "EndWidth": 3.8863, "AxisYFrom": 1.45, "AxisYTo": 2.35}
# test_shells_enclose_the_hull: each ring of the outer shell is checked against the Hull's vertices within RING_SLAB m
# of its z, each of which must have an ellipse value of at most ENCLOSED; normals are unit length within UNIT_EPSILON.
const RING_SLAB := 0.15
const ENCLOSED := 0.9
const UNIT_EPSILON := 1e-5
# test_tube_rings: a tube of this shape, in metres, with 8 rings; its ring RING must sit where the formulas put it,
# within MM. The rings crowd toward the tip: ring j sits at u = (j / Rings)^RING_CROWDING.
const TUBE_SHAPE := {"TipZ": -2.0, "Length": 10.0, "StartWidth": 0.5, "EndWidth": 6.0, "HeightRatioFrom": 0.5,
	"HeightRatioTo": 0.9, "AxisYFrom": 1.0, "AxisYTo": 3.0, "Sides": 48, "Rings": 8}
const RING := 4
const RING_CROWDING := 1.6
const MM := 1e-3
# The include's noise wrapped around the tube, and how its count must reach it: a whole number made from noise_scale.
const WRAPPED_NOISE := ["plasma_noise_wrapped", "plasma_fbm_wrapped"]
const WHOLE_COUNT := "int(round("
# A wrapped noise's definition taking an int count, `float plasma_<…>_wrapped(vec2 <p>, int <count>)`: its name.
const TAKING_INT := "float\\s+(plasma_\\w+_wrapped)\\s*\\(\\s*vec2\\s+\\w+\\s*,\\s*int\\s+\\w+\\s*\\)"
# test_clock_reads_the_timeline sets the look's FlickerSpeed to this after Neon's own (1.3); the clocks are floats.
const FLICKER_SPEED := 2.0
const CLOCK_EPSILON := 1e-6
# test_brightness_is_the_product: the look's brightness and the hub's, whose product the shells must get.
const LOOK_BRIGHTNESS := 0.8
const BOOST := 1.5
const PRODUCT_EPSILON := 1e-6
# test_contact_light_takes_the_mid_color edits the look's MidColor to this while it plays.
const NEW_MID := Color(1, 0.4, 0.1)

# test_bow_shock_uniform_values: the values it sets on the bow shock, the outer shell's defaults (P's bow shock), and
# the Heat up to which the shells hide. test_part_follows_its_hub's second Heat. The new shells of
# test_bow_shock_rebuilds_a_new_shell and test_sparks_start_on_the_bow_shock.
const FACE_POINT := Vector3(-0.4, 2.1, -1.5)
const FACE_CLEAR := 0.7
const COVER := 0.6
const RIM := 0.3
const OUTER_TIP := -5.95
const OUTER_LENGTH := 8.6
const COLD_HEAT := 0.001
const OTHER_HEAT := 0.9
const NEW_TIP := -4.0
const NEW_SHELL_LENGTH := 9.0
const NEW_WIDTH := 5.0
# test_cabin_lights_apply_when_they_change: a CabinLights level, and an energy set by hand.
const HALF := 0.5
const HAND_SET := 7.0

# The wake, the flare and the sparks, by the names the scene gives them: each part's script, its shader, and the
# uniforms it sets beyond PlasmaPart.SetShared's, which its script names only through cached StringNames.
const WAKE_UNIFORMS := ["trail"]
const FLARE_UNIFORMS := ["size", "hidden_closer_than", "whole_farther_than"]
const SPARKS_UNIFORMS := ["amount", "lifetime", "speed_min", "speed_max", "spread", "seed", "spark_color",
	"shock_tip_z", "shock_end_z", "shock_width", "shock_height_ratio", "shock_axis_y"]
const PARTS := {
	"Wake": [WAKE, WAKE_SHADER, WAKE_UNIFORMS],
	"Flare": [FLARE, FLARE_SHADER, FLARE_UNIFORMS],
	"Sparks": [SPARKS, SPARKS_SHADER, SPARKS_UNIFORMS],
}
# Each part's keyed level, at 0 (up to 0.001) its drawn node hidden.
const LEVELS := {"Wake": "Trail", "Flare": "Size", "Sparks": "Amount"}
# P's wake (PlasmaMeshes.Wake), in metres: from 0.5 m behind the ship's middle, 3.6 m wide there and 14 m at its end,
# its height 0.72 to 0.9 of its width, its middle 2.6 m up, 64 sides and rings. Its length is the wake's Length:
# WAKE_LENGTH by default, NEW_LENGTH when test_wake_reaches_its_length changes it.
const WAKE_TUBE := {"TipZ": 0.5, "StartWidth": 3.6, "EndWidth": 14.0, "HeightRatioFrom": 0.72, "HeightRatioTo": 0.9,
	"AxisYFrom": 2.6, "AxisYTo": 2.6, "Sides": 64, "Rings": 64}
const WAKE_LENGTH := 460.0
const NEW_LENGTH := 300.0
# test_sparks_box_holds_them checks the sparks' box at their defaults, then at this Lifetime (s) and SpeedMax (m/s).
const SPARK_LIFETIME := 2.0
const SPARK_SPEED := 100.0
# test_sparks_use_real_seconds: Neon's FlickerSpeed, before FLICKER_SPEED.
const NEON_FLICKER := 1.3
# test_flare_keeps_the_pull scans the flare's code, its comments and whitespace left out, for its pull of up to 12 m,
# and for the projection's focal entry, which may only be read as its floored absolute value, by which it divides.
const PULL := "min(12"
const FOCAL := "PROJECTION_MATRIX[1][1]"
const FLOORED_FOCAL := "max(abs(" + FOCAL + ")"

# The hull and canopy glow: the uniforms each sets beyond PlasmaPart.SetShared's, which its script names only through
# cached StringNames; the Titan's nodes they read, by the glb's own names.
const HULL_UNIFORMS := ["to_ship"]
const CANOPY_UNIFORMS := ["glow"]
const HULL_MESHES := ["Hull", "EngineFrontLeft", "EngineFrontRight", "EngineRearLeft", "EngineRearRight", "Hatch"]
const TITAN_NODES := HULL_MESHES + ["Glass", "Cockpit", "CockpitLight", "CorridorLight", "DashboardLight"]
const CABIN_LIGHTS := ["CockpitLight", "CorridorLight", "DashboardLight"]
# The internal copies' names: the six hull meshes' and the glass's.
const HULL_COPY := "HullGlowCopy"
const GLASS_COPY := "CanopyGlowCopy"
# Render layer 20 only (cutscene_cabin), as a mask and as a light's cull mask; layer 1 only.
const CABIN_LAYER := 524288
const OUTSIDE_LAYER := 1
# test_lamp_blinks_in_real_seconds: the lamp blinks twice a second, so its level changes every HALF_BLINK s. It is
# sampled every 1/FPS s of the timeline over BLINK_SECONDS; each change must fall within one sample of a multiple of
# HALF_BLINK, and there are BLINK_CHANGES of them (the last at 2 s itself).
const HALF_BLINK := 0.25
const BLINK_SECONDS := 2.0
const BLINK_CHANGES := 8
# test_buffet_zero_is_still: timeline positions, in seconds, at which the ship must not move at Buffet 0.
const STILL_AT := [0.0, 0.37, 1.1, 2.9]
# test_lights_stay_shown: every light the ship has (the Titan's three cabin lights, the contact light, the hull light,
# the key and fill lights and the lamp).
const SHIP_LIGHTS := 8
# test_configuration_warnings: what each node that warns in the editor needs set, by its script. A part also needs an
# EntryPlasma for its parent.
const WARNING_NEEDS := {
	WORLD: ["Ground"],
	WARMUP: ["Stage", "Camera"],
	CLOUD_DECK: ["PuffMaterial", "Sun", "World"],
	PLASMA: ["Look", "Timeline", "ContactLight"],
	BOW_SHOCK: ["Outer", "OuterMaterial", "Inner", "InnerMaterial"],
	WAKE: ["Mesh", "Material"],
	HULL_GLOW: ["Titan", "Material", "HullLight"],
	CANOPY_GLOW: ["Titan", "Material", "KeyLight", "FillLight"],
}
const PLASMA_PARTS_WARNING := [BOW_SHOCK, WAKE, HULL_GLOW, CANOPY_GLOW]


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	for test: String in TESTS:
		await run(Callable(self, test))
	finish(TESTS)


# --- CutsceneTiming ---


## 0 with no timeline, and with one that has no animation assigned (reading the position would log an error); else
## where it stands, sought from a stop or playing. Playing, as every frame of a run reads it, it makes no garbage.
func test_position_reads_the_timeline() -> void:
	var probe = load(PROBE).new()
	var meter = load(METER).new()
	var unset: float = probe.TimelinePosition(null)
	var timeline := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = CLIP_LENGTH
	library.add_animation(&"clip", clip)
	timeline.add_animation_library(&"", library)
	root.add_child(timeline)
	var unassigned: float = probe.TimelinePosition(timeline)
	timeline.assigned_animation = &"clip"
	timeline.seek(SEEK_TO, true)
	var sought: float = probe.TimelinePosition(timeline)
	timeline.play(&"clip")
	await process_frame
	var is_playing := timeline.is_playing()
	var playing: float = probe.TimelinePosition(timeline)
	var playing_at := timeline.current_animation_position
	var reading: int = -meter.AllocatedBytes() + meter.AllocatedBytes()
	var before: int = meter.AllocatedBytes()
	for read in READS:
		probe.TimelinePosition(timeline)
	var made: int = meter.AllocatedBytes() - before - reading
	check(unset == 0.0 and unassigned == 0.0 and sought == SEEK_TO and is_playing and playing == playing_at
		and made == 0, "test_position_reads_the_timeline", "no timeline %s, nothing assigned %s, sought to %s: %s;"
		% [unset, unassigned, SEEK_TO, sought] + " playing %s: %s (its position %s), %d reads made %d bytes"
		% [is_playing, playing, playing_at, READS, made])
	timeline.free()


## A timeline freed while a component still holds it reads 0 and logs nothing (a scene freed mid-run).
func test_position_of_a_freed_timeline_is_zero() -> void:
	var probe = load(PROBE).new()
	var timeline := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = CLIP_LENGTH
	library.add_animation(&"clip", clip)
	timeline.add_animation_library(&"", library)
	root.add_child(timeline)
	timeline.play(&"clip")
	await process_frame
	timeline.free()
	var position: float = probe.TimelinePosition(timeline)
	check(position == 0.0, "test_position_of_a_freed_timeline_is_zero", "a freed timeline reads %s" % position)


# --- CinemaOverlay ---


## Outside a run (Gameplay) it processes only on the frame after a setter stored a new value.
func test_overlay_idle_does_not_process() -> void:
	var overlay = add_overlay(root)
	await process_frame
	var idle: bool = overlay.is_processing()
	overlay.Fade = 0.5
	var woken: bool = overlay.is_processing()
	var unapplied := rect(overlay, "Black").color.a
	await process_frame
	var black := rect(overlay, "Black").color.a
	var after: bool = overlay.is_processing()
	overlay.Fade = 0.5
	var same_value: bool = overlay.is_processing()
	var state: int = game().State
	check(state == GAMEPLAY and not idle and woken and unapplied == 0.0 and absf(black - 0.5) <= EPSILON and not after
		and not same_value, "test_overlay_idle_does_not_process", "in state %d: processing after an idle frame %s;"
		% [state, idle] + " Fade 0.5 switches it on %s, with black still %s; a frame later black %s and processing %s;"
		% [woken, unapplied, black, after] + " the same value again switches it on %s" % [same_value])
	overlay.free()


## What was set before the node came into the tree shows the moment it is ready, not a frame later.
func test_ready_applies_what_was_set_before() -> void:
	var overlay: Node = load(OVERLAY).new()
	overlay.Fade = 1.0
	overlay.Letterbox = 1.0
	root.add_child(overlay)
	var overlay_shown := shown(overlay)
	var camera: Node = load(CAMERA).new()
	camera.Eye = EYE
	camera.Target = TARGET
	root.add_child(camera)
	var world: Node3D = load(WORLD).new()
	var ground := Node3D.new()
	world.add_child(ground)
	world.set("Ground", ground)
	world.Altitude = ALTITUDE
	world.Distance = DISTANCE
	world.IslandOffset = ISLAND_OFFSET
	root.add_child(world)
	var plasma := make_plasma()
	var light := OmniLight3D.new()
	plasma.add_child(light)
	plasma.ContactLight = light
	root.add_child(plasma)
	var mid: Color = plasma.Look.MidColor
	check(overlay_shown == ["TopBar", "BottomBar", "Black"]
		and camera.transform.origin == EYE and ground.position == GROUND_AT and light.light_color == mid,
		"test_ready_applies_what_was_set_before",
		"overlay shows %s; camera at %s (set to %s); ground at %s (set to %s);"
		% [overlay_shown, camera.transform.origin, EYE, ground.position, GROUND_AT] + " contact light %s (MidColor %s)"
		% [light.light_color, mid])
	for node: Node in [overlay, camera, world, plasma]:
		node.free()


## In a run the overlay processes every frame, so what a timeline (priority 0) keys is on screen that same frame, even
## with the timeline after it in the tree; a setter switching processing on would be one frame late (the frame's
## process list is fixed before the pass). Back in Gameplay it clears and stops processing a frame later.
func test_overlay_applies_every_frame_in_a_run() -> void:
	var stage := Node.new()
	root.add_child(stage)
	var overlay = add_overlay(stage)
	var timeline := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	library.add_animation(&"ramp", make_ramp("Overlay:Fade", 0.0, 1.0))
	timeline.add_animation_library(&"", library)
	stage.add_child(timeline)
	await process_frame # the overlay's first frame: from here it idles
	game().SetState(CUTSCENE)
	timeline.play(&"ramp")
	var fades := []
	var late := [] # frames whose black did not show that frame's Fade
	var idle := [] # frames after which the overlay was not processing
	for frame in RAMP_FRAMES + SPARE_FRAMES:
		await process_frame
		var fade: float = overlay.Fade
		fades.append(fade)
		if absf(rect(overlay, "Black").color.a - fade) > EPSILON:
			late.append(frame)
		if not overlay.is_processing():
			idle.append(frame)
		if not timeline.is_playing():
			break
	var ordered := fades.duplicate()
	ordered.sort()
	var ramped: bool = fades.size() >= RAMP_FRAMES and fades == ordered and fades.front() < 1.0 and fades.back() == 1.0
	game().SetState(GAMEPLAY)
	await process_frame
	var values := values_of(overlay)
	var shown_after := shown(overlay)
	var processing: bool = overlay.is_processing()
	check(late.is_empty() and idle.is_empty() and ramped and values == [0.0, 0.0, 0.0] and shown_after.is_empty()
		and not processing, "test_overlay_applies_every_frame_in_a_run",
		"%d frames of Fade %s to %s, rising %s; frames late %s, not processing %s; a frame after Gameplay: Flash alpha,"
		% [fades.size(), fades.front(), fades.back(), ramped, late, idle]
		+ " Fade, Letterbox %s, rects shown %s, processing %s" % [values, shown_after, processing])
	stage.free()


## Each bar's share at odd windows. Narrower than 2.39:1, the picture between the bars is 2.39:1 (checked without
## dividing: aspect = 2.39 × (1 - 2 × share)); as wide or wider, no bars. Never negative, across a sweep too.
## BarShare is static: GDScript reaches it through an instance, never put in the tree.
func test_bars_frame_239() -> void:
	var overlay = load(OVERLAY).new()
	var wrong := []
	var shares := []
	for bar: Array in BARS:
		var aspect: float = bar[1]
		var share: float = overlay.BarShare(aspect, TARGET_ASPECT)
		shares.append("%s %.4f" % [bar[0], share])
		var framed := absf(aspect - TARGET_ASPECT * (1.0 - 2.0 * share)) <= ASPECT_EPSILON \
			if aspect < TARGET_ASPECT else share == 0.0
		if absf(share - bar[2]) > SHARE_EPSILON or not framed:
			wrong.append(bar[0])
	var negative := []
	for quarters in range(1, 33):
		var aspect := quarters / 4.0
		if overlay.BarShare(aspect, TARGET_ASPECT) < 0.0:
			negative.append(aspect)
	check(wrong.is_empty() and negative.is_empty(), "test_bars_frame_239",
		"shares %s; wrong %s; negative at aspects %s of 0.25 to 8" % [shares, wrong, negative])
	overlay.free()


## In a 1152×648 window: the flash shows its colour, the black its Fade, and at Letterbox 1 a bar of a 2.39:1 picture
## at the top and the bottom, full width, black.
func test_overlay_maps_values() -> void:
	var view := SubViewport.new()
	view.size = VIEW
	root.add_child(view)
	var visible_rect := view.get_visible_rect()
	var overlay = add_overlay(view)
	overlay.Flash = FLASH
	overlay.Fade = 0.3
	overlay.Letterbox = 1.0
	await process_frame
	var flash := rect(overlay, "Flash").color
	var black := rect(overlay, "Black").color
	var top := rect(overlay, "TopBar")
	var bottom := rect(overlay, "BottomBar")
	var bar := VIEW_BAR_SHARE * VIEW.y
	var bars_ok := top.color == Color.BLACK and bottom.color == Color.BLACK \
		and top.get_rect().position == Vector2.ZERO and bottom.get_rect().end.is_equal_approx(Vector2(VIEW)) \
		and top.size.x == VIEW.x and bottom.size.x == VIEW.x \
		and absf(top.size.y - bar) <= PX and absf(bottom.size.y - bar) <= PX
	check(visible_rect == Rect2(Vector2.ZERO, Vector2(VIEW)) and flash.is_equal_approx(FLASH)
		and Color(black, 1.0) == Color.BLACK and absf(black.a - 0.3) <= EPSILON and bars_ok and shown(overlay) == RECTS,
		"test_overlay_maps_values", "visible rect %s; flash %s, black %s; top bar %s, bottom bar %s (each %.1f px"
		% [visible_rect, flash, black, top.get_rect(), bottom.get_rect(), bar] + " tall); shown %s" % [shown(overlay)])
	view.free()


## Its rects in draw order, none taking the mouse, on the canvas layer above the HUD's. Each shown while its amount is
## up, all hidden before any value and when Flash's alpha, Fade and Letterbox are back to 0.
func test_overlay_layers_hidden_at_zero() -> void:
	var overlay = add_overlay(root)
	var children: Array = overlay.get_children(true)
	var names := children.map(func(node: Node) -> String: return node.name)
	var ignore_mouse := children.all(func(node: Node) -> bool:
		return node is ColorRect and (node as ColorRect).mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var layer: int = overlay.layer
	await process_frame
	var fresh := shown(overlay)
	overlay.Flash = FLASH
	overlay.Fade = 0.3
	overlay.Letterbox = 1.0
	await process_frame
	var up := shown(overlay)
	overlay.Flash = Color(FLASH, 0.0)
	overlay.Fade = 0.0
	overlay.Letterbox = 0.0
	await process_frame
	var at_zero := shown(overlay)
	check(names == RECTS and ignore_mouse and layer == HUD_LAYER + 1 and fresh.is_empty() and up == RECTS
		and at_zero.is_empty(), "test_overlay_layers_hidden_at_zero",
		"rects %s, all ignore the mouse %s, layer %d; shown before any value %s, with values %s, at 0 %s"
		% [names, ignore_mouse, layer, fresh, up, at_zero])
	overlay.free()


## Values set, a run, Gameplay: Clear() at once (Flash keeps its colour), and a frame later every rect hidden.
func test_overlay_clears_on_gameplay() -> void:
	var overlay = add_overlay(root)
	overlay.Flash = FLASH
	overlay.Fade = 0.3
	overlay.Letterbox = 1.0
	await process_frame
	var before := shown(overlay)
	game().SetState(CUTSCENE)
	await process_frame
	game().SetState(GAMEPLAY)
	var values := values_of(overlay)
	var flash: Color = overlay.Flash
	await process_frame
	var after := shown(overlay)
	check(before == RECTS and values == [0.0, 0.0, 0.0] and flash.is_equal_approx(Color(FLASH, 0.0))
		and after.is_empty(), "test_overlay_clears_on_gameplay",
		"shown before %s; on Gameplay Flash alpha, Fade, Letterbox %s, Flash %s;"
		% [before, values, flash] + " a frame later shown %s" % [after])
	overlay.free()


## Freed, then a run starts and ends: it no longer listens to the game state, so nothing is logged.
func test_overlay_freed_then_state_change_is_safe() -> void:
	var overlay = add_overlay(root)
	await process_frame
	overlay.free()
	game().SetState(CUTSCENE)
	game().SetState(GAMEPLAY)
	var state: int = game().State
	check(state == GAMEPLAY, "test_overlay_freed_then_state_change_is_safe",
		"freed, then Gameplay > Cutscene > Gameplay: state %d" % state)


# --- CutsceneCamera ---


## Set Eye and Target, a frame later it stands at the eye and looks along the line to the target: here +Z.
func test_camera_looks_at_target() -> void:
	var camera = add_camera(root)
	camera.Eye = EYE
	camera.Target = TARGET
	await process_frame
	var placed: Transform3D = camera.transform
	var looking := -placed.basis.z
	check(placed.origin == EYE and looking.is_equal_approx(Vector3(0, 0, 1)), "test_camera_looks_at_target",
		"eye %s, target %s: at %s, looking along %s" % [EYE, TARGET, placed.origin, looking])
	camera.free()


## Roll 90 turns the camera about its line of sight until its X is where its Y was: a positive roll turns the
## picture clockwise. Oblique, so a turn about a world axis would not pass.
func test_camera_roll_turns_x_to_y() -> void:
	var camera = add_camera(root)
	camera.Eye = EYE
	camera.Target = OBLIQUE
	await process_frame
	var unrolled: Transform3D = camera.transform
	camera.Roll = 90.0
	await process_frame
	var rolled: Transform3D = camera.transform
	check(rolled.basis.x.is_equal_approx(unrolled.basis.y) and rolled.basis.z.is_equal_approx(unrolled.basis.z)
		and rolled.origin == unrolled.origin, "test_camera_roll_turns_x_to_y",
		"unrolled X %s, Y %s, Z %s; rolled 90°: X %s, Z %s, at %s (was %s)" % [unrolled.basis.x, unrolled.basis.y,
		unrolled.basis.z, rolled.basis.x, rolled.basis.z, rolled.origin, unrolled.origin])
	camera.free()


## It places itself in its parent's space: under a parent moved and turned, its global transform is the parent's
## times its shot.
func test_camera_follows_its_parent() -> void:
	var parent := Node3D.new()
	root.add_child(parent)
	parent.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(PARENT_TURN)), PARENT_AT)
	var camera = add_camera(parent)
	camera.Eye = EYE
	camera.Target = OBLIQUE
	await process_frame
	var shot: Transform3D = camera.Shot()
	var expected := parent.global_transform * shot
	var placed: Transform3D = camera.global_transform
	check(placed.is_equal_approx(expected), "test_camera_follows_its_parent",
		"parent %s: global %s, parent × shot %s" % [parent.global_transform, placed, expected])
	parent.free()


## At Shake 0 the shot is the unshaken one exactly, at any phase; at Shake 1 a phase moves it, so the shake is on.
## Shot() is the camera's own maths: it needs no tree.
func test_camera_shake_zero_is_exact() -> void:
	var camera = load(CAMERA).new()
	camera.Eye = EYE
	camera.Target = OBLIQUE
	var unshaken: Transform3D = camera.Shot()
	var shaken_at_zero := [] # phases whose Shake 0 shot is not the unshaken one
	for phase: float in ZERO_SHAKE_PHASES:
		camera.ShakePhase = phase
		if camera.Shot() != unshaken:
			shaken_at_zero.append(phase)
	camera.ShakePhase = SHAKEN_PHASE
	camera.Shake = 1.0
	var shaken: Transform3D = camera.Shot()
	check(shaken_at_zero.is_empty() and shaken != unshaken, "test_camera_shake_zero_is_exact",
		"Shake 0 at phases %s: shaken at %s; Shake 1 at phase %s moves the eye %.4f m" % [ZERO_SHAKE_PHASES,
		shaken_at_zero, SHAKEN_PHASE, shaken.origin.distance_to(unshaken.origin)])
	camera.free()


## Two cameras with the same values shake alike (each its own noise, seeded the same), and a phase a hair later
## moves the eye a hair: the shake is a smooth function of ShakePhase and nothing else. In the tree, over a few run
## frames at a fixed phase, the camera stands where its Shot() is and does not move: no clock moves the shake.
func test_camera_shake_is_a_function_of_phase() -> void:
	var first = load(CAMERA).new()
	var second = load(CAMERA).new()
	for camera in [first, second]:
		camera.Eye = EYE
		camera.Target = OBLIQUE
		camera.Shake = SHAKE
		camera.ShakePhase = PHASE
	var first_shot: Transform3D = first.Shot()
	var second_shot: Transform3D = second.Shot()
	second.ShakePhase = NEXT_PHASE
	var next_shot: Transform3D = second.Shot()
	var step := first_shot.origin.distance_to(next_shot.origin)
	var running = add_camera(root)
	running.Eye = EYE
	running.Target = OBLIQUE
	running.Shake = SHAKE
	running.ShakePhase = PHASE
	await process_frame
	game().SetState(CUTSCENE)
	var drifted := [] # run frames whose transform was not the first frame's
	var held: Transform3D = running.transform
	for frame in RUN_FRAMES:
		await process_frame
		if running.transform != held:
			drifted.append(frame)
	game().SetState(GAMEPLAY)
	await process_frame
	check(first_shot == second_shot and step <= PHASE_STEP and held == first_shot and drifted.is_empty(),
		"test_camera_shake_is_a_function_of_phase",
		("Shake %s at phase %s: %s and %s; at %s the eye moved %s m; in the "
		+ "tree it stood at %s, and its transform changed on run frames %s")
		% [SHAKE, PHASE, first_shot, second_shot, NEXT_PHASE, step, held, drifted])
	running.free()
	first.free()
	second.free()


## An eye on its target has no line of sight: the shot is finite, stands at the eye, looks ahead (-Z) and logs nothing.
func test_camera_eye_on_target_looks_ahead() -> void:
	var camera = load(CAMERA).new()
	camera.Eye = EYE
	camera.Target = EYE
	var shot: Transform3D = camera.Shot()
	var looking := -shot.basis.z
	check(shot.is_finite() and shot.origin == EYE and looking.is_equal_approx(Vector3.FORWARD)
		and shot.basis.is_conformal(), "test_camera_eye_on_target_looks_ahead",
		"eye and target %s: %s, looking along %s" % [EYE, shot, looking])
	camera.free()


## Straight down, where looking at the target with up = Y has no answer, the shot is still finite and looks down.
func test_camera_straight_down_is_finite() -> void:
	var camera = load(CAMERA).new()
	camera.Eye = ABOVE
	camera.Target = Vector3.ZERO
	var shot: Transform3D = camera.Shot()
	var looking := -shot.basis.z
	check(shot.is_finite() and shot.origin == ABOVE and looking.is_equal_approx(Vector3.DOWN),
		"test_camera_straight_down_is_finite", "eye %s, target %s: %s, looking along %s"
		% [ABOVE, Vector3.ZERO, shot, looking])
	camera.free()


## Outside a run (Gameplay) it processes only on the frame after a setter stored a new value.
func test_camera_idle_does_not_process() -> void:
	var camera = add_camera(root)
	await process_frame
	var idle: bool = camera.is_processing()
	camera.Eye = EYE
	var woken: bool = camera.is_processing()
	var unapplied: Vector3 = camera.transform.origin
	await process_frame
	var placed: Transform3D = camera.transform
	var shot: Transform3D = camera.Shot()
	var after: bool = camera.is_processing()
	camera.Eye = EYE
	var same_value: bool = camera.is_processing()
	var state: int = game().State
	check(state == GAMEPLAY and not idle and woken and unapplied != EYE and placed == shot and placed.origin == EYE
		and not after and not same_value, "test_camera_idle_does_not_process", "in state %d: processing after an idle"
		% [state] + " frame %s; Eye %s switches it on %s, still at %s; a frame later at %s (its shot %s) and"
		% [idle, EYE, woken, unapplied, placed.origin, shot.origin] + " processing %s; the same value again switches"
		% [after] + " it on %s" % [same_value])
	camera.free()


## In a run the camera processes every frame, so the eye a timeline (priority 0) keys is where it stands that same
## frame, even with the timeline after it in the tree; a setter switching processing on would be one frame late (the
## frame's process list is fixed before the pass). Back in Gameplay it stops processing a frame later.
func test_camera_applies_every_frame_in_a_run() -> void:
	var stage := Node.new()
	root.add_child(stage)
	var camera = add_camera(stage)
	var timeline := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	library.add_animation(&"ramp", make_ramp("Camera:Eye", EYE_FROM, EYE_TO))
	timeline.add_animation_library(&"", library)
	stage.add_child(timeline)
	await process_frame # the camera's first frame: from here it idles
	game().SetState(CUTSCENE)
	timeline.play(&"ramp")
	var xs := [] # each frame's Eye.x
	var late := [] # frames whose transform was not that frame's Shot()
	var idle := [] # frames after which the camera was not processing
	for frame in RAMP_FRAMES + SPARE_FRAMES:
		await process_frame
		var eye: Vector3 = camera.Eye
		xs.append(eye.x)
		var shot: Transform3D = camera.Shot()
		if not near(camera.transform, shot, TRANSFORM_EPSILON):
			late.append(frame)
		if not camera.is_processing():
			idle.append(frame)
		if not timeline.is_playing():
			break
	var ordered := xs.duplicate()
	ordered.sort()
	var ramped: bool = xs.size() >= RAMP_FRAMES and xs == ordered and xs.front() < EYE_TO.x and xs.back() == EYE_TO.x
	game().SetState(GAMEPLAY)
	await process_frame
	var processing: bool = camera.is_processing()
	check(late.is_empty() and idle.is_empty() and ramped and not processing,
		"test_camera_applies_every_frame_in_a_run", "%d frames of Eye.x %s to %s, rising %s; frames late %s,"
		% [xs.size(), xs.front(), xs.back(), ramped, late] + " not processing %s; a frame after Gameplay processing %s"
		% [idle, processing])
	stage.free()


## Out of the tree and back, twice, the overlay and the camera hear the game state again, and once. Out of the tree a
## run switches neither on (a listener left behind by a leaving would), back in the tree a run switches both on at
## Cutscene, keeps them processing, and a frame after Gameplay both idle again, the overlay having cleared; as for nodes
## that never left. The overlay still has its four rects, not eight. (They subscribe in _Ready; _ExitTree unsubscribes
## and asks for another _Ready.)
func test_overlay_and_camera_listen_after_returning_to_the_tree() -> void:
	var overlay = add_overlay(root)
	var camera = add_camera(root)
	var nodes := [overlay, camera]
	await process_frame # their first frame: from here they idle
	# Each visit: the names of the nodes processing in a run out of the tree, a frame after returning, at Cutscene, a
	# frame into the run and a frame after Gameplay; then the overlay's Fade at that last moment, set to 0.3 in the run.
	var visits := []
	var fades := []
	for visit in RETURNS:
		for node: Node in nodes:
			root.remove_child(node)
		game().SetState(CUTSCENE)
		var outside := processing_in(nodes)
		game().SetState(GAMEPLAY)
		for node: Node in nodes:
			root.add_child(node)
		await process_frame # a node that returns processes once more, as a new one does, then idles
		var back := processing_in(nodes)
		game().SetState(CUTSCENE)
		var started := processing_in(nodes)
		overlay.Fade = 0.3
		await process_frame
		var running := processing_in(nodes)
		game().SetState(GAMEPLAY)
		await process_frame
		visits.append([outside, back, started, running, processing_in(nodes)])
		fades.append(overlay.Fade)
	var wanted := [[], [], LISTENERS, LISTENERS, []]
	var names := overlay.get_children(true).map(func(node: Node) -> String: return node.name)
	var state: int = game().State
	check(visits.size() == RETURNS and visits.all(func(seen: Array) -> bool: return seen == wanted)
		and fades == [0.0, 0.0] and names == RECTS and state == GAMEPLAY,
		"test_overlay_and_camera_listen_after_returning_to_the_tree", "%d returns; the nodes processing each time"
		% [RETURNS] + " (out of the tree in a run, a frame after returning, at Cutscene, a frame into the run, a frame"
		+ " after Gameplay; wanted %s): %s; Fade %s; the overlay's children %s; state %d"
		% [wanted, visits, fades, names, state])
	overlay.free()
	camera.free()


# --- FlightWorld ---


## Altitude, Distance and IslandOffset put the ground under the ship a frame later. Pitch turns the world about X, nose
## down positive, so a point on the sea ahead of the ship rises in its view; Heading turns it about Y after that.
func test_world_places_ground() -> void:
	var world = add_world(root)
	world.Altitude = ALTITUDE
	world.Distance = DISTANCE
	world.IslandOffset = ISLAND_OFFSET
	var unplaced: Vector3 = world.Ground.position
	await process_frame
	var placed: Vector3 = world.Ground.position
	var level := sea_ahead(world)
	world.Pitch = PITCH
	var pitched: Basis = world.WorldBasis()
	await process_frame
	var dived := sea_ahead(world)
	world.Heading = HEADING
	var turned: Basis = world.WorldBasis()
	var dive := Basis(Vector3.RIGHT, deg_to_rad(PITCH))
	var turn_then_dive := Basis(Vector3.UP, deg_to_rad(HEADING)) * dive
	check(unplaced != GROUND_AT and placed == GROUND_AT and pitched.is_equal_approx(dive)
		and turned.is_equal_approx(turn_then_dive) and dived.y > level.y, "test_world_places_ground",
		"Altitude %s, Distance %s, IslandOffset %s: ground at %s," % [ALTITUDE, DISTANCE, ISLAND_OFFSET, unplaced]
		+ " then at %s;" % [placed]
		+ " Pitch %s: %s (about X: %s); Heading %s too: %s (about Y," % [PITCH, pitched, dive, HEADING, turned]
		+ " then X: %s); the sea %s m ahead, y %.1f level, %.1f pitched" % [turn_then_dive, AHEAD, level.y, dived.y])
	world.free()


## The flight path's pitch, nose down positive: 45° for 100 m down over 100 m forward, 0 for level flight, below 0 for
## a climb. PathPitch is static: GDScript reaches it through an instance, never put in the tree.
func test_path_pitch() -> void:
	var world = load(WORLD).new()
	var diving: float = world.PathPitch(-100.0, 100.0)
	var level: float = world.PathPitch(0.0, 290.0)
	var climbing: float = world.PathPitch(50.0, 100.0)
	check(absf(diving - 45.0) <= DEGREE_EPSILON and level == 0.0 and climbing < 0.0, "test_path_pitch",
		"100 m down over 100 m: %s°; level over 290 m: %s°; 50 m up over 100 m: %s°" % [diving, level, climbing])
	world.free()


## In the game the world takes the land's ground, rocks, deposits and areas out of physics as it comes in: every
## collision object below it disabled and removed from its physics space, so nothing touches it and it touches nothing.
func test_world_colliders_out_of_physics() -> void:
	var world: Node = FLIGHT_WORLD.instantiate()
	world.add_child(StaticBody3D.new()) # one nobody owns, as code makes them: the scene's own are owned
	root.add_child(world)
	var colliders := world.find_children("*", "CollisionObject3D", true, false)
	var in_physics := colliders.filter(func(node: CollisionObject3D) -> bool:
		return (node.process_mode != Node.PROCESS_MODE_DISABLED
			or node.disable_mode != CollisionObject3D.DISABLE_MODE_REMOVE or node.can_process()
			or space_of(node).is_valid()))
	check(not colliders.is_empty() and in_physics.is_empty(), "test_world_colliders_out_of_physics",
		"%d collision objects below the world; still in physics: %s" % [colliders.size(),
		in_physics.map(func(node: Node) -> String: return str(world.get_path_to(node)))])
	world.free()


# --- CloudDeck ---


## Two decks with the scene's settings lay every puff alike. Each group draws from a stream of its own, so another
## DiveSeed reshapes the dive cloud alone and another DeckSeed the deck alone: the low clouds' shapes follow neither.
func test_deck_is_deterministic() -> void:
	var probe = load(PROBE).new()
	var worlds := [FLIGHT_WORLD.instantiate(), FLIGHT_WORLD.instantiate(), FLIGHT_WORLD.instantiate()]
	var decks := worlds.map(func(world: Node) -> Node: return world.get_node("Ground/Clouds"))
	var first: Array = probe.PuffTransforms(decks[0])
	var second: Array = probe.PuffTransforms(decks[1])
	decks[1].DiveSeed = decks[0].DiveSeed + 1
	decks[2].DeckSeed = decks[0].DeckSeed + 1
	var groups := decks.map(func(deck: Node) -> Array: return groups_of(probe, deck))
	var base: Array = groups[0]
	var alike := func(other: Array) -> Array: return [other[0] == base[0], other[1] == base[1], other[2] == base[2]]
	var sizes := base.map(func(group: Array) -> int: return group.size())
	var dive_seeded: Array = alike.call(groups[1])
	var deck_seeded: Array = alike.call(groups[2])
	check(not first.is_empty() and first == second and not sizes.has(0) and dive_seeded == [true, true, false]
		and deck_seeded == [false, true, true], "test_deck_is_deterministic", "%d and %d puffs, alike %s; deck, low"
		% [first.size(), second.size(), first == second] + " and dive puffs %s; each group alike with DiveSeed %d: %s;"
		% [sizes, decks[1].DiveSeed, dive_seeded] + " with DeckSeed %d: %s" % [decks[2].DeckSeed, deck_seeded])
	for world: Node in worlds:
		world.free()


## No deck cloud stands in the clearing, where the camera comes out of the white: no cloud centre within ClearRadius of
## ClearCentre. Deck clouds stand within twice that, so the clearing is a hole in the deck.
func test_clearing_is_clear() -> void:
	var probe = load(PROBE).new()
	var world: Node = FLIGHT_WORLD.instantiate()
	var deck := deck_clouds_only(world)
	var centre: Vector2 = deck.get("ClearCentre")
	var radius: float = deck.get("ClearRadius")
	var inside := []
	var around := 0
	for puff: Transform3D in probe.PuffTransforms(deck):
		var off := Vector2(puff.origin.x, puff.origin.z).distance_to(centre)
		if off < radius - CENTRE_SLACK:
			inside.append(puff.origin)
		elif off < 2.0 * radius:
			around += 1
	check(inside.is_empty() and around > 0, "test_clearing_is_clear",
		"clearing %s m around %s: deck clouds inside %s; %d within %s m"
		% [radius, centre, inside, around, 2.0 * radius])
	world.free()


## C's lane: no deck cloud centre within LaneHalfWidth of the course (x = -IslandOffset.x in ground space) at a place
## the ship reaches before it has flown LaneEnd, so the ship and the swoop camera meet no puff before the white. Past
## LaneEnd the deck closes over the course again.
func test_lane_is_clear() -> void:
	var probe = load(PROBE).new()
	var world = FLIGHT_WORLD.instantiate()
	var deck := deck_clouds_only(world)
	var offset: Vector2 = world.IslandOffset
	var half: float = deck.get("LaneHalfWidth")
	var lane_end: float = deck.get("LaneEnd")
	var course_x := -offset.x
	var end_z := -offset.y - lane_end # the ship is over z = -(IslandOffset.y + Distance)
	var in_lane := []
	var past_end := 0
	for puff: Transform3D in probe.PuffTransforms(deck):
		var aside := absf(puff.origin.x - course_x)
		if aside < half - CENTRE_SLACK and puff.origin.z > end_z + CENTRE_SLACK:
			in_lane.append(puff.origin)
		elif aside < half and puff.origin.z < end_z:
			past_end += 1
	check(in_lane.is_empty() and past_end > 0, "test_lane_is_clear", "lane %s m each side of x %s, up to Distance %s"
		% [half, course_x, lane_end] + " (z %s): deck clouds in it %s; %d past its end" % [end_z, in_lane, past_end])
	world.free()


## Turned PITCH_STEP more nose down, the world turns its sun, and on that frame the deck's puffs get the sun's new +Z
## as sun_side. The puffs are one internal MultiMesh of PuffTransforms(), drawn with a copy of the scene's material,
## which never changes.
func test_sun_side_follows_the_world() -> void:
	var probe = load(PROBE).new()
	var world = FLIGHT_WORLD.instantiate()
	root.add_child(world)
	await process_frame
	var deck: Node = world.get_node("Ground/Clouds")
	var sun: DirectionalLight3D = world.get_node("Ground/Sun")
	# The deck's plain Node children only hold dependency notes; what it draws is its internal MultiMesh.
	var drawn := deck.get_children(true).filter(func(child: Node) -> bool: return child is MultiMeshInstance3D)
	var puffs: MultiMeshInstance3D = drawn[0] if drawn.size() == 1 and drawn[0] is MultiMeshInstance3D else null
	if puffs == null:
		check(false, "test_sun_side_follows_the_world", "the deck's children: %s" % [drawn])
		world.free()
		return
	var material: ShaderMaterial = puffs.material_override
	var template: ShaderMaterial = deck.get("PuffMaterial")
	var kept: Variant = template.get_shader_parameter("sun_side")
	var before: Vector3 = material.get_shader_parameter("sun_side")
	world.Pitch = world.Pitch + PITCH_STEP
	await process_frame
	var after: Vector3 = material.get_shader_parameter("sun_side")
	var toward := sun.global_basis.z
	var gap := (after - toward).abs()
	var count := puffs.multimesh.instance_count
	var expected: int = probe.PuffTransforms(deck).size()
	check(count == expected and material != template and template.get_shader_parameter("sun_side") == kept
		and gap[gap.max_axis_index()] <= SUN_EPSILON and not after.is_equal_approx(before),
		"test_sun_side_follows_the_world", "%d puffs drawn of %d, on a copy %s; sun_side %s, %s° more nose down %s,"
		% [count, expected, material != template, before, PITCH_STEP, after] + " the sun's +Z %s; the scene's"
		% [toward] + " material's sun_side %s then %s" % [kept, template.get_shader_parameter("sun_side")])
	world.free()


## Every uniform CloudDeck sets on its puffs is declared in the puff shader, which the puff material draws with: an
## undeclared one would be set without a word and do nothing.
func test_cloud_uniforms_exist() -> void:
	var declared := PUFF_SHADER.get_shader_uniform_list().map(func(uniform: Dictionary) -> String: return uniform.name)
	var missing := DECK_UNIFORMS.filter(func(uniform: String) -> bool: return not declared.has(uniform))
	check(missing.is_empty() and PUFF_MATERIAL.shader == PUFF_SHADER, "test_cloud_uniforms_exist",
		"set by CloudDeck %s; declared %s; missing %s; the material's shader %s" % [DECK_UNIFORMS, declared, missing,
		PUFF_MATERIAL.shader.resource_path if PUFF_MATERIAL.shader else null])


## The ocean's waves hold still: the game's sea moves them by TIME, which no seek sets, so at 0 waves an hour the sea is
## a function of the timeline alone.
func test_ocean_holds_still() -> void:
	var waves: Variant = OCEAN.get_shader_parameter("waves_per_hour")
	var shader: String = OCEAN.shader.resource_path if OCEAN.shader else ""
	check(shader == SEA_SHADER and waves is float and waves == 0.0, "test_ocean_holds_still",
		"on %s, waves_per_hour %s" % [shader, waves])


## The camera's environment shows Eve's day sky as the surface does: eve_sky.tres's colours and curves, on a procedural
## sky of its own as the background (glow would brighten a colour background about 4×), under eve_sky's ambient light,
## and one haze colour for the fog, the sky's horizon and the ground's.
func test_sky_matches_eve_sky() -> void:
	var sky: Sky = ENTRY_SKY.sky
	var material: Material = sky.sky_material if sky else null
	var procedural := material is ProceduralSkyMaterial
	var eve: ProceduralSkyMaterial = EVE_SKY.sky.sky_material
	var different := SKY_LOOK.filter(func(property: String) -> bool:
		return not procedural or material.get(property) != eve.get(property))
	different.append_array(AMBIENT.filter(func(property: String) -> bool:
		return ENTRY_SKY.get(property) != EVE_SKY.get(property)))
	var haze := ENTRY_SKY.fog_light_color
	var horizons := [material.get("sky_horizon_color"), material.get("ground_horizon_color")] if procedural else []
	check(ENTRY_SKY.background_mode == Environment.BG_SKY and procedural and material != eve and different.is_empty()
		and horizons == [haze, haze], "test_sky_matches_eve_sky", "background mode %d, sky material %s (eve_sky's own"
		% [ENTRY_SKY.background_mode, material] + " %s); differing from eve_sky %s; fog %s, horizons %s"
		% [material == eve, different, haze, horizons])


## The haze hides the far world and the glow is C's (HAZE_AND_GLOW). The fog is full at its end, as read once loaded: in
## depth mode the density is its strength there, and at 0.01 the 40 km sea's edge would stay a hard line in the haze.
func test_sky_fog_and_glow() -> void:
	var wrong := HAZE_AND_GLOW.keys().filter(func(property: String) -> bool:
		var value: Variant = ENTRY_SKY.get(property)
		var expected: Variant = HAZE_AND_GLOW[property]
		if expected is float:
			return not (value is float and is_equal_approx(value, expected))
		return typeof(value) != typeof(expected) or value != expected)
	check(wrong.is_empty(), "test_sky_fog_and_glow", "expected %s; differing: %s" % [HAZE_AND_GLOW,
		wrong.map(func(property: String) -> String: return "%s %s" % [property, ENTRY_SKY.get(property)])])


## The cutscene's world has one sun, the land's lights included: Ground/Sun, which draws its disc in the sky.
func test_one_sun() -> void:
	var world: Node = FLIGHT_WORLD.instantiate()
	var suns := world.find_children("*", "DirectionalLight3D", true, false)
	var paths := suns.map(func(sun: Node) -> String: return str(world.get_path_to(sun)))
	var sky_mode: int = suns[0].sky_mode if suns.size() == 1 else -1
	check(paths == ["Ground/Sun"] and sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY, "test_one_sun",
		"directional lights %s; sky mode %d" % [paths, sky_mode])
	world.free()


# --- The plasma: EntryPlasma, PlasmaTubeMesh, BowShock ---


## Every uniform PlasmaPart.SetShared and BowShock.Apply set is declared in bow_shock.gdshader or the include it
## includes (parsed as `uniform <type> <name>`): an undeclared one would be set without a word and do nothing. A frame
## at WARM sets each of them on both shells, and they are exactly the StringNames the two scripts cache.
func test_plasma_uniforms_exist() -> void:
	var expected := SHARED_UNIFORMS + BOW_SHOCK_UNIFORMS
	var shader := FileAccess.get_file_as_string(BOW_SHOCK_SHADER)
	var include := include_of(shader)
	var declared := uniforms_in(shader) + uniforms_in(FileAccess.get_file_as_string(include))
	var undeclared := expected.filter(func(uniform: String) -> bool: return not declared.has(uniform))
	var cached := []
	for script: String in SCRIPTS_UNIFORMS:
		cached.append_array(cached_names(FileAccess.get_file_as_string(script)))
	var unlisted := cached.filter(func(uniform: String) -> bool: return not expected.has(uniform))
	var plasma := add_plasma(root)
	plasma.Heat = WARM
	await process_frame
	var unset := []
	for material: ShaderMaterial in shell_materials(plasma):
		unset.append_array(expected.filter(func(uniform: String) -> bool:
			return material.get_shader_parameter(uniform) == null))
	check(not include.is_empty() and undeclared.is_empty() and sorted(cached) == sorted(expected)
		and shell_materials(plasma).size() == SHELLS.size() and unset.is_empty(), "test_plasma_uniforms_exist",
		"set %s; declared in the shader and %s: %s; undeclared %s; cached in the scripts %s, not set %s; left unset on"
		% [expected, include, declared, undeclared, cached, unlisted] + " a shell after a frame %s" % [unset])
	plasma.free()


## At Heat 0 (up to 0.001) both shells hide; at WARM they show, and back at 0 they hide again.
func test_no_heat_no_shells() -> void:
	var plasma := add_plasma(root)
	plasma.Heat = 0.0
	await process_frame
	var cold := shells_shown(plasma)
	plasma.Heat = WARM
	await process_frame
	var warm := shells_shown(plasma)
	plasma.Heat = 0.0
	await process_frame
	var cold_again := shells_shown(plasma)
	check(cold == [false, false] and warm == [true, true] and cold_again == [false, false], "test_no_heat_no_shells",
		"shells %s shown at Heat 0: %s; at %s: %s; at 0 again: %s" % [SHELLS, cold, WARM, warm, cold_again])
	plasma.free()


## The outer shell (a tube's defaults: P's bow shock) clears the hull all along. For each ring, every vertex of the
## Titan's Hull mesh within RING_SLAB m of the ring's z lies inside the ring's ellipse with margin:
## (x / a)² + ((y − axis) / b)² ≤ ENCLOSED, the ellipse read from the ring's own vertices. Each ring's seam vertices
## (turn 0 and turn 1) are one point, and every normal is unit length.
func test_shells_enclose_the_hull() -> void:
	var tube: Mesh = load(TUBE).new()
	var arrays := tube.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var sides: int = tube.get("Sides")
	var rings: int = tube.get("Rings")
	var hull := hull_vertices()
	var seams := [] # rings whose seam vertices are two points
	var outside := [] # [ring, hull vertex, its ellipse value] for each vertex past the margin
	var tested := 0 # hull vertices tested against a ring
	var worst := 0.0
	for ring in rings + 1:
		var points := vertices.slice(ring * (sides + 1), (ring + 1) * (sides + 1))
		if points[0] != points[sides]:
			seams.append(ring)
		var low := points[0]
		var high := points[0]
		for point in points:
			low = low.min(point)
			high = high.max(point)
		var a := (high.x - low.x) / 2.0
		var b := (high.y - low.y) / 2.0
		var axis := (high.y + low.y) / 2.0
		for vertex in hull:
			if absf(vertex.z - points[0].z) > RING_SLAB:
				continue
			tested += 1
			var value := pow(vertex.x / a, 2.0) + pow((vertex.y - axis) / b, 2.0)
			worst = maxf(worst, value)
			if value > ENCLOSED:
				outside.append([ring, vertex, value])
	var not_unit := []
	for normal in normals:
		if absf(normal.length() - 1.0) > UNIT_EPSILON:
			not_unit.append(normal)
	check(vertices.size() == (sides + 1) * (rings + 1) and normals.size() == vertices.size() and tested > 0
		and outside.is_empty() and seams.is_empty() and not_unit.is_empty(), "test_shells_enclose_the_hull",
		"%d rings of %d sides; %d hull vertices tested within %s m of a ring, the largest ellipse value %.3f (at most"
		% [rings + 1, sides, tested, RING_SLAB, worst] + " %s), outside %s; rings with an open seam %s; normals not"
		% [ENCLOSED, outside.slice(0, 5), seams] + " unit length %s of %d" % [not_unit.slice(0, 5), normals.size()])


## Ring j of a tube sits at u = (j / Rings)^1.6 along it, so the rings crowd toward the tip: with Rings 8, ring 4 is at
## u = 0.5^1.6, z = TipZ + u × Length. Its half-width is lerp(StartWidth, EndWidth, √u), its half-height that times
## lerp(HeightRatioFrom, HeightRatioTo, u), and its middle rises from AxisYFrom to AxisYTo over the front half (a
## smoothstep), as the preview's: each within MM.
func test_tube_rings() -> void:
	var tube: Mesh = load(TUBE).new()
	for property: String in TUBE_SHAPE:
		tube.set(property, TUBE_SHAPE[property])
	var vertices: PackedVector3Array = tube.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var sides: int = TUBE_SHAPE.Sides
	var points := vertices.slice(RING * (sides + 1), (RING + 1) * (sides + 1))
	var low := points[0]
	var high := points[0]
	for point in points:
		low = low.min(point)
		high = high.max(point)
	var u := pow(float(RING) / TUBE_SHAPE.Rings, RING_CROWDING)
	var width := lerpf(TUBE_SHAPE.StartWidth, TUBE_SHAPE.EndWidth, sqrt(u))
	var expected := [TUBE_SHAPE.TipZ + u * TUBE_SHAPE.Length, width,
		width * lerpf(TUBE_SHAPE.HeightRatioFrom, TUBE_SHAPE.HeightRatioTo, u),
		lerpf(TUBE_SHAPE.AxisYFrom, TUBE_SHAPE.AxisYTo, smoothstep(0.0, 0.5, u))]
	var measured := [points[0].z, (high.x - low.x) / 2.0, (high.y - low.y) / 2.0, (high.y + low.y) / 2.0]
	var off := range(expected.size()).filter(func(i: int) -> bool: return absf(measured[i] - expected[i]) > MM)
	var flat := Array(points).all(func(point: Vector3) -> bool: return point.z == points[0].z)
	var endz: float = tube.get("EndZ")
	check(vertices.size() == (sides + 1) * (TUBE_SHAPE.Rings + 1) and flat and off.is_empty()
		and is_equal_approx(endz, TUBE_SHAPE.TipZ + TUBE_SHAPE.Length), "test_tube_rings",
		"%s: ring %d at u %.4f; z, half-width, half-height, middle %s, expected %s; off by more than %s: %s; one z"
		% [TUBE_SHAPE, RING, u, measured, expected, MM, off] + " %s; EndZ %s" % [flat, endz])


## The noise wrapped around the tube takes a whole count of cells (int around), and every call to it in the plasma's
## shaders passes int(round(k * noise_scale)): a count with a fraction would leave a seam where the turn closes. The
## include's own fbm passes its int on; the calls checked are those of the shaders, at least one.
func test_wrapped_noise_counts_are_whole() -> void:
	var shader := FileAccess.get_file_as_string(BOW_SHOCK_SHADER)
	var include := FileAccess.get_file_as_string(include_of(shader))
	var taking_int := RegEx.create_from_string(TAKING_INT)
	var defined := taking_int.search_all(include).map(func(found: RegExMatch) -> String: return found.get_string(1))
	var calls := []
	var fractional := []
	for file in DirAccess.get_files_at(PLASMA_ASSETS):
		if file.get_extension() != "gdshader":
			continue
		var text := FileAccess.get_file_as_string(PLASMA_ASSETS + file)
		for noise: String in WRAPPED_NOISE:
			var at := text.find(noise + "(")
			while at >= 0:
				var count: String = call_arguments(text, at + noise.length()).back().replace(" ", "")
				calls.append("%s: %s(…, %s)" % [file, noise, count])
				if not count.begins_with(WHOLE_COUNT):
					fractional.append(calls.back())
				at = text.find(noise + "(", at + 1)
	check(sorted(defined) == sorted(WRAPPED_NOISE) and not calls.is_empty() and fractional.is_empty(),
		"test_wrapped_noise_counts_are_whole",
		"taking an int count in the include: %s; calls %s; not through %s: %s" % [defined, calls, WHOLE_COUNT,
		fractional])


## The plasma's clocks read the timeline: sought to SEEK_TO s, Seconds is SEEK_TO and Clock SEEK_TO × the look's
## FlickerSpeed (Neon's); with FlickerSpeed FLICKER_SPEED, Clock follows and Seconds stays SEEK_TO. A frame later the
## shells' fx_time and fx_seconds are the two clocks.
func test_clock_reads_the_timeline() -> void:
	var timeline := add_timeline(root)
	var plasma := add_plasma(root)
	plasma.Timeline = timeline
	plasma.Heat = WARM
	var look: Resource = plasma.Look
	var neon_speed: float = look.FlickerSpeed
	var seconds: float = plasma.Seconds
	var clock: float = plasma.Clock
	look.FlickerSpeed = FLICKER_SPEED
	var faster_seconds: float = plasma.Seconds
	var faster_clock: float = plasma.Clock
	await process_frame
	var clocks := shell_materials(plasma).map(func(material: ShaderMaterial) -> Array:
		return [material.get_shader_parameter("fx_time"), material.get_shader_parameter("fx_seconds")])
	look.FlickerSpeed = neon_speed # the look is the cached plasma_neon.tres: what later tests read
	check(seconds == SEEK_TO and absf(clock - SEEK_TO * neon_speed) <= CLOCK_EPSILON and faster_seconds == SEEK_TO
		and absf(faster_clock - SEEK_TO * FLICKER_SPEED) <= CLOCK_EPSILON
		and clocks == [[faster_clock, SEEK_TO], [faster_clock, SEEK_TO]], "test_clock_reads_the_timeline",
		"sought to %s: Seconds %s, Clock %s at FlickerSpeed %s; at %s: Seconds %s, Clock %s; the shells' fx_time and"
		% [SEEK_TO, seconds, clock, neon_speed, FLICKER_SPEED, faster_seconds, faster_clock] + " fx_seconds %s"
		% [clocks])
	plasma.free()
	timeline.free()


## The shells' brightness is the look's times the hub's: LOOK_BRIGHTNESS × BOOST.
func test_brightness_is_the_product() -> void:
	var plasma := add_plasma(root)
	plasma.Look.Brightness = LOOK_BRIGHTNESS
	plasma.Brightness = BOOST
	plasma.Heat = WARM
	await process_frame
	var values := shell_materials(plasma).map(func(material: ShaderMaterial) -> Variant:
		return material.get_shader_parameter("brightness"))
	var product := LOOK_BRIGHTNESS * BOOST
	check(values.size() == SHELLS.size() and values.all(func(value: Variant) -> bool:
		return value is float and absf(value - product) <= PRODUCT_EPSILON), "test_brightness_is_the_product",
		"look %s × hub %s: the shells' brightness %s (wanted %s)" % [LOOK_BRIGHTNESS, BOOST, values, product])
	plasma.free()


## The contact light takes the look's MidColor a frame later, and follows the look when it is edited while it plays.
func test_contact_light_takes_the_mid_color() -> void:
	var plasma := add_plasma(root)
	var light := OmniLight3D.new()
	plasma.add_child(light)
	plasma.ContactLight = light
	await process_frame
	var first := light.light_color
	var mid: Color = plasma.Look.MidColor
	plasma.Look.MidColor = NEW_MID
	await process_frame
	var edited := light.light_color
	check(first == mid and edited == NEW_MID, "test_contact_light_takes_the_mid_color",
		"the look's MidColor %s: light %s; edited to %s: light %s" % [mid, first, NEW_MID, edited])
	plasma.free()


## Each shell's own uniforms are what the scene gives it: tip_z and end_z the shape's TipZ and its TipZ + Length (the
## outer shell's defaults, INNER_SHELL's), face_point, face_clear, cover and rim the part's values, fresnel_power the
## look's. The shells hide at Heat 0.001 and show above it.
func test_bow_shock_uniform_values() -> void:
	var plasma := add_plasma(root)
	var bow: Node = plasma.get_node("BowShock")
	bow.FacePoint = FACE_POINT
	bow.FaceClear = FACE_CLEAR
	bow.Cover = COVER
	bow.Rim = RIM
	plasma.Heat = WARM
	await process_frame
	var materials := shell_materials(plasma)
	var look: Resource = plasma.Look
	var ends := [[OUTER_TIP, OUTER_TIP + OUTER_LENGTH], [INNER_SHELL.TipZ, INNER_SHELL.TipZ + INNER_SHELL.Length]]
	var wrong := []
	for i in materials.size():
		var material: ShaderMaterial = materials[i]
		var got := []
		for uniform: String in ["tip_z", "end_z", "face_point", "face_clear", "cover", "rim", "fresnel_power"]:
			got.append(material.get_shader_parameter(uniform))
		var wanted := [ends[i][0], ends[i][1], FACE_POINT, FACE_CLEAR, COVER, RIM, look.FresnelPower]
		var same := got.size() == wanted.size()
		for k in wanted.size():
			if got[k] == null:
				same = false
			elif got[k] is Vector3:
				same = same and got[k].is_equal_approx(wanted[k])
			else:
				same = same and is_equal_approx(got[k], wanted[k])
		if not same:
			wrong.append("%s: %s, wanted %s" % [SHELLS[i], got, wanted])
	plasma.Heat = COLD_HEAT
	await process_frame
	var at_threshold := shells_shown(plasma)
	plasma.Heat = COLD_HEAT * 2.0
	await process_frame
	var above := shells_shown(plasma)
	check(materials.size() == SHELLS.size() and wrong.is_empty() and at_threshold == [false, false]
		and above == [true, true], "test_bow_shock_uniform_values",
		"wrong values %s; shells shown at Heat %s: %s, at %s: %s" % [wrong, COLD_HEAT, at_threshold, COLD_HEAT * 2.0,
		above])
	plasma.free()


## Setting Outer after the shells are built draws the new shape: the shell's mesh is the new tube and its tip_z the
## new tip; Inner and the materials likewise; and an unset Outer removes its shell.
func test_bow_shock_rebuilds_a_new_shell() -> void:
	var plasma := add_plasma(root)
	var bow: Node = plasma.get_node("BowShock")
	plasma.Heat = WARM
	await process_frame
	var tube: Mesh = load(TUBE).new()
	tube.TipZ = NEW_TIP
	tube.Length = NEW_SHELL_LENGTH
	bow.Outer = tube
	var inner_tube: Mesh = load(TUBE).new()
	inner_tube.TipZ = NEW_TIP + 1.0
	bow.Inner = inner_tube
	var new_material := ShaderMaterial.new()
	new_material.shader = load(BOW_SHOCK_SHADER)
	bow.InnerMaterial = new_material
	await process_frame
	var shells := shells_of(plasma)
	var two := shells.size() == 2
	var outer: Mesh = shells[0].mesh if two else null
	var inner: Mesh = shells[1].mesh if two else null
	var outer_tip: Variant = shells[0].material_override.get_shader_parameter("tip_z") if two else null
	var inner_tip: Variant = shells[1].material_override.get_shader_parameter("tip_z") if two else null
	var inner_heat: Variant = shells[1].material_override.get_shader_parameter("heat") if two else null
	bow.Outer = null
	await process_frame
	var left := shells_of(plasma).size()
	check(outer == tube and inner == inner_tube and outer_tip == NEW_TIP and inner_tip == NEW_TIP + 1.0
		and inner_heat == WARM and left == 1, "test_bow_shock_rebuilds_a_new_shell",
		"Outer set to a tube from %s: the outer shell's mesh is it %s, its tip_z %s; Inner from %s: mesh %s, tip_z %s, "
		% [NEW_TIP, outer == tube, outer_tip, NEW_TIP + 1.0, inner == inner_tube, inner_tip]
		+ "heat %s after a new InnerMaterial; %d shell left once Outer is unset" % [inner_heat, left])
	plasma.free()


## A part follows its hub: moved from one plasma to another it draws with the other's Heat.
func test_part_follows_its_hub() -> void:
	var first := add_plasma_parts(root)
	var second := add_plasma(root)
	first.Heat = WARM
	second.Heat = OTHER_HEAT
	var wake: Node = first.get_node("Wake")
	wake.Trail = WARM
	await process_frame
	var drawn := drawn_of(wake)
	var before: Variant = drawn.material_override.get_shader_parameter("heat") if drawn else null
	first.remove_child(wake)
	second.add_child(wake)
	await process_frame
	var after: Variant = drawn.material_override.get_shader_parameter("heat") if drawn else null
	check(before == WARM and is_equal_approx(after, OTHER_HEAT), "test_part_follows_its_hub",
		"the wake under a plasma at Heat %s draws with %s; moved under one at %s: %s" % [WARM, before, OTHER_HEAT,
		after])
	first.free()
	second.free()


# --- The plasma's wake, flare and sparks: PlasmaWake, HeadFlare, PlasmaSparks ---


## With the plasma hot, Trail 0, Size 0 and Amount 0 hide the wake's tube, the flare's quad and the sparks' streaks;
## at WARM each shows, and back at 0 each hides again.
func test_trail_amount_flare_zero_hide() -> void:
	var plasma := add_plasma_parts(root)
	plasma.Heat = WARM
	await process_frame
	var idle := parts_shown(plasma)
	set_levels(plasma, WARM)
	await process_frame
	var up := parts_shown(plasma)
	set_levels(plasma, 0.0)
	await process_frame
	var down := parts_shown(plasma)
	var none := [false, false, false]
	check(idle == none and up == [true, true, true] and down == none, "test_trail_amount_flare_zero_hide",
		"%s shown (by %s) at Heat %s, each at 0: %s; at %s: %s; at 0 again: %s" % [LEVELS.keys(), LEVELS.values(), WARM,
		idle, WARM, up, down])
	plasma.free()


## The sparks' streaks are one MultiMesh that their shader places, so their culling box is set by hand: it holds the
## bow shock's box (a tube's defaults, the outer shell, where the sparks start) and that box moved Lifetime × SpeedMax
## along +Z (as far back as the fastest flies in a life), within MM; at the defaults, then at SPARK_LIFETIME and
## SPARK_SPEED.
func test_sparks_box_holds_them() -> void:
	var plasma := add_plasma_parts(root)
	var sparks: Node = plasma.get_node("Sparks")
	var streaks := drawn_of(sparks)
	var shock: AABB = load(TUBE).new().get_aabb()
	var boxes := []
	var held := []
	for setting: Array in [[sparks.Lifetime, sparks.SpeedMax], [SPARK_LIFETIME, SPARK_SPEED]]:
		sparks.Lifetime = setting[0]
		sparks.SpeedMax = setting[1]
		var box: AABB = streaks.custom_aabb if streaks else AABB()
		var flown := AABB(shock.position + Vector3(0, 0, setting[0] * setting[1]), shock.size)
		boxes.append(box)
		held.append(box.grow(MM).encloses(shock) and box.grow(MM).encloses(flown))
	check(streaks is MultiMeshInstance3D and held == [true, true], "test_sparks_box_holds_them",
		"streaks %s; the bow shock %s; Lifetime × SpeedMax at the defaults and at %s × %s: boxes %s, holding the bow"
		% [streaks, shock, SPARK_LIFETIME, SPARK_SPEED, boxes] + " shock and its flight %s" % [held])
	plasma.free()


## Every uniform the wake, the flare and the sparks set is declared in the part's shader or the include it includes
## (parsed as `uniform <type> <name>`): SetShared's and the part's own, which are exactly the StringNames its script
## caches. A frame with every part shown sets each of them on the material the part draws with.
func test_part_uniforms_exist() -> void:
	var plasma := add_plasma_parts(root)
	plasma.Heat = WARM
	set_levels(plasma, WARM)
	await process_frame
	var found := []
	var wrong := []
	for part: String in PARTS:
		var shader := FileAccess.get_file_as_string(PARTS[part][1])
		var own: Array = PARTS[part][2]
		var expected := SHARED_UNIFORMS + own
		var include := include_of(shader)
		var declared := uniforms_in(shader)
		if not include.is_empty():
			declared += uniforms_in(FileAccess.get_file_as_string(include))
		var undeclared := expected.filter(func(uniform: String) -> bool: return not declared.has(uniform))
		var cached := cached_names(FileAccess.get_file_as_string(PARTS[part][0]))
		var drawn := drawn_of(plasma.get_node(part))
		var material: ShaderMaterial = drawn.material_override if drawn else null
		var unset := expected.filter(func(uniform: String) -> bool:
			return material == null or material.get_shader_parameter(uniform) == null)
		found.append("%s: %s" % [part, declared])
		if include.is_empty() or not undeclared.is_empty() or sorted(cached) != sorted(own) or not unset.is_empty():
			wrong.append("%s: include %s, undeclared %s, cached %s (wanted %s), left unset after a frame %s"
				% [part, include, undeclared, cached, own, unset])
	plasma.free()
	# The hull's and the canopy's glow draw on the Titan's own meshes, so they are read in the ship.
	var ship := add_ship(root)
	var ship_plasma := ship.get_node("Body/Plasma")
	ship_plasma.Heat = WARM
	ship_part(ship, "CanopyGlow").Glow = WARM
	await process_frame
	for glow: Array in [["HullGlow", HULL_GLOW, HULL_SHADER, HULL_UNIFORMS, HULL_COPY],
			["CanopyGlow", CANOPY_GLOW, CANOPY_SHADER, CANOPY_UNIFORMS, GLASS_COPY]]:
		var shader := FileAccess.get_file_as_string(glow[2])
		var own: Array = glow[3]
		var expected := SHARED_UNIFORMS + own
		var include := include_of(shader)
		var declared := uniforms_in(shader)
		if not include.is_empty():
			declared += uniforms_in(FileAccess.get_file_as_string(include))
		var undeclared := expected.filter(func(uniform: String) -> bool: return not declared.has(uniform))
		var cached := cached_names(FileAccess.get_file_as_string(glow[1]))
		var copies := copies_of(ship, glow[4])
		var unset := []
		for copy: MeshInstance3D in copies:
			var material: ShaderMaterial = copy.material_override
			unset.append_array(expected.filter(func(uniform: String) -> bool:
				return material == null or material.get_shader_parameter(uniform) == null))
		found.append("%s: %s" % [glow[0], declared])
		if include.is_empty() or not undeclared.is_empty() or sorted(cached) != sorted(own) or copies.is_empty() \
				or not unset.is_empty():
			wrong.append("%s: include %s, undeclared %s, cached %s (wanted %s), %d copies, left unset after a frame %s"
				% [glow[0], include, undeclared, cached, own, copies.size(), unset])
	check(wrong.is_empty(), "test_part_uniforms_exist", "declared %s; wrong: %s" % [found, wrong])
	ship.free()


## The sparks are drawn, not simulated: nothing below the plasma, internal children included, is a CPUParticles3D or a
## GPUParticles3D. The sparks are one MultiMeshInstance3D of Count quads, each at the sparks' node (identity) until the
## shader places it.
func test_sparks_have_no_simulation() -> void:
	var plasma := add_plasma_parts(root)
	var below := descendants(plasma)
	var simulated := below.filter(func(node: Node) -> bool: return node is CPUParticles3D or node is GPUParticles3D)
	var sparks: Node = plasma.get_node("Sparks")
	var streaks := drawn_of(sparks)
	var multimesh: MultiMesh = (streaks as MultiMeshInstance3D).multimesh if streaks is MultiMeshInstance3D else null
	var count := multimesh.instance_count if multimesh else -1
	var moved := range(maxi(count, 0)).filter(func(i: int) -> bool:
		return multimesh.get_instance_transform(i) != Transform3D.IDENTITY)
	check(simulated.is_empty() and count == sparks.Count and moved.is_empty(), "test_sparks_have_no_simulation",
		"%d nodes below the plasma, simulated %s; the sparks drawn by %s, %d quads of Count %d, not at the node %s"
		% [below.size(), simulated, streaks, count, sparks.Count, moved])
	plasma.free()


## The sparks keep real time whatever the look's flicker speed: sought to SEEK_TO s, at FlickerSpeed NEON_FLICKER and
## then FLICKER_SPEED, their fx_seconds is SEEK_TO both times while their fx_time follows the speed; their shader's
## code (comments left out) reads fx_seconds and never fx_time.
func test_sparks_use_real_seconds() -> void:
	var timeline := add_timeline(root)
	var plasma := add_plasma_parts(root)
	plasma.Timeline = timeline
	plasma.Heat = WARM
	var sparks: Node = plasma.get_node("Sparks")
	sparks.Amount = WARM
	var streaks := drawn_of(sparks)
	var clocks := []
	for speed: float in [NEON_FLICKER, FLICKER_SPEED]:
		plasma.Look.FlickerSpeed = speed
		await process_frame
		var material: ShaderMaterial = streaks.material_override if streaks else null
		clocks.append([material.get_shader_parameter("fx_seconds"), material.get_shader_parameter("fx_time")]
			if material else [])
	plasma.Look.FlickerSpeed = NEON_FLICKER # the look is the cached plasma_neon.tres: what later tests read
	var code := code_of(FileAccess.get_file_as_string(SPARKS_SHADER))
	var real := clocks.all(func(pair: Array) -> bool: return pair.size() == 2 and pair[0] == SEEK_TO)
	var flowing: bool = clocks.size() == 2 and clocks[0].size() == 2 and clocks[1].size() == 2 \
		and absf(clocks[0][1] - SEEK_TO * NEON_FLICKER) <= CLOCK_EPSILON \
		and absf(clocks[1][1] - SEEK_TO * FLICKER_SPEED) <= CLOCK_EPSILON
	check(real and flowing and code.contains("fx_seconds") and not code.contains("fx_time"),
		"test_sparks_use_real_seconds", "sought to %s: fx_seconds and fx_time at FlickerSpeed %s and %s: %s; the"
		% [SEEK_TO, NEON_FLICKER, FLICKER_SPEED, clocks] + " shader reads fx_seconds %s, fx_time %s"
		% [code.contains("fx_seconds"), code.contains("fx_time")])
	plasma.free()
	timeline.free()


## The sparks start on the bow shock's outer shell as the scene draws it: with a BowShock beside them, their shock_*
## uniforms are its Outer's (TipZ, EndZ, width); with none, a tube's defaults.
func test_sparks_start_on_the_bow_shock() -> void:
	var plasma := make_plasma()
	var bow := make_bow_shock()
	var tube: Mesh = load(TUBE).new()
	tube.TipZ = NEW_TIP
	tube.Length = NEW_SHELL_LENGTH
	tube.EndWidth = NEW_WIDTH
	bow.set("Outer", tube)
	plasma.add_child(bow)
	var sparks: Node3D = load(SPARKS).new()
	var material := ShaderMaterial.new()
	material.shader = load(SPARKS_SHADER)
	sparks.set("Material", material)
	plasma.add_child(sparks)
	root.add_child(plasma)
	var bare := add_plasma_parts(root)
	await process_frame
	var drawn := drawn_of(sparks)
	var set_up: ShaderMaterial = drawn.material_override if drawn else null
	var got := []
	for uniform: String in ["shock_tip_z", "shock_end_z", "shock_width"]:
		got.append(set_up.get_shader_parameter(uniform) if set_up else null)
	var default_tube: Mesh = load(TUBE).new()
	var bare_drawn := drawn_of(bare.get_node("Sparks"))
	var bare_material: ShaderMaterial = bare_drawn.material_override if bare_drawn else null
	var bare_tip: Variant = bare_material.get_shader_parameter("shock_tip_z") if bare_material else null
	check(got.size() == 3 and got[0] == NEW_TIP and got[1] == NEW_TIP + NEW_SHELL_LENGTH
		and got[2] == Vector2(tube.StartWidth, NEW_WIDTH) and bare_tip == default_tube.TipZ,
		"test_sparks_start_on_the_bow_shock", "the bow shock's Outer from %s to %s with its end %s wide: the sparks' "
		% [NEW_TIP, NEW_TIP + NEW_SHELL_LENGTH, NEW_WIDTH] + "shock_tip_z, shock_end_z, shock_width %s; with the "
		% [got] + "default Outer the sparks' tip %s (the default's %s)" % [bare_tip, default_tube.TipZ])
	plasma.free()
	bare.free()


## A spark that starts again is faded in, not popped in: in the shader the brightness for the spark's age, t of its
## life, is multiplied by a smoothstep rising from 0 at t = 0, so it is 0 the instant it respawns.
func test_sparks_fade_in() -> void:
	var code := code_of(FileAccess.get_file_as_string(SPARKS_SHADER))
	var pattern := RegEx.create_from_string("life\\s*=[^;]*smoothstep\\(\\s*0\\.0\\s*,[^;]*t\\s*\\)")
	var fades := pattern.search(code) != null
	check(fades, "test_sparks_fade_in", "the shader's life is faded in from 0 at the start of a spark's life: %s"
		% [fades])


## The flare keeps the preview's pull, up to 12 m toward the camera, and sizes its quad by the depth it is drawn at over
## the projection's focal entry, which is negative under Compatibility: the code divides by its floored absolute value
## and reads it no other way. A scan of the shader's code, comments and whitespace left out; the flare's size on screen
## is checked against the preview by the look test and the render proof.
func test_flare_keeps_the_pull() -> void:
	var code := code_of(FileAccess.get_file_as_string(FLARE_SHADER))
	var reads := code.count(FOCAL)
	var floored := code.count(FLOORED_FOCAL)
	check(code.contains(PULL) and code.contains("/" + FLOORED_FOCAL) and reads > 0 and reads == floored,
		"test_flare_keeps_the_pull", "pulls by %s: %s; divides by %s: %s; reads %s %d times, %d of them floored"
		% [PULL, code.contains(PULL), FLOORED_FOCAL, code.contains("/" + FLOORED_FOCAL), FOCAL, reads, floored])


## The wake's tube runs from its TipZ to TipZ + the wake's Length (P's wake: 0.5 m to 460.5 m), and a new Length
## reshapes it at once.
func test_wake_reaches_its_length() -> void:
	var plasma := add_plasma_parts(root)
	var wake: Node = plasma.get_node("Wake")
	var drawn := drawn_of(wake)
	var tube: Mesh = (drawn as MeshInstance3D).mesh if drawn is MeshInstance3D else null
	var length: float = wake.Length
	var first: float = tube.get("EndZ") if tube else NAN
	wake.Length = NEW_LENGTH
	var second: float = tube.get("EndZ") if tube else NAN
	check(length == WAKE_LENGTH and is_equal_approx(first, WAKE_TUBE.TipZ + WAKE_LENGTH)
		and is_equal_approx(second, WAKE_TUBE.TipZ + NEW_LENGTH), "test_wake_reaches_its_length",
		"the wake %s m long: its tube from %s to %s m; %s m long: to %s m" % [length, WAKE_TUBE.TipZ, first,
		NEW_LENGTH, second])
	plasma.free()


## A CinemaOverlay named Overlay under parent, ready: its rects built, its first frame still to come.
func add_overlay(parent: Node) -> Node:
	var overlay: Node = load(OVERLAY).new()
	overlay.name = "Overlay"
	parent.add_child(overlay)
	return overlay


func rect(overlay: Node, rect_name: String) -> ColorRect:
	return overlay.get_node(rect_name) as ColorRect


## The names of the overlay's rects that are shown, in draw order.
func shown(overlay: Node) -> Array:
	return RECTS.filter(func(rect_name: String) -> bool: return rect(overlay, rect_name).visible)


## Flash's alpha, Fade and Letterbox.
func values_of(overlay: Node) -> Array:
	var flash: Color = overlay.get("Flash")
	return [flash.a, overlay.get("Fade"), overlay.get("Letterbox")]


## A CutsceneCamera named Camera under parent, ready: placed at its shot, its first frame still to come.
func add_camera(parent: Node) -> Node:
	var camera: Node = load(CAMERA).new()
	camera.name = "Camera"
	parent.add_child(camera)
	return camera


## A FlightWorld named World under parent, with an empty Ground, ready: its first frame still to come.
func add_world(parent: Node) -> Node3D:
	var world: Node3D = load(WORLD).new()
	world.name = "World"
	var ground := Node3D.new()
	ground.name = "Ground"
	world.add_child(ground)
	world.set("Ground", ground)
	parent.add_child(world)
	return world


## Where a point on the sea AHEAD metres ahead of the ship is, in the ship's space (the world's parent here: the ship
## sits at its origin, nose toward -Z). In ground space the ship is over
## (-IslandOffset.x, -(IslandOffset.y + Distance)).
func sea_ahead(world: Node3D) -> Vector3:
	var offset: Vector2 = world.get("IslandOffset")
	var distance: float = world.get("Distance")
	var ground: Node3D = world.get("Ground")
	return ground.to_global(Vector3(-offset.x, 0.0, -(offset.y + distance) - AHEAD))


## The physics space a collision object is in: an empty RID when it is in none.
func space_of(node: CollisionObject3D) -> RID:
	if node is Area3D:
		return PhysicsServer3D.area_get_space(node.get_rid())
	return PhysicsServer3D.body_get_space(node.get_rid())


## The scene's deck under world (an instance out of the tree, so it never builds), left with only its own clouds, each
## shrunk to a point: a POINT_PUFF puff is within CENTRE_SLACK of its cloud's centre, and the deck draws the same
## numbers whatever the puffs' size, so every cloud stays where the scene has it. The low clouds and the dive cloud are
## placed by hand: the low ones are dropped, the dive cloud sent FAR_AWAY.
func deck_clouds_only(world: Node) -> Node:
	var deck := world.get_node("Ground/Clouds")
	deck.set("PuffSize", POINT_PUFF)
	deck.set("LowClouds", PackedVector3Array())
	deck.set("DiveCloud", FAR_AWAY)
	return deck


## The deck's puffs by group, [deck, low, dive], each in PuffTransforms()'s order. To tell them apart it moves every low
## cloud by LOW_AWAY and sends the dive cloud FAR_AWAY (both placed by hand, so their shapes stay), which leaves the
## deck's own clouds within FAR_X of the origin.
func groups_of(probe: Object, deck: Node) -> Array:
	var low: PackedVector3Array = deck.get("LowClouds")
	for i in low.size():
		low[i] += LOW_AWAY
	deck.set("LowClouds", low)
	deck.set("DiveCloud", FAR_AWAY)
	var puffs: Array = probe.PuffTransforms(deck)
	return [puffs.filter(func(puff: Transform3D) -> bool: return absf(puff.origin.x) < FAR_X),
		puffs.filter(func(puff: Transform3D) -> bool: return puff.origin.x <= -FAR_X),
		puffs.filter(func(puff: Transform3D) -> bool: return puff.origin.x >= FAR_X)]


## Whether every basis entry and origin coordinate of a and b differ by at most epsilon.
func near(a: Transform3D, b: Transform3D, epsilon: float) -> bool:
	for gap: Vector3 in [a.basis.x - b.basis.x, a.basis.y - b.basis.y, a.basis.z - b.basis.z, a.origin - b.origin]:
		var size := gap.abs()
		if size[size.max_axis_index()] > epsilon:
			return false
	return true


## The value at path (a node path and its property) from start to end, linear, over RAMP_FRAMES frames.
func make_ramp(path: NodePath, start: Variant, end: Variant) -> Animation:
	var ramp := Animation.new()
	ramp.length = float(RAMP_FRAMES) / FPS
	var track := ramp.add_track(Animation.TYPE_VALUE)
	ramp.track_set_path(track, path)
	ramp.track_insert_key(track, 0.0, start)
	ramp.track_insert_key(track, ramp.length, end)
	return ramp


## The names of those of the nodes that are processing, in their order.
func processing_in(nodes: Array) -> Array:
	return nodes.filter(func(node: Node) -> bool: return node.is_processing()).map(func(node: Node) -> String:
		return node.name)


## Every Titan node the glows read resolves under the ship's Titan by the glb's own name; after _Ready the hull glow has
## built 6 internal copies (the hull, the four engines and the hatch) and the canopy glow 1 (the glass); and nothing is
## logged (the harness fails the test on any error).
func test_titan_parts_found() -> void:
	var ship := add_ship(root)
	var titan := ship.get_node("Body/Titan")
	var missing := TITAN_NODES.filter(func(node_name: String) -> bool: return titan.get_node_or_null(node_name) == null)
	var hull := copies_of(ship, HULL_COPY)
	var glass := copies_of(ship, GLASS_COPY)
	var hull_parents := hull.map(func(copy: Node) -> String: return copy.get_parent().name)
	check(missing.is_empty() and sorted(hull_parents) == sorted(HULL_MESHES) and glass.size() == 1
		and glass[0].get_parent().name == "Glass", "test_titan_parts_found",
		"missing under Titan %s; %d hull copies, on %s; %d glass copies" % [missing, hull.size(), hull_parents,
		glass.size()])
	ship.free()


## A second Titan (a plain glb instance) in the tree is untouched by the ship's glows: with Heat 1, Glow 1 and
## CabinLights 0 over 10 frames, its cabin lights' energies and its cockpit's surface materials (the same objects, the
## same emission energies) are what they were, while the ship's own cabin lights are out.
func test_second_titan_unchanged() -> void:
	var ship := add_ship(root)
	var other := TITAN.instantiate()
	root.add_child(other)
	var before := titan_cabin(other)
	ship.get_node("Body/Plasma").Heat = 1.0
	var canopy := ship_part(ship, "CanopyGlow")
	canopy.Glow = 1.0
	canopy.CabinLights = 0.0
	for frame in 10:
		await process_frame
	var after := titan_cabin(other)
	var own := CABIN_LIGHTS.map(func(light: String) -> float:
		return ship.get_node("Body/Titan/" + light).light_energy)
	check(before == after and own.all(func(energy: float) -> bool: return energy == 0.0),
		"test_second_titan_unchanged", "the other Titan's cabin before %s, after %s; the ship's own cabin lights %s"
		% [before, after, own])
	other.free()
	ship.free()


## The cabin is lit by the cabin lights only, in the editor and the game. Not yet in the tree (no _Ready has run) the
## cockpit mesh is already on layer 20 only: the scene saves it. In the tree the cockpit and every astronaut mesh are on
## layer 20 only, the key, fill and alarm lights cull layer 20 only, and the hull light layer 1 only.
func test_cabin_layers() -> void:
	var ship: Node3D = load(SHIP).instantiate()
	var saved: int = ship.get_node("Body/Titan/Cockpit").layers
	root.add_child(ship)
	await process_frame
	var cockpit: int = ship.get_node("Body/Titan/Cockpit").layers
	var astronaut := descendants(ship.get_node("Body/Pilot")).filter(func(node: Node) -> bool:
		return node is MeshInstance3D)
	var off_layer := astronaut.filter(func(mesh: MeshInstance3D) -> bool: return mesh.layers != CABIN_LAYER)
	var masks := {}
	for light: String in ["CanopyGlow/KeyLight", "CanopyGlow/FillLight", "AlertLamp/Lamp", "HullGlow/HullLight"]:
		masks[light] = ship.get_node("Body/Plasma/" + light).light_cull_mask
	check(saved == CABIN_LAYER and cockpit == CABIN_LAYER and not astronaut.is_empty() and off_layer.is_empty()
		and masks["CanopyGlow/KeyLight"] == CABIN_LAYER and masks["CanopyGlow/FillLight"] == CABIN_LAYER
		and masks["AlertLamp/Lamp"] == CABIN_LAYER and masks["HullGlow/HullLight"] == OUTSIDE_LAYER,
		"test_cabin_layers", "the cockpit's layers %s before the tree, %s in it; %d astronaut meshes, not on layer 20"
		% [saved, cockpit, astronaut.size()] + " only: %s; the lights' cull masks %s" % [off_layer, masks])
	ship.free()


## At Heat 0 the hull's six copies hide; at Glow 0 the glass's copy hides, whatever the Heat; at Heat WARM and Glow
## WARM they show.
func test_zero_hides_the_glow() -> void:
	var ship := add_ship(root)
	var plasma := ship.get_node("Body/Plasma")
	var canopy := ship_part(ship, "CanopyGlow")
	var states := []
	for levels: Array in [[0.0, 0.0], [WARM, 0.0], [0.0, WARM], [WARM, WARM]]:
		plasma.Heat = levels[0]
		canopy.Glow = levels[1]
		await process_frame
		var hull := copies_of(ship, HULL_COPY).map(func(copy: MeshInstance3D) -> bool: return copy.visible)
		var glass := copies_of(ship, GLASS_COPY).map(func(copy: MeshInstance3D) -> bool: return copy.visible)
		states.append([hull.all(func(shown: bool) -> bool: return shown) and hull.size() == HULL_MESHES.size(),
			hull.all(func(shown: bool) -> bool: return not shown) and hull.size() == HULL_MESHES.size(),
			glass == [true], glass == [false]])
	# [Heat, Glow]: hull all shown / all hidden, glass shown / hidden.
	check(states[0] == [false, true, false, true] and states[1] == [true, false, false, true]
		and states[2] == [false, true, true, false] and states[3] == [true, false, true, false],
		"test_zero_hides_the_glow", "at (Heat, Glow) (0, 0), (%s, 0), (0, %s), (%s, %s) the hull copies shown, hidden "
		% [WARM, WARM, WARM, WARM] + "and the glass copy shown, hidden: %s" % [states])
	ship.free()


## A Titan missing the hull's meshes is one error naming them, also when the material is not set.
func test_hull_glow_reports_a_missing_name() -> void:
	var counts := []
	for material: bool in [false, true]:
		var plasma: Node = load(PLASMA).new()
		var glow: Node3D = load(HULL_GLOW).new()
		var bare := Node3D.new()
		glow.set("Titan", bare)
		if material:
			glow.set("Material", ShaderMaterial.new())
		plasma.add_child(glow)
		logged.take()
		root.add_child(plasma)
		counts.append(logged.take())
		plasma.free()
		bare.free()
	var one := "the engine logged 1 errors or warnings"
	check(counts.size() == 2 and counts[0].contains(one) and counts[1].contains(one),
		"test_hull_glow_reports_a_missing_name", "a bare Titan, without and with a Material: %s" % [counts])


## CabinLights is written to the Titan's cabin when it changes, not every frame: a cabin light set by hand after the
## first frame keeps its value until CabinLights changes again, and then follows it.
func test_cabin_lights_apply_when_they_change() -> void:
	var ship := add_ship(root)
	var canopy := ship_part(ship, "CanopyGlow")
	var light: Light3D = ship.get_node("Body/Titan/CockpitLight")
	var built := light.light_energy
	canopy.CabinLights = HALF
	await process_frame
	var dimmed := light.light_energy
	light.light_energy = HAND_SET
	await process_frame
	var kept := light.light_energy
	canopy.CabinLights = 0.0
	await process_frame
	var out := light.light_energy
	check(is_equal_approx(dimmed, built * HALF) and kept == HAND_SET and out == 0.0,
		"test_cabin_lights_apply_when_they_change", "the cockpit light as built %s, at CabinLights %s: %s; set to %s "
		% [built, HALF, dimmed, HAND_SET] + "by hand, a frame later: %s; at CabinLights 0: %s" % [kept, out])
	ship.free()


## The lamp blinks in real seconds: with Alert 1, sampled every 1/FPS s of the timeline over BLINK_SECONDS, its energy
## changes level every HALF_BLINK s within one sample, at the look's FlickerSpeed 1.3 and again at 2.
func test_lamp_blinks_in_real_seconds() -> void:
	var ship := add_ship(root)
	var timeline := add_timeline(root)
	ship.get_node("Body/Plasma").Timeline = timeline
	var lamp := ship_part(ship, "AlertLamp")
	lamp.Alert = 1.0
	var runs := []
	for speed: float in [NEON_FLICKER, FLICKER_SPEED]:
		ship.get_node("Body/Plasma").Look.FlickerSpeed = speed
		var changes := []
		var last := -1.0
		for step in int(BLINK_SECONDS * FPS) + 1:
			var at := float(step) / FPS
			timeline.seek(at, true)
			await process_frame
			var energy: float = ship.get_node("Body/Plasma/AlertLamp/Lamp").light_energy
			if last >= 0.0 and not is_equal_approx(energy, last):
				changes.append(at)
			last = energy
		runs.append(changes)
	ship.get_node("Body/Plasma").Look.FlickerSpeed = NEON_FLICKER # the cached plasma_neon.tres: what later tests read
	var off_beat := []
	for changes: Array in runs:
		for at: float in changes:
			var nearest := roundf(at / HALF_BLINK) * HALF_BLINK
			if absf(at - nearest) > 1.0 / FPS + EPSILON:
				off_beat.append(at)
	check(runs[0].size() == BLINK_CHANGES and runs[1].size() == BLINK_CHANGES and off_beat.is_empty(),
		"test_lamp_blinks_in_real_seconds", "level changes over %s s at FlickerSpeed %s: %s; at %s: %s; off the beat of"
		% [BLINK_SECONDS, NEON_FLICKER, runs[0], FLICKER_SPEED, runs[1]] + " %s s: %s" % [HALF_BLINK, off_beat])
	ship.free()
	timeline.free()


## At Buffet 0 the ship's body is exactly where it is saved, whatever the timeline's position; at Buffet 1 it moves.
func test_buffet_zero_is_still() -> void:
	var ship := add_ship(root)
	var timeline := add_timeline(root)
	var body: Node3D = ship.get_node("Body")
	body.Timeline = timeline
	body.Buffet = 0.0
	var moved := []
	for at: float in STILL_AT:
		timeline.seek(at, true)
		await process_frame
		if body.transform != Transform3D.IDENTITY:
			moved.append(at)
	body.Buffet = 1.0
	timeline.seek(STILL_AT[2], true)
	await process_frame
	check(moved.is_empty() and body.transform != Transform3D.IDENTITY, "test_buffet_zero_is_still",
		"at Buffet 0 the body moved at %s s; at Buffet 1 its transform is %s" % [moved, body.transform])
	ship.free()
	timeline.free()


## No light of the ship is ever hidden (a light shown or hidden mid-run changes the shaders and stalls a frame): at
## Heat 0 and 1, with the alert, the glow and the cabin lights at both ends, every light is visible, its energy
## whatever it is, and no omni or spot light casts a shadow.
func test_lights_stay_shown() -> void:
	var ship := add_ship(root)
	var lights := descendants(ship).filter(func(node: Node) -> bool: return node is Light3D)
	var canopy := ship_part(ship, "CanopyGlow")
	var problems := []
	for level: float in [0.0, 1.0]:
		ship.get_node("Body/Plasma").Heat = level
		ship_part(ship, "AlertLamp").Alert = level
		canopy.Glow = level
		canopy.CabinLights = 1.0 - level
		await process_frame
		for light: Light3D in lights:
			var casts: bool = (light is OmniLight3D or light is SpotLight3D) and light.shadow_enabled
			if not light.is_visible_in_tree() or casts:
				problems.append("%s at %s" % [ship.get_path_to(light), level])
	check(lights.size() == SHIP_LIGHTS and problems.is_empty(), "test_lights_stay_shown",
		"%d lights, wanted %d; hidden or casting shadows: %s" % [lights.size(), SHIP_LIGHTS, problems])
	ship.free()


## The ship is a prop with no physics: nothing under it is a CollisionObject3D.
func test_no_ship_physics() -> void:
	var ship := add_ship(root)
	var bodies := descendants(ship).filter(func(node: Node) -> bool: return node is CollisionObject3D)
	check(bodies.is_empty(), "test_no_ship_physics", "%d collision objects under the ship: %s" % [bodies.size(),
		bodies])
	ship.free()


## After WarmedUp, every material a GeometryInstance3D under the Stage draws at 1, 6.8, 10.5 and 13 s while visible in
## the tree (its override, else its surface's override, else its mesh's material) is in what Gather() returned, which
## keeps the hidden instances; and every gathered material drawn at none of the four moments belongs only to instances
## hidden at all four (Land's Sea, with sea_material.tres), so an unexplained extra fails.
func test_warmup_gathers_every_material() -> void:
	var scene: Node = load(EVE_ENTRY).instantiate()
	root.add_child(scene)
	await await_warmup(scene)
	var gathered: Array = scene.get_node("Warmup").Gather()
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	timeline.assigned_animation = "opening"
	var instances := scene.get_node("Stage").find_children("*", "GeometryInstance3D", true, false)
	var drawn := []
	var ever_shown := []
	for time: float in GATHER_TIMES:
		timeline.seek(time, true)
		await process_frame
		await process_frame
		for instance: GeometryInstance3D in instances:
			if instance.is_visible_in_tree():
				ever_shown.append(instance)
				for material: Material in materials_drawn_by(instance):
					if not drawn.has(material):
						drawn.append(material)
	var missing := []
	for material: Material in drawn:
		if not gathered.has(material):
			missing.append(material)
	var extra := []
	var hidden_only := 0
	for material: Material in gathered:
		if drawn.has(material):
			continue
		var users := instances.filter(func(instance: GeometryInstance3D) -> bool:
			return materials_drawn_by(instance).has(material))
		if users.is_empty() or users.any(func(instance: GeometryInstance3D) -> bool: return ever_shown.has(instance)):
			extra.append(material)
		else:
			hidden_only += 1
	check(not gathered.is_empty() and drawn.size() >= 10 and missing.is_empty() and extra.is_empty()
		and hidden_only >= 1, "test_warmup_gathers_every_material",
		"%d gathered, %d drawn at %s s; drawn but not gathered %s; gathered, not drawn, and not only of hidden "
		% [gathered.size(), drawn.size(), GATHER_TIMES, missing] + "instances %s; %d gathered for hidden instances only"
		% [extra, hidden_only])
	scene.free()
	await process_frame
	stop_effects()


## A warm-up gathers a material once however it is drawn: by a mesh's surface, a surface's override, an instance's
## override, an overlay on top, or a MultiMesh's mesh; and nothing from an instance with no mesh, a mesh with no
## material or a MultiMeshInstance3D without a MultiMesh.
func test_warmup_gathers_each_way_of_drawing() -> void:
	var warmup: Node = load(WARMUP).new()
	var stage := Node3D.new()
	warmup.Stage = stage
	var surface := StandardMaterial3D.new()
	var overlay := StandardMaterial3D.new()
	var overriding := StandardMaterial3D.new()
	var surface_override := StandardMaterial3D.new()
	var instanced := StandardMaterial3D.new()
	var by_mesh := MeshInstance3D.new()
	by_mesh.mesh = QuadMesh.new()
	by_mesh.mesh.material = surface
	by_mesh.material_overlay = overlay
	var by_override := MeshInstance3D.new()
	by_override.mesh = by_mesh.mesh
	by_override.material_override = overriding
	var by_surface_override := MeshInstance3D.new()
	by_surface_override.mesh = by_mesh.mesh
	by_surface_override.set_surface_override_material(0, surface_override)
	var by_multimesh := MultiMeshInstance3D.new()
	by_multimesh.multimesh = MultiMesh.new()
	by_multimesh.multimesh.mesh = QuadMesh.new()
	by_multimesh.multimesh.mesh.material = instanced
	var by_shared_multimesh := MultiMeshInstance3D.new()
	by_shared_multimesh.multimesh = MultiMesh.new()
	by_shared_multimesh.multimesh.mesh = by_mesh.mesh
	var empty := [MeshInstance3D.new(), MultiMeshInstance3D.new(), MeshInstance3D.new()]
	empty[2].mesh = QuadMesh.new()
	for instance: Node in [by_mesh, by_override, by_surface_override, by_multimesh, by_shared_multimesh] + empty:
		stage.add_child(instance)
	var gathered: Array = warmup.Gather()
	var wanted := [surface, overlay, overriding, surface_override, instanced]
	var same := gathered.size() == wanted.size() and wanted.all(func(material: Material) -> bool:
		return gathered.has(material))
	warmup.free()
	stage.free()
	check(same, "test_warmup_gathers_each_way_of_drawing",
		"%d materials gathered, %d wanted, each once: %s" % [gathered.size(), wanted.size(), same])


## What an instance draws: its override, else for each surface its override or its mesh's material (a MultiMesh's
## mesh for a MultiMeshInstance3D).
func materials_drawn_by(instance: GeometryInstance3D) -> Array:
	var found := []
	if instance.material_overlay != null:
		found.append(instance.material_overlay)
	if instance.material_override != null:
		found.append(instance.material_override)
		return found
	if instance is MeshInstance3D and instance.mesh != null:
		for surface in instance.mesh.get_surface_count():
			found.append(instance.get_active_material(surface))
	elif instance is MultiMeshInstance3D and instance.multimesh != null and instance.multimesh.mesh != null:
		for surface in instance.multimesh.mesh.get_surface_count():
			found.append(instance.multimesh.mesh.surface_get_material(surface))
	return found.filter(func(material: Material) -> bool: return material != null)


## DrawPoint, in world space, is within omni_range of every OmniLight3D under the Stage that is not the Titan's own
## (ContactLight, HullLight, KeyLight, FillLight, AlertLamp's Lamp), within spot_range and the cone of every such
## SpotLight3D, and within omni_range of at least one of the Titan's own cabin lights. The Titan's lights are treated
## apart: CorridorLight's and DashboardLight's ranges do not overlap, so no point is inside both, and the shader
## variants depend on the light types that reach a material, not on how many.
func test_draw_point_in_every_light() -> void:
	var scene: Node = load(EVE_ENTRY).instantiate()
	root.add_child(scene)
	await await_warmup(scene)
	var stage := scene.get_node("Stage")
	var point: Vector3 = stage.get_node("Ship").to_global(scene.get_node("Warmup").DrawPoint)
	var titan := stage.get_node("Ship/Body/Titan")
	var lights := stage.find_children("*", "Light3D", true, false)
	var outside := []
	var own := []
	var cone_lights := 0
	for light: Light3D in lights:
		if titan.is_ancestor_of(light):
			if light is OmniLight3D and light.global_position.distance_to(point) <= light.omni_range:
				own.append(light.name)
		elif light is OmniLight3D:
			if light.global_position.distance_to(point) > light.omni_range:
				outside.append(light.name)
		elif light is SpotLight3D:
			cone_lights += 1
			var to_point := point - light.global_position
			var angle := rad_to_deg((-light.global_basis.z).angle_to(to_point))
			if to_point.length() > light.spot_range or angle > light.spot_angle:
				outside.append(light.name)
	var omnis := lights.filter(func(light: Light3D) -> bool:
		return light is OmniLight3D and not titan.is_ancestor_of(light))
	check(outside.is_empty() and omnis.size() >= 5 and not own.is_empty(), "test_draw_point_in_every_light",
		"%d omni lights and %d spot lights beyond the Titan's; outside of their reach: %s; the Titan's cabin lights "
		% [omnis.size(), cone_lights, outside] + "reaching it: %s" % [own])
	scene.free()
	await process_frame
	stop_effects()


## The whole opening, played at 1/60 s frames in the game's own state, makes no C# garbage frame after frame: C# frees
## garbage in one go, a long frame now and then. Counted from the first frame after PlayOpening has returned, after the
## run's first frame, to the last frame before the one that reaches the end. The ends are left out: they hold only the
## slide controller's one-off allocations (the StringName from "opening", ToSignal's awaiter, the async box, the
## signal's arguments), which the slide code fixes and which are not per-frame.
func test_no_garbage_per_frame() -> void:
	var gameplay_camera := Camera3D.new()
	root.add_child(gameplay_camera)
	gameplay_camera.make_current()
	root.get_node("CameraManager").RegisterGameplayCamera(gameplay_camera)
	var scene: Node = load("res://assets/cutscenes/eve_entry/eve_entry.tscn").instantiate()
	root.add_child(scene)
	await await_warmup(scene)
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	await process_frame
	var probe: RefCounted = load(PROBE).new()
	probe.Play(scene)
	await process_frame # the run's first frame
	var meter: RefCounted = load(METER).new()
	var reading: int = -meter.AllocatedBytes() + meter.AllocatedBytes() # what reading the meter itself makes
	var before: int = meter.AllocatedBytes()
	var frames := 0
	while timeline.is_playing() and timeline.current_animation_position < OPENING_LENGTH - END_FRAMES / FPS:
		await process_frame
		frames += 1
	var made: int = meter.AllocatedBytes() - before - reading
	var up_to := timeline.current_animation_position
	while not probe.Done and frames < roundi(OPENING_LENGTH * FPS): # the run ends before the scene is freed
		await process_frame
		frames += 1
	check(made == 0 and probe.Done and frames >= roundi((OPENING_LENGTH - 1.0) * FPS), "test_no_garbage_per_frame",
		"%d bytes in %d frames, up to %.2f s" % [made, frames, up_to])
	scene.free()
	gameplay_camera.free()
	stop_effects()
	await process_frame


## No cutscene script draws from the global generator or reads the clock, and no cutscene shader reads the clock, the
## screen or the depth: the look is a function of the timeline's position alone. Comments are left out of the scan.
func test_no_global_state_in_code() -> void:
	var scripts := files_under(CUTSCENE_SCRIPTS, ["cs"])
	var shaders := files_under(CUTSCENE_ASSETS, ["gdshader", "gdshaderinc"])
	var found := []
	for file in scripts:
		var code := without_comments(FileAccess.get_file_as_string(file))
		for call in GLOBAL_CALLS:
			if code.contains(call):
				found.append("%s has %s" % [file.get_file(), call])
	for file in shaders:
		var code := without_comments(FileAccess.get_file_as_string(file))
		for name in GLOBAL_SHADER_NAMES:
			if RegEx.create_from_string("\\b" + name + "\\b").search(code) != null:
				found.append("%s has %s" % [file.get_file(), name])
	check(found.is_empty() and scripts.size() >= 20 and shaders.size() >= 8, "test_no_global_state_in_code",
		"%d scripts and %d shaders scanned; found: %s" % [scripts.size(), shaders.size(), found])


## Each node that warns in the editor says nothing when it has all it needs; with one thing not set it gives one warning
## naming it; a part whose parent is no EntryPlasma gives one; a Titan without the nodes a glow reads gives one that
## names them. A CutsceneWarmup without a Stage gathers no material.
func test_configuration_warnings() -> void:
	var problems := []
	var spare: Array[Node] = []
	for script: String in WARNING_NEEDS:
		for missing: String in [""] + WARNING_NEEDS[script]:
			var node := configured(script, missing, spare, true)
			var warnings: PackedStringArray = node.call("_GetConfigurationWarnings")
			var right: bool = warnings.is_empty() if missing.is_empty() \
				else warnings.size() == 1 and warnings[0].contains(missing)
			if not right:
				problems.append("%s without %s: %s" % [script.get_file(), missing, warnings])
			release(node)
	for script: String in PLASMA_PARTS_WARNING:
		var node := configured(script, "", spare, false)
		var warnings: PackedStringArray = node.call("_GetConfigurationWarnings")
		if not (warnings.size() == 1 and warnings[0].contains("EntryPlasma")):
			problems.append("%s under no EntryPlasma: %s" % [script.get_file(), warnings])
		release(node)
	for script: String in [HULL_GLOW, CANOPY_GLOW]:
		var node := configured(script, "Titan", spare, true)
		var bare := Node3D.new()
		spare.append(bare)
		node.set("Titan", bare)
		var warnings: PackedStringArray = node.call("_GetConfigurationWarnings")
		if not (warnings.size() == 1 and warnings[0].contains("no node named")):
			problems.append("%s with a bare Titan: %s" % [script.get_file(), warnings])
		release(node)
	var warmup: Node = load(WARMUP).new()
	var gathered: Array = warmup.Gather()
	warmup.free()
	for node: Node in spare:
		node.free()
	check(problems.is_empty() and gathered.is_empty(), "test_configuration_warnings",
		"%d scripts checked; problems: %s; a warm-up without a Stage gathers %d materials"
		% [WARNING_NEEDS.size(), problems, gathered.size()])


## A new node of the script with everything WARNING_NEEDS lists set but `missing`; a part is a child of a new
## EntryPlasma when under_plasma. What it holds is added to spare, to be freed.
func configured(script: String, missing: String, spare: Array[Node], under_plasma: bool) -> Node:
	var node: Node = load(script).new()
	for property: String in WARNING_NEEDS[script]:
		if property != missing:
			node.set(property, needed(property, spare))
	if under_plasma and PLASMA_PARTS_WARNING.has(script):
		var plasma: Node = load(PLASMA).new()
		plasma.add_child(node)
	return node


## Frees the node, and its plasma when it has one.
func release(node: Node) -> void:
	var parent := node.get_parent()
	(parent if parent != null else node).free()


## A new value for the export of that name; a node is added to spare.
func needed(property: String, spare: Array[Node]) -> Variant:
	match property:
		"Look":
			return load(PLASMA_NEON)
		"Outer", "Inner", "Mesh":
			return load(TUBE).new()
		"Material", "OuterMaterial", "InnerMaterial", "PuffMaterial":
			return ShaderMaterial.new()
		"Titan":
			var titan: Node = TITAN.instantiate()
			spare.append(titan)
			return titan
	var node: Node
	match property:
		"Stage":
			node = Node3D.new()
		"Camera":
			node = Camera3D.new()
		"Sun":
			node = DirectionalLight3D.new()
		"World":
			node = load(WORLD).new()
		"Timeline":
			node = AnimationPlayer.new()
		_:
			node = OmniLight3D.new()
	spare.append(node)
	return node


## The files under a folder, subfolders included, with one of these extensions.
func files_under(folder: String, extensions: Array) -> Array:
	var found := []
	for file in DirAccess.get_files_at(folder):
		if extensions.has(file.get_extension()):
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(files_under(folder.path_join(sub), extensions))
	return found


## Code without its // and /* */ comments.
func without_comments(code: String) -> String:
	var block := RegEx.create_from_string("(?s)/\\*.*?\\*/").sub(code, "", true)
	return RegEx.create_from_string("//[^\\n]*").sub(block, "", true)


func game() -> Node:
	return root.get_node("GameManager")


## entry_ship.tscn, ready, under parent.
func add_ship(parent: Node) -> Node3D:
	var ship: Node3D = load(SHIP).instantiate()
	parent.add_child(ship)
	return ship


## The ship's plasma part of that name (HullGlow, CanopyGlow, AlertLamp).
func ship_part(ship: Node, part: String) -> Node:
	return ship.get_node("Body/Plasma/" + part)


## The internal copies of that name under the ship's Titan, as the glows build them.
func copies_of(ship: Node, copy_name: String) -> Array:
	return descendants(ship.get_node("Body/Titan")).filter(func(node: Node) -> bool:
		return node is MeshInstance3D and node.name == copy_name)


## What a Titan's cabin shows: each cabin light's energy, then each cockpit surface's material object and emission
## energy.
func titan_cabin(titan: Node) -> Array:
	var state := []
	for light: String in CABIN_LIGHTS:
		state.append(titan.get_node(light).light_energy)
	var cockpit: MeshInstance3D = titan.get_node("Cockpit")
	for surface in cockpit.mesh.get_surface_count():
		var material := cockpit.get_active_material(surface)
		state.append([material, material.emission_energy_multiplier if material is BaseMaterial3D else null])
	return state


## An EntryPlasma named Plasma under parent, its Look a copy of plasma_neon.tres (a test may edit it), with a BowShock
## of P's two shells drawn with bow_shock.gdshader; ready: the shells built, hidden until a frame applies some Heat.
func add_plasma(parent: Node) -> Node3D:
	var plasma := make_plasma()
	plasma.add_child(make_bow_shock())
	parent.add_child(plasma)
	return plasma


## The same plasma with the wake, the flare and the sparks too, each named as the scene names it (PARTS) and drawn with
## a new material on its shader, the wake's tube P's (WAKE_TUBE); ready: their drawn nodes built, hidden until a frame
## applies their levels (LEVELS) and some Heat.
func add_plasma_parts(parent: Node) -> Node3D:
	var plasma := make_plasma()
	plasma.add_child(make_bow_shock())
	for part: String in PARTS:
		var node: Node3D = load(PARTS[part][0]).new()
		node.name = part
		var material := ShaderMaterial.new()
		material.shader = load(PARTS[part][1])
		node.set("Material", material)
		plasma.add_child(node)
	var tube: Mesh = load(TUBE).new()
	for property: String in WAKE_TUBE:
		tube.set(property, WAKE_TUBE[property])
	plasma.get_node("Wake").set("Mesh", tube)
	parent.add_child(plasma)
	return plasma


## An EntryPlasma named Plasma, its Look a copy of plasma_neon.tres (a test may edit it), not yet in the tree.
func make_plasma() -> Node3D:
	var plasma: Node3D = load(PLASMA).new()
	plasma.name = "Plasma"
	plasma.set("Look", load(PLASMA_NEON).duplicate())
	return plasma


## A BowShock of P's two shells drawn with bow_shock.gdshader, not yet in the tree.
func make_bow_shock() -> Node3D:
	var bow: Node3D = load(BOW_SHOCK).new()
	bow.name = "BowShock"
	var inner: Mesh = load(TUBE).new()
	for property: String in INNER_SHELL:
		inner.set(property, INNER_SHELL[property])
	bow.set("Outer", load(TUBE).new())
	bow.set("Inner", inner)
	for template: String in ["OuterMaterial", "InnerMaterial"]:
		var material := ShaderMaterial.new()
		material.shader = load(BOW_SHOCK_SHADER)
		bow.set(template, material)
	return bow


## The bow shock's shells under plasma, in the order of SHELLS: its internal children of those names.
func shells_of(plasma: Node) -> Array:
	var children := plasma.get_node("BowShock").get_children(true)
	var shells := []
	for shell: String in SHELLS:
		for child in children:
			if child.name == shell and child is MeshInstance3D:
				shells.append(child)
	return shells


## Whether each of the bow shock's shells is shown.
func shells_shown(plasma: Node) -> Array:
	return shells_of(plasma).map(func(shell: MeshInstance3D) -> bool: return shell.visible)


## The materials the bow shock's shells draw with.
func shell_materials(plasma: Node) -> Array:
	return shells_of(plasma).map(func(shell: MeshInstance3D) -> ShaderMaterial: return shell.material_override)


## What a part draws with: its one internal GeometryInstance3D child; null when it has none or several.
func drawn_of(part: Node) -> GeometryInstance3D:
	var drawn := part.get_children(true).filter(func(child: Node) -> bool: return child is GeometryInstance3D)
	return drawn[0] if drawn.size() == 1 else null


## Whether each of the wake, the flare and the sparks under plasma draws, in the order of PARTS.
func parts_shown(plasma: Node) -> Array:
	return PARTS.keys().map(func(part: String) -> bool:
		var drawn := drawn_of(plasma.get_node(part))
		return drawn != null and drawn.visible)


## Sets each part's keyed level under plasma (the wake's Trail, the flare's Size, the sparks' Amount) to level.
func set_levels(plasma: Node, level: float) -> void:
	for part: String in LEVELS:
		plasma.get_node(part).set(LEVELS[part], level)


## Every node below node, internal children included.
func descendants(node: Node) -> Array:
	var below := []
	for child in node.get_children(true):
		below.append(child)
		below.append_array(descendants(child))
	return below


## An AnimationPlayer under parent with one CLIP_LENGTH clip, assigned and sought to SEEK_TO, not playing.
func add_timeline(parent: Node) -> AnimationPlayer:
	var timeline := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	var clip := Animation.new()
	clip.length = CLIP_LENGTH
	library.add_animation(&"clip", clip)
	timeline.add_animation_library(&"", library)
	parent.add_child(timeline)
	timeline.assigned_animation = &"clip"
	timeline.seek(SEEK_TO, true)
	return timeline


## A shader's code without its comments (from // to the end of the line) and without any whitespace, for a text scan.
func code_of(shader: String) -> String:
	var code := RegEx.create_from_string("//[^\\n]*").sub(shader, "", true)
	return RegEx.create_from_string("\\s+").sub(code, "", true)


## The vertices of the Titan's Hull mesh in the Titan's space, every surface's.
func hull_vertices() -> PackedVector3Array:
	var titan := TITAN.instantiate()
	var hull: MeshInstance3D = titan.get_node("Hull")
	var vertices := PackedVector3Array()
	for surface in hull.mesh.get_surface_count():
		var own: PackedVector3Array = hull.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in own:
			vertices.append(hull.transform * vertex)
	titan.free()
	return vertices


## The path in a shader's first #include line; empty when it has none.
func include_of(shader: String) -> String:
	var found := RegEx.create_from_string("#include\\s+\"([^\"]+)\"").search(shader)
	return found.get_string(1) if found else ""


## The names of the uniforms a shader's code declares, as `uniform <type> <name>`.
func uniforms_in(code: String) -> Array:
	return RegEx.create_from_string("\\buniform\\s+\\w+\\s+(\\w+)").search_all(code).map(
		func(found: RegExMatch) -> String: return found.get_string(1))


## The strings a C# file caches as StringNames: `StringName <field> = "<name>"`.
func cached_names(code: String) -> Array:
	return RegEx.create_from_string("StringName\\s+\\w+\\s*=\\s*\"(\\w+)\"").search_all(code).map(
		func(found: RegExMatch) -> String: return found.get_string(1))


## A sorted copy of values.
func sorted(values: Array) -> Array:
	var copy := values.duplicate()
	copy.sort()
	return copy


## The arguments of the call whose opening parenthesis is at open in text, each as written, split at the commas outside
## any inner parentheses.
func call_arguments(text: String, open: int) -> Array:
	var arguments := []
	var depth := 0
	var start := open + 1
	for at in range(open, text.length()):
		var character := text[at]
		if character == "(":
			depth += 1
		elif character == ")":
			depth -= 1
			if depth == 0:
				arguments.append(text.substr(start, at - start).strip_edges())
				break
		elif character == "," and depth == 1:
			arguments.append(text.substr(start, at - start).strip_edges())
			start = at + 1
	return arguments
