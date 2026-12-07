extends "res://tests/cutscene_harness.gd"
## Tests of the Eve entry cutscene's scene (assets/cutscenes/eve_entry/eve_entry.tscn) and its two animations,
## `opening` (concept C's timeline, ported to the new parts) and `RESET`, read as data: the scene's structure, that
## every track resolves, the grid the keys sit on, and the converted curves against concept C's own keys, which this
## file holds as constants. Only the last two tests play it, by hand, a step at a time: that what plays equals what is
## sought, and that playing leaves the global random generator alone. tests/game_flow_test.gd plays whole runs.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/eve_entry_timeline_test.gd
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.
## _initialize() runs every test named in TESTS, in that order: a new test is its name added there and a function of
## that name.

const SCENE := "res://assets/cutscenes/eve_entry/eve_entry.tscn"
const SKY := "res://assets/cutscenes/eve_entry/eve_entry_sky.tres"
const CAMERA_SCRIPT := "res://scripts/cutscenes/CutsceneCamera.cs"
const PREVIEW_SCRIPT := "res://scripts/cutscenes/CutscenePreview.cs"
const TESTS := [
	"test_structure",
	"test_tracks_resolve",
	"test_four_track_types",
	"test_beats_are_where_the_spec_has_them",
	"test_keys_on_the_grid",
	"test_fade_ends_black",
	"test_reset_is_idle",
	"test_loops_never_jump",
	"test_island_where_c_had_it",
	"test_world_keys_are_few",
	"test_shake_phase_is_the_integral",
	"test_brace_is_eased",
	"test_steps_under_the_white",
	"test_no_constant_tracks",
	"test_no_light_toggles",
	"test_face_in_sight",
	"test_push_in_is_steady",
	"test_eye_acceleration",
	"test_no_rubber_band",
	"test_roll_rate",
	"test_picture_top_never_pops",
	"test_shake_quiet_on_his_face",
	"test_feet_hidden",
	"test_pitch_follows_the_path",
	"test_pitch_is_smooth",
	"test_white_before_the_puffs",
	"test_into_and_out_of_the_deck",
	"test_sea_past_the_fog",
	"test_swoop_puff_motion",
	"test_glow_follows_the_fire",
	"test_reveal_moves",
	"test_reveal_island_holds",
	"test_seek_equals_play",
	"test_global_rng_untouched",
]
const LENGTH := 15.2
const FRAME := 1.0 / 30.0
const SAMPLE := 1.0 / 60.0
# A key time times 30 is a whole number within this; two keys of a track are a frame apart less this.
const GRID := 1e-4
# Where C swapped the space set for the sky set, in seconds, and the converted keys' blend of the altitude step.
const SWITCH := 10.62
const BLEND_FROM := 10.4333
const BLEND_TO := 10.9
const LOOPS := ["Hum", "Rumble", "Roar", "Wind"]
const ONE_SHOTS := ["Whoosh", "Crackle", "Alarm", "Boom"]
const BODY := "Stage/Ship/Body"
const PLASMA := "Stage/Ship/Body/Plasma"
const WORLD := "Stage/World"
const BRACE := "Stage/Ship/Body/Pilot/Astronaut/MainCharacter/Skeleton3D/SeatedPose:Brace"
const PROCESS_DISABLED := 4
# The loops never jump: no more dB than this between two 1/60 s samples.
const LOOP_STEP_DB := 6.0

# Concept C's keys (concept_c.tscn's `opening`), for the curves the converted keys are measured against: SpaceSet's
# Altitude (cubic) and Travel (linear, in degrees), then SkySet's Altitude and Travel (cubic, in metres) from the
# switch on, all at the times of C_SKY_TIMES.
const C_SPACE_TIMES := [0.0, 4.0, 6.8, 8.6, 9.6, 10.42, 10.62]
const C_SPACE_ALTITUDE := [900.0, 830.0, 700.0, 580.0, 465.0, 318.0, 278.0]
const C_SPACE_TRAVEL := [30.0, 49.116]
const C_SKY_TIMES := [10.62, 10.82, 11.02, 11.22, 11.42, 11.62, 11.82, 12.02, 12.22, 12.42, 12.62, 12.82, 13.02,
		13.22, 13.42, 13.62, 13.82, 14.02, 14.22, 14.42, 14.62, 14.82, 15.02, 15.195]
const C_SKY_ALTITUDE := [250.0, 240.3, 230.61, 220.91, 211.41, 203.19, 197.05, 193.03, 190.64, 189.07, 187.68,
		186.41, 185.19, 183.99, 182.78, 181.58, 180.37, 179.17, 177.96, 176.76, 175.55, 174.34, 173.14, 172.08]
const C_SKY_TRAVEL := [0.0, 42.0, 84.0, 126.0, 167.72, 208.14, 246.32, 281.69, 313.94, 343.1, 369.51, 393.82, 417.0,
		440.0, 463.0, 486.0, 509.0, 532.0, 555.0, 578.0, 601.0, 624.0, 647.0, 667.12]
# The radius C turned the space set's Travel into metres with: metres = SEA_RADIUS * radians(degrees from 30).
const SEA_RADIUS := 9000.0
# How far the converted Altitude and Distance may be from C's curves, in metres, at every 1/60 s sample. Altitude is a
# cubic value track. Distance is a Bezier track, whose handles set the slopes: C's sky travel wiggles for a quarter of
# a second after its switch at 10.62 s, and a cubic value track on the 1/30 s grid, whose slopes come from its
# neighbours, cannot follow it: its best with 10 keys is about 1.3 m (searched over key frames, minimax values).
const WORLD_TOLERANCE := 1.0
# The swoop baseline: the largest on-screen move of any puff centre of the cloud deck between two 1/30 s samples from
# 9.6 to 10.45 s, measured on the converted C keys (the camera and world keys as first converted from C's) through a
# 1280x720 SubViewport camera with the CutsceneCamera's keyed fov at each sample, its near, far and keep_aspect, over
# the puffs that are in front of the camera and inside the picture at both samples (27 samples; the worst at
# 10.4667 s). The deck: Count 800, Radius 2400, BaseHeight 254, Thickness 70, ClearCentre (-223, 1097), ClearRadius 320,
# LaneHalfWidth 200, LaneEnd 3098, DiveCloud (-190, 235, 1340), DeckSeed 7: 4466 puffs with the low clouds and the dive
# cloud.
const PREVIEW_SWOOP_PUFF_PX := 69.55
# C's ShakeSpeed keys: linear between them, then 8 a second (the last key's) to the end.
const C_SHAKE_TIMES := [0.0, 3.3, 5.5, 9.6, 10.62, 11.8]
const C_SHAKE_SPEED := [4.0, 4.0, 10.0, 12.0, 12.0, 8.0]
# The tracks with a 10.619 / 10.62 pair in C, as paths: [the key C had before the pair, its value at 10.619, its
# value at 10.62]. The converted keys keep the step, at 10.6 and 10.6333.
const HAIR_PAIRS := {
	PLASMA + ":Heat": [8.4, 1.0, 0.0],
	PLASMA + ":Brightness": [10.4, 1.6, 1.0],
	PLASMA + "/ContactLight:light_energy": [10.5, 14.0, 0.0],
	PLASMA + "/Wake:Trail": [8.0, 1.0, 0.0],
	PLASMA + "/Sparks:Amount": [6.5, 1.0, 0.0],
	PLASMA + "/CanopyGlow:Glow": [6.0, 1.0, 0.0],
	PLASMA + "/CanopyGlow:CabinLights": [4.5, 0.35, 1.0],
	PLASMA + "/AlertLamp:Alert": [2.6, 0.3, 0.0],
	BODY + ":Buffet": [9.6, 0.6, 0.15],
}
const PAIR_AT := 10.6
const PAIR_AFTER := 10.6333
const PAIR_TOLERANCE := 1e-4
const WHITE := 0.95
const PILOT := "Stage/Ship/Body/Pilot"
const SKELETON := PILOT + "/Astronaut/MainCharacter/Skeleton3D"
# The camera tests. His face as the bow shock's lens takes it, in ship space, and how far from it the head's five
# sight points lie (metres, sideways and up).
const FACE_POINT := Vector3(-0.62, 2.38, -1.95)
const HEAD_SPREAD := 0.08
const FACE_FROM := 0.6
const FACE_TO := 3.3
const PUSH_FROM := 0.8
const PUSH_TO := 3.1
# The push-in's approach speed stays within these shares of its mean.
const PUSH_SLOWEST := 0.5
const PUSH_FASTEST := 1.5
# The eye's acceleration, in m/s^2, from the second difference of its samples; the pull-out (3.3 to 3.9 s) is exempt.
const EYE_ACCELERATION := 60.0
const EXEMPT_FROM := 3.3
const EXEMPT_TO := 3.9
# The pull-out to its farthest point and back: from 6.8 to 10.4 s the distance to the ship rises once, and its second
# difference stays above this, in m/s^2.
const PULL_FROM := 6.8
const PULL_TO := 10.4
const TURNAROUND := -60.0
# The roll's change per 1/60 s sample, in degrees, stays under this.
const ROLL_STEP := 0.5
const QUIET_SHAKE := 0.1
# The picture's top turns by less than this, in degrees, between two 1/60 s samples (test_picture_top_never_pops).
const TOP_TURN_STEP := 3.0
const FRAME_SIZE := Vector2i(1280, 720)
# The flight tests. The nose follows the flown path within this many degrees wherever the flash is not yet white, and
# turns by less than PITCH_STEP degrees per 1/60 s sample everywhere.
const PITCH_TOLERANCE := 2.0
const PITCH_STEP := 1.0
# The punch into the deck, in seconds (the altitude blends over it), and the moment the ship is out of the deck.
const PUNCH_FROM := 10.45
const PUNCH_TO := 10.9
const OUT_OF_DECK := 11.0
# The sea's edge stays this far beyond the fog's end, in metres, so the fog hides it.
const SEA_MARGIN := 1000.0
const DIVE_AT := 10.45
const CLEARING_AT := 11.1
# The swoop that PREVIEW_SWOOP_PUFF_PX was measured over, in seconds.
const SWOOP_FROM := 9.6
const SWOOP_TO := 10.45
# The canopy's glow follows the fire: it keeps its 0 s value until the plasma's Heat is at least this.
const FIRST_HEAT := 0.3
# The reveal (the spec's "A low-energy reveal"), in seconds: the fade to black after it does not count. Over it the
# ship's projected centre moves at least this share of the frame's width, and Stage/Ship:rotation z spans at least
# this many degrees without leaving the band of +-SHIP_BANK_LIMIT.
const REVEAL_FROM := 11.4
const REVEAL_TO := 14.3
const REVEAL_MOVE := 0.15
const SHIP_BANK_SPAN := 5.0
const SHIP_BANK_LIMIT := 10.0
const SHIP := "Stage/Ship"
# Where C's far island sits in its mp4 frames (1280x720), the middle of its islets read by eye, as a fraction of the
# frame's width. The frames were cut with: ffmpeg -ss <t> -i <mp4> -frames:v 1 c_<t>.png (t = 12.5, 13.0, 14.0); the
# islets span x 100..250 (12.5 s), 150..312 (13.0 s) and 215..412 (14.0 s).
const C_ISLAND_TIMES := [12.5, 13.0, 14.0]
const C_ISLAND_X := [175.0 / 1280.0, 231.0 / 1280.0, 313.0 / 1280.0]
const ISLAND_EDGE := 0.05
const ISLAND_TOLERANCE := 0.1
const LAND := "Stage/World/Ground/Land/Ground"
# test_seek_equals_play: the times looked at and the steps the played passes advance by, in seconds; every value but
# the bones' poses is the same within LOOK_EPSILON.
const SEEK_TIMES := [1.0, 2.6, 3.5, 6.8, 9.8, 10.5, 12.5]
const SEEK_STEPS := [1.0 / 60.0, 1.0 / 30.0]
const LOOK_EPSILON := 1e-4
const PROBE := "res://tests/CutsceneProbe.cs"
# test_global_rng_untouched: where the generator is seeded and the stretch played, in seconds, and the seed.
const RNG_FROM := 3.5
const RNG_TO := 4.5
const RNG_SEED := 7


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	for test: String in TESTS:
		await run(Callable(self, test))
	finish(TESTS)


