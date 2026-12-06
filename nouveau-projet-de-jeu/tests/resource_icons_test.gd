extends SceneTree
## Tests of the HUD icons of the ten resources, headless:
## godot --headless --path . -s tests/resource_icons_test.gd [-- iron oil ...]
## Each icon is a 256 x 256 picture with mipmaps, so the HUD can shrink it cleanly. Its outline never reaches the
## picture's edge, the material fills a good part of it, and nothing in it is the red kept for alerts (GDD 7.1).
## Quits with 1 if a test fails.

const RESOURCES := ["iron", "oil", "plastic", "graphite", "cobalt", "phosphate", "lithium", "anode", "cathode", "battery"]
const SIZE := 256
const BORDER := 2 # pixels along each edge that stay clear
const MIN_COVER := 0.25 # the share of pixels the material and its outline cover

var failures := 0


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for resource in RESOURCES:
		if only.is_empty() or resource in only:
			test_icon(resource)
	print("FAILED: %d problem(s)" % failures if failures else "PASSED")
	quit(1 if failures else 0)


func expect(resource: String, condition: bool, problem: String) -> void:
	if not condition:
		failures += 1
		printerr("%s: %s" % [resource, problem])


func test_icon(resource: String) -> void:
	var path := "res://assets/ui/resource_icons/%s.png" % resource
	var texture := load(path) as Texture2D
	expect(resource, texture != null, "%s does not load as a texture" % path)
	if texture == null:
		return
	expect(resource, texture.get_size() == Vector2(SIZE, SIZE), "is %s, not %d x %d" % [texture.get_size(), SIZE, SIZE])
	var image := texture.get_image()
	expect(resource, image.has_mipmaps(), "has no mipmaps")
	if image.is_compressed():
		image.decompress()
	test_edge_is_clear(resource, image)
	test_cover(resource, image)


func is_edge(x: int, y: int, image: Image) -> bool:
	return x < BORDER or y < BORDER or x >= image.get_width() - BORDER or y >= image.get_height() - BORDER


func test_edge_is_clear(resource: String, image: Image) -> void:
	var touching := 0
	for y in image.get_height():
		for x in image.get_width():
			if is_edge(x, y, image) and image.get_pixel(x, y).a > 0.0:
				touching += 1
	expect(resource, touching == 0, "%d pixels within %d px of the edge are not clear" % [touching, BORDER])


func is_alert_red(colour: Color) -> bool:
	return colour.r > 0.6 and colour.g < 0.3 and colour.b < 0.3


func test_cover(resource: String, image: Image) -> void:
	var centre := image.get_pixel(image.get_width() / 2, image.get_height() / 2)
	expect(resource, centre.a > 0.99, "is not opaque at its centre (alpha %.2f)" % centre.a)
	var covered := 0
	var red := 0
	for y in image.get_height():
		for x in image.get_width():
			var colour := image.get_pixel(x, y)
			if colour.a > 0.5:
				covered += 1
				red += 1 if is_alert_red(colour) else 0
	var share := float(covered) / (image.get_width() * image.get_height())
	expect(resource, share >= MIN_COVER, "covers %.0f %% of its picture, less than %.0f %%" % [share * 100, MIN_COVER * 100])
	expect(resource, red == 0, "has %d pixels of alert red" % red)
