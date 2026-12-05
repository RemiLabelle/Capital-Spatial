import math
import unittest

from settlement_kit.checks import is_closed, signed_volume
from settlement_kit.palette import Slot
from settlement_kit.shapes import (
    Part, arch_shell, beam, block, box, capsule_x, chamfered_box, cylinder, determinant, dome, extrude, extrude_x,
    extrude_y, lathe, outline_area, snap,
    sphere,
)


def close(a, b, places=6):
    return all(abs(x - y) < 10 ** -places for x, y in zip(a, b))


class ShapeTest(unittest.TestCase):
    def assert_solid(self, part: Part, volume: float, tolerance: float = 1e-6):
        self.assertTrue(is_closed(part), f"{part.name} has a hole")
        self.assertAlmostEqual(signed_volume(part), volume, delta=tolerance)

    def test_a_box_is_a_closed_outward_box(self):
        part = box("crate", (2.0, 3.0, 4.0), Slot.WHITE)
        self.assert_solid(part, 24.0)
        self.assertEqual(len(part.faces), 6)
        self.assertEqual(part.triangles, 12)
        self.assertTrue(close(part.bounds[0], (-1, -1.5, -2)) and close(part.bounds[1], (1, 1.5, 2)))

    def test_a_block_spans_its_two_corners(self):
        part = block("slab", (0, 0, 0), (4, 2, 0.5), Slot.CONCRETE)
        self.assert_solid(part, 4.0)
        self.assertEqual(part.bounds, ((0, 0, 0), (4, 2, 0.5)))

    def test_corners_in_any_order_make_the_same_block(self):
        self.assertEqual(block("a", (4, 2, 0.5), (0, 0, 0), Slot.WHITE).bounds, ((0, 0, 0), (4, 2, 0.5)))

    def test_a_cylinder_has_the_volume_of_its_polygon(self):
        sides, r, h = 8, 1.0, 2.0
        polygon = sides / 2 * r * r * math.sin(2 * math.pi / sides)
        self.assert_solid(cylinder("silo", r, h, sides, Slot.WHITE), polygon * h)

    def test_a_cylinder_can_start_above_the_ground(self):
        self.assertAlmostEqual(cylinder("band", 1.0, 0.2, 8, Slot.CYAN, z0=3.0).bounds[0][2], 3.0)

    def test_lathe_bands_and_caps_take_their_own_slots(self):
        part = lathe("chimney", [(0.5, 0), (0.5, 1), (0.5, 1.2), (0.5, 3)], 6, Slot.WHITE,
                     bands=[Slot.WHITE, Slot.CYAN_GLOW, Slot.WHITE], top=Slot.OPENING)
        self.assertEqual(part.slots.count(Slot.CYAN_GLOW), 6)
        self.assertEqual(part.slots.count(Slot.OPENING), 1)
        self.assertEqual(part.slots.count(Slot.WHITE), 13)

    def test_lathe_bands_must_match_the_profile(self):
        with self.assertRaises(ValueError):
            lathe("bad", [(1, 0), (1, 1)], 6, Slot.WHITE, bands=[Slot.WHITE, Slot.CYAN])

    def test_a_cone_and_a_sphere_close_on_their_apexes(self):
        sides = 12
        base = sides / 2 * math.sin(2 * math.pi / sides)
        self.assert_solid(lathe("cone", [(1, 0), (0, 3)], sides, Slot.WHITE), base * 3 / 3)
        ball = sphere("ball", 1.0, 16, 8, Slot.LAMP)
        self.assertTrue(is_closed(ball))
        self.assertGreater(signed_volume(ball), 0.9 * 4 / 3 * math.pi)
        self.assertLess(signed_volume(ball), 4 / 3 * math.pi)

    def test_an_upside_down_cone_closes_on_its_bottom_apex(self):
        sides = 6
        base = sides / 2 * math.sin(2 * math.pi / sides)
        self.assert_solid(lathe("funnel", [(0, 0), (1, 2)], sides, Slot.STEEL), base * 2 / 3)

    def test_a_dome_stands_on_a_flat_base(self):
        part = dome("dome", 2.0, 16, 4, Slot.WHITE)
        self.assertTrue(is_closed(part))
        self.assertAlmostEqual(part.bounds[0][2], 0.0)
        self.assertAlmostEqual(part.bounds[1][2], 2.0)
        self.assertGreater(signed_volume(part), 0)

    def test_a_capsule_lies_along_x_centred(self):
        part = capsule_x("pod", 1.0, 4.0, 12, 3, Slot.WHITE)
        self.assertTrue(is_closed(part))
        self.assertGreater(signed_volume(part), 0)
        (x0, y0, z0), (x1, y1, z1) = part.bounds
        self.assertAlmostEqual(x0, -3.0)
        self.assertAlmostEqual(x1, 3.0)
        self.assertAlmostEqual(z1, math.cos(math.pi / 12), places=6, msg="a flat side on top, to stack on")

    def test_a_concave_outline_extrudes_into_a_closed_prism(self):
        outline = [(0, 0), (2, 0), (2, 1), (1, 1), (1, 2), (0, 2)]
        self.assert_solid(extrude("ell", outline, 0.0, 0.5, Slot.WHITE), 3 * 0.5)

    def test_a_side_outline_extrudes_across_x(self):
        stairs = [(0, 0), (2, 0), (2, 1), (1, 1), (1, 0.5), (0, 0.5)]
        part = extrude_x("stairs", stairs, -0.5, 1.0, Slot.WOOD)
        self.assert_solid(part, 1.5 * 1.5)
        self.assertEqual(tuple(round(c, 9) for c in part.bounds[0]), (-0.5, 0, 0))
        self.assertEqual(tuple(round(c, 9) for c in part.bounds[1]), (1.0, 2, 1))

    def test_a_front_outline_extrudes_along_y(self):
        wedge = [(0, 0), (2, 0), (0, 1)]
        part = extrude_y("ramp", wedge, -1.0, 0.5, Slot.WOOD)
        self.assert_solid(part, 1.0 * 1.5)
        self.assertEqual(tuple(round(c, 9) for c in part.bounds[0]), (0, -1.0, 0))
        self.assertEqual(tuple(round(c, 9) for c in part.bounds[1]), (2, 0.5, 1))

    def test_a_clockwise_outline_is_refused(self):
        with self.assertRaises(ValueError):
            extrude("bad", [(0, 0), (0, 1), (1, 1), (1, 0)], 0, 1, Slot.WHITE)

    def test_a_chamfered_box_loses_its_four_vertical_edges(self):
        part = chamfered_box("block", (4.0, 3.0, 2.0), 0.5, Slot.WHITE)
        self.assert_solid(part, (12.0 - 4 * 0.125) * 2.0)
        self.assertEqual(part.bounds, ((-2.0, -1.5, -1.0), (2.0, 1.5, 1.0)))

    def test_an_arch_shell_is_a_closed_half_tube_opening_toward_y(self):
        part = arch_shell("tunnel", 3.0, 0.2, 7.0, 8, Slot.WHITE)
        self.assertTrue(is_closed(part))
        half_annulus = 0.5 * 8 * math.sin(math.pi / 8) * (3.0 ** 2 - 2.8 ** 2)
        self.assertAlmostEqual(signed_volume(part), half_annulus * 7.0, places=6)
        (x0, y0, z0), (x1, y1, z1) = part.bounds
        self.assertAlmostEqual(y0, -3.5)
        self.assertAlmostEqual(y1, 3.5)
        self.assertAlmostEqual(z0, 0.0)

    def test_a_beam_joins_its_two_ends(self):
        part = beam("leg", (0, 0, 4), (2, 0, 0), 0.2, Slot.STEEL)
        self.assert_solid(part, 0.04 * math.hypot(2, 4))
        (x0, _, z0), (x1, _, z1) = part.bounds
        self.assertAlmostEqual(x0, -0.1 * 4 / math.hypot(2, 4), places=6)
        self.assertAlmostEqual(z1, 4 + 0.1 * 2 / math.hypot(2, 4), places=6)

    def test_a_vertical_beam_does_not_flip(self):
        part = beam("post", (1, 1, 0), (1, 1, 3), 0.1, Slot.STEEL)
        self.assert_solid(part, 0.03)
        self.assertTrue(close(part.bounds[0], (0.95, 0.95, 0)))

    def test_a_beam_pointing_down_does_not_flip(self):
        self.assert_solid(beam("pile", (0, 0, 0), (0, 0, -2), 0.3, Slot.CONCRETE), 0.18)

    def test_turning_keeps_a_part_solid_and_swaps_its_extent(self):
        part = box("crate", (2, 1, 1), Slot.WHITE).turned("z", 90)
        self.assert_solid(part, 2.0)
        self.assertTrue(close(part.bounds[1], (0.5, 1.0, 0.5)))

    def test_mirroring_keeps_faces_outward(self):
        part = block("slab", (0, 0, 0), (1, 2, 3), Slot.WHITE).mirrored("x")
        self.assert_solid(part, 6.0)
        self.assertEqual(part.bounds, ((-1, 0, 0), (0, 2, 3)))

    def test_moving_scaling_and_painting(self):
        part = box("crate", (1, 1, 1), Slot.WHITE).scaled(2, 1, 1).moved(z=0.5).painted(Slot.CYAN)
        self.assert_solid(part, 2.0)
        self.assertEqual(part.bounds[0][2], 0.0)
        self.assertEqual(set(part.slots), {Slot.CYAN})
        self.assertEqual(part.named("other").name, "other")

    def test_a_face_needs_a_slot_and_three_real_corners(self):
        with self.assertRaises(ValueError):
            Part("bad", ((0, 0, 0), (1, 0, 0), (0, 1, 0)), ((0, 1, 2),), ())
        with self.assertRaises(ValueError):
            Part("bad", ((0, 0, 0), (1, 0, 0), (0, 1, 0)), ((0, 1),), (Slot.WHITE,))
        with self.assertRaises(ValueError):
            Part("bad", ((0, 0, 0), (1, 0, 0), (0, 1, 0)), ((0, 1, 3),), (Slot.WHITE,))


