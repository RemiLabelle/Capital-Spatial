extends SceneTree
## The Eve entry cutscene in the Godot editor: a designer opens eve_entry.tscn, scrubs the Timeline and saves, and the
## four scenes (eve_entry, entry_ship, flight_world, titan_pilot) come out of the editor as they went in. It runs the
## editor itself, which writes its own files: run it on a throwaway copy of the project, never on the project:
##   sh tests/run_eve_entry_editor_test.sh "$G" [copy directory to keep]
## Prints one line per check, quits with 1 if one fails.
##
## Unlike the other cutscene tests it does not extend tests/cutscene_harness.gd: a headless save logs a dummy-renderer
## error, which that harness's logger would count against every later check. It follows tests/city_editor_test.gd:
## its own OutputLog leaves those out. The checks:
## 1. scrubbing the Timeline in the editor applies every kind of component (camera, world, ground, plasma shell,
##    overlay, the astronaut's pose);
## 2. each scene, saved twice, is saved byte for byte as committed;
## 3. opening, scrubbing and saving print no error;
## 4. the editor leaves the sky and the bus layout the scenes use as they were.

const ENTRY := "res://assets/cutscenes/eve_entry/eve_entry.tscn"
const SHIP := "res://assets/cutscenes/eve_entry/entry_ship.tscn"
const WORLD := "res://assets/cutscenes/eve_entry/flight_world.tscn"
const PILOT := "res://assets/space/titan/titan_pilot.tscn"
const SCENES := {"eve_entry": ENTRY, "entry_ship": SHIP, "flight_world": WORLD, "titan_pilot": PILOT}
## Resources the scenes use that the editor must leave alone as well.
const RESOURCES := ["res://assets/cutscenes/eve_entry/eve_entry_sky.tres", "res://default_bus_layout.tres"]
const SETTLE_FRAMES := 3
const OPEN_FRAMES := 30
const SCRUB_TIMES := [0.5, 3.5, 6.8, 10.5, 13.0]
const SAVE_AT := 6.0
const TESTS := [
	"test_scrub_moves_the_camera", "test_scrub_turns_the_world", "test_scrub_shows_a_shell",
	"test_scrub_sets_the_overlay", "test_scrub_buffets_the_ship",
	"test_scrub_changes_the_astronaut_pose", "test_scrub_prints_no_error",
	"test_eve_entry_saves_as_committed", "test_entry_ship_saves_as_committed",
	"test_flight_world_saves_as_committed", "test_titan_pilot_saves_as_committed",
	"test_eve_entry_prints_no_error", "test_entry_ship_prints_no_error",
	"test_flight_world_prints_no_error", "test_titan_pilot_prints_no_error", "test_resources_stay_as_committed",
]

var failed := false
var reported := {}
var output := OutputLog.new()


## What Godot prints as errors: what a designer reads in the Output panel.
## Left out: the headless renderer's own errors (it has no textures, so saving a scene cannot draw its thumbnail).
class OutputLog extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if not file.contains("servers/rendering/dummy/"):
			errors.append((code if rationale == "" else "%s: %s" % [code, rationale]).get_slice("\n", 0))

	## What was logged since the last call, then forgotten.
	func take() -> Array[String]:
		var out := errors.duplicate()
		errors.clear()
		return out


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		print("FAIL watchdog  (the test ran for 300 s)")
		quit(1))
	if not Engine.is_editor_hint():
		print("FAIL eve_entry_editor_test  (run it in the editor (--editor), on a copy of the project)")
		quit(1)
		return
	var resources_before := read_all(RESOURCES)
	await editor_ready()
	OS.add_logger(output)
	output.take()
	await test_scrub()
	for name in SCENES:
		await test_saves(name, SCENES[name])
	OS.remove_logger(output)
	var resources_after := read_all(RESOURCES)
	check(resources_after == resources_before, "test_resources_stay_as_committed", "%s: %s" % [RESOURCES,
			"unchanged" if resources_after == resources_before else "changed by the editor"])
	for name in TESTS:
		if not reported.has(name):
			check(false, name, "never reported")
	quit(1 if failed else 0)


