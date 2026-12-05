"""Builds settlement assets from their scripts in models/.

    blender -b --factory-startup --python blender/scripts/build.py -- house [storage ...] [--previews DIR]

For each variant it runs the design checks, then writes blender/<file>.blend, the .glb, its .import settings
(keeping what Godot wrote there, its uid above all) and the .tscn wrapper. With --previews it renders three
pictures of each variant into DIR. It prints one JSON line per variant and quits with 1 if a check fails.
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
from settlement_kit.checks import check_model  # noqa: E402
from settlement_kit.godot_files import asset_dir, current_header, import_settings, wrapper_scene  # noqa: E402
from settlement_kit.model import Model  # noqa: E402


def write(model: Model, previews: Path | None) -> dict:
    folder = asset_dir(PROJECT, model)
    folder.mkdir(parents=True, exist_ok=True)
    glb = folder / f"{model.file}.glb"
    blender_io.reset_scene()
    blender_io.build(model)
    blender_io.save_blend(PROJECT / "blender" / f"{model.file}.blend")
    blender_io.export_glb(glb)
    settings = glb.with_name(glb.name + ".import")
    existing = settings.read_text(encoding="utf-8") if settings.exists() else None
    settings.write_text(import_settings(model, existing), encoding="utf-8", newline="\n")
    wrapper = folder / f"{model.file}.tscn"
    wrapper.write_text(wrapper_scene(model, current_header(wrapper)), encoding="utf-8", newline="\n")
    pictures = [str(p) for p in blender_io.render_previews(model, previews)] if previews else []
    return {"model": model.name, "triangles": model.triangles, "bounds": model.bounds, "pictures": pictures}


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="build.py")
    parser.add_argument("assets", nargs="+")
    parser.add_argument("--previews", type=Path)
    args = parser.parse_args(argv)
    failed = False
    for name in args.assets:
        for model in importlib.import_module(f"models.{name}").variants():
            problems = check_model(model)
            failed = failed or bool(problems)
            report = {"model": model.name, "problems": problems} if problems else write(model, args.previews)
            print("BUILD " + json.dumps(report), flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
