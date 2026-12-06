extends SceneTree
## Tests of the route preview, the traffic signal lamps and the people's animation inside the Godot editor
## (scripts/routes, [Tool] scripts).
## It runs the editor itself, which writes its own files: run it on a throwaway copy, never on the project:
## tests/run_route_editor_test.sh <godot executable>
## (copies the project, builds the C#, runs: godot --headless --editor --path <copy> -s res://tests/route_editor_test.gd)
## Prints one line per check and quits with 1 if one fails.

const FOLLOWER := "res://scripts/routes/CheckpointFollower.cs"
const SIGNAL := "res://scripts/routes/TrafficSignal.cs"
const NPC := "res://scripts/routes/NpcRoute.cs"
const SCENE := "res://route_editor_test_scene.tscn"
const SIGNAL_SCENE := "res://signal_editor_test_scene.tscn" # its lamps do not show its StartPhase yet
const MATCHING_SCENE := "res://signal_matching_test_scene.tscn" # its lamps already show its StartPhase
const NPC_SCENE := "res://npc_editor_test_scene.tscn"
const PREVIEW := "RoutePreview"
const FOLLOWER_PLACE := Transform3D(Basis(Vector3.UP, 0.5), Vector3(5, 1, 5))
# TrafficPhase
const NS_GREEN := 0
const EW_YELLOW := 4

var failed := false
var output := OutputLog.new()


## What Godot prints as errors: what a designer reads in the Output panel.
## Left out: the headless renderer's own errors (it has no textures, so saving a scene cannot draw its thumbnail).
class OutputLog extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING and not file.contains("servers/rendering/dummy/"):
			errors.append((code if rationale == "" else "%s: %s" % [code, rationale]).get_slice("\n", 0))


func _initialize() -> void:
	if not Engine.is_editor_hint():
		print("FAIL route_editor_test: run it in the editor (--editor), on a copy of the project")
		quit(1)
		return
	await editor_ready()
	save_test_scene()
	save_signal_scene(SIGNAL_SCENE, EW_YELLOW, ["GoLight", "WaitLight", "StopLight"], ["GoLight", "WaitLight", "StopLight"])
	save_signal_scene(MATCHING_SCENE, NS_GREEN, ["GoLight"], ["StopLight"])
	save_npc_scene()
	OS.add_logger(output)
	EditorInterface.open_scene_from_path(SCENE)
	await frames(10)
	var scene := EditorInterface.get_edited_scene_root()
	var follower: Node3D = scene.get_node("Follower")
	test_preview_is_an_internal_child_without_owner(follower)
	test_preview_follows_the_markers_in_world_space(follower, scene)
	await test_preview_is_rebuilt_only_when_a_marker_moves(follower, scene)
	test_follower_never_moves_in_the_editor(follower)
	test_saved_scene_has_no_preview_and_the_placed_transform()
	await test_hiding_the_path_removes_the_preview(follower)
	await test_warnings_are_renewed_when_the_route_changes(follower, scene)
	await test_signal_shows_the_lamps_of_its_start_phase()
	await test_signal_scene_saved_unchanged()
	await test_npc_scene_saved_unchanged()
	check(output.errors.is_empty(), "test_editor_preview_prints_no_error", "errors: %s" % [output.errors])
	OS.remove_logger(output)
	quit(1 if failed else 0)


func test_preview_is_an_internal_child_without_owner(follower: Node3D) -> void:
	var preview := follower.get_node_or_null(PREVIEW)
	var internal := preview != null and preview in follower.get_children(true) and not preview in follower.get_children(false)
	check(internal and preview.owner == null, "test_preview_is_an_internal_child_without_owner",
			"preview found: %s, internal: %s, owner: %s" % [preview != null, internal, preview.owner if preview else null])