## Opens eve_entry.tscn, scrubs "opening" and checks that each kind of component applied. The scene stays scrubbed:
## test_saves saves it so.
func test_scrub() -> void:
	await open(ENTRY)
	var root := EditorInterface.get_edited_scene_root()
	var timeline: AnimationPlayer = root.get_node("Timeline")
	var camera: Camera3D = root.get_node("Camera")
	var world: Node3D = root.get_node("Stage/World")
	var ground: Node3D = world.get_node("Ground")
	var shell: MeshInstance3D = root.get_node("Stage/Ship/Body/Plasma/BowShock/OuterShell")
	var overlay: CanvasLayer = root.get_node("Overlay")
	var black := overlay.find_child("Black", false, false) as Control
	var skeleton: Skeleton3D = root.get_node("Stage/Ship/Body/Pilot/Astronaut/MainCharacter/Skeleton3D")
	var body: Node3D = root.get_node("Stage/Ship/Body")
	var body_rest := body.transform
	var opened := camera.transform
	var camera_moved := true
	var camera_follows := true
	var at_once := true
	var world_ok := true
	var world_detail := ""
	var overlay_ok := black != null
	var overlay_detail := "Black rect found: %s" % [black != null]
	var camera_at := {}
	var ground_at := {}
	var pose_at := {}
	var shell_at := false
	var shell_at_once := false
	timeline.assigned_animation = "opening"
	for t in SCRUB_TIMES:
		timeline.seek(t, true)
		# In the editor a value a track set shows at once, with no frame between (the game applies it on its next pass).
		at_once = at_once and camera.transform.is_equal_approx(camera.call("Shot")) \
				and world.basis.is_equal_approx(world.call("WorldBasis")) \
				and ground.position.is_equal_approx(world.call("GroundPosition"))
		if t == 6.8:
			shell_at_once = shell.visible
		await frames(SETTLE_FRAMES)
		camera_at[t] = camera.transform
		camera_moved = camera_moved and not camera.transform.is_equal_approx(opened)
		var expected: Transform3D = camera.call("Shot")
		camera_follows = camera_follows and camera.transform.is_equal_approx(expected)
		var basis: Basis = world.call("WorldBasis")
		var position: Vector3 = world.call("GroundPosition")
		var here := world.basis.is_equal_approx(basis) and ground.position.is_equal_approx(position)
		world_ok = world_ok and here
		world_detail += " %.1f s: %s;" % [t, "ok" if here else "WorldBasis %s vs %s, GroundPosition %s vs %s" % [
				basis, world.basis, position, ground.position]]
		ground_at[t] = ground.position
		if t == 6.8:
			shell_at = shell.visible
		if black != null:
			var fade: float = overlay.get("Fade")
			var rect_ok := is_equal_approx(black.color.a, fade) and black.visible == (fade > 0.0)
			overlay_ok = overlay_ok and rect_ok
			overlay_detail += "; %.1f s Fade %.3f rect alpha %.3f" % [t, fade, black.color.a]
		pose_at[t] = bone_poses(skeleton)
	# The scene is saved where the last scrub left it: at SAVE_AT the ship buffets, so its Body is off its rest
	# transform, and saving must still write the file as committed (test_saves).
	timeline.seek(SAVE_AT, true)
	await frames(SETTLE_FRAMES)
	var buffeted: bool = not body.transform.is_equal_approx(body_rest)
	check(camera_moved and camera_follows and at_once and camera_at[0.5] != camera_at[13.0],
			"test_scrub_moves_the_camera",
			("transform at 0.5 s %s, at 13.0 s %s; moved from the file's: %s; equals Shot(): %s; "
			+ "camera, world and ground")
			% [camera_at[0.5].origin, camera_at[13.0].origin, camera_moved, camera_follows]
			+ " placed in the seek itself: %s" % [at_once])
	check(world_ok and ground_at[0.5] != ground_at[13.0], "test_scrub_turns_the_world",
			"Ground at 0.5 s %s, at 13.0 s %s;%s" % [ground_at[0.5], ground_at[13.0], world_detail])
	check(shell_at and shell_at_once, "test_scrub_shows_a_shell",
			"BowShock/OuterShell visible at 6.8 s: in the seek itself %s, three frames on %s"
			% [shell_at_once, shell_at])
	check(overlay_ok, "test_scrub_sets_the_overlay", overlay_detail)
	check(buffeted, "test_scrub_buffets_the_ship", "Stage/Ship/Body at %.1f s is %s, its rest transform %s" % [SAVE_AT,
			body.transform, body_rest])
	var differing := 0
	for i in pose_at[0.5].size():
		if not (pose_at[0.5][i] as Transform3D).is_equal_approx(pose_at[3.5][i]):
			differing += 1
	check(differing > 0, "test_scrub_changes_the_astronaut_pose",
			"%d of %d bones differ between 0.5 s (Idle) and 3.5 s (Surprised)" % [differing, pose_at[0.5].size()])
	var errors := output.take()
	check(errors.is_empty(), "test_scrub_prints_no_error", "errors: %s" % [errors.slice(0, 5)])


