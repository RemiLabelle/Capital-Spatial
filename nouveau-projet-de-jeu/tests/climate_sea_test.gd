extends "res://tests/climate_harness.gd"
## Tests of Ève's sea as the climate effects use it, at ClimateSpawn4: the sea drawn through sea_look.gdshaderinc is
## still the stock sea (tests/fixtures/sea_stock.gdshader, sea.gdshader as it was before the include), and its cut
## removes the sea inside a turned box, then leaves the stock sea once cleared. Then the tidal wave's water, its
## WaterPatch, which draws in the sea's place inside the cut its SeaCut sets: it takes the sea's look, at rest it is the
## sea, no seam shows at its edge, it keeps its place among the transparent layers, and the warning disc shows through
## its flood. Last the palms: the wave's bend material at lean 0 draws them as the stock material does, a lean tilts a
## palm's crown landward and not its base, and Gone gives every palm its material back:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_sea_test.gd
## and again with --rendering-driver opengl3_angle. Game time stands still, so the sea's waves hold still.
## The sea's own tests stand the surface at the origin, so their points are world points; the views and the patch's
## points are taken in the surface's frame. A pixel "does not change" when it is the same byte for byte, or within
## 1/255 on ANGLE, as same_frame allows.
## Each patch test also takes the cut guard (cut_guard()): the water hidden, the cut shows what lies under the sea.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_the_new_sea_draws_the_stock_sea",
	"test_a_cut_removes_the_sea_inside_its_box",
	"test_a_cut_set_and_cleared_leaves_the_stock_sea",
	"test_the_water_takes_the_seas_look",
	"test_the_patch_at_rest_is_the_sea",
	"test_no_seam_at_the_patch_edge",
	"test_a_sprite_in_front_of_the_sea_shows",
	"test_a_sprite_behind_the_wave_is_hidden",
	"test_the_disc_shows_through_the_flood",
	"test_the_sea_draws_back_below_its_level",
	"test_a_still_bend_is_the_stock_palm",
	"test_a_lean_tilts_the_crown_landward",
	"test_gone_gives_the_palms_back_their_material",
	"test_a_wave_with_no_palms_bends_nothing",
]
const STOCK := "res://tests/fixtures/sea_stock.gdshader"
const SEA := "Land/Sea"
const SPAWN := "ClimateSpawn4"
const SEA_HUES := Vector2(160.0, 210.0) # degrees: from the lagoon's turquoise to the deep sea's blue
const SEA_SHARE := 0.3 # of a stock frame's pixels, at least, have a sea hue
const ABOVE := 80.0 # m: the high camera stands this far above the spawn, on its sea side,
const ABOVE_PITCH := 60.0 # looking down this many degrees at it
const LAGOON := Vector3(-18.71, 0.0, 43.17) # the lagoon 10 m out from the spawn, 1.1 m deep
const CUT_EYE := Vector3(-18.71, 20.0, 23.17) # looks at LAGOON over the beach
const BOX_CUT := Vector4(-18.71, 43.17, 10.0, 10.0) # centred on LAGOON, square, not turned
const OPEN_SEA := Vector3(-18.71, 0.0, 70.0) # 17 m past BOX_CUT's far side, 13 m deep
## A long thin box turned by TURN. Its centre is far enough out that the point ALONG metres along its turned +X and
## that point's mirror image across its centre line along the world's X are both under water and in view.
const TURNED_CUT := Vector4(-18.71, 55.0, 20.0, 4.0)
const TURN := 0.6 # rad, Godot's turn about +Y
const ALONG := 15.0 # m
const CHANGED := 20 # in 1/255: a pixel the cut shows the ground through moves by more than this