## The line runs from the first marker to the last in world space, whatever the follower's own transform.
func test_preview_follows_the_markers_in_world_space(follower: Node3D, scene: Node) -> void:
	var line := preview_points(follower)
	var first: Vector3 = scene.get_node("A").global_position
	var last: Vector3 = scene.get_node("C").global_position
	var ok: bool = line.size() > 2 and line[0].distance_to(first) < 0.001 and line[-1].distance_to(last) < 0.001
	check(ok, "test_preview_follows_the_markers_in_world_space",
			"%d points from %s to %s (markers %s and %s)" % [line.size(), line[0] if line else null,
			line[-1] if line else null, first, last])


func test_preview_is_rebuilt_only_when_a_marker_moves(follower: Node3D, scene: Node) -> void:
	var before: Mesh = follower.get_node(PREVIEW).mesh
	await frames(5)
	var still: Mesh = follower.get_node(PREVIEW).mesh
	var marker: Node3D = scene.get_node("B")
	marker.position += Vector3(0, 0, 4)
	await frames(5)
	var moved: Mesh = follower.get_node(PREVIEW).mesh
	var line := preview_points(follower)
	var through: bool = line.any(func(p: Vector3): return p.distance_to(marker.global_position) < 2.0)
	check(still == before and moved != before and through, "test_preview_is_rebuilt_only_when_a_marker_moves",
			"same mesh while nothing moved: %s, new mesh after moving B: %s, the new line passes by B: %s"
			% [still == before, moved != before, through])


func test_follower_never_moves_in_the_editor(follower: Node3D) -> void:
	check(follower.transform.is_equal_approx(FOLLOWER_PLACE), "test_follower_never_moves_in_the_editor",
			"transform %s (placed at %s)" % [follower.transform, FOLLOWER_PLACE])


