extends SceneTree
## Pictures of the surface scenes, to look at them against the spec's goal 4. It draws, so it runs with the GUI
## build, not headless, after an import (`--headless --import`) of any model rebuilt since the last one:
## godot --path . -s tools/surface_pictures.gd -- <folder> [eve] [adam]
## For each planet it saves <planet>_<view>.png into the folder, an absolute path:
## - arrival_ahead, arrival_right, arrival_back, arrival_left: from Arrival at eye height, looking along its -Z, then
##   turning right three times;
## - above: from ABOVE m up, looking down at ABOVE_PITCH degrees at the middle of the play area, from the south;
## - edge_in, edge_out: from the east edge of the play area, at a player's eye or a swimmer's, looking in, then out;
## - corner_out: from CORNER_HEIGHT m over the play area's south-east corner, looking out where the world ends.

const PLANETS := ["eve", "adam"]
const SURFACE := "res://%s_surface.tscn"
const EYE := 1.7 # a player's eye above the ground
const FLOAT_EYE := 0.3 # a swimmer's eye above the sea
const ABOVE := 80.0
const ABOVE_PITCH := 60.0 # degrees down
const PLAY_HALF := 60.0
const EDGE_IN := 5.0 # the edge views stand this far inside the play area, clear of Adam's cliff
const CORNER_HEIGHT := 50.0
const CORNER_PITCH := 35.0 # degrees down
const SETTLE_FRAMES := 30 # frames drawn before each picture, so the shadows and the sea's depth catch up


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var planets := args.slice(1) if args.size() > 1 else PackedStringArray(PLANETS)
	if args.is_empty() or Array(planets).any(func(planet: String) -> bool: return not planet in PLANETS):
		printerr("usage: godot --path . -s tools/surface_pictures.gd -- <folder> [eve] [adam]")
		quit(2)
		return
	var folder := args[0]
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK:
		printerr("cannot make the folder %s: error %d" % [folder, made])
		quit(1)
		return
	for planet in planets:
		if not await take(planet, folder):
			return
	quit(0)


## Saves each of the planet's views. On a failed save, says which one and quits with 1: returns false.
func take(planet: String, folder: String) -> bool:
	var scene: Node3D = load(SURFACE % planet).instantiate()
	root.add_child(scene)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	await physics_frame
	var views := views_of(scene.get_node("Land"))
	for view: String in views:
		camera.global_transform = views[view]
		for frame in SETTLE_FRAMES:
			await process_frame
		var path := folder.path_join("%s_%s.png" % [planet, view])
		var saved := root.get_texture().get_image().save_png(path)
		if saved != OK:
			printerr("cannot save %s: error %d" % [path, saved])
			quit(1)
			return false
		print(path)
	camera.free()
	scene.free()
	await process_frame
	return true


## Each view's camera, by name. Static, so tools/sea_cost.gd times its frames from the same views.
static func views_of(land: Node3D) -> Dictionary:
	var views := {}
	var arrival := land.find_child("Arrival", true, false) as Node3D
	var eye := arrival.global_position + Vector3.UP * EYE
	var ahead := Vector3(-arrival.global_basis.z.x, 0.0, -arrival.global_basis.z.z).normalized()
	for turn in ["ahead", "right", "back", "left"]:
		views["arrival_" + turn] = looking(eye, ahead, 0.0)
		ahead = ahead.cross(Vector3.UP)
	var middle := land.global_position
	views["above"] = looking(middle + Vector3(0.0, ABOVE, ABOVE / tan(deg_to_rad(ABOVE_PITCH))), Vector3.FORWARD,
		ABOVE_PITCH)
	var edge := standing_eye(land, middle + Vector3(PLAY_HALF - EDGE_IN, 0.0, 0.0))
	views["edge_in"] = looking(edge, Vector3.LEFT, 0.0)
	views["edge_out"] = looking(edge, Vector3.RIGHT, 0.0)
	views["corner_out"] = looking(middle + Vector3(PLAY_HALF, CORNER_HEIGHT, PLAY_HALF), Vector3(1.0, 0.0, 1.0),
		CORNER_PITCH)
	return views


## A camera at `at`, looking along the level `ahead`, tipped `down` degrees below the horizon.
static func looking(at: Vector3, ahead: Vector3, down: float) -> Transform3D:
	return Transform3D(Basis.looking_at(ahead.normalized()) * Basis(Vector3.RIGHT, -deg_to_rad(down)), at)


## The eye of someone at `place`: a player's on the ground, or a swimmer's where the land's Water is over it.
static func standing_eye(land: Node3D, place: Vector3) -> Vector3:
	var space := land.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(place + Vector3.UP * 100.0,
		place + Vector3.DOWN * 100.0))
	var ground: float = hit.position.y if hit else land.global_position.y
	var water := land.get_node_or_null("Water/Shape") as CollisionShape3D
	if water:
		var top := water.global_position.y + (water.shape as BoxShape3D).size.y / 2
		if top > ground:
			return Vector3(place.x, top + FLOAT_EYE, place.z)
	return Vector3(place.x, ground + EYE, place.z)