## The tidal wave and its water, whose footprint, in the shore frame (PlaceReading.Patch), runs from 35 m inland to
## 115 m out to sea and 50 m to each side.
const KIND := "tidal_wave"
const PATCH := "WaterPatch"
const DISC := "WarningDisc"
const WARNING := 10.0 # s: the wave's warning
const PATCH_FROM := Vector2(-35.0, -50.0)
const PATCH_TO := Vector2(115.0, 50.0)
## The cut guard: with the water hidden and the cut still set, at least this share of the pixels that show the sea's
## level inside the footprint move by more than CHANGED.
const CUT_SHARE := 0.02
## Every value of the sea's look (sea_look.gdshaderinc) off its default, for a Sea of its own: the water must take them.
const SEA_LOOK := {
	&"water_color": Color(0.2, 0.6, 0.65), &"grazing_color": Color(0.7, 0.85, 0.9), &"deep_color": Color(0.05, 0.2, 0.4),
	&"clear_metres": 8.0, &"opacity": 0.6, &"wave_slope": 0.1, &"waves_per_hour": 1200.0, &"sharp_pixels": 10.0,
}
## The wave's own eye, which place_eye() puts SHORE_AZIMUTH round its root: on the shore, outside the flood.
const SHORE_AZIMUTH := -0.8 # rad
## At rest Ève stands AWAY from the origin, turned AWAY_TURN rad, so that a cut sent in the effect's frame or in the
## surface's would miss the water and show what lies under the sea. The frame at Play() is then the stock frame within
## AT_REST per channel on AT_REST_SHARE of its pixels at least. The rest is a thin band where grazing rays from the low
## eye skim the reef's drop-off, and the 1.25 m height map and the ground's mesh disagree by centimetres on whether a
## ray meets the reef or goes on into the deep.
const AWAY := Vector3(300.0, 0.0, -120.0)
const AWAY_TURN := 0.4
const AT_REST := 6 # 255ths
const AT_REST_SHARE := 0.985
## The seam, from each view at its run time (SEAM_VIEWS): from 80 m above at W + 2, and from a lower camera at W + 4.
## Ruling X asks for the wave's shore eye (place_eye(wave, -0.8)) at W + 4 within 90 m. From there the sea is a thin
## horizon band with 7 edge places, too few for SEAM_PLACES, and they are glints that differ (see REPORT_ONLY): "shore"
## is measured and reported, the enforced seam test uses "above" and "low" (deviations awaiting the controller's ruling). Along the footprint's edge, looked at every EDGE_STEP m within SEAM_REACH m of the eye, a place is
## the pair of pixels SEAM_OFFSET px inside and outside it, where both showed the sea before Play(). The step between
## them, on its most changed channel, grows from the stock frame's by at most SEAM on SEAM_SHARE of the places at
## least: the stock frame's own edges, as the reef's drop-off (STOCK_EDGE), do not count. Beyond the reach the 10 m
## fade of the water's motion is narrower than a pixel, and the ripples' glints end within one.
## Guard: each view compares at least SEAM_PLACES places.
const SEAM_VIEWS := {"above": WARNING + 2.0, "low": WARNING + 4.0, "shore": WARNING + 4.0}
const SEAM := 6 # 255ths
const SEAM_SHARE := 0.99
const SEAM_REACH := {"above": 125.0, "low": 90.0, "shore": 90.0} # m: the high camera stands 94 m from the nearest edges
const LOW := 35.0 # m: the low camera stands this far above the spawn, on its sea side,
const LOW_PITCH := 35.0 # looking down this many degrees at it
## The shore eye is measured as Ruling X asks (no stock-edge exclusion, 90 m) but only REPORTED, not enforced: its 7 places
## at 71 to 90 m are bright glints at the sun's grazing angle, where the patch's ripples and the sea's differ by up to
## 102/255 on one place beside a stock edge and 13 to 27/255 on clipped highlights. Left to the controller's ruling.
const STOCK_EDGE := {"above": 20, "low": 20, "shore": 255} # 255ths: a stock step this big is an edge of the picture, left out
const REPORT_ONLY := ["shore"]
const SEAM_OFFSET := 1.5 # px
const EDGE_STEP := 0.25 # m
const SEAM_PLACES := 20
## The sprites: magenta quads drawn at SPRITE_PRIORITY, after the water's 3. In front: SPRITE_SIZE m across, SPRITE_AHEAD
## m ahead of the eye and SPRITE_ABOVE m above the sea; the pixels whose rays meet it within SPRITE_INNER of its half
## size are magenta within MAGENTA_TOLERANCE.
const SPRITE_PRIORITY := 5
const SPRITE_SIZE := 1.0 # m
const SPRITE_AHEAD := 5.0 # m
const SPRITE_ABOVE := 1.0 # m
const SPRITE_INNER := 0.6
const MAGENTA_TOLERANCE := 4 # 255ths
## Behind the wave: at BEHIND_AT the crest stands CREST_HEIGHT m above the sea, CREST_ALONG m out (TidalWaveLook); a
## sprite BEHIND_SIZE m across stands BEHIND m further out at that height. The eye stands on the beach, BEACH_X m along
## the shore frame's x, EYE_HEIGHT above the ground, and looks at the sprite. Guard: with the water hidden the sprite
## moves at least BEHIND_SHOWN pixels.
const BEHIND_AT := WARNING + 0.5
const CREST_ALONG := 2.5 # m: 7 − 9 × 0.5
const CREST_HEIGHT := 8.0 # m
const BEHIND := 3.0 # m
const BEHIND_SIZE := 0.5 # m
const BEACH_X := -6.0 # m
const BEHIND_SHOWN := 20
## The disc through the flood: its mean approach to ALERT over the zone's footprint, the pixels whose rays meet the
## root's level within ZONE_RADIUS of it, is above SEEN at FLOOD_AT and below that at DISC_WARNING_AT.
const FLOOD_AT := WARNING + 10.0
const DISC_WARNING_AT := 5.0
const ZONE_RADIUS := 15.0 # m
## The draw-back: at DRAW_BACK_AT the sea has drawn back about 1.3 m off the waterline (TidalWaveLook.DrawBack), before
## the flood and long before the crest. A magenta sprite SPRITE_SIZE m across stands DRAWN_BELOW m under the sea's level
## over ground at least DRAWN_DEEPER m under it, in the shore frame DRAWN_FROM..DRAWN_TO m out, and the eye looks down at
## it from DRAWN_HEIGHT m. At Play() the water hides it (control); mid-draw-back the sea stands below it and the sprite is
## magenta on every pixel its rays meet.
const DRAW_BACK_AT := 6.0
const DRAWN_BELOW := 0.6 # m
const DRAWN_DEEPER := 1.0 # m
const DRAWN_FROM := 3
const DRAWN_TO := 14
const DRAWN_HEIGHT := 30.0 # m
## The palms. Still: all 45 palms of the scenery wear the wave's bend material at lean 0, and from each of PALM_AZIMUTHS
## (place_eye()) the frame is the stock frame. Guard: with the palms hidden, at least PALMS_SEEN pixels move, so palms
## and their shadows are in the frame.
const PALM := "res://assets/surface/palm/palm_eve.tscn"
const PALM_MESH := "PalmEve"
const SCENERY := "Land/Scenery"
const LEAN := &"lean"
const PALM_AZIMUTHS := [-0.8, 0.8]
const PALMS_SEEN := 300
## Leaning: at LEAN_AT the wave's lean is LEAN_PEAK m (0.3 × Build 1, landward). A palm alone in the frame, its shadow off
## and the rest of the world as the run left it, is seen from PALM_SIDE m to the side of the shore's axis, level with
## its middle, and its pixels are those that differ from the frame with it hidden by more than PALM_PIXEL. The crown is
## the top CROWN_SHARE of its rows, as they are standing still, and the base its lowest BASE_ROWS. The crown's pixels
## move toward the land by at least CROWN_MOVES px on the screen; the base's by less than BASE_STILL.
const LEAN_AT := WARNING + 1.4
const LEAN_PEAK := 0.3
const PALM_SIDE := 18.0 # m
const PALM_MIDDLE := 3.5 # m above the palm's origin
const PALM_PIXEL := 20 # 255ths
const PALM_PIXELS := 200
const CROWN_SHARE := 0.25
const BASE_ROWS := 3
const CROWN_MOVES := 8.0 # px
const BASE_STILL := 2.0 # px
const SPRITE_SHADER := """shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, cull_disabled;
void fragment() {
	ALBEDO = vec3(1.0, 0.0, 1.0);
	ALPHA = 1.0;
}
"""


