extends "res://tests/climate_harness.gd"
## Tests of a climate effect's run: its phases, what it says of them and when it shows, on the sandstorm at Adam's
## ClimateSpawn3; what it says it sent, on a probe effect (tests/ClimateProbe.cs); the harness's go_on guard; and the
## sandstorm's frames at ClimateSpawn1 from the eye, which stands downwind (EYE_AZIMUTH) and looks upwind, the way the
## wall comes: what it leaves at either end of its run, how it replays, steps, freezes and stands anywhere, what it
## sends its fields, and that it makes no garbage:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_run_test.gd
## and again with --rendering-driver opengl3_angle. Effects are disabled, so only Advance() moves them; only
## test_the_game_path_runs_on_its_own lets one run on real frames, as in the game.
## Then the same of the tidal wave at Ève's ClimateSpawn4, from its own eye: its phases, what freeing it or Ève mid-run
## leaves, how it replays, steps and freezes (Ève's sea reads TIME, so a frozen wave is compared where water shows), what
## its fields carry and send its shaders, that it runs on Adam, and that it makes no garbage.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_one_run_signals_each_phase_once",
	"test_a_long_hitch_still_signals_each_phase_once",
	"test_is_playing_spans_the_run",
	"test_play_during_a_run_does_nothing",
	"test_play_after_gone_plays_again",
	"test_play_outside_the_tree_does_nothing",
	"test_a_run_keeps_its_durations",
	"test_the_game_path_runs_on_its_own",
	"test_the_root_hides_outside_the_run",
	"test_the_durations_revert_to_the_storms_own",
	"test_sent_uniforms_name_each_key_and_its_target",
	"test_going_on_without_an_end_fails_at_once",
	"test_nothing_pops_at_gone",
	"test_nothing_pops_in_at_play",
	"test_the_storm_leaves_nothing",
	"test_a_storm_replays_the_same_frames",
	"test_frames_do_not_depend_on_the_step",
	"test_a_frozen_moment_stays_still",
	"test_the_fields_carry_the_preview_rates",
	"test_every_sent_uniform_reaches_a_material",
	"test_storms_make_no_garbage",
	"test_the_storm_looks_the_same_wherever_it_stands",
	"test_storms_in_two_worlds_are_independent",
	"test_a_wave_signals_each_phase_once",
	"test_freeing_a_wave_mid_run_restores_everything",
	"test_freeing_eve_mid_wave_logs_nothing",
	"test_freeing_a_palm_of_a_wave_held_apart_still_finishes",
	"test_freeing_the_surface_of_a_wave_held_apart_still_finishes",
	"test_a_wave_replays_the_same_frames",
	"test_wave_frames_do_not_depend_on_the_step",
	"test_a_frozen_wave_stays_still",
	"test_a_wave_pops_nothing_at_gone",
	"test_a_wave_pops_nothing_in_at_play",
	"test_the_wave_fields_carry_the_preview_rates",
	"test_every_wave_uniform_reaches_a_material",
	"test_a_wave_on_adam_still_runs",
	"test_waves_make_no_garbage",
]
const DURATIONS := ["WarningSeconds", "ActiveSeconds", "DissipationSeconds"]
const PROBE := "res://tests/ClimateProbe.cs"
## The shader of the probe's Mesh: a key SendToAll sends, one a Configure sets and an instance uniform.
const PROBE_SHADER := """shader_type spatial;
uniform float probe_sent;
uniform float probe_configured;
instance uniform float probe_instance;
void fragment() { ALBEDO = vec3(probe_sent + probe_configured + probe_instance); }
"""
## The shader of the probe's Other mesh, which declares none of the probe's keys.
const OTHER_SHADER := """shader_type spatial;
uniform float probe_other;
void fragment() { ALBEDO = vec3(probe_other); }
"""
## The keys every run sends through SendToAll, once at Play() or each frame, but the patch's, which only a run that
## read its place's patch sends. The probe's shaders declare none of them.
const SHARED_KEYS := [&"run_time", &"light", &"curves", &"total", &"phase_times", &"zone_heights", &"zone_box",
		&"zone_rows", &"shore_angle", &"sea_level", &"sun_dir", &"ambient"]
const SPAWN := "ClimateSpawn3"
## What one sandstorm says from Play() to Gone: each phase with its length in s, then Finished.
const ONE_RUN := [["Warning", 10.0], ["Active", 20.0], ["Dissipating", 3.0], ["Gone", 0.0], ["Finished"]]
const TOTAL := 33.0 # s: the sandstorm's 10 + 20 + 3
const WARNING := 10.0 # s
const ACTIVE := 20.0 # s

## The sandstorm's frames, seen by the eye downwind of the zone, on the event frame's +X, looking upwind, at
## ClimateSpawn1: downwind of ClimateSpawn3 the eye stands against a rock.
const KIND := "sandstorm"
const HAZE := "Haze"
const GRIT := "Grit"
const EYE_SPAWN := "ClimateSpawn1"
const EYE_AZIMUTH := PI / 2.0
const DISSIPATING := WARNING + ACTIVE + 0.5 # s: the wall shrinking, the haze thinning
## Nothing pops: the frame is within STILL of the one before Play() on at least STILL_SHARE of its pixels. Guard: while
## the storm shows, at least SHOWN_SHARE of the pixels moved by more than SHOWN.
const STILL := 3 # 255ths
const STILL_SHARE := 0.995
const SHOWN := 20 # 255ths
const SHOWN_SHARE := 0.05
## Where a run can first show: the eye's view, and from straight above with the shot's width framing x ABOVE_START of
## the event frame, the wall's start lines and the zone. From the eye the start lines lie 110 m off, deep in Adam's fog.
enum { EYE_VIEW, START_VIEW }
const VIEWS := [EYE_VIEW, START_VIEW]
const ABOVE_START := Vector2(-100.0, 20.0) # m
const REPLAY_TIMES := [5.0, WARNING + 2.0, DISSIPATING]
## A moment of the storm reached in steps of 1/60 s, 1/25 s or one step gives frames within STEP_TOLERANCE.
const STEPPED_AT := 15.0 # s
const STEPS := [1.0 / 60.0, 1.0 / 25.0, STEPPED_AT]
const STEP_TOLERANCE := 2 # 255ths
const FROZEN_FRAMES := 60
## The preview's rates, in particles a second at their peak, and how near the fields' must be.
const HAZE_RATE := 26.0
const GRIT_RATE := 130.0
const RATE_TOLERANCE := 1e-3
const CLIMATE_SHADERS := "res://assets/climate"
const LIGHT_KEYS := [&"sun_dir", &"ambient", &"light"] # the billows are lit: these must reach a material
const GARBAGE_METER := "res://tests/GarbageMeter.cs"
const GARBAGE_FROM := WARNING + 5.0 # s
const WARM_FRAMES := 60
const GARBAGE_FRAMES := 300
## Two stages alike but for where they stand: a flat ground GROUND_SIZE m across, of GROUND_COLOUR, under a storm at
## each of PLACES; at PLACE_TIMES their frames are within STEP_TOLERANCE on at least PLACE_SHARE of the pixels.
const PLACES := [Vector3.ZERO, Vector3(300.0, 0.0, -120.0)]
const PLACE_TIMES := [5.0, WARNING + 2.0, WARNING + ACTIVE + 1.0]
const PLACE_SHARE := 0.999
const GROUND_SIZE := 200.0 # m
const GROUND_COLOUR := Color(0.78, 0.66, 0.48) # a plain sand
## Two Adam surfaces, each in a view of its own world of VIEW_SIZE: the storm of one, held at HELD_AT, and the other's
## played to PLAYED_AT.
const VIEW_SIZE := Vector2i(240, 135)
const HELD_AT := WARNING + 2.0 # s
const PLAYED_AT := WARNING + 10.0 # s

