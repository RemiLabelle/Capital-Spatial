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
## Then the tidal wave at Ève's ClimateSpawn4, from its own eye (place_eye at WAVE_AZIMUTH) unless a test says otherwise:
## its draw-back, its crest over the zone, its flood and the draining of it, its spray and mist, its lean on the palms, its
## water's underside, a sprite hidden under the flood, that red is the disc's alone, and a wave by the edge of the ground
## at ClimateSpawn6. Its constants (WAVE_*, and those of each measure) stand after the storm's.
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
	"test_the_sea_draws_back_before_the_wave",
	"test_the_crest_stands_8_metres_at_the_zone",
	"test_the_flood_covers_the_zone",
	"test_the_zone_is_drained_at_gone",
	"test_spray_flies_off_the_crest",
	"test_the_spray_and_mist_wait_for_the_crash",
	"test_palms_lean_landward_as_the_wave_hits",
	"test_from_under_the_flood_the_water_shows_its_underside",
	"test_spray_under_the_flood_is_hidden",
	"test_only_the_disc_is_red_in_the_wave",
	"test_a_wave_by_the_edge_of_the_ground_draws_cleanly",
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
const RED_STEP := 0.05 # of RGB distance: a pixel this much closer to ALERT (the harness's) moves toward red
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

## The tidal wave, at Ève's ClimateSpawn4 on the waterline, seen by the wave's own eye (place_eye at WAVE_AZIMUTH, on the
## shore outside the flood) unless a test says otherwise. Its warning is WARNING (10 s) too; it is active for WAVE_ACTIVE
## and over at WAVE_TOTAL. Each look measure compares the frame with a part shown against the same frame with it hidden,
## or against the frame before Play(). Each first asserts that the frame is not trivial.
const WAVE_KIND := "tidal_wave"
const WAVE_SPAWN := "ClimateSpawn4"
const EDGE_SPAWN := "ClimateSpawn6" # a spawn near the edge of Ève's ground
const WAVE_AZIMUTH := -0.8 # rad
const WAVE_ACTIVE := 15.0 # s
const WAVE_TOTAL := 28.0 # s: its 10 + 15 + 3
const WAVE_RED_TIMES := [WARNING - 1.0, WARNING + 0.5, WARNING + 2.0, WARNING + 10.0, WARNING + WAVE_ACTIVE + 0.5]
const SPRAY := "Spray"
const MIST := "Mist"
## The draw-back: at DRAW_BACK_AT (1.4 m of it) at least WET_PIXELS pixels that had a sea hue before Play() show wet sand,
## a hue within WET_HUES with a saturation of at least WET_SATURATION. Guard: at least SEA_SEEN of the frame before Play()
## has a sea hue. The wave's own eye (place_eye) stands 28 m inland, behind the grass, and sees the sea only as a band at the
## horizon, far past the draw-back: 0 pixels show sand. The nearest camera that sees the beach is the player's eye on the
## spawn, EYE_HEIGHT above it, looking at the lagoon DRAW_LOOK m out to sea.
const DRAW_BACK_AT := 7.0 # s
const DRAW_LOOK := 10.0 # m
const WET_HUES := Vector2(30.0, 50.0) # degrees
const WET_SATURATION := 0.15
const WET_PIXELS := 500
const SEA_SEEN := 0.05
## The crest: at CREST_AT (it stands over the zone's centre) the highest foam-white pixel within CREST_COLUMNS columns of
## the zone centre's column is CREST_WANTED m above the waterline, within CREST_TOLERANCE, by the camera's projection of the
## pixel's top edge (the surface lies between its centre and the one above's). A pixel is foam-white when each channel is at
## least FOAM_LEVEL (255ths) and it moved from the frame before Play(). The water's grid is 1.5 m fine, so its apex is a
## vertex that the diagonals cut down: the pixel stands 7.3 to 7.5 m, inside the tolerance.
const CREST_AT := WARNING + 0.78 # s
const CREST_WANTED := 7.8 # m
const CREST_TOLERANCE := 0.5 # m
const CREST_COLUMNS := 3
const FOAM_LEVEL := 200
const HEIGHT_STEP := 0.01 # m
const HEIGHT_REACH := 14.0 # m
## The flood: the ground point at FLOOD_POINT, shore frame (x seaward, z along the shore), is not water before Play() or at
## QUIET_AT, is water at FLOOD_AT, is dry again at TOTAL − 0.05 s (Guard: water at DRAINING_AT) and after Gone the frame
## is the frame before Play(). Its pixel is water when the mean colour of its 3 × 3 pixels has a sea hue and a saturation
## of at least WATER_SATURATION.
const FLOOD_POINT := Vector2(-6.0, 0.0) # m
const FLOOD_AT := WARNING + 10.0 # s
const DRAINING_AT := WARNING + WAVE_ACTIVE + 0.5 # s
const WATER_SATURATION := 0.2
## The spray: at SPRAY_AT, spray pixels (those it moves by more than CHANGED) exist above the crest line, the screen row of
## the crest's top over the zone's centre, at least SPRAY_PIXELS of them; at CALM_AT, none. At CALM_AT the frame is the same
## with the spray and the mist shown or hidden; at CRASH_AT it is not.
const SPRAY_AT := WARNING + 0.5 # s
const SPRAY_PIXELS := 10
const CALM_AT := 9.0 # s
const CRASH_AT := WARNING + 1.0 # s
const CREST_ALONG_AT_SPRAY := 2.5 # m: 7 − 9 × 0.5
const CREST_HEIGHT_AT_SPRAY := 8.0 # m
## The palms in reach: at LEAN_AT (the lean's peak) the crown of each palm that shows PALM_SEEN pixels or more (a palm
## alone in the frame, its shadow off: see PALM_PIXEL) has moved at least CROWN_MOVES px landward on the screen since the
## start of the run, the base (its lowest BASE_ROWS rows) less than BASE_STILL px; at LEAN_BACK both are within
## BACK_WITHIN px. The crown is the top CROWN_SHARE of its rows. A palm cut by the frame's edge is left out, and so is the
## base of a palm that something hides at its foot, whose lowest row lies more than BASE_HIDDEN px above its origin's.
## Guard: at least PALMS_COUNTED palms are seen, and the bases of at least PALMS_COUNTED of them.
const LEAN_AT := WARNING + 1.4 # s
const LEAN_BACK := WARNING + 4.0 # s
const PALM_SEEN := 100
const CROWN_MOVES := 3.0 # px
const BASE_STILL := 2.0 # px
const BASE_HIDDEN := 3.0 # px
const BACK_WITHIN := 1.0 # px
const PALMS_COUNTED := 3
const PALM_MIDDLE := 3.5 # m above a palm's origin
## Under the flood: at FLOOD_AT, from the ground UNDER_AT m (shore frame x) inland of the waterline's zone centre, eye
## EYE_HEIGHT above it, looking seaward and UNDER_PITCH degrees up, at least UNDER_SHARE of the top third is within
## UNDER_TOLERANCE (255ths) of DEEP, and no pixel whose ray goes up shows the sky: the sky is what the frame shows with the
## water hidden, to within SKY_MATCH.
const UNDER_X := -1.0 # m
const UNDER_PITCH := 30.0 # degrees
const DEEP := Color("#05477A")
const UNDER_TOLERANCE := 12
const UNDER_SHARE := 0.5
const SKY_MATCH := 6
## Spray under the flood: at BURIED_AT a magenta sprite BURIED_SIZE m across, BURIED m under the flood's surface at
## BURIED_POINT (shore frame), seen from BURIED_EYE metres above and behind it, covers no pixel. Guard: with the water
## hidden it covers some. The flood's surface stands FLOOD_LEVEL ± FLOOD_SLOSH above the sea (water.gdshaderinc).
const BURIED_AT := WARNING + 3.0 # s
const BURIED_POINT := Vector2(-3.0, 0.0) # m
const BURIED := 0.5 # m
const BURIED_SIZE := 0.6 # m
const BURIED_EYE := Vector3(0.0, 8.0, 6.0) # m from the sprite
const FLOOD_LEVEL := 2.5 # m
const FLOOD_SLOSH := 0.22 # m
## The wave by the edge of the ground, at EDGE_SPAWN: its seaward side is within EDGE_SEAWARD degrees of (+1, +1) in the
## event frame; at EDGE_AT, seen from EDGE_ABOVE m up on the sea's side looking EDGE_PITCH degrees down at it, the pixels
## that show the sea's level inside the footprint past x = EDGE_X in the world, EDGE_PIXELS at least, have the colour of
## the sea there: the median of each channel is within EDGE_WITHIN (255ths) of the frame before Play()'s. Not each pixel: at
## W + 0.5 the ripples are at full height, so the sun's glints lie elsewhere on the patch (only 76 % of the pixels are
## within 6/255 and 84 % within 12/255), but the deep blue between them is the sea's. Guard: with the water hidden the
## median is more than EDGE_WITHIN off, as well as the cut guard.
const EDGE_SEAWARD := 45.0 # degrees
const EDGE_AT := WARNING + 0.5 # s
const EDGE_ABOVE := 80.0 # m
const EDGE_PITCH := 60.0 # degrees
const EDGE_X := 100.0 # m
const EDGE_WITHIN := 6
## And per pixel: at least EDGE_SHARE of those pixels have every channel within EDGE_SHARE_WITHIN (255ths) of the frame before
## Play()'s (measured 84 % within 12/255), so a patch wrong on half of that region fails even with the right median. Guard:
## with the water hidden fewer than EDGE_SHARE do.
const EDGE_SHARE := 0.70
const EDGE_SHARE_WITHIN := 12
const EDGE_PIXELS := 100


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
	await run(test_the_sea_draws_back_before_the_wave)
	await run(test_the_crest_stands_8_metres_at_the_zone)
	await run(test_the_flood_covers_the_zone)
	await run(test_the_zone_is_drained_at_gone)
	await run(test_spray_flies_off_the_crest)
	await run(test_the_spray_and_mist_wait_for_the_crash)
	await run(test_palms_lean_landward_as_the_wave_hits)
	await run(test_from_under_the_flood_the_water_shows_its_underside)
	await run(test_spray_under_the_flood_is_hidden)
	await run(test_only_the_disc_is_red_in_the_wave)
	await run(test_a_wave_by_the_edge_of_the_ground_draws_cleanly)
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
	var result: Array = await red_check(storm, RED_TIMES)
	check(result[0], "test_only_the_disc_is_red", result[1])
	surface.free()


