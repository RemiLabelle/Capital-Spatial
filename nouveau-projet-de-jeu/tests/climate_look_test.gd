extends "res://tests/climate_harness.gd"
## Tests of how the climate effects look. Each measures one part's own contribution: the moment shot with the part
## shown and again with it hidden, every other child of the effect hidden in both, or shot against the frame before
## Play(). Here the sandstorm at Adam's ClimateSpawn1: its warning disc, seen from ABOVE m over the zone's centre,
## looking ABOVE_PITCH degrees down at it, the disc's height function, drawn by a probe
## (tests/climate_disc_probe.gdshader) against the run's reading, and its alpha, drawn by another
## (tests/climate_disc_alpha_probe.gdshader) against the preview's; its wall of sand, seen from straight above; its sky,
## from the eye; its haze and grit, from ABOVE; and its colours, from the eye:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_look_test.gd
## and again with --rendering-driver opengl3_angle.
## A pixel's approach to alert red is how much closer its colour came to ALERT, in RGB distance from 0 to 1, when the
## disc was shown; it moves toward red when that is at least RED_STEP. Adam's fogged sand is already as red as the alert
## red, so a rise of red alone cannot tell the disc. A frame's mean approach is that of its pixels.
## A sand pixel differs from the frame before Play() by more than SAND_STEP on a channel, and its colour lies in the
## sand window: a hue within SAND_HUES and a saturation within SAND_SATURATIONS. The wall runs from #cf9654 (32°, 0.59)
## to #f1d89a (43°, 0.36), and its light and emissive share scale its colour without turning it.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_the_disc_warns_in_red",
	"test_the_disc_settles_when_active",
	"test_the_disc_fades_out",
	"test_the_disc_follows_the_ground_and_sea",
	"test_the_disc_alpha_follows_the_run",
	"test_two_discs_lie_on_their_own_ground",
	"test_the_wall_closes_round_the_zone",
	"test_the_wall_starts_far_upwind",
	"test_the_sky_turns_ochre",
	"test_the_haze_and_grit_wait_for_the_storm",
	"test_only_the_disc_is_red",
]
const KIND := "sandstorm"
const SPAWN := "ClimateSpawn1"
const OTHER_SPAWN := "ClimateSpawn3" # a second storm's, on the same surface
const DISC := "WarningDisc"
const WALL := "Wall"
const HAZE := "Haze"
const GRIT := "Grit"
const DISC_PROBE := "res://tests/climate_disc_probe.gdshader"
const WARNING := 10.0 # s: the sandstorm's warning
const ACTIVE := 20.0 # s: its active phase
const TOTAL := 33.0 # s: its 10 + 20 + 3
const WARNING_AT := 5.0 # s: mid-warning, the fill pulsing and the rim bright
const ABOVE := 80.0 # m: the camera stands this far above the zone's centre, on its +Z side,
const ABOVE_PITCH := 60.0 # looking down this many degrees at it
const ALERT := Color(1.0, 0x3b / 255.0, 0x30 / 255.0) # #ff3b30, the disc's red
const RED_STEP := 0.05 # of RGB distance: a pixel this much closer to ALERT moves toward red
## A mean approach above this is the disc's: on ANGLE, two shots of one moment (see same_frame) read about 1e-7.
const SEEN := 1e-5
const SECTORS := 8
const SECTOR_SHARE := 0.02 # of a footprint sector's pixels, at least, move toward red
## Pixels each sector of the zone's footprint holds, at least: the guard that the camera sees the whole zone.
const SECTOR_PIXELS := 100
const POINTS := 64 # zone points the probe checks: climate_disc_probe.gdshader's POINTS
## The probe's view: a column a point. A SubViewport draws nothing below 2 pixels high.
const PROBE_VIEW := Vector2i(POINTS, 2)
const ZONE_RADIUS := 15.0 # m
const GOLDEN_ANGLE := 2.399963229728653 # rad: π·(3 − √5)
const LIFT := 0.13 # m: the disc lies this far above the ground or the sea
const PROBE_PLACES := [["adam", "ClimateSpawn1"], ["eve", "ClimateSpawn4"]]
const RELIEF := 0.5 # m: Adam's points span at least this much height, so that a flat place cannot pass
## The disc's alpha, checked by a probe at four moments of the run, on the fill and on the rim (alpha_moments): a column
## a check. Guard: with every wanted alpha off by ALPHA_OFF, no check is met.
const ALPHA_PROBE := "res://tests/climate_disc_alpha_probe.gdshader"
const ALPHA_CHECKS := 8 # climate_disc_alpha_probe.gdshader's CHECKS
const ALPHA_VIEW := Vector2i(ALPHA_CHECKS, 2)
const FADING_IN := 0.2 # s: half way through the disc's fade in, where smoothstep(0, 0.4, t) is 0.5
const CLEARING_AT := WARNING + ACTIVE + 1.5 # s: half way through the dissipation, where Clearing is 0.5
const ALPHA_OFF := 0.05