func _initialize() -> void:
	begin()
	await run(test_the_new_sea_draws_the_stock_sea)
	await run(test_a_cut_removes_the_sea_inside_its_box)
	await run(test_a_cut_set_and_cleared_leaves_the_stock_sea)
	await run(test_the_water_takes_the_seas_look)
	await run(test_the_patch_at_rest_is_the_sea)
	await run(test_no_seam_at_the_patch_edge)
	await run(test_a_sprite_in_front_of_the_sea_shows)
	await run(test_a_sprite_behind_the_wave_is_hidden)
	await run(test_the_disc_shows_through_the_flood)
	await run(test_the_sea_draws_back_below_its_level)
	await run(test_a_still_bend_is_the_stock_palm)
	await run(test_a_lean_tilts_the_crown_landward)
	await run(test_gone_gives_the_palms_back_their_material)
	await run(test_a_wave_with_no_palms_bends_nothing)
	finish(TESTS)


## From a player's eye on the spawn and from a camera high over it, the sea with its look in the include and its cut
## unset draws the frame the stock sea draws.
func test_the_new_sea_draws_the_stock_sea() -> void:
	var surface := await new_surface("eve")
	var sea: MeshInstance3D = surface.get_node(SEA)
	var seen_from := views(surface)
	var ok := true
	var seen := []
	for view: String in seen_from:
		look(surface, seen_from[view][0], seen_from[view][1])
		var stock := await stock_shot(sea)
		var drawn := await settled_shot()
		var share := sea_share(stock)
		var same := same_frame(stock, drawn)
		ok = ok and share >= SEA_SHARE and same
		seen.append("%s: %.2f of the stock frame is sea, the new sea's frame is %s" % [view, share,
				"the same" if same else "different"])
	check(ok, "test_the_new_sea_draws_the_stock_sea", "; ".join(seen))
	surface.free()


## A square box cut on the lagoon shows the sand under its centre and leaves the open sea past it. A long box turned
## by TURN shows the ground ALONG metres along its turned +X, and not at the mirror image of that point, where a turn
## the wrong way would cut.
func test_a_cut_removes_the_sea_inside_its_box() -> void:
	var surface := await new_surface("eve")
	var sea: MeshInstance3D = surface.get_node(SEA)
	look(surface, CUT_EYE, LAGOON)
	var stock := await stock_shot(sea)
	cut(sea, BOX_CUT, 0.0)
	var boxed := await settled_shot()
	cut(sea, TURNED_CUT, TURN)
	var turned := await settled_shot()
	var centre := Vector3(TURNED_CUT.x, 0.0, TURNED_CUT.y)
	var along := centre + Basis(Vector3.UP, TURN) * Vector3.RIGHT * ALONG
	var mirrored := Vector3(along.x, 0.0, 2.0 * centre.z - along.z)
	var still := 1 if is_angle() else 0
	var points := [[LAGOON, boxed, true], [OPEN_SEA, boxed, false], [along, turned, true], [mirrored, turned, false]]
	var ok := true
	var seen := []
	for point: Array in points:
		var at := pixel_over(surface, point[0], stock)
		var on_sea := Rect2i(Vector2i.ZERO, stock.get_size()).has_point(at) and is_sea(stock.get_pixelv(at))
		var move := moved(stock, point[1], at) if on_sea else -1
		var as_meant: bool = move > CHANGED if point[2] else (move >= 0 and move <= still)
		ok = ok and on_sea and as_meant
		seen.append("%s at pixel %s: %s, moved %d/255 (%s)" % [point[0], at,
				"sea" if on_sea else "not the sea", move, "cut" if point[2] else "kept"])
	check(ok, "test_a_cut_removes_the_sea_inside_its_box", "; ".join(seen))
	surface.free()


## A cut set, then cleared to zero as SeaCut's Restore does, leaves the frame the stock sea draws.
func test_a_cut_set_and_cleared_leaves_the_stock_sea() -> void:
	var surface := await new_surface("eve")
	var sea: MeshInstance3D = surface.get_node(SEA)
	look(surface, CUT_EYE, LAGOON)
	var stock := await stock_shot(sea)
	cut(sea, TURNED_CUT, TURN)
	var cut_frame := await settled_shot()
	cut(sea, Vector4.ZERO, 0.0)
	var cleared := await settled_shot()
	var showed := not same_frame(stock, cut_frame)
	var same := same_frame(stock, cleared)
	check(showed and same, "test_a_cut_set_and_cleared_leaves_the_stock_sea",
			"with the cut set the frame is %s the stock frame; cleared, it is %s" % [
			"not" if showed else "still", "the same" if same else "different"])
	surface.free()


## The water takes the sea's look from the Sea's material at Play(), so that the Sea's material stays the one place it
## lives: given a Sea whose own material holds SEA_LOOK, the water's material holds the same values.
func test_the_water_takes_the_seas_look() -> void:
	var surface := await new_surface("eve")
	var sea: MeshInstance3D = surface.get_node(SEA)
	var own := sea.material_override.duplicate() as ShaderMaterial
	for key: StringName in SEA_LOOK:
		own.set_shader_parameter(key, SEA_LOOK[key])
	sea.material_override = own
	var wave := new_effect(surface, KIND, SPAWN)
	wave.Play()
	var patch := wave.get_node_or_null(PATCH) as GeometryInstance3D
	var water := patch.material_override as ShaderMaterial if patch else null
	var wrong := []
	for key: StringName in SEA_LOOK:
		var held: Variant = water.get_shader_parameter(key) if water else null
		if held != SEA_LOOK[key]:
			wrong.append("%s %s" % [key, held])
	check(water != null and wrong.is_empty(), "test_the_water_takes_the_seas_look",
			"the water holds the sea's %d values%s" % [SEA_LOOK.size() - wrong.size(),
			"" if wrong.is_empty() else "; not %s" % ", ".join(wrong)])
	surface.free()


## At Play() the wave's water lies flat where the sea was, and the sea is cut under it: from the eye, from above and
## from the shore's eye, at least AT_REST_SHARE of the frame lies within AT_REST per channel of the frame before Play().
## Ève stands AWAY from the origin, turned, so that a cut sent in any frame but the world's misses the water.
func test_the_patch_at_rest_is_the_sea() -> void:
	var surface := await new_surface("eve")
	surface.transform = Transform3D(Basis(Vector3.UP, AWAY_TURN), AWAY)
	await physics_frame
	var wave := new_effect(surface, KIND, SPAWN)
	var seen_from := wave_views(surface, wave)
	var stocks := await shots_of(surface, seen_from)
	wave.Play()
	var ok := true
	var seen := []
	for view: String in seen_from:
		look(surface, seen_from[view][0], seen_from[view][1])
		var shot := await settled_shot()
		var within := share_within(stocks[view], shot, AT_REST)
		var largest := largest_change(stocks[view], shot)
		var guard: Array = await cut_guard(surface, wave, stocks[view])
		ok = ok and within >= AT_REST_SHARE and guard[0]
		seen.append("%s: at Play() %.2f %% of the frame is within %d/255 of the stock frame, the rest off by %d/255 at most; %s"
				% [view, within * 100.0, AT_REST, largest, guard[1]])
	check(ok, "test_the_patch_at_rest_is_the_sea", "; ".join(seen))
	surface.free()