## With its disc hidden, no pixel the effect changes at each of `times` has a hue within RED_HUE degrees of ALERT's with a
## saturation above RED_SATURATION, and each of those frames changed at least CHANGED_SHARE of its pixels from the one
## before Play(), through the Eye as it stands: [whether it holds, what it saw].
func red_check(effect: Node3D, times: Array) -> Array:
	var from := (await settled_shot()).get_data()
	if effect.has_node(DISC):
		hide(effect, [DISC])
	effect.Play()
	var ok := true
	var seen := []
	for t: float in times:
		go_on(effect, t)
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
	return [ok, "; ".join(seen)]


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


## The sea draws back off the beach before the wave: with the disc hidden, at DRAW_BACK_AT at least WET_PIXELS pixels that
## had a sea hue before Play() show wet sand. Guard: at least SEA_SEEN of the frame before Play() has a sea hue.
func test_the_sea_draws_back_before_the_wave() -> void:
	var wave := await new_wave()
	look(wave.get_parent() as Node3D, wave.global_position + Vector3.UP * EYE_HEIGHT,
			to_global_shore(wave, Vector3(DRAW_LOOK, 0.0, 0.0)))
	var before := await settled_shot()
	hide(wave, [DISC])
	run_to(wave, DRAW_BACK_AT)
	var drawn := await settled_shot()
	var from := before.get_data()
	var to := drawn.get_data()
	var sea := 0
	var wet := 0
	for at in range(0, from.size(), 4):
		if is_sea(Color8(from[at], from[at + 1], from[at + 2])):
			sea += 1
			wet += 1 if is_wet_sand(Color8(to[at], to[at + 1], to[at + 2])) else 0
	var seen := sea / (from.size() / 4.0)
	check(seen >= SEA_SEEN and wet >= WET_PIXELS, "test_the_sea_draws_back_before_the_wave",
			"%.1f %% of the frame before Play() is sea; at %.0f s %d of those pixels show wet sand (%d wanted)" % [
			seen * 100.0, DRAW_BACK_AT, wet, WET_PIXELS])
	wave.get_parent().free()