## The sand window.
const SAND_STEP := 20 # 255ths: a sand pixel moved more than this on a channel
const SAND_HUES := Vector2(25.0, 45.0) # degrees
const SAND_SATURATIONS := Vector2(0.25, 0.65)
## The wall closed: at CLOSED_AT, from STRAIGHT_ABOVE m over the zone's centre looking straight down, each of SECTORS
## sectors round the centre holds sand in the band of the screen within WALL_BAND of the wall's screen radius: that of
## a point WALL_RADIUS m from the centre and WALL_HEIGHT m up.
const CLOSED_AT := 10.0 # s: the end of the warning
const STRAIGHT_ABOVE := 80.0 # m
const WALL_RADIUS := 15.5 # m: the middle of the ring's 14-17 m
const WALL_HEIGHT := 6.0 # m: about the middle of the billows' heights, 1.7 to 10.7 m
const WALL_BAND := 0.25 # of the wall's screen radius, either way
const WALL_SHARE := 0.25 # of a sector's band, at least, is sand
## The wall rolling in: at ROLLING_AT, seen from straight above with the shot's width framing x FRAMED_X of the event
## frame, some sand lies more than UPWIND m upwind and none within ZONE_CLEAR m of the zone's edge. The eye stands as
## high as that frame asks, about 52 m: from 150 m up all of Adam lies past its fog's end, 140 m, and the shot is one
## flat fog colour.
const ROLLING_AT := 2.0 # s
const FRAMED_X := Vector2(-100.0, 20.0) # m
const UPWIND := 70.0 # m along −x
const ZONE_CLEAR := 20.0 # m
## The sky: at SKY_AT the top fifth of the eye's frame moves toward OCHRE by at least SKY_SHARE of the mood's sky-top
## share, K = 0.12 × Build + 0.42 × Strength = 0.54 (both 1). Guard: the frame's top fifth lies at least SKY_FAR from
## OCHRE before Play().
const SKY_AT := WARNING + 10.0
const OCHRE := Color("#d9a968")
const K := 0.54
const SKY_SHARE := 0.3
const SKY_FAR := 0.1 # of RGB distance
## The eye of the sky and colour tests stands downwind, on the event frame's +X, and looks upwind, the way the wall
## comes.
const EYE_AZIMUTH := PI / 2.0
## Haze and grit: none in the warning, at QUIET_AT; at SKY_AT they change at least HAZE_SHARE of the zone's footprint by
## more than a least significant bit.
const QUIET_AT := 5.0 # s
const HAZE_SHARE := 0.05
## Red: at RED_TIMES no pixel the storm changed, its disc hidden, has a hue within RED_HUE degrees of ALERT's with a
## saturation above RED_SATURATION. Guard: each of those frames moved at least CHANGED_SHARE of its pixels.
const RED_TIMES := [5.0, 10.0, 20.0, 31.0]
const RED_HUE := 10.0 # degrees
const RED_SATURATION := 0.5
const CHANGED_SHARE := 0.01


func _initialize() -> void:
	begin()
	await run(test_the_disc_warns_in_red)
	await run(test_the_disc_settles_when_active)
	await run(test_the_disc_fades_out)
	await run(test_the_disc_follows_the_ground_and_sea)
	await run(test_the_disc_alpha_follows_the_run)
	await run(test_two_discs_lie_on_their_own_ground)
	await run(test_the_wall_closes_round_the_zone)
	await run(test_the_wall_starts_far_upwind)
	await run(test_the_sky_turns_ochre)
	await run(test_the_haze_and_grit_wait_for_the_storm)
	await run(test_only_the_disc_is_red)
	finish(TESTS)


