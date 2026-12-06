extends "res://tests/cutscene_harness.gd"
## Tests of the Eve entry cutscene's parts (scripts/cutscenes), each on its own, built in code or loaded from its file:
## the timing helper, the cinema overlay, the cutscene camera, and the flight world with its cloud deck, sea and sky so
## far.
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
const TESTS := [
	"test_position_reads_the_timeline",
	"test_overlay_idle_does_not_process",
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
	"test_camera_straight_down_is_finite",
	"test_camera_idle_does_not_process",
	"test_camera_applies_every_frame_in_a_run",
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
]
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
# test_camera_applies_every_frame_in_a_run keys Eye from EYE_FROM to EYE_TO over RAMP_FRAMES frames, along X only;
# each frame's transform must be that frame's Shot() within TRANSFORM_EPSILON in every entry.
const EYE_FROM := Vector3(-3, 2.5, -8)
const EYE_TO := Vector3(3, 2.5, -8)
const TRANSFORM_EPSILON := 1e-5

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


# --- CinemaOverlay ---


## Outside a run (Gameplay) it processes only on the frame after a setter stored a new value.
func test_overlay_idle_does_not_process() -> void:
	var overlay = add_overlay(root)
	await process_frame
	var idle: bool = overlay.is_processing()
	overlay.Fade = 0.5
	var woken: bool = overlay.is_processing()
	await process_frame
	var black := rect(overlay, "Black").color.a
	var after: bool = overlay.is_processing()
	overlay.Fade = 0.5
	var same_value: bool = overlay.is_processing()
	var state: int = game().State
	check(state == GAMEPLAY and not idle and woken and absf(black - 0.5) <= EPSILON and not after and not same_value,
		"test_overlay_idle_does_not_process", "in state %d: processing after an idle frame %s; Fade 0.5 switches it"
		% [state, idle] + " on %s, a frame later black %s and processing %s; the same value again switches it on %s"
		% [woken, black, after, same_value])
	overlay.free()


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
		and after.is_empty(), "test_overlay_clears_on_gameplay", "shown before %s; on Gameplay Flash alpha, Fade, Letterbox %s, Flash %s;"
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
## moves the eye a hair: the shake is a smooth function of ShakePhase and nothing else.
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
	check(first_shot == second_shot and step <= PHASE_STEP, "test_camera_shake_is_a_function_of_phase",
		"Shake %s at phase %s: %s and %s; at %s the eye moved %s m" % [SHAKE, PHASE, first_shot, second_shot,
		NEXT_PHASE, step])
	first.free()
	second.free()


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
	await process_frame
	var placed: Transform3D = camera.transform
	var shot: Transform3D = camera.Shot()
	var after: bool = camera.is_processing()
	camera.Eye = EYE
	var same_value: bool = camera.is_processing()
	var state: int = game().State
	check(state == GAMEPLAY and not idle and woken and placed == shot and placed.origin == EYE and not after
		and not same_value, "test_camera_idle_does_not_process", "in state %d: processing after an idle frame %s;"
		% [state, idle] + " Eye %s switches it on %s, a frame later at %s (its shot %s) and processing %s;"
		% [EYE, woken, placed.origin, shot.origin, after] + " the same value again switches it on %s" % [same_value])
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


# --- FlightWorld ---


## Altitude, Distance and IslandOffset put the ground under the ship a frame later. Pitch turns the world about X, nose
## down positive, so a point on the sea ahead of the ship rises in its view; Heading turns it about Y after that.
func test_world_places_ground() -> void:
	var world = add_world(root)
	world.Altitude = ALTITUDE
	world.Distance = DISTANCE
	world.IslandOffset = ISLAND_OFFSET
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
	check(placed == GROUND_AT and pitched.is_equal_approx(dive) and turned.is_equal_approx(turn_then_dive)
		and dived.y > level.y, "test_world_places_ground", "Altitude %s, Distance %s, IslandOffset %s: ground at %s;"
		% [ALTITUDE, DISTANCE, ISLAND_OFFSET, placed] + " Pitch %s: %s (about X: %s); Heading %s too: %s (about Y,"
		% [PITCH, pitched, dive, HEADING, turned] + " then X: %s); the sea %s m ahead, y %.1f level, %.1f pitched"
		% [turn_then_dive, AHEAD, level.y, dived.y])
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
	var drawn := deck.get_children(true)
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


func game() -> Node:
	return root.get_node("GameManager")