## At CREST_AT, with the spray and the mist hidden, the highest foam-white pixel above the zone centre's screen column
## stands CREST_WANTED ± CREST_TOLERANCE m above the waterline, converted with the camera's projection.
func test_the_crest_stands_8_metres_at_the_zone() -> void:
	var wave := await new_wave()
	var surface := wave.get_parent() as Node3D
	var before := await settled_shot()
	hide(wave, [SPRAY, MIST])
	run_to(wave, CREST_AT)
	var shot := await settled_shot()
	var waterline := Vector3(wave.global_position.x, wave.global_position.y + sea_height(surface, wave),
			wave.global_position.z)
	var zone := pixel_over(surface, waterline, shot)
	var top := highest_foam(before, shot, zone)
	var height := height_above(surface, waterline, float(top), shot) if top >= 0 else NAN
	check(top >= 0 and absf(height - CREST_WANTED) <= CREST_TOLERANCE, "test_the_crest_stands_8_metres_at_the_zone",
			("at %.2f s the highest foam-white pixel over the zone's centre (pixel %s) is row %d, %.2f m above the waterline"
			+ " (%.1f ± %.1f wanted)") % [CREST_AT, zone, top, height, CREST_WANTED, CREST_TOLERANCE])
	surface.free()


## The ground point FLOOD_POINT metres landward of the waterline is not water before Play() or at QUIET_AT, and is water
## at FLOOD_AT, when the flood stands over the zone.
func test_the_flood_covers_the_zone() -> void:
	var wave := await new_wave()
	var surface := wave.get_parent() as Node3D
	var point := shore_point(wave, FLOOD_POINT)
	var before := await settled_shot()
	var at := pixel_over(surface, point, before)
	var seen := [water_at(before, at)]
	wave.Play()
	go_on(wave, QUIET_AT)
	seen.append(water_at(await settled_shot(), at))
	go_on(wave, FLOOD_AT)
	seen.append(water_at(await settled_shot(), at))
	check(Rect2i(Vector2i.ZERO, before.get_size()).has_point(at) and seen == [false, false, true],
			"test_the_flood_covers_the_zone",
			"the point %s, pixel %s: water before Play(), at %.0f s and at %.0f s: %s" % [FLOOD_POINT, at, QUIET_AT,
			FLOOD_AT, seen])
	surface.free()