## At WARNING_AT, in each of SECTORS sectors of the zone's footprint (the pixels that show the ground within ZONE_RADIUS
## of the zone's centre), at least SECTOR_SHARE of the pixels move toward red: the disc lies all round the centre.
## Guard: each sector holds at least SECTOR_PIXELS pixels.
func test_the_disc_warns_in_red() -> void:
	var storm := await played_storm()
	if not holds(storm, [DISC], "test_the_disc_warns_in_red"):
		return
	var shots := await part_shots(storm, [DISC], WARNING_AT)
	var tally := sector_tally(footprint(storm, shots[0].get_size()), approaches(shots[0], shots[1]))
	var held: Array = tally[0]
	var moved: Array = tally[1]
	var shares := range(SECTORS).map(func(sector: int) -> float: return moved[sector] / float(maxi(held[sector], 1)))
	var seen := held.all(func(count: int) -> bool: return count >= SECTOR_PIXELS)
	var red := shares.all(func(share: float) -> bool: return share >= SECTOR_SHARE)
	check(seen and red, "test_the_disc_warns_in_red",
			"at %.0f s the footprint's sectors hold %s pixels, of which %s move toward red" % [WARNING_AT, held,
			", ".join(shares.map(func(share: float) -> String: return "%.0f %%" % (share * 100.0)))])
	storm.get_parent().free()


## From 0.3 s before the storm the disc settles to a faint fill and rim: at WARNING + 2 s its mean approach to red is
## lower than at WARNING_AT, and above SEEN. A smoke check only: from 10 s the storm's mood thickens Adam's fog about
## sevenfold, which alone lowers the approach as much, so this picture cannot tell a disc that never settles.
## test_the_disc_alpha_follows_the_run pins the settling.
func test_the_disc_settles_when_active() -> void:
	var storm := await played_storm()
	if not holds(storm, [DISC], "test_the_disc_settles_when_active"):
		return
	var warning_shots := await part_shots(storm, [DISC], WARNING_AT)
	var active_shots := await part_shots(storm, [DISC], WARNING + 2.0)
	var warning := mean_approach(warning_shots[0], warning_shots[1])
	var active := mean_approach(active_shots[0], active_shots[1])
	check(active > SEEN and active < warning, "test_the_disc_settles_when_active",
			"the mean approach to red is %.6f at %.0f s, %.6f at %.0f s" % [warning, WARNING_AT, active, WARNING + 2.0])
	storm.get_parent().free()


## The disc fades out over dissipation and is gone before the run ends: at TOTAL − 0.05 s the frame with it is the
## frame without it. Guard: at WARNING + ACTIVE + 0.5 s, dissipating, its mean approach to red is above SEEN.
func test_the_disc_fades_out() -> void:
	var storm := await played_storm()
	if not holds(storm, [DISC], "test_the_disc_fades_out"):
		return
	var fading_at := WARNING + ACTIVE + 0.5
	var fading_shots := await part_shots(storm, [DISC], fading_at)
	var ending_shots := await part_shots(storm, [DISC], TOTAL - 0.05)
	var fading := mean_approach(fading_shots[0], fading_shots[1])
	var gone := same_frame(ending_shots[0], ending_shots[1])
	check(fading > SEEN and gone, "test_the_disc_fades_out",
			"the mean approach to red is %.6f at %.1f s; at %.2f s the frame with the disc is %s the frame without" % [
			fading, fading_at, TOTAL - 0.05, "the same as" if gone else "not"])
	storm.get_parent().free()