## What Godot writes when the designer saves: no preview line, and the follower where it was placed.
func test_saved_scene_has_no_preview_and_the_placed_transform() -> void:
	EditorInterface.save_scene()
	var state := (ResourceLoader.load(SCENE, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).get_state()
	var names := []
	var saved := Transform3D.IDENTITY
	for i in state.get_node_count():
		names.append(String(state.get_node_name(i)))
		if state.get_node_name(i) == &"Follower":
			saved = node_property(state, i, &"transform", Transform3D.IDENTITY)
	check(not PREVIEW in names and saved.is_equal_approx(FOLLOWER_PLACE), "test_saved_scene_has_no_preview",
			"saved nodes %s, follower transform %s" % [names, saved])


func test_hiding_the_path_removes_the_preview(follower: Node3D) -> void:
	follower.set("ShowPathInEditor", false)
	await frames(5)
	check(follower.get_node_or_null(PREVIEW) == null, "test_hiding_the_path_removes_the_preview",
			"preview still there: %s" % (follower.get_node_or_null(PREVIEW) != null))


## In the editor the lamps show StartPhase as soon as the scene opens, and follow it when the designer changes it.
## A light without a WaitLight shows nothing on yellow, without error (checked at the end).
## The warnings on the node are worked out again when the node or a marker moves or a setting changes, and only then.
## Follower stands 7 m from its start (marker A) when the scene opens.
func test_warnings_are_renewed_when_the_route_changes(follower: Node3D, scene: Node) -> void:
	var renewed := [0]
	var count := func(node: Node): if node == follower: renewed[0] += 1
	node_configuration_warning_changed.connect(count)
	var placed: PackedStringArray = follower._get_configuration_warnings()
	await frames(5)
	var quiet: int = renewed[0]
	follower.global_position = scene.get_node("A").global_position
	await frames(5)
	var moved: int = renewed[0]
	var on_start: PackedStringArray = follower._get_configuration_warnings()
	follower.set("WaitTimes", PackedFloat32Array([0.0, 0.0, 0.0, 0.0]))
	await frames(5)
	var edited: int = renewed[0]
	var too_many: PackedStringArray = follower._get_configuration_warnings()
	node_configuration_warning_changed.disconnect(count)
	follower.set("WaitTimes", PackedFloat32Array())
	follower.transform = FOLLOWER_PLACE
	var ok := quiet == 0 and moved > quiet and edited > moved and placed.size() == 1 and "placed" in placed[0] \
			and on_start.is_empty() and too_many.size() == 1 and "WaitTimes" in too_many[0]
	check(ok, "test_warnings_are_renewed_when_the_route_changes",
			"renewed %d times with nothing changed, %d after moving it onto its start, %d after a WaitTimes edit; warnings: %s, then %s, then %s"
			% [quiet, moved, edited, placed, on_start, too_many])


func test_signal_shows_the_lamps_of_its_start_phase() -> void:
	EditorInterface.open_scene_from_path(SIGNAL_SCENE)
	await frames(5)
	var scene := EditorInterface.get_edited_scene_root()
	var lights := ["North", "East", "NoWaitLamp"].map(func(light: String): return scene.get_node(light))
	var yellow := lights.map(lamps_shown)
	scene.get_node("Signal").set("StartPhase", NS_GREEN)
	await frames(5)
	var green := lights.map(lamps_shown)
	check(yellow == [["StopLight"], ["WaitLight"], []] and green == [["GoLight"], ["StopLight"], ["StopLight"]],
			"test_signal_shows_the_lamps_of_its_start_phase",
			"North, East and a light without WaitLight show %s on east-west yellow, %s once set to north-south green"
			% [yellow, green])


## A scene whose lamps already show StartPhase is saved byte for byte as it was: the signal changes nothing else.
func test_signal_scene_saved_unchanged() -> void:
	var saved := await open_and_save(MATCHING_SCENE)
	check(saved.same, "test_signal_scene_saved_unchanged", saved.detail)


## A person whose Animator is set (an AnimationPlayer autoplaying Idle, like the NPC models) is saved byte for byte as it
## was: in the editor the route never takes the AnimationPlayer over (only the running game updates its animation).
func test_npc_scene_saved_unchanged() -> void:
	var saved := await open_and_save(NPC_SCENE)
	var player: AnimationPlayer = EditorInterface.get_edited_scene_root().get_node("Person/AnimationPlayer")
	check(saved.same and player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE,
			"test_npc_scene_saved_unchanged", "%s; AnimationPlayer callback mode %d (1: it plays on its own)"
			% [saved.detail, player.callback_mode_process])


## Opens a scene in the editor, lets it run 10 frames and saves it. {same: the file is byte for byte as it was, detail}
func open_and_save(path: String) -> Dictionary:
	var before := FileAccess.get_file_as_bytes(path)
	EditorInterface.open_scene_from_path(path)
	await frames(10)
	EditorInterface.save_scene()
	var after := FileAccess.get_file_as_bytes(path)
	var old_lines := before.get_string_from_utf8().split("\n")
	var new_lines := after.get_string_from_utf8().split("\n")
	var first := ""
	for k in maxi(old_lines.size(), new_lines.size()):
		var old_line := old_lines[k] if k < old_lines.size() else "<end>"
		var new_line := new_lines[k] if k < new_lines.size() else "<end>"
		if old_line != new_line:
			first = ", first change at line %d: %s -> %s" % [k + 1, old_line, new_line]
			break
	return {"same": before.size() > 0 and after == before,
			"detail": "%d bytes before opening, %d after saving%s" % [before.size(), after.size(), first]}


## A scene with a follower placed and turned on purpose, on three markers, and one on a single marker.
func save_test_scene() -> void:
	var scene := Node3D.new()
	scene.name = "RouteEditorTest"
	var markers := []
	for point in [["A", Vector3(0, 0, 0)], ["B", Vector3(20, 0, 0)], ["C", Vector3(20, 0, 20)], ["Alone", Vector3(-5, 0, 0)]]:
		var marker := Marker3D.new()
		marker.name = point[0]
		marker.position = point[1]
		scene.add_child(marker)
		markers.append(marker)
	var follower := Node3D.new()
	follower.name = "Follower"
	follower.set_script(load(FOLLOWER))
	follower.transform = FOLLOWER_PLACE
	follower.set("EndMode", 3) # Stop: the line ends on the last marker
	follower.set("Checkpoints", markers.slice(0, 3))
	scene.add_child(follower)
	var alone := Node3D.new()
	alone.name = "OnOneMarker"
	alone.set_script(load(FOLLOWER))
	alone.set("EndMode", 3)
	alone.set("Checkpoints", [markers[3]])
	scene.add_child(alone)
	for child in scene.get_children():
		child.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, SCENE)
	scene.free()


