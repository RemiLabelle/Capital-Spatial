extends "res://tests/cutscene_harness.gd"
## Tests of the course's managers as the game's autoloads (scripts/audio, scripts/game): the buses, the music player
## and the effect pool, the game state and the camera handover. Then the cutscene controller (scripts/cutscenes) on
## a stub cutscene built in code: its run, its trigger, the skip and being freed. Last the real Eve entry scene
## (assets/cutscenes/eve_entry/eve_entry.tscn) in a stub host: inert until played, a whole run, a long frame, a skip.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/game_flow_test.gd
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const AUDIO_CUE := "res://scripts/audio/AudioCue.cs"
const CONTROLLER := "res://scripts/cutscenes/CutsceneController.cs"
const WARMUP := "res://scripts/cutscenes/CutsceneWarmup.cs"
const PROBE := "res://tests/CutsceneProbe.cs"
const EVE_ENTRY := "res://assets/cutscenes/eve_entry/eve_entry.tscn"
const PREVIEW := "res://assets/cutscenes/eve_entry/eve_entry_preview.tscn"
const EVE_LAND := "res://assets/surface/eve_land.tscn"
const SPACE_ENVIRONMENT := "res://assets/space/sky/space_environment.tres"
const TESTS := [
	"test_autoloads_exist_in_order",
	"test_buses",
	"test_music_player_on_music_bus",
	"test_set_state_raises_once",
	"test_camera_handover",
	"test_freed_gameplay_camera_is_ignored",
	"test_pool_uses_free_players_then_recycles_round_robin",
	"test_pool_ignores_null",
	"test_pool_levels",
	"test_play_opening_flow",
	"test_start_effect_plays_through_the_pool",
	"test_trigger_plays_once_for_layer_one",
	"test_two_bodies_on_one_frame_play_once",
	"test_trigger_ignores_other_layers",
	"test_trigger_ignores_bodies_during_cutscene",
	"test_skip_gives_the_same_ending",
	"test_skip_on_the_first_frame",
	"test_skip_twice_ends_once",
	"test_skip_outside_a_run_does_nothing",
	"test_freed_mid_run_returns_to_gameplay",
	"test_freed_before_playing_changes_nothing",
	"test_warmup_restores",
	"test_freed_on_the_warmup_frame",
	"test_trigger_waits_for_the_warmup",
	"test_warmup_without_a_camera_faces_the_host_camera",
	"test_warmup_with_the_host_camera_straight_above",
	"test_warmup_survives_the_stage_freed_alone",
	"test_preview_without_a_stage_plays",
	"test_preview_covers_the_warmup",
	"test_inert_until_played",
	"test_full_run_hands_back",
	"test_a_long_frame_ends_once",
	"test_skip_the_real_scene",
	"test_second_land_unchanged",
]
# GameState's values, as GDScript passes and reads them.
const GAMEPLAY := 0
const CUTSCENE := 1
const POOL_SIZE := 8 # AudioManager's EffectPoolSize
const MIX_RATE := 44100
# The levelled cue of test_pool_levels.
const CUE_DB := -8.0
const CUE_PITCH_VARIATION := 0.15
# The stub cutscene (make_stub()): its opening's length and keys in seconds, where its camera stands, its trigger's
# and the bodies' radii in metres, the bodies' physics layers as bits, and where the bodies wait outside the trigger.
const FPS := 60 # --fixed-fps
const OPENING_LENGTH := 0.5
const START_EFFECT_AT := 0.1
const SFX_AT := 0.2
const CAMERA_AT := Vector3(3, 4, 5)
const TRIGGER_RADIUS := 2.0
const BODY_RADIUS := 0.5
const LAYER_1 := 1
const LAYER_2 := 2
const FAR := Vector3(100, 0, 0)
# The real scene: how long a whole run is played, in seconds (its opening's 15.2 and a frame to end in); where the
# played-run check of the camera starts, how many frames it reads and how far the camera may be off its keyed shot;
# the long frame's length; when the skip is pressed and how many frames are watched after it.
const RUN_SECONDS := 15.3
const CAMERA_CHECK_FROM := 4.0
const CAMERA_CHECK_FRAMES := 30
const TRANSFORM_TOLERANCE := 1e-5
const LONG_FRAME := 2.0
const SKIP_AT := 5.0
const SKIP_WATCH_FRAMES := 30
# The warm-up's quads: their side in metres.
const QUAD_SIDE := 0.01
# The stub's ending once its opening has played to the end, as ending() reads it.
const WATCHED_ENDING := {
	"state": GAMEPLAY,
	"done": true,
	"error": "",
	"transitions": ["Gameplay>Cutscene", "Cutscene>Gameplay"],
	"gameplay camera current": true,
	"Finished": 1,
	"Marker visible": false,
}

# The current controller test's stub cutscene and what surrounds it (set_up_stub()): the registered gameplay camera,
# the probe watching the game state, and one entry per Finished the stub emitted. The real scene's tests (set_up_real())
# use the same camera, probe and finished, with the host the scene sits in, its sun, the scene and the host as it was.
var stub: Node3D
var host: Node3D
var sun: DirectionalLight3D
var real: Node3D
var host_before: Dictionary
var gameplay_camera: Camera3D
var probe
var finished := []