## The tidal wave's runs, at Ève's ClimateSpawn4 seen by the wave's own eye (place_eye at WAVE_AZIMUTH), except where a test
## plays one on Adam (SPAWN, ClimateSpawn3). Its warning is WARNING (10 s) too; it is active for WAVE_ACTIVE and over at
## WAVE_TOTAL. What one wave says from Play() to Gone: each phase with its length in s, then Finished.
const WAVE_KIND := "tidal_wave"
const WAVE_SPAWN := "ClimateSpawn4"
const WAVE_AZIMUTH := -0.8 # rad
const WAVE_ACTIVE := 15.0 # s
const WAVE_TOTAL := 28.0 # s
const WAVE_ONE_RUN := [["Warning", 10.0], ["Active", 15.0], ["Dissipating", 3.0], ["Gone", 0.0], ["Finished"]]
const WAVE_SPRAY := "Spray"
const WAVE_MIST := "Mist"
## Freed mid-run, at LEAN_AT, a wave puts back what it changed: the world's Environment, the Sun's energy, the Sea's cut
## and each palm's material; once settled the frame is the one before Play().
const LEAN_AT := WARNING + 1.4 # s: the palms lean at their most
const WAVE_FREED_SETTLE := 3 # frames the freed wave's frees are given
## A wave replays the same frames at WAVE_REPLAY_TIMES: the draw-back, the crest over the zone and the flood.
const WAVE_REPLAY_TIMES := [5.0, WARNING + 0.78, WARNING + 10.0]
## A moment of the wave reached in steps of 1/60 s, 1/25 s or one step gives frames within STEP_TOLERANCE.
const WAVE_STEPPED_AT := WARNING + 2.0 # s
const WAVE_STEPS := [1.0 / 60.0, 1.0 / 25.0, WAVE_STEPPED_AT]
## Nothing pops: the frame is within WAVE_STILL (255ths) of the one before Play() on at least WAVE_STILL_SHARE of its pixels.
## At rest the water is the sea within 6/255 on 98.5 % of the frame (climate_sea_test.gd): the rest is a thin band where
## grazing rays skim the reef's drop-off. Guard: while the wave shows, at least SHOWN_SHARE of the pixels moved by more than
## SHOWN.
const WAVE_STILL := 6
const WAVE_STILL_SHARE := 0.985
const WAVE_DISSIPATING := WARNING + WAVE_ACTIVE + 0.5 # s: the flood drains
const WAVE_FROM_ABOVE := 80.0 # m: the second view of the pop-in test, from this far above the spawn, 60 degrees down
const WAVE_ABOVE_PITCH := 60.0
## The preview's rates, in particles a second at their peak (the tolerance is RATE_TOLERANCE).
const SPRAY_RATE := 170.0
const MIST_RATE := 26.0
## Every key the wave sends that reaches a material, the water's among them. Its sprites are unlit: no light key is wanted.
const WAVE_KEYS := [&"run_time", &"curves", &"total", &"phase_times", &"patch_heights", &"shore_angle", &"sea_level",
		&"crest_along", &"crest_height", &"draw_back", &"flood_rise", &"build"]
const WAVE_GARBAGE_FROM := WARNING + 1.0 # s
const SCENERY := "Land/Scenery"
const PALM_SCENE := "res://assets/surface/palm/palm_eve.tscn"
const PALM_MESH := "PalmEve"
const TIME_FRAMES := 20 # frames at time_scale 1 of the frozen wave's test: each is compared with every pixel


func _initialize() -> void:
	begin()
	await run(test_one_run_signals_each_phase_once)
	await run(test_a_long_hitch_still_signals_each_phase_once)
	await run(test_is_playing_spans_the_run)
	await run(test_play_during_a_run_does_nothing)
	await run(test_play_after_gone_plays_again)
	await run(test_play_outside_the_tree_does_nothing)
	await run(test_a_run_keeps_its_durations)
	await run(test_the_game_path_runs_on_its_own)
	await run(test_the_root_hides_outside_the_run)
	await run(test_the_durations_revert_to_the_storms_own)
	await run(test_sent_uniforms_name_each_key_and_its_target)
	await run(test_going_on_without_an_end_fails_at_once)
	await run(test_nothing_pops_at_gone)
	await run(test_nothing_pops_in_at_play)
	await run(test_the_storm_leaves_nothing)
	await run(test_a_storm_replays_the_same_frames)
	await run(test_frames_do_not_depend_on_the_step)
	await run(test_a_frozen_moment_stays_still)
	await run(test_the_fields_carry_the_preview_rates)
	await run(test_every_sent_uniform_reaches_a_material)
	await run(test_storms_make_no_garbage)
	await run(test_the_storm_looks_the_same_wherever_it_stands)
	await run(test_storms_in_two_worlds_are_independent)
	await run(test_a_wave_signals_each_phase_once)
	await run(test_freeing_a_wave_mid_run_restores_everything)
	await run(test_freeing_eve_mid_wave_logs_nothing)
	await run(test_freeing_a_palm_of_a_wave_held_apart_still_finishes)
	await run(test_freeing_the_surface_of_a_wave_held_apart_still_finishes)
	await run(test_a_wave_replays_the_same_frames)
	await run(test_wave_frames_do_not_depend_on_the_step)
	await run(test_a_frozen_wave_stays_still)
	await run(test_a_wave_pops_nothing_at_gone)
	await run(test_a_wave_pops_nothing_in_at_play)
	await run(test_the_wave_fields_carry_the_preview_rates)
	await run(test_every_wave_uniform_reaches_a_material)
	await run(test_a_wave_on_adam_still_runs)
	await run(test_waves_make_no_garbage)
	finish(TESTS)


func test_one_run_signals_each_phase_once() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	var heard := listen(storm)
	run_to(storm, 40.0)
	check(heard == ONE_RUN, "test_one_run_signals_each_phase_once", "heard %s" % [heard])
	surface.free()


## One step from the warning past Gone still says every phase it went through, once each, in order.
func test_a_long_hitch_still_signals_each_phase_once() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	var heard := listen(storm)
	storm.Play()
	storm.Advance(60.0)
	check(heard == ONE_RUN, "test_a_long_hitch_still_signals_each_phase_once", "heard %s" % [heard])
	surface.free()


func test_is_playing_spans_the_run() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	var seen := [storm.IsPlaying()]
	run_to(storm, TOTAL - STEP)
	seen.append(storm.IsPlaying())
	run_to(storm, TOTAL)
	storm.Advance(1e-6)
	seen.append(storm.IsPlaying())
	check(seen == [false, true, false], "test_is_playing_spans_the_run",
			"playing before Play(), at the last step before Gone and at Gone: %s" % [seen])
	surface.free()


func test_play_during_a_run_does_nothing() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	run_to(storm, 5.0)
	storm.Play()
	check(storm.RunTime == 5.0, "test_play_during_a_run_does_nothing", "run time after Play() at 5 s: %s" % storm.RunTime)
	surface.free()


func test_play_after_gone_plays_again() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	var heard := listen(storm)
	run_to(storm, 40.0)
	var first := heard.duplicate()
	heard.clear()
	run_to(storm, 40.0)
	check(first == ONE_RUN and heard == ONE_RUN, "test_play_after_gone_plays_again",
			"first run heard %s, second %s" % [first, heard])
	surface.free()


