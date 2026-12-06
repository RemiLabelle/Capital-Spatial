"""The scenery of Ève and Adam, the Neon sign and the volcano suit the way the layouts place them."""
import math
import unittest
from itertools import product

from models import bush, coral, dry_shrub, neon_sign, palm, rock, runway, salt_flat, spire, supply_drop, volcano
from settlement_kit.deposit import VEIN_THICKNESS
from settlement_kit.model import Planet
from settlement_kit.palette import Slot
from surfaces import adam, eve
from surfaces.layout import ground_height
from surfaces.scatter import SOLID_SPAN


def only(module):
    [model] = module.variants()
    return model


def named(model, prefix):
    return [part for part in model.parts if part.name.startswith(prefix)]


def eve_rule(asset):
    return next(rule for rule in eve.RULES if rule.asset == asset)


def adam_rule(asset):
    return next(rule for rule in adam.RULES if rule.asset == asset)


def inside(bounds, box):
    (low, high), (box_low, box_high) = bounds, box.bounds
    return all(box_low[k] <= low[k] and high[k] <= box_high[k] for k in range(3))


def centre(part, face):
    return tuple(sum(part.verts[i][k] for i in face) / len(face) for k in range(3))


def upward(part):
    """The part's slots, face by face from its lowest face to its highest."""
    return [slot for _, slot in sorted((centre(part, face)[2], slot) for face, slot in zip(part.faces, part.slots))]


def changes(slots):
    return sum(a != b for a, b in zip(slots, slots[1:]))


def top_slot(model, x, y):
    """The slot of the highest upward face over (x, y), seen from above; None where there is none."""
    seen = []
    for part in model.parts:
        for face, slot in zip(part.faces, part.slots):
            corners = [part.verts[i] for i in face]
            if len({z for _, _, z in corners}) == 1 and covers(corners, x, y):
                seen.append((corners[0][2], slot))
    return max(seen)[1] if seen else None


def covers(corners, x, y):
    """Whether a convex face turning counter-clockwise seen from above holds (x, y)."""
    pairs = zip(corners, corners[1:] + corners[:1])
    return all((x1 - x0) * (y - y0) - (y1 - y0) * (x - x0) >= 0.0 for (x0, y0, _), (x1, y1, _) in pairs)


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
        self.assertGreaterEqual(changes(upward(big)), 3)


class NeonSignTest(unittest.TestCase):
    def test_one_box_holds_the_sign_above_its_base_plates(self):
        model = only(neon_sign)
        [solid] = model.solids
        above = [part for part in model.parts if not part.name.startswith("BasePlate")]
        self.assertTrue(named(model, "BasePlate"))
        for part in above:
            self.assertTrue(inside(part.bounds, solid), part.name)


class SpireTest(unittest.TestCase):
    def test_a_spire_keeps_its_foot_in_the_ground_its_rule_stands_it_on(self):
        """Adam's rule stands a spire where the ground under its footprint rises or falls at most SOLID_SPAN: at either
        end of the rule's scales, leaned as far as the rule leans it, at any yaw, its foot stays deeper than that."""
        rule = adam_rule("spire_adam")
        model = only(spire)
        bottom = model.bounds[0][2]
        for part in model.parts:
            foot = [k for k, (_, _, z) in enumerate(part.verts) if z == bottom]
            self.assertTrue(foot, part.name)
            for scale, yaw in product(rule.scale, range(0, 360, 15)):
                leaned = part.scaled(scale, scale, scale).turned("z", yaw).turned("x", rule.lean)
                with self.subTest(part=part.name, scale=scale, yaw=yaw):
                    self.assertLessEqual(max(leaned.verts[k][2] for k in foot), -SOLID_SPAN)

    def test_a_spire_stands_inside_the_ground_its_rule_samples(self):
        rule = adam_rule("spire_adam")
        reach = max(math.hypot(x, y) for part in only(spire).parts for x, y, z in part.verts if z <= 0.0)
        self.assertLessEqual(reach * rule.scale[1], rule.footprint)

    def test_the_spire_is_banded(self):
        [column] = named(only(spire), "Column")
        self.assertGreaterEqual(changes(upward(column)), 5)

    def test_a_spire_collides_round_each_needle_from_the_ground_to_its_top(self):
        model = only(spire)
        dust = 1e-9  # a box's bounds come back through its centre and size
        self.assertEqual(len(model.solids), len(model.parts))
        for part, solid in zip(model.parts, model.solids):
            (x0, y0, _), (x1, y1, top) = part.bounds
            (a, b, low), (c, d, high) = solid.bounds
            with self.subTest(part=part.name):
                self.assertTrue(x0 - dust <= a and c <= x1 + dust and y0 - dust <= b and d <= y1 + dust, solid)
                self.assertAlmostEqual(low, 0.0, delta=dust)
                self.assertAlmostEqual(high, top, delta=dust)


