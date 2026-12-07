extends SceneTree
## Stills of the Eve entry cutscene: the preview scene is played to its run, then posed at each time with
## Timeline.seek(t, true) and paused, and the window is read back to <out folder>/t<seconds>.png at the window's size.
## It draws, so it runs with the GUI build, not headless:
## godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/eve_entry_frames.gd -- <out folder> [times...]
## The times are in seconds of the run; with none it writes the proof's twelve moments.

const PREVIEW := "res://assets/cutscenes/eve_entry/eve_entry_preview.tscn"
const TIMELINE := "EveEntry/Timeline"
const MOMENTS := [0.3, 1.5, 2.6, 3.5, 5.0, 6.8, 8.5, 9.8, 10.4, 11.4, 12.5, 14.0]
# Waiting for the run to start (the warm-up comes first), in frames, and for a posed render to settle.
const START_FRAMES := 3600
const SETTLE_FRAMES := 3


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("usage: -s tools/eve_entry_frames.gd -- <out folder> [times in seconds...]")
		quit(2)
		return
	var folder := args[0]
	var times: Array = MOMENTS.duplicate()
	if args.size() > 1:
		times = []
		for text in args.slice(1):
			times.append(float(text))
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		printerr("cannot make the folder %s (error %d)" % [folder, made])
		quit(1)
		return
	await process_frame # the autoloads are ready only from here
	var preview: Node = load(PREVIEW).instantiate()
	root.add_child(preview)
	var timeline := preview.get_node(TIMELINE) as AnimationPlayer
	var frames := 0
	while not (timeline.is_playing() and timeline.current_animation == "opening") and frames < START_FRAMES:
		await process_frame
		frames += 1
	if not timeline.is_playing():
		printerr("the run never started")
		quit(1)
		return
	for time: float in times:
		timeline.seek(time, true)
		timeline.pause()
		for i in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := folder.path_join("t%.1f.png" % time)
		var saved := root.get_texture().get_image().save_png(path)
		if saved != OK:
			printerr("cannot write %s (error %d)" % [path, saved])
			quit(1)
			return
		print("wrote %s" % path)
	quit(0)