## One Camera3D, the CutsceneCamera, seeing the 40 km sea; one AnimationPlayer owned by the scene, the Timeline, with
## `opening` and `RESET`; every other player inside an instanced scene; every Timeline export on it; the trigger; no
## preview node.
func test_structure() -> void:
	var scene := instance()
	var cameras := scene.find_children("*", "Camera3D", true, false)
	var camera_ok: bool = cameras.size() == 1 and cameras[0].get_script().resource_path == CAMERA_SCRIPT \
		and cameras[0].far == 40000.0 and cameras[0].environment != null \
		and cameras[0].environment.resource_path == SKY
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	var owned := players.filter(func(player: Node) -> bool: return player.owner == scene)
	var inside := players.filter(func(player: AnimationPlayer) -> bool:
		return player.owner != scene and player.autoplay == "" and not player.is_playing())
	var animations := Array(timeline.get_animation_list())
	animations.sort()
	var players_ok: bool = owned == [timeline] and inside.size() == players.size() - 1 and players.size() >= 3 \
		and animations == ["RESET", "opening"] and is_equal_approx(timeline.get_animation("opening").length, LENGTH)
	var readers := nodes_of(scene).filter(func(node: Node) -> bool: return "Timeline" in node)
	var readers_ok: bool = readers.size() >= 2 \
		and readers.all(func(node: Node) -> bool: return node.get("Timeline") == timeline)
	var trigger := scene.get_node("Trigger") as Area3D
	var shapes := trigger.find_children("*", "CollisionShape3D", true, false)
	var trigger_ok: bool = trigger.collision_layer == 0 and trigger.collision_mask == 1 and trigger.monitoring \
		and not trigger.monitorable and shapes.size() == 1 and shapes[0].shape is SphereShape3D \
		and shapes[0].shape.radius == 50.0
	var wired: bool = scene.get("_timeline") == timeline and scene.get("_camera") == cameras[0] \
		and scene.get("_trigger") == trigger and scene.get("_startEffect") != null
	var previews := nodes_of(scene).filter(func(node: Node) -> bool:
		return node.get_script() != null and node.get_script().resource_path == PREVIEW_SCRIPT)
	var detail := ("camera %s, players %s (%d owned, %d inside), animations %s, %d Timeline readers %s, trigger %s, "
		+ "the controller wired %s, %d preview nodes")
	check(camera_ok and players_ok and readers_ok and trigger_ok and wired and previews.is_empty(), "test_structure",
		detail % [camera_ok, players_ok, owned.size(), inside.size(), animations, readers.size(), readers_ok,
		trigger_ok, wired, previews.size()])
	scene.free()


## Every track of `opening` and `RESET` resolves to a node and a property, and there are more than forty of them.
func test_tracks_resolve() -> void:
	var scene := instance()
	var bad := []
	var count := 0
	for animation_name in ["opening", "RESET"]:
		var animation := (scene.get_node("Timeline") as AnimationPlayer).get_animation(animation_name)
		for track in animation.get_track_count():
			count += 1
			var problem := track_problem(scene, animation, track)
			if not problem.is_empty():
				bad.append("%s track %d %s: %s" % [animation_name, track, animation.track_get_path(track), problem])
	check(bad.is_empty() and count > 40, "test_tracks_resolve", "%d tracks; %s" % [count, "; ".join(bad.slice(0, 5))])
	scene.free()


## Value, method, audio and animation tracks all exist; the method keys name the controller's methods, the audio keys
## streams that exist, the animation keys clips the astronaut has.
func test_four_track_types() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var types := {}
	var bad := []
	for track in animation.get_track_count():
		var type := animation.track_get_type(track)
		types[type] = types.get(type, 0) + 1
		for key in animation.track_get_key_count(track):
			match type:
				Animation.TYPE_METHOD:
					if not scene.has_method(animation.method_track_get_name(track, key)):
						bad.append("method %s" % animation.method_track_get_name(track, key))
				Animation.TYPE_AUDIO:
					var stream := animation.audio_track_get_key_stream(track, key)
					if stream == null or not ResourceLoader.exists(stream.resource_path):
						bad.append("audio key %d of track %d" % [key, track])
				Animation.TYPE_ANIMATION:
					var player := scene.get_node(animation.track_get_path(track)) as AnimationPlayer
					if not player.has_animation(animation.animation_track_get_key_animation(track, key)):
						bad.append("clip %s" % animation.animation_track_get_key_animation(track, key))
	var all_four := [Animation.TYPE_VALUE, Animation.TYPE_METHOD, Animation.TYPE_AUDIO, Animation.TYPE_ANIMATION] \
		.all(func(type: int) -> bool: return types.get(type, 0) > 0)
	check(all_four and bad.is_empty(), "test_four_track_types", "track types %s; %s" % [types, "; ".join(bad)])
	scene.free()


## The scene's one-shot beats are at the spec's timeline table: each track below has exactly these keys, each within a
## frame (1/30 s) of its time. The alarm sounds at 2.63 s as he is surprised (his clip starts at 2.5 s), the start
## effect plays at 3.33 s, the whooshes at 3.0, 9.7 and 11.2 s, the crackles at 5.0 and 7.4 s, the boom at 10.43 s; the
## flash runs from 10.37 to 11.4 s and the fade is out of black by 0.6 s and back to it from 14.3 s.
func test_beats_are_where_the_spec_has_them() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var sound := "Sound/"
	var beats := [
		[Animation.TYPE_AUDIO, sound + "Alarm", [2.6333]],
		[Animation.TYPE_AUDIO, sound + "Whoosh", [3.0, 9.7, 11.2]],
		[Animation.TYPE_AUDIO, sound + "Crackle", [5.0, 7.4]],
		[Animation.TYPE_AUDIO, sound + "Boom", [10.4333]],
		[Animation.TYPE_METHOD, ".", [3.3333]],
		[Animation.TYPE_ANIMATION, PILOT + "/Astronaut/AnimationPlayer", [0.0, 2.5]],
		[Animation.TYPE_VALUE, "Overlay:Fade", [0.0, 0.6, 14.3, 15.2]],
		[Animation.TYPE_VALUE, "Overlay:Flash", [0.0, 10.3667, 10.4333, 10.4667, 10.5333, 10.6333, 11.0, 11.4]],
		[Animation.TYPE_VALUE, BRACE, [0.0, 2.6, 3.4]],
	]
	var off := []
	for beat: Array in beats:
		var track := animation.find_track(NodePath(beat[1]), beat[0])
		var wanted: Array = beat[2]
		var found := []
		for key in animation.track_get_key_count(track) if track >= 0 else 0:
			found.append(animation.track_get_key_time(track, key))
		var ok := found.size() == wanted.size()
		for key in wanted.size() if ok else 0:
			ok = ok and absf(found[key] - wanted[key]) <= FRAME
		if not ok:
			off.append("%s: keys at %s, wanted %s" % [beat[1], found, wanted])
	check(off.is_empty(), "test_beats_are_where_the_spec_has_them", "%d tracks; off: %s" % [beats.size(), off])
	scene.free()


## Every key time is on the 1/30 s grid, and no two keys of a track are closer than a frame.
func test_keys_on_the_grid() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var off := []
	var close := []
	for track in animation.get_track_count():
		var previous := -1.0
		for key in animation.track_get_key_count(track):
			var time := animation.track_get_key_time(track, key)
			if absf(time * 30.0 - roundf(time * 30.0)) > GRID:
				off.append("%s at %s" % [animation.track_get_path(track), time])
			if key > 0 and time - previous < FRAME - GRID:
				close.append("%s at %s and %s" % [animation.track_get_path(track), previous, time])
			previous = time
	check(off.is_empty() and close.is_empty(), "test_keys_on_the_grid",
		"off the grid: %s; closer than a frame: %s" % [off.slice(0, 4), close.slice(0, 4)])
	scene.free()


## The fade is black on the first and the last frame; the stage is shown for the run only; the loops sound for it.
func test_fade_ends_black() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var fade := animation.find_track(^"Overlay:Fade", Animation.TYPE_VALUE)
	var visible := discrete_ends(animation, "Stage:visible")
	var mode := discrete_ends(animation, "Stage:process_mode")
	var playing := LOOPS.map(func(loop: String) -> Array: return discrete_ends(animation, "Sound/%s:playing" % loop))
	var loops_ok := playing.all(func(ends: Array) -> bool: return ends == [true, false])
	check(fade >= 0 and animation.value_track_interpolate(fade, 0.0) == 1.0
		and animation.value_track_interpolate(fade, LENGTH) == 1.0 and visible == [true, false]
		and mode == [Node.PROCESS_MODE_INHERIT, PROCESS_DISABLED] and loops_ok, "test_fade_ends_black",
		"fade at 0 and %s; Stage:visible %s; Stage:process_mode %s; the loops' playing %s"
		% [LENGTH, visible, mode, playing])
	scene.free()


