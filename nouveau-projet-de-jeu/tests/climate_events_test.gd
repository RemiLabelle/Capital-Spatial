extends "res://tests/climate_harness.gd"
## Tests of the eruption (Adam, at the Marker3D "EruptionSpawn" found by name in the surface) and the cyclone (Ève, at
## ClimateSpawn4 as the tidal wave is placed), as one set: each plays from one Play(), draws something from the harness
## eye in its warning and mid-run, leaves nothing behind, seeks as it steps, and makes no pixel red but the warning disc's.
## Then, once: every .gdshader under res://assets/climate/ is in ClimateWarmup.Shaders, and none reads TIME.
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_events_test.gd
## and again with --rendering-driver opengl3_angle. Effects are disabled, so only Advance() moves them.

const TESTS := [
	"test_an_eruption_signals_each_phase_once",
	"test_an_eruption_draws_in_its_warning_and_mid_run",
	"test_an_eruption_leaves_nothing_behind",
	"test_an_eruption_seeks_as_it_steps",
	"test_only_the_disc_is_red_in_the_eruption",
	"test_a_cyclone_signals_each_phase_once",
	"test_a_cyclone_draws_in_its_warning_and_mid_run",
	"test_a_cyclone_leaves_nothing_behind",
	"test_a_cyclone_seeks_as_it_steps",
	"test_only_the_disc_is_red_in_the_cyclone",
	"test_every_climate_shader_is_warmed_up",
	"test_no_climate_shader_reads_time",
]

const ERUPTION := {
	"kind": "eruption", "planet": "adam", "marker": "EruptionSpawn", "spawn": "", "azimuth": 0.8,
	"warning": 10.0, "active": 20.0, "dissipation": 3.0,
}
const CYCLONE := {
	"kind": "cyclone", "planet": "eve", "marker": "", "spawn": "ClimateSpawn4", "azimuth": -0.8,
	"warning": 10.0, "active": 15.0, "dissipation": 3.0,
}
const DISC_NAME := "WarningDisc"
const WARMUP := "res://scripts/climate/ClimateWarmup.cs"
const SHADERS_OF := "ReadingShaders"
const CLIMATE := "res://assets/climate"
const SUN := "Sun"
const ENVIRONMENT := "Environment"
## Drawing: in the warning (WARNING_AT s in) the disc and the first stirrings move at least WARNING_SHARE of the pixels
## by more than WARNING_PIXEL (255ths) against the same frame with the effect hidden; mid-Active at least SHOWN_SHARE by more
## than SHOWN.
const WARNING_AT := 2.0 # s into the warning
const WARNING_PIXEL := 3 # 255ths
const WARNING_SHARE := 0.002
const SHOWN := 20 # 255ths
const SHOWN_SHARE := 0.02
## Seeking: mid-Active reached by 1/60 s steps or in one Advance gives frames within SEEK_TOLERANCE on every pixel.
const SEEK_TOLERANCE := 2 # 255ths
## Red: as climate_look_test.gd's.
const RED_HUE := 10.0 # degrees
const RED_SATURATION := 0.5
const CHANGED_SHARE := 0.01


func _initialize() -> void:
	begin()
	await run(test_an_eruption_signals_each_phase_once)
	await run(test_an_eruption_draws_in_its_warning_and_mid_run)
	await run(test_an_eruption_leaves_nothing_behind)
	await run(test_an_eruption_seeks_as_it_steps)
	await run(test_only_the_disc_is_red_in_the_eruption)
	await run(test_a_cyclone_signals_each_phase_once)
	await run(test_a_cyclone_draws_in_its_warning_and_mid_run)
	await run(test_a_cyclone_leaves_nothing_behind)
	await run(test_a_cyclone_seeks_as_it_steps)
	await run(test_only_the_disc_is_red_in_the_cyclone)
	await run(test_every_climate_shader_is_warmed_up)
	await run(test_no_climate_shader_reads_time)
	finish(TESTS)


func test_an_eruption_signals_each_phase_once() -> void:
	await plays_from_one_call(ERUPTION, "test_an_eruption_signals_each_phase_once")


func test_an_eruption_draws_in_its_warning_and_mid_run() -> void:
	await draws(ERUPTION, "test_an_eruption_draws_in_its_warning_and_mid_run")


