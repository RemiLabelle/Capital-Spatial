"""Each deposit takes an extractor at its centre: a flush, thin vein of its resource, its relief only in the corners."""
import importlib
import math
import unittest

from settlement_kit.deposit import RELIEF_CLEAR, RELIEF_HEIGHT, VEIN_SOLID, VEIN_THICKNESS
from surfaces.layout import Resource

DUST = 1e-9  # the float error of a sine and a cosine


def deposit(resource: Resource):
    (model,) = importlib.import_module(f"models.{resource.asset}").variants()
    return model


def vein_and_relief(model):
    (vein,) = [part for part in model.parts if part.name == "Vein"]
    return vein, [part for part in model.parts if part is not vein]


class DepositTest(unittest.TestCase):
    def test_every_deposit_keeps_its_relief_in_the_corners(self):
        for resource in Resource:
            with self.subTest(resource=resource.name):
                _, relief = vein_and_relief(deposit(resource))
                corners = {(x > 0, y > 0) for part in relief for x, y, _ in part.verts}
                self.assertEqual(len(corners), 4, "there is relief in each of the four corners")
                for part in relief:
                    for x, y, z in part.verts:
                        self.assertGreater(math.hypot(x, y), RELIEF_CLEAR, f"{part.name} reaches in to {x, y}")
                        self.assertLessEqual(z, RELIEF_HEIGHT, f"{part.name} is {z} m high")

    def test_every_vein_is_flush_and_thin(self):
        for resource in Resource:
            with self.subTest(resource=resource.name):
                model = deposit(resource)
                vein, _ = vein_and_relief(model)
                (_, _, bottom), (_, _, top) = vein.bounds
                self.assertEqual((bottom, top), (0.0, VEIN_THICKNESS))
                radii = [math.hypot(x, y) for x, y, _ in vein.verts]
                self.assertGreaterEqual(min(radii), 1.75 - DUST)
                self.assertLessEqual(max(radii), 1.9 + DUST)
                self.assertEqual(model.solids, (VEIN_SOLID,))

    def test_every_deposit_wears_its_resource_colour(self):
        for resource in Resource:
            with self.subTest(resource=resource.name):
                vein, _ = vein_and_relief(deposit(resource))
                self.assertEqual(set(vein.slots), {resource.slot})

    def test_the_spec_s_numbers_hold(self):
        """The spec's, which the Godot model test holds too: a vein at most 0.05 m thick, relief past 2.05 m and at
        most 0.5 m high."""
        self.assertLessEqual(VEIN_THICKNESS, 0.05)
        self.assertGreaterEqual(RELIEF_CLEAR, 2.05)
        self.assertLessEqual(RELIEF_HEIGHT, 0.5)


if __name__ == "__main__":
    unittest.main()
