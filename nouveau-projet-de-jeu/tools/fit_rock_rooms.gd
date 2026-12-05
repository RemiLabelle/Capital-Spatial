extends SceneTree
## Gives each rock of the asteroid belt its room again, and writes the rooms into the belt scene:
## godot --path . --resolution 64x64 -s tools/fit_rock_rooms.gd
## Run it after changing bob_metres or lean_degrees in asteroid_rock_material.tres, or where the rocks are.
## With more motion, tests/belt_test.gd fails until then; with less, crowded rocks move less than they could.
## Either way tests/fit_rock_rooms_test.gd fails until then: it checks that the scene holds this tool's rooms.
## It needs a window, like the tests, and takes about a minute.
## Only the alpha of each rock's colour changes in asteroid_belt.tscn (its room, see tests/rock_room.gd).
## Close that scene in the editor first: the editor could save its old rooms over the new ones.
## Writes nothing and quits with 1 if two rocks meet even standing still: move one of them, then run it again.

const RockRoom := preload("res://tests/rock_room.gd")
const BELT_PATH := "res://assets/space/belt/asteroid_belt.tscn"
const BUFFER := "buffer = PackedFloat32Array("
const STRIDE := 20 # floats per rock in a MultiMesh buffer: 12 for its place, 4 for its colour, 4 for its custom data
const ALPHA := 15 # where the alpha of a rock's colour sits among them


func _initialize() -> void:
	var belt: Node3D = load(BELT_PATH).instantiate()
	belt.set_script(null) # it stays where it is, and its colliders stay in the physics space
	root.add_child(belt)
	await physics_frame
	await physics_frame
	var model := RockRoom.new(belt)
	var before := {}
	for rock in model.rocks:
		before[rock.name] = rock.room
	var stuck := model.fit()
	if not stuck.is_empty():
		printerr("Nothing written: these rocks meet even standing still: ", ", ".join(stuck))
		quit(1)
		return
	var scene := FileAccess.get_file_as_string(BELT_PATH)
	var written := rooms_written_into(scene, model.rooms_by_multimesh())
	if written == "":
		printerr("Nothing written: asteroid_belt.tscn does not hold its rocks the way this tool expects (a MultiMesh",
				" without its buffer, or not ", STRIDE, " numbers per rock: use_colors and use_custom_data must be on).")
		quit(1)
		return
	var changed := 0
	var whole := 0
	for rock in model.rocks:
		changed += int(absf(rock.room - before[rock.name]) > 0.001)
		whole += int(rock.room >= 1.0)
	if written != scene:
		var file := FileAccess.open(BELT_PATH, FileAccess.WRITE)
		file.store_string(written)
		file.close()
	print("%d of %d rocks keep all their motion; %d rooms changed" % [whole, model.rocks.size(), changed])
	belt.free()
	quit(0)


## The belt scene's text with the given rooms as the alpha of each rock's colour, and nothing else
## changed. rooms = {MultiMesh sub-resource id: [room of rock 0, 1, ...]}.
## Returns "" if a MultiMesh is not in the scene, or its buffer does not hold that many rocks.
static func rooms_written_into(scene: String, rooms: Dictionary) -> String:
	var lines := scene.split("\n")
	var multimesh := ""
	var written := {}
	for n in lines.size():
		var line := lines[n]
		if line.begins_with("["):
			multimesh = line.get_slice("id=\"", 1).get_slice("\"", 0) if line.begins_with("[sub_resource type=\"MultiMesh\"") else ""
		elif rooms.has(multimesh) and line.begins_with(BUFFER) and line.ends_with(")"):
			var values := line.trim_prefix(BUFFER).trim_suffix(")").split(", ")
			var share: Array = rooms[multimesh]
			if values.size() != share.size() * STRIDE:
				return ""
			for i in share.size():
				values[STRIDE * i + ALPHA] = _written(share[i])
			lines[n] = BUFFER + ", ".join(values) + ")"
			written[multimesh] = true
	for id in rooms:
		if not written.has(id):
			return ""
	return "\n".join(lines)


## A room as Godot writes it in a scene: 0.15, 0.4, 1, 0.
static func _written(room: float) -> String:
	return ("%.2f" % room).rstrip("0").rstrip(".")
