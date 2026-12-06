extends "res://tests/climate_harness.gd"
## Tests of a climate effect's run: its phases, what it says of them and when it shows, on the sandstorm at Adam's
## ClimateSpawn3; what it says it sent, on a probe effect (tests/ClimateProbe.cs); and the harness's go_on guard:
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