func _initialize() -> void:
	begin()
	await process_frame # the autoloads are ready only from here
	await run(test_autoloads_exist_in_order)
	await run(test_buses)
	await run(test_music_player_on_music_bus)
	await run(test_set_state_raises_once)
	await run(test_camera_handover)
	await run(test_freed_gameplay_camera_is_ignored)
	await run(test_pool_uses_free_players_then_recycles_round_robin)
	await run(test_pool_ignores_null)
	await run(test_pool_levels)
	await run(test_play_opening_flow)
	await run(test_start_effect_plays_through_the_pool)
	await run(test_trigger_plays_once_for_layer_one)
	await run(test_two_bodies_on_one_frame_play_once)
	await run(test_trigger_ignores_other_layers)
	await run(test_trigger_ignores_bodies_during_cutscene)
	await run(test_skip_gives_the_same_ending)
	await run(test_skip_on_the_first_frame)
	await run(test_skip_twice_ends_once)
	await run(test_skip_outside_a_run_does_nothing)
	await run(test_freed_mid_run_returns_to_gameplay)
	await run(test_freed_before_playing_changes_nothing)
	await run(test_warmup_restores)
	await run(test_freed_on_the_warmup_frame)
	await run(test_trigger_waits_for_the_warmup)
	await run(test_warmup_without_a_camera_faces_the_host_camera)
	await run(test_warmup_with_the_host_camera_straight_above)
	await run(test_warmup_survives_the_stage_freed_alone)
	await run(test_preview_without_a_stage_plays)
	await run(test_preview_covers_the_warmup)
	await run(test_inert_until_played)
	await run(test_full_run_hands_back)
	await run(test_a_long_frame_ends_once)
	await run(test_skip_the_real_scene)
	await run(test_second_land_unchanged)
	finish(TESTS)


func test_autoloads_exist_in_order() -> void:
	var indices := []
	for autoload in ["AudioManager", "GameManager", "CameraManager"]:
		var node := root.get_node_or_null(autoload)
		indices.append(-1 if node == null else node.get_index())
	check(not indices.has(-1) and indices[0] < indices[1] and indices[1] < indices[2],
		"test_autoloads_exist_in_order", "indices under root %s" % [indices])


func test_buses() -> void:
	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")
	var found := music >= 0 and sfx >= 0
	var routed := found and AudioServer.get_bus_send(music) == &"Master" and AudioServer.get_bus_send(sfx) == &"Master"
	var levels := found and AudioServer.get_bus_volume_db(music) == 0.0 and AudioServer.get_bus_volume_db(sfx) == 1.0
	var effect = AudioServer.get_bus_effect(0, 0) if AudioServer.get_bus_effect_count(0) > 0 else null
	var limited: bool = effect is AudioEffectHardLimiter and effect.ceiling_db == -1.5
	check(found and routed and levels and limited, "test_buses",
		"Music %d, SFX %d, both to Master %s, 0 and +1 dB %s, Master's limiter at -1.5 dB %s"
		% [music, sfx, routed, levels, limited])


func test_music_player_on_music_bus() -> void:
	var player := root.get_node_or_null("AudioManager/MusicPlayer") as AudioStreamPlayer
	check(player != null and player.bus == &"Music", "test_music_player_on_music_bus",
		"bus %s" % (player.bus if player != null else "none"))


func test_set_state_raises_once() -> void:
	var game = root.get_node("GameManager")
	var probe = load(PROBE).new()
	probe.Watch()
	game.SetState(CUTSCENE)
	game.SetState(CUTSCENE)
	game.SetState(GAMEPLAY)
	probe.Unwatch()
	var transitions: Array = probe.Transitions
	var state: int = game.State
	check(transitions == ["Gameplay>Cutscene", "Cutscene>Gameplay"] and state == GAMEPLAY and game.IsGameplay,
		"test_set_state_raises_once", "transitions %s, state %d" % [transitions, state])


func test_camera_handover() -> void:
	var game = root.get_node("GameManager")
	var cameras = root.get_node("CameraManager")
	var gameplay := Camera3D.new()
	var cutscene := Camera3D.new()
	root.add_child(gameplay)
	root.add_child(cutscene)
	gameplay.make_current()
	cameras.RegisterGameplayCamera(gameplay)
	cameras.Activate(cutscene)
	var handed_over := cutscene.current
	game.SetState(CUTSCENE)
	game.SetState(GAMEPLAY)
	var handed_back := gameplay.current
	check(handed_over and handed_back, "test_camera_handover",
		"cutscene camera current %s, then gameplay camera current %s" % [handed_over, handed_back])
	gameplay.free()
	cutscene.free()


func test_freed_gameplay_camera_is_ignored() -> void:
	var game = root.get_node("GameManager")
	var cameras = root.get_node("CameraManager")
	var gameplay := Camera3D.new()
	var cutscene := Camera3D.new()
	root.add_child(gameplay)
	root.add_child(cutscene)
	gameplay.make_current()
	cameras.RegisterGameplayCamera(gameplay)
	gameplay.free()
	cameras.Activate(cutscene)
	game.SetState(CUTSCENE)
	game.SetState(GAMEPLAY)
	check(cutscene.current, "test_freed_gameplay_camera_is_ignored", "cutscene camera still current")
	cutscene.free()


