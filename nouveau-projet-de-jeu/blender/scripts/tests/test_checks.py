import unittest

from settlement_kit.checks import GROUND, LOT_MARGIN, TOUCH, check_model, is_closed
from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, block, box

SHED = AssetSpec("shed", Folder.BUILDINGS, lot=(4.0, 4.0), max_height=3.0, lowest=0.0, budget=100,
                 markers=("Door",), collision=Collision.BOXES)
SOLID = (Box((0, 0, 1), (3.5, 3.5, 2)),)
DOOR = (Marker("Door", (0, -2.0, 0), (0, 1, 0)),)


def shed(*parts, markers=DOOR, solids=SOLID, spec=SHED, planet=Planet.EVE):
    body = block("body", (-1.75, -1.75, 0), (1.75, 1.75, 2.5), Slot.WHITE)
    return Model(spec, planet, (body, *parts), markers, solids)


def problems_with(*blocks):
    """The problems of a shed carrying these blocks, each given as block's (name, low, high, slot)."""
    return check_model(shed(*(block(*data) for data in blocks)))


class CheckTest(unittest.TestCase):
    def assert_problem(self, model, *words):
        problems = check_model(model)
        self.assertTrue(any(all(w in p for w in words) for p in problems), f"no {words} in {problems}")

    def test_a_sound_shed_has_no_problem(self):
        self.assertEqual(check_model(shed()), [])

    def test_checks_refuse_an_unknown_resource(self):
        spec = AssetSpec("ore_drop", Folder.PICKUPS, (1.0, 1.0), 1.0, 0.0, 100, (), Collision.NONE, icon="iorn")
        ore = block("ore", (-0.4, -0.4, 0), (0.4, 0.4, 0.5), Slot.RUST)
        self.assertEqual(check_model(Model(spec, None, (ore,))),
                         ["OreDrop draws the icon of an unknown resource: iorn"])

    def test_checks_refuse_an_asset_that_writes_nothing(self):
        spec = AssetSpec("oil_icon", Folder.NONE, (1.0, 1.0), 1.0, 0.0, 100, (), Collision.NONE)
        drum = block("drum", (-0.4, -0.4, 0), (0.4, 0.4, 0.8), Slot.OIL)
        self.assertEqual(check_model(Model(spec, None, (drum,))), ["OilIcon writes nothing: no scene and no icon"])

    def test_an_icon_only_asset_of_a_known_resource_is_sound(self):
        spec = AssetSpec("oil_icon", Folder.NONE, (1.0, 1.0), 1.0, 0.0, 100, (), Collision.NONE, icon="oil")
        drum = block("drum", (-0.4, -0.4, 0), (0.4, 0.4, 0.8), Slot.OIL)
        self.assertEqual(check_model(Model(spec, None, (drum,))), [])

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
        trim = ("trim", (-1.0, -1.75, 1.0), (1.0, -1.65, 1.2), Slot.WHITE)
        cap = ("cap", (-1.0, -1.0, 2.4), (1.0, 1.0, 2.5), Slot.WHITE)
        self.assertEqual(problems_with(trim, cap), [])

    def test_faces_that_only_share_an_edge_do_not_flicker(self):
        left = ("left", (-1.75, -1.85, 0.5), (0.0, -1.75, 0.7), Slot.CYAN)
        right = ("right", (0.0, -1.85, 0.5), (1.75, -1.75, 0.7), Slot.PANEL)
        self.assertEqual(problems_with(left, right), [])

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

    def test_checks_refuse_a_solid_where_none_is_asked(self):
        cart = AssetSpec("port_boat", Folder.VEHICLES, (4.0, 4.0), 3.0, 0.0, 100, ("Door",), Collision.NONE)
        self.assertIn("PortBoat asks for no collision and carries a solid", check_model(shed(spec=cart, planet=None)))
        self.assertEqual(check_model(shed(spec=cart, planet=None, solids=())), [])

    def test_checks_refuse_boxes_on_a_mesh_collision(self):
        ground = AssetSpec("ground", Folder.SURFACE, (4.0, 4.0), 3.0, 0.0, 100, ("Door",), Collision.MESH)
        self.assertIn("GroundEve collides with its own mesh and carries boxes too", check_model(shed(spec=ground)))
        self.assertEqual(check_model(shed(spec=ground, solids=())), [])

    def test_names_come_from_the_asset_and_the_planet(self):
        self.assertEqual(shed().name, "ShedEve")
        self.assertEqual(shed(planet=Planet.ADAM).file, "shed_adam")
        dock = AssetSpec("receiving_dock", Folder.BUILDINGS, (8, 8), 8, 0, 3000, (), Collision.BOXES)
        self.assertEqual(Model(dock, None, (), (), ()).name, "ReceivingDock")
        self.assertEqual(Model(dock, None, (), (), ()).file, "receiving_dock")
        self.assertEqual(Model(dock, None, (), (), ()).godot_path, "res://assets/buildings/receiving_dock/receiving_dock")

    def test_box_collision_is_its_boxes_as_parts(self):
        (group,) = shed().solid_groups
        self.assertEqual([part.bounds for part in group], [box.bounds for box in SOLID])

    def test_a_mesh_collision_is_the_model_itself(self):
        ground = AssetSpec("ground", Folder.SURFACE, (4.0, 4.0), 3.0, 0.0, 100, (), Collision.MESH)
        parts = (block("body", (-1, -1, 0), (1, 1, 1), Slot.WHITE),)
        self.assertEqual(Model(ground, None, parts).solid_groups, (parts,))

    def test_no_collision_has_no_solid(self):
        cart = AssetSpec("cart", Folder.VEHICLES, (4.0, 4.0), 3.0, 0.0, 100, (), Collision.NONE)
        self.assertEqual(Model(cart, None, (), (), ()).solid_groups, ())
        self.assertEqual(Model(cart, None, (), (), SOLID).solid_groups, (), "not even from boxes it carries")

    def test_box_collision_without_boxes_has_no_solid(self):
        self.assertEqual(shed(solids=()).solid_groups, ())

    def test_a_marker_turns_to_face_its_direction(self):
        def euler(facing):
            return tuple(round(a, 6) for a in Marker("M", (0, 0, 0), facing).euler)
        self.assertEqual(euler((0, 1, 0)), (0, 0, 0))
        self.assertEqual(euler((1, 0, 0)), (0, 0, round(-1.5707963, 6)))
        self.assertEqual(euler((0, -2, 0)), (0, 0, round(3.1415927, 6)))
        self.assertEqual(euler((0, 0, -1)), (round(-1.5707963, 6), 0, 0))
        self.assertEqual(euler((0, 1, 1)), (round(0.7853982, 6), 0, 0))

    def test_a_box_spans_half_its_size_round_its_centre(self):
        self.assertEqual(Box((1, 2, 3), (2, 4, 6)).bounds, ((0.0, 0.0, 0.0), (2.0, 4.0, 6.0)))

    def test_a_box_between_two_corners_spans_them(self):
        self.assertEqual(Box.between((-1, 0, 2), (3, 2, 5)), Box((1, 1, 3.5), (4, 2, 3)))