func test_play_outside_the_tree_does_nothing() -> void:
	var storm: Node3D = load(EFFECT % ["sandstorm", "sandstorm"]).instantiate()
	var heard := listen(storm)
	storm.Play()
	check(not storm.IsPlaying() and heard.is_empty(), "test_play_outside_the_tree_does_nothing",
			"playing %s, heard %s" % [storm.IsPlaying(), heard])
	storm.free()


## The durations are copied at Play(): a shorter warning set at 5 s waits for the next run.
func test_a_run_keeps_its_durations() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	var heard := listen(storm)
	run_to(storm, 5.0)
	storm.WarningSeconds = 2.0
	go_on(storm, 10.0 - STEP)
	var before := heard.duplicate()
	go_on(storm, 10.0)
	check(before == [["Warning", 10.0]] and heard == [["Warning", 10.0], ["Active", 20.0]],
			"test_a_run_keeps_its_durations",
			"WarningSeconds set to 2 at 5 s; heard %s a step before 10 s, %s at 10 s" % [before, heard])
	surface.free()


## In the game the node moves itself each frame: at time_scale 1 and --fixed-fps 60, a run of 33 s ends after
## 33 × 60 frames, give or take one. (Steps of 1/60 s add up to a hair under 33 s after 1980 of them, so Gone comes
## on step 1981.) A frame takes its time_scale as it starts, so Play() waits for a frame that started at 1: called
## before the nodes' turn in it, it makes that frame the run's first step.
func test_the_game_path_runs_on_its_own() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN, Node.PROCESS_MODE_INHERIT)
	var finished_on := []
	storm.Finished.connect(func(): finished_on.append(Engine.get_process_frames()))
	Engine.time_scale = 1.0
	await process_frame
	await process_frame
	storm.Play()
	var played_on := Engine.get_process_frames()
	var expected := roundi(TOTAL * 60.0)
	while finished_on.is_empty() and Engine.get_process_frames() - played_on <= expected + 60:
		await process_frame
	Engine.time_scale = 0.0
	var frames: Array = finished_on.map(func(frame: int) -> int: return frame - played_on)
	check(frames.size() == 1 and absi(frames[0] - expected) <= 1, "test_the_game_path_runs_on_its_own",
			"Finished %s frames after Play() (expected %d ± 1)" % [frames, expected])
	surface.free()


func test_the_root_hides_outside_the_run() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	var seen := [storm.visible]
	storm.Play()
	seen.append(storm.visible)
	go_on(storm, TOTAL - STEP)
	seen.append(storm.visible)
	go_on(storm, TOTAL)
	storm.Advance(1e-6)
	seen.append(storm.visible)
	check(seen == [false, true, true, false], "test_the_root_hides_outside_the_run",
			"visible before Play(), at Play(), at the last step before Gone and at Gone: %s" % [seen])
	surface.free()


## A new storm has the sandstorm's own durations, and the Inspector reverts each one to them, not to the base
## class's 0 s.
func test_the_durations_revert_to_the_storms_own() -> void:
	var storm: Node3D = load(EFFECT % ["sandstorm", "sandstorm"]).instantiate()
	var made := DURATIONS.map(func(duration: String) -> float: return storm.get(duration))
	for duration: String in DURATIONS:
		storm.set(duration, 1.0)
	var reverts := DURATIONS.map(func(duration: String) -> Variant:
		return storm.property_get_revert(duration) if storm.property_can_revert(duration) else null)
	check(made == [10.0, 20.0, 3.0] and reverts == [10.0, 20.0, 3.0], "test_the_durations_revert_to_the_storms_own",
			"%s: %s when made, %s when reverted" % [DURATIONS, made, reverts])
	storm.free()


## SentUniforms() lists each key a run sent through SendToAll with the number of materials it reached, then each key
## set on one node with that node and where it was set: "material" for a Configure's, "instance" for an instance
## uniform. Each key also holds the value sent. The shared keys are listed too, as reaching no material, so that a key
## nothing declares shows.
func test_sent_uniforms_name_each_key_and_its_target() -> void:
	var probe: Node3D = load(PROBE).new()
	var mesh := shaded_mesh("Mesh", PROBE_SHADER)
	probe.add_child(mesh)
	probe.add_child(shaded_mesh("Other", OTHER_SHADER))
	root.add_child(probe)
	run_to(probe, 0.5)
	var sent: Array = probe.SentUniforms()
	var own := sent.filter(func(entry: Array) -> bool: return not SHARED_KEYS.has(entry[0]))
	var shared := sent.filter(func(entry: Array) -> bool: return SHARED_KEYS.has(entry[0]))
	var wanted := [[&"probe_sent", 1], [&"probe_configured", mesh, "material"], [&"probe_instance", mesh, "instance"]]
	var held := [mesh.material_override.get_shader_parameter(&"probe_sent"),
			mesh.material_override.get_shader_parameter(&"probe_configured"),
			mesh.get_instance_shader_parameter(&"probe_instance")]
	check(own.size() == wanted.size() and wanted.all(func(entry: Array) -> bool: return own.has(entry))
			and shared.size() == SHARED_KEYS.size()
			and shared.all(func(entry: Array) -> bool: return entry == [entry[0], 0])
			and held == [probe.RunTime, 0.5, 0.25], "test_sent_uniforms_name_each_key_and_its_target",
			"sent %s; probe_sent, probe_configured and probe_instance hold %s at run time %s"
			% [sent, held, probe.RunTime])
	probe.free()


## The harness's go_on stops at once when it could never reach t: on an effect that never played, whose run time is
## minus infinity, and toward an endless t. Each time it logs an error, which fails the test that called it, rather
## than step for ever in one frame, where the watchdog cannot fire. The two ERRORs printed above this test's line are
## the ones it expects.
func test_going_on_without_an_end_fails_at_once() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, "sandstorm", SPAWN)
	go_on(storm, 1.0)
	var unplayed := logged.take()
	storm.Play()
	go_on(storm, INF)
	var endless := logged.take()
	check(not unplayed.is_empty() and not endless.is_empty() and storm.RunTime == 0.0,
			"test_going_on_without_an_end_fails_at_once",
			"never played: %s; toward an endless t: %s; run time after: %s"
			% [unplayed.trim_prefix("; ") if unplayed else "nothing logged",
			endless.trim_prefix("; ") if endless else "nothing logged", storm.RunTime])
	surface.free()


## Three steps before Gone the storm has all but gone: once settled, the frame is within STILL of the one before
## Play() on at least STILL_SHARE of its pixels, so nothing pops away at Gone. Guard: at DISSIPATING at least
## SHOWN_SHARE of the pixels differ from it by more than SHOWN.
func test_nothing_pops_at_gone() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	var before := await settled_shot()
	run_to(storm, DISSIPATING)
	var shown := 1.0 - share_within(before, await settled_shot(), SHOWN)
	go_on(storm, TOTAL - 3.0 * STEP)
	var still := share_within(before, await settled_shot(), STILL)
	check(shown >= SHOWN_SHARE and still >= STILL_SHARE, "test_nothing_pops_at_gone",
			("%.1f %% of the pixels moved by more than %d/255 at %.1f s; %.2f %% are within %d/255 three steps"
			+ " before Gone") % [shown * 100.0, SHOWN, DISSIPATING, still * 100.0, STILL])
	surface.free()


