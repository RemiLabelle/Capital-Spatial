extends "res://tests/climate_harness.gd"
## Tests of the sky tint, on the sandstorm at Adam's ClimateSpawn3: a run tints a copy of the planet's Environment as
## the mood model says, never the shared sky, and puts the planet's own back at Gone, when the effect or its surface
## is freed mid-run, and between runs; a storm with no surface runs untinted, without a word:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_sky_test.gd
## and again with --rendering-driver opengl3_angle. At 20 s the storm is at its peak: Build and Strength are both 1,
## so the tint's share is k = 0.12 × 1 + 0.42 × 1 = 0.54.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_the_tint_follows_the_model",
	"test_the_shared_sky_is_never_written",
	"test_gone_puts_the_sky_back",
	"test_freeing_the_effect_mid_run_puts_the_sky_back",
	"test_freeing_the_surface_mid_run_logs_nothing",
	"test_runs_in_a_row_do_not_stack_their_tint",
	"test_a_storm_without_a_surface_still_runs",
	"test_a_storm_over_an_odd_sky_still_runs_untinted",
]
const KIND := "sandstorm"
const SPAWN := "ClimateSpawn3"
const NEXT_SPAWN := "ClimateSpawn4"
const SHARED_SKY := "res://assets/surface/adam_sky.tres"
const SHARED_TOP := Color(0.86, 0.86, 0.84) # adam_sky.tres's sky_top_color
const TOTAL := 33.0 # s: the sandstorm's 10 + 20 + 3
const PEAK := 20.0 # s
const FREED_AT := 15.0 # s
const K := 0.54
const OCHRE := Color("#d9a968") # the sandstorm's mood colour
const SKY_TOP := Color(0.855129, 0.753482, 0.606635) # SHARED_TOP, K of the way to OCHRE
const HORIZON := 0.85 # of K: the share of the haze and the ground bottom
const FOG_SCALE := 0.725 # Adam's density 0.0058 / (0.0058 + 0.0022 × Strength 1)
const FOG_END := 101.5 # m: Adam's 140 × FOG_SCALE
const LIGHT := 0.838 # 1 − 0.3 × K
const COLOUR_TOLERANCE := 1.0 / 255.0
const FOG_TOLERANCE := 0.01 # m
const ENERGY_TOLERANCE := 1e-4
const CHANGED_SHARE := 0.05 # of a frame's pixels, at least, move when the sky is tinted
const ONE_RUN := ["Warning", "Active", "Dissipating", "Gone", "Finished"]


func _initialize() -> void:
	begin()
	await run(test_the_tint_follows_the_model)
	await run(test_the_shared_sky_is_never_written)
	await run(test_gone_puts_the_sky_back)
	await run(test_freeing_the_effect_mid_run_puts_the_sky_back)
	await run(test_freeing_the_surface_mid_run_logs_nothing)
	await run(test_runs_in_a_row_do_not_stack_their_tint)
	await run(test_a_storm_without_a_surface_still_runs)
	await run(test_a_storm_over_an_odd_sky_still_runs_untinted)
	finish(TESTS)


## At 20 s the Environment in use has the model's sky top. Its haze is one colour in its three places, the shared haze
## HORIZON × K of the way to ochre, and its ground bottom has moved as far from the shared one. Its fog begins and ends
## at FOG_SCALE of the shared sky's, and the ambient and the Sun's energy are LIGHT of their own.
func test_the_tint_follows_the_model() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	var sun: DirectionalLight3D = surface.get_node("Sun")
	var sun_energy := sun.light_energy
	var shared: Environment = load(SHARED_SKY)
	var shared_sky := shared.sky.sky_material as ProceduralSkyMaterial
	run_to(storm, PEAK)
	var used := in_use(surface)
	var sky := used.sky.sky_material as ProceduralSkyMaterial
	var haze := shared.fog_light_color.lerp(OCHRE, HORIZON * K)
	var ground := shared_sky.ground_bottom_color.lerp(OCHRE, HORIZON * K)
	var one_haze := sky.sky_horizon_color == used.fog_light_color and sky.ground_horizon_color == used.fog_light_color
	var fog_begin := shared.fog_depth_begin * FOG_SCALE
	var ambient := shared.ambient_light_energy * LIGHT
	check(near(sky.sky_top_color, SKY_TOP) and one_haze and near(used.fog_light_color, haze)
			and near(sky.ground_bottom_color, ground) and absf(used.fog_depth_end - FOG_END) <= FOG_TOLERANCE
			and absf(used.fog_depth_begin - fog_begin) <= FOG_TOLERANCE
			and absf(used.ambient_light_energy - ambient) <= ENERGY_TOLERANCE
			and absf(sun.light_energy - sun_energy * LIGHT) <= ENERGY_TOLERANCE, "test_the_tint_follows_the_model",
			("sky top %s (wanted %s); haze %s, %s and %s (wanted %s); ground bottom %s (wanted %s); fog %.3f to %.3f m"
			+ " (wanted %.3f to %.3f); ambient %.4f, Sun %.4f (wanted %.4f, %.4f)") % [sky.sky_top_color, SKY_TOP,
			sky.sky_horizon_color, sky.ground_horizon_color, used.fog_light_color, haze, sky.ground_bottom_color, ground,
			used.fog_depth_begin, used.fog_depth_end, fog_begin, FOG_END, used.ambient_light_energy, sun.light_energy,
			ambient, sun_energy * LIGHT])
	surface.free()