## RESET gives the idle state: the stage hidden and disabled, every loop stopped at -60 dB, the overlay clear, every
## plasma amount and the glow, the rim, the buffet and the brace 0, the cabin lights 1, the camera (without its shake)
## and the world as the opening's first frame has them. Every value the opening keys has a RESET track.
func test_reset_is_idle() -> void:
	var scene := instance()
	root.add_child(scene)
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	var opening := timeline.get_animation("opening")
	var reset := timeline.get_animation("RESET")
	# Scrub to somewhere busy first, so RESET has something to undo.
	timeline.assigned_animation = "opening"
	timeline.seek(8.0, true, true)
	timeline.assigned_animation = "RESET"
	timeline.seek(0.0, true, true)
	var camera := scene.get_node("Camera")
	var overlay := scene.get_node("Overlay")
	var world := scene.get_node(WORLD)
	var bad := []
	var stage := scene.get_node("Stage") as Node3D
	if stage.visible or stage.process_mode != PROCESS_DISABLED:
		bad.append("Stage visible %s, process_mode %d" % [stage.visible, stage.process_mode])
	for loop in LOOPS:
		var player := scene.get_node("Sound/" + loop) as AudioStreamPlayer
		if player.volume_db != -60.0 or player.playing:
			bad.append("%s at %s dB, playing %s" % [loop, player.volume_db, player.playing])
	var first := func(path: String) -> Variant:
		return curve_at(opening, curve_track(opening, path), 0.0)
	var expected := {
		"Overlay:Letterbox": 0.0, "Overlay:Fade": 0.0,
		PLASMA + ":Heat": 0.0, PLASMA + "/BowShock:FaceClear": 0.0, PLASMA + "/BowShock:Rim": 0.0,
		PLASMA + "/Flare:Size": 0.0, PLASMA + "/Wake:Trail": 0.0, PLASMA + "/Sparks:Amount": 0.0,
		PLASMA + "/CanopyGlow:Glow": 0.0, PLASMA + "/CanopyGlow:CabinLights": 1.0, PLASMA + "/AlertLamp:Alert": 0.0,
		PLASMA + "/ContactLight:light_energy": 0.0, BODY + ":Buffet": 0.0, BRACE: 0.0,
		"Camera:Shake": 0.0, "Camera:ShakePhase": 0.0,
	}
	for path in ["Camera:Eye", "Camera:Target", "Camera:fov", "Camera:Roll", "Camera:near", WORLD + ":Altitude",
			WORLD + ":Distance", WORLD + ":Pitch"]:
		expected[path] = first.call(path)
	for path in expected:
		var got: Variant = scene.get_node(NodePath(NodePath(path).get_concatenated_names())) \
			.get_indexed(NodePath(":" + NodePath(path).get_concatenated_subnames()))
		if not same(got, expected[path]):
			bad.append("%s is %s, not %s" % [path, got, expected[path]])
	if overlay.Flash.a != 0.0:
		bad.append("Flash alpha %s" % overlay.Flash.a)
	for track in opening.get_track_count():
		var path := opening.track_get_path(track)
		var keyed_value := opening.track_get_type(track) in [Animation.TYPE_VALUE, Animation.TYPE_BEZIER]
		var one_shot := ONE_SHOTS.any(func(shot: String) -> bool: return str(path) == "Sound/%s:playing" % shot)
		if keyed_value and not one_shot and reset.find_track(path, Animation.TYPE_VALUE) < 0:
			bad.append("no RESET track for %s" % path)
	check(bad.is_empty(), "test_reset_is_idle", "%d problems: %s" % [bad.size(), "; ".join(bad.slice(0, 6))])
	scene.free()


## No loop's volume changes by more than LOOP_STEP_DB between two 1/60 s samples, over the whole run.
func test_loops_never_jump() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var worst := 0.0
	var where := ""
	for loop in LOOPS:
		var track := animation.find_track(NodePath("Sound/%s:volume_db" % loop), Animation.TYPE_VALUE)
		var previous: float = animation.value_track_interpolate(track, 0.0)
		for step in range(1, roundi(LENGTH / SAMPLE) + 1):
			var level: float = animation.value_track_interpolate(track, step * SAMPLE)
			if absf(level - previous) > worst:
				worst = absf(level - previous)
				where = "%s at %.3f s" % [loop, step * SAMPLE]
			previous = level
	check(worst <= LOOP_STEP_DB, "test_loops_never_jump", "the biggest step is %.2f dB (%s)" % [worst, where])
	scene.free()


## The island is where C had it: ahead of the ship by -(IslandOffset.y + Distance) metres along the course, 1190 at the
## switch and 523 at the end.
func test_island_where_c_had_it() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var distance := curve_track(animation, WORLD + ":Distance")
	var offset: Vector2 = scene.get_node(WORLD).IslandOffset
	var at_switch := -(offset.y + float(curve_at(animation, distance, 10.6)))
	var at_end := -(offset.y + float(curve_at(animation, distance, LENGTH)))
	check(distance >= 0 and absf(at_switch - 1190.0) <= 20.0 and absf(at_end - 523.0) <= 30.0,
		"test_island_where_c_had_it", "ahead %.1f m at 10.6 s (1190 ± 20), %.1f m at the end (523 ± 30)"
		% [at_switch, at_end])
	scene.free()


## Altitude and Distance are 6 to 10 keys each and stay within a metre of C's curves, at every 1/60 s: C's altitude
## step at the switch becomes a blend, which is left out of the altitude's check. Distance is a Bezier track, read
## here through bezier_track_interpolate (curve_at).
func test_world_keys_are_few() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var altitude := curve_track(animation, WORLD + ":Altitude")
	var distance := curve_track(animation, WORLD + ":Distance")
	var space_altitude := c_curve(C_SPACE_TIMES, C_SPACE_ALTITUDE, Animation.INTERPOLATION_CUBIC)
	var sky_altitude := c_curve(C_SKY_TIMES, C_SKY_ALTITUDE, Animation.INTERPOLATION_CUBIC)
	var space_travel := c_curve([0.0, SWITCH], C_SPACE_TRAVEL, Animation.INTERPOLATION_LINEAR)
	var sky_travel := c_curve(C_SKY_TIMES, C_SKY_TRAVEL, Animation.INTERPOLATION_CUBIC)
	var worst_altitude := 0.0
	var worst_distance := 0.0
	for step in range(0, roundi(LENGTH / SAMPLE) + 1):
		var time := step * SAMPLE
		var in_space := time < SWITCH
		if time < BLEND_FROM - 1e-3 or time > BLEND_TO + 1e-3:
			var c_altitude: float = (space_altitude if in_space else sky_altitude).value_track_interpolate(0, time)
			worst_altitude = maxf(worst_altitude, absf(float(curve_at(animation, altitude, time)) - c_altitude))
		var c_distance := SEA_RADIUS * deg_to_rad(C_SPACE_TRAVEL[1] - 30.0)
		if in_space:
			var degrees: float = space_travel.value_track_interpolate(0, time)
			c_distance = SEA_RADIUS * deg_to_rad(degrees - 30.0)
		else:
			var metres: float = sky_travel.value_track_interpolate(0, time)
			c_distance += metres
		worst_distance = maxf(worst_distance, absf(float(curve_at(animation, distance, time)) - c_distance))
	var altitude_keys := animation.track_get_key_count(altitude)
	var distance_keys := animation.track_get_key_count(distance)
	check(altitude >= 0 and distance >= 0 and altitude_keys >= 6 and altitude_keys <= 10 and distance_keys >= 6
		and distance_keys <= 10 and worst_altitude <= WORLD_TOLERANCE and worst_distance <= WORLD_TOLERANCE,
		"test_world_keys_are_few",
		"Altitude %d keys, off C by %.2f m outside the blend; Distance %d keys, off by %.2f m"
		% [altitude_keys, worst_altitude, distance_keys, worst_distance])
	scene.free()


## The shake's phase is C's shake speed, integrated (C_SHAKE_TIMES and C_SHAKE_SPEED: 124.94 in all, 27.2 of it after
## C's last key at 11.8 s): the keyed phase ends within 0.01 of the integral and gains the tail's share within 0.02.
func test_shake_phase_is_the_integral() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var phase := animation.find_track(^"Camera:ShakePhase", Animation.TYPE_VALUE)
	var expected := 0.0
	for key in C_SHAKE_TIMES.size() - 1:
		expected += (C_SHAKE_SPEED[key] + C_SHAKE_SPEED[key + 1]) / 2.0 * (C_SHAKE_TIMES[key + 1] - C_SHAKE_TIMES[key])
	var expected_tail: float = C_SHAKE_SPEED[-1] * (LENGTH - C_SHAKE_TIMES[-1])
	expected += expected_tail
	var end: float = animation.value_track_interpolate(phase, LENGTH)
	var tail := end - float(animation.value_track_interpolate(phase, C_SHAKE_TIMES[-1]))
	check(phase >= 0 and absf(end - expected) <= 0.01 and absf(tail - expected_tail) <= 0.02,
		"test_shake_phase_is_the_integral",
		"%.3f at the end (%.3f ± 0.01), %.3f of it after %.1f s (%.3f ± 0.02)"
		% [end, expected, tail, C_SHAKE_TIMES[-1], expected_tail])
	scene.free()


## The brace eases in and out between its keys: half there at the middle of 2.6 to 3.4 s, not a fifth of the way a
## quarter in.
func test_brace_is_eased() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var brace := animation.find_track(NodePath(BRACE), Animation.TYPE_VALUE)
	var middle: float = animation.value_track_interpolate(brace, 3.0)
	var early: float = animation.value_track_interpolate(brace, 2.8)
	check(brace >= 0 and absf(middle - 0.5) <= 0.02 and early <= 0.2, "test_brace_is_eased",
		"Brace %.3f at 3.0 s (0.5 ± 0.02), %.3f at 2.8 s (at most 0.2)" % [middle, early])
	scene.free()


