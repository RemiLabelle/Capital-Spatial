"""Each deposit takes an extractor at its centre: a flush, thin vein of its resource, its relief only in the corners."""
import importlib
import math
import unittest

from settlement_kit.deposit import (CORNER, RELIEF_CLEAR, RELIEF_HEIGHT, VEIN_SOLID, VEIN_THICKNESS, deposit_asset,
                                    deposit_model)
from settlement_kit.palette import Slot
from settlement_kit.shapes import block
from surfaces.layout import Resource

DUST = 1e-9  # the float error of a sine and a cosine


def deposit(resource: Resource):
    (model,) = importlib.import_module(f"models.{resource.asset}").variants()
    return model


def vein_and_relief(model):
    (vein,) = [part for part in model.parts if part.name == "Vein"]
    return vein, [part for part in model.parts if part is not vein]


class DepositTest(unittest.TestCase):
    def test_a_deposit_is_its_vein_and_its_relief_turned_out_of_each_corner(self):
        asset = deposit_asset("iron_deposit")
        knob = block("Knob", (-0.1, 0.1, 0.0), (0.1, 0.3, 0.2), Slot.ASH)  # 0.2 m out of the corner spot
        model = deposit_model(asset, Slot.IRON, [knob])
        self.assertEqual((model.asset, model.planet, model.solids), (asset, None, (VEIN_SOLID,)))
        vein, relief = vein_and_relief(model)
        self.assertEqual(model.parts[0], vein)
        self.assertEqual(set(vein.slots), {Slot.IRON})
        self.assertEqual([part.name for part in relief],
                         ["BackRightKnob", "BackLeftKnob", "FrontLeftKnob", "FrontRightKnob"])
        out = CORNER * math.sqrt(2) + 0.2
        for part, (x, y) in zip(relief, ((1, 1), (-1, 1), (-1, -1), (1, -1))):
            with self.subTest(part=part.name):
                (x0, y0, _), (x1, y1, _) = part.bounds
                centre = ((x0 + x1) / 2, (y0 + y1) / 2)
                self.assertAlmostEqual(centre[0], x * out / math.sqrt(2), delta=DUST)
                self.assertAlmostEqual(centre[1], y * out / math.sqrt(2), delta=DUST)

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
