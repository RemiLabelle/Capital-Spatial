extends RefCounted
## What the Eve entry tools (eve_entry_frames.gd, eve_entry_cost.gd) share: starting the preview's run.

const PREVIEW := "res://assets/cutscenes/eve_entry/eve_entry_preview.tscn"
const TIMELINE := "EveEntry/Timeline"
# Waiting for the run to start (the warm-up comes first), in frames.
const START_FRAMES := 3600


## Adds a preview to the tree's root and waits, a frame at a time, until its run has started (after its warm-up).
## Null, with the preview freed, when it never does.
static func start_run(tree: SceneTree) -> Node:
	var preview: Node = load(PREVIEW).instantiate()
	tree.root.add_child(preview)
	var timeline := preview.get_node(TIMELINE) as AnimationPlayer
	var frames := 0
	while not (timeline.is_playing() and timeline.current_animation == "opening") and frames < START_FRAMES:
		await tree.process_frame
		frames += 1
	if not timeline.is_playing():
		preview.free()
		return null
	return preview
