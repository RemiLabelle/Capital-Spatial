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
	var sent: Array = storm.SentUniforms()
	var anywhere := {}
	for path: String in shader_files(CLIMATE_SHADERS):
		if path.ends_with(".gdshader"):
			for key: StringName in declared_by(load(path)):
				anywhere[key] = true
	var own := own_materials(storm)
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
			if LIGHT_KEYS.has(key) and entry[1] < 1:
				wrong.append("%s reached no material" % key)
		elif not declared_on(entry[1], key, entry[2]):
			wrong.append("%s is not declared on %s's %s" % [key, (entry[1] as Node).name, entry[2]])
	check(not sent.is_empty() and wrong.is_empty(), "test_every_sent_uniform_reaches_a_material",
			"%d keys sent; %s" % [sent.size(), "; ".join(wrong) if wrong else "each reached what declares it"])
	surface.free()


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


## The share of the pixels whose red, green and blue all lie within `tolerance` 255ths of each other in a and b.
func share_within(a: Image, b: Image, tolerance: int) -> float:
	var from := a.get_data()
	var to := b.get_data()
	var within := 0
	for i in range(0, from.size(), 4):
		if absi(to[i] - from[i]) <= tolerance and absi(to[i + 1] - from[i + 1]) <= tolerance \
				and absi(to[i + 2] - from[i + 2]) <= tolerance:
			within += 1
	return within / (from.size() / 4.0)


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
