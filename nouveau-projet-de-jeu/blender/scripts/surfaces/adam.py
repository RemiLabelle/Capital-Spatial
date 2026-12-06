"""Adam, GDD figure 1: a sea of dunes round the reg and its landing plateau, the salar to the east, the phosphate
canyon to the south-west, the volcano on the north edge, and a crevasse round the play area.

Every figure-1 number of Adam lives here. Shapes are signed distances in Godot (x, z), negative inside; heights are
Godot y, with the plateau's top at 0. Each feature leaves the ground as it found it outside its reach and sets its
own level inside, so the reg, the plateau, the salar, the canyon's floor and every pad's lot and margin are exactly
level. Nothing here needs Blender.
"""
from __future__ import annotations

import dataclasses
import math
from dataclasses import dataclass
from typing import Optional

from settlement_kit.heightfield import Grid
from settlement_kit.model import Planet
from settlement_kit.palette import Slot

from .layout import (PAD_MARGIN, PLAY_HALF, SCATTER_CLEAR, Layout, Pad, Piece, Point, Resource, Spot, deposits,
                     ground_height)
from .scatter import SAMPLE, SOLID_SPAN, Rule, scatter, standing
from .shapes import bearing, course, ellipse, frame, rectangle, smooth_union, smoothstep

GRID = Grid(half=110.0, step=2.5, floor=-40.0, jitter=0.75, seed=6)

# The reg: a level plain of gravel and packed sand round the plateau, x -32 to 32 and z -2 to 46. Its corners are
# rounded, which keeps its north-east corner more than SALAR_RIM from the salar.
REG = -1.5
REG_CENTRE, REG_HALF, REG_ROUND = (0.0, 22.0), (32.0, 24.0), 14.0

# The landing plateau: a level top of rock, its sides dropping to the reg, with a ramp down on the west and on the
# south. Figure 1 puts it at (0, 15); it stands 1 m north, so its south side is down before the iron and oil
# deposits' margins.
TOP = 0.0
PLATEAU_CENTRE, PLATEAU_HALF = (0.0, 14.0), (15.0, 10.0)
SIDE = 1.0  # its sides, and its ramps' sides, drop to the reg over this

# Figure 1's pads on the plateau. The runway stands 2 m east of figure 1's (-5, 14), so its margin ends on the
# plateau's west edge.
RUNWAY_AT, RUNWAY_LOT = (-3.0, 14.0), (14.0, 8.0)
SUPPLY_AT, SUPPLY_LOT = (8.0, 14.0), (3.0, 3.0)

# The salar: a white ellipse of salt, level 1 m below the reg, its rim rising to the reg's level. Figure 1 puts it
# at (42, -10); it lies 0.5 m north, so its rim keeps more than SALAR_RIM from both the reg and the volcano's pad.
SALAR = -2.5
SALAR_CENTRE, SALAR_RADII = (42.0, -10.5), (16.0, 10.0)
SALAR_RIM = 5.0

# The phosphate canyon: a trench with a level floor and 5 m walls, opening on the crevasse in the west and curving
# through its deposits to its east end, where a sand ramp climbs east out of it to the reg's level, narrowing as it
# climbs. Figure 1 ends it at (-19, 52); it ends 1 m north, so its south wall stands its full 5 m before the
# crevasse.
CANYON_FLOOR = -6.5
CANYON_COURSE = ((-62.6, 31.0), (-58.0, 33.0), (-44.0, 39.0), (-32.0, 46.0), (-19.0, 51.0), (1.0, 50.0))
CANYON_HALF = 5.0  # half the floor's width
CANYON_RAMP_HALF = 3.0  # half the ramp's width at its top
CANYON_WALL = 2.0  # the walls rise to the rim over this
CANYON_RAMP_FROM = 4.0  # the ramp starts this far past the east end

# The volcano rises out of the dunes on the north edge; its pad is level ground at the reg's height.
VOLCANO_AT, VOLCANO_LOT = (10.0, -45.0), (30.0, 30.0)

