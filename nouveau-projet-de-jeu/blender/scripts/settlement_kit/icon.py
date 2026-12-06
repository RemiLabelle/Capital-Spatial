"""How a material's HUD icon is framed and lit, and where it goes. Pure numbers; blender_io renders it.

An orthographic camera looks at the model from its front (-Y), its left and above. It is centred on the model's
outline in the picture and sees MARGIN times the outline's larger side, so every icon fills its square the same way,
whatever the model's size. The render is RENDER_SIZE square; the outline (outline.py) grows it by OUTLINE_RADIUS
pixels, then it is halved to ICON_SIZE.
"""
from __future__ import annotations

from pathlib import Path

from .model import Model
from .preview import View
from .shapes import Vec, cross, dot, length, scaled_vec, sub

ICON_VIEW: Vec = (-0.62, -1.0, 0.78)  # from the model toward the camera
RENDER_SIZE = 512
ICON_SIZE = RENDER_SIZE // 2
MARGIN = 1.18
OUTLINE_RADIUS = 8
OUTLINE_COLOUR = (0.08, 0.09, 0.11)
WORLD = ((0.55, 0.56, 0.60), 0.7)  # the ambient light: its colour, its strength
KEY = (2.2, (45.0, 0.0, -40.0))  # a sun: its energy, its rotation in degrees
RIM = (0.9, (60.0, 0.0, 150.0))
DISTANCE = 20.0  # from the camera to the point it looks at; an orthographic picture does not depend on it
ICON_FOLDER = "assets/ui/resource_icons"  # under the Godot project, one <resource>.png each


def _unit(v: Vec) -> Vec:
    return scaled_vec(v, 1 / length(v))


def _axes(forward: Vec) -> tuple[Vec, Vec]:
    """The picture's right and up for a camera looking along `forward`, up toward the sky."""
    right = _unit(cross(forward, (0.0, 0.0, 1.0)))
    return right, cross(right, forward)


def icon_view(model: Model) -> View:
    right, up = _axes(_unit(scaled_vec(ICON_VIEW, -1.0)))
    corners = [vert for part in model.parts for vert in part.verts]
    across = [dot(vert, right) for vert in corners]
    upward = [dot(vert, up) for vert in corners]
    middle = (min(across) + max(across)) / 2, (min(upward) + max(upward)) / 2
    target = tuple(r * middle[0] + u * middle[1] for r, u in zip(right, up))
    location = tuple(t + d for t, d in zip(target, scaled_vec(_unit(ICON_VIEW), DISTANCE)))
    side = max(max(across) - min(across), max(upward) - min(upward))
    return View(location, target, MARGIN * side)


def picture_point(view: View, point: Vec, size: int) -> tuple[float, float]:
    """Where a point lands in a square orthographic picture of `size` pixels, counted from its top-left corner."""
    right, up = _axes(_unit(sub(view.target, view.location)))
    offset = sub(point, view.target)
    return (0.5 + dot(offset, right) / view.ortho) * size, (0.5 - dot(offset, up) / view.ortho) * size


def icon_path(project: Path, resource: str) -> Path:
    return project / ICON_FOLDER / f"{resource}.png"