## At POINTS points of the zone the disc's height function, drawn by the probe with the run's ground and sea, is the
## reading's ground or the sea's level, whichever is higher, plus LIFT, within the probe's 0.03 m: on Adam's dunes at
## ClimateSpawn1 and on Ève's waterline at ClimateSpawn4. Guards: without the lift no point is within it; Adam's
## points span at least RELIEF of height; on Ève some points lie under the sea and some above it.
func test_the_disc_follows_the_ground_and_sea() -> void:
	var ok := true
	var seen := []
	for place: Array in PROBE_PLACES:
		var probe := material_of_file(DISC_PROBE, {&"points": zone_points()})
		var storm := await played_storm(probe, place[0], place[1])
		var surface := storm.get_parent() as Node3D
		var sea := sea_level(surface, storm)
		var grounds := Array(zone_points()).map(func(point: Vector2) -> float: return storm.ReadingHeightAt(point))
		var resting := grounds.map(func(ground: float) -> float: return maxf(ground, sea))
		var view := new_view(PROBE_VIEW, [Camera3D.new(), probe_quad(probe)])
		probe.set_shader_parameter(&"wanted", PackedFloat32Array(resting.map(func(h: float) -> float: return h + LIFT)))
		var lifted := white_columns(await shot_of(view)).size()
		probe.set_shader_parameter(&"wanted", PackedFloat32Array(resting))
		var unlifted := white_columns(await shot_of(view)).size()
		var under_sea := grounds.filter(func(ground: float) -> bool: return ground < sea).size()
		var relief: float = grounds.max() - grounds.min()
		var placed := (under_sea > 0 and under_sea < POINTS) if is_finite(sea) else relief >= RELIEF
		ok = ok and lifted == POINTS and unlifted == 0 and placed
		seen.append("%s %s: %d of %d white, %d without the lift; heights %.2f to %.2f m, %d points under the sea" % [
				place[0], place[1], lifted, POINTS, unlifted, grounds.min(), grounds.max(), under_sea])
		view.free()
		surface.free()
	check(ok, "test_the_disc_follows_the_ground_and_sea", "; ".join(seen))


## The disc's alpha (warning_disc.gdshaderinc's disc_alpha), drawn by a probe with the run's curves and phases, is the
## preview's within the probe's 0.002 on the fill and on the rim at each of alpha_moments(), times its fade terms:
## (1 − Clearing(t)) and smoothstep(0, 0.4, t). Mid-warning the fill pulses and the rim is bright; at WARNING + 2 s
## both have settled; at FADING_IN they are half faded in; at CLEARING_AT, half cleared. Guard: with every wanted alpha
## off by ALPHA_OFF, no check is met.
func test_the_disc_alpha_follows_the_run() -> void:
	var probe := material_of_file(ALPHA_PROBE, {})
	var storm := await played_storm(probe)
	var moments := PackedVector2Array()
	var wanted := PackedFloat32Array()
	var seen := []
	for moment: Array in alpha_moments():
		var t: float = moment[0]
		var fade := (1.0 - clearing(t)) * smoothstep(0.0, 0.4, t)
		for rim in 2:
			moments.append(Vector2(t, rim))
			wanted.append(moment[1 + rim] * fade)
		seen.append("%.1f s: fill %.4f, rim %.4f" % [t, wanted[-2], wanted[-1]])
	probe.set_shader_parameter(&"moments", moments)
	probe.set_shader_parameter(&"wanted", wanted)
	var view := new_view(ALPHA_VIEW, [Camera3D.new(), probe_quad(probe)])
	var met := white_columns(await shot_of(view))
	var off := PackedFloat32Array(Array(wanted).map(func(alpha: float) -> float: return alpha + ALPHA_OFF))
	probe.set_shader_parameter(&"wanted", off)
	var met_off := white_columns(await shot_of(view))
	check(met.size() == ALPHA_CHECKS and met_off.is_empty(), "test_the_disc_alpha_follows_the_run",
			"checks met %s of %d (fill then rim at each moment), %d with the wanted alphas off by %.2f; wanted %s" % [
			met, ALPHA_CHECKS, met_off.size(), ALPHA_OFF, "; ".join(seen)])
	view.free()
	storm.get_parent().free()


## Two storms played on one surface draw their discs with materials of their own, each holding its own run's ground:
## one material shared by both would lay both discs on the ground of the storm played last.
func test_two_discs_lie_on_their_own_ground() -> void:
	var surface := await new_surface("adam")
	var storms := [new_effect(surface, KIND, SPAWN), new_effect(surface, KIND, OTHER_SPAWN)]
	var materials := []
	for storm: Node3D in storms:
		var disc := storm.get_node_or_null(DISC) as GeometryInstance3D
		materials.append(disc.material_override as ShaderMaterial if disc else null)
	if materials.has(null):
		check(false, "test_two_discs_lie_on_their_own_ground", "a sandstorm has no %s with a ShaderMaterial" % DISC)
		surface.free()
		return
	for storm: Node3D in storms:
		storm.Play()
	var grounds := materials.map(func(material: ShaderMaterial) -> Variant:
			return material.get_shader_parameter(&"zone_heights"))
	var own: bool = materials[0] != materials[1]
	var apart: bool = grounds[0] != grounds[1] and not grounds.has(null)
	check(own and apart, "test_two_discs_lie_on_their_own_ground", "the discs draw with %s, holding %s" % [
			"two materials" if own else "one material", "two grounds" if apart else "one ground or none"])
	surface.free()