class SaltFlatTest(unittest.TestCase):
    def test_the_salt_flat_fills_the_salar_s_ellipse_and_no_more(self):
        """The layout lays it at the salar's centre, unturned: outside the ellipse the salar's rim rises over it."""
        model = only(salt_flat)
        rx, ry = adam.SALAR_RADII
        outside = [(part.name, v) for part in model.parts for v in part.verts
                   if (v[0] / rx) ** 2 + (v[1] / ry) ** 2 > 1.0 + 1e-9]
        self.assertEqual(outside[:3], [])
        (x0, y0, _), (x1, y1, _) = model.bounds
        for low, high, radius in ((x0, x1, rx), (y0, y1, ry)):
            self.assertAlmostEqual(low, -radius, delta=0.01)
            self.assertAlmostEqual(high, radius, delta=0.01)

    def test_its_plates_stay_under_the_lithium_veins(self):
        top = only(salt_flat).bounds[1][2]
        self.assertLessEqual(top, 0.03)
        self.assertLess(top, VEIN_THICKNESS)

    def test_sand_cracks_part_the_salt_plates(self):
        """Seen from above along a line across the flat: mostly salt, crossed by many cracks of the reg's sand,
        darker than the cream ones, which did not show in the glare."""
        model = only(salt_flat)
        rx = adam.SALAR_RADII[0]
        seen = [top_slot(model, -rx + 0.5 + 0.05 * k, 0.3) for k in range(round((2 * rx - 1.0) / 0.05) + 1)]
        self.assertEqual(set(seen), {Slot.SALT, Slot.SAND})
        self.assertGreaterEqual(seen.count(Slot.SALT) / len(seen), 0.8)
        self.assertGreaterEqual(sum(a is Slot.SALT and b is Slot.SAND for a, b in zip(seen, seen[1:])), 8)


class SupplyDropTest(unittest.TestCase):
    def test_one_box_holds_the_pallet_and_its_load_and_the_parachute_lies_beside_it(self):
        model = only(supply_drop)
        [solid] = model.solids
        loose = ("Parachute", "Cord")
        self.assertTrue(named(model, "Pallet") and named(model, "Pod") and named(model, "Crate"))
        for part in model.parts:
            if not part.name.startswith(loose):
                self.assertTrue(inside(part.bounds, solid), part.name)
        [canopy] = named(model, "Parachute")
        (x0, y0, _), (x1, y1, _) = canopy.bounds
        (a, b, _), (c, d, _) = solid.bounds
        self.assertTrue(x0 >= c or x1 <= a or y0 >= d or y1 <= b, "beside the load, not under it")


