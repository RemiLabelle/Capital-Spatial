extends "res://tests/climate_harness.gd"
## Tests of the climate harness's own picture helpers (same_frame, agree_within_a_bit, share_within, changed_pixels, delta,
## pixel_change), which every climate picture test trusts: if one of them says "the same" wrongly, all of those pass wrongly.
## The images are made by hand and need no renderer's frame, but the driver decides what same_frame lets through.
## godot --path . --resolution 480x270 --fixed-fps 60 -s tests/climate_harness_test.gd
## and again with --rendering-driver opengl3_angle.

const TESTS := [
	"test_same_frame_follows_the_driver",
	"test_a_frame_agrees_with_itself_to_within_a_bit",
	"test_one_off_agrees_two_off_does_not",
	"test_a_handful_of_pixels_may_differ_but_not_many",
	"test_a_size_mismatch_never_agrees",
	"test_share_within_changed_pixels_delta_and_pixel_change",
]
const SIZE := Vector2i(100, 100)


func _initialize() -> void:
	begin()
	await run(test_same_frame_follows_the_driver)
	await run(test_a_frame_agrees_with_itself_to_within_a_bit)
	await run(test_one_off_agrees_two_off_does_not)
	await run(test_a_handful_of_pixels_may_differ_but_not_many)
	await run(test_a_size_mismatch_never_agrees)
	await run(test_share_within_changed_pixels_delta_and_pixel_change)
	finish(TESTS)


## A grey image of this size.
func _filled(size: Vector2i) -> Image:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color8(100, 100, 100, 255))
	return image


## `image` with the red of its first `count` pixels moved by `by` 255ths.
func moved(image: Image, count: int, by: int) -> Image:
	var out := image.duplicate() as Image
	for i in count:
		var at := Vector2i(i % SIZE.x, i / SIZE.x)
		var colour := out.get_pixelv(at)
		out.set_pixelv(at, Color8(colour.r8 + by, colour.g8, colour.b8, 255))
	return out


func test_same_frame_follows_the_driver() -> void:
	var image := _filled(SIZE)
	var one := moved(image, 1, 1)
	var two := moved(image, 1, 2)
	var ok := same_frame(image, image.duplicate()) and not same_frame(image, two) and same_frame(image, one) == is_angle() \
			and not same_frame(image, _filled(SIZE + Vector2i.ONE))
	check(ok, "test_same_frame_follows_the_driver",
			"identical frames match, 2/255 off never does, 1/255 off does only on ANGLE (here %s)" % is_angle())


func test_a_frame_agrees_with_itself_to_within_a_bit() -> void:
	var image := _filled(SIZE)
	check(agree_within_a_bit(image, image.duplicate()), "test_a_frame_agrees_with_itself_to_within_a_bit", "")


func test_one_off_agrees_two_off_does_not() -> void:
	var image := _filled(SIZE)
	var ok := agree_within_a_bit(image, moved(image, 3, 1)) and agree_within_a_bit(image, moved(image, 3, -1)) \
			and not agree_within_a_bit(image, moved(image, 1, 2)) and not agree_within_a_bit(image, moved(image, 1, -2))
	check(ok, "test_one_off_agrees_two_off_does_not", "3 pixels 1/255 off agree on every driver; one 2/255 off never does")


func test_a_handful_of_pixels_may_differ_but_not_many() -> void:
	var image := _filled(SIZE)
	var limit := int(A_BIT_SHARE * SIZE.x * SIZE.y)
	var ok := agree_within_a_bit(image, moved(image, limit, 1)) and not agree_within_a_bit(image, moved(image, limit + 1, 1))
	check(ok, "test_a_handful_of_pixels_may_differ_but_not_many",
			"%d pixels 1/255 off agree, %d do not" % [limit, limit + 1])


func test_a_size_mismatch_never_agrees() -> void:
	var image := _filled(SIZE)
	var other := _filled(SIZE + Vector2i(1, 0))
	check(not agree_within_a_bit(image, other) and not same_frame(image, other), "test_a_size_mismatch_never_agrees", "")


func test_share_within_changed_pixels_delta_and_pixel_change() -> void:
	var image := _filled(SIZE)
	var edited := moved(image, 50, 5)
	var share := share_within(image, edited, 4)
	var within_five := share_within(image, edited, 5)
	var changed := changed_pixels(image, edited)
	var one_off := changed_pixels(image, moved(image, 50, 1))
	var change := delta(image, edited).get_pixel(0, 0).r
	var pixel := pixel_change(image, edited, Vector2i(0, 0))
	var untouched := pixel_change(image, edited, Vector2i(99, 99))
	var total := SIZE.x * SIZE.y
	var ok := is_equal_approx(share, (total - 50.0) / total) and within_five == 1.0 and changed == 50 and one_off == 0 \
			and is_equal_approx(change, 5.0 / 255.0) and pixel == 5 and untouched == 0
	check(ok, "test_share_within_changed_pixels_delta_and_pixel_change",
			"share %s, within 5: %s, changed %d, one-off changed %d, delta %s, pixel change %d, untouched %d"
			% [share, within_five, changed, one_off, change, pixel, untouched])
