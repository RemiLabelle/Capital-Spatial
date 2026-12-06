"""Builds settlement assets from their scripts in models/, then the land scenes of planets from their layouts.

    blender -b --factory-startup --python blender/scripts/build.py -- house [storage ...] [--previews DIR]
        [--land eve adam]

For each variant it runs the design checks, then writes blender/<file>.blend, the .glb, its .import settings
(keeping what Godot wrote there, its uid above all) and the .tscn wrapper; an asset of Folder.NONE has no scene and
skips those three. An asset that names a resource also gets that resource's HUD icon,
assets/ui/resource_icons/<resource>.png, and its .import. With --previews it renders three pictures of each variant
into DIR. With --land it then writes each planet's assets/surface/<planet>_land.tscn,
keeping its header. It prints one JSON line per variant and per land scene and quits with 1 if a check fails.
"""
from __future__ import annotations

import importlib
import sys
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
PROJECT = SCRIPTS.parent.parent
sys.path.insert(0, str(SCRIPTS))

from settlement_kit import blender_io  # noqa: E402
from settlement_kit.building import arguments, outputs, run, run_lands  # noqa: E402
from settlement_kit.checks import check_model  # noqa: E402
from settlement_kit.godot_files import (asset_dir, current_header, existing_text, icon_import_settings,  # noqa: E402
                                        import_settings, wrapper_scene)
from settlement_kit.icon import icon_path  # noqa: E402
from settlement_kit.model import Model  # noqa: E402
from surfaces.land_scene import land_path, land_scene  # noqa: E402


def write_land(planet: str) -> dict:
    layout = importlib.import_module(f"surfaces.{planet}").LAYOUT
    path = land_path(PROJECT, layout.planet)
    path.write_text(land_scene(layout, current_header(path)), encoding="utf-8", newline="\n")
    return {"land": path.relative_to(PROJECT).as_posix(), "pieces": len(layout.pieces), "spots": len(layout.spots)}


def write_scene(model: Model, previews: Path | None) -> str:
    """The .glb, its .import settings and the .tscn wrapper, from the model built in Blender's scene."""
    folder = asset_dir(PROJECT, model)
    folder.mkdir(parents=True, exist_ok=True)
    glb = folder / f"{model.file}.glb"
    blender_io.export_glb(glb)
    settings = glb.with_name(glb.name + ".import")
    settings.write_text(import_settings(model, existing_text(settings)), encoding="utf-8", newline="\n")
    wrapper = folder / f"{model.file}.tscn"
    wrapper.write_text(wrapper_scene(model, current_header(wrapper)), encoding="utf-8", newline="\n")
    return str(glb)


def write_pictures(model: Model, previews: Path | None) -> list[str]:
    return [str(picture) for picture in blender_io.render_previews(model, previews)]


def write_icon(model: Model, previews: Path | None) -> str:
    """The HUD icon of the model's resource and its .import settings."""
    resource = model.asset.icon
    picture = blender_io.render_icon(model, icon_path(PROJECT, resource))
    settings = picture.with_name(picture.name + ".import")
    settings.write_text(icon_import_settings(resource, existing_text(settings)), encoding="utf-8", newline="\n")
    return str(picture)


WRITERS = {"scene": write_scene, "pictures": write_pictures, "icon": write_icon}


def write(model: Model, previews: Path | None) -> dict:
    blender_io.reset_scene()
    blender_io.build(model)
    blender_io.save_blend(PROJECT / "blender" / f"{model.file}.blend")
    written = {name: WRITERS[name](model, previews) for name in outputs(model, previews is not None)}
    return {"model": model.name, "triangles": model.triangles, "bounds": model.bounds, **written}


def say(line: str) -> None:
    print(line, flush=True)


def main(argv: list[str]) -> int:
    args = arguments(argv)
    code = run(args.assets, lambda name: importlib.import_module(f"models.{name}").variants(), check_model,
               lambda model: write(model, args.previews), say)
    run_lands(args.land, write_land, say)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
