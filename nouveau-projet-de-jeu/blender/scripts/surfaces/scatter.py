"""The props a layout places with a fixed seed: rule by rule, each piece apart from those placed before it.

Points are drawn uniformly over the play area from one random.Random(seed), so a rebuild places every prop in
the same spot. Nothing here needs Blender.
"""
from __future__ import annotations

import dataclasses
import math
import random
from dataclasses import dataclass
from typing import Callable, Optional, Sequence

from .layout import PLAY_HALF, Piece, Point

SAMPLE = 0.25  # how far apart the ground is sampled under and round a piece
SOLID_SPAN = 0.6  # the most the ground under a solid piece's footprint rises or falls
DROP, DROP_REACH = 1.5, 3.0  # no ground within DROP_REACH of a piece standing off drops lies more than DROP below it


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
    footprint: float = 1.0  # the radius of the ground a piece stands on
    facing: Optional[Callable[[Point], float]] = None  # the yaw a piece at p turns its front to; None: any yaw


def disc(p: Point, radius: float) -> list[Point]:
    """Points every SAMPLE within `radius` of p, p included."""
    k = math.floor(radius / SAMPLE)
    return [(p[0] + i * SAMPLE, p[1] + j * SAMPLE) for i in range(-k, k + 1) for j in range(-k, k + 1)
            if (i * i + j * j) * SAMPLE * SAMPLE <= radius * radius]


def standing(rule: Rule, ground: Callable[[Point], float], span: Optional[float] = None,
             off_drops: bool = True) -> Rule:
    """The rule, its pieces standing only where the ground under their footprint rises or falls at most `span`, if
    one is given, and, off drops, where no ground within DROP_REACH lies more than DROP below theirs."""
    def stands(p: Point) -> bool:
        if span is not None:
            under = [ground(q) for q in disc(p, rule.footprint)]
            if max(under) - min(under) > span:
                return False
        y = ground(p)
        return not off_drops or all(y - ground(q) <= DROP for q in disc(p, DROP_REACH))

    return dataclasses.replace(rule, where=lambda p: rule.where(p) and stands(p))


def scatter(rules: Sequence[Rule], keep_off: Callable[[Point], bool], open_interior: Callable[[Point], bool],
            seed: int, tries: int = 20000) -> tuple[Piece, ...]:
    """The pieces of every rule under "Scenery"; raises if a rule can't place its count within `tries` draws."""
    rng = random.Random(seed)
    placed: list[Piece] = []

    def fits(rule: Rule, p: Point) -> bool:
        """Asks the rule's `where` last: standing on the ground samples it all round p."""
        return (not keep_off(p) and not (rule.solid and open_interior(p))
                and all(math.dist(p, piece.at) >= rule.spacing for piece in placed) and rule.where(p))

    for rule in rules:
        _place(rule, fits, rng, placed, tries)
    return tuple(placed)


def _place(rule: Rule, fits: Callable[[Rule, Point], bool], rng: random.Random, placed: list[Piece],
           tries: int) -> None:
    """Adds the rule's pieces to `placed`, one where each drawn point fits, until its count; raises if `tries` draws
    are not enough."""
    k = 0
    for _ in range(tries):
        if k == rule.count:
            break
        p = (rng.uniform(-PLAY_HALF, PLAY_HALF), rng.uniform(-PLAY_HALF, PLAY_HALF))
        if fits(rule, p):
            k += 1
            placed.append(_piece(rule, k, p, rng))
    if k < rule.count:
        raise ValueError(f"{rule.prefix}: placed {k} of {rule.count}")


def _piece(rule: Rule, k: int, p: Point, rng: random.Random) -> Piece:
    """The rule's k-th piece, at p, turned, grown and leant by the next draws."""
    yaw = rng.uniform(0.0, 360.0)  # drawn even when the rule faces its pieces, so no other piece moves
    return Piece(f"{rule.prefix}{k}", rule.asset, p, "Scenery", yaw=rule.facing(p) if rule.facing else yaw,
                 scale=rng.uniform(*rule.scale), lean=rng.uniform(0.0, rule.lean))