DEPOSIT_LOT = (4.0, 4.0)
FOUND = {
    Resource.IRON: ((-10.0, 32.0), (-4.0, 36.0)),
    Resource.OIL: ((12.0, 32.0), (17.0, 36.0)),
    Resource.PHOSPHATE: ((-44.0, 39.0), (-32.0, 46.0)),
    Resource.LITHIUM: ((38.0, -12.0), (47.0, -7.0)),
}
DEPOSIT_LEVELS = {Resource.IRON: REG, Resource.OIL: REG, Resource.PHOSPHATE: CANYON_FLOOR, Resource.LITHIUM: SALAR}

# The edge: past the play area's edge the dunes end at a cliff into a crevasse 8 m wide and 25 m below the reg,
# whose far wall rises to more dunes. The volcano's pad and margin close the north between two crevasses.
EDGE = PLAY_HALF
CLIFF = 1.0  # the near cliff falls over this, inside the edge
CREVASSE_WIDTH = 8.0
CREVASSE_FLOOR = REG - 25.0
FAR_CLIFF = 2.0
END_WALL = 2.5  # each crevasse ends this far from the volcano's margin
# Past the ground's edge the land scene draws a plain of dunes to the horizon at PLAIN, about the far dunes' mid
# height; the far dunes flatten into it over PLAIN_FADE, so from high up no end of the dunes shows.
PLAIN = REG + 3.0
PLAIN_FADE = 15.0

# The dunes: crests running roughly east-west, 15 to 25 m apart, rising 1 m above the reg by the level ground and
# up to 4 m far from it, fading to the level ground's height over DUNE_FADE.
DUNE_FADE = 6.0
DUNE_GROW = 60.0  # how far from the level ground the crests reach 4 m
DUNE_SPACING = 18.75  # the mean distance between crests
SWING, SWING_LENGTH = 0.32, 30.0  # the spacing swings between about 15.6 and 23.4 m along the dunes' sea
STEEPNESS = 0.08  # how high a dune stands above its trough, per metre of spacing: under 20 degrees

CLIMATE_SPAWNS = ((-25.0, -21.0), (-35.0, 15.0), (31.0, 10.0), (5.0, 45.0))
OPEN_EDGE = 6.0  # the open ground's interior is this far from its edge


def _half(size: Point, grow: float = 0.0) -> Point:
    return size[0] / 2 + grow, size[1] / 2 + grow


def _out(p: Point) -> float:
    """How far out p is, on the square rings round the zone's centre the play area's edge is one of."""
    return max(map(abs, p))


PADS = ((Pad(RUNWAY_AT, RUNWAY_LOT, TOP), Pad(SUPPLY_AT, SUPPLY_LOT, TOP), Pad(VOLCANO_AT, VOLCANO_LOT, REG))
        + tuple(Pad(at, DEPOSIT_LOT, DEPOSIT_LEVELS[resource]) for resource, places in FOUND.items()
                for at in places))


def _reg(p: Point) -> float:
    return rectangle(p, REG_CENTRE, (REG_HALF[0] - REG_ROUND, REG_HALF[1] - REG_ROUND)) - REG_ROUND


def _salar(p: Point) -> float:
    """Signed distance to the level salt: the ellipse, joined to its deposits' lots and margins."""
    d = ellipse(p, SALAR_CENTRE, SALAR_RADII)
    for at in FOUND[Resource.LITHIUM]:
        d = smooth_union(d, rectangle(p, at, _half(DEPOSIT_LOT, PAD_MARGIN)), 4.0)
    return d


def _volcano(p: Point) -> float:
    return rectangle(p, VOLCANO_AT, _half(VOLCANO_LOT, PAD_MARGIN))


@dataclass(frozen=True)
class Ramp:
    """A ramp down from the plateau's edge at `start`, `length` long along the yaw, its top `width` wide."""
    start: Point
    yaw: float
    length: float
    width: float

    def ground(self, p: Point) -> Optional[float]:
        """The ramp's height at p, or None off it and its sides."""
        across, along = frame(p, self.start, self.yaw)
        if not 0.0 <= along <= self.length or abs(across) >= self.width / 2 + SIDE:
            return None
        surface = TOP + (REG - TOP) * along / self.length
        return REG + (surface - REG) * smoothstep(self.width / 2 + SIDE, self.width / 2, abs(across))

    def footprint(self, p: Point) -> float:
        across, along = frame(p, self.start, self.yaw)
        return rectangle((across, along), (0.0, self.length / 2), (self.width / 2 + SIDE, self.length / 2))


