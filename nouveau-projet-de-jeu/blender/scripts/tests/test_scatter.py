import dataclasses
import math
import unittest

from surfaces.layout import PLAY_HALF
from surfaces.scatter import Rule, disc, scatter, standing


def east(p):
    return p[0] > 0


def anywhere(p):
    return True


def nowhere(p):
    return False


def near_the_centre(p):
    return math.hypot(*p) < 10


def the_south_band(p):
    return p[1] > 20


def gentle_slope(p):
    """Ground rising 0.25 m per metre east."""
    return 0.25 * p[0]


def ledge(depth):
    """Level ground falling `depth` at x = 10."""
    return lambda p: 0.0 if p[0] < 10.0 else -depth


PALMS = Rule("palm_eve", "Palm", 30, 6.0, east, solid=True, lean=8.0)
BUSHES = Rule("bush_eve", "Bush", 60, 3.0, anywhere, solid=False, scale=(0.7, 1.3))


def rock(where=anywhere, footprint=1.5):
    return Rule("rock_eve", "Rock", 12, 6.0, where, solid=True, footprint=footprint)


def scattered(seed=7):
    return scatter((PALMS, BUSHES), near_the_centre, the_south_band, seed)


class ScatterTest(unittest.TestCase):
    def test_scatter_keeps_its_rules(self):
        pieces = scattered()
        palms, bushes = pieces[:30], pieces[30:]
        self.assertEqual([(p.name, p.asset, p.parent) for p in palms],
                         [(f"Palm{k}", "palm_eve", "Scenery") for k in range(1, 31)])
        self.assertEqual([(p.name, p.asset, p.parent) for p in bushes],
                         [(f"Bush{k}", "bush_eve", "Scenery") for k in range(1, 61)])
        self.assertTrue(all(max(map(abs, p.at)) <= PLAY_HALF for p in pieces))
        self.assertTrue(all(east(p.at) for p in palms))
        self.assertFalse(any(near_the_centre(p.at) for p in pieces))
        self.assertFalse(any(the_south_band(p.at) for p in palms))
        self.assertTrue(any(the_south_band(p.at) for p in bushes))
        spacing = {PALMS.prefix: PALMS.spacing, BUSHES.prefix: BUSHES.spacing}
        for k, later in enumerate(pieces):
            for earlier in pieces[:k]:
                self.assertGreaterEqual(math.dist(later.at, earlier.at), spacing[later.name.rstrip("0123456789")])

    def test_each_piece_turns_grows_and_leans_within_its_rule(self):
        pieces = scattered()
        palms, bushes = pieces[:30], pieces[30:]
        self.assertTrue(all(0.0 <= p.yaw < 360.0 for p in pieces))
        self.assertTrue(all(0.85 <= p.scale <= 1.15 and 0.0 <= p.lean <= 8.0 for p in palms))
        self.assertTrue(all(0.7 <= p.scale <= 1.3 and p.lean == 0.0 for p in bushes))
        self.assertEqual((len({p.yaw for p in pieces}), len({p.scale for p in pieces})), (90, 90))
        self.assertEqual(len({p.lean for p in palms}), 30)
        self.assertTrue(all(p.resource is None for p in pieces))

    def test_a_rule_that_faces_its_pieces_turns_each_its_way_and_moves_no_other_piece(self):
        free = scattered()
        faced = scatter((dataclasses.replace(PALMS, facing=lambda p: 90.0 + p[0]), BUSHES), near_the_centre,
                        the_south_band, 7)
        self.assertEqual([p.yaw for p in faced[:30]], [90.0 + p.at[0] for p in free[:30]])

        def unturned(pieces):
            return [dataclasses.replace(p, yaw=0.0) for p in pieces]
        self.assertEqual(unturned(faced), unturned(free))
        self.assertEqual(faced[30:], free[30:])

    def test_scatter_is_the_same_every_run(self):
        self.assertEqual(scattered(7), scattered(7))

    def test_another_seed_scatters_elsewhere(self):
        self.assertNotEqual([p.at for p in scattered(7)], [p.at for p in scattered(8)])

    def test_scatter_says_when_it_cannot_place(self):
        def in_three_patches(p):
            return any(abs(p[0] - x) <= 2 and abs(p[1] - z) <= 2 for x, z in ((-30, 0), (0, 30), (30, 0)))

        palms = Rule("palm_eve", "Palm", 50, 10.0, in_three_patches, solid=False)
        with self.assertRaises(ValueError) as caught:
            scatter((palms,), nowhere, nowhere, seed=1)
        self.assertEqual(str(caught.exception), "Palm: placed 3 of 50")


class StandingTest(unittest.TestCase):
    def test_a_disc_samples_every_0_25_m_within_its_radius(self):
        centre = (1.0, 2.0)
        self.assertEqual(len(disc(centre, 1.5)), 113)
        self.assertIn((2.5, 2.0), disc(centre, 1.5))
        near = disc(centre, 1.2)
        self.assertIn((2.0, 2.5), near)
        self.assertEqual([p for p in near if math.dist(p, centre) > 1.2], [])

    def test_a_rule_s_footprint_is_1_m_unless_given(self):
        self.assertEqual((PALMS.footprint, rock().footprint), (1.0, 1.5))

    def test_the_ground_under_the_footprint_spans_at_most_the_span(self):
        """The slope spans 0.5 m across a 1 m footprint and 0.75 m across a 1.5 m one."""
        self.assertTrue(standing(rock(footprint=1.0), gentle_slope, span=0.6).where((0.0, 0.0)))
        self.assertFalse(standing(rock(footprint=1.5), gentle_slope, span=0.6).where((0.0, 0.0)))
        self.assertFalse(standing(rock(footprint=1.0), gentle_slope, span=0.4).where((0.0, 0.0)))
        self.assertTrue(standing(rock(footprint=1.0), gentle_slope, span=0.5).where((0.0, 0.0)), "0.5 m is at most 0.5")
        self.assertTrue(standing(rock(footprint=1.5), gentle_slope).where((0.0, 0.0)), "no span, no limit")

    def test_no_ground_within_3_m_lies_more_than_1_5_m_below(self):
        self.assertTrue(standing(rock(), ledge(5.0)).where((6.9, 0.0)), "3.1 m from the ledge")
        self.assertFalse(standing(rock(), ledge(5.0)).where((7.1, 0.0)), "2.9 m from the ledge")
        self.assertTrue(standing(rock(), ledge(1.5)).where((9.0, 0.0)))
        self.assertFalse(standing(rock(), ledge(1.6)).where((9.0, 0.0)))
        self.assertTrue(standing(rock(), ledge(5.0)).where((10.5, 0.0)), "below the ledge, the ground rises")
        self.assertTrue(standing(rock(), ledge(5.0), off_drops=False).where((9.0, 0.0)))

    def test_standing_keeps_the_rule_s_own_where_and_the_rest_of_it(self):
        self.assertFalse(standing(rock(where=nowhere), gentle_slope).where((0.0, 0.0)))
        self.assertFalse(standing(rock(where=east), gentle_slope).where((-5.0, 0.0)))
        self.assertTrue(standing(rock(where=east), gentle_slope).where((5.0, 0.0)))
        rule = rock()
        self.assertEqual(dataclasses.replace(standing(rule, gentle_slope, span=0.6), where=rule.where), rule)


if __name__ == "__main__":
    unittest.main()
