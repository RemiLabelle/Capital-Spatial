extends SceneTree
## Tests of tools/fit_rock_rooms.gd, which gives each rock of the belt its room again:
## godot --path . --resolution 64x64 -s tests/fit_rock_rooms_test.gd
## It needs a window, like the tool, and takes about a minute. Quits with 1 if a test fails.

const BELT := preload("res://assets/space/belt/asteroid_belt.tscn")
const BELT_PATH := "res://assets/space/belt/asteroid_belt.tscn"
const RockRoom := preload("res://tests/rock_room.gd")
const FitRockRooms := preload("res://tools/fit_rock_rooms.gd")
const STRIDE := 20 # floats per rock in a MultiMesh buffer: 12 for its place, 4 for its colour, 4 for its custom data
const ALPHA := 15 # where the alpha of a rock's colour sits among them

var failed := false


func _initialize() -> void:
	var scene := FileAccess.get_file_as_string(BELT_PATH)
	test_writing_rooms_changes_only_the_alphas(scene)
	test_a_scene_the_rooms_do_not_fit_is_left_alone(scene)
	var belt := await still_belt()
	test_fitting_from_nothing_gives_the_rooms_in_the_scene(belt, scene)
	belt.free()
	belt = await still_belt()
	test_rocks_that_meet_standing_still_are_reported(belt)
	belt.free()
	quit(1 if failed else 0)


## Run on the belt as it is today, the tool gives every rock the room it already has, wherever it
## starts from: the scene file comes out the same, byte for byte. So this test also fails after a change to
## bob_metres, lean_degrees or the rocks, until the tool has been run.
func test_fitting_from_nothing_gives_the_rooms_in_the_scene(belt: Node3D, scene: String) -> void:
	var model := RockRoom.new(belt)
	var stored: Array[float] = []
	for rock in model.rocks:
		stored.append(rock.room)
		rock.room = 0.0
	var stuck := model.fit()
	var other_rooms := 0
	for i in model.rocks.size():
		other_rooms += int(absf(model.rocks[i].room - stored[i]) > 0.001)
	var written := FitRockRooms.rooms_written_into(scene, model.rooms_by_multimesh())
	var changed := 0
	var lines := scene.split("\n")
	var new_lines := written.split("\n")
	for n in mini(lines.size(), new_lines.size()):
		changed += int(lines[n] != new_lines[n])
	var detail := "%d pairs meet standing still; %d of %d rocks get another room than the scene's; %d of %d lines of the scene change" % [
			stuck.size(), other_rooms, stored.size(), changed, lines.size()]
	if other_rooms > 0:
		detail += ". After a change to bob_metres, lean_degrees or the rocks, run tools/fit_rock_rooms.gd"
	check(stuck.is_empty() and other_rooms == 0 and written == scene, "test_fitting_from_nothing_gives_the_rooms_in_the_scene", detail)


## Two rocks put in the same place meet even standing still: no room parts them, and the tool names them.
func test_rocks_that_meet_standing_still_are_reported(belt: Node3D) -> void:
	for sector in belt.get_node("Rocks").get_children():
		if sector.name != "Sector01":
			sector.free() # one sector is enough, and fitting it is quick
	var pair := ""
	for drawn: MultiMeshInstance3D in belt.get_node("Rocks/Sector01").get_children():
		var rocks := drawn.multimesh
		if rocks.get_instance_custom_data(0).a != 0.0 and rocks.get_instance_custom_data(1).a != 0.0:
			drawn.multimesh = rocks.duplicate() # the belt scene's own MultiMesh stays as it is
			drawn.multimesh.set_instance_transform(1, rocks.get_instance_transform(0))
			pair = "Sector01/%s#0 and Sector01/%s#1" % [drawn.name, drawn.name]
			break
	var stuck := RockRoom.new(belt).fit()
	check(pair != "" and stuck == [pair], "test_rocks_that_meet_standing_still_are_reported",
			"rocks put together: %s; reported: %s" % [pair, stuck])


## Writing a room of 0.5 for every rock changes the alpha of every rock's colour in the scene file,
## and nothing else: no other number, no other line.
func test_writing_rooms_changes_only_the_alphas(scene: String) -> void:
	var rooms := {}
	var current := ""
	for line in scene.split("\n"):
		if line.begins_with("[sub_resource type=\"MultiMesh\""):
			current = line.get_slice("id=\"", 1).get_slice("\"", 0)
		elif line.begins_with("instance_count = ") and current != "":
			var share: Array[float] = []
			share.resize(line.get_slice(" = ", 1).to_int())
			share.fill(0.5)
			rooms[current] = share
	var written := FitRockRooms.rooms_written_into(scene, rooms)
	var lines := scene.split("\n")
	var new_lines := written.split("\n")
	var alphas := 0
	var other_changes := absi(lines.size() - new_lines.size())
	for n in mini(lines.size(), new_lines.size()):
		var values := lines[n].split(", ")
		var new_values := new_lines[n].split(", ")
		if not lines[n].begins_with("buffer = PackedFloat32Array(") or values.size() != new_values.size():
			other_changes += int(lines[n] != new_lines[n])
			continue
		for i in values.size():
			if i % STRIDE == ALPHA:
				alphas += int(new_values[i] == "0.5")
			else:
				other_changes += int(values[i] != new_values[i])
	var rocks := 0
	for share in rooms.values():
		rocks += share.size()
	check(rocks > 2000 and alphas == rocks and other_changes == 0, "test_writing_rooms_changes_only_the_alphas",
			"%d of %d rocks get the room 0.5; %d other numbers or lines change" % [alphas, rocks, other_changes])


## Rooms for a MultiMesh the scene does not have, or for fewer rocks than its buffer holds (Sector01_Boulder
## holds 7), are not written at all: the tool writes nothing rather than some of the rooms.
func test_a_scene_the_rooms_do_not_fit_is_left_alone(scene: String) -> void:
	var missing := FitRockRooms.rooms_written_into(scene, {"Sector99_Boulder": [1.0]})
	var too_few := FitRockRooms.rooms_written_into(scene, {"Sector01_Boulder": [0.5, 0.5, 0.5]})
	check(missing == "" and too_few == "", "test_a_scene_the_rooms_do_not_fit_is_left_alone",
			"for a missing MultiMesh it writes %d characters, for too few rocks %d" % [missing.length(), too_few.length()])


## The belt in the tree, standing still, with its colliders in the physics space.
func still_belt() -> Node3D:
	var belt: Node3D = BELT.instantiate()
	belt.set_script(null)
	root.add_child(belt)
	await physics_frame
	await physics_frame
	return belt


func check(ok: bool, test: String, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", test, detail])
	failed = failed or not ok