HALL = AssetSpec("hall", Folder.BUILDINGS, lot=(4.0, 8.0), max_height=3.0, lowest=0.0, budget=100,
                 markers=("Beacon",), collision=Collision.BOXES)
HALL_SOLID = (Box((0, 0, 1), (3.5, 7.5, 2)),)


def hall(low, high, beacon=(0, 0, 2.5), *parts):
    return Model(HALL, Planet.ADAM, (block("body", low, high, Slot.WHITE), *parts), (Marker("Beacon", beacon),),
                 HALL_SOLID)


class CheckEdgeTest(unittest.TestCase):
    def test_the_exact_message_names_both_flickering_parts(self):
        flush = block("stripe", (-1.0, -1.75, 1.0), (1.0, -1.65, 1.2), Slot.CYAN)
        self.assertEqual(check_model(shed(flush)), ["body and stripe flicker: faces of two colours lie on one plane"])

    def test_a_doubled_face_breaks_a_part(self):
        crate = box("crate", (1, 1, 1), Slot.WHITE)
        self.assertTrue(is_closed(crate))
        self.assertFalse(is_closed(Part("crate", crate.verts, crate.faces + crate.faces[:1], crate.slots + crate.slots[:1])))

    def test_a_flat_part_is_paper_thin(self):
        slab = block("flat", (0, 0, 0), (1, 1, 1), Slot.WHITE)
        flat = Part("flat", tuple((x, y, 0.0) for x, y, _ in slab.verts), slab.faces, slab.slots)
        self.assertIn("flat is paper-thin (0.0 mm)", check_model(shed(flat)))

    def test_a_thin_part_says_how_thin(self):
        self.assertIn("sheet is paper-thin (5.0 mm)", check_model(shed(block("sheet", (-1, -1.76, 1), (1, -1.755, 2), Slot.CYAN))))

    def test_a_part_exactly_a_touch_above_or_beside_another_does_not_float(self):
        above = block("kite", (0, 0, 2.5 + TOUCH), (0.5, 0.5, 2.9), Slot.CYAN)
        beside = block("lamp", (-1.95, -0.5, 1.0), (-1.75 - TOUCH, 0.5, 1.5), Slot.LAMP)
        self.assertEqual(-1.75 - TOUCH + TOUCH, -1.75)
        self.assertEqual(check_model(shed(above)), [])
        self.assertEqual(check_model(shed(beside)), [])

    def test_a_model_lifted_exactly_to_the_ground_tolerance_stands(self):
        model = Model(SHED, Planet.EVE, (block("body", (-1.75, -1.75, GROUND), (1.75, 1.75, 2.5), Slot.WHITE),), DOOR, SOLID)
        self.assertEqual(check_model(model), [])

    def test_a_long_lot_is_measured_on_each_axis(self):
        self.assertEqual(check_model(hall((-1.75, -3.75, 0), (1.75, 3.75, 2.5))), [])
        self.assertIn("HallAdam leaves its lot of 4.0 x 8.0 m: x -2.50 to 2.50, y -3.75 to 3.75",
                      check_model(hall((-2.5, -3.75, 0), (2.5, 3.75, 2.5))))
        self.assertEqual(check_model(hall((-0.5, -3.75, 0), (0.5, 3.75, 2.5))),
                         ["HallAdam fills less than 70% of its lot: 1.00 x 7.50 m"])

    def test_a_lot_is_filled_on_each_axis_on_its_own(self):
        self.assertEqual(check_model(hall((-1.75, -1.0, 0), (1.75, 1.0, 2.5))),
                         ["HallAdam fills less than 70% of its lot: 3.50 x 2.00 m"])
        self.assertEqual(check_model(hall((-1.4, -2.8, 0), (1.4, 2.8, 2.5))), [])

    def test_the_message_names_the_two_flickering_parts_wherever_they_are(self):
        first = ("first", (-1.0, -1.85, 1.0), (0.5, -1.75, 1.2), Slot.CYAN)
        second = ("second", (0.0, -1.85, 1.0), (1.0, -1.75, 1.2), Slot.WHITE)
        self.assertEqual(problems_with(first, second),
                         ["first and second flicker: faces of two colours lie on one plane"])

    def test_a_model_exactly_on_the_lot_margin_fits(self):
        x, y = 2.0 + LOT_MARGIN, 4.0 + LOT_MARGIN
        self.assertEqual(check_model(hall((-x, -y, 0), (x, y, 2.5))), [])

    def test_markers_may_sit_on_the_margins_of_the_height(self):
        for z in (-LOT_MARGIN, 3.0 + LOT_MARGIN, 3.005):
            with self.subTest(z=z):
                self.assertEqual(check_model(hall((-1.75, -3.75, 0), (1.75, 3.75, 2.5), (0, 0, z))), [])

    def test_a_model_within_the_height_margin_fits(self):
        for top in (3.005, 3.0 + LOT_MARGIN):
            with self.subTest(top=top):
                self.assertEqual(check_model(hall((-1.75, -3.75, 0), (1.75, 3.75, top))), [])
        self.assertEqual(check_model(hall((-1.75, -3.75, -LOT_MARGIN), (1.75, 3.75, 2.5))), [])

    def test_digging_too_deep_says_how_deep(self):
        cellar = block("cellar", (0, 0, -0.5), (1, 1, 0), Slot.CONCRETE)
        self.assertIn("ShedEve goes 0.50 m below the ground, lower than 0.0", check_model(shed(cellar)))

    def test_a_model_exactly_on_its_budget_fits(self):
        spec = AssetSpec("shed", Folder.BUILDINGS, (4.0, 4.0), 3.0, 0.0, 12, ("Door",), True)
        self.assertEqual(check_model(shed(spec=spec)), [])

    def test_long_faces_overlapping_by_a_hair_do_not_flicker(self):
        tower = AssetSpec("tower", Folder.BUILDINGS, (12.0, 4.0), 12.0, 0.0, 100, (), True)
        left = block("left", (-5.0, -1.5, 0), (0.00005, 1.5, 10.0), Slot.WHITE)
        right = block("right", (0.0, -1.5, 0), (5.0, 1.5, 10.0), Slot.PANEL)
        self.assertEqual(check_model(Model(tower, None, (left, right), (), (Box((0, 0, 5), (10, 3, 10)),))), [])


if __name__ == "__main__":
    unittest.main()
