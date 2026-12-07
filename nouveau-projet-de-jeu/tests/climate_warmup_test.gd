extends "res://tests/climate_harness.gd"
## Tests of ClimateWarmup: with it in the surface, the first event after a cold shader cache does not freeze a frame.
## The Compatibility renderer compiles a shader on its first draw and keeps the result in its shader cache
## (user://shader_cache, under %APPDATA% on Windows) and the GPU driver in its own (under %LOCALAPPDATA%). A process
## compiles each shader once, and a second run in the same folders would find them done, so each scenario runs in a
## child process of this same file, given two new empty folders for APPDATA and LOCALAPPDATA through a small .cmd it
## writes. The folders are made under the temporary folder and deleted after; nothing of the player's is touched.
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_warmup_test.gd
## and again with --rendering-driver opengl3_angle. The children are given the parent's driver.
## Run with arguments after -- ("<folder> <mode>") the file is a child: it plays its scenario and prints what it saw.

const TESTS := [
	"test_the_cache_is_cold",
	"test_without_warmup_a_frame_freezes",
	"test_the_first_event_does_not_freeze",
	"test_the_shader_list_is_complete",
]
const SCRIPT := "tests/climate_warmup_test.gd"
const FREEZE := 33.0 # ms: a frame over this is a freeze
const PLAY_LIMIT := 150.0 # ms: what Play() itself may take. It reads the place on the CPU and is no shader's, so it is not
# held to FREEZE (it measures 14-70 ms on a first use) but to a generous bound that still catches a real regression.
const WAVE := "tidal_wave"
const WAVE_SPAWN := "ClimateSpawn4"
const STORM := "sandstorm"
const STORM_SPAWN := "ClimateSpawn1"
const WAVE_AZIMUTH := -0.8 # rad: place_eye()
const STORM_AZIMUTH := 0.8
const CONTROL_UNTIL := 2.0 # s of run time the control watches
const EVENT_UNTIL := 12.0 # s of run time each event is watched
const WARMUP := "res://scripts/climate/ClimateWarmup.cs"
const WARMUP_NAME := "ClimateWarmup"
const CLIMATE := "res://assets/climate"
const SHADERS_OF := "ReadingShaders"


func _initialize() -> void:
	var given := OS.get_cmdline_user_args()
	if given.size() >= 2:
		await child(given[1])
		return
	begin()
	await run(test_the_cache_is_cold)
	await run(test_without_warmup_a_frame_freezes)
	await run(test_the_first_event_does_not_freeze)
	await run(test_the_shader_list_is_complete)
	finish(TESTS)


## A child told to give the folder it was given for APPDATA is held to it: OS.get_user_data_dir() lies under it. If it
## does not, Godot reads Windows' known folder and not the variable, and no scenario here is run on a cold cache.
func test_the_cache_is_cold() -> void:
	var seen := run_child("cold")
	var line := report_of(seen.lines, "USERDIR")
	var under := not line.is_empty() and line.replace("\\", "/").begins_with(seen.appdata.replace("\\", "/"))
	check(under, "test_the_cache_is_cold", "the user data folder is %s, under %s: %s" % [line, seen.appdata, under])


## The control: a tidal wave on Ève with no warm-up, in a fresh pair of folders, has a frame over FREEZE ms between Play()
## and run time CONTROL_UNTIL. With none, the cache was not cold, and every other result here means nothing.
func test_without_warmup_a_frame_freezes() -> void:
	var seen := run_child("control")
	var frames := frames_of(report_of(seen.lines, "FRAMES"))
	var froze: bool = frames.size() == 4 and frames[0] >= 1
	var saw := "no result from the child: %s" % "\n".join(seen.lines)
	if frames.size() == 4:
		saw = "%s%s" % [describe(frames), "" if froze else ": cache not cold"]
	check(froze, "test_without_warmup_a_frame_freezes", saw)


## With ClimateWarmup added to each surface two frames before, every frame of a tidal wave on Ève and then a sandstorm on
## Adam, each to run time EVENT_UNTIL, takes FREEZE ms of wall clock or less.
func test_the_first_event_does_not_freeze() -> void:
	var seen := run_child("warm")
	var wave := frames_of(report_of(seen.lines, "WAVE"))
	var storm := frames_of(report_of(seen.lines, "STORM"))
	var ok: bool = wave.size() == 4 and storm.size() == 4 and wave[0] == 0 and storm[0] == 0
	if ok:
		ok = wave[3] <= PLAY_LIMIT and storm[3] <= PLAY_LIMIT
	var slow := []
	for line in seen.lines:
		if line.begins_with("SLOW"):
			slow.append(line.strip_edges())
	check(ok, "test_the_first_event_does_not_freeze", "the wave: %s; the storm: %s%s" % [describe(wave), describe(storm),
			"" if ok else "; Play() may take %.0f ms; %s" % [PLAY_LIMIT, ", ".join(slow)]])


## ClimateWarmup.Shaders is every .gdshader under res://assets/climate/, no more and no fewer.
func test_the_shader_list_is_complete() -> void:
	var warmup: Node = load(WARMUP).new()
	var listed: Array = Array(warmup.call(SHADERS_OF))
	warmup.free()
	var found := []
	for file in shader_files(CLIMATE):
		if file.ends_with(".gdshader"):
			found.append(file)
	listed.sort()
	found.sort()
	check(listed == found, "test_the_shader_list_is_complete", "%d listed, %d on disk; missing %s, extra %s" % [
			listed.size(), found.size(), found.filter(func(f): return not listed.has(f)),
			listed.filter(func(f): return not found.has(f))])


