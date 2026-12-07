extends SceneTree
## Plays the opening's second part in memory, from one second before the cut after the dip to the end; nothing is saved.
##   godot --path . --resolution 1152x648 --fixed-fps 30 --write-movie <absolute>/preview_opening/t14/tail.avi -s tools/opening_tail_preview.gd
## The saved `opening` animation is duplicated and everything after its `roof` marker is dropped (the stub tail, or an
## earlier tail), then opening_tail.gd's `apply` writes the second part on the copy. The city is the level under the
## stage, swapped for the belt at the cue as the level switcher does.

const SCENE := "res://assets/cutscenes/opening/opening.tscn"
const TAIL := preload("res://tools/opening_tail.gd")
const LEAD := 1.0

var timeline: AnimationPlayer
var city: Node
var cue_at := 0.0
var swapped := false
var frames_left := 0
var started := false


func _initialize() -> void:
	city = (load("res://neon_city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	var opening: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(opening)
	timeline = opening.get_node("Timeline")
	var library := timeline.get_animation_library("")
	var anim: Animation = library.get_animation("opening").duplicate(true)
	var roof := anim.get_marker_time("roof")
	for i in anim.get_track_count():
		for k in range(anim.track_get_key_count(i) - 1, -1, -1):
			if anim.track_get_key_time(i, k) > roof + 0.001:
				anim.track_remove_key(i, k)
	var length: float = TAIL.apply(anim, opening, roof)
	print("tail: roof %.3f, length %.3f, %d tracks" % [roof, length, anim.get_track_count()])
	print("beats (s after roof): ", TAIL.last_beats)
	cue_at = roof + TAIL.last_beats["cue"]
	library.remove_animation("opening")
	library.add_animation("opening", anim)
	(opening.get_node("Camera") as Camera3D).make_current()
	timeline.play("opening")
	timeline.seek(roof - LEAD, true)
	frames_left = int((length - roof + LEAD) * 30.0) + 20
	started = true


func _process(_delta: float) -> bool:
	if not started:
		return false
	if not swapped and timeline.current_animation_position >= cue_at:
		swapped = true
		city.queue_free()
		root.add_child((load("res://outer_space.tscn") as PackedScene).instantiate())
	frames_left -= 1
	if frames_left <= 0:
		print("tail preview: done at %.3f" % timeline.current_animation_position)
		quit()
	return false
