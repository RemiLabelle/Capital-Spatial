extends "res://tests/cutscene_harness.gd"
## Tests of the course's managers as the game's autoloads (scripts/audio, scripts/game): the buses, the music player
## and the effect pool, the game state and the camera handover.
## dotnet build "Nouveau projet de jeu.sln"
## godot --headless --path . --fixed-fps 60 -s tests/game_flow_test.gd
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const AUDIO_CUE := "res://scripts/audio/AudioCue.cs"
const PROBE := "res://tests/CutsceneProbe.cs"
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
]
# GameState's values, as GDScript passes and reads them.
const GAMEPLAY := 0
const CUTSCENE := 1
const POOL_SIZE := 8 # AudioManager's EffectPoolSize
const MIX_RATE := 44100
# The levelled cue of test_pool_levels.
const CUE_DB := -8.0
const CUE_PITCH_VARIATION := 0.15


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
	check(wrong.is_empty(), "test_pool_levels", "plays off the cue's levels %s; pitch %s to %s"
		% [wrong, pitches.min(), pitches.max()])
	stop(players)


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