func test_an_eruption_leaves_nothing_behind() -> void:
	await leaves_nothing(ERUPTION, "test_an_eruption_leaves_nothing_behind")


func test_an_eruption_seeks_as_it_steps() -> void:
	await seeks(ERUPTION, "test_an_eruption_seeks_as_it_steps")


func test_only_the_disc_is_red_in_the_eruption() -> void:
	await only_the_disc_is_red(ERUPTION, "test_only_the_disc_is_red_in_the_eruption")


func test_a_cyclone_signals_each_phase_once() -> void:
	await plays_from_one_call(CYCLONE, "test_a_cyclone_signals_each_phase_once")


func test_a_cyclone_draws_in_its_warning_and_mid_run() -> void:
	await draws(CYCLONE, "test_a_cyclone_draws_in_its_warning_and_mid_run")


func test_a_cyclone_leaves_nothing_behind() -> void:
	await leaves_nothing(CYCLONE, "test_a_cyclone_leaves_nothing_behind")


func test_a_cyclone_seeks_as_it_steps() -> void:
	await seeks(CYCLONE, "test_a_cyclone_seeks_as_it_steps")


func test_only_the_disc_is_red_in_the_cyclone() -> void:
	await only_the_disc_is_red(CYCLONE, "test_only_the_disc_is_red_in_the_cyclone")


## ClimateWarmup.Shaders is every .gdshader under res://assets/climate/, so the two new events' are in it.
func test_every_climate_shader_is_warmed_up() -> void:
	var warmup: Node = load(WARMUP).new()
	var listed: Array = Array(warmup.call(SHADERS_OF))
	warmup.free()
	var found := []
	for file in shader_files(CLIMATE):
		if file.ends_with(".gdshader"):
			found.append(file)
	check(not found.is_empty() and found.all(func(f: String) -> bool: return listed.has(f)),
			"test_every_climate_shader_is_warmed_up", "%d on disk, %d listed; not listed: %s" % [found.size(), listed.size(),
			found.filter(func(f: String) -> bool: return not listed.has(f))])


## No shader or include under res://assets/climate/ reads TIME outside its comments: every motion is a closed form of the
## run's time and its curves.
func test_no_climate_shader_reads_time() -> void:
	var pattern := RegEx.create_from_string("\\bTIME\\b")
	var reading := []
	var files := shader_files(CLIMATE)
	for file in files:
		var code := strip_comments(FileAccess.get_file_as_string(file))
		if pattern.search(code) != null:
			reading.append(file)
	check(not files.is_empty() and reading.is_empty(), "test_no_climate_shader_reads_time",
			"%d shader files; reading TIME: %s" % [files.size(), reading])


## The code without its // and /* */ comments.
func strip_comments(code: String) -> String:
	var block := RegEx.create_from_string("(?s)/\\*.*?\\*/")
	var line := RegEx.create_from_string("//[^\\n]*")
	return line.sub(block.sub(code, "", true), "", true)


## The event under its planet's surface at its spawn, disabled so that only Advance() moves it, seen by the harness eye
## placed by place_eye(). Its marker is found by name in the surface when the spec names one, else the ClimateSpawns
## child of that name.
func new_event(spec: Dictionary) -> Node3D:
	var surface := await new_surface(spec.planet)
	var effect: Node3D
	if spec.marker != "":
		var marker := surface.find_child(spec.marker, true, false) as Node3D
		if marker == null:
			push_error("new_event: no marker %s in the %s surface" % [spec.marker, spec.planet])
			surface.free()
			return null
		effect = load(EFFECT % [spec.kind, spec.kind]).instantiate()
		effect.process_mode = Node.PROCESS_MODE_DISABLED
		effect.position = surface.to_local(marker.global_position)
		surface.add_child(effect)
	else:
		effect = new_effect(surface, spec.kind, spec.spawn)
	place_eye(effect, spec.azimuth)
	return effect


func total_of(spec: Dictionary) -> float:
	return spec.warning + spec.active + spec.dissipation


func one_run(spec: Dictionary) -> Array:
	return [["Warning", spec.warning], ["Active", spec.active], ["Dissipating", spec.dissipation], ["Gone", 0.0],
			["Finished"]]


