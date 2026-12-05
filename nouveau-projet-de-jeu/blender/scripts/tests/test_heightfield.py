import unittest

from settlement_kit.checks import is_closed, signed_volume
from settlement_kit.heightfield import Grid, heightfield
from settlement_kit.palette import Slot

STEP = 2.5


def grid(half=10.0, seed=1, floor=-2.0):
    return Grid(half=half, step=STEP, floor=floor, jitter=0.3 * STEP, seed=seed)


def level(x, y):
    return 1.5


def nothing_still(x, y):
    return False


def everything_still(x, y):
    return True


def painted(slot):
    return lambda centroid, slope: slot


class HeightfieldTest(unittest.TestCase):
    def test_the_ground_is_a_closed_solid_facing_out(self):
        part = heightfield(grid(), level, nothing_still).part("ground", painted(Slot.WHITE))
        self.assertTrue(is_closed(part))
        self.assertGreater(signed_volume(part), 0)

    def test_triangles_count_the_top_the_sides_and_the_bottom(self):
        part = heightfield(grid(), level, nothing_still).part("ground", painted(Slot.WHITE))
        self.assertEqual(part.triangles, 2 * 64 + 2 * 32 + (32 - 2))

    def test_a_level_height_stays_level_after_the_nudge(self):
        tops = heightfield(grid(), level, nothing_still).tops
        self.assertEqual(len(tops), 81)
        self.assertTrue(all(z == 1.5 for _, _, z in tops))
        on_grid = {(-10.0 + i * STEP, -10.0 + j * STEP) for i in range(9) for j in range(9)}
        self.assertTrue(any((x, y) not in on_grid for x, y, _ in tops))

    def test_still_vertices_and_the_border_never_move(self):
        moving = heightfield(grid(), level, nothing_still).tops
        for index, (x, y, _) in enumerate(moving):
            i, j = index % 9, index // 9
            if i in (0, 8) or j in (0, 8):
                self.assertEqual((x, y), (-10.0 + i * STEP, -10.0 + j * STEP))
        still = heightfield(grid(), level, everything_still).tops
        for index, (x, y, _) in enumerate(still):
            i, j = index % 9, index // 9
            self.assertEqual((x, y), (-10.0 + i * STEP, -10.0 + j * STEP))

    def test_at_follows_the_triangles_not_the_function(self):
        def bowl(x, y):
            return x ** 2 / 10

        field = heightfield(grid(), bowl, nothing_still)
        part = field.part("ground", painted(Slot.WHITE))
        a, b, c = (part.verts[i] for i in part.faces[0])
        cx, cy = (a[0] + b[0] + c[0]) / 3, (a[1] + b[1] + c[1]) / 3
        self.assertAlmostEqual(field.at(cx, cy), (a[2] + b[2] + c[2]) / 3, places=9)
        self.assertGreater(abs(field.at(cx, cy) - bowl(cx, cy)), 1e-3)
        for x, y, z in field.tops:
            self.assertAlmostEqual(field.at(x, y), z, places=9)

    def test_at_refuses_a_point_off_the_ground(self):
        field = heightfield(grid(), level, nothing_still)
        with self.assertRaises(ValueError):
            field.at(10.5, 0.0)

    def test_the_same_grid_gives_the_same_vertices(self):
        first = heightfield(grid(seed=3), level, nothing_still).tops
        self.assertEqual(first, heightfield(grid(seed=3), level, nothing_still).tops)
        self.assertNotEqual(first, heightfield(grid(seed=4), level, nothing_still).tops)

    def test_paint_sees_each_face_centroid_and_slope(self):
        seen = []

        def paint(centroid, slope):
            seen.append((centroid, slope))
            return Slot.WHITE

        heightfield(grid(), level, everything_still).part("ground", paint)
        top = [s for (c, s) in seen[:128]]
        self.assertTrue(all(s == 0 for s in top))
        self.assertTrue(all(abs(s - 90) < 0.01 for (c, s) in seen[128:160]))
        self.assertAlmostEqual(seen[-1][1], 180)
        seen.clear()
        heightfield(grid(), lambda x, y: x, everything_still).part("ground", paint)
        slopes = [s for (c, s) in seen[:128]]
        self.assertTrue(all(abs(s - 45) < 0.01 for s in slopes))


if __name__ == "__main__":
    unittest.main()
