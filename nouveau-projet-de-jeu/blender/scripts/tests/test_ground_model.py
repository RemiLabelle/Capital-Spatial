"""The ground model is the heightfield of each planet's layout, painted by that layout."""
import unittest

from models import ground
from settlement_kit.model import Collision, Folder, Planet, Setting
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


if __name__ == "__main__":
    unittest.main()
