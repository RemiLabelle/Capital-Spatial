@tool
extends EditorScenePostImport
## Keeps the three animations of the Titan independent.
##
## When Godot imports several animations, it adds to each one a single key that puts back
## every part the others move: opening the hatch would lift the landing gear again.


func _post_import(scene: Node) -> Object:
	var player: AnimationPlayer = scene.get_node("AnimationPlayer")
	for animation_name in player.get_animation_list():
		var animation := player.get_animation(animation_name)
		for track in range(animation.get_track_count() - 1, -1, -1):
			if animation.track_get_key_count(track) == 1:
				animation.remove_track(track)
	return scene