RAMPS = (Ramp((-15.0, 14.0), 270.0, 8.0, 6.0), Ramp((1.0, 24.0), 0.0, 5.0, 4.0))


def _top(p: Point) -> float:
    return rectangle(p, PLATEAU_CENTRE, PLATEAU_HALF)


def _plateau_footprint(p: Point) -> float:
    return min([_top(p) - SIDE] + [ramp.footprint(p) for ramp in RAMPS])


def _plateau(p: Point, y: float) -> float:
    d = _top(p)
    heights = [TOP if d <= 0.0 else REG + (TOP - REG) * smoothstep(SIDE, 0.0, d)] if d < SIDE else []
    heights += [h for h in (ramp.ground(p) for ramp in RAMPS) if h is not None]
    return max([y] + heights)


_COURSE_LENGTH = course(CANYON_COURSE[-1], CANYON_COURSE)[1]
_RAMP_FROM = course(CANYON_COURSE[-2], CANYON_COURSE)[1] + CANYON_RAMP_FROM


def _canyon(p: Point) -> tuple[float, float]:
    """Signed distance to the canyon's floor, its deposits' lots and margins widening it, and the floor's height
    there: level, then rising along the ramp to the reg."""
    d, along = course(p, CANYON_COURSE)
    rise = min(1.0, max(0.0, (along - _RAMP_FROM) / (_COURSE_LENGTH - _RAMP_FROM)))
    d -= CANYON_HALF + (CANYON_RAMP_HALF - CANYON_HALF) * rise
    for at in FOUND[Resource.PHOSPHATE]:
        d = smooth_union(d, rectangle(p, at, _half(DEPOSIT_LOT, PAD_MARGIN)), 4.0)
    return d, CANYON_FLOOR + (REG - CANYON_FLOOR) * rise


def _level_distance(p: Point, canyon: float) -> float:
    """Signed distance to the level ground the dunes fade to: the reg, the salar's rim, the canyon's rim and the
    volcano's pad."""
    return min(_reg(p), _salar(p) - SALAR_RIM, canyon - CANYON_WALL, _volcano(p))


def _dune_shape(p: Point) -> tuple[float, float]:
    """(wave, spacing): 0 in a trough to 1 on a crest, and the distance between crests there."""
    x, z = p
    s = z + 6.0 * math.sin(x / 26.0 + 0.4) + 2.0 * math.sin(x / 11.0 - 1.2)
    phase = s / DUNE_SPACING + SWING * math.sin(s / SWING_LENGTH)
    spacing = 1.0 / (1.0 / DUNE_SPACING + SWING / SWING_LENGTH * math.cos(s / SWING_LENGTH))
    return 0.5 - 0.5 * math.cos(2.0 * math.pi * phase), spacing


def _dunes(p: Point, d: float) -> float:
    """The dunes' height above the reg, d metres from the level ground."""
    if d <= 0.0:
        return 0.0
    wave, spacing = _dune_shape(p)
    crest = 1.0 + 3.0 * smoothstep(DUNE_FADE, DUNE_GROW, d)
    relief = min(crest, STEEPNESS * spacing)
    return smoothstep(0.0, DUNE_FADE, d) * (crest - relief + relief * wave)


def _salt(p: Point, y: float) -> float:
    d = _salar(p)
    if d >= SALAR_RIM:
        return y
    if d <= 0.0:
        return SALAR
    return SALAR + (y - SALAR) * smoothstep(0.0, SALAR_RIM, d)


def _carve(d: float, floor: float, y: float) -> float:
    if d >= CANYON_WALL:
        return y
    if d <= 0.0:
        return floor
    return floor + (y - floor) * smoothstep(0.0, CANYON_WALL, d)


def _volcano_flank(p: Point) -> float:
    """Signed distance to the stretch of the north edge the volcano's pad closes, from its margin outward."""
    west, east = VOLCANO_AT[0] - VOLCANO_LOT[0] / 2 - PAD_MARGIN, VOLCANO_AT[0] + VOLCANO_LOT[0] / 2 + PAD_MARGIN
    north = -GRID.half
    south = VOLCANO_AT[1] + VOLCANO_LOT[1] / 2 + PAD_MARGIN
    return rectangle(p, ((west + east) / 2, (north + south) / 2), ((east - west) / 2, (south - north) / 2))