## One step into the run nothing has popped in, seen by the eye and from above the wall's start line (ABOVE_START):
## once settled, each frame is within STILL of the one before Play() on at least STILL_SHARE of its pixels. Guard: at
## 3 s neither frame is the one before Play().
func test_nothing_pops_in_at_play() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	var befores := []
	for view: int in VIEWS:
		aim(storm, view)
		befores.append(await settled_shot())
	run_to(storm, STEP)
	var stills := []
	for view: int in VIEWS:
		aim(storm, view)
		stills.append(share_within(befores[view], await settled_shot(), STILL))
	go_on(storm, 3.0)
	var moved := []
	for view: int in VIEWS:
		aim(storm, view)
		moved.append(not same_frame(befores[view], await settled_shot()))
	check(stills.all(func(still: float) -> bool: return still >= STILL_SHARE) and not moved.has(false),
			"test_nothing_pops_in_at_play",
			("from the eye and from above the start line, %s of the pixels are within %d/255 one step in; at 3 s"
			+ " the frames moved: %s") % [stills.map(func(still: float) -> String: return "%.2f %%" % (still * 100.0)),
			STILL, moved])
	surface.free()


## After Gone, once settled, the frame is the one before Play(). Guard: at DISSIPATING it is not.
func test_the_storm_leaves_nothing() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	var before := await settled_shot()
	run_to(storm, DISSIPATING)
	var shown := not same_frame(before, await settled_shot())
	go_on(storm, TOTAL)
	storm.Advance(1e-6)
	var left := same_frame(before, await settled_shot())
	check(shown and left, "test_the_storm_leaves_nothing", "at %.1f s the frame %s; after Gone it is %s" % [
			DISSIPATING, "moved" if shown else "is the one before Play()", "the one before Play()" if left else "not"])
	surface.free()


## Two runs draw the same frames at REPLAY_TIMES. Guard: each of them differs from the frame before Play().
func test_a_storm_replays_the_same_frames() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	var before := await settled_shot()
	var runs := []
	for run_index in 2:
		storm.Play()
		var frames := []
		for t: float in REPLAY_TIMES:
			go_on(storm, t)
			frames.append(await settled_shot())
		go_on(storm, TOTAL)
		storm.Advance(1e-6)
		runs.append(frames)
	var same := range(REPLAY_TIMES.size()).map(func(i: int) -> bool: return same_frame(runs[0][i], runs[1][i]))
	var shown := range(REPLAY_TIMES.size()).map(func(i: int) -> bool: return not same_frame(before, runs[0][i]))
	check(not same.has(false) and not shown.has(false), "test_a_storm_replays_the_same_frames",
			"at %s s the runs draw the same frame: %s; the first differs from the one before Play(): %s"
			% [REPLAY_TIMES, same, shown])
	surface.free()


## STEPPED_AT reached in steps of 1/60 s, of 1/25 s and in one step gives frames within STEP_TOLERANCE of each other on
## every pixel, once settled. Guard: there the haze shows: the frame with it differs from the frame without.
func test_frames_do_not_depend_on_the_step() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	var frames := []
	for step: float in STEPS:
		storm.Play()
		for i in roundi(STEPPED_AT / step):
			storm.Advance(step)
		frames.append(await settled_shot())
		if step != STEPS.back():
			go_on(storm, TOTAL)
			storm.Advance(1e-6)
	hide(storm, [HAZE])
	var hazy := not same_frame(frames.back(), await settled_shot())
	var alike := range(1, STEPS.size()).map(func(i: int) -> float:
			return share_within(frames[0], frames[i], STEP_TOLERANCE))
	check(alike.all(func(share: float) -> bool: return share == 1.0) and hazy,
			"test_frames_do_not_depend_on_the_step",
			"at %.0f s after %s steps of %s s, the share of pixels within %d/255 of the 1/60 s frame: %s; the haze %s"
			% [STEPPED_AT, STEPS.map(func(step: float) -> int: return roundi(STEPPED_AT / step)), STEPS,
			STEP_TOLERANCE, alike, "shows" if hazy else "does not show"])
	surface.free()


## At time_scale 1 a storm left disabled at STEPPED_AT draws FROZEN_FRAMES identical frames: nothing of it moves on the
## engine's clock. Guard: its frame is not the one before Play().
func test_a_frozen_moment_stays_still() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	var before := await settled_shot()
	run_to(storm, STEPPED_AT)
	var first := await settled_shot()
	Engine.time_scale = 1.0
	var moved := 0
	for i in FROZEN_FRAMES:
		moved += 0 if same_frame(first, await shot()) else 1
	Engine.time_scale = 0.0
	var shown := not same_frame(before, first)
	check(moved == 0 and shown, "test_a_frozen_moment_stays_still",
			"%d of %d frames at time scale 1 moved; the frame %s" % [moved, FROZEN_FRAMES,
			"differs from the one before Play()" if shown else "is the one before Play()"])
	surface.free()


## The haze's and the grit's fields are born at the preview's peak rates, 26 and 130 a second: each field's
## accept_scale × its instances / life, as the slots' rule makes it.
func test_the_fields_carry_the_preview_rates() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	storm.Play()
	var rates := [HAZE, GRIT].map(func(name: String) -> float: return peak_rate(storm.get_node_or_null(name)))
	check(absf(rates[0] - HAZE_RATE) <= RATE_TOLERANCE and absf(rates[1] - GRIT_RATE) <= RATE_TOLERANCE,
			"test_the_fields_carry_the_preview_rates",
			"the haze is born at %s a second (%s wanted), the grit at %s (%s)" % [rates[0], HAZE_RATE, rates[1],
			GRIT_RATE])
	surface.free()


## What a storm sends reaches its shaders (Ruling O): it sent something; every key it sent its materials is declared by
## some shader under res://assets/climate/, the typo guard; every key it set on one node is declared there, by the
## node's material or as its instance uniform; and every key it sent reached each of its own materials that declares
## it. The billows are lit, so the light's keys reach a material.
func test_every_sent_uniform_reaches_a_material() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	run_to(storm, STEPPED_AT)
	var faults := sent_uniform_faults(storm, LIGHT_KEYS)
	check(faults[0] > 0 and faults[1].is_empty(), "test_every_sent_uniform_reaches_a_material",
			"%d keys sent; %s" % [faults[0], "; ".join(faults[1]) if faults[1] else "each reached what declares it"])
	surface.free()


## What is wrong with the uniforms a playing effect says it sent (SentUniforms), as [how many keys, the faults]: a key
## declared by no climate shader, a key that reached other than the number of its own materials that declare it, a key of
## `must_reach` that reached none, a key set on a node that does not declare it.
func sent_uniform_faults(effect: Node3D, must_reach: Array) -> Array:
	var sent: Array = effect.SentUniforms()
	var anywhere := {}
	for path: String in shader_files(CLIMATE_SHADERS):
		if path.ends_with(".gdshader"):
			for key: StringName in declared_by(load(path)):
				anywhere[key] = true
	var own := own_materials(effect)
	var wrong := []
	for entry: Array in sent:
		var key: StringName = entry[0]
		if entry.size() == 2:
			var declaring := own.filter(func(material: ShaderMaterial) -> bool:
					return declared_by(material.shader).has(key)).size()
			if not anywhere.has(key):
				wrong.append("%s is declared by no climate shader" % key)
			if entry[1] != declaring:
				wrong.append("%s reached %d materials, %d declare it" % [key, entry[1], declaring])
			if must_reach.has(key) and entry[1] < 1:
				wrong.append("%s reached no material" % key)
		elif not declared_on(entry[1], key, entry[2]):
			wrong.append("%s is not declared on %s's %s" % [key, (entry[1] as Node).name, entry[2]])
	return [sent.size(), wrong]