class VolcanoTest(unittest.TestCase):
    def test_its_lava_flows_down_its_front_toward_the_player(self):
        """The layout stands the volcano unturned, so its front, -Y, faces south: every lava face out of the crater is
        on the front, and the flows run down to the foot of the cone."""
        model = only(volcano)
        lava = [centre(part, face) for part in model.parts for face, slot in zip(part.faces, part.slots)
                if slot is Slot.LAVA]
        out = [(x, y, z) for x, y, z in lava if math.hypot(x, y) > volcano.CRATER_FLOOR[0]]
        self.assertGreaterEqual(len(named(model, "Flow")), 2)
        self.assertTrue(out)
        self.assertEqual([c for c in out if c[1] >= 0.0][:3], [])
        self.assertLess(min(z for _, _, z in out), model.bounds[1][2] / 4, "down to the foot")

    def test_its_lava_flows_wind_a_little_as_they_run_down(self):
        """As the planet model's, not straight down from above: seen from above, each flow turns one way, then the
        other, round the axis, by a few degrees, and stays within a gully of where it left the rim."""
        for flow in named(only(volcano), "Flow"):
            sections = [flow.verts[k:k + 4] for k in range(0, len(flow.verts), 4)]
            angles = [math.degrees(math.atan2(sum(v[1] for v in s), sum(v[0] for v in s))) for s in sections]
            turns = [b - a for a, b in zip(angles, angles[1:])]
            with self.subTest(flow=flow.name):
                self.assertTrue(any(a * b < 0.0 for a, b in zip(turns, turns[1:])), f"it never turns back: {turns}")
                self.assertGreaterEqual(max(angles) - min(angles), 3.0)
                self.assertLessEqual(max(abs(a - angles[0]) for a in angles), 2 * 360.0 / volcano.SIDES)

    def test_its_crater_sinks_below_its_rim(self):
        model = only(volcano)
        by_the_axis = [z for part in model.parts for x, y, z in part.verts if math.hypot(x, y) < 1.0]
        self.assertTrue(by_the_axis)
        self.assertLessEqual(max(by_the_axis), model.bounds[1][2] - 2.0)


class RunwayTest(unittest.TestCase):
    def test_adam_s_slab_lies_on_a_dust_skirt_out_to_its_lot(self):
        """The ochre skirt shows round the slab, out to the lot's edge: as narrow as a plinth's, it read as a line."""
        model = runway.adam()
        [skirt], [slab] = named(model, "Skirt"), named(model, "Slab")
        self.assertEqual(set(skirt.slots), {Slot.OCHRE})
        (x0, y0, _), (x1, y1, _) = skirt.bounds
        lot_x, lot_y = runway.ASSET.lot
        self.assertEqual((x0, y0, x1, y1), (-lot_x / 2, -lot_y / 2, lot_x / 2, lot_y / 2))
        (a0, b0, _), (a1, b1, _) = slab.bounds
        self.assertTrue(x0 < a0 and y0 < b0 and a1 < x1 and b1 < y1, "the slab stands inside the skirt")


class PaintTest(unittest.TestCase):
    def test_each_prop_wears_the_colours_of_its_kind(self):
        colours = {
            "PalmEve": {Slot.WOOD, Slot.LEAF, Slot.JUNGLE},
            "BushEve": {Slot.JUNGLE, Slot.GRASS},
            "CoralEve": {Slot.CORAL_PINK, Slot.CORAL_LILAC, Slot.REEF},
            "RockEve": {Slot.BASALT},
            "RockAdam": {Slot.BRICK, Slot.CREAM},
            "NeonSign": {Slot.WHITE, Slot.STEEL, Slot.CYAN, Slot.CYAN_GLOW},
            "SpireAdam": {Slot.BRICK, Slot.CREAM, Slot.DARK_ROCK},
            "DryShrubAdam": {Slot.DRY_PLANT},
            "SaltFlatAdam": {Slot.SALT, Slot.SAND},
            "SupplyDropAdam": {Slot.WHITE, Slot.CYAN, Slot.CYAN_GLOW, Slot.STEEL},
            "VolcanoAdam": {Slot.ASH, Slot.DARK_ROCK, Slot.LAVA},
        }
        modules = (palm, bush, coral, rock, neon_sign, spire, dry_shrub, salt_flat, supply_drop, volcano)
        models = [model for module in modules for model in module.variants()]
        self.assertEqual(sorted(model.name for model in models), sorted(colours))
        for model in models:
            with self.subTest(model=model.name):
                self.assertEqual({slot for part in model.parts for slot in part.slots}, colours[model.name])


if __name__ == "__main__":
    unittest.main()