## The first test to play an effect: the pool's next index is still 0, so its first recycle is player 1.
func test_pool_uses_free_players_then_recycles_round_robin() -> void:
	var audio = root.get_node("AudioManager")
	var players := effect_players()
	stop(players)
	var cue = new_cue(one_second_of_silence())
	for x in POOL_SIZE:
		audio.PlayEffect(cue, Vector3(x, 0, 0))
	var first := xs_of_playing(players)
	audio.PlayEffect(cue, Vector3(8, 0, 0))
	audio.PlayEffect(cue, Vector3(9, 0, 0))
	var recycled := xs_of_playing(players)
	check(players.size() == POOL_SIZE and first == [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
		and recycled == [0.0, 8.0, 9.0, 3.0, 4.0, 5.0, 6.0, 7.0],
		"test_pool_uses_free_players_then_recycles_round_robin",
		"%d players; x of each playing player after 8 plays %s, after 10 %s" % [players.size(), first, recycled])
	stop(players)


## All eight busy, so that taking or stopping a player for nothing would show too.
func test_pool_ignores_null() -> void:
	var audio = root.get_node("AudioManager")
	var players := effect_players()
	stop(players)
	var cue = new_cue(one_second_of_silence())
	for x in POOL_SIZE:
		audio.PlayEffect(cue, Vector3(x, 0, 0))
	var before := players.map(state_of)
	var xs_before := xs_of_playing(players)
	audio.PlayEffect(null, Vector3(-5, 0, 0))
	audio.PlayEffect(new_cue(null), Vector3(-5, 0, 0))
	check(players.map(state_of) == before, "test_pool_ignores_null",
		"x of each playing player before %s, after %s" % [xs_before, xs_of_playing(players)])
	stop(players)


func test_pool_levels() -> void:
	var audio = root.get_node("AudioManager")
	var players := effect_players()
	stop(players)
	var cue = new_cue(one_second_of_silence(), CUE_DB, CUE_PITCH_VARIATION)
	var wrong := []
	var pitches := []
	for i in 50:
		audio.PlayEffect(cue, Vector3(i, 0, 0))
		var used := players.filter(func(player: AudioStreamPlayer3D) -> bool: return player.global_position.x == i)
		if used.size() != 1 or not at_cue_levels(used[0]):
			wrong.append(i)
		else:
			pitches.append(used[0].pitch_scale)
	var varied: bool = not pitches.is_empty() and pitches.max() > pitches.min()
	check(wrong.is_empty() and varied, "test_pool_levels", "plays off the cue's levels %s; pitch %s to %s (varied %s)"
		% [wrong, pitches.min(), pitches.max(), varied])
	stop(players)


func test_play_opening_flow() -> void:
	set_up_stub()
	probe.Play(stub)
	await process_frame
	var state: int = game().State
	var camera_current := camera().current
	await seconds(0.6)
	var end := ending()
	check(state == CUTSCENE and camera_current and end == WATCHED_ENDING, "test_play_opening_flow",
		"on the next frame state %d and the stub's camera current %s; ending %s" % [state, camera_current, end])
	tear_down_stub()


func test_start_effect_plays_through_the_pool() -> void:
	set_up_stub()
	var stream: AudioStream = stub.get("_startEffect").Stream
	probe.Play(stub)
	await seconds(0.15)
	var at_camera := effect_players().filter(func(player: AudioStreamPlayer3D) -> bool:
		return player.playing and player.stream == stream \
			and player.global_position.is_equal_approx(camera().global_position))
	var xs := xs_of_playing(effect_players())
	await seconds(OPENING_LENGTH)
	check(at_camera.size() == 1, "test_start_effect_plays_through_the_pool",
		"%d players play the cue at the stub's camera %s; x of each playing player %s"
		% [at_camera.size(), camera().global_position, xs])
	tear_down_stub()


## It enters, leaves, the run ends, and it comes back: the trigger has played its one run.
func test_trigger_plays_once_for_layer_one() -> void:
	set_up_stub()
	var body := add_body(LAYER_1)
	await move([body], Vector3.ZERO)
	var on_entering: int = game().State
	await move([body], FAR)
	await seconds(0.6)
	var after_the_run: int = game().State
	await move([body], Vector3.ZERO)
	await seconds(0.1)
	var transitions: Array = probe.Transitions
	check(on_entering == CUTSCENE and after_the_run == GAMEPLAY and transitions.size() == 2 and finished.size() == 1,
		"test_trigger_plays_once_for_layer_one", "state on entering %d, after the run %d; transitions %s; %d Finished"
		% [on_entering, after_the_run, transitions, finished.size()])
	body.free()
	tear_down_stub()


func test_two_bodies_on_one_frame_play_once() -> void:
	set_up_stub()
	var bodies := [add_body(LAYER_1), add_body(LAYER_1)]
	await move(bodies, Vector3.ZERO)
	var on_entering: Array = probe.Transitions.duplicate()
	await seconds(0.6)
	var transitions: Array = probe.Transitions
	check(on_entering == ["Gameplay>Cutscene"] and transitions.size() == 2 and finished.size() == 1,
		"test_two_bodies_on_one_frame_play_once", "transitions on entering %s, after the run %s; %d Finished"
		% [on_entering, transitions, finished.size()])
	for body: CharacterBody3D in bodies:
		body.free()
	tear_down_stub()


func test_trigger_ignores_other_layers() -> void:
	set_up_stub()
	var body := add_body(LAYER_2)
	await move([body], Vector3.ZERO)
	await seconds(0.1)
	var state: int = game().State
	var playing := timeline().is_playing()
	check(state == GAMEPLAY and not playing, "test_trigger_ignores_other_layers",
		"a body on layer 2 inside: state %d, timeline playing %s" % [state, playing])
	body.free()
	tear_down_stub()


func test_trigger_ignores_bodies_during_cutscene() -> void:
	# The control: the same body, entering in Gameplay, starts the run.
	set_up_stub()
	var seen := add_body(LAYER_1)
	await move([seen], Vector3.ZERO)
	var seen_playing := timeline().is_playing()
	seen.free()
	tear_down_stub()
	set_up_stub()
	game().SetState(CUTSCENE)
	var body := add_body(LAYER_1)
	await move([body], Vector3.ZERO)
	var playing := timeline().is_playing()
	game().SetState(GAMEPLAY)
	check(seen_playing and not playing, "test_trigger_ignores_bodies_during_cutscene",
		"in Gameplay the body starts the run %s; entering during Cutscene: timeline playing %s" % [seen_playing, playing])
	body.free()
	tear_down_stub()


## Skipped before the start effect's key (0.1 s) and the one-shot's (0.2 s): neither may sound. The press is consumed:
## nothing after the controller in the input chain sees it.
func test_skip_gives_the_same_ending() -> void:
	set_up_stub()
	probe.Play(stub)
	await seconds(0.05)
	press_skip()
	await frames(2)
	var end := ending()
	var silent := keys_silent()
	var handled := root.is_input_handled()
	check(end == WATCHED_ENDING and silent and handled, "test_skip_gives_the_same_ending",
		"2 frames after the skip: ending %s; the method and audio keys never fired %s; the press handled %s"
		% [end, silent, handled])
	tear_down_stub()


## Pressed in the frame the run starts, right after PlayOpening: the earliest a skip can reach the controller.
func test_skip_on_the_first_frame() -> void:
	set_up_stub()
	probe.Play(stub)
	press_skip()
	await frames(2)
	var end := ending()
	var silent := keys_silent()
	check(end == WATCHED_ENDING and silent, "test_skip_on_the_first_frame",
		"2 frames after the skip: ending %s; the method and audio keys never fired %s" % [end, silent])
	tear_down_stub()


func test_skip_twice_ends_once() -> void:
	set_up_stub()
	probe.Play(stub)
	await seconds(0.05)
	press_skip()
	press_skip()
	await frames(2)
	var end := ending()
	var silent := keys_silent()
	check(end == WATCHED_ENDING and silent, "test_skip_twice_ends_once",
		"2 frames after two skips: ending %s; the method and audio keys never fired %s" % [end, silent])
	tear_down_stub()


## Before the stub has played and after its run has ended.
func test_skip_outside_a_run_does_nothing() -> void:
	set_up_stub()
	press_skip()
	await frames(2)
	var before: Array = probe.Transitions.duplicate()
	probe.Play(stub)
	await seconds(0.6)
	press_skip()
	await frames(2)
	var end := ending()
	var playing := timeline().is_playing()
	check(before.is_empty() and end == WATCHED_ENDING and not playing, "test_skip_outside_a_run_does_nothing",
		"transitions after a skip before the run %s; ending after a skip after it %s; timeline playing %s"
		% [before, end, playing])
	tear_down_stub()


func test_freed_mid_run_returns_to_gameplay() -> void:
	set_up_stub()
	probe.Play(stub)
	await seconds(0.2)
	stub.free()
	var state: int = game().State
	var transitions: Array = probe.Transitions
	check(state == GAMEPLAY and transitions == ["Gameplay>Cutscene", "Cutscene>Gameplay"]
		and gameplay_camera.current, "test_freed_mid_run_returns_to_gameplay",
		"after the free: state %d, transitions %s, gameplay camera current %s; the probe's run done %s, error \"%s\""
		% [state, transitions, gameplay_camera.current, probe.Done, probe.Error])
	tear_down_stub()


## Freed in Gameplay, then another unplayed stub freed while some other cutscene holds the state: neither touches it.
func test_freed_before_playing_changes_nothing() -> void:
	set_up_stub()
	await process_frame
	stub.free()
	var in_gameplay: Array = probe.Transitions.duplicate()
	var other := make_stub()
	root.add_child(other)
	await process_frame
	game().SetState(CUTSCENE)
	other.free()
	var during_a_cutscene: int = game().State
	game().SetState(GAMEPLAY)
	check(in_gameplay.is_empty() and during_a_cutscene == CUTSCENE, "test_freed_before_playing_changes_nothing",
		"transitions after the free in Gameplay %s; state after the free during a cutscene %d"
		% [in_gameplay, during_a_cutscene])
	tear_down_stub()


## With a host camera current, once WarmedUp has come: the host camera is current again, the Stage hidden and not
## processing, no warm-up quad left under it, and the host as it was.
func test_warmup_restores() -> void:
	await set_up_real()
	var stage := real.get_node("Stage") as Node3D
	var quads := stage.find_children("*", "GeometryInstance3D", true, false).filter(func(node: Node) -> bool:
		return (node is MeshInstance3D and node.mesh is QuadMesh and node.mesh.size == Vector2(QUAD_SIDE, QUAD_SIDE)) \
			or (node is MultiMeshInstance3D and node.multimesh.instance_count == 1))
	var warmup := real.get_node("Warmup")
	var restored: bool = gameplay_camera.current and root.get_camera_3d() == gameplay_camera and not stage.visible \
		and not stage.can_process() and host_state() == host_before
	check(warmup.Done and restored and quads.is_empty() and warmup.get_child_count() == 0 and game().State == GAMEPLAY,
		"test_warmup_restores",
		("done %s; host camera current, stage hidden and off, host as it was: %s; %d quads left under the stage, "
		+ "%d nodes under the warm-up") % [warmup.Done, restored, quads.size(), warmup.get_child_count()])
	tear_down_real()


## The scene freed on its first frame, while its warm-up waits for the frame: nothing is logged, the game state is
## unchanged and the host camera is current.
func test_freed_on_the_warmup_frame() -> void:
	add_real()
	real.free()
	await frames(3)
	var unchanged: bool = game().State == GAMEPLAY and probe.Transitions.is_empty() and finished.is_empty()
	check(unchanged and gameplay_camera.current and root.get_camera_3d() == gameplay_camera,
		"test_freed_on_the_warmup_frame", "state %d, transitions %s, %d Finished; host camera current %s"
		% [game().State, probe.Transitions, finished.size(), gameplay_camera.current])
	tear_down_real()


## The trigger sees a body before the warm-up is done: the state stays Gameplay until WarmedUp, then the run starts (the
## Stage shown, the cutscene's camera current) and hands back as any run does.
func test_trigger_waits_for_the_warmup() -> void:
	add_real()
	var warmup := real.get_node("Warmup")
	var body := Node3D.new()
	real.get_node("Trigger").body_entered.emit(body)
	var waiting: bool = not warmup.Done and game().State == GAMEPLAY and probe.Transitions.is_empty()
	await warmup.WarmedUp
	await process_frame
	var stage := real.get_node("Stage") as Node3D
	var started: bool = game().State == CUTSCENE and stage.visible and (real.get_node("Camera") as Camera3D).current
	await seconds(RUN_SECONDS)
	var handed_back: bool = game().State == GAMEPLAY and gameplay_camera.current and finished.size() == 1 \
		and probe.Transitions == ["Gameplay>Cutscene", "Cutscene>Gameplay"]
	check(waiting and started and handed_back, "test_trigger_waits_for_the_warmup",
		("Gameplay until WarmedUp %s; then the Stage shown and the cutscene camera current %s; handed back %s "
		+ "(state %d, %d Finished, transitions %s)") % [waiting, started, handed_back, game().State,
		finished.size(), probe.Transitions])
	body.free()
	tear_down_real()


## A warm-up on a stage of one box, in a bare holder, with no Camera of its own, under a host camera at a place: the
## holder, the stage and the warm-up. The warm-up starts as its parent becomes ready, so the quads are in the stage
## when this returns.
func add_warmup_rig(camera_at: Vector3) -> Array:
	gameplay_camera = Camera3D.new()
	gameplay_camera.position = camera_at
	root.add_child(gameplay_camera)
	gameplay_camera.make_current()
	var stage := Node3D.new()
	stage.name = "Stage"
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.material_override = StandardMaterial3D.new()
	stage.add_child(box)
	var warmup: Node = load(WARMUP).new()
	warmup.name = "Warmup"
	warmup.Stage = stage
	var holder := Node3D.new()
	holder.add_child(warmup)
	holder.add_child(stage)
	root.add_child(holder)
	return [holder, stage, warmup]


## The warm-up's quads under the stage, and the smallest cosine between where one faces and the way to the host camera.
func quads_facing_the_host_camera(stage: Node3D) -> Array:
	var quads := stage.find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool:
		return node.mesh is QuadMesh and node.mesh.size == Vector2(QUAD_SIDE, QUAD_SIDE))
	var least := 1.0
	for quad: MeshInstance3D in quads:
		var to_eye := (gameplay_camera.global_position - quad.global_position).normalized()
		least = minf(least, -quad.global_basis.z.dot(to_eye))
	return [quads.size(), least]


