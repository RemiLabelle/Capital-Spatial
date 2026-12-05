import math
import unittest

from surfaces.layout import PLAY_HALF
from surfaces.scatter import Rule, scatter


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


PALMS = Rule("palm_eve", "Palm", 30, 6.0, east, solid=True, lean=8.0)
BUSHES = Rule("bush_eve", "Bush", 60, 3.0, anywhere, solid=False, scale=(0.7, 1.3))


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


if __name__ == "__main__":
    unittest.main()
