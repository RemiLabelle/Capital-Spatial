import math
import unittest

from surfaces.shapes import course, ellipse, smooth_union


class EllipseTest(unittest.TestCase):
    def test_it_is_negative_inside_zero_on_the_edge_and_positive_outside(self):
        centre, radii = (42.0, -10.0), (16.0, 10.0)
        for p in ((58.0, -10.0), (26.0, -10.0), (42.0, 0.0), (42.0, -20.0)):
            self.assertAlmostEqual(ellipse(p, centre, radii), 0.0, places=9)
        self.assertAlmostEqual(ellipse(centre, centre, radii), -10.0, places=9)
        self.assertLess(ellipse((50.0, -5.0), centre, radii), 0.0)
        self.assertGreater(ellipse((50.0, 0.0), centre, radii), 0.0)

    def test_it_measures_metres_along_its_axes(self):
        centre, radii = (0.0, 0.0), (16.0, 10.0)
        self.assertAlmostEqual(ellipse((21.0, 0.0), centre, radii), 5.0, places=9)
        self.assertAlmostEqual(ellipse((0.0, -13.0), centre, radii), 3.0, places=9)
        self.assertAlmostEqual(ellipse((0.0, 8.0), centre, radii), -2.0, delta=0.5)

    def test_a_circle_is_exact(self):
        for p in ((3.0, 4.0), (0.5, -0.5), (-12.0, 9.0)):
            self.assertAlmostEqual(ellipse(p, (0.0, 0.0), (5.0, 5.0)), math.hypot(*p) - 5.0, places=9)


class CourseTest(unittest.TestCase):
    POINTS = ((0.0, 0.0), (10.0, 0.0), (10.0, 20.0))

    def test_it_gives_the_distance_and_how_far_along_the_nearest_point_is(self):
        self.assertEqual(course((4.0, 3.0), self.POINTS), (3.0, 4.0))
        self.assertEqual(course((13.0, 5.0), self.POINTS), (3.0, 15.0))
        self.assertEqual(course((10.0, 20.0), self.POINTS), (0.0, 30.0))

    def test_its_ends_are_round(self):
        self.assertEqual(course((-3.0, -4.0), self.POINTS), (5.0, 0.0))
        self.assertEqual(course((10.0, 26.0), self.POINTS), (6.0, 30.0))

    def test_of_two_points_as_near_the_first_along_it_counts(self):
        """(5, 5) is 5 m from both the first and the second leg of a U."""
        self.assertEqual(course((5.0, 5.0), ((0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0))), (5.0, 5.0))


class SmoothUnionTest(unittest.TestCase):
    def test_far_apart_it_is_the_nearer_shape(self):
        self.assertEqual(smooth_union(-3.0, 5.0, 4.0), -3.0)
        self.assertEqual(smooth_union(5.0, -3.0, 4.0), -3.0)
        self.assertEqual(smooth_union(2.0, -2.0, 4.0), -2.0, "4 m apart: no blend")

    def test_near_both_it_rounds_the_join_out_by_up_to_a_quarter_of_k(self):
        self.assertEqual(smooth_union(1.0, 1.0, 4.0), 0.0)
        self.assertEqual(smooth_union(1.0, 3.0, 4.0), 0.75)
        self.assertEqual(smooth_union(-1.0, -1.0, 4.0), -2.0)


if __name__ == "__main__":
    unittest.main()