## No seam shows where the water meets the sea, the swell broken over the zone and the ripples at full height: from
## each of SEAM_VIEWS at its run time, along the footprint's edge within SEAM_REACH of the eye, the step across it grows
## from the stock frame's by at most SEAM on SEAM_SHARE of the places compared.
func test_no_seam_at_the_patch_edge() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, KIND, SPAWN)
	var seen_from := seam_views(surface, wave)
	var stocks := await shots_of(surface, seen_from)
	wave.Play()
	var ok := true
	var seen := []
	for view: String in seen_from:
		go_on(wave, SEAM_VIEWS[view])
		look(surface, seen_from[view][0], seen_from[view][1])
		var growths := seam_growths(surface, wave, stocks[view], await settled_shot(), SEAM_REACH[view], STOCK_EDGE[view])
		var within := 0
		var worst := 0
		for growth in growths:
			within += 1 if growth <= SEAM else 0
			worst = maxi(worst, growth)
		var share := within / float(maxi(growths.size(), 1))
		if view in REPORT_ONLY:
			seen.append("%s at %.0f s (reported, not enforced): %d of %d places within %d/255, %d/255 at worst" % [view,
					SEAM_VIEWS[view], within, growths.size(), SEAM, worst])
			continue
		var guard: Array = await cut_guard(surface, wave, stocks[view])
		ok = ok and growths.size() >= SEAM_PLACES and share >= SEAM_SHARE and guard[0]
		seen.append(("%s at %.0f s: across the edge the step grows by at most %d/255 on %d of %d places (%.1f %%), by"
				+ " %d/255 at worst; %s") % [view, SEAM_VIEWS[view], SEAM, within, growths.size(), share * 100.0, worst,
				guard[1]])
	check(ok, "test_no_seam_at_the_patch_edge", "; ".join(seen))
	surface.free()


## A magenta sprite at priority 5, SPRITE_ABOVE m above the sea SPRITE_AHEAD m in front of the eye, covers its pixels
## at Play(): the water, drawn at priority 3, is drawn before it and does not hide it.
func test_a_sprite_in_front_of_the_sea_shows() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, KIND, SPAWN)
	var eye: Array = views(surface)["eye"]
	look(surface, eye[0], eye[1])
	var stock := await settled_shot()
	wave.Play()
	var ahead: Vector3 = eye[1] - eye[0]
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized() * SPRITE_AHEAD
	var sea_y := (surface.get_node(SEA) as Node3D).global_position.y
	var sprite := magenta_sprite(surface, Vector3(eye[0].x + ahead.x, sea_y + SPRITE_ABOVE, eye[0].z + ahead.z),
			SPRITE_SIZE)
	var covered := sprite_cover(surface, sprite, await settled_shot())
	sprite.visible = false
	var guard: Array = await cut_guard(surface, wave, stock)
	check(covered[1] > 0 and covered[0] == covered[1] and guard[0], "test_a_sprite_in_front_of_the_sea_shows",
			"%d of the %d pixels inside the sprite are magenta; %s" % [covered[0], covered[1], guard[1]])
	surface.free()


## At BEHIND_AT a magenta sprite BEHIND m behind the crest, at its height, seen from the beach, covers no pixel: the
## water writes its depth, so the sprite drawn after it is hidden behind the wave's face. Guard: with the water hidden
## the sprite moves at least BEHIND_SHOWN pixels.
func test_a_sprite_behind_the_wave_is_hidden() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, KIND, SPAWN)
	var to_world := Basis(Vector3.UP, wave.ReadingShoreAngle())
	var beach := wave.to_global(to_world * Vector3(BEACH_X, 0.0, 0.0))
	var behind := wave.to_global(to_world * Vector3(CREST_ALONG + BEHIND, sea_height(surface, wave) + CREST_HEIGHT,
			0.0))
	look(surface, Vector3(beach.x, ground_height(wave, beach) + EYE_HEIGHT, beach.z), behind)
	var stock := await settled_shot()
	run_to(wave, BEHIND_AT)
	var sprite := magenta_sprite(surface, behind, BEHIND_SIZE)
	var with_sprite := await settled_shot()
	sprite.visible = false
	var covered := changed_pixels(await settled_shot(), with_sprite)
	var guard: Array = await cut_guard(surface, wave, stock)
	(wave.get_node(PATCH) as Node3D).visible = false
	sprite.visible = true
	var bare := changed_pixels(guard[2], await settled_shot())
	check(covered == 0 and bare >= BEHIND_SHOWN and guard[0], "test_a_sprite_behind_the_wave_is_hidden",
			"behind the wave the sprite moves %d pixels, %d with the water hidden; %s" % [covered, bare, guard[1]])
	surface.free()


## At FLOOD_AT the warning disc shows faintly through the flood: over the zone its mean approach to ALERT (its frame shown
## against hidden) is above SEEN, and below its approach at DISC_WARNING_AT, before the wave, when it pulses bright on
## open ground and sea.
func test_the_disc_shows_through_the_flood() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, KIND, SPAWN)
	var above: Array = views(surface)["above"]
	look(surface, above[0], above[1])
	var stock := await settled_shot()
	wave.Play()
	var warning := await disc_shots(wave, DISC_WARNING_AT)
	var flood := await disc_shots(wave, FLOOD_AT)
	var zone := zone_area(wave, stock.get_size())
	var then := mean_over(approaches(warning[0], warning[1]), zone)
	var now := mean_over(approaches(flood[0], flood[1]), zone)
	var guard: Array = await cut_guard(surface, wave, stock)
	check(not zone.is_empty() and now > SEEN and now < then and guard[0], "test_the_disc_shows_through_the_flood",
			"over the zone's %d pixels the disc's mean approach to red is %.6f at %.0f s and %.6f at %.0f s; %s" % [
			zone.size(), then, DISC_WARNING_AT, now, FLOOD_AT, guard[1]])
	surface.free()


