import unittest

from settlement_kit.palette import (METAL_CAP, PAINTS, RESOURCE_COLOURS, RESOURCES, WIDTH, Paint, Slot, colour_row,
                                    light_row, rough_metal_row, uv)

# The spec's nine colours of the material drops and icons, after the landscape's.
MATERIAL_PAINTS = {
    "RUST": Paint((0.58, 0.38, 0.27), 0.80, 0.10),
    "OIL_SHEEN": Paint((0.20, 0.22, 0.30), 0.10, 0.0),
    "GRAPHITE_SHEEN": Paint((0.33, 0.35, 0.39), 0.45, 0.25),
    "COBALT_LIGHT": Paint((0.42, 0.62, 0.98), 0.30, 0.0, (0.04, 0.10, 0.22)),
    "PHOSPHATE_DARK": Paint((0.34, 0.58, 0.30), 0.70, 0.0),
    "LITHIUM_PALE": Paint((0.96, 0.80, 0.90), 0.60, 0.0),
    "PLASTIC": Paint((0.98, 0.78, 0.18), 0.35, 0.0),
    "COPPER": Paint((0.82, 0.48, 0.28), 0.35, 0.30),
    "CATHODE": Paint((0.52, 0.38, 0.85), 0.40, 0.10),
}


class PaletteTest(unittest.TestCase):
    def test_every_slot_has_one_paint(self):
        self.assertEqual(set(PAINTS), set(Slot))
        self.assertEqual(WIDTH, 64)
        self.assertEqual(len(Slot), 49)

    def test_the_material_slots_follow_the_landscape(self):
        self.assertEqual(Slot.LITHIUM, 39)
        self.assertEqual([slot.name for slot in Slot][40:], list(MATERIAL_PAINTS))

    def test_each_material_slot_keeps_its_square(self):
        """A slot's number is the square its faces read: a swap would repaint the built drops and icons."""
        numbered = [(slot.name, int(slot)) for slot in Slot if slot.name in MATERIAL_PAINTS]
        self.assertEqual(numbered, [(name, 40 + k) for k, name in enumerate(MATERIAL_PAINTS)])

    def test_the_material_paints(self):
        for name, paint in MATERIAL_PAINTS.items():
            with self.subTest(slot=name):
                self.assertEqual(PAINTS[Slot[name]], paint)

    def test_each_resource_has_one_colour(self):
        self.assertEqual(RESOURCES, ("iron", "oil", "plastic", "graphite", "cobalt", "phosphate", "lithium", "anode",
                                     "cathode", "battery"))
        self.assertEqual(tuple(RESOURCE_COLOURS), RESOURCES)
        self.assertEqual(RESOURCE_COLOURS, {
            "iron": Slot.IRON, "oil": Slot.OIL, "plastic": Slot.PLASTIC, "graphite": Slot.GRAPHITE,
            "cobalt": Slot.COBALT, "phosphate": Slot.PHOSPHATE, "lithium": Slot.LITHIUM, "anode": Slot.COPPER,
            "cathode": Slot.CATHODE, "battery": Slot.CYAN_GLOW})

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
        self.assertEqual(uv(Slot.CATHODE), (48.5 / 64, 0.5))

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
        self.assertEqual(glowing, {Slot.CYAN_GLOW, Slot.GLASS, Slot.FURNACE, Slot.LAMP, Slot.LAVA, Slot.COBALT,
                                   Slot.COBALT_LIGHT})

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