## At the end of the warning the wall has closed round the zone: seen from STRAIGHT_ABOVE m, with every other child of
## the storm hidden, each of SECTORS sectors round the centre has sand on at least WALL_SHARE of its pixels in the band
## within WALL_BAND of the wall's screen radius. Guard: each sector's band holds at least SECTOR_PIXELS pixels.
func test_the_wall_closes_round_the_zone() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	look_straight_down(storm, STRAIGHT_ABOVE)
	var before := await settled_shot()
	show_only(storm, [WALL])
	run_to(storm, CLOSED_AT)
	var closed := await settled_shot()
	var sand := sand_mask(before, closed)
	var centre := Vector2(pixel_over(surface, storm.to_global(Vector3.UP * WALL_HEIGHT), closed))
	var on_wall := storm.to_global(Vector3(WALL_RADIUS, WALL_HEIGHT, 0.0))
	var radius := Vector2(pixel_over(surface, on_wall, closed)).distance_to(centre)
	var held := []
	held.resize(SECTORS)
	held.fill(0)
	var sandy := held.duplicate()
	for y in closed.get_height():
		for x in closed.get_width():
			var off := Vector2(x, y) + Vector2(0.5, 0.5) - centre
			if absf(off.length() - radius) > WALL_BAND * radius:
				continue
			var sector := posmod(floori((off.angle() + PI) / TAU * SECTORS), SECTORS)
			held[sector] += 1
			sandy[sector] += sand[y * closed.get_width() + x]
	var shares := range(SECTORS).map(func(sector: int) -> float: return sandy[sector] / float(maxi(held[sector], 1)))
	var seen := held.all(func(count: int) -> bool: return count >= SECTOR_PIXELS)
	var closed_round := shares.all(func(share: float) -> bool: return share >= WALL_SHARE)
	check(seen and closed_round, "test_the_wall_closes_round_the_zone",
			"at %.0f s the band round %.0f px holds %s pixels a sector, of which %s are sand" % [CLOSED_AT, radius,
			held, ", ".join(shares.map(func(share: float) -> String: return "%.0f %%" % (share * 100.0)))])
	surface.free()


## Two seconds in, the wall is still far upwind: seen from straight above, framing x FRAMED_X, with every other child of
## the storm hidden, no sand pixel lies within ZONE_CLEAR m of the zone's edge. Guard: some lies more than UPWIND m
## upwind. A pixel lies where its view ray meets the level WALL_HEIGHT m above the root, the billows' middle height.
func test_the_wall_starts_far_upwind() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	var height := frame_from_above(storm, FRAMED_X.x, FRAMED_X.y)
	var before := await settled_shot()
	show_only(storm, [WALL])
	run_to(storm, ROLLING_AT)
	var rolling := await settled_shot()
	var sand := sand_mask(before, rolling)
	var far := 0
	var near := 0
	var nearest := INF
	for i in sand.size():
		if sand[i] == 0:
			continue
		var point: Variant = point_at_level(storm, Vector2(i % rolling.get_width(), i / rolling.get_width()),
				rolling.get_size(), WALL_HEIGHT)
		if point == null:
			continue
		var from_centre := Vector2(point.x, point.z).length()
		nearest = minf(nearest, from_centre)
		far += 1 if point.x < -UPWIND else 0
		near += 1 if from_centre < ZONE_RADIUS + ZONE_CLEAR else 0
	check(far > 0 and near == 0, "test_the_wall_starts_far_upwind",
			("from %.0f m up, at %.0f s %d sand pixels lie more than %.0f m upwind and %d within %.0f m of the"
			+ " zone; the nearest %.1f m from its centre") % [height, ROLLING_AT, far, UPWIND, near, ZONE_CLEAR,
			nearest])
	surface.free()


