import unittest

from settlement_kit.palette import METAL_CAP, PAINTS, WIDTH, Paint, Slot, colour_row, light_row, rough_metal_row, uv


class PaletteTest(unittest.TestCase):
    def test_every_slot_has_one_paint(self):
        self.assertEqual(set(PAINTS), set(Slot))
        self.assertEqual(WIDTH, 64)
        self.assertEqual(len(Slot), 40)

    def test_no_paint_is_metal_enough_to_turn_black(self):
        for slot, paint in PAINTS.items():
            with self.subTest(slot=slot.name):
                self.assertLessEqual(paint.metal, METAL_CAP)

    def test_a_paint_too_metallic_is_refused(self):
        with self.assertRaises(ValueError):
            Paint((1.0, 1.0, 1.0), 0.5, 0.6)

    def test_a_paint_out_of_range_is_refused(self):
        with self.assertRaises(ValueError):
            Paint((1.2, 0.0, 0.0), 0.5, 0.0)
        with self.assertRaises(ValueError):
            Paint((1.0, 1.0, 1.0), -0.1, 0.0)
        with self.assertRaises(ValueError):
            Paint((1.0, 1.0, 1.0), 0.5, 0.0, (0.0, 2.0, 0.0))

    def test_each_slot_reads_the_centre_of_its_own_square(self):
        self.assertEqual(uv(Slot.WHITE), (0.5 / 64, 0.5))
        self.assertEqual(uv(Slot.LITHIUM), (39.5 / 64, 0.5))

    def test_the_rows_hold_one_pixel_per_slot(self):
        for row in (colour_row(), rough_metal_row(), light_row()):
            self.assertEqual(len(row), WIDTH * 4)

    def test_rough_metal_follows_gltf_green_roughness_blue_metal(self):
        row = rough_metal_row()
        steel = Slot.STEEL * 4
        self.assertEqual(row[steel + 1], PAINTS[Slot.STEEL].roughness)
        self.assertEqual(row[steel + 2], PAINTS[Slot.STEEL].metal)

    def test_only_glowing_slots_give_light(self):
        row = light_row()
        glowing = {slot for slot in Slot if any(row[slot * 4 + c] > 0 for c in range(3))}
        self.assertEqual(glowing, {Slot.CYAN_GLOW, Slot.GLASS, Slot.FURNACE, Slot.LAMP, Slot.LAVA, Slot.COBALT})

    def test_the_squares_past_the_last_slot_are_black_in_every_row(self):
        for row in (colour_row(), rough_metal_row(), light_row()):
            self.assertEqual(row[len(Slot) * 4:], [0.0, 0.0, 0.0, 1.0] * (WIDTH - len(Slot)))

    def test_no_paint_is_red(self):
        for slot, paint in PAINTS.items():
            with self.subTest(slot=slot.name):
                r, g, b = paint.colour
                self.assertFalse(r > 0.6 and g < 0.3 and b < 0.3)


if __name__ == "__main__":
    unittest.main()