def _crevasse(p: Point, y: float) -> float:
    m = _out(p)
    if m <= EDGE - CLIFF or m >= EDGE + CREVASSE_WIDTH + FAR_CLIFF:
        return y
    opening = smoothstep(0.0, END_WALL, _volcano_flank(p))
    if opening == 0.0:
        return y
    if m < EDGE:
        deep = CREVASSE_FLOOR + (y - CREVASSE_FLOOR) * smoothstep(EDGE, EDGE - CLIFF, m)
    elif m <= EDGE + CREVASSE_WIDTH:
        deep = CREVASSE_FLOOR
    else:
        deep = CREVASSE_FLOOR + (y - CREVASSE_FLOOR) * smoothstep(EDGE + CREVASSE_WIDTH,
                                                                    EDGE + CREVASSE_WIDTH + FAR_CLIFF, m)
    return y + (deep - y) * opening


def _flatten(p: Point, y: float) -> float:
    """The far dunes flatten into the plain over the last PLAIN_FADE metres before the ground's edge."""
    return y + (PLAIN - y) * smoothstep(GRID.half - PLAIN_FADE, GRID.half, _out(p))


def height(x: float, z: float) -> float:
    p = (x, z)
    canyon, floor = _canyon(p)
    y = REG + _dunes(p, _level_distance(p, canyon))
    y = _salt(p, y)
    y = _plateau(p, y)
    y = _carve(canyon, floor, y)
    return _flatten(p, _crevasse(p, y))


BAND = 1.25  # the canyon's walls are striped this high
BANDS = (Slot.BRICK, Slot.CREAM, Slot.DUNE)


def _in_the_crevasse(p: Point, y: float, slope: float) -> bool:
    """Below the canyon's floor, or steep by the play area's edge: the crevasse's walls and floor."""
    return y < CANYON_FLOOR - 0.5 or (_out(p) > EDGE - CLIFF - 1.5 and slope > 30.0)


def _plateau_side(p: Point) -> Slot:
    """Between the plateau's top and the reg: its ramps are the reg's SAND, its sides DARK_ROCK."""
    on_ramp = any(ramp.footprint(p) <= 0.0 for ramp in RAMPS) and _top(p) > 0.0
    return Slot.SAND if on_ramp else Slot.DARK_ROCK


def _out_of_the_canyon(p: Point, y: float) -> Slot:
    if ellipse(p, SALAR_CENTRE, SALAR_RADII) <= 0.0 and y <= SALAR + 0.25:  # not the pads' margins joined to it
        return Slot.SALT
    if _plateau_footprint(p) <= 0.5 and REG + 0.05 < y < TOP - 0.05:
        return _plateau_side(p)
    return Slot.SAND if _reg(p) <= 0.5 else Slot.DUNE