## At SKY_AT, every child of the storm hidden, the mean colour of the top fifth of the eye's frame has moved toward
## OCHRE by at least SKY_SHARE of K from the frame before Play(): the share of the way it moved is its move along the
## line to OCHRE over that line's length. Guard: before Play() it lay at least SKY_FAR from OCHRE.
func test_the_sky_turns_ochre() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	var before := top_fifth(await settled_shot())
	show_only(storm, [])
	run_to(storm, SKY_AT)
	var tinted := top_fifth(await settled_shot())
	var ochre := Vector3(OCHRE.r, OCHRE.g, OCHRE.b)
	var way := ochre - before
	var share := (tinted - before).dot(way) / maxf(way.length_squared(), 1e-9)
	check(way.length() >= SKY_FAR and share >= SKY_SHARE * K, "test_the_sky_turns_ochre",
			"the top fifth went from %s to %s, %.0f %% of the way to ochre (at least %.0f %% wanted)"
			% [before, tinted, share * 100.0, SKY_SHARE * K * 100.0])
	surface.free()


## The haze and the grit wait for the storm: at QUIET_AT, in the warning, the frame with them is the frame without them;
## at SKY_AT they change at least HAZE_SHARE of the zone's footprint by more than a least significant bit. Every other
## child of the storm is hidden.
func test_the_haze_and_grit_wait_for_the_storm() -> void:
	var storm := await played_storm()
	if not holds(storm, [HAZE, GRIT], "test_the_haze_and_grit_wait_for_the_storm"):
		return
	var quiet := await part_shots(storm, [HAZE, GRIT], QUIET_AT)
	var storming := await part_shots(storm, [HAZE, GRIT], SKY_AT)
	var waited := same_frame(quiet[0], quiet[1])
	var zone := footprint(storm, storming[0].get_size())
	var held := 0
	var changed := 0
	var hidden: PackedByteArray = storming[0].get_data()
	var shown: PackedByteArray = storming[1].get_data()
	for i in zone.size():
		if zone[i] < 0:
			continue
		held += 1
		changed += 1 if moved_by(hidden, shown, 4 * i) > 1 else 0
	var share := changed / float(maxi(held, 1))
	check(waited and share >= HAZE_SHARE, "test_the_haze_and_grit_wait_for_the_storm",
			("at %.0f s the frame with them is %s the frame without; at %.0f s they change %.1f %% of the zone's %d"
			+ " pixels") % [QUIET_AT, "the same as" if waited else "not", SKY_AT, share * 100.0, held])
	storm.get_parent().free()


## With its disc hidden, no pixel the storm changes at RED_TIMES has a hue within RED_HUE degrees of ALERT's with a
## saturation above RED_SATURATION: red is the disc's alone. Guard: each frame changed at least CHANGED_SHARE of its
## pixels from the one before Play().
func test_only_the_disc_is_red() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	place_eye(storm, EYE_AZIMUTH)
	var before := await settled_shot()
	var from := before.get_data()
	if storm.has_node(DISC):
		hide(storm, [DISC])
	storm.Play()
	var ok := true
	var seen := []
	for t: float in RED_TIMES:
		go_on(storm, t)
		var to := (await settled_shot()).get_data()
		var changed := 0
		var red := 0
		for at in range(0, to.size(), 4):
			if moved_by(from, to, at) <= 1:
				continue
			changed += 1
			var colour := Color8(to[at], to[at + 1], to[at + 2])
			var off := absf(fposmod(colour.h - ALERT.h + 0.5, 1.0) - 0.5) * 360.0
			red += 1 if off <= RED_HUE and colour.s > RED_SATURATION else 0
		var share := changed / (to.size() / 4.0)
		ok = ok and red == 0 and share >= CHANGED_SHARE
		seen.append("%.0f s: %d red of %.1f %% changed" % [t, red, share * 100.0])
	check(ok, "test_only_the_disc_is_red", "; ".join(seen))
	surface.free()


## The sandstorm at the spawn of the planet's surface, played, the surface's Eye looking down at it (look_down_at); its
## surface is its parent. A probe's material, when given, is held by a node under the storm, so that Play() sends the
## probe the run's uniforms as it sends the disc.
func played_storm(probe: ShaderMaterial = null, planet := "adam", spawn := SPAWN) -> Node3D:
	var surface := await new_surface(planet)
	var storm := new_effect(surface, KIND, spawn)
	if probe:
		var holder := MeshInstance3D.new()
		holder.material_override = probe
		storm.add_child(holder)
	look_down_at(storm)
	storm.Play()
	return storm