class ShapeEdgeTest(unittest.TestCase):
    def test_a_part_cannot_be_flattened(self):
        with self.assertRaises(ValueError):
            box("crate", (1, 1, 1), Slot.WHITE).scaled(z=0.0)

    def test_the_determinant_of_a_general_matrix(self):
        self.assertEqual(determinant(((2, 1, 0), (1, 3, 1), (0, 1, 4))), 18)
        self.assertEqual(determinant(((0, 2, 1), (3, 0, 4), (5, 6, 0))), 58)

    def test_snapping_leaves_no_negative_zero(self):
        self.assertEqual(math.copysign(1.0, snap(-1e-15)), 1.0)
        self.assertEqual(snap(0.70710678118654757), 0.707106781187)

    def test_the_area_of_an_outline(self):
        self.assertEqual(outline_area([(0, 0), (2, 0), (2, 3), (0, 3)]), 6.0)
        self.assertEqual(outline_area([(0, 0), (0, 3), (2, 3), (2, 0)]), -6.0)

    def test_a_flat_outline_is_refused(self):
        with self.assertRaises(ValueError):
            extrude("line", [(0, 0), (1, 0), (2, 0)], 0, 1, Slot.WHITE)

    def test_a_cone_closes_on_one_apex_vertex(self):
        cone = lathe("cone", [(1, 0), (0, 3)], 12, Slot.WHITE)
        self.assertEqual(len(cone.verts), 13)
        self.assertEqual(cone.triangles, 12 + 10)

    def test_two_points_on_the_axis_in_a_row_are_refused(self):
        with self.assertRaises(ValueError):
            lathe("needle", [(0, 0), (0, 1), (1, 2), (0, 3)], 6, Slot.WHITE)


if __name__ == "__main__":
    unittest.main()
