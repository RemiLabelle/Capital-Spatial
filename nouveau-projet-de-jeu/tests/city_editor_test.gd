extends SceneTree
## neon_city.tscn in the Godot editor: its tool scripts (the crossing's TrafficSignal, the followers' path previews)
## must never change what is saved. It runs the editor itself, which writes its own files: run it on a throwaway copy
## of the project, never on the project:  tests/run_city_editor_test.sh <godot executable>
## Prints one line per check and quits with 1 if one fails.
##
## A scene written by build_scene.py has no unique_id on its nodes and writes some numbers and orders some lines
## otherwise than the editor: the first save in the editor rewrites that, whatever the scripts do. So:
## 1. the first save changes no route node: traffic or people (blocks compared without the editor's bookkeeping: ids,
##    line order);
## 2. nothing in the open scene moves, turns, shows or hides;
## 3. opened again and saved, the scene is saved byte for byte as it was;
## 4. the route scripts change no other node: the same city with every script of scripts/routes/ taken off its node gets
##    the same first save, outside the nodes that carry a route script;
## 5. no follower of the city shows a warning in the editor (a setting mistake, or a node placed off its route's start).

const SCENE := "res://neon_city.tscn"
const BARE := "res://city_without_route_scripts.tscn" # the test writes it into the copy
const ROUTE_SCRIPTS := "res://scripts/routes/"
const SETTLE_FRAMES := 30
var BOOKKEEPING := RegEx.create_from_string(' (unique_id=\\d+|index="\\d+"|parent_id_path=PackedInt32Array\\([^)]*\\))')
var UID := RegEx.create_from_string(' uid="uid://[a-z0-9]+"')
var ATTRIBUTE := RegEx.create_from_string('[a-z_]+=("[^"]*"|[A-Za-z0-9]+\\([^)]*\\)|[^ \\]]+)')
var EXT_ID := RegEx.create_from_string(' id="([^"]+)"')
var EXT_PATH := RegEx.create_from_string(' path="([^"]+)"')
var REF := RegEx.create_from_string('ExtResource\\("([^"]+)"\\)')
var NAME := RegEx.create_from_string(' name="([^"]*)"')
var PARENT := RegEx.create_from_string(' parent="([^"]*)"')
var NODE_PATHS := RegEx.create_from_string(' node_paths=PackedStringArray\\([^)]*\\)')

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
		print("FAIL city_editor_test: run it in the editor (--editor), on a copy of the project")
		quit(1)
		return
	await editor_ready()
	OS.add_logger(output)
	var built := FileAccess.get_file_as_string(SCENE)
	var first := await open_and_save(SCENE, true)
	var routes: Array = (first.changed_blocks as Array).filter(is_route)
	check(first.read and routes.is_empty(), "test_first_save_changes_no_route_node",
			"%s; traffic and people blocks changed: %d%s" % [first.detail, routes.size(), (": " + String(routes[0]).left(300)) if routes else ""])
	check(first.unmoved, "test_nothing_moves_in_the_editor", first.moved)
	var warned := warned_followers()
	check(warned.is_empty(), "test_no_follower_shows_a_warning",
			"%d followers warn%s" % [warned.size(), (": " + "; ".join(warned.slice(0, 5))) if warned else ""])
	var second := await open_and_save(SCENE, false)
	check(second.same_bytes, "test_second_save_is_byte_for_byte_the_first", second.detail)
	var city_errors := output.errors.duplicate()
	FileAccess.open(BARE, FileAccess.WRITE).store_string(without_route_scripts(built))
	EditorInterface.get_resource_filesystem().update_file(BARE)
	await editor_ready()
	var bare := await open_and_save(BARE, false)
	var scripted := scripted_nodes(built)
	var city_heads := heads(first.changed_blocks).filter(func(h: String): return not carries_route_script(h, scripted))
	var bare_heads := heads(bare.changed_blocks).filter(func(h: String): return not carries_route_script(h, scripted))
	check(bare.read and city_heads == bare_heads, "test_route_scripts_change_no_other_node_on_save",
			"blocks changed by the first save, outside the %d nodes with a route script: with the scripts %d, without %d; only with: %s; only without: %s" % [
			scripted.size(), city_heads.size(), bare_heads.size(), city_heads.filter(func(h): return not h in bare_heads).slice(0, 3),
			bare_heads.filter(func(h): return not h in city_heads).slice(0, 3)])
	check(city_errors.is_empty(), "test_opening_the_city_prints_no_error", "errors: %s" % [city_errors.slice(0, 5)])
	OS.remove_logger(output)
	print("city %d bytes as built, %d after the first save, %d blocks changed by it: %s" % [built.length(),
			FileAccess.get_file_as_string(SCENE).length(), first.changed_blocks.size(), heads(first.changed_blocks)])
	quit(1 if failed else 0)