## The child's side: a scenario in this process, which prints one line a result and quits.
func child(mode: String) -> void:
	begin()
	print("USERDIR %s" % OS.get_user_data_dir())
	match mode:
		"control":
			var surface := await new_surface("eve")
			var wave := new_effect(surface, WAVE, WAVE_SPAWN)
			place_eye(wave, WAVE_AZIMUTH)
			await settle(2)
			print("FRAMES %s" % await watch(wave, CONTROL_UNTIL))
			surface.free()
		"warm":
			var eve := await new_surface("eve")
			var wave := new_effect(eve, WAVE, WAVE_SPAWN)
			place_eye(wave, WAVE_AZIMUTH)
			await warm_up(eve)
			print("WAVE %s" % await watch(wave, EVENT_UNTIL))
			eve.free()
			var adam := await new_surface("adam")
			var storm := new_effect(adam, STORM, STORM_SPAWN)
			place_eye(storm, STORM_AZIMUTH)
			await warm_up(adam)
			print("STORM %s" % await watch(storm, EVENT_UNTIL))
			adam.free()
	quit(0)


## A ClimateWarmup in the surface, which then draws two frames before anything else does.
func warm_up(surface: Node3D) -> void:
	var warmup: Node = load(WARMUP).new()
	warmup.name = WARMUP_NAME
	surface.add_child(warmup)
	await settle(2)


## Plays the effect and steps it a frame at a time to run time `until`, timing each frame on the wall clock from the one
## before, the first from Play()'s return: what freezes it is a shader compiling as the frame is drawn. What Play() itself
## costs, which reads the place on the CPU and is no shader's, is reported and held to PLAY_LIMIT, not FREEZE. The line is
## "<frames over FREEZE ms> <worst ms> <frames> <Play() ms>".
func watch(effect: Node3D, until: float) -> String:
	var over := 0
	var worst := 0.0
	var frames := 0
	var started := Time.get_ticks_usec()
	effect.Play()
	var last := Time.get_ticks_usec()
	var played := (last - started) / 1000.0
	while effect.RunTime < until:
		effect.Advance(minf(STEP, until - effect.RunTime))
		await process_frame
		var now := Time.get_ticks_usec()
		var took := (now - last) / 1000.0
		last = now
		if took > FREEZE:
			over += 1
			print("SLOW frame %d took %.0f ms" % [frames, took])
		worst = maxf(worst, took)
		frames += 1
	return "%d %.1f %d %.1f" % [over, worst, frames, played]


## This file run as a child (mode) with new empty APPDATA and LOCALAPPDATA, under this process's rendering driver:
## {"appdata": the folder, "lines": what it printed}. The folders are deleted after.
func run_child(mode: String) -> Dictionary:
	var base := OS.get_temp_dir().path_join("climate_warmup_%d" % Time.get_ticks_usec())
	var appdata := base.path_join("appdata")
	var local := base.path_join("local")
	DirAccess.make_dir_recursive_absolute(appdata)
	DirAccess.make_dir_recursive_absolute(local)
	var script := base.path_join("run.cmd")
	var file := FileAccess.open(script, FileAccess.WRITE)
	file.store_line("@echo off")
	file.store_line("set \"APPDATA=%s\"" % windows(appdata))
	file.store_line("set \"LOCALAPPDATA=%s\"" % windows(local))
	file.store_line("\"%s\" --path \"%s\" --resolution 480x270 --fixed-fps 60 --rendering-driver %s -s %s -- \"%s\" %s" % [
			windows(OS.get_executable_path()), windows(ProjectSettings.globalize_path("res://").trim_suffix("/")),
			RenderingServer.get_current_rendering_driver_name(), SCRIPT, windows(appdata), mode])
	file.close()
	var output := []
	OS.execute("cmd.exe", ["/c", windows(script)], output, true)
	remove_tree(base)
	return {"appdata": windows(appdata), "lines": "".join(output).split("\n")}


func windows(path: String) -> String:
	return path.replace("/", "\\")


## Deletes a folder this test made, with what it holds.
func remove_tree(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		remove_tree(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


## What follows the word on the first of the lines that starts with it; "" if none does.
func report_of(lines: PackedStringArray, word: String) -> String:
	for line in lines:
		if line.begins_with(word + " "):
			return line.trim_prefix(word + " ").strip_edges()
	return ""


## [frames over FREEZE ms, worst ms, frames, Play() ms] from a watch() line, as numbers; [] when it is not one.
func frames_of(line: String) -> Array:
	var parts := line.split(" ")
	if parts.size() != 4:
		return []
	return [int(parts[0]), float(parts[1]), int(parts[2]), float(parts[3])]


func describe(frames: Array) -> String:
	if frames.size() != 4:
		return "no result"
	return "%d of %d frames over %.0f ms, the worst %.0f ms (Play() itself took %.0f ms)" % [frames[0], frames[2], FREEZE, frames[1], frames[3]]
