import dataclasses
import unittest

from settlement_kit.heightfield import Grid
from settlement_kit.model import Planet
from settlement_kit.palette import Slot
from surfaces.layout import (PAD_MARGIN, RESOURCES, Layout, Pad, Piece, Resource, Spot, blender_xy, deposits,
                             godot_xz, ground_height, ground_of, still)

GRID = Grid(half=20.0, step=2.5, floor=-5.0, jitter=0.75, seed=1)


def layout(pads=(), height=lambda x, z: 0.0, sea_level=0.0, plain=None):
    return Layout(planet=Planet.EVE, grid=GRID, sea_level=sea_level, plain=plain, play_bottom=-20.0, play_top=40.0,
                  pads=pads, pieces=(), spots=(), port_sites=(), height=height, paint=lambda p, y, slope: Slot.GRASS,
                  open_ground=lambda p: False, open_interior=lambda p: False)


class LayoutTest(unittest.TestCase):
    def test_past_the_ground_s_edge_lies_the_sea_or_a_plain(self):
        """One of them hides where the ground ends: with neither, the end of the world shows; with both, the plain
        would stand in the sea."""
        self.assertEqual(layout(sea_level=0.0).plain, None)
        self.assertEqual(layout(sea_level=None, plain=1.5).plain, 1.5)
        for sea_level, plain in ((None, None), (0.0, 1.5)):
            with self.subTest(sea_level=sea_level, plain=plain), self.assertRaises(ValueError):
                layout(sea_level=sea_level, plain=plain)


class ConversionTest(unittest.TestCase):
    def test_conversions_round_trip(self):
        self.assertEqual(godot_xz(*blender_xy((3.5, -7.25))), (3.5, -7.25))
        self.assertEqual(blender_xy(godot_xz(-2.0, 11.0)), (-2.0, 11.0))

    def test_north_is_blender_plus_y(self):
        self.assertEqual(blender_xy((0.0, -10.0)), (0.0, 10.0))
        self.assertEqual(godot_xz(4.0, 10.0), (4.0, -10.0))


class ResourceTest(unittest.TestCase):
    def test_resources_are_the_gdd_s(self):
        self.assertEqual(RESOURCES, {
            Planet.EVE: frozenset({Resource.IRON, Resource.OIL, Resource.GRAPHITE, Resource.COBALT}),
            Planet.ADAM: frozenset({Resource.IRON, Resource.OIL, Resource.PHOSPHATE, Resource.LITHIUM}),
        })

    def test_each_resource_names_its_deposit_and_its_colour(self):
        self.assertEqual([(r.asset, r.slot) for r in Resource], [
            ("iron_deposit", Slot.IRON), ("oil_deposit", Slot.OIL), ("graphite_deposit", Slot.GRAPHITE),
            ("cobalt_deposit", Slot.COBALT), ("phosphate_deposit", Slot.PHOSPHATE),
            ("lithium_deposit", Slot.LITHIUM)])

    def test_deposit_pieces_are_named_and_carry_their_resource(self):
        pieces = deposits({Resource.IRON: ((-38.0, 12.0), (-32.0, 18.0)), Resource.OIL: ((2.0, -12.0),)})
        self.assertEqual([(p.name, p.asset, p.at, p.parent, p.resource) for p in pieces], [
            ("Iron1", "iron_deposit", (-38.0, 12.0), "Deposits", Resource.IRON),
            ("Iron2", "iron_deposit", (-32.0, 18.0), "Deposits", Resource.IRON),
            ("Oil1", "oil_deposit", (2.0, -12.0), "Deposits", Resource.OIL),
        ])
        self.assertTrue(all((p.yaw, p.scale, p.lean) == (0.0, 1.0, 0.0) for p in pieces))


class PadTest(unittest.TestCase):
    def test_a_pad_holds_its_lot_and_margin(self):
        pad = Pad(centre=(10.0, -20.0), size=(14.0, 8.0), level=1.5)
        self.assertTrue(pad.holds((10.0, -20.0)))
        self.assertTrue(pad.holds((17.0, -24.0)) and pad.holds((3.0, -16.0)))
        self.assertFalse(pad.holds((17.25, -20.0)) or pad.holds((10.0, -15.75)))
        self.assertTrue(pad.holds((22.0, -11.0), margin=PAD_MARGIN))
        self.assertFalse(pad.holds((22.25, -20.0), margin=PAD_MARGIN))
        self.assertFalse(pad.holds((10.0, -29.25), margin=PAD_MARGIN))

    def test_still_covers_the_pad_margin_and_one_step(self):
        is_still = still(GRID, (Pad(centre=(10.0, -20.0), size=(4.0, 4.0), level=1.5),))
        reach = 2.0 + PAD_MARGIN + GRID.step
        self.assertTrue(is_still(10.0, 20.0))
        self.assertTrue(is_still(10.0 + reach, 20.0) and is_still(10.0 - reach, 20.0 - reach))
        self.assertTrue(is_still(10.0, 20.0 + reach))
        self.assertFalse(is_still(10.25 + reach, 20.0) or is_still(10.0, 20.25 + reach))
        self.assertFalse(is_still(10.0, -20.0))

    def test_nothing_is_still_without_pads(self):
        self.assertFalse(still(GRID, ())(0.0, 0.0))


class GroundTest(unittest.TestCase):
    def test_the_ground_is_sampled_from_the_height_in_godot_coordinates(self):
        def southward(x, z):
            return z / 4

        tops = ground_of(layout(height=southward)).tops
        self.assertEqual(len(tops), 17 ** 2)
        self.assertTrue(all(z == -y / 4 for _, y, z in tops))
        self.assertAlmostEqual(ground_height(layout(height=southward), (3.0, -7.0)), -7.0 / 4, places=9)

    def test_vertices_near_a_pad_stay_on_the_grid(self):
        pad = Pad(centre=(0.0, 0.0), size=(4.0, 4.0), level=0.0)
        tops = ground_of(layout(pads=(pad,))).tops
        on_grid = [(-20.0 + i * GRID.step, -20.0 + j * GRID.step) for j in range(17) for i in range(17)]
        near = [k for k, xy in enumerate(on_grid) if pad.holds(godot_xz(*xy), PAD_MARGIN + GRID.step)]
        self.assertEqual(len(near), 7 ** 2)
        self.assertTrue(all(tops[k][:2] == on_grid[k] for k in near))
        self.assertTrue(any(top[:2] != xy for top, xy in zip(tops, on_grid)))

    def test_the_ground_of_a_layout_is_sampled_once(self):
        one = layout()
        self.assertIs(ground_of(one), ground_of(one))

    def test_a_layout_shares_its_ground_with_the_same_layout_before_its_pieces(self):
        """So a scatter can read the ground its pieces will stand on, and the ground is still sampled once."""
        bare = layout(pads=(Pad(centre=(0.0, 0.0), size=(4.0, 4.0), level=0.0),))
        built = dataclasses.replace(bare, pieces=(Piece("Rock1", "rock_eve", (5.0, 5.0), "Scenery"),),
                                    spots=(Spot("StartHouse", (0.0, 0.0)),))
        self.assertTrue(ground_of(built) is ground_of(bare), "the ground was sampled again for the pieces")


if __name__ == "__main__":
    unittest.main()
