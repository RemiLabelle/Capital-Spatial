"""Corail: a reef head of Ève, standing on the reef's top and breaking the sea's surface.

A low mound of reef rock, out of which grow four branching heads, two coral pink and two coral lilac: fans of
blunt five-sided branches, the longer ones forking halfway up. Ève's scatter stands corals on the reef's top, 0.2 to
0.6 m under the sea, at 0.7 to 1.3 times this size; the heads reach 0.95 m, so even the smallest coral on the
deepest reef top breaks the surface. The mound goes 0.3 m into the reef. One box, the mound's breadth up to the
heads' top, collides.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Box, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, apply, lathe, rotation

ASSET = AssetSpec("coral", Folder.SURFACE, lot=(2.0, 2.0), max_height=1.0, lowest=-0.3, budget=800,
                  markers=(), collision=Collision.BOXES)

MOUND = [(0.7, -0.3), (0.76, 0.0), (0.62, 0.16), (0.3, 0.27), (0.0, 0.3)]  # (radius, height) up its middle
MOUND_SQUASH = 0.95  # across Y
SIDES = 5
FORKS_FROM = 0.5  # branches at least this long fork
# A fork leaves its branch this share up it, this share as long and as thick, turned and leaning this many degrees
# further.
FORK_AT, FORK_LENGTH, FORK_RADIUS, FORK_TURN, FORK_LEAN = 0.55, 0.5, 0.8, 55.0, 25.0
# Each head: its slot, the (x, y) of its foot, the height of its foot, and its branches: heading (degrees from +X,
# counter-clockwise), lean from upright, length and radius.
HEADS = (
    (Slot.CORAL_PINK, (0.05, 0.05), 0.2, ((0.0, 8.0, 0.7, 0.11), (95.0, 30.0, 0.6, 0.095),
                                          (205.0, 32.0, 0.62, 0.095), (300.0, 26.0, 0.56, 0.09))),
    (Slot.CORAL_LILAC, (-0.42, -0.24), 0.1, ((150.0, 20.0, 0.62, 0.095), (235.0, 36.0, 0.52, 0.085),
                                            (60.0, 30.0, 0.45, 0.08))),
    (Slot.CORAL_PINK, (0.42, -0.3), 0.1, ((330.0, 24.0, 0.56, 0.09), (35.0, 36.0, 0.48, 0.08),
                                         (250.0, 18.0, 0.42, 0.08))),
    (Slot.CORAL_LILAC, (0.28, 0.42), 0.1, ((45.0, 20.0, 0.6, 0.095), (130.0, 38.0, 0.48, 0.08))),
)


def along(heading: float, lean: float, distance: float) -> Vec:
    """The point `distance` up a branch from its foot, as `branch` turns it."""
    return apply(rotation("z", heading), apply(rotation("y", lean), (0.0, 0.0, distance)))


def branch(name: str, foot: Vec, heading: float, lean: float, length: float, radius: float, slot: Slot) -> Part:
    """A blunt branch from `foot`, tapering to two thirds of its radius, leaning `lean` degrees toward `heading`."""
    profile = [(radius, 0.0), (radius * 0.66, length), (radius * 0.33, length + radius * 0.5)]
    return lathe(name, profile, SIDES, slot).turned("y", lean).turned("z", heading).moved(*foot)


def head(index: int, slot: Slot, at: tuple[float, float], foot: float, branches) -> list[Part]:
    parts = []
    for k, (heading, lean, length, radius) in enumerate(branches, start=1):
        name = f"Head{index}Branch{k}"
        root = (at[0], at[1], foot)
        parts.append(branch(name, root, heading, lean, length, radius, slot))
        if length >= FORKS_FROM:
            fork = tuple(r + d for r, d in zip(root, along(heading, lean, FORK_AT * length)))
            parts.append(branch(name + "Fork", fork, heading + FORK_TURN, lean + FORK_LEAN, FORK_LENGTH * length,
                                FORK_RADIUS * radius, slot))
    return parts


def coral() -> list[Part]:
    parts = [lathe("Mound", MOUND, 7, Slot.REEF).scaled(y=MOUND_SQUASH)]
    for index, (slot, at, foot, branches) in enumerate(HEADS, start=1):
        parts += head(index, slot, at, foot, branches)
    return parts


def solid(parts: list[Part]) -> Box:
    """The mound's breadth at the reef's top, from there up to the heads' top."""
    mound, top = parts[0], max(part.bounds[1][2] for part in parts)
    xs, ys, _ = zip(*(v for v in mound.verts if v[2] == 0.0))
    return Box.between((min(xs), min(ys), 0.0), (max(xs), max(ys), top))


def variants() -> list[Model]:
    parts = coral()
    return [Model(ASSET, Planet.EVE, tuple(parts), solids=(solid(parts),))]
