"""Every asset script in models/ builds variants that pass the design checks."""
import importlib
import pkgutil
import unittest

import models
from settlement_kit.checks import check_model
from settlement_kit.model import Planet

EVE, ADAM = Planet.EVE, Planet.ADAM
BOTH = {EVE, ADAM}
# The planets each asset has a variant of, None for one that belongs to no planet. It lists the assets still to
# come too: the test only checks the modules that exist.
PLANETS = {
    "house": BOTH, "storage": BOTH, "extractor": BOTH, "refinery": BOTH, "delivery_dock": BOTH,
    "receiving_dock": BOTH, "research_center": BOTH, "port": {EVE}, "hangar": {ADAM},
    "port_boat": {None}, "hangar_shuttle": {None}, "cargo_capsule": {None},
    "ground": BOTH, "runway": BOTH, "rock": BOTH,
    "palm": {EVE}, "bush": {EVE}, "coral": {EVE},
    "spire": {ADAM}, "dry_shrub": {ADAM}, "salt_flat": {ADAM}, "supply_drop": {ADAM}, "volcano": {ADAM},
    "neon_sign": {None}, "iron_deposit": {None}, "oil_deposit": {None}, "graphite_deposit": {None},
    "cobalt_deposit": {None}, "phosphate_deposit": {None}, "lithium_deposit": {None},
    "repair_kit": {None},
    "iron_drop": {None}, "plastic_drop": {None},
    "oil_icon": {None}, "graphite_icon": {None}, "cobalt_icon": {None}, "phosphate_icon": {None}, "lithium_icon": {None},
    "anode_icon": {None}, "cathode_icon": {None}, "battery_icon": {None},
}


def asset_modules():
    return [importlib.import_module(f"models.{info.name}") for info in pkgutil.iter_modules(models.__path__)]


class ModelsTest(unittest.TestCase):
    def test_each_variant_passes_the_design_checks(self):
        for module in asset_modules():
            for model in module.variants():
                with self.subTest(model=model.name):
                    self.assertEqual(check_model(model), [])

    def test_each_variant_is_of_its_module_asset(self):
        for module in asset_modules():
            with self.subTest(module=module.__name__):
                self.assertEqual({m.asset for m in module.variants()}, {module.ASSET})
                self.assertEqual(module.ASSET.name, module.__name__.split(".")[-1])

    def test_each_asset_has_the_variants_of_its_planets(self):
        for module in asset_modules():
            name = module.ASSET.name
            with self.subTest(asset=name):
                self.assertIn(name, PLANETS)
                planets = [m.planet for m in module.variants()]
                self.assertEqual(len(planets), len(set(planets)))
                self.assertEqual(set(planets), PLANETS[name])


# The material models as the user approved them beside their concepts: triangles and size (x, y, z) in metres. Their
# rocks and flakes come from seeded jitter, so a change to the kit's jitter shows here before it reshapes an icon.
APPROVED_MATERIALS = {
    "iron_drop": (148, (0.8775, 0.7118, 0.5257)),
    "plastic_drop": (240, (0.4379, 0.9500, 0.4008)),
    "oil_icon": (264, (0.6085, 0.6085, 0.8400)),
    "graphite_icon": (72, (0.6304, 0.6257, 0.2600)),
    "cobalt_icon": (84, (0.6943, 0.5530, 0.4855)),
    "phosphate_icon": (252, (0.6715, 0.5299, 0.2972)),
    "lithium_icon": (80, (0.8229, 0.6331, 0.2470)),
    "anode_icon": (48, (0.5200, 0.5100, 0.0950)),
    "cathode_icon": (60, (0.5200, 0.5100, 0.0950)),
    "battery_icon": (160, (0.5000, 0.4800, 0.6300)),
}


class MaterialModelsTest(unittest.TestCase):
    def test_the_approved_materials_keep_their_shape(self):
        for name, (triangles, size) in APPROVED_MATERIALS.items():
            model = importlib.import_module(f"models.{name}").variants()[0]
            low, high = model.bounds
            with self.subTest(asset=name):
                self.assertEqual(model.triangles, triangles)
                for measured, approved in zip((h - lo for lo, h in zip(low, high)), size):
                    self.assertAlmostEqual(measured, approved, places=4)


if __name__ == "__main__":
    unittest.main()