## A storming storm makes no garbage: GARBAGE_FRAMES frames of Advance(STEP) from GARBAGE_FROM ask the main thread for
## no C# memory, after a warm second of the same and less what reading the meter itself asks for.
func test_storms_make_no_garbage() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, EYE_SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	run_to(storm, GARBAGE_FROM - WARM_FRAMES * STEP)
	await advance_frames(storm, WARM_FRAMES)
	var meter: RefCounted = load(GARBAGE_METER).new()
	var reading: int = -meter.AllocatedBytes() + meter.AllocatedBytes() # what reading the meter itself makes
	var before: int = meter.AllocatedBytes()
	await advance_frames(storm, GARBAGE_FRAMES)
	var made: int = meter.AllocatedBytes() - before - reading
	check(made == 0, "test_storms_make_no_garbage", "%d bytes in %d frames from %.0f s" % [made, GARBAGE_FRAMES,
			GARBAGE_FROM])
	surface.free()


## A storm draws the same relative to its root wherever it stands: on a stage built round it at each of PLACES in turn,
## the frames at PLACE_TIMES are within STEP_TOLERANCE on at least PLACE_SHARE of the pixels. Guard: each differs from
## its stage's frame before Play().
func test_the_storm_looks_the_same_wherever_it_stands() -> void:
	var places := []
	var shown := []
	for at: Vector3 in PLACES:
		var stage := new_stage(at)
		var storm: Node3D = stage.get_node("Storm")
		var before := await settled_shot()
		storm.Play()
		var frames := []
		for t: float in PLACE_TIMES:
			go_on(storm, t)
			frames.append(await settled_shot())
			shown.append(not same_frame(before, frames.back()))
		places.append(frames)
		stage.free()
	var alike := range(PLACE_TIMES.size()).map(func(i: int) -> float:
			return share_within(places[0][i], places[1][i], STEP_TOLERANCE))
	check(alike.all(func(share: float) -> bool: return share >= PLACE_SHARE) and not shown.has(false),
			"test_the_storm_looks_the_same_wherever_it_stands",
			"at %s s the shares of pixels within %d/255 at %s and %s: %s; each frame moved from its stage's: %s"
			% [PLACE_TIMES, STEP_TOLERANCE, PLACES[0], PLACES[1], alike, shown])


## Two Adam surfaces, each in a view of its own world, with a storm each. The second's held at HELD_AT, the first's
## played to PLAYED_AT changes no pixel of the second's view, which keeps its Environment object. Guard: the first's
## view moved.
func test_storms_in_two_worlds_are_independent() -> void:
	var views := [surface_in_view("adam"), surface_in_view("adam")]
	await physics_frame # rays meet the ground from here on
	var surfaces := views.map(func(view: SubViewport) -> Node3D: return view.get_child(0))
	var storms := surfaces.map(func(surface: Node3D) -> Node3D: return new_effect(surface, KIND, EYE_SPAWN))
	for storm: Node3D in storms:
		place_eye(storm, EYE_AZIMUTH)
	run_to(storms[1], HELD_AT)
	await settle(SETTLE_FRAMES)
	var first_before := await shot_of(views[0])
	var second_before := await shot_of(views[1])
	var environment: Environment = surfaces[1].get_world_3d().environment
	run_to(storms[0], PLAYED_AT)
	await settle(SETTLE_FRAMES)
	var first_moved := not same_frame(first_before, await shot_of(views[0]))
	var second_same := same_frame(second_before, await shot_of(views[1]))
	var kept: bool = surfaces[1].get_world_3d().environment == environment \
			and (surfaces[1].get_node("Environment") as WorldEnvironment).environment == environment
	check(first_moved and second_same and kept, "test_storms_in_two_worlds_are_independent",
			"the first view %s; the second %s and %s its Environment" % ["moved" if first_moved else "did not move",
			"did not move" if second_same else "moved", "keeps" if kept else "lost"])
	for view: SubViewport in views:
		view.free()


## A box named name, drawn by a ShaderMaterial of this code.
func shaded_mesh(name: String, code: String) -> MeshInstance3D:
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = BoxMesh.new()
	mesh.material_override = material
	return mesh


## Puts the surface's Eye where the view says: EYE_VIEW as place_eye() does at EYE_AZIMUTH, START_VIEW straight above,
## framing x ABOVE_START.
func aim(effect: Node3D, view: int) -> void:
	if view == EYE_VIEW:
		place_eye(effect, EYE_AZIMUTH)
	else:
		frame_from_above(effect, ABOVE_START.x, ABOVE_START.y)


## Advances the effect by STEP once a frame for `frames` frames.
func advance_frames(effect: Node3D, frames: int) -> void:
	for i in frames:
		effect.Advance(STEP)
		await process_frame


## A sprite field's peak rate, in births a second: accept_scale × its instances / life, as the slots' rule makes it;
## NaN for anything else.
func peak_rate(field: Node) -> float:
	var sprites := field as MultiMeshInstance3D
	if sprites == null or sprites.multimesh == null or not sprites.material_override is ShaderMaterial:
		return NAN
	var material := sprites.material_override as ShaderMaterial
	var accept_scale: float = material.get_shader_parameter(&"accept_scale")
	var life: float = material.get_shader_parameter(&"life")
	return accept_scale * sprites.multimesh.instance_count / life


## The names of the uniforms the shader declares, its includes' among them.
func declared_by(shader: Shader) -> Array:
	return shader.get_shader_uniform_list().map(func(uniform: Dictionary) -> StringName: return uniform.name)


## Whether the key is declared where it was set on the node: by its material's shader ("material") or as one of its
## instance uniforms ("instance").
func declared_on(node: GeometryInstance3D, key: StringName, where: String) -> bool:
	if where == "instance":
		return RenderingServer.instance_geometry_get_shader_parameter_list(node.get_instance()).any(
				func(uniform: Dictionary) -> bool: return uniform.name == key)
	var material := node.material_override as ShaderMaterial
	return material != null and declared_by(material.shader).has(key)


## The ShaderMaterial override of each GeometryInstance3D under the effect, each once, as ClimateEffect collects them.
func own_materials(effect: Node) -> Array:
	var found := []
	for child in effect.get_children():
		if child is GeometryInstance3D and child.material_override is ShaderMaterial \
				and not found.has(child.material_override):
			found.append(child.material_override)
		for material: ShaderMaterial in own_materials(child):
			if not found.has(material):
				found.append(material)
	return found


## A stage in the tree: a flat ground body GROUND_SIZE m across in the group "ground", centred under `at` and drawn in
## GROUND_COLOUR without a shadow; copies of Adam's WorldEnvironment and Sun; a storm "Storm" at `at`, disabled; and an
## Eye placed from it as place_eye would place it on that flat ground, without casting a ray.
func new_stage(at: Vector3) -> Node3D:
	var stage := Node3D.new()
	var adam: Node3D = load(SURFACE % "adam").instantiate()
	stage.add_child(adam.get_node("Environment").duplicate())
	stage.add_child(adam.get_node("Sun").duplicate())
	adam.free()
	stage.add_child(flat_ground(at))
	var storm: Node3D = load(EFFECT % [KIND, KIND]).instantiate()
	storm.name = "Storm"
	storm.process_mode = Node.PROCESS_MODE_DISABLED
	storm.position = at
	stage.add_child(storm)
	var eye := Camera3D.new()
	eye.name = "Eye"
	stage.add_child(eye)
	root.add_child(stage)
	eye.make_current()
	var away := Vector3(sin(EYE_AZIMUTH), 0.0, cos(EYE_AZIMUTH)) * EYE_DISTANCE + Vector3.UP * EYE_HEIGHT
	look(stage, storm.to_global(away), storm.to_global(Vector3.UP * LOOK_HEIGHT))
	return stage