## Whether the storm holds every part named. When it does not, the test fails and the storm's surface is freed.
func holds(storm: Node3D, parts: Array, test: String) -> bool:
	if parts.all(func(part: String) -> bool: return storm.has_node(part)):
		return true
	check(false, test, "the sandstorm has no %s" % " or no ".join(parts))
	storm.get_parent().free()
	return false


## Puts the surface's Eye ABOVE m over the effect's root, on its +Z side, looking ABOVE_PITCH degrees down at it.
func look_down_at(effect: Node3D) -> void:
	var centre := effect.global_position
	look(effect.get_parent() as Node3D, centre + Vector3(0.0, ABOVE, ABOVE / tan(deg_to_rad(ABOVE_PITCH))), centre)


## Hides every child of the effect but those named.
func show_only(effect: Node3D, kept: Array) -> void:
	hide(effect, effect.get_children().map(func(child: Node) -> String: return child.name).filter(
			func(name: String) -> bool: return not kept.has(name)))


## The playing effect taken on to run time t and shot twice, with the parts named hidden then shown, every other child
## of the effect hidden: [without, with]. The effect holds the parts (see holds).
func part_shots(effect: Node3D, parts: Array, t: float) -> Array:
	show_only(effect, parts)
	go_on(effect, t)
	for part: String in parts:
		(effect.get_node(part) as Node3D).visible = false
	var without := await settled_shot()
	for part: String in parts:
		(effect.get_node(part) as Node3D).visible = true
	return [without, await settled_shot()]


## Which pixels of `after` are sand, one byte a pixel, 1 for sand: those that moved from `before` by more than
## SAND_STEP on a channel and whose colour lies in the sand window.
func sand_mask(before: Image, after: Image) -> PackedByteArray:
	var from := before.get_data()
	var to := after.get_data()
	var sand := PackedByteArray()
	sand.resize(from.size() / 4)
	for i in sand.size():
		var at := 4 * i
		if moved_by(from, to, at) <= SAND_STEP:
			continue
		var colour := Color8(to[at], to[at + 1], to[at + 2])
		var hue := colour.h * 360.0
		if hue >= SAND_HUES.x and hue <= SAND_HUES.y and colour.s >= SAND_SATURATIONS.x \
				and colour.s <= SAND_SATURATIONS.y:
			sand[i] = 1
	return sand


## How far, in 255ths, the RGBA8 pixel whose red is at byte `at` moved from `from` to `to` on its most moved channel.
func moved_by(from: PackedByteArray, to: PackedByteArray, at: int) -> int:
	return maxi(maxi(absi(to[at] - from[at]), absi(to[at + 1] - from[at + 1])), absi(to[at + 2] - from[at + 2]))


## The mean colour of the top fifth of the image's rows.
func top_fifth(image: Image) -> Vector3:
	var data := image.get_data()
	var rows := image.get_height() / 5
	var total := Vector3.ZERO
	for at in range(0, rows * image.get_width() * 4, 4):
		total += Vector3(data[at], data[at + 1], data[at + 2])
	return total / (rows * image.get_width() * 255.0)


## How much closer to ALERT each pixel came from a to b: its RGB distance to ALERT in a less its distance in b, at
## most √3 either way.
func approaches(a: Image, b: Image) -> PackedFloat32Array:
	var from := a.get_data()
	var to := b.get_data()
	var closer := PackedFloat32Array()
	closer.resize(from.size() / 4)
	for i in closer.size():
		closer[i] = alert_distance(from, 4 * i) - alert_distance(to, 4 * i)
	return closer


## The RGB distance to ALERT of the RGBA8 pixel whose red is bytes[at].
func alert_distance(bytes: PackedByteArray, at: int) -> float:
	var colour := Vector3(bytes[at], bytes[at + 1], bytes[at + 2]) / 255.0
	return colour.distance_to(Vector3(ALERT.r, ALERT.g, ALERT.b))


## The frame's mean approach to ALERT from a to b.
func mean_approach(a: Image, b: Image) -> float:
	var closer := approaches(a, b)
	var total := 0.0
	for approach in closer:
		total += approach
	return total / closer.size()


