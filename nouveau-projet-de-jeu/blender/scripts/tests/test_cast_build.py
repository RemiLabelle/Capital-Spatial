"""build_cast.py rebuilds the manager and the taxi driver as they were exported by hand.

Needs Blender's own Python (the kit's venv has no bpy: there the test is skipped), run from nouveau-projet-de-jeu:

    "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python-exit-code 1 \
        --python blender/scripts/tests/test_cast_build.py

It builds both characters into preview_opening/tmp/cast_build with the script (a second Blender), imports the
committed .glb and the new one with the glTF importer, each into its own scene, and compares node names and
hierarchy, bone names and parents, each mesh's vertex count, materials and shape keys, and each clip's name and
length (within one frame). It prints both characters' bone lengths and shoulder height, and whether the driver
differs from the manager by more than 5 mm.
"""
import json
import re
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
SCRIPT = PROJECT / "blender" / "scripts" / "main_character" / "build_cast.py"
BLENDER = Path(bpy.app.binary_path) if bpy else None
OUT = PROJECT / "preview_opening" / "tmp" / "cast_build"
COMMITTED = {"manager": PROJECT / "assets" / "characters" / "manager" / "manager.glb",
             "taxi_driver": PROJECT / "assets" / "characters" / "taxi_driver" / "taxi_driver.glb"}
CLIPS = ["Idle", "Walk", "Talk", "TalkHappy", "TalkAngry", "TalkSad", "Happy", "Angry", "Sad", "Surprised"]
FRAME = 1.0  # clip lengths may differ by one frame


def plain(name):
    """A name without the suffix Blender adds when a second import meets the first one's names."""
    return re.sub(r"\.\d{3}$", "", name)


def snapshot(path):
    """What the importer makes of a .glb, in a scene of its own."""
    before = set(bpy.data.actions)
    scene = bpy.data.scenes.new(path.parent.name + "_" + path.stem)
    bpy.context.window.scene = scene
    bpy.ops.import_scene.gltf(filepath=str(path))
    shot = {"nodes": {}, "bones": {}, "meshes": {}, "clips": {}}
    for ob in (o for o in scene.objects if not o.name.startswith("Icosphere")):  # the importer's bone shape
        shot["nodes"][plain(ob.name)] = plain(ob.parent.name) if ob.parent else None
        if ob.type == 'ARMATURE':
            shot["bones"].update({b.name: b.parent.name if b.parent else None for b in ob.data.bones})
        if ob.type == 'MESH':
            keys = ob.data.shape_keys
            shot["meshes"][plain(ob.name)] = {
                "vertices": len(ob.data.vertices),
                "materials": sorted(plain(m.name) for m in ob.data.materials if m),
                "shapes": sorted(k.name for k in keys.key_blocks) if keys else []}
    for act in set(bpy.data.actions) - before:
        start, end = act.frame_range
        shot["clips"][plain(act.name)] = end - start
    return shot


@unittest.skipIf(bpy is None, "run in Blender: see the header")
class CastBuildTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        shutil.rmtree(OUT, ignore_errors=True)
        OUT.mkdir(parents=True)
        run = subprocess.run([str(BLENDER), "-b", "--factory-startup", "--python-exit-code", "1", "--python", str(SCRIPT),
                              "--", "--out", str(OUT)], capture_output=True, text=True, cwd=PROJECT, timeout=600)
        cls.log = run.stdout + run.stderr
        cls.returncode = run.returncode
        print(cls.log[-3000:])

    def test_the_script_builds_both_characters(self):
        self.assertEqual(self.returncode, 0, self.log[-2000:])
        for name in COMMITTED:
            self.assertTrue((OUT / f"{name}.glb").exists(), f"{name}.glb was not built")

    def check_character(self, name):
        old, new = snapshot(COMMITTED[name]), snapshot(OUT / f"{name}.glb")
        self.assertEqual(new["nodes"], old["nodes"], "node names or hierarchy")
        self.assertEqual(new["bones"], old["bones"], "bone names or parents")
        self.assertEqual(new["meshes"], old["meshes"], "mesh vertices, materials or shape keys")
        self.assertEqual(sorted(new["clips"]), sorted(old["clips"]), "clip names")
        for clip, length in old["clips"].items():
            self.assertAlmostEqual(new["clips"][clip], length, delta=FRAME, msg=clip)
        for clip in CLIPS:
            self.assertIn(clip + "-loop", old["clips"])

    def test_the_manager_is_rebuilt_as_it_was_exported(self):
        self.check_character("manager")

    def test_the_driver_is_rebuilt_as_it_was_exported(self):
        self.check_character("taxi_driver")

    def test_the_proportions_are_reported(self):
        lines = [line for line in self.log.splitlines() if line.startswith("PROPORTIONS ")]
        self.assertEqual(len(lines), 2, self.log[-2000:])
        for line in lines:
            print(line)
        verdict = [line for line in self.log.splitlines() if line.startswith("DRIVER VS MANAGER")]
        self.assertEqual(len(verdict), 1)
        print(verdict[0])
        self.assertTrue(all(isinstance(v, float) for v in json.loads(lines[0].split(" ", 2)[2]).values()))


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0]])
