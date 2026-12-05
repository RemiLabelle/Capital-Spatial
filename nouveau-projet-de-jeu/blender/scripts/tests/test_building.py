import json
import tempfile
import unittest
from pathlib import Path

from settlement_kit.building import run
from settlement_kit.godot_files import existing_text
from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet

SHED = AssetSpec("shed", Folder.BUILDINGS, (4, 4), 3, 0, 100, (), Collision.BOXES)
GOOD, BAD = Model(SHED, Planet.EVE, ()), Model(SHED, Planet.ADAM, ())


class BuildingTest(unittest.TestCase):
    def setUp(self):
        self.written, self.said = [], []

    def build(self, names, variants):
        def write(model):
            self.written.append(model.name)
            return {"model": model.name, "triangles": 0}
        return run(names, lambda name: variants[name], lambda m: ["it leaks"] if m is BAD else [], write,
                   self.said.append)

    def test_sound_variants_are_written_and_reported(self):
        self.assertEqual(self.build(["shed"], {"shed": [GOOD]}), 0)
        self.assertEqual(self.written, ["ShedEve"])
        self.assertEqual(self.said, ["BUILD " + json.dumps({"model": "ShedEve", "triangles": 0})])

    def test_a_variant_with_problems_is_not_written_and_fails_the_build(self):
        self.assertEqual(self.build(["shed"], {"shed": [BAD, GOOD]}), 1)
        self.assertEqual(self.written, ["ShedEve"])
        self.assertEqual(json.loads(self.said[0][len("BUILD "):]), {"model": "ShedAdam", "problems": ["it leaks"]})

    def test_every_asset_named_is_built(self):
        self.assertEqual(self.build(["shed", "barn"], {"shed": [GOOD], "barn": [GOOD]}), 0)
        self.assertEqual(len(self.written), 2)

    def test_a_missing_file_reads_as_nothing(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "a.import"
            self.assertIsNone(existing_text(path))
            path.write_text("[remap]\n", encoding="utf-8")
            self.assertEqual(existing_text(path), "[remap]\n")


if __name__ == "__main__":
    unittest.main()