## The flood has drained by the end: at WAVE_TOTAL − 0.05 s the point is dry, and after Gone the frame is the one before
## Play(). Guard: at DRAINING_AT, dissipating, it is water.
func test_the_zone_is_drained_at_gone() -> void:
	var wave := await new_wave()
	var surface := wave.get_parent() as Node3D
	var point := shore_point(wave, FLOOD_POINT)
	var before := await settled_shot()
	var at := pixel_over(surface, point, before)
	wave.Play()
	go_on(wave, DRAINING_AT)
	var draining := water_at(await settled_shot(), at)
	go_on(wave, WAVE_TOTAL - 0.05)
	var drained := not water_at(await settled_shot(), at)
	go_on(wave, WAVE_TOTAL)
	wave.Advance(1e-6)
	var gone := same_frame(before, await settled_shot())
	check(draining and drained and gone, "test_the_zone_is_drained_at_gone",
			"the point %s is water at %.1f s: %s; dry at %.2f s: %s; after Gone the frame is %s the one before Play()" % [
			FLOOD_POINT, DRAINING_AT, draining, WAVE_TOTAL - 0.05, drained, "the same as" if gone else "not"])
	surface.free()


## At SPRAY_AT spray flies off the crest: with the mist hidden, the frame with the spray differs from the one without it
## on at least SPRAY_PIXELS pixels above the crest line, the screen row of the crest's top over the zone's centre. At
## CALM_AT, before the crash, the two frames are the same.
func test_spray_flies_off_the_crest() -> void:
	var wave := await new_wave()
	var surface := wave.get_parent() as Node3D
	hide(wave, [MIST])
	wave.Play()
	go_on(wave, CALM_AT)
	var calm := await spray_pair(wave)
	go_on(wave, SPRAY_AT)
	var flying := await spray_pair(wave)
	var top := to_global_shore(wave, Vector3(CREST_ALONG_AT_SPRAY, sea_height(surface, wave) + CREST_HEIGHT_AT_SPRAY, 0.0))
	var crest_row := pixel_over(surface, top, flying[0]).y
	var above := 0
	var width: int = flying[0].get_width()
	for y in mini(crest_row, flying[0].get_height()):
		for x in width:
			above += 1 if pixel_change(flying[0], flying[1], Vector2i(x, y)) > CHANGED else 0
	var waited := same_frame(calm[0], calm[1])
	check(above >= SPRAY_PIXELS and waited, "test_spray_flies_off_the_crest",
			("at %.1f s %d spray pixels lie above the crest line (row %d; %d wanted); at %.0f s the frame with the spray is %s"
			+ " the frame without it") % [SPRAY_AT, above, crest_row, SPRAY_PIXELS, CALM_AT,
			"the same as" if waited else "not"])
	surface.free()


