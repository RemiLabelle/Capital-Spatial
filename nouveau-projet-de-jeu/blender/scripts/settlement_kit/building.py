"""The build's rule: check each variant, write only the sound ones, report each, fail if any had a problem. Then
write and report each land scene. And its command line."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Callable, Iterable

from .model import Folder, Model, Planet


def arguments(argv: list[str]) -> argparse.Namespace:
    """The assets to build, the folder for their previews or None, and the planets whose land scenes to write."""
    parser = argparse.ArgumentParser(prog="build.py")
    parser.add_argument("assets", nargs="*")
    parser.add_argument("--previews", type=Path)
    parser.add_argument("--land", nargs="+", default=[], choices=[planet.value for planet in Planet])
    args = parser.parse_args(argv)
    if not args.assets and not args.land:
        parser.error("name some assets, or --land and some planets")
    return args


def outputs(model: Model, previews: bool) -> list[str]:
    """What the build writes after a model's .blend, in order: its scene (.glb, .import, .tscn) unless it has none,
    the previews when asked, then its icon when it names a resource. The scene is exported before the previews add
    their stage to Blender's scene; the icon, which starts a scene of its own, comes last."""
    wanted = {"scene": model.asset.folder is not Folder.NONE, "pictures": previews, "icon": bool(model.asset.icon)}
    return [name for name, yes in wanted.items() if yes]


def run(names: Iterable[str], variants_of: Callable[[str], list[Model]], check: Callable[[Model], list[str]],
        write: Callable[[Model], dict], say: Callable[[str], None]) -> int:
    failed = False
    for name in names:
        for model in variants_of(name):
            problems = check(model)
            failed = failed or bool(problems)
            say("BUILD " + json.dumps({"model": model.name, "problems": problems} if problems else write(model)))
    return 1 if failed else 0


def run_lands(planets: Iterable[str], write_land: Callable[[str], dict], say: Callable[[str], None]) -> None:
    for planet in planets:
        say("BUILD " + json.dumps(write_land(planet)))