## During the run the shared sky keeps its own top. Guard: the sky in use is tinted away from it.
func test_the_shared_sky_is_never_written() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	run_to(storm, PEAK)
	var shared_top := top_of(load(SHARED_SKY))
	var used_top := top_of(in_use(surface))
	check(shared_top == SHARED_TOP and not near(used_top, SHARED_TOP), "test_the_shared_sky_is_never_written",
			"at %.0f s the shared sky's top is %s, the top in use %s" % [PEAK, shared_top, used_top])
	surface.free()


## At Gone the planet's own Environment is back in use, the Sun has its own energy, and once the sky has settled the
## frame is the one before Play(). Guard: at 20 s at least CHANGED_SHARE of that frame's pixels moved.
func test_gone_puts_the_sky_back() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	place_eye(storm, 0.0)
	var before := await sky_now(surface)
	run_to(storm, PEAK)
	var tinted := await settled_shot()
	go_on(storm, TOTAL)
	storm.Advance(1e-6)
	var after := await sky_now(surface)
	var changed := changed_share(before.frame, tinted)
	var wrong := not_put_back(before, after)
	check(changed >= CHANGED_SHARE and wrong.is_empty(), "test_gone_puts_the_sky_back",
			"at %.0f s %.1f %% of the pixels moved; at Gone %s" % [PEAK, changed * 100.0,
			"all is put back" if wrong.is_empty() else ", ".join(wrong)])
	surface.free()


## The storm freed at 15 s puts back what Gone would. Guard: at 15 s at least CHANGED_SHARE of the frame's pixels moved.
func test_freeing_the_effect_mid_run_puts_the_sky_back() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	place_eye(storm, 0.0)
	var before := await sky_now(surface)
	run_to(storm, FREED_AT)
	var tinted := await settled_shot()
	storm.queue_free()
	while is_instance_valid(storm):
		await process_frame
	var after := await sky_now(surface)
	var changed := changed_share(before.frame, tinted)
	var wrong := not_put_back(before, after)
	check(changed >= CHANGED_SHARE and wrong.is_empty(), "test_freeing_the_effect_mid_run_puts_the_sky_back",
			"at %.0f s %.1f %% of the pixels moved; once the storm is freed %s" % [FREED_AT, changed * 100.0,
			"all is put back" if wrong.is_empty() else ", ".join(wrong)])
	surface.free()


## A storm freed with its surface at 15 s touches no freed node. A storm outside its surface, which it finds through
## Surface, runs on to Gone once the surface is freed at 15 s, and finishes. Nothing is logged either way.
## Guard: each storm had tinted the sky before the free.
func test_freeing_the_surface_mid_run_logs_nothing() -> void:
	var surface := await new_surface("adam")
	var own := in_use(surface)
	var storm := new_effect(surface, KIND, SPAWN)
	run_to(storm, FREED_AT)
	var tinted := [in_use(surface) != own]
	surface.free()
	surface = await new_surface("adam")
	own = in_use(surface)
	var apart := storm_apart(surface, SPAWN)
	var heard := listen(apart)
	run_to(apart, FREED_AT)
	tinted.append(in_use(surface) != own)
	surface.free()
	go_on(apart, TOTAL)
	apart.Advance(1e-6)
	check(tinted == [true, true] and said(heard) == ONE_RUN, "test_freeing_the_surface_mid_run_logs_nothing",
			"the storm under its surface and the one apart had tinted the sky: %s; the one apart said %s"
			% [tinted, said(heard)])
	apart.free()


## A storm at ClimateSpawn3, then one at ClimateSpawn4, each run to Gone: at 20 s the second's sky top is the first's,
## and the planet's own Environment is back in use after each. Guard: the first's sky top is tinted.
func test_runs_in_a_row_do_not_stack_their_tint() -> void:
	var surface := await new_surface("adam")
	var own := in_use(surface)
	var tops := []
	var back := []
	for spawn: String in [SPAWN, NEXT_SPAWN]:
		var storm := new_effect(surface, KIND, spawn)
		run_to(storm, PEAK)
		tops.append(top_of(in_use(surface)))
		go_on(storm, TOTAL)
		storm.Advance(1e-6)
		back.append(in_use(surface) == own)
	check(not near(tops[0], SHARED_TOP) and tops[1] == tops[0] and back == [true, true],
			"test_runs_in_a_row_do_not_stack_their_tint",
			"at %.0f s the sky tops were %s; the planet's own Environment was back after each: %s" % [PEAK, tops, back])
	surface.free()


