"""The Godot side files of a model: where they go, its import settings and its documented wrapper scene."""
from __future__ import annotations

from pathlib import Path
from typing import Optional

from .model import Model


def asset_dir(project: Path, model: Model) -> Path:
    return project / "assets" / model.asset.folder.value / model.asset.name


def our_params(model: Model) -> dict[str, str]:
    """The import settings that differ from Godot's, as the drill's. The mesh and the palettes stay
    uncompressed (compression would blur the palette's 16 squares together); flat palette faces need no
    tangents, and automatic LODs would eat the small parts."""
    return {
        "nodes/root_name": f"\"{model.name}\"",
        "meshes/ensure_tangents": "false",
        "meshes/generate_lods": "false",
        "meshes/force_disable_compression": "true",
        "gltf/embedded_image_handling": "3",
    }


def _first_import(model: Model) -> str:
    return ("[remap]\n\nimporter=\"scene\"\nimporter_version=1\ntype=\"PackedScene\"\n\n"
            f"[deps]\n\nsource_file=\"{model.godot_path}.glb\"\n\n[params]\n\n")


def import_settings(model: Model, existing: Optional[str] = None) -> str:
    """The .import file with our settings set where Godot keeps them, and the missing ones added at the end.

    What Godot wrote there (its uid above all) is kept, so building twice, or after Godot's import, changes nothing.
    """
    wanted = our_params(model)
    lines = []
    for line in (existing or _first_import(model)).splitlines():
        key = line.split("=", 1)[0]
        lines.append(f"{key}={wanted.pop(key)}" if key in wanted else line)
    return "\n".join(lines).rstrip("\n") + "\n" + "".join(f"{key}={value}\n" for key, value in wanted.items())


def _quoted(text: str) -> str:
    return text.replace("\\", "\\\\").replace("\"", "\\\"")


def wrapper_scene(model: Model, header: Optional[str] = None) -> str:
    """The .tscn that instances the .glb and documents each marker in the editor.

    `header` is the wrapper's current first line, kept so that the uid Godot gave it does not change.
    """
    lines = [header or "[gd_scene format=3]", "",
             f"[ext_resource type=\"PackedScene\" path=\"{model.godot_path}.glb\" id=\"1_model\"]", "",
             f"[node name=\"{model.name}\" instance=ExtResource(\"1_model\")]"]
    if model.asset.group:
        lines += ["", f"[node name=\"Solid\" parent=\"{model.name}\" groups=[\"{model.asset.group}\"]]"]
    for marker in model.markers:
        lines += ["", f"[node name=\"{marker.name}\" parent=\"{model.name}\"]"]
        if marker.doc:
            lines.append(f"editor_description = \"{_quoted(marker.doc)}\"")
    return "\n".join(lines) + "\n"


def existing_text(path: Path) -> Optional[str]:
    return path.read_text(encoding="utf-8") if path.exists() else None


def current_header(path: Path) -> Optional[str]:
    if not path.exists():
        return None
    first = path.read_text(encoding="utf-8").splitlines()[:1]
    return first[0] if first and first[0].startswith("[gd_scene") else None