func plays_from_one_call(spec: Dictionary, test: String) -> void:
	var effect := await new_event(spec)
	if effect == null:
		check(false, test, "no spawn")
		return
	var heard := listen(effect)
	var before: bool = effect.IsPlaying()
	effect.Play()
	var during: bool = effect.IsPlaying()
	go_on(effect, total_of(spec) + 5.0)
	var after: bool = effect.IsPlaying()
	check(not before and during and not after and heard == one_run(spec), test,
			"playing before Play(), after it, and after the run: %s %s %s; heard %s" % [before, during, after, heard])
	effect.get_parent().free()


## The share of pixels that the effect moves by more than `tolerance` at its current moment: the frame as it draws against
## the same frame with the effect's root hidden.
func contribution(effect: Node3D, tolerance: int) -> float:
	var shown = await settled_shot()
	effect.visible = false
	var hidden = await settled_shot()
	effect.visible = true
	return 1.0 - share_within(shown, hidden, tolerance)


func draws(spec: Dictionary, test: String) -> void:
	var effect := await new_event(spec)
	if effect == null:
		check(false, test, "no spawn")
		return
	effect.Play()
	var warning_at: float = WARNING_AT
	var mid_at: float = spec.warning + spec.active / 2.0
	go_on(effect, warning_at)
	var warning := await contribution(effect, WARNING_PIXEL)
	go_on(effect, mid_at)
	var mid = await contribution(effect, SHOWN)
	check(warning >= WARNING_SHARE and mid >= SHOWN_SHARE, test,
			("%.2f %% of the pixels move by more than %d/255 with the effect shown at %.1f s (at least %.2f %%) and %.1f %% by"
			+ " more than %d/255 at %.1f s (at least %.0f %%)") % [warning * 100.0, WARNING_PIXEL, warning_at,
			WARNING_SHARE * 100.0, mid * 100.0, SHOWN, mid_at, SHOWN_SHARE * 100.0])
	effect.get_parent().free()


## What the surface holds that an effect may touch: the Environment resource and its stored properties, the Sun's energy and
## colour, each MeshInstance3D's material_override outside the effect (the palms'), and the Sea's cut.
func world_state(surface: Node3D, effect: Node3D) -> Dictionary:
	var state := {}
	var world := surface.get_node_or_null(ENVIRONMENT) as WorldEnvironment
	if world != null:
		var environment := world.environment
		state["environment"] = environment
		if environment != null:
			for property in environment.get_property_list():
				if property.usage & PROPERTY_USAGE_STORAGE and not str(property.name).begins_with("resource_"):
					state["environment." + property.name] = environment.get(property.name)
	var sun := surface.get_node_or_null(SUN) as DirectionalLight3D
	if sun != null:
		state["sun.energy"] = sun.light_energy
		state["sun.colour"] = sun.light_color
	for node in surface.find_children("*", "MeshInstance3D", true, false):
		if not effect.is_ancestor_of(node):
			state["material:%s" % surface.get_path_to(node)] = (node as MeshInstance3D).material_override
	var sea := surface.get_node_or_null(SEA) as GeometryInstance3D
	if sea != null:
		state["sea.cut"] = sea.get_instance_shader_parameter(&"cut")
		state["sea.cut_angle"] = sea.get_instance_shader_parameter(&"cut_angle")
	return state


## The names of what differs between two world_state()s.
func state_differences(a: Dictionary, b: Dictionary) -> Array:
	var differing := []
	for key in a:
		if not b.has(key) or a[key] != b[key]:
			differing.append(key)
	for key in b:
		if not a.has(key):
			differing.append(key)
	return differing