## A flat static body GROUND_SIZE m across at `at`, in the group "ground", its collision a ConcavePolygonShape3D of two
## faces and its mesh a plane of GROUND_COLOUR that casts no shadow.
func flat_ground(at: Vector3) -> StaticBody3D:
	var ground := StaticBody3D.new()
	ground.add_to_group("ground")
	ground.position = at
	var half := GROUND_SIZE / 2.0
	var faces := ConcavePolygonShape3D.new()
	faces.set_faces(PackedVector3Array([Vector3(-half, 0.0, -half), Vector3(half, 0.0, -half), Vector3(half, 0.0, half),
			Vector3(-half, 0.0, -half), Vector3(half, 0.0, half), Vector3(-half, 0.0, half)]))
	var shape := CollisionShape3D.new()
	shape.shape = faces
	ground.add_child(shape)
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	var colour := StandardMaterial3D.new()
	colour.albedo_color = GROUND_COLOUR
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = colour
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(mesh)
	return ground


## The planet's surface without its Walker, seen through a new Camera3D "Eye" at its root, in a view of its own world
## of VIEW_SIZE.
func surface_in_view(planet: String) -> SubViewport:
	var surface: Node3D = load(SURFACE % planet).instantiate()
	surface.get_node("Walker").free()
	var eye := Camera3D.new()
	eye.name = "Eye"
	surface.add_child(eye)
	return new_view(VIEW_SIZE, [surface])


## One wave says each phase once, stepped past its end and again after one step of 60 s.
func test_a_wave_signals_each_phase_once() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	var heard := listen(wave)
	run_to(wave, 40.0)
	var stepped := heard.duplicate()
	heard.clear()
	wave.Play()
	wave.Advance(60.0)
	check(stepped == WAVE_ONE_RUN and heard == WAVE_ONE_RUN, "test_a_wave_signals_each_phase_once",
			"stepped to 40 s it heard %s; Play() then Advance(60) it heard %s" % [stepped, heard])
	surface.free()


## A wave freed at LEAN_AT, with its world changed, puts it back as Gone would: the Environment the planet's
## WorldEnvironment draws, the Sun's energy, the Sea's cut and its turn, and each palm's material override. Once settled
## the frame is the one before Play(). Guard: during the run the planet drew a copy of the Environment, the Sea was cut, and
## the palms in reach wore another material.
func test_freeing_a_wave_mid_run_restores_everything() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	place_eye(wave, WAVE_AZIMUTH)
	var world_environment := surface.get_node("Environment") as WorldEnvironment
	var environment := world_environment.environment
	var sun := surface.get_node("Sun") as DirectionalLight3D
	var energy := sun.light_energy
	var sea := surface.get_node(SEA) as GeometryInstance3D
	var palms := scenery_palms(surface)
	var overrides := palms.map(func(palm: MeshInstance3D) -> Material: return palm.material_override)
	var before := await settled_shot()
	run_to(wave, LEAN_AT)
	var tinted := world_environment.environment != environment
	var cut_during: Variant = sea.get_instance_shader_parameter(&"cut")
	var bent := 0
	for i in palms.size():
		bent += 1 if palms[i].material_override != overrides[i] else 0
	wave.queue_free()
	await settle(WAVE_FREED_SETTLE)
	var environment_back := world_environment.environment == environment
	var sun_back := sun.light_energy == energy
	var cut: Variant = sea.get_instance_shader_parameter(&"cut")
	var turn: Variant = sea.get_instance_shader_parameter(&"cut_angle")
	var cleared: bool = cut == Vector4.ZERO and turn == 0.0
	var palms_back := 0
	for i in palms.size():
		palms_back += 1 if palms[i].material_override == overrides[i] else 0
	var same := same_frame(before, await settled_shot())
	check(tinted and cut_during != null and cut_during != Vector4.ZERO and bent > 0 and environment_back and sun_back
			and cleared and palms_back == palms.size() and same, "test_freeing_a_wave_mid_run_restores_everything",
			("freed at %.1f s (the sky %s, the Sea cut %s, %d palms bent): the Environment is %s, the Sun's energy %s, the"
			+ " cut %s %s, %d of %d palms have their material, and the frame is %s the one before Play()") % [LEAN_AT,
			"tinted" if tinted else "not tinted", cut_during, bent, "back" if environment_back else "not back",
			"back" if sun_back else "not back", cut, turn, palms_back, palms.size(), "the same as" if same else "not"])
	surface.free()


## Freeing Ève with a wave playing logs nothing: the parts the wave puts back find their nodes gone.
func test_freeing_eve_mid_wave_logs_nothing() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	run_to(wave, LEAN_AT)
	surface.free()
	await settle(WAVE_FREED_SETTLE)
	check(true, "test_freeing_eve_mid_wave_logs_nothing", "Ève freed at %.1f s of a wave's run" % LEAN_AT)


## A wave under the tree's root, outside Ève, which it finds through Surface, at the surface's spawn; disabled, so only
## Advance() moves it.
func wave_apart(surface: Node3D) -> Node3D:
	var wave: Node3D = load(EFFECT % [WAVE_KIND, WAVE_KIND]).instantiate()
	wave.process_mode = Node.PROCESS_MODE_DISABLED
	wave.Surface = surface
	wave.position = (surface.get_node(SPAWNS + WAVE_SPAWN) as Node3D).global_position
	root.add_child(wave)
	return wave


## What a held-apart wave leaves once it has run to Gone with something of Ève freed at LEAN_AT: each phase once and
## Finished once, the Environment, the Sun's energy and the surviving palms' materials back.
## (what is left of Ève). It says whether all of that held; the engine logging anything fails the test.
func held_apart_leaves(wave: Node3D, heard: Array, world_environment: WorldEnvironment,
		environment: Environment, sun: DirectionalLight3D, energy: float, palms: Array, overrides: Array) -> bool:
	go_on(wave, WAVE_TOTAL)
	wave.Advance(1e-6)
	var back := true
	if is_instance_valid(world_environment):
		back = back and world_environment.environment == environment
	if is_instance_valid(sun):
		back = back and sun.light_energy == energy
	for i in palms.size():
		if is_instance_valid(palms[i]):
			back = back and palms[i].material_override == overrides[i]
	return back and heard == WAVE_ONE_RUN