## A Stage with no Camera: the quads face the host's current camera (not a made-up direction), the warm-up finishes and
## the host camera is current again.
func test_warmup_without_a_camera_faces_the_host_camera() -> void:
	var rig := add_warmup_rig(Vector3(7, 3, 5))
	var facing := quads_facing_the_host_camera(rig[1])
	await frames(3)
	var warmup: Node = rig[2]
	check(warmup.Done and facing[0] == 3 and facing[1] > 0.999 and gameplay_camera.current
		and root.get_camera_3d() == gameplay_camera, "test_warmup_without_a_camera_faces_the_host_camera",
		"done %s; %d quads, least cosine to the host camera %s; host camera current %s"
		% [warmup.Done, facing[0], facing[1], gameplay_camera.current])
	rig[0].free()
	gameplay_camera.free()


## The host camera straight above the draw point: the quads still face it, and nothing is logged for a look-at whose
## up vector is parallel to its direction.
func test_warmup_with_the_host_camera_straight_above() -> void:
	var rig := add_warmup_rig(Vector3(-0.62, 50, -1.95))
	var facing := quads_facing_the_host_camera(rig[1])
	await frames(3)
	var warmup: Node = rig[2]
	check(warmup.Done and facing[0] == 3 and facing[1] > 0.999, "test_warmup_with_the_host_camera_straight_above",
		"done %s; %d quads, least cosine to the host camera %s" % [warmup.Done, facing[0], facing[1]])
	rig[0].free()
	gameplay_camera.free()


