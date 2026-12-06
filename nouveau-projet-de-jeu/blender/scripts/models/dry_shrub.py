"""Buisson sec: a dry desert shrub of Adam, about 0.9 m high: a tangle of bare twigs, no leaves.

Seven stems lean out of a woody root knot, each forking twice at its tip into two thinner twigs that lean further out,
like a creosote bush that has lost its leaves. Each twig is a three-sided tapered rod, as thin as the kit allows. Adam's
scatter stands shrubs at the bottom of the dunes' troughs; the knot goes 0.15 m into the sand. Nothing collides: a
walker brushes through.
"""
from __future__ import annotations

from models.coral import along
from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, Vec, lathe

ASSET = AssetSpec("dry_shrub", Folder.SURFACE, lot=(1.5, 1.5), max_height=1.0, lowest=-0.15, budget=500,
                  markers=(), collision=Collision.NONE)

ROOT = ((0.1, -0.15), (0.11, 0.0), (0.07, 0.1))  # the knot's (radius, height) up its middle
ROOT_SIDES = 5
TWIG_SIDES = 3
TAPER = 0.6  # a twig's tip is this share of its foot's radius
# Each stem: heading (degrees from +X, counter-clockwise), lean from upright, length and radius. They leave the knot
# from its top.
STEMS = ((10.0, 30.0, 0.42, 0.05), (62.0, 40.0, 0.37, 0.047), (118.0, 26.0, 0.44, 0.05),
         (168.0, 42.0, 0.36, 0.047), (215.0, 32.0, 0.41, 0.049), (265.0, 38.0, 0.38, 0.048),
         (315.0, 28.0, 0.43, 0.05))
FORKS = 2  # each twig forks this many times, a pair of thinner twigs at its tip each time
FORK_TURNS = (-20.0, 34.0)  # how many degrees each twig of a pair turns from its parent's heading
# Each fork's twigs lean this much further than their parent, at these shares of its length and radius.
FORK_LEAN, FORK_LENGTH, FORK_RADIUS = 14.0, 0.72, 0.78


def twig(name: str, foot: Vec, heading: float, lean: float, length: float, radius: float) -> Part:
    """A rod from `foot`, tapering to TAPER of its radius, leaning `lean` degrees toward `heading`."""
    profile = [(radius, 0.0), (radius * TAPER, length)]
    return lathe(name, profile, TWIG_SIDES, Slot.DRY_PLANT).turned("y", lean).turned("z", heading).moved(*foot)


def branch(name: str, foot: Vec, heading: float, lean: float, length: float, radius: float, forks: int) -> list[Part]:
    """The twig and, `forks` deep, the pairs of twigs forking from its tip."""
    parts = [twig(name, foot, heading, lean, length, radius)]
    if forks:
        tip = tuple(f + d for f, d in zip(foot, along(heading, lean, length)))
        for k, turn in enumerate(FORK_TURNS, start=1):
            parts += branch(f"{name}Twig{k}", tip, heading + turn, lean + FORK_LEAN, FORK_LENGTH * length,
                            FORK_RADIUS * radius, forks - 1)
    return parts


def shrub() -> list[Part]:
    parts = [lathe("Root", ROOT, ROOT_SIDES, Slot.DRY_PLANT)]
    for k, (heading, lean, length, radius) in enumerate(STEMS, start=1):
        parts += branch(f"Stem{k}", (0.0, 0.0, ROOT[-1][1]), heading, lean, length, radius, FORKS)
    return parts


def variants() -> list[Model]:
    return [Model(ASSET, Planet.ADAM, tuple(shrub()))]