## After Gone the frame is the one before Play() (the harness's same_frame), and what the effect touched is back: the world's
## Environment and sky, the Sun, the palms' materials. Guards: mid-Active the frame is not the one before Play(), and the
## effect's root is hidden at Gone.
func leaves_nothing(spec: Dictionary, test: String) -> void:
	var effect := await new_event(spec)
	if effect == null:
		check(false, test, "no spawn")
		return
	var surface := effect.get_parent() as Node3D
	var state := world_state(surface, effect)
	var before = await settled_shot()
	effect.Play()
	go_on(effect, spec.warning + spec.active / 2.0)
	var mid = await settled_shot()
	var drawn := not same_frame(before, mid)
	go_on(effect, total_of(spec))
	effect.Advance(1e-6)
	var gone = await settled_shot()
	var differing := state_differences(state, world_state(surface, effect))
	var same := same_frame(before, gone)
	check(drawn and same and differing.is_empty() and not effect.IsPlaying() and not effect.visible, test,
			"mid-run frame %s the one before Play(); at Gone the frame is %s it, playing %s, visible %s; the world differs in %s"
			% ["differs from" if drawn else "is", "the same as" if same else "not", effect.IsPlaying(), effect.visible,
			differing])
	surface.free()


## The largest change of any channel of any pixel from a to b, in 1/255.
func largest_change(a: Image, b: Image) -> int:
	var from = a.get_data()
	var to = b.get_data()
	var most := 0
	for at in range(0, from.size(), 4):
		most = maxi(most, maxi(absi(to[at] - from[at]), maxi(absi(to[at + 1] - from[at + 1]), absi(to[at + 2] - from[at + 2]))))
	return most


## Mid-Active reached in steps of 1/60 s and in one Advance (a second run, after Gone) gives frames within SEEK_TOLERANCE on
## every pixel. Guard: the frame is not the one before Play().
func seeks(spec: Dictionary, test: String) -> void:
	var effect := await new_event(spec)
	if effect == null:
		check(false, test, "no spawn")
		return
	var mid_at: float = spec.warning + spec.active / 2.0
	var before = await settled_shot()
	effect.Play()
	go_on(effect, mid_at)
	var stepped = await settled_shot()
	go_on(effect, total_of(spec))
	effect.Advance(1e-6)
	effect.Play()
	effect.Advance(mid_at)
	var sought = await settled_shot()
	var most := largest_change(stepped, sought)
	var drawn := not same_frame(before, stepped)
	check(most <= SEEK_TOLERANCE and drawn and absf(effect.RunTime - mid_at) < 1e-6, test,
			"stepping and seeking to %.1f s differ by up to %d/255 (within %d wanted); the stepped frame %s the one before Play()"
			% [mid_at, most, SEEK_TOLERANCE, "differs from" if drawn else "is"])
	effect.get_parent().free()


## With the warning disc hidden (its footprint is the only place red may be), no pixel the effect changes has a hue within
## RED_HUE degrees of ALERT's with a saturation above RED_SATURATION; each of these frames changed at least CHANGED_SHARE of
## its pixels from the one before Play(). Hiding the disc is stricter than excluding its footprint.
func only_the_disc_is_red(spec: Dictionary, test: String) -> void:
	var effect := await new_event(spec)
	if effect == null:
		check(false, test, "no spawn")
		return
	var times := [spec.warning - 1.0, spec.warning + 0.5, spec.warning + spec.active / 2.0,
			spec.warning + spec.active + 0.5]
	var from = (await settled_shot()).get_data()
	var disc := effect.find_child(DISC_NAME, true, false) as Node3D
	if disc != null:
		disc.visible = false
	effect.Play()
	var ok := true
	var seen := []
	for t: float in times:
		go_on(effect, t)
		var to = (await settled_shot()).get_data()
		var changed := 0
		var red := 0
		for at in range(0, to.size(), 4):
			var moved := maxi(maxi(absi(to[at] - from[at]), absi(to[at + 1] - from[at + 1])), absi(to[at + 2] - from[at + 2]))
			if moved <= 1:
				continue
			changed += 1
			var colour := Color8(to[at], to[at + 1], to[at + 2])
			var off := absf(fposmod(colour.h - ALERT.h + 0.5, 1.0) - 0.5) * 360.0
			red += 1 if off <= RED_HUE and colour.s > RED_SATURATION else 0
		var share := changed / (to.size() / 4.0)
		ok = ok and red == 0 and share >= CHANGED_SHARE
		seen.append("%.1f s: %d red of %.1f %% changed" % [t, red, share * 100.0])
	check(ok, test, "disc %s; %s" % ["hidden" if disc != null else "not found", "; ".join(seen)])
	effect.get_parent().free()