## The spray and the mist wait for the crash: at CALM_AT the frame is the same with them hidden or shown, and at CRASH_AT it
## is not. Every other child of the wave is hidden.
func test_the_spray_and_mist_wait_for_the_crash() -> void:
	var wave := await new_wave()
	wave.Play()
	var calm := await part_shots(wave, [SPRAY, MIST], CALM_AT)
	var crash := await part_shots(wave, [SPRAY, MIST], CRASH_AT)
	var waited := same_frame(calm[0], calm[1])
	var shown := not same_frame(crash[0], crash[1])
	check(waited and shown, "test_the_spray_and_mist_wait_for_the_crash",
			"at %.0f s the frame with them is %s the frame without; at %.0f s it is %s" % [CALM_AT,
			"the same as" if waited else "not", CRASH_AT, "different" if shown else "the same"])
	wave.get_parent().free()


## At LEAN_AT the crown of each palm in reach moves at least CROWN_MOVES px landward on the screen from where it stood at
## the start of the run, its base staying within BASE_STILL; at LEAN_BACK they are back within BACK_WITHIN. The palms'
## pixels are those that differ from the frame with the palm hidden, its shadow off, every other child of the wave hidden.
func test_palms_lean_landward_as_the_wave_hits() -> void:
	var wave := await new_wave()
	var surface := wave.get_parent() as Node3D
	var palms: Array = wave.ReadingPalms()
	var seaward: Vector3 = wave.global_basis * Vector3(wave.ReadingSeaward().x, 0.0, wave.ReadingSeaward().y)
	seaward = seaward.normalized()
	hide(wave, [PATCH, DISC, SPRAY, MIST])
	for palm: MeshInstance3D in palms:
		palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.Play()
	wave.FinishReading() # the cut stands from the first frame, as in the frames compared: the patch is hidden, not absent
	var frame: Image = null
	var masks := []
	for t: float in [0.0, LEAN_AT, LEAN_BACK]:
		go_on(wave, t)
		var all := await settled_shot()
		frame = all
		var found := []
		for palm: MeshInstance3D in palms:
			palm.visible = false
			found.append(palm_pixels(all, await settled_shot()))
			palm.visible = true
		masks.append(found)
	var counted := 0
	var based := 0
	var ok := true
	var seen := []
	for i in palms.size():
		var from: PackedVector2Array = masks[0][i]
		if from.size() < PALM_SEEN or cut_by_frame(from, frame) or cut_by_frame(masks[1][i], frame):
			continue
		counted += 1
		var at: Vector3 = (palms[i] as MeshInstance3D).global_position + Vector3.UP * PALM_MIDDLE
		var landward := signf(pixel_over(surface, at - seaward, frame).x - pixel_over(surface, at, frame).x)
		var top := 1000000.0
		var bottom := -1.0
		for pixel in from:
			top = minf(top, pixel.y)
			bottom = maxf(bottom, pixel.y)
		var crown_to := top + CROWN_SHARE * (bottom - top)
		var base_from := bottom - BASE_ROWS + 1.0
		var origin := pixel_over(surface, (palms[i] as MeshInstance3D).global_position, frame).y
		var foot_seen := origin - bottom <= BASE_HIDDEN
		based += 1 if foot_seen else 0
		var moves := []
		for k in [1, 2]:
			var after: PackedVector2Array = masks[k][i]
			moves.append([(mean_x(after, top, crown_to) - mean_x(from, top, crown_to)) * landward,
					absf(mean_x(after, base_from, bottom) - mean_x(from, base_from, bottom)) if foot_seen else 0.0])
		var leans: bool = moves[0][0] >= CROWN_MOVES and moves[0][1] < BASE_STILL
		var back: bool = absf(moves[1][0]) <= BACK_WITHIN and moves[1][1] <= BACK_WITHIN
		ok = ok and leans and back
		seen.append("palm %d (%d px): crown %.1f px landward and base %s at %.1f s, crown %.1f and base %s at %.0f s" % [
				i, from.size(), moves[0][0], "%.1f" % moves[0][1] if foot_seen else "hidden", LEAN_AT, moves[1][0],
				"%.1f" % moves[1][1] if foot_seen else "hidden", LEAN_BACK])
	check(counted >= PALMS_COUNTED and based >= PALMS_COUNTED and ok, "test_palms_lean_landward_as_the_wave_hits",
			"%d of the %d palms in reach are seen, %d with their base; %s" % [counted, palms.size(), based,
			"; ".join(seen)])
	surface.free()


