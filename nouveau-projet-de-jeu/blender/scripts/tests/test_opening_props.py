"""opening_props/build.py builds the three props of the opening cutscene as they are meant to be.

Needs Blender's own Python (the kit's venv has no bpy: there the test is skipped), run from nouveau-projet-de-jeu:

    "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python-exit-code 1 \
        --python blender/scripts/tests/test_opening_props.py

It builds all three into preview_opening/tmp/opening_props with the script (a second Blender, --out), imports each .glb
with the glTF importer and checks that it has meshes, the materials the scenes name, and the brief's sizes: the bill
0.156 x 0.066 m, the pad 12.5 m in radius with its top at 0 and its lowest point 9.5 m below. Sizes are read in the
glTF's own axes (Y up), which the importer turns into Blender's (Z up) the other way round.
"""
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

try:
    import bpy
except ImportError:  # the kit's venv: nothing to import with
    bpy = None

PROJECT = Path(__file__).resolve().parents[3]
SCRIPT = PROJECT / "blender" / "scripts" / "opening_props" / "build.py"
BLENDER = Path(bpy.app.binary_path) if bpy else None
OUT = PROJECT / "preview_opening" / "tmp" / "opening_props"
MATERIALS = {"bill_20": {"OpeningBillGreen", "OpeningBillInk"},
             "taxi_markings": {"OpeningTaxiYellow", "OpeningTaxiBlack", "OpeningTaxiSign"},
             "launch_pad": {"OpeningPadDeck", "OpeningPadRing", "OpeningPadMark"}}
SLACK = 0.0005  # the bill's size, in metres
PAD_SLACK = 0.05
EMISSIVE = {"OpeningTaxiSign", "OpeningPadRing", "OpeningPadMark"}


def imported(name):
    """The meshes of `name`.glb in a scene of their own, with their vertices in glTF's axes (x, y up, z toward the viewer)."""
    scene = bpy.data.scenes.new(name)
    bpy.context.window.scene = scene
    bpy.ops.import_scene.gltf(filepath=str(OUT / f"{name}.glb"))
    meshes = [o for o in scene.objects if o.type == "MESH"]
    points = [(p.x, p.z, -p.y) for o in meshes for p in (o.matrix_world @ v.co for v in o.data.vertices)]
    return meshes, points


def extent(points):
    return [(min(p[i] for p in points), max(p[i] for p in points)) for i in range(3)]


@unittest.skipIf(bpy is None, "run in Blender: see the header")
class OpeningPropsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        shutil.rmtree(OUT, ignore_errors=True)
        OUT.mkdir(parents=True)
        run = subprocess.run([str(BLENDER), "-b", "--factory-startup", "--python-exit-code", "1", "--python", str(SCRIPT),
                              "--", "--out", str(OUT)], capture_output=True, text=True, cwd=PROJECT, timeout=600)
        cls.log = run.stdout + run.stderr
        cls.returncode = run.returncode
        print(cls.log[-1500:])

    def test_the_script_builds_all_three(self):
        self.assertEqual(self.returncode, 0, self.log[-2000:])
        for name in MATERIALS:
            self.assertTrue((OUT / f"{name}.glb").exists(), f"{name}.glb was not built")

    def test_an_unknown_prop_name_fails(self):
        run = subprocess.run([str(BLENDER), "-b", "--factory-startup", "--python", str(SCRIPT), "--", "bill_21", "--out", str(OUT / "none")],
                             capture_output=True, text=True, cwd=PROJECT, timeout=600)
        self.assertNotEqual(run.returncode, 0)
        self.assertIn("unknown prop", run.stdout + run.stderr)
        self.assertFalse((OUT / "none").exists())

    def test_each_has_meshes_and_its_materials(self):
        for name, wanted in MATERIALS.items():
            with self.subTest(prop=name):
                meshes, points = imported(name)
                self.assertTrue(meshes and points)
                names = {m.name.split(".")[0] for o in meshes for m in o.data.materials if m}
                self.assertEqual(names, wanted)
                if name == "taxi_markings":
                    letters = {o.name.split(".")[0] for o in meshes}
                    self.assertGreaterEqual(letters, {w + c for w in ("FlankRight", "FlankLeft", "Rear") for c in "TAXI"} | {"RoofSign"})
                for o in meshes:
                    for m in o.data.materials:
                        textured = [n for n in m.node_tree.nodes if n.type == "TEX_IMAGE"] if m.node_tree else []
                        self.assertEqual(textured, [], f"{m.name} has a texture")
                emitting = {m.name.split(".")[0] for o in meshes for m in o.data.materials
                            if m and m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value > 0}
                self.assertEqual(emitting, EMISSIVE & wanted)

    def test_the_bill_is_the_size_of_a_bill_and_gripped_at_a_short_edge(self):
        _, points = imported("bill_20")
        (x0, x1), (y0, y1), (z0, z1) = extent(points)
        self.assertAlmostEqual(x1 - x0, 0.066, delta=SLACK)
        self.assertAlmostEqual(y1 - y0, 0.156, delta=SLACK)
        self.assertAlmostEqual((x0 + x1) / 2, 0.0, delta=SLACK)
        self.assertAlmostEqual(y0, 0.0, delta=SLACK)
        self.assertLess(z1 - z0, 0.002)

    def test_the_pad_is_12_5_m_in_radius_with_its_top_at_zero_and_reaches_9_5_m_down(self):
        _, points = imported("launch_pad")
        (_, _), (y0, y1), (_, _) = extent(points)
        self.assertAlmostEqual(max((p[0] ** 2 + p[2] ** 2) ** 0.5 for p in points), 12.5, delta=PAD_SLACK)
        self.assertAlmostEqual(y0, -9.5, delta=PAD_SLACK)
        self.assertGreaterEqual(y1, 0.0)
        self.assertLessEqual(y1, 0.05)


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0]])