## The Stage freed alone while the warm-up waits for its frame: the warm-up still finishes (WarmedUp comes, so a host
## waiting on it does not hang) and the host camera is current again.
func test_warmup_survives_the_stage_freed_alone() -> void:
	var rig := add_warmup_rig(Vector3(7, 3, 5))
	rig[1].free()
	await frames(3)
	var warmup: Node = rig[2]
	check(warmup.Done and gameplay_camera.current and root.get_camera_3d() == gameplay_camera,
		"test_warmup_survives_the_stage_freed_alone", "done %s; host camera current %s"
		% [warmup.Done, gameplay_camera.current])
	rig[0].free()
	gameplay_camera.free()


## The preview whose warm-up has no Stage finishes it at once, before the preview looks: the opening plays and the
## Cover goes (the preview must not wait for a WarmedUp that already came).
func test_preview_without_a_stage_plays() -> void:
	var preview: Node = load(PREVIEW).instantiate()
	preview.get_node("EveEntry/Warmup").Stage = null
	root.add_child(preview)
	var warmup := preview.get_node("EveEntry/Warmup")
	var cover := preview.get_node("Cover") as CanvasLayer
	var timeline := preview.get_node("EveEntry/Timeline") as AnimationPlayer
	var waited := 0
	while not timeline.is_playing() and waited < 60:
		await process_frame
		waited += 1
	check(warmup.Done and timeline.is_playing() and not cover.visible, "test_preview_without_a_stage_plays",
		"warm-up done %s; opening playing %s after %d frames; Cover visible %s"
		% [warmup.Done, timeline.is_playing(), waited, cover.visible])
	preview.free()
	stop(effect_players())
	await frames(2)


## The preview, the cutscene's only host: its black Cover is in the tree and visible while the warm-up runs, and gone
## once WarmedUp has come and by the time the opening plays.
func test_preview_covers_the_warmup() -> void:
	var preview: Node = load(PREVIEW).instantiate()
	root.add_child(preview)
	var warmup := preview.get_node("EveEntry/Warmup")
	var cover := preview.get_node_or_null("Cover") as CanvasLayer
	var covered: bool = cover != null and cover.is_inside_tree() and cover.visible and not warmup.Done
	var rect: ColorRect = cover.get_node_or_null("Black") if cover != null else null
	var black: bool = rect != null and rect.color == Color.BLACK and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE
	var layers: Array = []
	for layer: CanvasLayer in preview.find_children("*", "CanvasLayer", true, false):
		if layer != cover:
			layers.append(layer.layer)
	var above: bool = cover != null and layers.all(func(n: int) -> bool: return cover.layer > n)
	await await_warmup(preview.get_node("EveEntry"))
	var timeline := preview.get_node("EveEntry/Timeline") as AnimationPlayer
	var waited := 0
	while not (timeline.is_playing() and timeline.current_animation == "opening") and waited < 60:
		await process_frame
		waited += 1
	var uncovered: bool = cover != null and not cover.visible and timeline.is_playing()
	check(covered and black and above and uncovered, "test_preview_covers_the_warmup",
		("covered before WarmedUp %s; black rect ignoring the mouse %s; above the other layers %s %s;"
		+ " hidden once the opening plays %s") % [covered, black, above, layers, uncovered])
	preview.free()
	stop(effect_players())
	await frames(2)


