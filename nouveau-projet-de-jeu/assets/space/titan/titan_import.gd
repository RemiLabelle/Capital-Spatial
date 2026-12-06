@tool
extends EditorScenePostImport
## Keeps the Titan's animations independent, and gives the clips that hold a part a track for it.
##
## When Godot imports several animations, it adds to each one a single key that puts back
## every part the others move: opening the hatch would lift the landing gear again.
##
## The converse: Godot also removes the track of a part a clip only holds (the same value from its first key to its
## last), so `parked` would have no track at all and the clips that play the parked pose would leave the gear up,
## the turbines horizontal and the hatch wherever the clip before left it. The model rests with its gear up and its
## turbines horizontal, and sits parked with them down and vertical (the ends of gear_down and engines_down), the hatch
## shut (the start of hatch_open). Each of the four clips below gets, for every part it lacks, a track of two keys,
## at its start and at its end, holding that pose; `parked` also loops.

## The clips that play the parked pose, apart from the part or parts that each moves.
const HOLDING_CLIPS: Array[StringName] = [&"parked", &"parked_hatch_open", &"parked_hatch_close", &"take_off"]
const LOOPING_CLIPS: Array[StringName] = [&"parked"]


func _post_import(scene: Node) -> Object:
	var player: AnimationPlayer = scene.get_node("AnimationPlayer")
	for animation_name in player.get_animation_list():
		var animation := player.get_animation(animation_name)
		for track in range(animation.get_track_count() - 1, -1, -1):
			if animation.track_get_key_count(track) == 1:
				animation.remove_track(track)
	var held := held_poses(player)
	for clip in HOLDING_CLIPS:
		if not player.has_animation(clip):
			continue
		var animation := player.get_animation(clip)
		for pose: Dictionary in held:
			if animation.find_track(pose["path"], pose["type"]) < 0:
				var track := animation.add_track(pose["type"])
				animation.track_set_path(track, pose["path"])
				for time: float in [0.0, animation.length]:
					if pose["type"] == Animation.TYPE_POSITION_3D:
						animation.position_track_insert_key(track, time, pose["value"])
					else:
						animation.rotation_track_insert_key(track, time, pose["value"])
	for clip in LOOPING_CLIPS:
		if player.has_animation(clip):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	return scene


## Each part's parked pose, as {path, type, value}: where gear_down ends, where engines_down ends, where hatch_open
## starts, read from the clips as they were imported.
func held_poses(player: AnimationPlayer) -> Array[Dictionary]:
	var poses: Array[Dictionary] = []
	for source: Array in [[&"gear_down", true], [&"engines_down", true], [&"hatch_open", false]]:
		if not player.has_animation(source[0]):
			continue
		var animation := player.get_animation(source[0])
		for track in animation.get_track_count():
			var keys := animation.track_get_key_count(track)
			poses.append({
				"path": animation.track_get_path(track),
				"type": animation.track_get_type(track),
				"value": animation.track_get_key_value(track, keys - 1 if source[1] else 0),
			})
	return poses