## At FLOOD_AT, from EYE_HEIGHT above the ground UNDER_X m from the zone's centre, looking seaward UNDER_PITCH degrees up,
## at least UNDER_SHARE of the top third of the frame is within UNDER_TOLERANCE of DEEP, the water's underside, and no
## pixel whose ray goes up shows the sky, which is what the frame shows with the water hidden. Guard: with the water
## hidden fewer than UNDER_SHARE of the top third is DEEP.
func test_from_under_the_flood_the_water_shows_its_underside() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, WAVE_SPAWN)
	var eye := shore_point(wave, Vector2(UNDER_X, 0.0)) + Vector3.UP * EYE_HEIGHT
	var seaward: Vector3 = wave.global_basis * Vector3(wave.ReadingSeaward().x, 0.0, wave.ReadingSeaward().y)
	var pitch := deg_to_rad(UNDER_PITCH)
	look(surface, eye, eye + seaward.normalized() * cos(pitch) + Vector3.UP * sin(pitch))
	run_to(wave, FLOOD_AT)
	var shown := await settled_shot()
	(wave.get_node(PATCH) as Node3D).visible = false
	var bare := await settled_shot()
	var camera := surface.get_node("Eye") as Camera3D
	var to_canvas := root.get_visible_rect().size / Vector2(shown.get_size())
	var up := 0
	var sky := 0
	for y in shown.get_height():
		for x in shown.get_width():
			if camera.project_ray_normal((Vector2(x, y) + Vector2(0.5, 0.5)) * to_canvas).y <= 0.0:
				continue
			up += 1
			sky += 1 if pixel_change(bare, shown, Vector2i(x, y)) <= SKY_MATCH else 0
	var deep := deep_share(shown, shown.get_height() / 3)
	var open := deep_share(bare, shown.get_height() / 3)
	check(deep >= UNDER_SHARE and open < UNDER_SHARE and up > 0 and sky == 0,
			"test_from_under_the_flood_the_water_shows_its_underside",
			("%.0f %% of the top third is within %d/255 of the deep colour (%.0f %% with the water hidden); %d of the %d"
			+ " pixels whose rays go up show the sky") % [deep * 100.0, UNDER_TOLERANCE, open * 100.0, sky, up])
	surface.free()


## At BURIED_AT a magenta sprite BURIED m under the flood's surface, seen from above, covers no pixel: the water writes its
## depth, so the sprite, drawn after it, is hidden behind it. Guard: with the water hidden the sprite covers some.
func test_spray_under_the_flood_is_hidden() -> void:
	var wave := await new_wave()
	var surface := wave.get_parent() as Node3D
	var ground := shore_point(wave, BURIED_POINT)
	var slosh := FLOOD_SLOSH * sin(2.2 * BURIED_AT + 0.4 * BURIED_POINT.x + 0.3 * BURIED_POINT.y)
	var at := Vector3(ground.x, wave.global_position.y + sea_height(surface, wave) + FLOOD_LEVEL + slosh - BURIED, ground.z)
	look(surface, at + BURIED_EYE, at)
	var sprite := magenta_sprite(surface, at, BURIED_SIZE)
	run_to(wave, BURIED_AT)
	var buried := sprite_cover(surface, sprite, await settled_shot())
	(wave.get_node(PATCH) as Node3D).visible = false
	var bare := sprite_cover(surface, sprite, await settled_shot())
	check(buried[0] == 0 and buried[1] > 0 and bare[0] > 0, "test_spray_under_the_flood_is_hidden",
			"the sprite %.1f m under the flood covers %d of the %d pixels it surely covers; with the water hidden, %d" % [
			BURIED, buried[0], buried[1], bare[0]])
	surface.free()


## As for the storm: with the disc hidden no pixel the wave changes at WAVE_RED_TIMES is red.
func test_only_the_disc_is_red_in_the_wave() -> void:
	var wave := await new_wave()
	var result: Array = await red_check(wave, WAVE_RED_TIMES)
	check(result[0], "test_only_the_disc_is_red_in_the_wave", result[1])
	wave.get_parent().free()