## The scene in its host before it is played: the host's environment, camera and light as they were, the stage hidden
## and not processing, the camera and the overlay not processing, nothing sounding, and no collision object of the
## scene in physics but the trigger.
func test_inert_until_played() -> void:
	await set_up_real()
	var problems := inert_problems()
	var unchanged := host_state() == host_before
	check(problems.is_empty() and unchanged, "test_inert_until_played",
		"problems %s; host unchanged %s" % [problems, unchanged])
	tear_down_real()


## A whole run at 1/60 s frames: the overlay black on its first frame, the camera on its keyed shot on every frame
## of a stretch from 4 s, then the ending: Gameplay, the gameplay camera current, the overlay clear, the stage hidden
## and disabled, one Finished, no sound within 2 frames, the host as it was, and the scene inert again.
func test_full_run_hands_back() -> void:
	await set_up_real()
	var overlay := real.get_node("Overlay")
	var camera_node := real.get_node("Camera")
	var timeline := real.get_node("Timeline") as AnimationPlayer
	probe.Play(real)
	await process_frame
	var black := overlay.get_node("Black") as ColorRect
	var black_first := black.visible and black.color.a == 1.0
	var gap := 0.0
	var checked := 0
	var ended := -1
	var sounding_after := []
	for frame in roundi(RUN_SECONDS * FPS):
		await process_frame
		if checked < CAMERA_CHECK_FRAMES and probe.TimelinePosition(timeline) >= CAMERA_CHECK_FROM:
			gap = maxf(gap, transform_gap(camera_node.transform, camera_node.Shot()))
			checked += 1
		if probe.Done and ended < 0:
			ended = frame
		if ended >= 0 and frame == ended + 2:
			sounding_after = sounding_players()
	await frames(2)
	var stage := real.get_node("Stage") as Node3D
	var cleared: bool = overlay.Flash.a == 0.0 and overlay.Fade == 0.0 and overlay.Letterbox == 0.0
	var handed_back: bool = game().State == GAMEPLAY and probe.Done and probe.Error == "" and gameplay_camera.current \
		and finished.size() == 1 and probe.Transitions == ["Gameplay>Cutscene", "Cutscene>Gameplay"]
	var stage_off := not stage.visible and stage.process_mode == Node.PROCESS_MODE_DISABLED
	var problems := inert_problems()
	var unchanged := host_state() == host_before
	var detail := ("black on the first frame %s; the camera off its shot by %s over %d frames; ended on frame %d; "
		+ "handed back %s (state %d, %d Finished, transitions %s, error \"%s\"); overlay clear %s; stage off %s; "
		+ "sounding 2 frames after the end %s; inert again %s; host unchanged %s")
	check(black_first and checked == CAMERA_CHECK_FRAMES and gap <= TRANSFORM_TOLERANCE and ended >= 0 and handed_back
		and cleared and stage_off and sounding_after.is_empty() and problems.is_empty() and unchanged,
		"test_full_run_hands_back", detail % [black_first, gap, checked, ended, handed_back, game().State,
		finished.size(), probe.Transitions, probe.Error, cleared, stage_off, sounding_after, problems, unchanged])
	tear_down_real()


## A hitch of 2 s at 2.5 s, across the alarm, the 3.0 s whoosh and the start effect: the effect runs once (one pool
## player), the alarm and the whoosh sound, and the run still ends once.
func test_a_long_frame_ends_once() -> void:
	await set_up_real()
	var timeline := real.get_node("Timeline") as AnimationPlayer
	probe.Play(real)
	await seconds(2.5)
	stop(effect_players())
	timeline.advance(LONG_FRAME)
	# The timeline calls its method keys deferred: the start effect plays when the frame's calls run.
	await process_frame
	var started := effect_players().filter(func(player: AudioStreamPlayer3D) -> bool: return player.playing).size()
	var alarm := (real.get_node("Sound/Alarm") as AudioStreamPlayer).playing
	var whoosh := (real.get_node("Sound/Whoosh") as AudioStreamPlayer).playing
	var most := started
	for frame in roundi(RUN_SECONDS * FPS):
		await process_frame
		most = maxi(most, effect_players().filter(func(player: AudioStreamPlayer3D) -> bool:
			return player.playing).size())
		if probe.Done:
			break
	var detail := ("%d pool players started by the 2 s frame, at most %d at once after; Alarm sounding %s, Whoosh %s; "
		+ "the run done %s (error \"%s\"), %d Finished")
	check(started == 1 and most == 1 and alarm and whoosh and probe.Done and probe.Error == "" and finished.size() == 1,
		"test_a_long_frame_ends_once", detail % [started, most, alarm, whoosh, probe.Done, probe.Error, finished.size()])
	tear_down_real()


## Skipped at 5 s: the ending within 2 frames, then nothing sounds for 30 frames and no pool player starts.
func test_skip_the_real_scene() -> void:
	await set_up_real()
	probe.Play(real)
	await seconds(SKIP_AT)
	stop(effect_players())
	press_skip()
	await frames(2)
	var handed_back: bool = game().State == GAMEPLAY and probe.Done and probe.Error == "" and gameplay_camera.current \
		and finished.size() == 1
	var sounded := []
	var pooled := 0
	for frame in SKIP_WATCH_FRAMES:
		await process_frame
		sounded.append_array(sounding_players())
		pooled += effect_players().filter(func(player: AudioStreamPlayer3D) -> bool: return player.playing).size()
	var detail := ("2 frames after the skip: handed back %s (state %d, %d Finished, error \"%s\"); sounding over the "
		+ "next %d frames %s; pool players playing %d")
	check(handed_back and sounded.is_empty() and pooled == 0, "test_skip_the_real_scene",
		detail % [handed_back, game().State, finished.size(), probe.Error, SKIP_WATCH_FRAMES, sounded, pooled])
	tear_down_real()