## Opens a scene afresh from its file, lets the editor run SETTLE_FRAMES frames, saves it. What changed, as bytes
## and as blocks. With `watch`: whether any node of the open scene moved, turned, or showed or hid, against the file.
func open_and_save(path: String, watch: bool) -> Dictionary:
	var before := FileAccess.get_file_as_string(path)
	if EditorInterface.get_edited_scene_root() != null:
		EditorInterface.close_scene()   # the next scene is read again from its file, its scripts started afresh
		await frames(5)
	EditorInterface.open_scene_from_path(path)
	await frames(SETTLE_FRAMES)
	var moved := []
	if watch:
		moved = changed_nodes(path)
	EditorInterface.save_scene()
	await frames(2)
	var after := FileAccess.get_file_as_string(path)
	var new_blocks := blocks(after)
	var changed_blocks := blocks(before).filter(func(b): return not b in new_blocks)
	var old_lines := before.split("\n")
	var new_lines := after.split("\n")
	var changed := 0
	for k in maxi(old_lines.size(), new_lines.size()):
		if (old_lines[k] if k < old_lines.size() else "") != (new_lines[k] if k < new_lines.size() else ""):
			changed += 1
	return {"read": before != "" and after != "", "same_bytes": before == after and before != "", "changed_blocks": changed_blocks,
		"unmoved": moved.is_empty(), "moved": "%d nodes differ from the file%s" % [moved.size(), (": " + str(moved.slice(0, 5))) if moved else ""],
		"detail": "%s: %d bytes before, %d after, %d lines differ, %d blocks changed" % [path, before.length(), after.length(),
			changed, changed_blocks.size()]}


## The file cut into its blocks ([header] and its lines), sorted, each without what the editor adds or reorders on
## its own: unique_id, index and parent_id_path in node headers, uid in ext_resource headers, the order of the header's
## attributes and of the lines. An ExtResource is named by its path, not by its id: the ids are numbered in the file's
## order, so a scene with three more resources (the traffic's scripts) has other ids for the same files. The same nodes
## with the same values give the same list.
func blocks(text: String) -> Array:
	var paths := {}
	for line in text.split("\n"):
		if line.begins_with("[ext_resource"):
			paths[EXT_ID.search(line).get_string(1)] = EXT_PATH.search(line).get_string(1)
	var out := []
	var current := PackedStringArray()
	for line in text.split("\n"):
		if line.begins_with("[") and not current.is_empty():
			out.append(block(current, paths))
			current = PackedStringArray()
		if line.strip_edges() != "":
			current.append(line)
	if not current.is_empty():
		out.append(block(current, paths))
	out.sort()
	return out


func block(lines: PackedStringArray, paths: Dictionary) -> String:
	var head := BOOKKEEPING.sub(lines[0], "", true)
	if head.begins_with("[ext_resource"):
		head = EXT_ID.sub(UID.sub(head, "", true), "", true)
	var kind := head.substr(1, head.find(" ") - 1)
	var attributes: Array = ATTRIBUTE.search_all(head.substr(kind.length() + 1)).map(func(m: RegExMatch): return by_path(m.get_string(), paths))
	attributes.sort()
	var rest := Array(lines.slice(1)).map(func(l: String): return by_path(l, paths))
	rest.sort()
	return "\n".join(["[%s %s]" % [kind, " ".join(attributes)]] + rest)


