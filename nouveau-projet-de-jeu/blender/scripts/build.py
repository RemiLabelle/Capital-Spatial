"""Builds settlement assets from their scripts in models/, then the land scenes of planets from their layouts.

    blender -b --factory-startup --python blender/scripts/build.py -- house [storage ...] [--previews DIR]
        [--land eve adam]

For each variant it runs the design checks, then writes blender/<file>.blend, the .glb, its .import settings
(keeping what Godot wrote there, its uid above all) and the .tscn wrapper. With --previews it renders three
pictures of each variant into DIR. With --land it then writes each planet's assets/surface/<planet>_land.tscn,
keeping its header. It prints one JSON line per variant and per land scene and quits with 1 if a check fails.
"""
from __future__ import annotations

import argparse
import importlib
import json
import sys
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
PROJECT = SCRIPTS.parent.parent
sys.path.insert(0, str(SCRIPTS))

from settlement_kit import blender_io  # noqa: E402
from settlement_kit.building import run  # noqa: E402
from settlement_kit.checks import check_model  # noqa: E402
from settlement_kit.godot_files import asset_dir, current_header, existing_text, import_settings, wrapper_scene  # noqa: E402
from settlement_kit.model import Model, Planet  # noqa: E402
from surfaces.land_scene import land_path, land_scene  # noqa: E402


def write_land(planet: str) -> dict:
    layout = importlib.import_module(f"surfaces.{planet}").LAYOUT
    path = land_path(PROJECT, layout.planet)
    path.write_text(land_scene(layout, current_header(path)), encoding="utf-8", newline="\n")
    return {"land": path.relative_to(PROJECT).as_posix(), "pieces": len(layout.pieces), "spots": len(layout.spots)}


def write(model: Model, previews: Path | None) -> dict:
    folder = asset_dir(PROJECT, model)
    folder.mkdir(parents=True, exist_ok=True)
    glb = folder / f"{model.file}.glb"
    blender_io.reset_scene()
    blender_io.build(model)
    blender_io.save_blend(PROJECT / "blender" / f"{model.file}.blend")
    blender_io.export_glb(glb)
    settings = glb.with_name(glb.name + ".import")
    settings.write_text(import_settings(model, existing_text(settings)), encoding="utf-8", newline="\n")
    wrapper = folder / f"{model.file}.tscn"
    wrapper.write_text(wrapper_scene(model, current_header(wrapper)), encoding="utf-8", newline="\n")
    pictures = blender_io.render_previews(model, previews) if previews else []
    return {"model": model.name, "triangles": model.triangles, "bounds": model.bounds,
            "pictures": [str(p) for p in pictures]}


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="build.py")
    parser.add_argument("assets", nargs="*")
    parser.add_argument("--previews", type=Path)
    parser.add_argument("--land", nargs="+", default=[], choices=[planet.value for planet in Planet])
    args = parser.parse_args(argv)
    if not args.assets and not args.land:
        parser.error("name some assets, or --land and some planets")
    code = run(args.assets, lambda name: importlib.import_module(f"models.{name}").variants(), check_model,
               lambda model: write(model, args.previews), lambda line: print(line, flush=True))
    for planet in args.land:
        print("BUILD " + json.dumps(write_land(planet)), flush=True)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
