import unittest

from settlement_kit.checks import is_closed, signed_volume, unit_normal
from settlement_kit.grounds import plinth, wooden_stairs
from settlement_kit.palette import Slot


class WoodenStairsTest(unittest.TestCase):
    def test_the_stairs_climb_from_the_ground_to_the_floor_along_y(self):
        stairs, *rails = wooden_stairs(1.25, 5, 0.24, -0.9, -0.3, 1.05)
        self.assertTrue(is_closed(stairs) and signed_volume(stairs) > 0)
        (x0, y0, z0), (x1, y1, z1) = stairs.bounds
        self.assertEqual((x0, x1, z0, z1), (-0.3, 1.05, 0.0, 1.25))
        self.assertAlmostEqual(y0, -0.9 - 5 * 0.24)
        self.assertEqual(y1, -0.9)
        self.assertEqual(set(stairs.slots), {Slot.WOOD})
        steps = 5 * 1.25 * 0.24 * 1.35 * (1 + 2 + 3 + 4 + 5) / 5 / 5
        self.assertAlmostEqual(signed_volume(stairs), steps)

    def test_a_steel_rail_runs_up_each_side(self):
        _, *rails = wooden_stairs(1.0, 4, 0.2, -1.0, 0.0, 1.0)
        self.assertEqual(len(rails), 6)
        self.assertEqual({r.slots[0] for r in rails}, {Slot.STEEL})
        left = [r for r in rails if r.name.endswith("Left")]
        self.assertTrue(all(r.bounds[1][0] < 0.0 for r in left))
        self.assertAlmostEqual(max(r.bounds[1][2] for r in rails), 2.0, delta=0.05)

    def test_each_step_has_a_flat_tread(self):
        stairs = wooden_stairs(1.25, 5, 0.24, -0.9, -0.3, 1.05)[0]
        treads = [face for face in stairs.faces if unit_normal([stairs.verts[i] for i in face]) == (0.0, 0.0, 1.0)]
        self.assertEqual(len(treads), 5)

    def test_the_rails_rise_a_metre_above_the_floor(self):
        rails = {r.name: r for r in wooden_stairs(1.0, 4, 0.2, -1.0, 0.0, 1.0)[1:]}
        (_, _, low), (_, _, high) = rails["RailTopLeft"].bounds
        self.assertEqual((low, high), (1.0 - 0.02, 1.0 + 1.0))
        self.assertGreater(rails["RailLeft"].bounds[1][2], 1.97)
        self.assertLess(rails["RailLeft"].bounds[1][2], 2.0)

    def test_the_rails_may_end_further_back_than_the_stairs(self):
        _, *rails = wooden_stairs(1.0, 4, 0.2, -1.0, 0.0, 1.0, rail_y=-0.7)
        self.assertAlmostEqual(max(r.bounds[1][1] for r in rails), -0.7 + 0.025)


class PlinthTest(unittest.TestCase):
    def test_a_plinth_stands_on_a_wider_ochre_skirt_with_a_step_in_front(self):
        skirt, slab, step = plinth(2.45, -1.4, 2.45, 0.3, (-0.3, 1.05), 0.4, 0.15)
        self.assertEqual((skirt.slots[0], slab.slots[0], step.slots[0]), (Slot.OCHRE, Slot.CONCRETE, Slot.CONCRETE))
        for part, low, high in ((slab, (-2.45, -1.4, 0.05), (2.45, 2.45, 0.3)),
                                (skirt, (-2.5, -1.45, 0.0), (2.5, 2.5, 0.12)),
                                (step, (-0.3, -1.8, 0.0), (1.05, -1.45, 0.15))):
            for got, want in zip(part.bounds[0] + part.bounds[1], low + high):
                self.assertAlmostEqual(got, want, msg=part.name)


if __name__ == "__main__":
    unittest.main()