## One palm of Ève freed mid-run, under a wave held apart from her, does not stop it: the palms still there are bent on, and at
## Gone it has said each phase and Finished once, put everything back, and logged nothing. Guard: the wave had bent the palms
## and tinted the sky before the palm was freed.
func test_freeing_a_palm_of_a_wave_held_apart_still_finishes() -> void:
	var surface := await new_surface("eve")
	var wave := wave_apart(surface)
	var heard := listen(wave)
	var world_environment := surface.get_node("Environment") as WorldEnvironment
	var environment := world_environment.environment
	var sun := surface.get_node("Sun") as DirectionalLight3D
	var energy := sun.light_energy
	var palms := scenery_palms(surface)
	var overrides := palms.map(func(palm: MeshInstance3D) -> Material: return palm.material_override)
	run_to(wave, LEAN_AT)
	var tinted := world_environment.environment != environment
	var bent_ones := range(palms.size()).filter(func(i: int) -> bool: return palms[i].material_override != overrides[i])
	var bent := bent_ones.size()
	(palms[bent_ones[0]] as MeshInstance3D).free()
	var survivors := palms.size() - 1
	var left_alone := held_apart_leaves(wave, heard, world_environment, environment, sun, energy, palms, overrides)
	await settle(WAVE_FREED_SETTLE)
	check(tinted and bent > 0 and left_alone, "test_freeing_a_palm_of_a_wave_held_apart_still_finishes",
			"1 of %d palms freed at %.1f s (the sky %s, %d palms bent): %d survivors; the wave then %s" % [palms.size(), LEAN_AT,
			"tinted" if tinted else "not tinted", bent, survivors,
			"finished with the world back" if left_alone else "left the world changed or missed a phase: %s" % [heard]])
	wave.queue_free()
	surface.free()


## Ève freed mid-run, under a wave held apart from her, does not stop it either: at Gone it has said each phase and Finished
## once and logged nothing. Guard: the wave had tinted the sky and bent the palms before Ève was freed.
func test_freeing_the_surface_of_a_wave_held_apart_still_finishes() -> void:
	var surface := await new_surface("eve")
	var wave := wave_apart(surface)
	var heard := listen(wave)
	var world_environment := surface.get_node("Environment") as WorldEnvironment
	var tinted_before := false
	run_to(wave, LEAN_AT)
	tinted_before = world_environment.environment != null and wave.SentUniforms().size() > 0
	surface.free()
	go_on(wave, WAVE_TOTAL)
	wave.Advance(1e-6)
	await settle(WAVE_FREED_SETTLE)
	check(tinted_before and heard == WAVE_ONE_RUN, "test_freeing_the_surface_of_a_wave_held_apart_still_finishes",
			"Ève freed at %.1f s of a wave held apart from her; the wave then said %s" % [LEAN_AT, heard])
	wave.queue_free()


## Two runs draw the same frames at WAVE_REPLAY_TIMES, to within agree_within_a_bit: where the wave's disc and water
## overlap a pixel on a rounding boundary flips by 1/255 between frames of one unchanged state on every driver, so byte
## equality would fail one run in three with nothing the wave does. Guard: each of them differs from the frame before
## Play() by more than that.
func test_a_wave_replays_the_same_frames() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	place_eye(wave, WAVE_AZIMUTH)
	var before := await settled_shot()
	var runs := []
	for run_index in 2:
		wave.Play()
		var frames := []
		for t: float in WAVE_REPLAY_TIMES:
			go_on(wave, t)
			frames.append(await settled_shot())
		go_on(wave, WAVE_TOTAL)
		wave.Advance(1e-6)
		runs.append(frames)
	var same := range(WAVE_REPLAY_TIMES.size()).map(func(i: int) -> bool: return agree_within_a_bit(runs[0][i], runs[1][i]))
	var shown := range(WAVE_REPLAY_TIMES.size()).map(func(i: int) -> bool: return not agree_within_a_bit(before, runs[0][i]))
	check(not same.has(false) and not shown.has(false), "test_a_wave_replays_the_same_frames",
			"at %s s the runs draw the same frame: %s; the first differs from the one before Play(): %s"
			% [WAVE_REPLAY_TIMES, same, shown])
	surface.free()


## WAVE_STEPPED_AT reached in steps of 1/60 s, of 1/25 s and in one step gives frames within STEP_TOLERANCE of each other on
## every pixel, once settled. Guard: there the spray shows: the frame with it differs from the frame without.
func test_wave_frames_do_not_depend_on_the_step() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	place_eye(wave, WAVE_AZIMUTH)
	var frames := []
	for step: float in WAVE_STEPS:
		wave.Play()
		for i in roundi(WAVE_STEPPED_AT / step):
			wave.Advance(step)
		frames.append(await settled_shot())
		if step != WAVE_STEPS.back():
			go_on(wave, WAVE_TOTAL)
			wave.Advance(1e-6)
	hide(wave, [WAVE_SPRAY])
	var sprayed := not same_frame(frames.back(), await settled_shot())
	var alike := range(1, WAVE_STEPS.size()).map(func(i: int) -> float:
			return share_within(frames[0], frames[i], STEP_TOLERANCE))
	check(alike.all(func(share: float) -> bool: return share == 1.0) and sprayed, "test_wave_frames_do_not_depend_on_the_step",
			"at %.0f s after %s steps of %s s, the share of pixels within %d/255 of the 1/60 s frame: %s; the spray %s"
			% [WAVE_STEPPED_AT, WAVE_STEPS.map(func(step: float) -> int: return roundi(WAVE_STEPPED_AT / step)), WAVE_STEPS,
			STEP_TOLERANCE, alike, "shows" if sprayed else "does not show"])
	surface.free()


## A wave left disabled at WAVE_STEPPED_AT stands still on the engine's clock. At time_scale 0, where Ève's sea holds still
## too, FROZEN_FRAMES frames are identical. At time_scale 1 the sea's waves move with TIME, the water's among them (it is
## the sea's look): there TIME_FRAMES frames may differ from the first only where water shows: the pixels the water changes
## (its frame against the frame with it hidden), those with a sea hue before Play() and those that moved then, on that
## clock. Guard: some do differ there, and the wave's frame is not the one before Play().
func test_a_frozen_wave_stays_still() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	place_eye(wave, WAVE_AZIMUTH)
	var before := await settled_shot()
	var size := before.get_width() * before.get_height()
	var allowed := PackedByteArray()
	allowed.resize(size)
	Engine.time_scale = 1.0
	for i in TIME_FRAMES:
		mark_moved(before, await shot(), allowed)
	Engine.time_scale = 0.0
	mark_sea(before, allowed)
	run_to(wave, WAVE_STEPPED_AT)
	var patch := wave.get_node("WaterPatch") as Node3D
	var with_water := await settled_shot()
	patch.visible = false
	mark_moved(with_water, await settled_shot(), allowed)
	patch.visible = true
	var first := await settled_shot()
	var moved_still := 0
	for i in FROZEN_FRAMES:
		moved_still += 0 if agree_within_a_bit(first, await shot()) else 1
	Engine.time_scale = 1.0
	var inside := 0
	var outside := 0
	for i in TIME_FRAMES:
		var counts := count_moved(first, await shot(), allowed)
		inside += counts[0]
		outside += counts[1]
	Engine.time_scale = 0.0
	var shown := not agree_within_a_bit(before, first)
	check(moved_still == 0 and outside == 0 and inside > 0 and shown, "test_a_frozen_wave_stays_still",
			("at time scale 0, %d of %d frames moved; at time scale 1 over %d frames %d pixels moved where water shows and %d"
			+ " elsewhere; the wave's frame %s the one before Play()") % [moved_still, FROZEN_FRAMES, TIME_FRAMES, inside,
			outside, "differs from" if shown else "is"])
	surface.free()


