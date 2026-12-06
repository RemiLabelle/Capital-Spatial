"""The ground model is the heightfield of each planet's layout, painted by that layout."""
import unittest

from models import ground
from settlement_kit.model import Collision, Folder, Planet, Setting
from settlement_kit.palette import Slot
from surfaces import adam, eve
from surfaces.layout import godot_xz, ground_of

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

    def test_no_face_painted_salt_reaches_past_the_salt_flat(self):
        """The salt flat model lies white over the salar's ellipse. A ground face painted SALT with a corner past it
        shows as a white shard on the rim round the model, which the player crosses to Lithium2."""
        (part,) = ground.ground_model(Planet.ADAM, adam.LAYOUT).parts
        (cx, cz), (rx, rz) = adam.SALAR_CENTRE, adam.SALAR_RADII

        def in_the_ellipse(k):
            x, z = godot_xz(*part.verts[k][:2])
            return ((x - cx) / rx) ** 2 + ((z - cz) / rz) ** 2 <= 1.0
        shards = [face for face, slot in zip(part.faces, part.slots)
                  if slot is Slot.SALT and not all(map(in_the_ellipse, face))]
        self.assertEqual(shards, [])


if __name__ == "__main__":
    unittest.main()