## A wave at EDGE_SPAWN, near the edge of Ève's ground, plays to Gone with nothing logged and its seaward side lies within
## EDGE_SEAWARD degrees of (+1, +1). At EDGE_AT, seen from EDGE_ABOVE m up, the pixels that show the sea's level past
## x = EDGE_X, EDGE_PIXELS at least, have the median colour of the frame before Play()'s, each channel within EDGE_WITHIN.
## Guard: with the water hidden and the cut set, the frame differs (cut_guard) and that median does not match.
func test_a_wave_by_the_edge_of_the_ground_draws_cleanly() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, EDGE_SPAWN)
	var seaward: Vector2 = wave.ReadingSeaward()
	var turn := rad_to_deg(absf(seaward.angle_to(Vector2(1.0, 1.0))))
	var spawn := wave.global_position
	look(surface, spawn + Vector3(0.0, EDGE_ABOVE, EDGE_ABOVE / tan(deg_to_rad(EDGE_PITCH))), spawn)
	var stock := await settled_shot()
	run_to(wave, EDGE_AT)
	var shot := await settled_shot()
	var area := cut_area(surface, wave, stock.get_size())
	var past := PackedInt32Array()
	for i in area:
		var level: Variant = point_at_level(wave, Vector2(i % stock.get_width(), i / stock.get_width()), stock.get_size(),
				sea_height(surface, wave))
		if level != null and wave.to_global(level).x > EDGE_X:
			past.append(i)
	var guard: Array = await cut_guard(surface, wave, stock)
	var wanted := median_colour(stock, past)
	var drawn := median_colour(shot, past)
	var bare := median_colour(guard[2], past)
	var share := pixels_close(shot, stock, past, EDGE_SHARE_WITHIN)
	var bare_share := pixels_close(guard[2], stock, past, EDGE_SHARE_WITHIN)
	var matches := largest(drawn - wanted) <= EDGE_WITHIN and share >= EDGE_SHARE
	var differs := largest(bare - wanted) > EDGE_WITHIN and bare_share < EDGE_SHARE
	go_on(wave, WAVE_TOTAL)
	wave.Advance(1e-6)
	check(turn <= EDGE_SEAWARD and past.size() >= EDGE_PIXELS and matches and differs and guard[0] and not wave.IsPlaying(),
			"test_a_wave_by_the_edge_of_the_ground_draws_cleanly",
			("the seaward side %s is %.0f degrees from (1, 1); at %.1f s the median colour of the %d pixels past x = %.0f m is"
			+ " %s against %s before Play() (within %d/255 wanted), %s with the water hidden; %.0f %% of them within %d/255 (%.0f %%"
			+ " wanted), %.0f %% with the water hidden; %s; the run %s") % [seaward,
			turn, EDGE_AT, past.size(), EDGE_X, drawn, wanted, EDGE_WITHIN, bare, share * 100.0, EDGE_SHARE_WITHIN,
			EDGE_SHARE * 100.0, bare_share * 100.0, guard[1],
			"is over" if not wave.IsPlaying() else "still plays"])
	surface.free()


## Whether the pixels reach the edge of the frame.
func cut_by_frame(pixels: PackedVector2Array, frame: Image) -> bool:
	for pixel in pixels:
		if pixel.x <= 0.0 or pixel.y <= 0.0 or pixel.x >= frame.get_width() - 1 or pixel.y >= frame.get_height() - 1:
			return true
	return false


## The largest absolute value of the vector's three parts.
func largest(vector: Vector3) -> float:
	return maxf(maxf(absf(vector.x), absf(vector.y)), absf(vector.z))


## The share of the pixels at these indices whose three channels in `image` are each within `within` (255ths) of `other`'s.
func pixels_close(image: Image, other: Image, indices: PackedInt32Array, within: int) -> float:
	if indices.is_empty():
		return 0.0
	var close := 0
	for i in indices:
		var x := i % image.get_width()
		var y := i / image.get_width()
		var a := image.get_pixel(x, y)
		var b := other.get_pixel(x, y)
		if absi(a.r8 - b.r8) <= within and absi(a.g8 - b.g8) <= within and absi(a.b8 - b.b8) <= within:
			close += 1
	return float(close) / indices.size()


## The median of each channel, in 255ths, of the pixels of `image` at these indices.
func median_colour(image: Image, indices: PackedInt32Array) -> Vector3:
	var channels := [[], [], []]
	for i in indices:
		var colour := image.get_pixel(i % image.get_width(), i / image.get_width())
		channels[0].append(colour.r8)
		channels[1].append(colour.g8)
		channels[2].append(colour.b8)
	for channel: Array in channels:
		channel.sort()
	var middle := indices.size() / 2
	return Vector3(channels[0][middle], channels[1][middle], channels[2][middle]) if middle > 0 else Vector3.ZERO