## A storm under a bare Node3D finds no surface to tint, and still says the four phases it enters, then Finished.
func test_a_storm_without_a_surface_still_runs() -> void:
	var bare := Node3D.new()
	root.add_child(bare)
	var storm: Node3D = load(EFFECT % [KIND, KIND]).instantiate()
	storm.process_mode = Node.PROCESS_MODE_DISABLED
	bare.add_child(storm)
	var heard := listen(storm)
	run_to(storm, TOTAL)
	storm.Advance(1e-6)
	check(said(heard) == ONE_RUN, "test_a_storm_without_a_surface_still_runs", "it said %s" % [said(heard)])
	bare.free()


## A storm over a WorldEnvironment with no Environment, with an Environment that has no Sky, with a Sky that has no material
## and with a sky that is not procedural runs to Gone and says its phases and Finished, logs nothing, and leaves the
## WorldEnvironment as it found it: the storm plays without the tint it cannot make.
func test_a_storm_over_an_odd_sky_still_runs_untinted() -> void:
	var odd_skies := {
		"no Environment": null,
		"no Sky": Environment.new(),
		"a Sky with no material": odd_environment(null),
		"a panorama sky": odd_environment(PanoramaSkyMaterial.new()),
	}
	var told := []
	var ok := true
	for what: String in odd_skies:
		var surface := await new_surface("adam")
		var world_environment := surface.get_node("Environment") as WorldEnvironment
		var environment: Environment = odd_skies[what]
		world_environment.environment = environment
		var storm := new_effect(surface, KIND, SPAWN)
		var heard := listen(storm)
		run_to(storm, PEAK)
		var untinted := world_environment.environment == environment
		go_on(storm, TOTAL)
		storm.Advance(1e-6)
		var fine := untinted and said(heard) == ONE_RUN and world_environment.environment == environment
		ok = ok and fine
		told.append("%s: %s" % [what, "ran untinted" if fine else "said %s, untinted %s" % [said(heard), untinted]])
		surface.free()
	check(ok, "test_a_storm_over_an_odd_sky_still_runs_untinted", "; ".join(told))


## An Environment whose Sky holds this material.
func odd_environment(material: Material) -> Environment:
	var environment := Environment.new()
	environment.sky = Sky.new()
	environment.sky.sky_material = material
	return environment


## The Environment the surface's world draws with.
func in_use(surface: Node3D) -> Environment:
	return surface.get_world_3d().environment


func top_of(environment: Environment) -> Color:
	return (environment.sky.sky_material as ProceduralSkyMaterial).sky_top_color


## The colours are within COLOUR_TOLERANCE of each other on red, green and blue.
func near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= COLOUR_TOLERANCE and absf(a.g - b.g) <= COLOUR_TOLERANCE \
			and absf(a.b - b.b) <= COLOUR_TOLERANCE


## The sky as it stands: the Environment the world draws with and the one the WorldEnvironment holds, the Sun's
## energy, then the frame through the Eye once SETTLE_FRAMES frames have been drawn.
func sky_now(surface: Node3D) -> Dictionary:
	var now := {
		"drawn": in_use(surface),
		"held": (surface.get_node("Environment") as WorldEnvironment).environment,
		"sun": (surface.get_node("Sun") as DirectionalLight3D).light_energy,
	}
	now.frame = await settled_shot()
	return now


## What is not as it was before Play(), in words: empty when the planet's own Environment is drawn and held, the Sun
## has its own energy and the frame is the same.
func not_put_back(before: Dictionary, after: Dictionary) -> Array:
	var wrong := []
	if after.drawn != before.drawn or after.held != before.drawn:
		wrong.append("another Environment is in use")
	if after.sun != before.sun:
		wrong.append("the Sun's energy is %s, not %s" % [after.sun, before.sun])
	if not same_frame(before.frame, after.frame):
		wrong.append("the frame is not the one before Play()")
	return wrong


## The share of the pixels whose red, green or blue moved by more than 1/255 from a to b.
func changed_share(a: Image, b: Image) -> float:
	var from := a.get_data()
	var to := b.get_data()
	var count := 0
	for i in range(0, from.size(), 4):
		if absi(to[i] - from[i]) > 1 or absi(to[i + 1] - from[i + 1]) > 1 or absi(to[i + 2] - from[i + 2]) > 1:
			count += 1
	return count / (from.size() / 4.0)


## A storm under the tree's root, outside its surface, which it finds through Surface, at the surface's spawn.
## It is disabled, so only Advance() moves it.
func storm_apart(surface: Node3D, spawn: String) -> Node3D:
	var storm: Node3D = load(EFFECT % [KIND, KIND]).instantiate()
	storm.process_mode = Node.PROCESS_MODE_DISABLED
	storm.Surface = surface
	storm.position = (surface.get_node(SPAWNS + spawn) as Node3D).global_position
	root.add_child(storm)
	return storm


## What an effect said, by name: the phases it entered, then Finished.
func said(heard: Array) -> Array:
	return heard.map(func(words: Array) -> String: return words[0])