## C's 10.619 / 10.62 steps fall under the white: wherever two consecutive keys of a Stage or Camera track are a frame
## apart, the flash is all but opaque at both. The pair tracks keep C's two values, at 10.6 and 10.6333, with nothing
## between C's key before the pair and 10.6 (so Heat is 1.0 at 10.6 and 0 at 10.6333).
func test_steps_under_the_white() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var flash := animation.find_track(^"Overlay:Flash", Animation.TYPE_VALUE)
	var open := []
	for track in animation.get_track_count():
		var path := str(animation.track_get_path(track))
		if animation.track_get_type(track) not in [Animation.TYPE_VALUE, Animation.TYPE_BEZIER] \
				or not (path.begins_with("Stage/") or path.begins_with("Camera:")):
			continue
		for key in range(1, animation.track_get_key_count(track)):
			var before := animation.track_get_key_time(track, key - 1)
			var after := animation.track_get_key_time(track, key)
			if after - before > FRAME + GRID:
				continue
			for time in [before, after]:
				var alpha: float = animation.value_track_interpolate(flash, time).a
				if alpha < WHITE:
					open.append("%s at %.4f s: flash %.2f" % [path, time, alpha])
	var wrong := []
	for path in HAIR_PAIRS:
		var track := animation.find_track(NodePath(path), Animation.TYPE_VALUE)
		if track < 0:
			wrong.append("no track %s" % path)
			continue
		var pair: Array = HAIR_PAIRS[path]
		var at := animation.track_find_key(track, PAIR_AT, Animation.FIND_MODE_APPROX)
		var after := animation.track_find_key(track, PAIR_AFTER, Animation.FIND_MODE_APPROX)
		if at < 0 or absf(animation.track_get_key_time(track, at) - PAIR_AT) > GRID \
				or absf(float(animation.track_get_key_value(track, at)) - pair[1]) > PAIR_TOLERANCE:
			wrong.append("%s at %s is not %s" % [path, PAIR_AT, pair[1]])
		if after < 0 or absf(animation.track_get_key_time(track, after) - PAIR_AFTER) > GRID \
				or absf(float(animation.track_get_key_value(track, after)) - pair[2]) > PAIR_TOLERANCE:
			wrong.append("%s at %s is not %s" % [path, PAIR_AFTER, pair[2]])
		for key in animation.track_get_key_count(track):
			var time := animation.track_get_key_time(track, key)
			if time > pair[0] + GRID and time < PAIR_AT - GRID:
				wrong.append("%s has a key at %s between %s and %s" % [path, time, pair[0], PAIR_AT])
	check(open.is_empty() and wrong.is_empty(), "test_steps_under_the_white",
		"frame-apart keys outside the white: %s; the pairs: %s" % [open.slice(0, 4), wrong.slice(0, 4)])
	scene.free()


## No value track that is continuous or captures, and no Bezier track, holds one value that its RESET value already is:
## the opening would key nothing.
func test_no_constant_tracks() -> void:
	var scene := instance()
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	var opening := timeline.get_animation("opening")
	var reset := timeline.get_animation("RESET")
	var constant := []
	for track in opening.get_track_count():
		if not is_continuous(opening, track):
			continue
		var twin := reset.find_track(opening.track_get_path(track), Animation.TYPE_VALUE)
		if twin < 0:
			continue
		var idle: Variant = reset.track_get_key_value(twin, 0)
		var all_idle := range(opening.track_get_key_count(track)).all(func(key: int) -> bool:
			return key_value(opening, track, key) == idle)
		if all_idle:
			constant.append(str(opening.track_get_path(track)))
	check(constant.is_empty(), "test_no_constant_tracks", "constant tracks: %s" % [constant])
	scene.free()


## No light is shown or hidden, no light changes its shadows or its sky mode, and fog is never switched: each would
## change which shader variants a frame needs.
func test_no_light_toggles() -> void:
	var scene := instance()
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	var toggles := []
	for animation_name in ["opening", "RESET"]:
		var animation := timeline.get_animation(animation_name)
		for track in animation.get_track_count():
			var path := animation.track_get_path(track)
			var node := scene.get_node_or_null(NodePath(path.get_concatenated_names()))
			var property := path.get_concatenated_subnames()
			if (node is Light3D and property in ["visible", "shadow_enabled", "sky_mode"]) or property == "fog_enabled":
				toggles.append("%s %s" % [animation_name, path])
	check(toggles.is_empty(), "test_no_light_toggles", "toggles: %s" % [toggles])
	scene.free()


## From 0.6 to 3.3 s no ray from the eye to five points on his posed head (the Head bone, and 8 cm sideways and up from
## it) meets the Titan's hull or cockpit, the glass excluded: the canopy's frame never crosses his face.
func test_face_in_sight() -> void:
	var scene := posed_scene()
	var animation := opening_of(scene)
	var skeleton := scene.get_node(SKELETON) as Skeleton3D
	var head := skeleton.find_bone("Head")
	var meshes := hull_meshes(scene)
	var blocked := []
	var samples := 0
	var control := crosses_hull(scene, meshes)
	for step in range(roundi(FACE_FROM / SAMPLE), roundi(FACE_TO / SAMPLE) + 1):
		var time := step * SAMPLE
		pose(scene, time)
		var eye: Vector3 = camera_at(animation, "Eye", time)
		var centre := skeleton.global_transform * skeleton.get_bone_global_pose(head).origin
		var points := [centre, centre + Vector3.RIGHT * HEAD_SPREAD, centre + Vector3.LEFT * HEAD_SPREAD,
			centre + Vector3.UP * HEAD_SPREAD, centre + Vector3.DOWN * HEAD_SPREAD]
		var hidden := points.filter(func(point: Vector3) -> bool: return hull_between(meshes, eye, point))
		samples += 1
		if not hidden.is_empty():
			blocked.append("%.3f s (%d of 5)" % [time, hidden.size()])
	check(head >= 0 and meshes.size() > 0 and control and blocked.is_empty(), "test_face_in_sight",
		"%d samples, head bone %d, %d hull meshes, a ray through the hull's middle hits it: %s; blocked at %d: "
		% [samples, head, meshes.size(), control, blocked.size()]
		+ "first %s, last %s" % [blocked.slice(0, 1), blocked.slice(-1)])
	scene.free()


## The push-in on his face is steady: from 0.8 to 3.1 s the approach speed to the fixed face point stays between half
## and one and a half times its mean over that span (no stop, no surge); from 0.6 to 3.3 s the distance and the fov
## never grow.
func test_push_in_is_steady() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var face: Vector3 = scene.get_node(PLASMA + "/BowShock").FacePoint
	var from := roundi(PUSH_FROM / SAMPLE)
	var to := roundi(PUSH_TO / SAMPLE)
	var distance := func(step: int) -> float:
		return (camera_at(animation, "Eye", step * SAMPLE) as Vector3).distance_to(face)
	var mean: float = (distance.call(from) - distance.call(to)) / ((to - from) * SAMPLE)
	var slowest := INF
	var fastest := -INF
	var slow_at := 0.0
	var fast_at := 0.0
	for step in range(from, to + 1):
		var speed: float = (distance.call(step - 1) - distance.call(step + 1)) / (2.0 * SAMPLE)
		if speed < slowest:
			slowest = speed
			slow_at = step * SAMPLE
		if speed > fastest:
			fastest = speed
			fast_at = step * SAMPLE
	var grew := []
	var zoomed_out := []
	for step in range(roundi(FACE_FROM / SAMPLE), roundi(FACE_TO / SAMPLE)):
		if distance.call(step + 1) > distance.call(step) + 1e-6:
			grew.append("%.3f s" % (step * SAMPLE))
		if camera_at(animation, "fov", (step + 1) * SAMPLE) > camera_at(animation, "fov", step * SAMPLE) + 1e-6:
			zoomed_out.append("%.3f s" % (step * SAMPLE))
	check(face == FACE_POINT and mean > 0.0 and slowest >= PUSH_SLOWEST * mean and fastest <= PUSH_FASTEST * mean
		and grew.is_empty() and zoomed_out.is_empty(), "test_push_in_is_steady",
		("mean %.3f m/s (%.2f to %.2f x); slowest %.3f at %.3f s, fastest %.3f at %.3f s; the distance grows at %d "
		+ "samples (first %s), the fov at %d (first %s)") % [mean, PUSH_SLOWEST, PUSH_FASTEST, slowest, slow_at,
		fastest, fast_at, grew.size(), grew.slice(0, 1), zoomed_out.size(), zoomed_out.slice(0, 1)])
	scene.free()


## The eye accelerates under 60 m/s^2 at every 1/60 s sample, except in the pull-out from his face (3.3 to 3.9 s).
func test_eye_acceleration() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var worst := 0.0
	var where := 0.0
	for step in range(1, roundi(LENGTH / SAMPLE)):
		var time := step * SAMPLE
		if time >= EXEMPT_FROM - 1e-3 and time <= EXEMPT_TO + 1e-3:
			continue
		var second: Vector3 = camera_at(animation, "Eye", time + SAMPLE) - 2.0 * camera_at(animation, "Eye", time) \
			+ camera_at(animation, "Eye", time - SAMPLE)
		var acceleration := second.length() / (SAMPLE * SAMPLE)
		if acceleration > worst:
			worst = acceleration
			where = time
	check(worst < EYE_ACCELERATION, "test_eye_acceleration",
		"the most is %.1f m/s^2 at %.3f s (under %.0f outside %.1f to %.1f s)"
		% [worst, where, EYE_ACCELERATION, EXEMPT_FROM, EXEMPT_TO])
	scene.free()


## From 6.8 to 10.4 s the eye's distance to the ship rises to one farthest point and never rises after it (one
## pull-out, no second), and no out-then-in turnaround is sharper than 60 m/s^2 (its second difference).
func test_no_rubber_band() -> void:
	var scene := instance()
	root.add_child(scene)
	var animation := opening_of(scene)
	var ship := (scene.get_node(BODY) as Node3D).global_position
	var from := roundi(PULL_FROM / SAMPLE)
	var to := roundi(PULL_TO / SAMPLE)
	var distances := []
	for step in range(from - 1, to + 2):
		distances.append((camera_at(animation, "Eye", step * SAMPLE) as Vector3).distance_to(ship))
	var farthest := 1
	for index in range(1, distances.size() - 1):
		if distances[index] > distances[farthest]:
			farthest = index
	var rises := []
	for index in range(1, distances.size() - 1):
		if index > farthest and distances[index] > distances[index - 1] + 1e-4:
			rises.append("%.3f s" % ((from + index - 1) * SAMPLE))
	var sharpest := 0.0
	var sharpest_at := 0.0
	for index in range(1, distances.size() - 1):
		var second: float = (distances[index + 1] - 2.0 * distances[index] + distances[index - 1]) / (SAMPLE * SAMPLE)
		if second < sharpest:
			sharpest = second
			sharpest_at = (from + index - 1) * SAMPLE
	check(rises.is_empty() and sharpest >= TURNAROUND, "test_no_rubber_band",
		("farthest %.1f m at %.3f s; it rises again at %d samples (first %s); sharpest turnaround %.1f m/s^2 at %.3f s "
		+ "(at least %.0f)") % [distances[farthest], (from + farthest - 1) * SAMPLE, rises.size(), rises.slice(0, 1),
		sharpest, sharpest_at, TURNAROUND])
	scene.free()


