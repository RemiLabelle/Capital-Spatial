"""Every asset script in models/ builds variants that pass the design checks."""
import importlib
import pkgutil
import unittest

import models
from settlement_kit.checks import check_model
from settlement_kit.model import Folder, Planet

SHARED = {"house", "storage", "extractor", "refinery", "delivery_dock", "receiving_dock", "research_center"}
ONLY = {"port": Planet.EVE, "hangar": Planet.ADAM}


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
            planets = [m.planet for m in module.variants()]
            name = module.ASSET.name
            with self.subTest(asset=name):
                if name in SHARED:
                    self.assertEqual(sorted(p.value for p in planets), ["adam", "eve"])
                elif name in ONLY:
                    self.assertEqual(planets, [ONLY[name]])
                else:
                    self.assertIs(module.ASSET.folder, Folder.VEHICLES)
                    self.assertEqual(planets, [None])


if __name__ == "__main__":
    unittest.main()