## Saves the open scene twice (eve_entry.tscn as test_scrub left it, scrubbed; the others opened afresh from their
## files) and compares both saved files with the committed one.
func test_saves(name: String, path: String) -> void:
	if path != ENTRY:
		await open(path)
	# Git keeps these files with LF endings (.gitattributes: eol=lf), as the editor writes them; a Windows checkout
	# that has CRLF is the same file.
	var committed := FileAccess.get_file_as_string(path).replace("\r\n", "\n")
	EditorInterface.save_scene()
	await frames(2)
	var first := FileAccess.get_file_as_string(path)
	EditorInterface.save_scene()
	await frames(2)
	var second := FileAccess.get_file_as_string(path)
	check(committed != "" and first == committed and second == committed, "test_%s_saves_as_committed" % name,
			"%s: %d bytes committed, %d after the first save (%s), %d after the second (%s)"
			% [path, committed.length(), first.length(), first_difference(committed, first), second.length(),
			first_difference(committed, second)])
	var errors := output.take()
	check(errors.is_empty(), "test_%s_prints_no_error" % name, "errors: %s" % [errors.slice(0, 5)])


## Opens a scene afresh from its file and lets the editor run OPEN_FRAMES frames, its scripts started afresh.
func open(path: String) -> void:
	if EditorInterface.get_edited_scene_root() != null:
		EditorInterface.close_scene()
		await frames(5)
	EditorInterface.open_scene_from_path(path)
	await frames(OPEN_FRAMES)


## Every bone's local pose, in bone order.
func bone_poses(skeleton: Skeleton3D) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in skeleton.get_bone_count():
		out.append(skeleton.get_bone_pose(i))
	return out


## The first line where two texts differ, for a report: "same" when they do not.
func first_difference(a: String, b: String) -> String:
	if a == b:
		return "same"
	var lines_a := a.split("\n")
	var lines_b := b.split("\n")
	for k in maxi(lines_a.size(), lines_b.size()):
		var x: String = lines_a[k] if k < lines_a.size() else "<end>"
		var y: String = lines_b[k] if k < lines_b.size() else "<end>"
		if x != y:
			return "line %d: '%s' became '%s'" % [k + 1, x.left(120), y.left(120)]
	return "same"


func editor_ready() -> void:
	await frames(5)
	while EditorInterface.get_resource_filesystem().is_scanning():
		await process_frame
	await frames(5)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func check(ok: bool, name: String, detail: String) -> void:
	print(("PASS  %s  (%s)" if ok else "FAIL  %s  (%s)") % [name, detail])
	reported[name] = true
	failed = failed or not ok


## The files' texts, with the line endings git keeps them with.
func read_all(paths: Array) -> Array[String]:
	var out: Array[String] = []
	for path in paths:
		out.append(FileAccess.get_file_as_string(path).replace("\r\n", "\n"))
	return out