## The camera's roll changes by under ROLL_STEP degrees between two 1/60 s samples, over the whole run.
func test_roll_rate() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var worst := 0.0
	var where := 0.0
	for step in range(0, roundi(LENGTH / SAMPLE)):
		var change := absf(float(camera_at(animation, "Roll", (step + 1) * SAMPLE))
			- float(camera_at(animation, "Roll", step * SAMPLE)))
		if change > worst:
			worst = change
			where = step * SAMPLE
	check(worst < ROLL_STEP, "test_roll_rate", "the most is %.3f degrees per 1/60 s at %.3f s (under %.1f)"
		% [worst, where, ROLL_STEP])
	scene.free()


## The picture's top (the camera's Y) turns by under 3 degrees between two 1/60 s samples of the keyed Eye, Target and
## Roll, wherever the flash is not yet white: a shot that crossed the camera's near-vertical band would flip its up from
## +Y to +Z and pop the picture. The shake is not part of it (Shake 0 here: its own tests cover it).
func test_picture_top_never_pops() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var camera = load(CAMERA_SCRIPT).new()
	var worst := 0.0
	var where := 0.0
	var counted := 0
	var previous := Vector3.ZERO
	for step in range(0, roundi(LENGTH / SAMPLE) + 1):
		var time := step * SAMPLE
		camera.Eye = camera_at(animation, "Eye", time)
		camera.Target = camera_at(animation, "Target", time)
		camera.Roll = camera_at(animation, "Roll", time)
		var top: Vector3 = (camera.Shot() as Transform3D).basis.y
		if step > 0 and flash_at(animation, time) < WHITE and flash_at(animation, time - SAMPLE) < WHITE:
			var turn := rad_to_deg(top.angle_to(previous))
			counted += 1
			if turn > worst:
				worst = turn
				where = time
		previous = top
	check(counted > 0 and worst < TOP_TURN_STEP, "test_picture_top_never_pops",
		"the most is %.3f degrees per 1/60 s at %.3f s over %d samples (under %.1f)" % [worst, where, counted,
		TOP_TURN_STEP])
	camera.free()
	scene.free()


## The camera's shake stays at most QUIET_SHAKE from the start to FACE_TO (3.3 s): his face is steady.
func test_shake_quiet_on_his_face() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var worst := 0.0
	for step in range(0, roundi(FACE_TO / SAMPLE) + 1):
		worst = maxf(worst, camera_at(animation, "Shake", step * SAMPLE))
	check(worst <= QUIET_SHAKE + 1e-6, "test_shake_quiet_on_his_face",
		"the most is %.3f from 0 to %.1f s (at most %.1f)" % [worst, FACE_TO, QUIET_SHAKE])
	scene.free()


## At every sample the two foot marks are outside the frame or behind the hull; on failure it lists every moment they
## show. The frame is the whole 1280x720 picture, the letterbox ignored.
func test_feet_hidden() -> void:
	var scene := posed_scene()
	var animation := opening_of(scene)
	var meshes := hull_meshes(scene)
	var view := SubViewport.new()
	view.size = FRAME_SIZE
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	var source := scene.get_node("Camera") as Camera3D
	camera.near = source.near
	camera.far = source.far
	camera.keep_aspect = source.keep_aspect
	var shot := Camera3D.new()
	shot.set_script(load(CAMERA_SCRIPT))
	var feet := [scene.get_node(PILOT + "/Marks/LeftFoot"), scene.get_node(PILOT + "/Marks/RightFoot")]
	var control := crosses_hull(scene, meshes)
	var showing := []
	for step in range(0, roundi(LENGTH / SAMPLE) + 1):
		var time := step * SAMPLE
		pose(scene, time)
		for property in ["Eye", "Target", "Roll", "Shake", "ShakePhase"]:
			shot.set(property, camera_at(animation, property, time))
		camera.global_transform = shot.Shot()
		camera.fov = camera_at(animation, "fov", time)
		camera.near = camera_at(animation, "near", time)
		var seen := []
		for foot in feet:
			var point: Vector3 = foot.global_position
			var at := camera.unproject_position(point)
			var inside := not camera.is_position_behind(point) and at.x >= 0.0 and at.x <= FRAME_SIZE.x \
				and at.y >= 0.0 and at.y <= FRAME_SIZE.y
			if inside and not hull_between(meshes, camera.global_position, point):
				seen.append(foot.name)
		if not seen.is_empty():
			showing.append([time, seen])
	var spans := []
	for entry in showing:
		if not spans.is_empty() and entry[0] - spans[-1][1] < SAMPLE * 1.5 and spans[-1][2] == entry[1]:
			spans[-1][1] = entry[0]
		else:
			spans.append([entry[0], entry[0], entry[1]])
	var lines := spans.map(func(span: Array) -> String: return "%.3f to %.3f s: %s" % span)
	check(control and showing.is_empty(), "test_feet_hidden",
		"a ray through the hull's middle hits it: %s; %d samples show a foot mark: %s"
		% [control, showing.size(), "; ".join(lines)])
	shot.free()
	view.free()
	scene.free()


## The nose follows the flown path: at every 1/60 s sample where the flash is not yet white, Pitch is within 2 degrees
## of the pitch of the path the keyed Altitude and Distance fly (their change over the 1/30 s around the sample).
func test_pitch_follows_the_path() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var off := []
	var worst := 0.0
	var samples := 0
	for step in range(0, roundi(LENGTH / SAMPLE) + 1):
		var time := step * SAMPLE
		if flash_at(animation, time) >= WHITE:
			continue
		var before := world_at(animation, maxf(time - SAMPLE, 0.0))
		var after := world_at(animation, minf(time + SAMPLE, LENGTH))
		var path := path_pitch(after.altitude - before.altitude, after.distance - before.distance)
		var miss := absf(world_at(animation, time).pitch - path)
		samples += 1
		worst = maxf(worst, miss)
		if miss > PITCH_TOLERANCE:
			off.append("%.3f s (%.1f)" % [time, miss])
	check(samples > 0 and off.is_empty(), "test_pitch_follows_the_path",
		("%d samples where the flash is under %s, the worst %.2f degrees off the path (limit %s); over at %d: "
			+ "first %s, last %s")
		% [samples, WHITE, worst, PITCH_TOLERANCE, off.size(), off.slice(0, 1), off.slice(-1)])
	scene.free()


## The nose never turns more than a degree between two 1/60 s samples, under the white as well.
func test_pitch_is_smooth() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var worst := 0.0
	var worst_at := 0.0
	var previous: float = world_at(animation, 0.0).pitch
	for step in range(1, roundi(LENGTH / SAMPLE) + 1):
		var pitch: float = world_at(animation, step * SAMPLE).pitch
		if absf(pitch - previous) > worst:
			worst = absf(pitch - previous)
			worst_at = step * SAMPLE
		previous = pitch
	check(worst < PITCH_STEP, "test_pitch_is_smooth",
		"the most is %.3f degrees per 1/60 s at %.3f s (under %s)" % [worst, worst_at, PITCH_STEP])
	scene.free()


## The lens never comes within a puff's near fade of it before the flash is white: the puff material fades a puff out
## over its last `near_fade_to` metres, and that stipple must not show. A puff's reach is that distance plus its radius.
func test_white_before_the_puffs() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var fade: float = scene.get_node(WORLD + "/Ground/Clouds").PuffMaterial.get_shader_parameter("near_fade_to")
	var puffs := puff_arrays(scene, "all")
	var centres: PackedVector3Array = puffs[0]
	var radii: PackedFloat32Array = puffs[1]
	var seen := []
	var closest := INF
	for step in range(0, roundi(LENGTH / SAMPLE) + 1):
		var time := step * SAMPLE
		if flash_at(animation, time) >= WHITE:
			continue
		var lens := to_ground(scene, animation, time, camera_at(animation, "Eye", time))
		for index in centres.size():
			var margin := lens.distance_to(centres[index]) - (fade + radii[index])
			closest = minf(closest, margin)
			if margin < 0.0:
				seen.append("%.3f s" % time)
				break
	check(seen.is_empty(), "test_white_before_the_puffs",
		"%d puffs, near fade %s m; the lens is in a puff's reach before the white at %d samples (first %s, last %s); "
		% [centres.size(), fade, seen.size(), seen.slice(0, 1), seen.slice(-1)]
		+ "the least clearance %.1f m" % closest)
	scene.free()


## The ship goes in at the deck's top and comes out under it: inside the deck's height band at every sample of the punch
## (10.45 to 10.9 s), below its lowest puff from 11.0 s on; the dive cloud lies under the ship's path at 10.45 s; and
## the camera at 11.1 s is inside the clearing. The deck is its own clouds, not the low clouds or the dive cloud.
func test_into_and_out_of_the_deck() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var clouds := scene.get_node(WORLD + "/Ground/Clouds")
	var clearing: Vector2 = clouds.ClearCentre
	var clear_radius: float = clouds.ClearRadius
	var deck := puff_arrays(scene, "deck")
	var lowest: float = Array(deck[2]).min() if deck[2].size() > 0 else INF
	var highest: float = Array(deck[3]).max() if deck[3].size() > 0 else -INF
	var outside := []
	for step in range(roundi(PUNCH_FROM / SAMPLE), roundi(PUNCH_TO / SAMPLE) + 1):
		var altitude: float = world_at(animation, step * SAMPLE).altitude
		if altitude < lowest or altitude > highest:
			outside.append("%.3f s (%.1f m)" % [step * SAMPLE, altitude])
	var above := []
	for step in range(roundi(OUT_OF_DECK / SAMPLE), roundi(LENGTH / SAMPLE) + 1):
		var altitude: float = world_at(animation, step * SAMPLE).altitude
		if altitude >= lowest:
			above.append("%.3f s (%.1f m)" % [step * SAMPLE, altitude])
	var ship := ship_in_ground(scene, animation, DIVE_AT)
	var dive := puff_arrays(scene, "dive")
	var below := 0
	for index in dive[0].size():
		var centre: Vector3 = dive[0][index]
		if ship.y > centre.y and Vector2(ship.x - centre.x, ship.z - centre.z).length() <= dive[1][index]:
			below += 1
	var camera := to_ground(scene, animation, CLEARING_AT, camera_at(animation, "Eye", CLEARING_AT))
	var from_clearing := Vector2(camera.x, camera.z).distance_to(clearing)
	var in_clearing := from_clearing <= clear_radius
	var detail := "deck band %.1f to %.1f m; outside it in the punch at %d samples (first %s); "
	detail += "not below it from 11 s at %d "
	detail += "(first %s); the ship at 10.45 s is over %d of the dive cloud's %d puffs, inside their reach from above; "
	detail += "the camera at 11.1 s is %.0f m from the clearing's middle (radius %s)"
	check(deck[0].size() > 0 and outside.is_empty() and above.is_empty() and below > 0 and in_clearing,
		"test_into_and_out_of_the_deck", detail % [lowest, highest, outside.size(), outside.slice(0, 1), above.size(),
		above.slice(0, 1), below, dive[0].size(), from_clearing, clear_radius])
	scene.free()