## Text with each ExtResource("id") written ExtResource("path").
func by_path(text: String, paths: Dictionary) -> String:
	var out := text
	for m in REF.search_all(text):
		out = out.replace(m.get_string(), 'ExtResource("%s")' % paths.get(m.get_string(1), m.get_string(1)))
	return out


## The header of a block: what the reports print.
func heads(list: Array) -> Array:
	return list.map(func(b: String): return b.get_slice("\n", 0)).filter(func(h: String): return not h.begins_with("[gd_scene"))


## The scene as built, with every route script taken off its node (the nodes and their values stay), without a uid
## (the city has it). A node that loses its script loses the script's node_paths too: no node has them without it.
func without_route_scripts(text: String) -> String:
	var script_lines := []
	for line in text.split("\n"):
		if line.begins_with("[ext_resource") and EXT_PATH.search(line).get_string(1).begins_with(ROUTE_SCRIPTS):
			script_lines.append('script = ExtResource("%s")' % EXT_ID.search(line).get_string(1))
	var lines := []
	var head := 0
	for line in text.split("\n"):
		if line.begins_with("["):
			head = lines.size()
		if line in script_lines:
			lines[head] = NODE_PATHS.sub(lines[head], "")
		else:
			lines.append(line)
	lines[0] = UID.sub(lines[0], "")
	return "\n".join(lines)


## "parent/name" of every node that carries a route script.
func scripted_nodes(text: String) -> Array:
	return blocks(text).filter(func(b: String): return b.contains('ExtResource("%s' % ROUTE_SCRIPTS)) \
			.map(func(b: String): return node_key(b.get_slice("\n", 0)))


## The header of a node that carries a route script, or of the ext_resource of a route script.
func carries_route_script(head: String, scripted: Array) -> bool:
	return head.contains('path="%s' % ROUTE_SCRIPTS) or (head.begins_with("[node") and node_key(head) in scripted)


func node_key(head: String) -> String:
	var parent := PARENT.search(head)
	return "%s/%s" % [parent.get_string(1) if parent else "", NAME.search(head).get_string(1)]


## Blocks the traffic and the people add or decorate: the routes and their checkpoints, the crossing signal, the
## followers (vehicles and people).
func is_route(b: String) -> bool:
	var head := b.get_slice("\n", 0)
	return head.contains('name="Routes"') or head.contains('parent="Routes') or head.contains('name="CrossingSignal"') \
			or head.contains('name="People"') or b.contains("VehicleRoute") or b.contains("NpcRoute") \
			or b.contains("StopLine") or b.contains("TrafficSignal")


## The followers of the open scene with a warning, each with its first one.
func warned_followers() -> Array:
	var out := []
	for node in EditorInterface.get_edited_scene_root().find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script and script.resource_path.begins_with(ROUTE_SCRIPTS) and node.has_method("_get_configuration_warnings"):
			var said: PackedStringArray = node._get_configuration_warnings()
			if not said.is_empty():
				out.append("%s: %s" % [node.name, said[0]])
	return out


## Nodes of the edited scene whose transform or visibility is not what the file says.
func changed_nodes(path: String) -> Array:
	var state := (load(path) as PackedScene).get_state()
	var scene := EditorInterface.get_edited_scene_root()
	var out := []
	for i in state.get_node_count():
		var node := scene.get_node_or_null(state.get_node_path(i))
		if node == null:
			continue
		for k in state.get_node_property_count(i):
			var property := state.get_node_property_name(i, k)
			if property in [&"transform", &"visible"]:
				var saved: Variant = state.get_node_property_value(i, k)
				var now: Variant = node.get(property)
				if not (now == saved or (now is Transform3D and (now as Transform3D).is_equal_approx(saved))):
					out.append("%s.%s" % [state.get_node_path(i), property])
	return out


func editor_ready() -> void:
	await frames(5)
	while EditorInterface.get_resource_filesystem().is_scanning():
		await process_frame
	await frames(5)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func check(ok: bool, name: String, detail: String) -> void:
	print(("PASS %s  (%s)" if ok else "FAIL %s: %s") % [name, detail])
	failed = failed or not ok