## Another eve_land.tscn beside the scene keeps its sea and its collision objects in physics through a whole run: the
## scene's own land is a copy, and taking its colliders out must not touch the other's.
func test_second_land_unchanged() -> void:
	await set_up_real()
	var land := load(EVE_LAND).instantiate() as Node3D
	host.add_child(land)
	await frames(2)
	var colliders := land.find_children("*", "CollisionObject3D", true, false)
	var before := land_state(land, colliders)
	probe.Play(real)
	await seconds(RUN_SECONDS)
	var after := land_state(land, colliders)
	check(not colliders.is_empty() and before["Sea visible"] and before["in physics"] == colliders.size()
		and after == before, "test_second_land_unchanged",
		"%d collision objects; before the run %s, after it %s" % [colliders.size(), before, after])
	tear_down_real()


## The pool's players, in the order the pool made them.
func effect_players() -> Array:
	return root.get_node("AudioManager").get_children().filter(func(node: Node) -> bool:
		return node is AudioStreamPlayer3D)


## Each pool test starts from free players, and leaves none playing: a playback still on at quit() leaks.
func stop(players: Array) -> void:
	for player: AudioStreamPlayer3D in players:
		player.stop()


## Where each player plays along x, -1 for a player that does not play.
func xs_of_playing(players: Array) -> Array:
	return players.map(func(player: AudioStreamPlayer3D) -> float:
		return player.global_position.x if player.playing else -1.0)


func state_of(player: AudioStreamPlayer3D) -> Array:
	return [player.stream, player.global_position, player.playing]


## Playing on SFX at the cue's level, up close too (MaxDb), with a pitch within the cue's variation.
func at_cue_levels(player: AudioStreamPlayer3D) -> bool:
	return player.playing and player.volume_db == CUE_DB and player.max_db == CUE_DB and player.bus == &"SFX" \
		and player.pitch_scale >= 1.0 - CUE_PITCH_VARIATION and player.pitch_scale <= 1.0 + CUE_PITCH_VARIATION


func new_cue(stream: AudioStream, volume_db := 0.0, pitch_variation := 0.0) -> Resource:
	var cue = load(AUDIO_CUE).new()
	cue.Stream = stream
	cue.VolumeDb = volume_db
	cue.PitchVariation = pitch_variation
	return cue


## Silent 16-bit mono: it keeps a player busy for a second of wall time, longer than a test takes.
func one_second_of_silence() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = MIX_RATE
	var samples := PackedByteArray()
	samples.resize(MIX_RATE * 2)
	clip.data = samples
	return clip


## A controller test's start: a gameplay camera, current and registered, then the stub in the tree, its Finished
## counted in finished, and a probe watching the game state. No pool player plays.
func set_up_stub() -> void:
	gameplay_camera = Camera3D.new()
	root.add_child(gameplay_camera)
	gameplay_camera.make_current()
	root.get_node("CameraManager").RegisterGameplayCamera(gameplay_camera)
	stub = make_stub()
	root.add_child(stub)
	finished = []
	stub.connect("Finished", func() -> void: finished.append(true))
	probe = load(PROBE).new()
	probe.Watch()
	stop(effect_players())


func tear_down_stub() -> void:
	probe.Unwatch()
	if is_instance_valid(stub):
		stub.free()
	gameplay_camera.free()
	stop(effect_players())


## A cutscene in code, as the controller expects one: a Node3D with CutsceneController.cs; children Timeline (its
## "opening", make_opening()), Camera (at CAMERA_AT), Trigger (a sphere that sees layer 1), Sfx and Marker. Its
## exports are set before it enters the tree, as a scene would load them.
func make_stub() -> Node3D:
	var cutscene: Node3D = load(CONTROLLER).new()
	var timeline := AnimationPlayer.new()
	timeline.name = "Timeline"
	var library := AnimationLibrary.new()
	library.add_animation(&"opening", make_opening())
	timeline.add_animation_library(&"", library)
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.position = CAMERA_AT
	var trigger := Area3D.new()
	trigger.name = "Trigger"
	trigger.collision_layer = 0
	trigger.collision_mask = LAYER_1
	trigger.monitoring = true
	trigger.monitorable = false
	trigger.add_child(ball(TRIGGER_RADIUS))
	var sfx := AudioStreamPlayer.new()
	sfx.name = "Sfx"
	var marker := Node3D.new()
	marker.name = "Marker"
	for child: Node in [timeline, camera, trigger, sfx, marker]:
		cutscene.add_child(child)
	cutscene.set("_timeline", timeline)
	cutscene.set("_camera", camera)
	cutscene.set("_trigger", trigger)
	cutscene.set("_startEffect", new_cue(one_second_of_silence()))
	return cutscene


## OPENING_LENGTH long: a method key PlayStartEffect at START_EFFECT_AT, an audio key on Sfx at SFX_AT, and
## Marker:visible as discrete keys, on at 0 and off at the end.
func make_opening() -> Animation:
	var opening := Animation.new()
	opening.length = OPENING_LENGTH
	var method := opening.add_track(Animation.TYPE_METHOD)
	opening.track_set_path(method, ".")
	opening.track_insert_key(method, START_EFFECT_AT, {"method": &"PlayStartEffect", "args": []})
	var audio := opening.add_track(Animation.TYPE_AUDIO)
	opening.track_set_path(audio, "Sfx")
	opening.audio_track_insert_key(audio, SFX_AT, one_second_of_silence())
	var marker := opening.add_track(Animation.TYPE_VALUE)
	opening.track_set_path(marker, "Marker:visible")
	opening.value_track_set_update_mode(marker, Animation.UPDATE_DISCRETE)
	opening.track_insert_key(marker, 0.0, true)
	opening.track_insert_key(marker, OPENING_LENGTH, false)
	return opening


func ball(radius: float) -> CollisionShape3D:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var shape := CollisionShape3D.new()
	shape.shape = sphere
	return shape


