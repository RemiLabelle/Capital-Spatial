extends "res://tests/cutscene_harness.gd"
## Tests of LevelCue (scripts/cutscenes) and LevelSwitcher (scripts/game) on two stub levels built in code, each a
## Node3D with a WorldEnvironment and a DirectionalLight3D.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/level_switch_test.gd
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const CUE := "res://scripts/cutscenes/LevelCue.cs"
const SWITCHER := "res://scripts/game/LevelSwitcher.cs"
const TESTS := [
	"test_cue_emits_once_per_request",
	"test_prepare_shows_first_only",
	"test_show_swaps",
	"test_show_current_is_a_no_op",
	"test_show_unknown_logs_an_error_and_keeps_current",
]
# Frames a freed level may take to leave: QueueFree acts at the end of the frame.
const FREE_WITHIN := 3

var switcher: Node3D
var levels_made := {}


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	await run(test_cue_emits_once_per_request)
	await run(test_prepare_shows_first_only)
	await run(test_show_swaps)
	await run(test_show_current_is_a_no_op)
	await run(test_show_unknown_logs_an_error_and_keeps_current)
	finish(TESTS)


func test_cue_emits_once_per_request() -> void:
	var cue: Node = load(CUE).new()
	var requested := []
	cue.connect("Requested", func(level: StringName) -> void: requested.append(level))
	cue.Request(&"b")
	var after_one := requested.duplicate()
	cue.Request(&"a")
	check(after_one == [&"b"] and requested == [&"b", &"a"], "test_cue_emits_once_per_request",
		"after one request %s, after two %s" % [after_one, requested])
	cue.free()


func test_prepare_shows_first_only() -> void:
	set_up_switcher()
	var before := count_in_tree(WorldEnvironment)
	switcher.Prepare()
	check(before == 0 and switcher.Current == &"a" and count_in_tree(WorldEnvironment) == 1
		and count_in_tree(DirectionalLight3D) == 1 and in_tree(&"a") and not in_tree(&"b"),
		"test_prepare_shows_first_only", "WorldEnvironments before %d, after %d; current %s; a in tree %s, b in tree %s"
		% [before, count_in_tree(WorldEnvironment), switcher.Current, in_tree(&"a"), in_tree(&"b")])
	tear_down_switcher()


func test_show_swaps() -> void:
	set_up_switcher()
	switcher.Prepare()
	var old_level: Node = levels_made[&"a"]
	switcher.Show(&"b")
	var waited := 0
	while is_instance_valid(old_level) and waited < FREE_WITHIN:
		await process_frame
		waited += 1
	check(switcher.Current == &"b" and count_in_tree(WorldEnvironment) == 1 and count_in_tree(DirectionalLight3D) == 1
		and in_tree(&"b") and not is_instance_valid(old_level), "test_show_swaps",
		"current %s; %d WorldEnvironments, %d suns; b in tree %s; a freed after %d frames: %s"
		% [switcher.Current, count_in_tree(WorldEnvironment), count_in_tree(DirectionalLight3D), in_tree(&"b"),
			waited, not is_instance_valid(old_level)])
	tear_down_switcher()


func test_show_current_is_a_no_op() -> void:
	set_up_switcher()
	switcher.Prepare()
	var shown: Node = levels_made[&"a"]
	switcher.Show(&"a")
	await process_frame
	check(switcher.Current == &"a" and is_instance_valid(shown) and shown.is_inside_tree()
		and count_in_tree(WorldEnvironment) == 1, "test_show_current_is_a_no_op",
		"current %s; level a still alive in the tree %s; %d WorldEnvironments"
		% [switcher.Current, is_instance_valid(shown) and shown.is_inside_tree(), count_in_tree(WorldEnvironment)])
	tear_down_switcher()


## The harness has no way to expect an error, so the test takes what the engine logged itself: Show must log it
## (GD.PushError), and a take() that finds nothing fails the test.
func test_show_unknown_logs_an_error_and_keeps_current() -> void:
	set_up_switcher()
	switcher.Prepare()
	logged.take() # what logged before this call is not its
	switcher.Show(&"nowhere")
	var error_logged := not logged.take().is_empty()
	await process_frame
	check(error_logged and switcher.Current == &"a" and count_in_tree(WorldEnvironment) == 1 and in_tree(&"a"),
		"test_show_unknown_logs_an_error_and_keeps_current",
		"error logged %s; current %s; %d WorldEnvironments" % [error_logged, switcher.Current,
			count_in_tree(WorldEnvironment)])
	tear_down_switcher()


## A switcher in the tree with the stub levels "a" (first) and "b", not prepared. Each level root carries its name as
## meta "level"; levels_made collects the ones the switcher adds to itself, which in_tree() looks up.
func set_up_switcher() -> void:
	var levels: Dictionary[StringName, PackedScene] = {}
	for level in [&"a", &"b"]:
		var packed := PackedScene.new()
		var model := make_level(level)
		packed.pack(model)
		model.free()
		levels[level] = packed
	switcher = load(SWITCHER).new()
	switcher.Levels = levels
	switcher.First = &"a"
	root.add_child(switcher)
	levels_made = {}
	switcher.child_entered_tree.connect(func(node: Node) -> void: levels_made[node.get_meta("level")] = node)


func tear_down_switcher() -> void:
	switcher.free()
	for level in levels_made.values():
		if is_instance_valid(level):
			level.free()
	levels_made = {}


func make_level(level: StringName) -> Node3D:
	var node := Node3D.new()
	node.name = level
	node.set_meta("level", level)
	var environment := WorldEnvironment.new()
	environment.name = "Environment"
	node.add_child(environment)
	environment.owner = node
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	node.add_child(sun)
	sun.owner = node
	return node


func in_tree(level: StringName) -> bool:
	return levels_made.has(level) and is_instance_valid(levels_made[level]) and levels_made[level].is_inside_tree()


func count_in_tree(type: Variant, from: Node = null) -> int:
	var node := from if from != null else root
	var count := 1 if is_instance_of(node, type) else 0
	for child in node.get_children():
		count += count_in_tree(type, child)
	return count