## A traffic signal in StartPhase `phase` with three lights: North for north-south, East and NoWaitLamp (which has
## no WaitLight) for east-west. Only the lamps named in `north_lit` and `east_lit` are lit.
func save_signal_scene(path: String, phase: int, north_lit: Array, east_lit: Array) -> void:
	var scene := Node3D.new()
	scene.name = "SignalEditorTest"
	var north := add_light(scene, "North", ["GoLight", "WaitLight", "StopLight"], north_lit)
	var east := add_light(scene, "East", ["GoLight", "WaitLight", "StopLight"], east_lit)
	var no_wait_lamp := add_light(scene, "NoWaitLamp", ["GoLight", "StopLight"], east_lit)
	var crossing := Node.new()
	crossing.name = "Signal"
	crossing.set_script(load(SIGNAL))
	crossing.set("StartPhase", phase)
	crossing.set("NorthSouthLights", [north])
	crossing.set("EastWestLights", [east, no_wait_lamp])
	scene.add_child(crossing)
	for node in scene.find_children("*", "", true, false):
		node.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, path)
	scene.free()


## A person on two markers, with an AnimationPlayer (Idle and Walk clips, autoplay Idle) set as its Animator.
func save_npc_scene() -> void:
	var scene := Node3D.new()
	scene.name = "NpcEditorTest"
	var markers := []
	for point in [["A", Vector3.ZERO], ["B", Vector3(10, 0, 0)]]:
		var marker := Marker3D.new()
		marker.name = point[0]
		marker.position = point[1]
		scene.add_child(marker)
		markers.append(marker)
	var library := AnimationLibrary.new()
	for clip in ["Idle", "Walk"]:
		var animation := Animation.new()
		animation.length = 1.0
		animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(clip, animation)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.add_animation_library("", library)
	player.autoplay = "Idle"
	var person := Node3D.new()
	person.name = "Person"
	person.add_child(player)
	person.set_script(load(NPC))
	person.set("Checkpoints", markers)
	person.set("Animator", player)
	scene.add_child(person)
	for node in scene.find_children("*", "", true, false):
		node.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, NPC_SCENE)
	scene.free()


## Like traffic_light.glb: the lamps are meshes under the model's own root.
func add_light(scene: Node3D, light_name: String, lamps: Array, lit: Array) -> Node3D:
	var light := Node3D.new()
	light.name = light_name
	var model := Node3D.new()
	model.name = "TrafficLight"
	light.add_child(model)
	for lamp_name: String in lamps:
		var lamp := MeshInstance3D.new()
		lamp.name = lamp_name
		lamp.visible = lamp_name in lit
		model.add_child(lamp)
	scene.add_child(light)
	return light


## The names of the lamps a light shows.
func lamps_shown(light: Node3D) -> Array:
	var names := []
	for lamp: Node3D in light.find_children("*", "MeshInstance3D", true, false):
		if lamp.visible:
			names.append(String(lamp.name))
	return names


func preview_points(follower: Node3D) -> Array:
	var preview: MeshInstance3D = follower.get_node_or_null(PREVIEW)
	if preview == null or preview.mesh == null or preview.mesh.get_surface_count() == 0:
		return []
	var points := []
	for p: Vector3 in preview.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		points.append(preview.global_transform * p)
	return points


func node_property(state: SceneState, node: int, property: StringName, fallback: Variant) -> Variant:
	for k in state.get_node_property_count(node):
		if state.get_node_property_name(node, k) == property:
			return state.get_node_property_value(node, k)
	return fallback


func editor_ready() -> void:
	await frames(5)
	while EditorInterface.get_resource_filesystem().is_scanning():
		await process_frame
	await frames(5)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func check(ok: bool, name: String, detail: String) -> void:
	if ok:
		print("PASS %s  (%s)" % [name, detail])
	else:
		print("FAIL %s: %s" % [name, detail])
	failed = failed or not ok