## The sea's edge is farther from the camera than the fog's end plus a kilometre, at every sample: the fog hides it.
func test_sea_past_the_fog() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var ocean := scene.get_node(WORLD + "/Ground/Ocean") as MeshInstance3D
	var half: Vector2 = (ocean.mesh as PlaneMesh).size / 2.0
	var fog_end: float = (scene.get_node("Camera") as Camera3D).environment.fog_depth_end
	var nearest := INF
	var nearest_at := 0.0
	for step in range(0, roundi(LENGTH / SAMPLE) + 1):
		var time := step * SAMPLE
		var lens := to_ground(scene, animation, time, camera_at(animation, "Eye", time))
		var across := minf(half.x - absf(lens.x - ocean.position.x), half.y - absf(lens.z - ocean.position.z))
		var edge := Vector2(maxf(across, 0.0), lens.y - ocean.position.y).length()
		if edge < nearest:
			nearest = edge
			nearest_at = time
	check(nearest > fog_end + SEA_MARGIN, "test_sea_past_the_fog",
		"the edge is at least %.0f m away at %.3f s (fog ends at %s, plus %s)"
		% [nearest, nearest_at, fog_end, SEA_MARGIN])
	scene.free()


## The cloud deck does not crawl across the picture in the swoop: the largest move of any puff centre between two 1/60 s
## samples from 9.6 to 10.45 s, in a 1280x720 picture, is at most half what PREVIEW_SWOOP_PUFF_PX (per 1/30 s) was.
func test_swoop_puff_motion() -> void:
	var scene := posed_scene()
	var camera := scene.get_node("Camera") as Camera3D
	var world := scene.get_node(WORLD)
	var puffs := puff_arrays(scene, "all")
	var centres: PackedVector3Array = puffs[0]
	var view := SubViewport.new()
	view.size = FRAME_SIZE
	root.add_child(view)
	var shot := Camera3D.new()
	view.add_child(shot)
	shot.near = camera.near
	shot.far = camera.far
	shot.keep_aspect = camera.keep_aspect
	var previous := {}
	var worst := 0.0
	var worst_at := 0.0
	var samples := 0
	for step in range(roundi(SWOOP_FROM / SAMPLE), roundi(SWOOP_TO / SAMPLE) + 1):
		var time := step * SAMPLE
		pose(scene, time)
		shot.fov = camera.fov
		shot.global_transform = camera.call("Shot")
		var turn: Basis = world.WorldBasis()
		var ground: Vector3 = world.GroundPosition()
		var now := {}
		for index in centres.size():
			var point: Vector3 = turn * (ground + centres[index])
			if shot.is_position_behind(point):
				continue
			var screen := shot.unproject_position(point)
			if screen.x < 0.0 or screen.y < 0.0 or screen.x > FRAME_SIZE.x or screen.y > FRAME_SIZE.y:
				continue
			now[index] = screen
			if previous.has(index) and screen.distance_to(previous[index]) > worst:
				worst = screen.distance_to(previous[index])
				worst_at = time
		previous = now
		samples += 1
	check(samples > 0 and worst <= PREVIEW_SWOOP_PUFF_PX / 2.0, "test_swoop_puff_motion",
		"the most is %.2f px per 1/60 s at %.3f s over %d samples (at most %.2f, half of %s)"
		% [worst, worst_at, samples, PREVIEW_SWOOP_PUFF_PX / 2.0, PREVIEW_SWOOP_PUFF_PX])
	view.free()
	scene.free()


## The glass starts to glow only once the fire has: at every 1/60 s sample where the plasma's Heat is below 0.3,
## CanopyGlow:Glow still has its 0 s value.
func test_glow_follows_the_fire() -> void:
	var scene := instance()
	var animation := opening_of(scene)
	var heat := curve_track(animation, PLASMA + ":Heat")
	var glow := curve_track(animation, PLASMA + "/CanopyGlow:Glow")
	var at_rest: float = curve_at(animation, glow, 0.0)
	var early := 0
	var first := -1.0
	for step in range(0, roundi(LENGTH / SAMPLE) + 1):
		var time := step * SAMPLE
		if float(curve_at(animation, heat, time)) >= FIRST_HEAT:
			break
		if absf(float(curve_at(animation, glow, time)) - at_rest) > 1e-4:
			early += 1
			if first < 0.0:
				first = time
	check(heat >= 0 and glow >= 0 and early == 0, "test_glow_follows_the_fire",
		"%d samples glow before the heat reaches %s (first at %.3f s)" % [early, FIRST_HEAT, first])
	scene.free()


## In the reveal (11.4 to 14.3 s) the ship drifts and banks: its projected centre, through the 1280x720 picture of the
## CutsceneCamera, ends up at least 15 % of the frame's width from where it was at 11.4 s, and the keyed rotation z of
## Stage/Ship spans at least 5 degrees and stays within +-10. Both are sampled every 1/30 s.
func test_reveal_moves() -> void:
	var scene := posed_scene()
	var animation := opening_of(scene)
	var camera := scene.get_node("Camera") as Camera3D
	var rotation := curve_track(animation, SHIP + ":rotation")
	var view := SubViewport.new()
	view.size = FRAME_SIZE
	root.add_child(view)
	var shot := Camera3D.new()
	view.add_child(shot)
	shot.near = camera.near
	shot.far = camera.far
	shot.keep_aspect = camera.keep_aspect
	var first := Vector2.ZERO
	var farthest := 0.0
	var lowest := INF
	var highest := -INF
	for step in range(roundi(REVEAL_FROM / FRAME), roundi(REVEAL_TO / FRAME) + 1):
		var time := step * FRAME
		pose(scene, time)
		shot.fov = camera.fov
		shot.global_transform = camera.call("Shot")
		var centre := shot.unproject_position(ship_centre(scene))
		if step == roundi(REVEAL_FROM / FRAME):
			first = centre
		farthest = maxf(farthest, centre.distance_to(first))
		if rotation >= 0:
			var bank := rad_to_deg((curve_at(animation, rotation, time) as Vector3).z)
			lowest = minf(lowest, bank)
			highest = maxf(highest, bank)
	check(rotation >= 0 and farthest >= REVEAL_MOVE * FRAME_SIZE.x and highest - lowest >= SHIP_BANK_SPAN
		and lowest >= -SHIP_BANK_LIMIT and highest <= SHIP_BANK_LIMIT, "test_reveal_moves",
		"the ship's centre is %.0f px from where it was at %.1f s (at least %.0f); its bank runs %.2f to %.2f degrees "
		% [farthest, REVEAL_FROM, REVEAL_MOVE * FRAME_SIZE.x, lowest, highest]
		+ "(a span of %.1f at least, within +-%.0f)" % [SHIP_BANK_SPAN, SHIP_BANK_LIMIT])
	view.free()
	scene.free()


## The scene in the tree with the Timeline on `opening` and standing still, so that pose() sets it at a time.
func posed_scene() -> Node:
	var scene := instance()
	root.add_child(scene)
	(scene.get_node("Timeline") as AnimationPlayer).assigned_animation = "opening"
	return scene


## Poses the scene at a time from a stop: every keyed value and the pilot's clip, then the seated pose at once.
func pose(scene: Node, time: float) -> void:
	(scene.get_node("Timeline") as AnimationPlayer).seek(time, true)
	(scene.get_node(SKELETON) as Skeleton3D).notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


## What the camera's track `name` holds at a time.
func camera_at(animation: Animation, name: String, time: float) -> Variant:
	return curve_at(animation, curve_track(animation, "Camera:" + name), time)


## The middle of the Titan's hull and cockpit, in the scene's space as the ship stands now (the Ship node's turn
## included): the box of their meshes in the Ship's own space, carried by its global transform.
func ship_centre(scene: Node) -> Vector3:
	var ship := scene.get_node(SHIP) as Node3D
	var inverse := ship.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for pair in hull_meshes(scene):
		var part: AABB = inverse * pair[0].global_transform * pair[0].get_aabb()
		box = part if first else box.merge(part)
		first = false
	return ship.global_transform * box.get_center()


## The Titan's hull and cockpit as [mesh instance, triangle mesh] pairs (the glass left out).
func hull_meshes(scene: Node) -> Array:
	var found := []
	for part in ["Hull", "Cockpit"]:
		var node := scene.get_node(BODY + "/Titan/" + part)
		for candidate in [node] + node.find_children("*", "MeshInstance3D", true, false):
			if candidate is MeshInstance3D and candidate.mesh != null:
				found.append([candidate, candidate.mesh.generate_triangle_mesh()])
	return found


## The positive control of the sight tests: whether a segment through the hull's middle, 100 m long along any of the
## three axes, meets the hull or the cockpit as they stand now (a test that finds nothing in the way proves little
## unless the same helper finds the hull where it is).
func crosses_hull(scene: Node, meshes: Array) -> bool:
	var centre := ship_centre(scene)
	return [Vector3.UP, Vector3.RIGHT, Vector3.BACK].any(func(axis: Vector3) -> bool:
		return hull_between(meshes, centre + axis * 50.0, centre - axis * 50.0))


## Whether the segment from one point to another meets the hull or the cockpit, by their global transforms now.
func hull_between(meshes: Array, from: Vector3, to: Vector3) -> bool:
	for pair in meshes:
		var inverse: Transform3D = pair[0].global_transform.affine_inverse()
		if not (pair[1] as TriangleMesh).intersect_segment(inverse * from, inverse * to).is_empty():
			return true
	return false


func instance() -> Node:
	return load(SCENE).instantiate()


## The nose's pitch, in degrees, of a path that climbs `climb` metres while it goes `forward` (FlightWorld.PathPitch).
func path_pitch(climb: float, forward: float) -> float:
	return rad_to_deg(atan2(-climb, forward))