## For each pixel of a shot of this size through the surface's Eye, the sector of the zone's footprint it shows: where
## its view ray meets the root's level (point_at_level), when that lies within ZONE_RADIUS of the root, the sector of
## that point, from 0 to SECTORS − 1, turning from the event frame's −X through −Z; −1 elsewhere.
func footprint(effect: Node3D, size: Vector2i) -> PackedInt32Array:
	var sectors := PackedInt32Array()
	sectors.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var point: Variant = point_at_level(effect, Vector2(x, y), size)
			var sector := -1
			if point != null and Vector2(point.x, point.z).length() <= ZONE_RADIUS:
				sector = posmod(floori((atan2(point.z, point.x) + PI) / TAU * SECTORS), SECTORS)
			sectors[y * size.x + x] = sector
	return sectors


## Where the view ray through the middle of pixel (x, y) of a shot of this size, through the surface's Eye, meets the
## level `height` m above the effect's root, in the event frame; null when it never does. The window stretches its
## canvas, so the shot's pixels are scaled to the canvas the camera's rays are cast from.
func point_at_level(effect: Node3D, pixel: Vector2, size: Vector2i, height := 0.0) -> Variant:
	var eye: Camera3D = (effect.get_parent() as Node3D).get_node("Eye")
	var at := (pixel + Vector2(0.5, 0.5)) * root.get_visible_rect().size / Vector2(size)
	var level := Plane(effect.global_basis.y.normalized(), effect.to_global(Vector3.UP * height))
	var hit: Variant = level.intersects_ray(eye.project_ray_origin(at), eye.project_ray_normal(at))
	return effect.to_local(hit) if hit != null else null


## For the SECTORS sectors of a footprint, [how many pixels each holds, how many of those moved toward red], from the
## pixels' approaches to ALERT.
func sector_tally(sectors: PackedInt32Array, closer: PackedFloat32Array) -> Array:
	var held := []
	held.resize(SECTORS)
	held.fill(0)
	var moved := held.duplicate()
	for i in sectors.size():
		if sectors[i] < 0:
			continue
		held[sectors[i]] += 1
		if closer[i] >= RED_STEP:
			moved[sectors[i]] += 1
	return [held, moved]


## POINTS points spread evenly over the zone, a sunflower's seeds: point i at ZONE_RADIUS·√((i + ½) / POINTS) from
## the centre, turned i golden angles.
func zone_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in POINTS:
		var turn := i * GOLDEN_ANGLE
		points.append(Vector2(cos(turn), sin(turn)) * ZONE_RADIUS * sqrt((i + 0.5) / POINTS))
	return points


## The Sea's height above the effect's root, from the surface's own Land/Sea; minus infinity with no sea.
func sea_level(surface: Node3D, effect: Node3D) -> float:
	var sea := surface.get_node_or_null("Land/Sea") as Node3D
	return sea.global_position.y - effect.global_position.y if sea else -INF


## A 2 × 2 quad drawn by the probe, which stretches it over its whole view. It stands in front of the view's camera,
## so that the camera does not cull it.
func probe_quad(material: ShaderMaterial) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	quad.mesh = mesh
	quad.material_override = material
	quad.position = Vector3(0.0, 0.0, -2.0)
	return quad


## The columns of the image that are white all the way down, their pixels' red above one half, in order.
func white_columns(image: Image) -> Array:
	return range(image.get_width()).filter(func(x: int) -> bool:
		return range(image.get_height()).all(func(y: int) -> bool: return image.get_pixel(x, y).r > 0.5))


## The moments at which the probe checks the disc's alpha, each [t, fill, rim], the fill and the rim as the preview's
## lines 600-601 give them before the fade terms. Mid-warning the fill pulses, 0.25 + 0.08·sin(5t), and the rim is 0.9;
## from WARNING + 1.2 s they have settled to 0.07 and 0.38.
func alpha_moments() -> Array:
	var pulse := func(t: float) -> float: return 0.25 + 0.08 * sin(5.0 * t)
	return [[WARNING_AT, pulse.call(WARNING_AT), 0.9], [WARNING + 2.0, 0.07, 0.38],
			[FADING_IN, pulse.call(FADING_IN), 0.9], [CLEARING_AT, 0.07, 0.38]]


## The run's Clearing at t, as EventTimeline has it: 0 until the dissipation starts, then rising evenly to 1 at TOTAL.
func clearing(t: float) -> float:
	return clampf((t - WARNING - ACTIVE) / (TOTAL - WARNING - ACTIVE), 0.0, 1.0)
