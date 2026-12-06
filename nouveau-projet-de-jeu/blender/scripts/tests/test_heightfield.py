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


def plane_z(corners, x, y):
    """The z at (x, y) of the plane through a triangle's corners, or None outside the triangle (by 1e-9 at most)."""
    (ax, ay, az), (bx, by, bz), (cx, cy, cz) = corners
    area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
    a = ((bx - x) * (cy - y) - (cx - x) * (by - y)) / area
    b = ((cx - x) * (ay - y) - (ax - x) * (cy - y)) / area
    if min(a, b, 1 - a - b) < -1e-9:
        return None
    return a * az + b * bz + (1 - a - b) * cz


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

    def test_every_interior_vertex_moves_either_way_within_the_jitter(self):
        jitter = grid().jitter
        tops = heightfield(grid(), level, nothing_still).tops
        nudges = [(x - (-10.0 + i * STEP), y - (-10.0 + j * STEP))
                  for index, (x, y, _) in enumerate(tops) if 0 < (i := index % 9) < 8 and 0 < (j := index // 9) < 8]
        self.assertEqual(len(nudges), 49)
        for axis in (0, 1):
            with self.subTest(axis="xy"[axis]):
                moves = [nudge[axis] for nudge in nudges]
                self.assertTrue(all(0.0 < abs(move) <= jitter for move in moves))
                self.assertLess(min(moves), -jitter / 2)
                self.assertGreater(max(moves), jitter / 2)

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

    def test_at_finds_a_point_s_triangle_in_the_cells_round_its_own(self):
        """The nudge moves the triangle over a point into a cell next to the one its x and y fall in, on any side.
        Over the whole ground, edges included, at reads the z of the triangle a search of every triangle finds."""
        field = heightfield(grid(), lambda x, y: x * x / 10 + y * y / 7, nothing_still)
        part = field.part("ground", painted(Slot.WHITE))
        n = field.grid.n
        top = [(index // 2 % n, index // 2 // n, [part.verts[k] for k in face])
               for index, face in enumerate(part.faces[:2 * n * n])]
        sides = set()
        for x in [-10.0 + 0.5 * k for k in range(41)]:
            for y in [-10.0 + 0.5 * k for k in range(41)]:
                i, j, z = next((i, j, z) for i, j, corners in top if (z := plane_z(corners, x, y)) is not None)
                self.assertAlmostEqual(field.at(x, y), z, places=9, msg=f"at ({x}, {y})")
                own = (min(int((x + 10.0) // STEP), n - 1), min(int((y + 10.0) // STEP), n - 1))
                sides.add((i - own[0], j - own[1]))
        self.assertLessEqual({(-1, 0), (1, 0), (0, -1), (0, 1)}, sides, "points in the cells on every side")

    def test_at_refuses_a_point_off_the_ground(self):
        field = heightfield(grid(), level, nothing_still)
        for x, y in ((10.5, 0.0), (-10.5, 0.0), (0.0, 10.5), (0.0, -10.5), (10.5, 10.5)):
            with self.subTest(x=x, y=y), self.assertRaises(ValueError):
                field.at(x, y)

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

    def test_paint_sees_the_middle_of_each_face(self):
        seen = []

        def paint(centroid, slope):
            seen.append(centroid)
            return Slot.WHITE

        heightfield(grid(), level, everything_still).part("ground", paint)
        third = 2.5 / 3
        # The first top triangle, (-10, -10), (-7.5, -10) and (-7.5, -7.5); the first side, (-10, -10) to (-7.5, -10)
        # from 1.5 down to -2; the bottom.
        expected = {0: (-10.0 + 2 * third, -10.0 + third, 1.5), 128: (-8.75, -10.0, -0.25), 160: (0.0, 0.0, -2.0)}
        for face, centre in expected.items():
            with self.subTest(face=face):
                for got, wanted in zip(seen[face], centre, strict=True):
                    self.assertAlmostEqual(got, wanted, places=9)


if __name__ == "__main__":
    unittest.main()
