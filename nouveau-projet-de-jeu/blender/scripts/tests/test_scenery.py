"""Ève's scenery and the Neon sign suit the way the layouts scatter them."""
import unittest

from models import bush, coral, neon_sign, palm, rock
from settlement_kit.model import Planet
from settlement_kit.palette import Slot
from surfaces import eve
from surfaces.layout import ground_height


def only(module):
    [model] = module.variants()
    return model


def named(model, prefix):
    return [part for part in model.parts if part.name.startswith(prefix)]


def eve_rule(asset):
    return next(rule for rule in eve.RULES if rule.asset == asset)


def inside(bounds, box):
    (low, high), (box_low, box_high) = bounds, box.bounds
    return all(box_low[k] <= low[k] and high[k] <= box_high[k] for k in range(3))


class PalmTest(unittest.TestCase):
    def test_a_palm_leaned_as_far_as_the_scatter_leans_it_keeps_its_foot_in_the_ground(self):
        [trunk] = named(only(palm), "Trunk")
        bottom = min(z for _, _, z in trunk.verts)
        foot = [k for k, (_, _, z) in enumerate(trunk.verts) if z == bottom]
        self.assertLess(bottom, 0.0)
        for yaw in range(0, 360, 15):
            leaned = trunk.turned("z", yaw).turned("x", eve_rule("palm_eve").lean)
            with self.subTest(yaw=yaw):
                self.assertLess(max(leaned.verts[k][2] for k in foot), 0.0)

    def test_a_palm_collides_round_its_trunk_only(self):
        model = only(palm)
        [trunk] = named(model, "Trunk")
        (x0, y0, _), (x1, y1, top) = trunk.bounds
        self.assertTrue(model.solids)
        for solid in model.solids:
            (a, b, _), (c, d, high) = solid.bounds
            self.assertTrue(x0 <= a and c <= x1 and y0 <= b and d <= y1 and high <= top, solid)

    def test_each_frond_is_two_tone(self):
        fronds = named(only(palm), "Frond")
        self.assertIn(len(fronds), (6, 7))
        for frond in fronds:
            self.assertEqual(set(frond.slots), {Slot.LEAF, Slot.JUNGLE}, frond.name)


class CoralTest(unittest.TestCase):
    def test_every_coral_eve_scatters_on_its_reef_breaks_the_sea_surface(self):
        top = only(coral).bounds[1][2]
        corals = [piece for piece in eve.PIECES if piece.asset == "coral_eve"]
        self.assertTrue(corals)
        for piece in corals:
            with self.subTest(piece=piece.name):
                self.assertGreater(ground_height(eve.LAYOUT, piece.at) + piece.scale * top, eve.SEA)


class RockTest(unittest.TestCase):
    def test_both_rocks_are_one_shape(self):
        rocks = {model.planet: model for model in rock.variants()}
        eve_parts, adam_parts = rocks[Planet.EVE].parts, rocks[Planet.ADAM].parts
        self.assertEqual([(p.name, p.verts, p.faces) for p in eve_parts],
                         [(p.name, p.verts, p.faces) for p in adam_parts])
        self.assertEqual(rocks[Planet.EVE].solids, rocks[Planet.ADAM].solids)

    def test_adam_s_big_boulder_shows_four_stripes(self):
        rocks = {model.planet: model for model in rock.variants()}
        big = max(rocks[Planet.ADAM].parts, key=lambda part: part.bounds[1][2])
        upward = [slot for _, slot in sorted((sum(big.verts[i][2] for i in face) / len(face), slot)
                                             for face, slot in zip(big.faces, big.slots))]
        self.assertGreaterEqual(sum(a != b for a, b in zip(upward, upward[1:])), 3)


class NeonSignTest(unittest.TestCase):
    def test_one_box_holds_the_sign_above_its_base_plates(self):
        model = only(neon_sign)
        [solid] = model.solids
        above = [part for part in model.parts if not part.name.startswith("BasePlate")]
        self.assertTrue(named(model, "BasePlate"))
        for part in above:
            self.assertTrue(inside(part.bounds, solid), part.name)


class PaintTest(unittest.TestCase):
    def test_each_prop_wears_the_colours_of_its_kind(self):
        colours = {
            "PalmEve": {Slot.WOOD, Slot.LEAF, Slot.JUNGLE},
            "BushEve": {Slot.JUNGLE, Slot.GRASS},
            "CoralEve": {Slot.CORAL_PINK, Slot.CORAL_LILAC, Slot.REEF},
            "RockEve": {Slot.BASALT},
            "RockAdam": {Slot.BRICK, Slot.CREAM},
            "NeonSign": {Slot.WHITE, Slot.STEEL, Slot.CYAN, Slot.CYAN_GLOW},
        }
        models = [model for module in (palm, bush, coral, rock, neon_sign) for model in module.variants()]
        self.assertEqual(sorted(model.name for model in models), sorted(colours))
        for model in models:
            with self.subTest(model=model.name):
                self.assertEqual({slot for part in model.parts for slot in part.slots}, colours[model.name])


if __name__ == "__main__":
    unittest.main()
