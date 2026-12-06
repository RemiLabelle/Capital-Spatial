extends "res://tests/climate_harness.gd"
## Tests of how the climate effects look. Each measures one part's own contribution: the moment shot with the part
## shown and again with it hidden, every other child of the effect hidden in both. Here the warning disc, on the
## sandstorm at Adam's ClimateSpawn1, seen from ABOVE m over the zone's centre, looking ABOVE_PITCH degrees down at it;
## and the disc's height function, drawn by a probe (tests/climate_disc_probe.gdshader) against the run's reading:
## dotnet build "Nouveau projet de jeu.sln"   (Godot runs the built assembly)
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_look_test.gd
## and again with --rendering-driver opengl3_angle.
## A pixel's approach to alert red is how much closer its colour came to ALERT, in RGB distance from 0 to 1, when the
## disc was shown; it moves toward red when that is at least RED_STEP. Adam's fogged sand is already as red as the alert
## red, so a rise of red alone cannot tell the disc. A frame's mean approach is that of its pixels.
## The harness it extends fails a test on what the engine logs, and quits with 1 if a test fails or never reported.

const TESTS := [
	"test_the_disc_warns_in_red",
	"test_the_disc_settles_when_active",
	"test_the_disc_fades_out",
	"test_the_disc_follows_the_ground_and_sea",
	"test_two_discs_lie_on_their_own_ground",
]
const KIND := "sandstorm"
const SPAWN := "ClimateSpawn1"
const OTHER_SPAWN := "ClimateSpawn3" # a second storm's, on the same surface
const DISC := "WarningDisc"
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


func _initialize() -> void:
	begin()
	await run(test_the_disc_warns_in_red)
	await run(test_the_disc_settles_when_active)
	await run(test_the_disc_fades_out)
	await run(test_the_disc_follows_the_ground_and_sea)
	await run(test_two_discs_lie_on_their_own_ground)
	finish(TESTS)


## At WARNING_AT, in each of SECTORS sectors of the zone's footprint (the pixels that show the ground within ZONE_RADIUS
## of the zone's centre), at least SECTOR_SHARE of the pixels move toward red: the disc lies all round the centre.
## Guard: each sector holds at least SECTOR_PIXELS pixels.
func test_the_disc_warns_in_red() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	look_down_at(storm)
	storm.Play()
	var shots := await disc_shots(storm, WARNING_AT)
	if shots.is_empty():
		check(false, "test_the_disc_warns_in_red", "the sandstorm has no %s" % DISC)
		surface.free()
		return
	var tally := sector_tally(footprint(storm, shots[0].get_size()), approaches(shots[0], shots[1]))
	var held: Array = tally[0]
	var moved: Array = tally[1]
	var shares := range(SECTORS).map(func(sector: int) -> float: return moved[sector] / float(maxi(held[sector], 1)))
	var seen := held.all(func(count: int) -> bool: return count >= SECTOR_PIXELS)
	var red := shares.all(func(share: float) -> bool: return share >= SECTOR_SHARE)
	check(seen and red, "test_the_disc_warns_in_red",
			"at %.0f s the footprint's sectors hold %s pixels, of which %s move toward red" % [WARNING_AT, held,
			", ".join(shares.map(func(share: float) -> String: return "%.0f %%" % (share * 100.0)))])
	surface.free()


## From 0.3 s before the storm the disc settles to a faint fill and rim: at WARNING + 2 s its mean approach to red is
## lower than at WARNING_AT, and above SEEN.
func test_the_disc_settles_when_active() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	look_down_at(storm)
	storm.Play()
	var warning_shots := await disc_shots(storm, WARNING_AT)
	var active_shots := await disc_shots(storm, WARNING + 2.0)
	if warning_shots.is_empty():
		check(false, "test_the_disc_settles_when_active", "the sandstorm has no %s" % DISC)
		surface.free()
		return
	var warning := mean_approach(warning_shots[0], warning_shots[1])
	var active := mean_approach(active_shots[0], active_shots[1])
	check(active > SEEN and active < warning, "test_the_disc_settles_when_active",
			"the mean approach to red is %.6f at %.0f s, %.6f at %.0f s" % [warning, WARNING_AT, active, WARNING + 2.0])
	surface.free()


## The disc fades out over dissipation and is gone before the run ends: at TOTAL − 0.05 s the frame with it is the
## frame without it. Guard: at WARNING + ACTIVE + 0.5 s, dissipating, its mean approach to red is above SEEN.
func test_the_disc_fades_out() -> void:
	var surface := await new_surface("adam")
	var storm := new_effect(surface, KIND, SPAWN)
	look_down_at(storm)
	storm.Play()
	var fading_at := WARNING + ACTIVE + 0.5
	var fading_shots := await disc_shots(storm, fading_at)
	var ending_shots := await disc_shots(storm, TOTAL - 0.05)
	if fading_shots.is_empty():
		check(false, "test_the_disc_fades_out", "the sandstorm has no %s" % DISC)
		surface.free()
		return
	var fading := mean_approach(fading_shots[0], fading_shots[1])
	var gone := same_frame(ending_shots[0], ending_shots[1])
	check(fading > SEEN and gone, "test_the_disc_fades_out",
			"the mean approach to red is %.6f at %.1f s; at %.2f s the frame with the disc is %s the frame without" % [
			fading, fading_at, TOTAL - 0.05, "the same as" if gone else "not"])
	surface.free()


