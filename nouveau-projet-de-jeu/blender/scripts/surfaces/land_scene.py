"""A planet's land scene, assets/surface/<planet>_land.tscn: everything its layout decides, never edited by hand.

The ground, Ève's sea and water or Adam's plain, the play area, every piece standing on the ground's mesh and every
spot. Floats are written with 4 decimals, so writing twice gives the same text. Nothing here needs Blender.
"""
from __future__ import annotations

import math
from pathlib import Path
from typing import Optional

from settlement_kit.model import Folder, Planet
from settlement_kit.palette import PAINTS

from .layout import PLAY_HALF, Layout, Point, ground_height

SEA_SIZE = 1000.0
SEA_MATERIAL = f"res://assets/{Folder.SURFACE.value}/sea/sea_material.tres"


def land_path(project: Path, planet: Planet) -> Path:
    return project / "assets" / Folder.SURFACE.value / f"{planet.value}_land.tscn"


def _scene_of(asset: str) -> str:
    """The kit's wrapper scene of an asset file: its folder is the asset's name, without the planet."""
    folder = asset
    for planet in Planet:
        folder = folder.removesuffix(f"_{planet.value}")
    return f"res://assets/{Folder.SURFACE.value}/{folder}/{asset}.tscn"


def _number(value: float) -> str:
    return f"{round(value, 4) + 0.0:.4f}"  # + 0.0 turns -0.0 into 0.0


def _numbers(kind: str, values) -> str:
    return f"{kind}({', '.join(map(_number, values))})"


def _transform(origin: tuple[float, float, float], yaw: float = 0.0, lean: float = 0.0, scale: float = 1.0) -> str:
    """Basis(UP, yaw) * Basis(RIGHT, lean), scaled, at origin; Godot writes the basis row by row. Angles in degrees."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cl, sl = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    rows = ((c, s * sl, s * cl), (0.0, cl, -sl), (-s, c * sl, c * cl))
    return _numbers("Transform3D", [scale * v for row in rows for v in row] + list(origin))


def _on_ground(layout: Layout, p: Point) -> tuple[float, float, float]:
    return p[0], ground_height(layout, p), p[1]


class _Writer:
    """The scene's sections in order: ext_resources numbered as first used, sub_resources, then the nodes."""

    def __init__(self) -> None:
        self.ext: dict[str, str] = {}  # path -> id
        self.ext_lines: list[str] = []
        self.subs: list[str] = []
        self.nodes: list[str] = []
        self.groups: set[str] = set()

    def resource(self, kind: str, path: str) -> str:
        if path not in self.ext:
            self.ext[path] = f"{len(self.ext) + 1}_{Path(path).stem}"
            self.ext_lines.append(f"[ext_resource type=\"{kind}\" path=\"{path}\" id=\"{self.ext[path]}\"]")
        return f"ExtResource(\"{self.ext[path]}\")"

    def sub(self, kind: str, name: str, *properties: str) -> str:
        id_ = f"{kind}_{name}"
        self.subs.append("\n".join((f"[sub_resource type=\"{kind}\" id=\"{id_}\"]",) + properties))
        return f"SubResource(\"{id_}\")"

    def node(self, head: str, *properties: str) -> None:
        self.nodes.append("\n".join((f"[node {head}]",) + properties))

    def parent(self, group: str) -> str:
        """The parent attribute of a child of `group`, adding the group's Node3D the first time it is used."""
        if not group:
            return "parent=\".\""
        if group not in self.groups:
            self.groups.add(group)
            self.node(f"name=\"{group}\" type=\"Node3D\" parent=\".\"")
        return f"parent=\"{group}\""

    def area(self, name: str, low: tuple[float, float, float], high: tuple[float, float, float]) -> None:
        """An Area3D whose box spans low to high."""
        centre = tuple((a + b) / 2 for a, b in zip(low, high))
        box = self.sub("BoxShape3D", name.lower(), f"size = {_numbers('Vector3', (b - a for a, b in zip(low, high)))}")
        self.node(f"name=\"{name}\" type=\"Area3D\" parent=\".\"", f"transform = {_transform(centre)}")
        self.node(f"name=\"Shape\" type=\"CollisionShape3D\" parent=\"{name}\"", f"shape = {box}")

    def text(self, header: str) -> str:
        return "\n\n".join([header, "\n".join(self.ext_lines)] + self.subs + self.nodes) + "\n"


def _plain(w: _Writer, layout: Layout) -> None:
    """Four strips round the ground's square, from its edge out as far as the sea would reach, level with the edge and
    in the paint the layout gives the ground there."""
    half, far = layout.grid.half, SEA_SIZE / 2
    paint = PAINTS[layout.paint((half, 0.0), layout.plain, 0.0)]
    material = w.sub("StandardMaterial3D", "plain", f"albedo_color = {_numbers('Color', (*paint.colour, 1.0))}",
                     f"roughness = {_number(paint.roughness)}")
    w.node("name=\"Plain\" type=\"Node3D\" parent=\".\"")
    middle, width = (half + far) / 2, far - half
    strips = (("North", (0.0, -middle), (2 * far, width)), ("South", (0.0, middle), (2 * far, width)),
              ("West", (-middle, 0.0), (width, 2 * half)), ("East", (middle, 0.0), (width, 2 * half)))
    for name, (x, z), size in strips:
        mesh = w.sub("PlaneMesh", f"plain_{name.lower()}", f"size = {_numbers('Vector2', size)}")
        w.node(f"name=\"{name}\" type=\"MeshInstance3D\" parent=\"Plain\"",
               f"transform = {_transform((x, layout.plain, z))}", f"material_override = {material}", f"mesh = {mesh}")


def land_scene(layout: Layout, header: Optional[str] = None) -> str:
    """The land scene's text. `header` is the scene's current first line, kept so the uid Godot gave it stays."""
    planet = layout.planet
    w = _Writer()
    w.node(f"name=\"{planet.name.title()}Land\" type=\"Node3D\"")
    w.node(f"name=\"Ground\" parent=\".\" instance={w.resource('PackedScene', _scene_of(f'ground_{planet.value}'))}")
    if layout.sea_level is not None:
        plane = w.sub("PlaneMesh", "sea", f"size = {_numbers('Vector2', (SEA_SIZE, SEA_SIZE))}")
        w.node("name=\"Sea\" type=\"MeshInstance3D\" parent=\".\"",
               f"transform = {_transform((0.0, layout.sea_level, 0.0))}",
               f"material_override = {w.resource('Material', SEA_MATERIAL)}", f"mesh = {plane}")
        half = layout.grid.half
        w.area("Water", (-half, layout.grid.floor, -half), (half, layout.sea_level, half))
    if layout.plain is not None:
        _plain(w, layout)
    w.area("PlayArea", (-PLAY_HALF, layout.play_bottom, -PLAY_HALF), (PLAY_HALF, layout.play_top, PLAY_HALF))
    for piece in layout.pieces:
        parent, instance = w.parent(piece.parent), w.resource("PackedScene", _scene_of(piece.asset))
        resource = (f"metadata/resource = \"{piece.resource.value}\"",) if piece.resource else ()
        w.node(f"name=\"{piece.name}\" {parent} instance={instance}",
               f"transform = {_transform(_on_ground(layout, piece.at), piece.yaw, piece.lean, piece.scale)}",
               *resource)
    for spot in layout.spots:
        parent = w.parent(spot.parent)
        w.node(f"name=\"{spot.name}\" type=\"Marker3D\" {parent}",
               f"transform = {_transform(_on_ground(layout, spot.at), spot.yaw)}")
    return w.text(header or "[gd_scene format=3]")
