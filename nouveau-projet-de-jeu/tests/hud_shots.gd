extends SceneTree
## Renders each scenario of the HUD stand-in (assets/hud/hud_preview.tscn) to a PNG, to set beside the design canvas.
## dotnet build "Nouveau projet de jeu.sln"
## godot --path . --resolution 1280x720 -s res://tests/hud_shots.gd -- <output folder>
## Not headless: it needs a renderer. Each shot is taken 0.6 s after its scenario starts, once slides have ended; the
## next scenario waits until any toast (2.4 s) is gone.

const SETTLE := 0.6
const TOAST := 2.4


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://hud_shots"
	DirAccess.make_dir_recursive_absolute(out)
	var preview: Node = load("res://assets/hud/hud_preview.tscn").instantiate()
	root.add_child(preview)
	var stand_in: Node = preview.get_node("StandIn")
	await process_frame
	for i in stand_in.ScenarioCount:
		stand_in.ShowScenario(i)
		await create_timer(SETTLE).timeout
		await process_frame
		root.get_texture().get_image().save_png("%s/%02d.png" % [out, i + 1])
		await create_timer(TOAST - SETTLE).timeout
	quit()