## A new Eve surface with a wave at `spawn`, the surface's Eye placed by place_eye() at WAVE_AZIMUTH; the wave's parent is
## the surface.
func new_wave(spawn := WAVE_SPAWN) -> Node3D:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, WAVE_KIND, spawn)
	place_eye(wave, WAVE_AZIMUTH)
	return wave


## Whether the colour is wet sand: a hue within WET_HUES and a saturation of at least WET_SATURATION.
func is_wet_sand(colour: Color) -> bool:
	var hue := colour.h * 360.0
	return hue >= WET_HUES.x and hue <= WET_HUES.y and colour.s >= WET_SATURATION


## A point of the shore frame (x seaward, y up, z along the shore) turned into the world.
func to_global_shore(wave: Node3D, shore: Vector3) -> Vector3:
	return wave.to_global(Basis(Vector3.UP, wave.ReadingShoreAngle()) * shore)


## The ground point of the shore frame (x seaward, z along the shore), in the world, at the ground's height.
func shore_point(wave: Node3D, shore: Vector2) -> Vector3:
	var at := to_global_shore(wave, Vector3(shore.x, 0.0, shore.y))
	return Vector3(at.x, ground_height(wave, at), at.z)


## Whether the 3 × 3 pixels round `at` show water: their mean colour has a sea hue and a saturation of at least
## WATER_SATURATION. False off the frame.
func water_at(shot: Image, at: Vector2i) -> bool:
	var total := Vector3.ZERO
	var count := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var pixel := at + Vector2i(dx, dy)
			if Rect2i(Vector2i.ZERO, shot.get_size()).has_point(pixel):
				var colour := shot.get_pixelv(pixel)
				total += Vector3(colour.r, colour.g, colour.b)
				count += 1
	if count == 0:
		return false
	var mean := total / count
	var average := Color(mean.x, mean.y, mean.z)
	return is_sea(average) and average.s >= WATER_SATURATION


## The row of the highest pixel within CREST_COLUMNS columns of the point's column, above the point's row, that is
## foam-white in `shot` (FOAM_LEVEL on each channel) and moved from `before` by more than CHANGED; -1 when there is none.
func highest_foam(before: Image, shot: Image, point: Vector2i) -> int:
	for y in mini(point.y, shot.get_height()):
		for x in range(maxi(point.x - CREST_COLUMNS, 0), mini(point.x + CREST_COLUMNS + 1, shot.get_width())):
			var colour := shot.get_pixel(x, y)
			if colour.r8 >= FOAM_LEVEL and colour.g8 >= FOAM_LEVEL and colour.b8 >= FOAM_LEVEL \
					and pixel_change(before, shot, Vector2i(x, y)) > CHANGED:
				return y
	return -1


## The height in metres above `base` of the point of the vertical through it that the camera draws on `row` (the screen's
## y in pixels of a shot of this size, 0 at the top edge of its first row), to HEIGHT_STEP, within HEIGHT_REACH.
func height_above(surface: Node3D, base: Vector3, row: float, shot: Image) -> float:
	var eye: Camera3D = surface.get_node("Eye")
	var to_shot := Vector2(shot.get_size()) / root.get_visible_rect().size
	var best := 0.0
	var best_gap := INF
	for i in int(HEIGHT_REACH / HEIGHT_STEP):
		var height := i * HEIGHT_STEP
		var gap := absf((eye.unproject_position(base + Vector3.UP * height) * to_shot).y - row)
		if gap < best_gap:
			best_gap = gap
			best = height
	return best


## The wave's frame with its Spray hidden then shown, at the run time it has: [without, with].
func spray_pair(wave: Node3D) -> Array:
	var spray := wave.get_node(SPRAY) as Node3D
	spray.visible = false
	var without := await settled_shot()
	spray.visible = true
	return [without, await settled_shot()]


## The share of the image's top `rows` rows within UNDER_TOLERANCE of DEEP on every channel.
func deep_share(image: Image, rows: int) -> float:
	var within := 0
	for y in rows:
		for x in image.get_width():
			var colour := image.get_pixel(x, y)
			if absi(colour.r8 - roundi(DEEP.r * 255.0)) <= UNDER_TOLERANCE \
					and absi(colour.g8 - roundi(DEEP.g * 255.0)) <= UNDER_TOLERANCE \
					and absi(colour.b8 - roundi(DEEP.b * 255.0)) <= UNDER_TOLERANCE:
				within += 1
	return within / float(maxi(rows * image.get_width(), 1))