## A body on the given physics layers (bits), waiting at FAR outside the trigger.
func add_body(layers: int) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = layers
	body.position = FAR
	body.add_child(ball(BODY_RADIUS))
	root.add_child(body)
	return body


## Puts the bodies there as a physics step starts, then waits the two steps the trigger takes to report them: Jolt
## moves a kinematic body during the step and finds the overlap on the next. Moved from a process frame instead, the
## first step runs before the move and the report comes a step later.
func move(bodies: Array, to: Vector3) -> void:
	await physics_frame
	for body: CharacterBody3D in bodies:
		body.global_position = to
	await physics_frame
	await physics_frame


func seconds(duration: float) -> void:
	await frames(roundi(duration * FPS))


func frames(count: int) -> void:
	for i in count:
		await process_frame


## Enter, through Input as a key press comes: Input hands it to _UnhandledInput at the next frame's start. The press
## is parsed at once; the release follows after that frame, so the action is not left pressed for later tests.
func press_skip() -> void:
	var skip := InputEventAction.new()
	skip.action = &"skip_cinematic"
	skip.pressed = true
	Input.parse_input_event(skip)
	await process_frame
	Input.action_release(&"skip_cinematic") # no event, so the press stays the last one handled


## What a run leaves behind, to compare with WATCHED_ENDING.
func ending() -> Dictionary:
	return {
		"state": game().State,
		"done": probe.Done,
		"error": probe.Error,
		"transitions": probe.Transitions.duplicate(),
		"gameplay camera current": gameplay_camera.current,
		"Finished": finished.size(),
		"Marker visible": stub.get_node("Marker").visible,
	}


## Neither the method key (the start effect, through the pool) nor the audio key (on Sfx) has fired.
func keys_silent() -> bool:
	return effect_players().all(func(player: AudioStreamPlayer3D) -> bool: return not player.playing) \
		and not (stub.get_node("Sfx") as AudioStreamPlayer).playing


## A real-scene test's start: add_real(), then the scene's warm-up awaited and two frames for the camera and the overlay
## to settle.
func set_up_real() -> void:
	add_real()
	await await_warmup(real)
	await frames(2)


## A gameplay camera, current and registered, a host (a world environment with the space sky, a sun) and the real scene
## in it, its Finished counted in finished, a probe watching the game state. host_before is the host before the scene
## came in.
func add_real() -> void:
	gameplay_camera = Camera3D.new()
	root.add_child(gameplay_camera)
	gameplay_camera.make_current()
	root.get_node("CameraManager").RegisterGameplayCamera(gameplay_camera)
	host = Node3D.new()
	var environment := WorldEnvironment.new()
	environment.environment = load(SPACE_ENVIRONMENT)
	host.add_child(environment)
	sun = DirectionalLight3D.new()
	host.add_child(sun)
	root.add_child(host)
	host_before = host_state()
	real = load(EVE_ENTRY).instantiate()
	host.add_child(real)
	finished = []
	real.connect("Finished", func() -> void: finished.append(true))
	probe = load(PROBE).new()
	probe.Watch()
	stop(effect_players())


func tear_down_real() -> void:
	probe.Unwatch()
	host.free()
	gameplay_camera.free()
	stop(effect_players())


## What the scene must leave of its host alone: the viewport's environment, the host's world environment, the current
## camera and the sun.
func host_state() -> Dictionary:
	return {
		"environment": root.world_3d.environment,
		"world environment": host.get_child(0).environment,
		"camera": root.get_camera_3d(),
		"sun": [sun.light_energy, sun.visible, sun.shadow_enabled, sun.light_color, sun.rotation],
	}


## What is wrong with the real scene while it is not playing, one line each: the stage shown or processing, the camera
## or the overlay processing, a sound playing, a collision object in physics (the trigger is the one that must be).
func inert_problems() -> Array:
	var problems := []
	var stage := real.get_node("Stage") as Node3D
	if stage.visible or stage.can_process():
		problems.append("Stage visible %s, can process %s" % [stage.visible, stage.can_process()])
	for part in ["Camera", "Overlay"]:
		if real.get_node(part).is_processing():
			problems.append("%s processes" % part)
	problems.append_array(sounding_players().map(func(player: String) -> String: return player + " sounds"))
	for body: CollisionObject3D in real.find_children("*", "CollisionObject3D", true, false):
		if in_physics(body) != (body.name == "Trigger"):
			problems.append("%s in physics %s" % [real.get_path_to(body), in_physics(body)])
	return problems


func in_physics(body: CollisionObject3D) -> bool:
	if body is Area3D:
		return PhysicsServer3D.area_get_space(body.get_rid()).is_valid()
	return PhysicsServer3D.body_get_space(body.get_rid()).is_valid()


## The names of the real scene's Sound players that play.
func sounding_players() -> Array:
	return real.get_node("Sound").get_children().filter(func(player: AudioStreamPlayer) -> bool:
		return player.playing).map(func(player: Node) -> String: return String(player.name))


## How far apart two transforms are: the biggest difference of any basis or origin component.
func transform_gap(a: Transform3D, b: Transform3D) -> float:
	var gap := biggest(a.origin - b.origin)
	for axis in 3:
		gap = maxf(gap, biggest(a.basis[axis] - b.basis[axis]))
	return gap


func biggest(difference: Vector3) -> float:
	var size := difference.abs()
	return maxf(size.x, maxf(size.y, size.z))


## A land's sea and its collision objects, as the second-land test compares them before and after.
func land_state(land: Node, colliders: Array) -> Dictionary:
	return {
		"Sea visible": (land.get_node("Sea") as Node3D).visible,
		"in physics": colliders.filter(func(body: CollisionObject3D) -> bool: return in_physics(body)).size(),
	}


func game() -> Node:
	return root.get_node("GameManager")


func camera() -> Camera3D:
	return stub.get_node("Camera")


func timeline() -> AnimationPlayer:
	return stub.get_node("Timeline")
