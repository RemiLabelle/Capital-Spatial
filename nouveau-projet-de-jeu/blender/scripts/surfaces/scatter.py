"""The props a layout places with a fixed seed: rule by rule, each piece apart from those placed before it.

Points are drawn uniformly over the play area from one random.Random(seed), so a rebuild places every prop in
the same spot. Nothing here needs Blender.
"""
from __future__ import annotations

import math
import random
from dataclasses import dataclass
from typing import Callable, Sequence

from .layout import PLAY_HALF, Piece, Point


@dataclass(frozen=True)
class Rule:
    asset: str
    prefix: str  # the pieces are named prefix1, prefix2, ...
    count: int
    spacing: float  # how near a piece of this rule may stand to any piece placed before it
    where: Callable[[Point], bool]
    solid: bool  # a solid piece stays off the interior of the open level ground
    scale: tuple[float, float] = (0.85, 1.15)
    lean: float = 0.0  # largest lean, degrees


def scatter(rules: Sequence[Rule], keep_off: Callable[[Point], bool], open_interior: Callable[[Point], bool],
            seed: int, tries: int = 20000) -> tuple[Piece, ...]:
    """The pieces of every rule under "Scenery"; raises if a rule can't place its count within `tries` draws."""
    rng = random.Random(seed)
    placed: list[Piece] = []

    def fits(rule: Rule, p: Point) -> bool:
        return (rule.where(p) and not keep_off(p) and not (rule.solid and open_interior(p))
                and all(math.dist(p, piece.at) >= rule.spacing for piece in placed))

    for rule in rules:
        k = 0
        for _ in range(tries):
            if k == rule.count:
                break
            p = (rng.uniform(-PLAY_HALF, PLAY_HALF), rng.uniform(-PLAY_HALF, PLAY_HALF))
            if fits(rule, p):
                k += 1
                placed.append(Piece(f"{rule.prefix}{k}", rule.asset, p, "Scenery", yaw=rng.uniform(0.0, 360.0),
                                    scale=rng.uniform(*rule.scale), lean=rng.uniform(0.0, rule.lean)))
        if k < rule.count:
            raise ValueError(f"{rule.prefix}: placed {k} of {rule.count}")
    return tuple(placed)
