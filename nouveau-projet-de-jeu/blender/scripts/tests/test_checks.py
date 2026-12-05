import unittest

from settlement_kit.checks import check_model
from settlement_kit.model import AssetSpec, Box, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import block, box

SHED = AssetSpec("shed", Folder.BUILDINGS, lot=(4.0, 4.0), max_height=3.0, lowest=0.0, budget=100,
                 markers=("Door",), solid=True)
SOLID = (Box((0, 0, 1), (3.5, 3.5, 2)),)
DOOR = (Marker("Door", (0, -2.0, 0), (0, 1, 0)),)


def shed(*parts, markers=DOOR, solids=SOLID, spec=SHED, planet=Planet.EVE):
    body = block("body", (-1.75, -1.75, 0), (1.75, 1.75, 2.5), Slot.WHITE)
    return Model(spec, planet, (body, *parts), markers, solids)


class CheckTest(unittest.TestCase):
    def assert_problem(self, model, *words):
        problems = check_model(model)
        self.assertTrue(any(all(w in p for w in words) for p in problems), f"no {words} in {problems}")

    def test_a_sound_shed_has_no_problem(self):
        self.assertEqual(check_model(shed()), [])

    def test_a_part_in_the_air_floats(self):
        self.assert_problem(shed(box("kite", (0.5, 0.5, 0.5), Slot.CYAN).moved(0, 0, 2.8)), "kite", "floats")

    def test_a_part_resting_on_another_does_not_float(self):
        chimney = block("chimney", (0, 0, 2.5), (0.5, 0.5, 2.9), Slot.WHITE)
        self.assertEqual(check_model(shed(chimney)), [])

    def test_a_sheet_is_paper_thin(self):
        self.assert_problem(shed(block("sheet", (-1, -1.76, 1), (1, -1.755, 2), Slot.CYAN)), "sheet", "thin")

    def test_a_flush_stripe_of_another_colour_flickers(self):
        proud = block("stripe", (-1.75, -1.85, 1.0), (1.75, -1.75, 1.2), Slot.CYAN)
        flush = block("stripe", (-1.0, -1.75, 1.0), (1.0, -1.65, 1.2), Slot.CYAN)
        self.assertEqual(check_model(shed(proud)), [])
        self.assert_problem(shed(flush), "stripe", "flicker")

    def test_a_flush_part_of_the_same_colour_does_not_flicker(self):
        trim = block("trim", (-1.0, -1.75, 1.0), (1.0, -1.65, 1.2), Slot.WHITE)
        cap = block("cap", (-1.0, -1.0, 2.4), (1.0, 1.0, 2.5), Slot.WHITE)
        self.assertEqual(check_model(shed(trim, cap)), [])

    def test_faces_that_only_share_an_edge_do_not_flicker(self):
        left = block("left", (-1.75, -1.85, 0.5), (0.0, -1.75, 0.7), Slot.CYAN)
        right = block("right", (0.0, -1.85, 0.5), (1.75, -1.75, 0.7), Slot.PANEL)
        self.assertEqual(check_model(shed(left, right)), [])

    def test_a_shed_too_wide_for_its_lot(self):
        self.assert_problem(shed(block("porch", (1.75, -1, 0), (2.2, 1, 0.3), Slot.WOOD)), "lot")

    def test_a_shed_that_leaves_its_lot_empty(self):
        tiny = Model(SHED, Planet.EVE, (block("hut", (-0.5, -0.5, 0), (0.5, 0.5, 1), Slot.WHITE),), DOOR, SOLID)
        self.assert_problem(tiny, "fills")

    def test_a_shed_too_high(self):
        self.assert_problem(shed(block("mast", (0, 0, 2.5), (0.1, 0.1, 3.2), Slot.STEEL)), "high")

    def test_a_shed_digging_below_its_lowest_point(self):
        self.assert_problem(shed(block("cellar", (0, 0, -0.5), (1, 1, 0), Slot.CONCRETE)), "below")

    def test_a_shed_that_never_touches_the_ground(self):
        hover = Model(SHED, Planet.EVE, (block("body", (-1.75, -1.75, 0.2), (1.75, 1.75, 2.5), Slot.WHITE),),
                      DOOR, SOLID)
        self.assert_problem(hover, "ground")

    def test_a_shed_over_its_triangle_budget(self):
        spec = AssetSpec("shed", Folder.BUILDINGS, (4.0, 4.0), 3.0, 0.0, 11, ("Door",), True)
        self.assert_problem(shed(spec=spec), "triangles")

    def test_a_missing_and_a_stray_marker(self):
        self.assert_problem(shed(markers=()), "Door", "missing")
        stray = DOOR + (Marker("Chimney", (0, 0, 2.5)),)
        self.assert_problem(shed(markers=stray), "Chimney", "unexpected")

    def test_a_marker_outside_the_lot(self):
        self.assert_problem(shed(markers=(Marker("Door", (0, -3, 0)),)), "Door", "outside")

    def test_a_marker_needs_a_direction(self):
        with self.assertRaises(ValueError):
            Marker("Door", (0, 0, 0), (0, 0, 0))

    def test_a_building_needs_a_solid_inside_its_lot(self):
        self.assert_problem(shed(solids=()), "solid")
        self.assert_problem(shed(solids=(Box((0, 0, 1), (5, 1, 1)),)), "solid", "outside")

    def test_a_vehicle_has_no_solid(self):
        cart = AssetSpec("cart", Folder.VEHICLES, (4.0, 4.0), 3.0, 0.0, 100, ("Door",), False)
        self.assert_problem(shed(spec=cart, planet=None), "solid")
        self.assertEqual(check_model(shed(spec=cart, planet=None, solids=())), [])

    def test_names_come_from_the_asset_and_the_planet(self):
        self.assertEqual(shed().name, "ShedEve")
        self.assertEqual(shed(planet=Planet.ADAM).file, "shed_adam")
        dock = AssetSpec("receiving_dock", Folder.BUILDINGS, (8, 8), 8, 0, 3000, (), True)
        self.assertEqual(Model(dock, None, (), (), ()).name, "ReceivingDock")
        self.assertEqual(Model(dock, None, (), (), ()).file, "receiving_dock")
        self.assertEqual(Model(dock, None, (), (), ()).godot_path, "res://assets/buildings/receiving_dock/receiving_dock")

    def test_a_building_gets_one_solid_object_and_a_vehicle_none(self):
        self.assertEqual(shed().solid_groups, (SOLID,))
        self.assertEqual(shed(solids=()).solid_groups, ())

    def test_a_marker_turns_to_face_its_direction(self):
        def euler(facing):
            return tuple(round(a, 6) for a in Marker("M", (0, 0, 0), facing).euler)
        self.assertEqual(euler((0, 1, 0)), (0, 0, 0))
        self.assertEqual(euler((1, 0, 0)), (0, 0, round(-1.5707963, 6)))
        self.assertEqual(euler((0, -2, 0)), (0, 0, round(3.1415927, 6)))
        self.assertEqual(euler((0, 0, -1)), (round(-1.5707963, 6), 0, 0))


if __name__ == "__main__":
    unittest.main()
