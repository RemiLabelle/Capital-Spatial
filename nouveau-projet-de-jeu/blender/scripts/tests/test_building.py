import contextlib
import io
import json
import tempfile
import unittest
from pathlib import Path

from settlement_kit.building import arguments, outputs, run, run_lands
from settlement_kit.godot_files import existing_text
from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet

SHED = AssetSpec("shed", Folder.BUILDINGS, (4, 4), 3, 0, 100, (), Collision.BOXES)
GOOD, BAD = Model(SHED, Planet.EVE, ()), Model(SHED, Planet.ADAM, ())
DROP = Model(AssetSpec("ore_drop", Folder.PICKUPS, (1, 1), 1, 0, 100, (), Collision.NONE, icon="iron"), None, ())
ICON_ONLY = Model(AssetSpec("oil_icon", Folder.NONE, (1, 1), 1, 0, 100, (), Collision.NONE, icon="oil"), None, ())


class OutputsTest(unittest.TestCase):
    """What the build writes after a model's .blend, in the order it must: the scene is exported before the previews
    add their ground and figure to Blender's scene, and the icon, which starts a scene of its own, comes last."""

    def test_a_building_writes_its_scene(self):
        self.assertEqual(outputs(GOOD, previews=False), ["scene"])

    def test_previews_follow_the_scene(self):
        self.assertEqual(outputs(GOOD, previews=True), ["scene", "pictures"])

    def test_a_pickup_writes_its_scene_then_its_icon(self):
        self.assertEqual(outputs(DROP, previews=True), ["scene", "pictures", "icon"])

    def test_an_icon_only_asset_writes_no_scene(self):
        self.assertEqual(outputs(ICON_ONLY, previews=False), ["icon"])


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

    def test_each_land_named_is_written_and_reported(self):
        run_lands(["eve", "adam"], lambda planet: {"land": f"{planet}_land.tscn"}, self.said.append)
        self.assertEqual(self.said, ["BUILD " + json.dumps({"land": "eve_land.tscn"}),
                                     "BUILD " + json.dumps({"land": "adam_land.tscn"})])

    def test_a_missing_file_reads_as_nothing(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "a.import"
            self.assertIsNone(existing_text(path))
            path.write_text("[remap]\n", encoding="utf-8")
            self.assertEqual(existing_text(path), "[remap]\n")


class ArgumentsTest(unittest.TestCase):
    def refused(self, argv):
        """The message the command line is refused with."""
        said = io.StringIO()
        with contextlib.redirect_stderr(said), self.assertRaises(SystemExit) as caught:
            arguments(argv)
        self.assertEqual(caught.exception.code, 2)
        return said.getvalue()

    def test_the_command_line_names_assets_their_previews_and_lands(self):
        args = arguments(["house", "storage", "--previews", "pictures", "--land", "eve", "adam"])
        self.assertEqual((args.assets, args.previews, args.land), (["house", "storage"], Path("pictures"),
                                                                   ["eve", "adam"]))

    def test_assets_alone_build_no_land_and_no_previews(self):
        args = arguments(["house"])
        self.assertEqual((args.assets, args.previews, args.land), (["house"], None, []))

    def test_lands_alone_build_no_asset(self):
        self.assertEqual(arguments(["--land", "adam"]).assets, [])

    def test_the_command_line_names_something_to_build(self):
        self.assertIn("build.py: error: name some assets, or --land and some planets", self.refused([]))

    def test_a_land_is_one_of_a_planet(self):
        self.assertIn("invalid choice: 'mars'", self.refused(["--land", "mars"]))


if __name__ == "__main__":
    unittest.main()
