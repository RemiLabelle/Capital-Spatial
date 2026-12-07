extends "res://tests/climate_harness.gd"
## The game's frames of each climate event, to set beside the preview's (docs/superpowers/specs/2026-12-06-disaster-fx-concepts.html).
## It draws, so it runs with the GUI build, not headless, at the size the frames are compared at:
## dotnet build "Nouveau projet de jeu.sln"
## godot --path . --resolution 960x540 --fixed-fps 60 -s tools/climate_frames.gd [--rendering-driver opengl3_angle]
## Each event is seen through the harness's place_eye (Adam from azimuth 0.45, Ève from -0.8 in the shore frame), at the
## moments 5 s, W, W + 2, W + A/2, W + A + 0.5 and W + A + D + 1 of its own durations: <event>_<n>_<moment>_game.png in
## %TEMP%/climate-frames/. The tidal wave's patch is read in full (FinishReading) right after Play(), as the tests that judge
## its water do. The preview's frames are captured by hand in the browser, to <event>_<n>_<moment>_preview.png.

const OUT := "climate-frames"
const SIZE := Vector2i(960, 540)
const EVENTS := [
	{"name": "sandstorm", "planet": "adam", "spawn": "ClimateSpawn1", "azimuth": 0.45},
	{"name": "wave", "planet": "eve", "spawn": "ClimateSpawn4", "azimuth": -0.8},
]


func _initialize() -> void:
	begin()
	await process_frame # the window takes its size
	var folder := OS.get_environment("TEMP").path_join(OUT)
	DirAccess.make_dir_recursive_absolute(folder)
	for event: Dictionary in EVENTS:
		await frames_of(event, folder)
	quit(0)


## The six frames of one event, in time order, saved in the folder.
func frames_of(event: Dictionary, folder: String) -> void:
	var surface := await new_surface(event.planet)
	var warmup: Node = load("res://scripts/climate/ClimateWarmup.cs").new()
	warmup.name = "ClimateWarmup"
	surface.add_child(warmup)
	await settle(SETTLE_FRAMES)
	var kind: String = "tidal_wave" if event.name == "wave" else event.name
	var effect := new_effect(surface, kind, event.spawn)
	place_eye(effect, event.azimuth)
	var w: float = effect.WarningSeconds
	var a: float = effect.ActiveSeconds
	var d: float = effect.DissipationSeconds
	var moments := [["5s", 5.0], ["W", w], ["W_2s", w + 2.0], ["W_halfA", w + a / 2.0], ["W_A_0.5s", w + a + 0.5],
			["W_A_D_1s", w + a + d + 1.0]]
	effect.Play()
	effect.FinishReading()
	for n in moments.size():
		go_on(effect, moments[n][1])
		var image := await settled_shot()
		var path := folder.path_join("%s_%d_%s_game.png" % [event.name, n + 1, moments[n][0]])
		print("%s: run time %.2f s, %s, saved %s" % [event.name, effect.RunTime, image.get_size(), path])
		image.save_png(path)
	surface.free()
	await process_frame