## At POINTS points of the zone the disc's height function, drawn by the probe with the run's ground and sea, is the
## reading's ground or the sea's level, whichever is higher, plus LIFT, within the probe's 0.03 m: on Adam's dunes at
## ClimateSpawn1 and on Ève's waterline at ClimateSpawn4. Guards: without the lift no point is within it; Adam's
## points span at least RELIEF of height; on Ève some points lie under the sea and some above it.
func test_the_disc_follows_the_ground_and_sea() -> void:
	var ok := true
	var seen := []
	for place: Array in PROBE_PLACES:
		var surface := await new_surface(place[0])
		var storm := new_effect(surface, KIND, place[1])
		var probe := material_of_file(DISC_PROBE, {&"points": zone_points()})
		var holder := MeshInstance3D.new() # under the effect, so that Play() sends the probe the run's ground and sea
		holder.material_override = probe
		storm.add_child(holder)
		storm.Play()
		var sea := sea_level(surface, storm)
		var grounds := Array(zone_points()).map(func(point: Vector2) -> float: return storm.ReadingHeightAt(point))
		var resting := grounds.map(func(ground: float) -> float: return maxf(ground, sea))
		var view := new_view(PROBE_VIEW, [Camera3D.new(), probe_quad(probe)])
		probe.set_shader_parameter(&"wanted", PackedFloat32Array(resting.map(func(h: float) -> float: return h + LIFT)))
		var lifted := white_columns(await shot_of(view))
		probe.set_shader_parameter(&"wanted", PackedFloat32Array(resting))
		var unlifted := white_columns(await shot_of(view))
		var under_sea := grounds.filter(func(ground: float) -> bool: return ground < sea).size()
		var relief: float = grounds.max() - grounds.min()
		var placed := (under_sea > 0 and under_sea < POINTS) if is_finite(sea) else relief >= RELIEF
		ok = ok and lifted == POINTS and unlifted == 0 and placed
		seen.append("%s %s: %d of %d white, %d without the lift; heights %.2f to %.2f m, %d points under the sea" % [
				place[0], place[1], lifted, POINTS, unlifted, grounds.min(), grounds.max(), under_sea])
		view.free()
		surface.free()
	check(ok, "test_the_disc_follows_the_ground_and_sea", "; ".join(seen))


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


## Puts the surface's Eye ABOVE m over the effect's root, on its +Z side, looking ABOVE_PITCH degrees down at it.
func look_down_at(effect: Node3D) -> void:
	var centre := effect.global_position
	look(effect.get_parent() as Node3D, centre + Vector3(0.0, ABOVE, ABOVE / tan(deg_to_rad(ABOVE_PITCH))), centre)


## The playing effect taken on to run time t and shot twice, with its disc hidden then shown, every other child of
## the effect hidden: [without, with]. Empty when the effect has no disc.
func disc_shots(effect: Node3D, t: float) -> Array:
	var disc := effect.get_node_or_null(DISC) as Node3D
	if disc == null:
		return []
	hide(effect, effect.get_children().map(func(child: Node) -> String: return child.name).filter(
			func(name: String) -> bool: return name != DISC))
	go_on(effect, t)
	disc.visible = false
	var without := await settled_shot()
	disc.visible = true
	return [without, await settled_shot()]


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
## its view ray meets the root's level, when that lies within ZONE_RADIUS of the root, the sector of that point, from
## 0 to SECTORS − 1, turning from the event frame's −X through −Z; −1 elsewhere. The window stretches its canvas, so
## the shot's pixels are scaled to the canvas the camera's rays are cast from.
func footprint(effect: Node3D, size: Vector2i) -> PackedInt32Array:
	var eye: Camera3D = (effect.get_parent() as Node3D).get_node("Eye")
	var to_canvas := root.get_visible_rect().size / Vector2(size)
	var level := Plane(Vector3.UP, effect.global_position)
	var sectors := PackedInt32Array()
	sectors.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * to_canvas
			var hit: Variant = level.intersects_ray(eye.project_ray_origin(at), eye.project_ray_normal(at))
			var sector := -1
			if hit != null:
				var point := effect.to_local(hit)
				if Vector2(point.x, point.z).length() <= ZONE_RADIUS:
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


## How many columns of the image are white all the way down: their pixels' red above one half.
func white_columns(image: Image) -> int:
	var count := 0
	for x in image.get_width():
		if range(image.get_height()).all(func(y: int) -> bool: return image.get_pixel(x, y).r > 0.5):
			count += 1
	return count