## Three steps before Gone the wave has all but gone: once settled, the frame is within WAVE_STILL of the one before Play() on
## at least WAVE_STILL_SHARE of its pixels, so nothing pops away at Gone. Guard: at WAVE_DISSIPATING, with the flood still
## up, at least SHOWN_SHARE of the pixels differ from it by more than SHOWN.
func test_a_wave_pops_nothing_at_gone() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	place_eye(wave, WAVE_AZIMUTH)
	var before := await settled_shot()
	run_to(wave, WAVE_DISSIPATING)
	var shown := 1.0 - share_within(before, await settled_shot(), SHOWN)
	go_on(wave, WAVE_TOTAL - 3.0 * STEP)
	var still := share_within(before, await settled_shot(), WAVE_STILL)
	check(shown >= SHOWN_SHARE and still >= WAVE_STILL_SHARE, "test_a_wave_pops_nothing_at_gone",
			("%.1f %% of the pixels moved by more than %d/255 at %.1f s; %.2f %% are within %d/255 three steps before"
			+ " Gone") % [shown * 100.0, SHOWN, WAVE_DISSIPATING, still * 100.0, WAVE_STILL])
	surface.free()


## One step into the run nothing has popped in, seen by the wave's eye and from WAVE_FROM_ABOVE m above the spawn: once
## settled, each frame is within WAVE_STILL of the one before Play() on at least WAVE_STILL_SHARE of its pixels. Guard: at 3 s
## neither frame is the one before Play().
func test_a_wave_pops_nothing_in_at_play() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	var befores := []
	for view: int in VIEWS:
		aim_wave(wave, view)
		befores.append(await settled_shot())
	run_to(wave, STEP)
	var stills := []
	for view: int in VIEWS:
		aim_wave(wave, view)
		stills.append(share_within(befores[view], await settled_shot(), WAVE_STILL))
	go_on(wave, 3.0)
	var moved := []
	for view: int in VIEWS:
		aim_wave(wave, view)
		moved.append(not same_frame(befores[view], await settled_shot()))
	check(stills.all(func(still: float) -> bool: return still >= WAVE_STILL_SHARE) and not moved.has(false),
			"test_a_wave_pops_nothing_in_at_play",
			("from the eye and from above the spawn, %s of the pixels are within %d/255 one step in; at 3 s the frames"
			+ " moved: %s") % [stills.map(func(still: float) -> String: return "%.2f %%" % (still * 100.0)), WAVE_STILL,
			moved])
	surface.free()


## The spray's and the mist's fields are born at the preview's peak rates, 170 and 26 a second.
func test_the_wave_fields_carry_the_preview_rates() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	wave.Play()
	var rates := [WAVE_SPRAY, WAVE_MIST].map(func(name: String) -> float: return peak_rate(wave.get_node_or_null(name)))
	check(absf(rates[0] - SPRAY_RATE) <= RATE_TOLERANCE and absf(rates[1] - MIST_RATE) <= RATE_TOLERANCE,
			"test_the_wave_fields_carry_the_preview_rates",
			"the spray is born at %s a second (%s wanted), the mist at %s (%s)" % [rates[0], SPRAY_RATE, rates[1], MIST_RATE])
	surface.free()


## What a wave sends reaches its shaders (Ruling O), as for the storm (sent_uniform_faults()), and the water's keys, WAVE_KEYS,
## reach a material. The sprites are unlit: no light key is wanted.
func test_every_wave_uniform_reaches_a_material() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	run_to(wave, WAVE_STEPPED_AT)
	var faults := sent_uniform_faults(wave, WAVE_KEYS)
	check(faults[0] > 0 and faults[1].is_empty(), "test_every_wave_uniform_reaches_a_material",
			"%d keys sent; %s" % [faults[0], "; ".join(faults[1]) if faults[1] else "each reached what declares it"])
	surface.free()


## A wave at Adam's ClimateSpawn3, which has no sea, no ground to read a shore from and no palms, still runs: it says four
## phases and one Finished, and logs nothing.
func test_a_wave_on_adam_still_runs() -> void:
	var surface := await new_surface("adam")
	var wave := new_effect(surface, WAVE_KIND, SPAWN)
	var heard := listen(wave)
	run_to(wave, 40.0)
	check(heard == WAVE_ONE_RUN, "test_a_wave_on_adam_still_runs", "heard %s" % [heard])
	surface.free()


## A wave in its crash makes no garbage: GARBAGE_FRAMES frames of Advance(STEP) from WAVE_GARBAGE_FROM ask the main thread for
## no C# memory, after a warm second of the same and less what reading the meter itself asks for.
func test_waves_make_no_garbage() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	place_eye(wave, WAVE_AZIMUTH)
	run_to(wave, WAVE_GARBAGE_FROM - WARM_FRAMES * STEP)
	await advance_frames(wave, WARM_FRAMES)
	var meter: RefCounted = load(GARBAGE_METER).new()
	var reading: int = -meter.AllocatedBytes() + meter.AllocatedBytes() # what reading the meter itself makes
	var before: int = meter.AllocatedBytes()
	await advance_frames(wave, GARBAGE_FRAMES)
	var made: int = meter.AllocatedBytes() - before - reading
	check(made == 0, "test_waves_make_no_garbage", "%d bytes in %d frames from %.0f s" % [made, GARBAGE_FRAMES,
			WAVE_GARBAGE_FROM])
	surface.free()


## The MeshInstance3D of every palm of the surface's scenery.
func scenery_palms(surface: Node3D) -> Array:
	var palms := []
	for child in surface.get_node(SCENERY).get_children():
		if child.scene_file_path == PALM_SCENE:
			palms.append(child.get_node(PALM_MESH))
	return palms


## Puts the surface's Eye where the view says: EYE_VIEW as place_eye() does at WAVE_AZIMUTH, START_VIEW (here the view from
## above) WAVE_FROM_ABOVE m above the wave's root on its +Z side, looking WAVE_ABOVE_PITCH degrees down at it.
func aim_wave(wave: Node3D, view: int) -> void:
	if view == EYE_VIEW:
		place_eye(wave, WAVE_AZIMUTH)
	else:
		var centre := wave.global_position
		look(wave.get_parent() as Node3D, centre + Vector3(0.0, WAVE_FROM_ABOVE, WAVE_FROM_ABOVE / tan(deg_to_rad(WAVE_ABOVE_PITCH))),
				centre)


## Marks (1) in `marks` each pixel of `frame` that has a sea hue.
func mark_sea(frame: Image, marks: PackedByteArray) -> void:
	var colours := frame.get_data()
	for i in marks.size():
		var at := 4 * i
		if is_sea(Color8(colours[at], colours[at + 1], colours[at + 2])):
			marks[i] = 1


## Marks (1) in `marks` each pixel of `frame` that differs from `first` by more than 1/255 on a channel.
func mark_moved(first: Image, frame: Image, marks: PackedByteArray) -> void:
	var from := first.get_data()
	var to := frame.get_data()
	for i in marks.size():
		var at := 4 * i
		if absi(to[at] - from[at]) > 1 or absi(to[at + 1] - from[at + 1]) > 1 or absi(to[at + 2] - from[at + 2]) > 1:
			marks[i] = 1


## How many pixels of `frame` differ from `first` by more than 1/255 on a channel, as [those marked in `marks`, the rest].
func count_moved(first: Image, frame: Image, marks: PackedByteArray) -> Array:
	var from := first.get_data()
	var to := frame.get_data()
	var counts := [0, 0]
	for i in marks.size():
		var at := 4 * i
		if absi(to[at] - from[at]) > 1 or absi(to[at + 1] - from[at + 1]) > 1 or absi(to[at + 2] - from[at + 2]) > 1:
			counts[0 if marks[i] == 1 else 1] += 1
	return counts
