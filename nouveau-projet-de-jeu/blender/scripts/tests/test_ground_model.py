"""The ground model is the heightfield of each planet's layout, painted by that layout."""
import unittest
from collections import Counter

from models import ground
from settlement_kit.model import Collision, Folder, Planet, Setting
from settlement_kit.palette import Slot
from surfaces import adam, eve
from surfaces.layout import ground_of

LAYOUTS = {Planet.EVE: eve.LAYOUT, Planet.ADAM: adam.LAYOUT}


class GroundModelTest(unittest.TestCase):
    def test_there_is_a_ground_for_each_planet_made_from_the_mesh(self):
        self.assertEqual([m.planet for m in ground.variants()], [Planet.EVE, Planet.ADAM])
        self.assertIs(ground.ASSET.collision, Collision.MESH)
        self.assertIs(ground.ASSET.folder, Folder.SURFACE)
        self.assertEqual(ground.ASSET.group, "ground")
        self.assertIs(ground.ASSET.setting, Setting.GROUND, "its previews stand it on no other ground")

    def test_the_part_is_the_very_mesh_the_scene_writer_samples(self):
        for model in ground.variants():
            with self.subTest(model=model.name):
                (part,) = model.parts
                self.assertEqual(part.verts[:len(ground_of(LAYOUTS[model.planet]).tops)],
                                 ground_of(LAYOUTS[model.planet]).tops)

    def test_the_height_limit_is_half_a_metre_over_the_highest_top(self):
        top = max(z for layout in LAYOUTS.values() for _, _, z in ground_of(layout).tops)
        self.assertEqual(ground.ASSET.max_height, top + 0.5)

    def test_the_layout_paints_the_faces(self):
        for model in ground.variants():
            with self.subTest(model=model.name):
                (part,) = model.parts
                self.assertGreater(len(set(part.slots)), 1)

    def test_each_colour_covers_the_ground_the_pictures_approved(self):
        """How many faces of each ground each colour paints, as Task 14's pictures approved them. The colours' bounds
        are a look, which no other test pins: a change to them must change these counts, after a look at the
        pictures."""
        approved = {
            Planet.EVE: {Slot.BEACH: 1168, Slot.WET_SAND: 96, Slot.GRASS: 681, Slot.JUNGLE: 161,
                         Slot.DEEP_SEABED: 10698, Slot.REEF: 310, Slot.BASALT: 7},
            Planet.ADAM: {Slot.SAND: 855, Slot.DUNE: 12270, Slot.BRICK: 53, Slot.CREAM: 35, Slot.DARK_ROCK: 2468,
                          Slot.SALT: 160},
        }
        for model in ground.variants():
            with self.subTest(model=model.name):
                (part,) = model.parts
                self.assertEqual(dict(Counter(part.slots)), approved[model.planet])


if __name__ == "__main__":
    unittest.main()