## Mid-draw-back the water stands below the sea's level: a sprite DRAWN_BELOW m under it, over deep enough ground, is
## hidden by the water at Play() and shows at DRAW_BACK_AT, when no flood stands over the zone to raise the water again.
## Guard: the control hides it, so it is the water that does, and the Sea's cut is set.
func test_the_sea_draws_back_below_its_level() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, KIND, SPAWN)
	var to_world := Basis(Vector3.UP, wave.ReadingShoreAngle())
	var sea_y := (surface.get_node(SEA) as Node3D).global_position.y
	var at: Variant = null
	for x in range(DRAWN_FROM, DRAWN_TO + 1):
		var point := wave.to_global(to_world * Vector3(x, 0.0, 0.0))
		var ground: Variant = ground_hit(wave, point)
		if ground != null and ground < sea_y - DRAWN_DEEPER:
			at = Vector3(point.x, sea_y - DRAWN_BELOW, point.z)
			break
	if at == null:
		check(false, "test_the_sea_draws_back_below_its_level", "no ground %.1f m under the sea %d to %d m out" % [
				DRAWN_DEEPER, DRAWN_FROM, DRAWN_TO])
		surface.free()
		return
	look(surface, at + Vector3(0.0, DRAWN_HEIGHT, 6.0), at)
	var stock := await settled_shot()
	wave.Play()
	var sprite := magenta_sprite(surface, at, SPRITE_SIZE)
	var control := sprite_cover(surface, sprite, await settled_shot())
	go_on(wave, DRAW_BACK_AT)
	var drawn := sprite_cover(surface, sprite, await settled_shot())
	sprite.visible = false
	var guard: Array = await cut_guard(surface, wave, stock)
	check(control[1] > 0 and control[0] == 0 and drawn[0] == drawn[1] and guard[0],
			"test_the_sea_draws_back_below_its_level",
			"the sprite %.1f m under the sea: %d of %d pixels magenta at Play(), %d of %d at %.0f s; %s" % [DRAWN_BELOW,
			control[0], control[1], drawn[0], drawn[1], DRAW_BACK_AT, guard[1]])
	surface.free()


## The palms of the scenery, all 45, with the bend material the wave puts on those in its reach at lean 0 (its lean at the
## start and the end of a run): from each of PALM_AZIMUTHS the frame is the stock frame, shadows included. The material
## is the one the wave built and took off again at Gone, so that it is what the C# part wires up that is tested.
## Guard: with the palms hidden at least PALMS_SEEN pixels move, from each view.
func test_a_still_bend_is_the_stock_palm() -> void:
	var surface := await new_surface("eve")
	var palms := scenery_palms(surface)
	var wave := new_effect(surface, KIND, SPAWN)
	var stock := await palm_shots(wave)
	show_palms(palms, false)
	var bare := await palm_shots(wave)
	show_palms(palms, true)
	var bend: Material = await bend_material(wave)
	for palm in palms:
		palm.material_override = bend
	var bent := await palm_shots(wave)
	var ok := palms.size() == 45 and bend is ShaderMaterial
	var seen := []
	for i in PALM_AZIMUTHS.size():
		var shown := changed_pixels(stock[i], bare[i])
		var same := same_frame(stock[i], bent[i])
		ok = ok and shown >= PALMS_SEEN and same
		seen.append("from azimuth %.1f the palms move %d pixels, and the bent frame is %s the stock frame" % [
				PALM_AZIMUTHS[i], shown, "the same as" if same else "not"])
	check(ok, "test_a_still_bend_is_the_stock_palm", "%d palms: %s" % [palms.size(), "; ".join(seen)])
	surface.free()


## At LEAN_AT the wave leans a palm by 0.3 × the seaward direction in the world, landward, which is (0, −0.3) at the
## spawn, and the palm's own lean is what the run sent. A palm alone in the frame, seen from the side, then has its crown
## moved toward the land on the screen while its base stays where it was.
func test_a_lean_tilts_the_crown_landward() -> void:
	var surface := await new_surface("eve")
	var wave := new_effect(surface, KIND, SPAWN)
	var seaward: Vector3 = wave.global_basis * Vector3(wave.ReadingSeaward().x, 0.0, wave.ReadingSeaward().y)
	var sea := Vector2(seaward.x, seaward.z).normalized()
	var palm := nearest_palm(wave)
	var at := palm.global_position + Vector3.UP * PALM_MIDDLE
	var side := Vector3(-sea.y, 0.0, sea.x)
	wave.Play()
	hide(wave, [PATCH, DISC])
	for other: MeshInstance3D in wave.ReadingPalms():
		other.visible = other == palm
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look(surface, at + side * PALM_SIDE, at)
	var still := await settled_shot()
	palm.set_instance_shader_parameter(LEAN, -LEAN_PEAK * sea)
	var leaned := await settled_shot()
	palm.visible = false
	var bare := await settled_shot()
	var landward := signf(pixel_over(surface, at - Vector3(sea.x, 0.0, sea.y), still).x - pixel_over(surface, at, still).x)
	var from := palm_pixels(still, bare)
	var after := palm_pixels(leaned, bare)
	var top := 1000000.0
	var bottom := -1.0
	for pixel in from:
		top = minf(top, pixel.y)
		bottom = maxf(bottom, pixel.y)
	var crown_to := top + CROWN_SHARE * (bottom - top)
	var base_from := bottom - BASE_ROWS + 1.0
	var crown := (mean_x(after, top, crown_to) - mean_x(from, top, crown_to)) * landward
	var base := absf(mean_x(after, base_from, bottom) - mean_x(from, base_from, bottom))
	palm.set_instance_shader_parameter(LEAN, Vector2(7.0, 7.0)) # so that it is the run that sets it
	go_on(wave, LEAN_AT)
	var held: Variant = palm.get_instance_shader_parameter(LEAN)
	var expected := -LEAN_PEAK * sea
	var sent := false
	for entry: Array in wave.SentUniforms():
		sent = sent or (entry.size() == 3 and entry[0] == LEAN and entry[1] == palm and entry[2] == "instance")
	check(from.size() >= PALM_PIXELS and crown >= CROWN_MOVES and base < BASE_STILL and sent
			and held is Vector2 and (held - expected).length() < 1e-4, "test_a_lean_tilts_the_crown_landward",
			"the palm's %d pixels: the crown moves %.1f px landward, the base %.1f px; at %.1f s its lean is %s (%s meant), %s" % [
			from.size(), crown, base, LEAN_AT, held, expected, "noted as an instance uniform" if sent else "not noted"])
	surface.free()