def paint(p: Point, y: float, slope: float) -> Slot:
    """The ground's colour. The plateau's sides are DARK_ROCK; its top, as its ramps, is the reg's packed SAND, so
    behind the runway the top reads as ground, not as a dark wall. The canyon's floor and its "sand ramp" are the
    dunes' ochre sand, DUNE."""
    if _in_the_crevasse(p, y, slope):
        return Slot.DARK_ROCK
    canyon = _canyon(p)[0]
    if canyon < CANYON_WALL + 1.0 and slope > 25.0 and y < REG:
        return BANDS[int((y - CANYON_FLOOR) // BAND) % len(BANDS)]
    if canyon <= 0.0:
        return Slot.DUNE
    return _out_of_the_canyon(p, y)


def _open(p: Point) -> float:
    """Signed distance to the edge of the open level ground: the reg, the plateau's top and the salar, less the
    plateau's sides and ramps, the canyon and the pads' lots."""
    reg = max(_reg(p), -_plateau_footprint(p), CANYON_WALL - _canyon(p)[0])
    level = min(reg, _top(p), _salar(p))
    taken = min(rectangle(p, pad.centre, _half(pad.size)) for pad in PADS)
    return max(level, -taken)


def open_ground(p: Point) -> bool:
    return _open(p) <= 0.0


def open_interior(p: Point) -> bool:
    return _open(p) <= -OPEN_EDGE


# The land before anything stands on it. Its mesh is the one LAYOUT's pieces stand on, so the scatter chooses their
# places on it.
_LAND = Layout(planet=Planet.ADAM, grid=GRID, sea_level=None, plain=PLAIN, play_bottom=-8.0, play_top=52.0,
               pads=PADS, pieces=(), spots=(), port_sites=(), height=height, paint=paint, open_ground=open_ground,
               open_interior=open_interior)


def _mesh(p: Point) -> float:
    return ground_height(_LAND, p)


def _keep_off(p: Point) -> bool:
    return (any(pad.holds(p, SCATTER_CLEAR) for pad in PADS)
            or any(ramp.footprint(p) <= SCATTER_CLEAR for ramp in RAMPS))


def _on_dunes(p: Point, inland: float) -> bool:
    """Whether p is on the dunes at least `inland` from the level ground, clear of the crevasse's cliff."""
    return _out(p) <= EDGE - CLIFF - 2.0 and _level_distance(p, _canyon(p)[0]) >= inland


def _by_the_plateau(p: Point) -> bool:
    return _top(p) <= SIDE + 5.0 and abs(_mesh(p) - REG) <= 1e-9  # the mesh's interpolation rounds the reg's level


TROUGHS_WITHIN = 44.0  # so both crests of a trough stand inside the play area
AT_THE_BOTTOM = 0.1  # a trough's bottom: this share of its depth, at most, above its lowest ground


def _in_a_trough(p: Point) -> bool:
    """Whether p is at the bottom of a trough whose crests, north and south of it, both stand clear of the fade.

    The bottom is found on the mesh, along the line north and south through p from crest to crest; the dunes' shape
    only says how far apart the crests stand."""
    spacing = _dune_shape(p)[1]
    if not (_out(p) <= TROUGHS_WITHIN and _on_dunes(p, 1.0)
            and all(_on_dunes((p[0], p[1] + side * spacing / 2), DUNE_FADE) for side in (-1, 1))):
        return False
    k = math.floor(spacing / 2 / SAMPLE)
    line = [_mesh((p[0], p[1] + j * SAMPLE)) for j in range(-k, k + 1)]
    low = min(line)
    return _mesh(p) - low <= AT_THE_BOTTOM * (max(line) - low)

# Each count leaves room: asked for 400, the rules before it at their counts, signs place 9, spires 33, rocks 119 and
# shrubs, in the few troughs between full crests, 16.
RULES = (
    standing(Rule("neon_sign", "Sign", 3, 10.0, _by_the_plateau, solid=True, scale=(1.0, 1.0), footprint=2.0,
                  facing=lambda p: bearing(p, RUNWAY_AT)), _mesh, span=SOLID_SPAN),
    standing(Rule("spire_adam", "Spire", 10, 12.0, lambda p: _on_dunes(p, 4.0), solid=True, scale=(0.8, 1.2),
                  lean=4.0, footprint=2.0), _mesh, span=SOLID_SPAN),
    standing(Rule("rock_adam", "Rock", 24, 6.0, lambda p: _on_dunes(p, 1.0), solid=True, scale=(0.7, 1.3),
                  footprint=1.5), _mesh, span=SOLID_SPAN),
    standing(Rule("dry_shrub_adam", "Shrub", 14, 4.0, _in_a_trough, solid=False, scale=(0.7, 1.3)), _mesh),
)
PIECES = ((Piece("Runway", "runway_adam", RUNWAY_AT), Piece("SupplyDrop", "supply_drop_adam", SUPPLY_AT),
           Piece("SaltFlat", "salt_flat_adam", SALAR_CENTRE), Piece("Volcano", "volcano_adam", VOLCANO_AT))
          + deposits(FOUND) + scatter(RULES, _keep_off, open_interior, seed=6))
SPOTS = tuple(Spot(f"ClimateSpawn{k}", p, "ClimateSpawns") for k, p in enumerate(CLIMATE_SPAWNS, 1))

LAYOUT = dataclasses.replace(_LAND, pieces=PIECES, spots=SPOTS)
