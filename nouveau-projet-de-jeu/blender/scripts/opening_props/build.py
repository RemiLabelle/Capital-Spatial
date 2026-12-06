"""Builds the three props of the opening cutscene as .glb files, each in a scene of its own.

    blender -b --factory-startup --python blender/scripts/opening_props/build.py -- [bill_20] [taxi_markings] [launch_pad]
        [--out DIR]

No names builds all three. Each prop's module has a build() that returns the objects to export; this script resets
Blender's scene, builds, and writes the .glb (Y up, modifiers applied, no animation, cameras or lights) to the prop's
place in the project:

    bill_20        assets/props/bill/bill_20.glb
    taxi_markings  assets/vehicles/taxi/taxi_markings.glb
    launch_pad     assets/props/launch_pad/launch_pad.glb

With --out DIR it writes DIR/<name>.glb instead (the tests do). It saves no .blend: the scripts are the source, and the
car, which taxi_markings reads (its .glb, imported and removed again), is never written. It prints one JSON line per prop and quits with 1 on an error.
"""
from __future__ import annotations

import importlib
import json
import sys
from pathlib import Path

import bpy

SCRIPTS = Path(__file__).resolve().parent
PROJECT = SCRIPTS.parents[2]
sys.path.insert(0, str(SCRIPTS))

PLACES = {"bill_20": "assets/props/bill", "taxi_markings": "assets/vehicles/taxi", "launch_pad": "assets/props/launch_pad"}


def export(objects, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
        export_texcoords=False, export_normals=True, export_materials="EXPORT", export_image_format="NONE",
        export_cameras=False, export_lights=False, export_animations=False, export_extras=False)


def build(name: str, out: Path | None) -> dict:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objects = importlib.import_module(name).build()
    path = (out or PROJECT / PLACES[name]) / f"{name}.glb"
    export(objects, path)
    return {"prop": name, "glb": str(path), "objects": [obj.name for obj in objects],
            "triangles": sum(len(o.data.loop_triangles) if o.data.loop_triangles else 0 for o in objects)}


def main(argv: list[str]) -> int:
    out = Path(argv[argv.index("--out") + 1]).resolve() if "--out" in argv else None
    rest = argv[:argv.index("--out")] + argv[argv.index("--out") + 2:] if "--out" in argv else argv
    names = list(rest)
    unknown = [a for a in names if a not in PLACES]
    if unknown:
        print(f"ERROR unknown prop {unknown}: the props are {list(PLACES)}", file=sys.stderr, flush=True)
        return 1
    names = names or list(PLACES)
    for name in names:
        print("BUILD " + json.dumps(build(name, out)), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