## What the world's keyed tracks hold at a time: {altitude, distance, pitch}, from the curves alone.
func world_at(animation: Animation, time: float) -> Dictionary:
	return {
		"altitude": float(curve_at(animation, curve_track(animation, WORLD + ":Altitude"), time)),
		"distance": float(curve_at(animation, curve_track(animation, WORLD + ":Distance"), time)),
		"pitch": float(curve_at(animation, curve_track(animation, WORLD + ":Pitch"), time)),
	}


## The flash's alpha at a time.
func flash_at(animation: Animation, time: float) -> float:
	return (curve_at(animation, curve_track(animation, "Overlay:Flash"), time) as Color).a


## A point of the scene's space, in the Ground's space (where the clouds and the sea are), with the world as keyed at a
## time: the inverse of what FlightWorld does (Ground sits at GroundPosition, the world turned by Pitch about the ship).
func to_ground(scene: Node, animation: Animation, time: float, point: Vector3) -> Vector3:
	var state := world_at(animation, time)
	var offset: Vector2 = scene.get_node(WORLD).IslandOffset
	var turn := Basis(Vector3.RIGHT, deg_to_rad(state.pitch))
	return turn.inverse() * point - Vector3(offset.x, -state.altitude, offset.y + state.distance)


## The ship's place in Ground space at a time.
func ship_in_ground(scene: Node, animation: Animation, time: float) -> Vector3:
	return to_ground(scene, animation, time, Vector3.ZERO)


## The puffs of the clouds as [centres, radii, bottoms, tops] in Ground space: the largest radius of each puff and the
## height of its lowest and its highest point. `which` is "all" of them, the "deck" alone (without the low clouds and
## the dive cloud) or the "dive" cloud alone.
func puff_arrays(scene: Node, which: String) -> Array:
	var clouds := scene.get_node(WORLD + "/Ground/Clouds")
	var count: int = clouds.Count
	var low: PackedVector3Array = clouds.LowClouds
	var dive_size: float = clouds.DiveSize
	if which == "dive":
		clouds.Count = 0
		clouds.LowClouds = PackedVector3Array()
	elif which == "deck":
		clouds.LowClouds = PackedVector3Array()
		clouds.DiveSize = 0.0
	var probe = load("res://tests/CutsceneProbe.cs").new()
	var placed: Array = probe.PuffTransforms(clouds)
	clouds.Count = count
	clouds.LowClouds = low
	clouds.DiveSize = dive_size
	var centres := PackedVector3Array()
	var radii := PackedFloat32Array()
	var bottoms := PackedFloat32Array()
	var tops := PackedFloat32Array()
	for puff: Transform3D in placed:
		var rows := puff.basis.transposed()
		var half_height: float = rows.y.length()
		var radius := maxf(maxf(rows.x.length(), half_height), rows.z.length())
		if which == "deck" and radius < 1e-3:
			continue
		centres.append(puff.origin)
		radii.append(radius)
		bottoms.append(puff.origin.y - half_height)
		tops.append(puff.origin.y + half_height)
	return [centres, radii, bottoms, tops]


func opening_of(scene: Node) -> Animation:
	return (scene.get_node("Timeline") as AnimationPlayer).get_animation("opening")


## The node and everything under it, internal children left out.
func nodes_of(scene: Node) -> Array:
	return [scene] + scene.find_children("*", "", true, false)


## The index of the track that keys a path as a curve, a value track or a Bezier one; -1 if there is none.
func curve_track(animation: Animation, path: String) -> int:
	var track := animation.find_track(NodePath(path), Animation.TYPE_VALUE)
	return track if track >= 0 else animation.find_track(NodePath(path), Animation.TYPE_BEZIER)


## A curve track's value at a time, by the engine's own interpolation for its type.
func curve_at(animation: Animation, track: int, time: float) -> Variant:
	if animation.track_get_type(track) == Animation.TYPE_BEZIER:
		return animation.bezier_track_interpolate(track, time)
	return animation.value_track_interpolate(track, time)


## A key's value; for a Bezier key the value alone, not its handles.
func key_value(animation: Animation, track: int, key: int) -> Variant:
	if animation.track_get_type(track) == Animation.TYPE_BEZIER:
		return animation.bezier_track_get_key_value(track, key)
	return animation.track_get_key_value(track, key)


## Whether a track is a curve: a Bezier track, or a value track that is continuous or captures (not discrete).
func is_continuous(animation: Animation, track: int) -> bool:
	match animation.track_get_type(track):
		Animation.TYPE_BEZIER:
			return true
		Animation.TYPE_VALUE:
			return animation.value_track_get_update_mode(track) != Animation.UPDATE_DISCRETE
	return false


## What is wrong with a track: its node, its property, or the keys that name something that is not there; "" if nothing.
func track_problem(scene: Node, animation: Animation, track: int) -> String:
	var path := animation.track_get_path(track)
	var node := scene.get_node_or_null(NodePath(path.get_concatenated_names()))
	if node == null:
		return "no node"
	match animation.track_get_type(track):
		Animation.TYPE_VALUE, Animation.TYPE_BEZIER:
			var names := path.get_concatenated_subnames().split(":")
			if not node.get_property_list().any(func(property: Dictionary) -> bool: return property.name == names[0]):
				return "no property %s" % names[0]
			for depth in range(1, names.size()):
				var inner: Variant = node.get_indexed(NodePath(":" + ":".join(names.slice(0, depth))))
				if inner is Resource:
					return "ends inside the resource %s" % names[depth - 1]
			if node.get_indexed(NodePath(":" + ":".join(names))) == null:
				return "reads null"
		Animation.TYPE_METHOD:
			if node != scene:
				return "not the controller"
		Animation.TYPE_AUDIO:
			if not node is AudioStreamPlayer:
				return "not an AudioStreamPlayer"
		Animation.TYPE_ANIMATION:
			if not node is AnimationPlayer:
				return "not an AnimationPlayer"
	return ""


## The first and the last key value of a discrete value track.
func discrete_ends(animation: Animation, path: String) -> Array:
	var track := animation.find_track(NodePath(path), Animation.TYPE_VALUE)
	if track < 0:
		return []
	var last := animation.track_get_key_count(track) - 1
	return [animation.track_get_key_value(track, 0), animation.track_get_key_value(track, last)]


## A one-track animation of these keys, to read C's curve with the engine's own interpolation.
func c_curve(times: Array, values: Array, interpolation: int) -> Animation:
	var curve := Animation.new()
	curve.length = LENGTH
	var track := curve.add_track(Animation.TYPE_VALUE)
	curve.track_set_path(track, ^"Node:value")
	curve.track_set_interpolation_type(track, interpolation)
	for key in times.size():
		curve.track_insert_key(track, times[key], values[key])
	return curve


## Whether two values are the same: floats to the engine's epsilon, everything else exactly.
func same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	return is_equal_approx(a, b) if a is float else a == b


## Over the reveal the island is where C had it: at 12.5, 13.0 and 14.0 s the middle of the land (the box of its
## meshes), through the 1280x720 picture of the CutsceneCamera, lies at least ISLAND_EDGE of the width from either side
## edge and within ISLAND_TOLERANCE of the width of C's place (C_ISLAND_X). The ship's drift must not turn the view
## away.
func test_reveal_island_holds() -> void:
	var scene := posed_scene()
	var camera := scene.get_node("Camera") as Camera3D
	var view := SubViewport.new()
	view.size = FRAME_SIZE
	root.add_child(view)
	var shot := Camera3D.new()
	view.add_child(shot)
	shot.near = camera.near
	shot.far = camera.far
	shot.keep_aspect = camera.keep_aspect
	var worst := 0.0
	var inside := true
	var report := ""
	for index in C_ISLAND_TIMES.size():
		pose(scene, C_ISLAND_TIMES[index])
		shot.fov = camera.fov
		shot.global_transform = camera.call("Shot")
		var at := shot.unproject_position(land_centre(scene)).x / FRAME_SIZE.x
		worst = maxf(worst, absf(at - C_ISLAND_X[index]))
		inside = inside and at >= ISLAND_EDGE and at <= 1.0 - ISLAND_EDGE
		report += " %.1f s: %.3f (C %.3f)" % [C_ISLAND_TIMES[index], at, C_ISLAND_X[index]]
	check(inside and worst <= ISLAND_TOLERANCE, "test_reveal_island_holds",
		"the island's centre, as a fraction of the width:" + report
		+ "; at least %.2f from the edges, within %.2f of C's" % [ISLAND_EDGE, ISLAND_TOLERANCE])
	view.free()
	scene.free()


## The middle of the land's meshes, in the scene's space as it stands now. The world applies its turn and the ground's
## place on its next frame; with no frame run here, they are applied by hand from what it reports.
func land_centre(scene: Node) -> Vector3:
	var world := scene.get_node(WORLD) as Node3D
	world.basis = world.call("WorldBasis")
	(scene.get_node(WORLD + "/Ground") as Node3D).position = world.call("GroundPosition")
	var land := scene.get_node(LAND) as Node3D
	var box := AABB()
	var first := true
	for node in [land] + land.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D and node.mesh != null:
			var part: AABB = node.global_transform * node.get_aabb()
			box = part if first else box.merge(part)
			first = false
	return box.get_center()


## The look at each of SEEK_TIMES by playing from 0 with the Timeline and the pilot's own player advanced by hand, once
## a frame, at 1/60 s and at 1/30 s, and from a stop by Seek(t, true) to where the play stood: the same camera, world,
## ship body, plasma and cloud uniforms (of what is shown), light energies and overlay values, and the astronaut's 35
## bone poses (seated pose applied) within the most any bone moves in one step of his clip (a clip the track starts
## during play lags its seek by up to one step). The look is a pure function of the timeline's position.
## The play's position is the sum of its steps, a hair off the time (3.4999999999999996 for 3.5), so the seek goes to
## the position the play reached: at 3.5 s and 10.5 s the alarm lamp's square wave (2 Hz) is at an edge, and a hair
## decides which side it is on.
func test_seek_equals_play() -> void:
	var worst := 0.0
	var worst_name := ""
	var shots := 0
	var values := 0
	var report := ""
	for step: float in SEEK_STEPS:
		var played := await played_looks(step)
		var sought := await sought_looks(played.at, step)
		for index in SEEK_TIMES.size():
			var tolerance: float = sought.bone_change[index]
			var seen: Dictionary = played.looks[index] if index < played.looks.size() else {}
			var off := look_gap(sought.looks[index], seen, tolerance)
			shots += 1
			values = sought.looks[index].size()
			if off[0] > worst:
				worst = off[0]
				worst_name = "%s at %s s, step %.4f" % [off[1], SEEK_TIMES[index], step]
			report += " %s" % snappedf(tolerance, 0.0001)
		report += ";"
	check(worst <= 0.0 and shots == SEEK_TIMES.size() * SEEK_STEPS.size() and values > 30,
		"test_seek_equals_play", ("%d looks of %d values; beyond the allowed gap by %s (%s); "
		+ "the bones' allowed gap per time at each step:%s") % [shots, values, worst, worst_name, report])