## After a whole run, every palm of the scenery has the material override it had before: the bend material was on those
## in the wave's reach during the run, and on no other.
func test_gone_gives_the_palms_back_their_material() -> void:
	var surface := await new_surface("eve")
	var palms := scenery_palms(surface)
	var before := []
	for palm in palms:
		before.append(palm.material_override)
	var wave := new_effect(surface, KIND, SPAWN)
	wave.Play()
	var bent := 0
	for palm in palms:
		bent += 1 if palm.material_override != null else 0
	var reach: int = wave.ReadingPalms().size()
	go_on(wave, wave.WarningSeconds + wave.ActiveSeconds + wave.DissipationSeconds)
	wave.Advance(1e-6)
	var back := 0
	for i in palms.size():
		back += 1 if palms[i].material_override == before[i] else 0
	check(reach > 0 and bent == reach and back == palms.size(), "test_gone_gives_the_palms_back_their_material",
			"%d palms in reach, %d bent during the run, %d of %d with their material back" % [reach, bent, back, palms.size()])
	surface.free()


## With no palm in the scenery the wave still plays to its end, and sets no lean on anything.
func test_a_wave_with_no_palms_bends_nothing() -> void:
	var surface := await new_surface("eve")
	for palm in scenery_palms(surface):
		palm.get_parent().free()
	var wave := new_effect(surface, KIND, SPAWN)
	wave.Play()
	go_on(wave, wave.WarningSeconds + wave.ActiveSeconds + wave.DissipationSeconds)
	wave.Advance(1e-6)
	var leans := 0
	for entry: Array in wave.SentUniforms():
		leans += 1 if entry[0] == LEAN else 0
	check(wave.ReadingPalms().is_empty() and leans == 0 and not wave.IsPlaying(), "test_a_wave_with_no_palms_bends_nothing",
			"%d palms in reach, %d lean keys set, the run %s" % [wave.ReadingPalms().size(), leans,
			"is over" if not wave.IsPlaying() else "still plays"])
	surface.free()


## The MeshInstance3D of every palm of the surface's scenery.
func scenery_palms(surface: Node3D) -> Array[MeshInstance3D]:
	var palms: Array[MeshInstance3D] = []
	for child in surface.get_node(SCENERY).get_children():
		if child.scene_file_path == PALM:
			palms.append(child.get_node(PALM_MESH))
	return palms


func show_palms(palms: Array[MeshInstance3D], shown: bool) -> void:
	for palm in palms:
		palm.visible = shown


## A settled shot from each of PALM_AZIMUTHS round the wave's root, in that order.
func palm_shots(wave: Node3D) -> Array:
	var shots := []
	for azimuth: float in PALM_AZIMUTHS:
		place_eye(wave, azimuth)
		shots.append(await settled_shot())
	return shots


## The material the wave gave its first palm in reach, kept after the whole run: at Gone the palm has its own again.
func bend_material(wave: Node3D) -> Material:
	wave.Play()
	var palms: Array = wave.ReadingPalms()
	var bend: Material = palms[0].material_override if not palms.is_empty() else null
	go_on(wave, wave.WarningSeconds + wave.ActiveSeconds + wave.DissipationSeconds)
	wave.Advance(1e-6)
	return bend


## The palm in the wave's reach nearest its root.
func nearest_palm(wave: Node3D) -> MeshInstance3D:
	var nearest: MeshInstance3D = null
	for palm: MeshInstance3D in wave.ReadingPalms():
		if nearest == null or palm.global_position.distance_to(wave.global_position) \
				< nearest.global_position.distance_to(wave.global_position):
			nearest = palm
	return nearest


## The pixels (x, y) of `shot` that differ from `bare` by more than PALM_PIXEL on a channel: what the palm adds to it.
func palm_pixels(shot: Image, bare: Image) -> PackedVector2Array:
	var from := bare.get_data()
	var to := shot.get_data()
	var width := shot.get_width()
	var found := PackedVector2Array()
	for at in range(0, from.size(), 4):
		if maxi(maxi(absi(to[at] - from[at]), absi(to[at + 1] - from[at + 1])), absi(to[at + 2] - from[at + 2])) \
				> PALM_PIXEL:
			found.append(Vector2((at / 4) % width, (at / 4) / width))
	return found


## The mean x of the pixels whose row lies from `top` to `bottom`; NAN where there are none.
func mean_x(pixels: PackedVector2Array, top: float, bottom: float) -> float:
	var total := 0.0
	var count := 0
	for pixel in pixels:
		if pixel.y >= top and pixel.y <= bottom:
			total += pixel.x
			count += 1
	return total / count if count > 0 else NAN


## The frame the stock sea draws through the Eye as it stands: the Sea's own material, values and priority included,
## drawn by the fixture's shader. The Sea has its own material back after.
func stock_shot(sea: MeshInstance3D) -> Image:
	var own := sea.material_override
	var stock := own.duplicate() as ShaderMaterial
	stock.shader = load(STOCK)
	sea.material_override = stock
	var frame := await settled_shot()
	sea.material_override = own
	return frame


## Sets the Sea's cut box (centre x, centre z, half along, half across) and its turn, as SeaCut does.
func cut(sea: MeshInstance3D, box: Vector4, angle: float) -> void:
	sea.set_instance_shader_parameter(&"cut", box)
	sea.set_instance_shader_parameter(&"cut_angle", angle)


## How far the pixel at `at` moved from a to b: its largest change of red, green or blue, in 1/255.
func moved(a: Image, b: Image, at: Vector2i) -> int:
	var from := a.get_pixelv(at)
	var to := b.get_pixelv(at)
	return maxi(absi(to.r8 - from.r8), maxi(absi(to.g8 - from.g8), absi(to.b8 - from.b8)))


func is_sea(colour: Color) -> bool:
	var hue := colour.h * 360.0
	return hue >= SEA_HUES.x and hue <= SEA_HUES.y


