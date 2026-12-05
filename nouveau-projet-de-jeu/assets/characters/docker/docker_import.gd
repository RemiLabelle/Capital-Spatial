@tool
extends EditorScenePostImport
## Puts the body of the Docker at the top of the scene, with the skeleton under it, and gives it its colours.
##
## Godot shows the colour settings on the node of the body. Left where Godot puts it, three levels down,
## nobody could change the colours of a Docker placed in a level without "Editable Children".

## The colours each of them starts with. They have to be in the model: if not, Godot drops the colours
## chosen in an open level when the .glb is exported again from Blender.
const STARTING_COLORS := {
	"DockerMan": {
		"suit_color": Color("f5b916"), "skin_color": Color("e0ac86"),
		"hair_color": Color("2a1b17"), "light_color": Color("2fdcff"),
	},
	"DockerWoman": {
		"suit_color": Color("f5b916"), "skin_color": Color("8a5a3c"),
		"hair_color": Color("f2f0e6"), "light_color": Color("2fdcff"),
	},
}


## Seconds of blend from any clip to Drill and back.
const DRILL_BLEND := 0.1
const SOCKET := preload("res://assets/characters/docker/drill_socket.gd")


func _post_import(scene: Node) -> Object:
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D")[0]
	# Only the body is directly under the skeleton. A tool held in a hand is one level deeper.
	var body: MeshInstance3D = skeleton.find_children("*", "MeshInstance3D", false)[0]

	body.name = scene.name
	body.owner = null
	skeleton.remove_child(body)
	# The rest moves as it is: every node keeps its path, so the animations still find their bones.
	for branch in scene.get_children():
		var nodes := [branch] + branch.find_children("*")
		for node: Node in nodes:
			node.owner = null
		scene.remove_child(branch)
		body.add_child(branch)
		for node: Node in nodes:
			node.owner = body
	body.skeleton = body.get_path_to(skeleton)
	scene.free()

	var colors: Dictionary = STARTING_COLORS[String(body.name)]
	for setting: String in colors:
		body.set_instance_shader_parameter(setting, colors[setting])

	# The drill in the right hand shows during Drill only. Every clip keys how much it holds the drill (drill_socket.gd)
	# at every moment: a continuous track, because a key that only fires when the clip runs over it is missed when
	# play() starts the clip. From and to Drill the blend is shorter than the 0.25 s of the scene, so the drill is not
	# away for long while the mitts go to their grips or leave them.
	var socket := body.find_child("DrillSocket") as Node3D
	if socket == null:
		push_error("No DrillSocket in the right hand of %s: export it again from its .blend" % body.name)
		return body
	socket.set_script(SOCKET)
	socket.visible = false
	var player: AnimationPlayer = body.find_children("*", "AnimationPlayer")[0]
	var path := NodePath(String(body.get_path_to(socket)) + ":drill_weight")
	for clip: StringName in player.get_animation_list():
		var anim := player.get_animation(clip)
		var track := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track, path)
		anim.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
		anim.track_insert_key(track, 0.0, 1.0 if clip == &"Drill" else 0.0)
		if clip != &"Drill":
			player.set_blend_time(clip, &"Drill", DRILL_BLEND)
			player.set_blend_time(&"Drill", clip, DRILL_BLEND)

	return body