## Sought to 3.5 s, then played by hand to 4.5 s, the scene draws nothing from the global generator: the same number
## comes out of it after as before.
func test_global_rng_untouched() -> void:
	var scene := instance()
	root.add_child(scene)
	await await_warmup(scene)
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	timeline.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	timeline.play("opening")
	timeline.seek(RNG_FROM, true, true)
	await process_frame
	seed(RNG_SEED)
	var before := randf()
	seed(RNG_SEED)
	for step in roundi((RNG_TO - RNG_FROM) * 60.0):
		timeline.advance(SAMPLE)
		await process_frame
	var after := randf()
	var heat: float = scene.get_node(PLASMA).Heat
	check(before == after and heat > FIRST_HEAT and timeline.current_animation_position >= RNG_TO - 1e-6,
		"test_global_rng_untouched", "randf() %s before, %s after playing %s to %s s (the plasma's Heat %s)"
		% [before, after, RNG_FROM, RNG_TO, heat])
	scene.free()
	await process_frame


## The scene in the tree with the pilot's player set to manual and the skeleton watched: what a look needs besides the
## nodes. Returns {scene, astronaut, skeleton, bones}; bones holds the 35 global poses of the last time the skeleton's
## modifiers ran (a modifier's pose is visible only then).
func watched_scene() -> Dictionary:
	var scene := instance()
	root.add_child(scene)
	var skeleton := scene.get_node(SKELETON) as Skeleton3D
	var bones := []
	(skeleton.get_node("SeatedPose") as SkeletonModifier3D).modification_processed.connect(func() -> void:
		bones.clear()
		for bone in skeleton.get_bone_count():
			bones.append(skeleton.get_bone_global_pose(bone)))
	var astronaut := scene.get_node(PILOT + "/Astronaut/AnimationPlayer") as AnimationPlayer
	astronaut.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return {"scene": scene, "astronaut": astronaut, "skeleton": skeleton, "bones": bones}


## {looks: the look at each time, bone_change: for each time the most any bone moves in one step of the pilot's
## clip}, each time on a fresh scene from a stop, by Seek(t, true): a component's cached state from an earlier seek
## cannot make a seek right that is wrong on its own.
func sought_looks(times: Array, step: float) -> Dictionary:
	var looks := []
	var bone_change := []
	for time: float in times:
		var gameplay_camera := Camera3D.new()
		root.add_child(gameplay_camera)
		gameplay_camera.make_current()
		root.get_node("CameraManager").RegisterGameplayCamera(gameplay_camera)
		var watched := watched_scene()
		var scene: Node = watched.scene
		await await_warmup(scene)
		var timeline := scene.get_node("Timeline") as AnimationPlayer
		timeline.assigned_animation = "opening"
		timeline.seek(time, true)
		await process_frame
		await process_frame
		looks.append(look_of(scene, watched.bones))
		bone_change.append(clip_change(watched, step))
		scene.free()
		gameplay_camera.free()
		stop_effects()
		await process_frame
	return {"looks": looks, "bone_change": bone_change}


## {looks, at}: the look at each of SEEK_TIMES, and the timeline's position then, while playing from 0 with the timeline
## and the pilot's player set to manual and advanced by step each frame, the pilot's right after the timeline.
func played_looks(step: float) -> Dictionary:
	var gameplay_camera := Camera3D.new()
	root.add_child(gameplay_camera)
	gameplay_camera.make_current()
	root.get_node("CameraManager").RegisterGameplayCamera(gameplay_camera)
	var watched := watched_scene()
	var scene: Node = watched.scene
	await await_warmup(scene)
	var timeline := scene.get_node("Timeline") as AnimationPlayer
	timeline.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var probe: RefCounted = load(PROBE).new()
	probe.Play(scene)
	var looks := []
	var at := []
	var frames := 0
	while looks.size() < SEEK_TIMES.size() and frames < roundi(LENGTH / step) + 10:
		await process_frame
		frames += 1
		if timeline.current_animation_position >= SEEK_TIMES[looks.size()] - 1e-6:
			looks.append(look_of(scene, watched.bones))
			at.append(timeline.current_animation_position)
			continue
		timeline.advance(step)
		(watched.astronaut as AnimationPlayer).advance(step)
	timeline.advance(LENGTH) # the run ends, so that PlayOpening returns before the scene is freed
	await process_frame
	scene.free()
	gameplay_camera.free()
	stop_effects()
	await process_frame
	return {"looks": looks, "at": at}


## What the pilot's skeleton moves, at most, in one `step` of his clip as it stands: the clip alone, sought to now, a
## step before and a step after, in the biggest change of any bone's pose between now and either (a bone's path bends,
## so the move to one side alone can be a hair under the move a lag of less than a step makes to the other).
func clip_change(watched: Dictionary, step: float) -> float:
	var astronaut: AnimationPlayer = watched.astronaut
	var now := astronaut.current_animation_position
	var here := bones_at(watched, now)
	return maxf(value_gap(here, bones_at(watched, maxf(now - step, 0.0))),
		value_gap(here, bones_at(watched, now + step)))


## The 35 poses of the pilot's skeleton with his clip alone sought to `at`.
func bones_at(watched: Dictionary, at: float) -> Array:
	(watched.astronaut as AnimationPlayer).seek(at, true)
	(watched.skeleton as Skeleton3D).notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	return watched.bones.duplicate()


## Everything that shows: the camera, the world's turn and the ground's place, the ship's body, every shader
## material's uniforms under the stage, every light's energy under the stage, the overlay and the bones' poses.
func look_of(scene: Node, bones: Array) -> Dictionary:
	var look := {}
	var camera := scene.get_node("Camera") as Camera3D
	look["camera"] = camera.global_transform
	look["camera fov"] = camera.fov
	look["world basis"] = (scene.get_node(WORLD) as Node3D).basis
	look["ground position"] = (scene.get_node(WORLD + "/Ground") as Node3D).position
	look["body"] = (scene.get_node(BODY) as Node3D).transform
	var overlay := scene.get_node("Overlay")
	look["overlay"] = [overlay.Flash, overlay.Fade, overlay.Letterbox]
	for node in below(scene.get_node("Stage")):
		var path := str(scene.get_path_to(node))
		if node is Light3D:
			look["energy " + path] = node.light_energy
		var materials := materials_of(node)
		if not materials.is_empty():
			# A part with nothing to show is left unapplied (the hull glow's hidden copies): its uniforms are the last
			# it showed, which depends on the way here and shows nowhere.
			look["shown " + path] = node.is_visible_in_tree()
		for slot in materials.size():
			if node.is_visible_in_tree():
				look["uniforms %s %d" % [path, slot]] = uniforms_of(materials[slot])
	look["bones"] = bones.duplicate()
	return look


## Every node below node, internal children included.
func below(node: Node) -> Array:
	var found := []
	for child in node.get_children(true):
		found.append(child)
		found.append_array(below(child))
	return found


## The shader materials a node draws with: its override, or its mesh's surfaces'.
func materials_of(node: Node) -> Array:
	var found := []
	if node is MeshInstance3D and node.mesh != null:
		for surface in node.mesh.get_surface_count():
			found.append(node.get_active_material(surface))
	elif node is GeometryInstance3D:
		found.append(node.material_override)
	return found.filter(func(material: Material) -> bool: return material is ShaderMaterial)


## A shader material's uniforms by name, textures left out.
func uniforms_of(material: ShaderMaterial) -> Dictionary:
	var values := {}
	for uniform in material.shader.get_shader_uniform_list():
		var value: Variant = material.get_shader_parameter(uniform.name)
		if value != null and not value is Object:
			values[uniform.name] = value
	return values


## How far `played` is from `sought` beyond what is allowed, with the name of the worst value: the bones may differ by
## `bone_tolerance`, anything else by LOOK_EPSILON. [0.0, ""] when every value is within.
func look_gap(sought: Dictionary, played: Dictionary, bone_tolerance: float) -> Array:
	var worst := [0.0, ""]
	for key: String in sought:
		var allowed := maxf(bone_tolerance, LOOK_EPSILON) if key == "bones" else LOOK_EPSILON
		var beyond := value_gap(sought[key], played.get(key)) - allowed
		if beyond > worst[0]:
			worst = [beyond, key]
	for key: String in played:
		if not sought.has(key):
			return [INF, key]
	return worst


## The biggest difference of any component of two values of the same kind: numbers, vectors, colors, bases,
## transforms, and arrays and dictionaries of them. INF for values that differ otherwise or are of different kinds.
func value_gap(a: Variant, b: Variant) -> float:
	if typeof(a) != typeof(b):
		return INF
	match typeof(a):
		TYPE_FLOAT, TYPE_INT:
			return absf(a - b)
		TYPE_VECTOR2:
			return maxf(absf(a.x - b.x), absf(a.y - b.y))
		TYPE_VECTOR3:
			return maxf(absf(a.x - b.x), maxf(absf(a.y - b.y), absf(a.z - b.z)))
		TYPE_VECTOR4:
			return maxf(maxf(absf(a.x - b.x), absf(a.y - b.y)), maxf(absf(a.z - b.z), absf(a.w - b.w)))
		TYPE_PROJECTION:
			return maxf(maxf(value_gap(a.x, b.x), value_gap(a.y, b.y)), maxf(value_gap(a.z, b.z), value_gap(a.w, b.w)))
		TYPE_COLOR:
			return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))
		TYPE_BASIS:
			return maxf(value_gap(a.x, b.x), maxf(value_gap(a.y, b.y), value_gap(a.z, b.z)))
		TYPE_TRANSFORM3D:
			return maxf(value_gap(a.basis, b.basis), value_gap(a.origin, b.origin))
		TYPE_ARRAY:
			if a.size() != b.size():
				return INF
			var gap := 0.0
			for index in a.size():
				gap = maxf(gap, value_gap(a[index], b[index]))
			return gap
		TYPE_DICTIONARY:
			if a.keys() != b.keys():
				return INF
			var gap := 0.0
			for key in a:
				gap = maxf(gap, value_gap(a[key], b[key]))
			return gap
	return 0.0 if a == b else INF