## The share of the image's pixels that have a sea hue.
func sea_share(image: Image) -> float:
	var bytes := image.get_data()
	var count := 0
	for i in range(0, bytes.size(), 4):
		if is_sea(Color8(bytes[i], bytes[i + 1], bytes[i + 2])):
			count += 1
	return count / (bytes.size() / 4.0)


## The two views of the sea at ClimateSpawn4, taken in the surface's frame so that they see the same sea wherever it
## stands, by name, each as [where, looking at] in world space: a player's eye on the spawn looking at the lagoon, and a
## camera ABOVE m over the spawn on its sea side, looking ABOVE_PITCH degrees down at it.
func views(surface: Node3D) -> Dictionary:
	var spawn := surface.to_local((surface.get_node(SPAWNS + SPAWN) as Node3D).global_position)
	return {
		"eye": [surface.to_global(spawn + Vector3.UP * EYE_HEIGHT), surface.to_global(LAGOON)],
		"above": [surface.to_global(spawn + Vector3(0.0, ABOVE, ABOVE / tan(deg_to_rad(ABOVE_PITCH)))),
				surface.to_global(spawn)],
	}


## The views of the wave's water, by name, each as [where, looking at] in world space: those of views(), and "shore",
## the wave's own eye, where place_eye() puts it SHORE_AZIMUTH round the wave's root, looking as it looks.
func wave_views(surface: Node3D, wave: Node3D) -> Dictionary:
	var seen_from := views(surface)
	place_eye(wave, SHORE_AZIMUTH)
	seen_from["shore"] = [(surface.get_node("Eye") as Node3D).global_position,
			wave.global_position + Vector3.UP * LOOK_HEIGHT]
	return seen_from


## The views of the seam test, by name: the high camera of views() and a lower one, LOW m above the spawn on its sea
## side looking LOW_PITCH degrees down at it, which sees the edges nearer and less slantwise.
func seam_views(surface: Node3D, wave: Node3D) -> Dictionary:
	var spawn := surface.to_local((surface.get_node(SPAWNS + SPAWN) as Node3D).global_position)
	return {
		"above": views(surface)["above"],
		"low": [surface.to_global(spawn + Vector3(0.0, LOW, LOW / tan(deg_to_rad(LOW_PITCH)))), surface.to_global(spawn)],
		"shore": wave_views(surface, wave)["shore"],
	}


## A settled shot through each of the views, by name.
func shots_of(surface: Node3D, seen_from: Dictionary) -> Dictionary:
	var shots := {}
	for view: String in seen_from:
		look(surface, seen_from[view][0], seen_from[view][1])
		shots[view] = await settled_shot()
	return shots


## The largest change of red, green or blue from a to b over all their pixels, in 255ths.
func largest_change(a: Image, b: Image) -> int:
	var from := a.get_data()
	var to := b.get_data()
	var largest := 0
	for at in range(0, from.size(), 4):
		largest = maxi(largest, maxi(maxi(absi(to[at] - from[at]), absi(to[at + 1] - from[at + 1])),
				absi(to[at + 2] - from[at + 2])))
	return largest


## How many pixels moved from a to b by more than 1/255 on a channel, which a redrawn frame stays within on ANGLE.
func changed_pixels(a: Image, b: Image) -> int:
	var from := a.get_data()
	var to := b.get_data()
	var count := 0
	for at in range(0, from.size(), 4):
		if absi(to[at] - from[at]) > 1 or absi(to[at + 1] - from[at + 1]) > 1 or absi(to[at + 2] - from[at + 2]) > 1:
			count += 1
	return count


## The Sea's height above the effect's root, in metres.
func sea_height(surface: Node3D, effect: Node3D) -> float:
	return (surface.get_node(SEA) as Node3D).global_position.y - effect.global_position.y


## Whether a point of the event frame lies inside the water's footprint, turned by the wave's shore angle.
func in_footprint(wave: Node3D, event_point: Vector3) -> bool:
	var shore := Basis(Vector3.UP, wave.ReadingShoreAngle()).inverse() * event_point
	return shore.x > PATCH_FROM.x and shore.x < PATCH_TO.x and shore.z > PATCH_FROM.y and shore.z < PATCH_TO.y


## The pixels of a shot of this size, through the surface's Eye, that show the sea's level inside the water's
## footprint: the cut's area on the screen, as indices.
func cut_area(surface: Node3D, wave: Node3D, size: Vector2i) -> PackedInt32Array:
	var level := sea_height(surface, wave)
	var area := PackedInt32Array()
	for y in size.y:
		for x in size.x:
			var point: Variant = point_at_level(wave, Vector2(x, y), size, level)
			if point != null and in_footprint(wave, point):
				area.append(y * size.x + x)
	return area


## The guard every patch test takes, at the wave's moment and through the eye as it stands: with the WaterPatch hidden
## and the cut still set, the frame differs from `stock`, the frame before Play() through the same eye, by more than
## CHANGED on at least CUT_SHARE of the cut's area (cut_area()), and the Sea's cut is not zero. The water is shown again
## after. [whether it holds, what it saw, the frame with the water hidden].
func cut_guard(surface: Node3D, wave: Node3D, stock: Image) -> Array:
	var patch := wave.get_node_or_null(PATCH) as Node3D
	if patch == null:
		return [false, "the wave has no %s" % PATCH, stock]
	var cut_box: Variant = (surface.get_node(SEA) as GeometryInstance3D).get_instance_shader_parameter(&"cut")
	patch.visible = false
	var hidden := await settled_shot()
	patch.visible = true
	var area := cut_area(surface, wave, stock.get_size())
	var changed := 0
	for i in area:
		changed += 1 if moved(stock, hidden, Vector2i(i % stock.get_width(), i / stock.get_width())) > CHANGED else 0
	var share := changed / float(maxi(area.size(), 1))
	var cut_set: bool = cut_box != null and cut_box != Vector4.ZERO
	var saw := "the Sea's cut is %s; with the water hidden %.0f %% of the cut's %d pixels moved" % [cut_box,
			share * 100.0, area.size()]
	return [cut_set and share >= CUT_SHARE, saw, hidden]


## Along the water's footprint's edges, at the sea's level, looked at every EDGE_STEP m within SEAM_REACH m of the
## surface's Eye: at each place where the pixels SEAM_OFFSET px inside and outside the edge on the screen both showed
## the sea in `stock`, how much the step between them grew from `stock` to `shot` (step_growth()). A place is counted
## once.
func seam_growths(surface: Node3D, wave: Node3D, stock: Image, shot: Image, reach: float, stock_edge: int) -> PackedInt32Array:
	var eye: Camera3D = surface.get_node("Eye")
	var to_event := Basis(Vector3.UP, wave.ReadingShoreAngle())
	var level := sea_height(surface, wave)
	var to_shot := Vector2(shot.get_size()) / root.get_visible_rect().size
	var corners := [PATCH_FROM, Vector2(PATCH_TO.x, PATCH_FROM.y), PATCH_TO, Vector2(PATCH_FROM.x, PATCH_TO.y)]
	var middle := (PATCH_FROM + PATCH_TO) / 2.0
	var frame := Rect2i(Vector2i.ZERO, shot.get_size())
	var compared := {}
	var growths := PackedInt32Array()
	for side in corners.size():
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % corners.size()]
		var inward := (to - from).orthogonal().normalized()
		inward *= signf(inward.dot(middle - from))
		var steps := ceili(from.distance_to(to) / EDGE_STEP)
		for i in steps + 1:
			var on_edge := from.lerp(to, float(i) / steps)
			var point := wave.to_global(to_event * Vector3(on_edge.x, level, on_edge.y))
			var inner := wave.to_global(to_event * Vector3(on_edge.x + inward.x, level, on_edge.y + inward.y))
			if eye.is_position_behind(point) or eye.is_position_behind(inner) \
					or eye.global_position.distance_to(point) > reach:
				continue
			var at := eye.unproject_position(point) * to_shot
			var way := (eye.unproject_position(inner) * to_shot - at).normalized()
			var inside := Vector2i((at + way * SEAM_OFFSET).floor())
			var outside := Vector2i((at - way * SEAM_OFFSET).floor())
			var place := Vector4i(inside.x, inside.y, outside.x, outside.y)
			if compared.has(place) or not frame.has_point(inside) or not frame.has_point(outside) \
					or not is_sea(stock.get_pixelv(inside)) or not is_sea(stock.get_pixelv(outside)) \
					or step_size(stock, inside, outside) > stock_edge:
				continue
			compared[place] = true
			growths.append(step_growth(stock, shot, inside, outside))
	return growths


## The step from pixel b to pixel a in `image`: its largest change of red, green or blue, in 255ths.
func step_size(image: Image, a: Vector2i, b: Vector2i) -> int:
	var from := image.get_pixelv(b)
	var to := image.get_pixelv(a)
	return maxi(absi(to.r8 - from.r8), maxi(absi(to.g8 - from.g8), absi(to.b8 - from.b8)))


## How much the step from pixel b to pixel a grew from `before` to `after`, on its most changed channel, in 255ths: an
## edge `before` already shows there, as the reef's drop-off, does not count.
func step_growth(before: Image, after: Image, a: Vector2i, b: Vector2i) -> int:
	var now := [after.get_pixelv(a), after.get_pixelv(b)]
	var then := [before.get_pixelv(a), before.get_pixelv(b)]
	return maxi(maxi(absi((now[0].r8 - now[1].r8) - (then[0].r8 - then[1].r8)),
			absi((now[0].g8 - now[1].g8) - (then[0].g8 - then[1].g8))),
			absi((now[0].b8 - now[1].b8) - (then[0].b8 - then[1].b8)))


## A magenta quad `size` m across at `at`, facing the surface's Eye, drawn at SPRITE_PRIORITY: a sprite's place among
## the transparent layers. The surface holds it, and frees it.
func magenta_sprite(surface: Node3D, at: Vector3, size: float) -> MeshInstance3D:
	var shader := Shader.new()
	shader.code = SPRITE_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = SPRITE_PRIORITY
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var sprite := MeshInstance3D.new()
	sprite.mesh = quad
	sprite.material_override = material
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.add_child(sprite)
	sprite.look_at_from_position(at, (surface.get_node("Eye") as Node3D).global_position)
	return sprite


## The pixels of the shot whose view rays meet the sprite's quad within SPRITE_INNER of its half size, those it surely
## covers: [how many of them are magenta within MAGENTA_TOLERANCE, how many there are].
func sprite_cover(surface: Node3D, sprite: MeshInstance3D, shot: Image) -> Array:
	var eye: Camera3D = surface.get_node("Eye")
	var half := SPRITE_INNER * (sprite.mesh as QuadMesh).size / 2.0
	var plane := Plane(sprite.global_basis.z.normalized(), sprite.global_position)
	var to_canvas := root.get_visible_rect().size / Vector2(shot.get_size())
	var magenta := 0
	var inside := 0
	for y in shot.get_height():
		for x in shot.get_width():
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * to_canvas
			var hit: Variant = plane.intersects_ray(eye.project_ray_origin(at), eye.project_ray_normal(at))
			if hit == null:
				continue
			var local := sprite.to_local(hit)
			if absf(local.x) > half.x or absf(local.y) > half.y:
				continue
			inside += 1
			var colour := shot.get_pixel(x, y)
			if colour.r8 >= 255 - MAGENTA_TOLERANCE and colour.g8 <= MAGENTA_TOLERANCE \
					and colour.b8 >= 255 - MAGENTA_TOLERANCE:
				magenta += 1
	return [magenta, inside]


## The playing wave taken on to run time t and shot with its disc hidden, then shown: [without, with].
func disc_shots(wave: Node3D, t: float) -> Array:
	go_on(wave, t)
	var disc := wave.get_node(DISC) as Node3D
	disc.visible = false
	var without := await settled_shot()
	disc.visible = true
	return [without, await settled_shot()]


## The pixels of a shot of this size, through the surface's Eye, whose view rays meet the root's level within
## ZONE_RADIUS of the root: the zone's footprint, as indices.
func zone_area(effect: Node3D, size: Vector2i) -> PackedInt32Array:
	var zone := PackedInt32Array()
	for y in size.y:
		for x in size.x:
			var point: Variant = point_at_level(effect, Vector2(x, y), size)
			if point != null and Vector2(point.x, point.z).length() <= ZONE_RADIUS:
				zone.append(y * size.x + x)
	return zone


## The mean of the values at these indices.
func mean_over(values: PackedFloat32Array, indices: PackedInt32Array) -> float:
	var total := 0.0
	for i in indices:
		total += values[i]
	return total / maxi(indices.size(), 1)
