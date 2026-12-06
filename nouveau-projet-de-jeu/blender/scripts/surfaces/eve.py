"""Ève, GDD figure 1: a lagoon ringed by its reef round the main island, and two small islands out in the ocean.

Every figure-1 number of Ève lives here. Shapes are signed distances in Godot (x, z), negative inside; heights are
Godot y, with the sea at 0. Bands of height blend with smoothsteps and are exactly level on the terraces, which
hold every pad's lot and margin. Nothing here needs Blender.
"""
from __future__ import annotations

import dataclasses
import math
from dataclasses import dataclass

from settlement_kit.heightfield import Grid
from settlement_kit.model import Planet
from settlement_kit.palette import Slot

from .layout import (PAD_MARGIN, PORT_LENGTH, PORT_WIDTH, SCATTER_CLEAR, Layout, Pad, Piece, Point, PortSite,
                     Resource, Spot, deposits, ground_height)
from .scatter import SOLID_SPAN, Rule, scatter, standing
from .shapes import ahead, bearing, frame, polygon, rectangle, smooth_union, smoothstep

SEA = 0.0
GRID = Grid(half=100.0, step=2.5, floor=-30.0, jitter=0.75, seed=5)
OCEAN_NEAR, OCEAN_FAR = -12.0, -20.0  # the seabed round the islands, and at the ground's edge
OCEAN_FROM = 60.0  # where the seabed starts to fall to OCEAN_FAR

# The main island: a rounded octagon about 64 x 56 at the waterline, its sand climbing to a level grass terrace.
MAIN_CENTRE = (-17.0, 5.0)
MAIN_HALF = (32.0, 28.5)
MAIN_CUTS = (18.0, 18.0, 12.0, 8.0)  # how far the NE, SE, SW and NW corners are cut along both axes
MAIN_ROUND = 8.0
TERRACE = 1.5
BEACH = 5.0
# The lagoon and the reef, off the main island's waterline. The reef's outer edge stands at 12 m, the near end of
# the spec's "about 8 to 14", and its wall and the small islands' slopes are steep, so the water below -6 between
# them is about two grid steps (5 m) wide; any narrower, and the ground's mesh bridges it with shallow triangles.
LAGOON = -1.2
TOE = 3.0  # the sand reaches the lagoon's floor this far off the waterline
REEF_TOP = -0.3
REEF_FROM, REEF_TO = 8.0, 12.0  # the reef's inner foot and its outer edge
REEF_WALL = 2.0  # its outer wall falls to the ocean's floor over this
# The hill, in the north-west corner.
HILL_AT = (-40.0, -14.0)
HILL_RADIUS = 9.0
HILL_TOP = 4.0

# The small islands: the spec's rounded pentagon, about 24 m across, with a level sand top, grown by the round pad of
# each of its two deposits. Those pads (4 m lots, their 5 m margins and the beach, 9.3 m apart on the graphite
# island, 6.6 m on the cobalt one) make each island about
# 27 m across at its narrowest and 31 to 34 m at its widest, its port aside; as squares they made it 26 by 31 to 34 m.
# Figure 1 puts them at (38, -42) and (38, 40); each stands 2 m further from the main island, as its deposits do, to
# leave room for the reef and the deep water.
GRAPHITE_AT, COBALT_AT = (39.5, -43.3), (39.5, 41.2)
SMALL_RADIUS = 11.0
SMALL_ROUND = 2.0
SMALL_TERRACE = 1.2
SMALL_BEACH = 2.5
SMALL_SLOPE = 2.0  # their seabed falls to the ocean's floor over this

# Figure 1's pads. The start house and some deposits stand up to 2 m away, so the islands keep deep water between.
RUNWAY_AT, RUNWAY_LOT = (-20.0, 0.0), (14.0, 8.0)
HOUSE_AT, HOUSE_LOT = (0.5, 10.8), (5.0, 5.0)  # figure 1: (2, 12)
DEPOSIT_LOT = (4.0, 4.0)
FOUND = {
    Resource.IRON: ((-38.0, 12.0), (-32.0, 18.0)),
    Resource.OIL: ((0.6, -10.6), (6.6, -5.7)),  # figure 1: (2, -12), (8, -7)
    Resource.GRAPHITE: ((36.4, -46.4), (42.4, -39.3)),  # figure 1: (35, -45), (41, -38)
    Resource.COBALT: ((36.5, 39.2), (41.0, 44.0)),  # figure 1: (35, 38), (41, 44)
}

# A port lot: its front half on ground just above the sea, its back half over a berth. Its two levels hold past the
# lot as far as the ground's mesh needs (PortSite.margin), so the mesh lies on them but for a cell each side of the
# quay; past that the ground meets the island's over PORT_BLEND. Each faces off its own shore, its ground clear of
# the pads' margins: one at the inner end of each pass, one on each small island.
PORT_GROUND = 0.5
PORT_BERTH = -1.75
PORT_QUAY = 0.5  # the ground drops from the front half to the berth within this of the lot's middle
PORT_BLEND = 0.5  # past its levels' margin, the ground round a port meets the island's over this
PORT_SHORE = 2.0  # the shore under a port reaches this far past the lot's sides, and past its front before the beach
NE_PORT = PortSite((15.8, -19.0), 90.0)
SE_PORT = PortSite((0.0, 30.5), 75.0)
GRAPHITE_PORT = PortSite((19.9, -47.0), 280.0)
COBALT_PORT = PortSite((24.5, 52.0), 260.0)
PORT_SITES = (NE_PORT, SE_PORT, GRAPHITE_PORT, COBALT_PORT)
# A pass: a channel from the berth of a port, through the reef toward a small island, out to the ocean.
PASS_WIDTH = 8.0
PASS_FLOOR = -2.5
PASS_DEEP = -6.5  # where a pass reaches the ocean

CLIMATE_SPAWNS = ((-20.0, -24.0), (-53.0, 0.0), (19.0, 7.0), (-20.0, 38.0), (51.0, -41.0), (51.0, 50.0))
SPAWN_SAND = (0.0, 0.7)  # each is snapped to where the beach, and the ground's mesh, are this high
SPAWN_REACH = 6.0
OPEN_EDGE = 6.0  # the open ground's interior is this far from its edge
# Degrees: an underwater face steeper than this is a drop-off, the reef's outer wall or a small island's side. It is
# painted as dark as the deep it falls to; pale, it reads through the sea as icicles hanging off the reef.
DROP_OFF = 45.0
# The jungle: round patches of dark green in the grass, where three waves crossing at about 60 degrees add up past
# JUNGLE_FROM. Two waves crossing square to X and Z would make square blocks. Each wave: the yaw it runs along, its
# length over 2 pi in metres, and its phase.
JUNGLE_WAVES = ((70.0, 3.4, 0.4), (355.0, 4.1, 1.9), (295.0, 3.1, 3.1))
JUNGLE_FROM = 1.3


def octagon(centre: Point, half: Point, cuts: tuple[float, float, float, float], rounding: float) -> tuple[Point, ...]:
    """The core that, rounded by `rounding`, spans `half` each way with its NE, SE, SW and NW corners cut."""
    hx, hz = half[0] - rounding, half[1] - rounding
    ne, se, sw, nw = (cut - rounding * (2.0 - math.sqrt(2.0)) for cut in cuts)
    corners = ((hx - ne, -hz), (hx, -hz + ne), (hx, hz - se), (hx - se, hz),
               (-hx + sw, hz), (-hx, hz - sw), (-hx, -hz + nw), (-hx + nw, -hz))
    return tuple((centre[0] + x, centre[1] + z) for x, z in corners)


def pentagon(centre: Point, radius: float, facing: float) -> tuple[Point, ...]:
    """A regular pentagon with the middle of one side toward the yaw `facing`."""
    return tuple(ahead(centre, facing + 36.0 + 72.0 * k, radius) for k in range(5))


def port_reach(site: PortSite) -> float:
    """How far past its lot a port's ground reaches: its levels' margin on the ground's grid, then the blend."""
    return site.margin(GRID.step) + PORT_BLEND


@dataclass(frozen=True)
class Island:
    """Land whose terrace is level at `level`, `beach` metres in from its waterline.

    The waterline is the core polygon grown by `rounding`, joined to every pad's lot and margin grown by the beach,
    so each pad lies whole on the terrace, and to the shore under each of its ports' front halves. On an island of
    round pads, each pad joins it as the disc round its lot and margin: a small island is mostly its pads, and their
    squares would square it.
    """
    core: tuple[Point, ...]
    rounding: float
    level: float
    beach: float
    lots: tuple[tuple[Point, Point], ...]  # (centre, size) of each pad
    ports: tuple[PortSite, ...]
    round_pads: bool = False

    @property
    def pads(self) -> tuple[Pad, ...]:
        return tuple(Pad(centre, size, self.level) for centre, size in self.lots)

    def shore(self, p: Point) -> float:
        """Signed distance to the waterline, negative on land."""
        d = polygon(p, self.core) - self.rounding
        for centre, size in self.lots:
            d = smooth_union(d, self._pad(p, centre, size) - self.beach, 4.0)
        for site in self.ports:
            d = smooth_union(d, self._apron(site, p), 4.0)
        return d

    def _pad(self, p: Point, centre: Point, size: Point) -> float:
        """Signed distance to a pad's lot and margin, or to the disc round them."""
        half = (size[0] / 2 + PAD_MARGIN, size[1] / 2 + PAD_MARGIN)
        return math.dist(p, centre) - math.hypot(*half) if self.round_pads else rectangle(p, centre, half)

    def _apron(self, site: PortSite, p: Point) -> float:
        """The shore under a port: its waterline across the lot's middle, its terrace past the lot and PORT_SHORE."""
        across, along = frame(p, site.centre, site.seaward)
        inland = PORT_LENGTH / 2 + PORT_SHORE + self.beach
        return rectangle((across, along), (0.0, -inland / 2), (PORT_WIDTH / 2 + PORT_SHORE, inland / 2))


MAIN = Island(octagon(MAIN_CENTRE, MAIN_HALF, MAIN_CUTS, MAIN_ROUND), MAIN_ROUND, TERRACE, BEACH,
              ((RUNWAY_AT, RUNWAY_LOT), (HOUSE_AT, HOUSE_LOT))
              + tuple((at, DEPOSIT_LOT) for at in FOUND[Resource.IRON] + FOUND[Resource.OIL]), (NE_PORT, SE_PORT))
GRAPHITE = Island(pentagon(GRAPHITE_AT, SMALL_RADIUS, bearing(GRAPHITE_AT, MAIN_CENTRE)), SMALL_ROUND,
                  SMALL_TERRACE, SMALL_BEACH, tuple((at, DEPOSIT_LOT) for at in FOUND[Resource.GRAPHITE]),
                  (GRAPHITE_PORT,), round_pads=True)
COBALT = Island(pentagon(COBALT_AT, SMALL_RADIUS, bearing(COBALT_AT, MAIN_CENTRE)), SMALL_ROUND,
                SMALL_TERRACE, SMALL_BEACH, tuple((at, DEPOSIT_LOT) for at in FOUND[Resource.COBALT]),
                (COBALT_PORT,), round_pads=True)
ISLANDS = (MAIN, GRAPHITE, COBALT)
PADS = tuple(pad for island in ISLANDS for pad in island.pads)


def _ocean(p: Point) -> float:
    return OCEAN_NEAR + (OCEAN_FAR - OCEAN_NEAR) * smoothstep(OCEAN_FROM, GRID.half, max(map(abs, p)))


def _hill(p: Point) -> float:
    return (HILL_TOP - TERRACE) * smoothstep(HILL_RADIUS, 0.0, math.dist(p, HILL_AT))


def _main(p: Point, floor: float) -> float:
    d = MAIN.shore(p)
    if d <= -BEACH:
        return TERRACE + _hill(p)
    return (TERRACE * smoothstep(0.0, -BEACH, d) + LAGOON * smoothstep(0.0, TOE, d)
            + (REEF_TOP - LAGOON) * smoothstep(REEF_FROM - 1.0, REEF_FROM + 1.0, d)
            + (floor - REEF_TOP) * smoothstep(REEF_TO - 1.0, REEF_TO - 1.0 + REEF_WALL, d) + _hill(p))


def _small(island: Island, p: Point, floor: float) -> float:
    d = island.shore(p)
    if d <= -island.beach:
        return island.level
    return island.level * smoothstep(0.0, -island.beach, d) + floor * smoothstep(0.0, SMALL_SLOPE, d)


def _seabed(p: Point) -> float:
    """The islands, the lagoon, the reef and the ocean, before the passes and ports reshape them."""
    floor = _ocean(p)
    return max(_main(p, floor), _small(GRAPHITE, p, floor), _small(COBALT, p, floor))


@dataclass(frozen=True)
class Pass:
    """A channel PASS_WIDTH wide and PASS_FLOOR deep, from the berth of a port out to the ocean."""
    start: Point
    end: Point

    def reach(self, p: Point) -> float:
        """How far p is from the channel's middle: round at the berth, cut square where the ocean is deep."""
        across, along = frame(p, self.start, bearing(self.start, self.end))
        if along > math.dist(self.start, self.end):
            return math.inf
        return math.dist(p, self.start) if along < 0.0 else abs(across)

    def carve(self, p: Point, y: float) -> float:
        reach = self.reach(p)
        if reach >= PASS_WIDTH / 2 + 1.0:
            return y
        floor = min(y, PASS_FLOOR)
        return floor + (y - floor) * smoothstep(PASS_WIDTH / 2 - 1.0, PASS_WIDTH / 2 + 1.0, reach)


def _pass_from(site: PortSite, island: Point) -> Pass:
    """The pass from where a port's ground ends past its berth, straight toward a small island until the seabed is
    below PASS_DEEP."""
    start = ahead(site.centre, site.seaward, PORT_LENGTH / 2 + port_reach(site))
    yaw = bearing(start, island)
    for k in range(1, round(math.dist(start, island) / 0.5)):
        if _seabed(ahead(start, yaw, k * 0.5)) < PASS_DEEP:
            return Pass(start, ahead(start, yaw, k * 0.5))
    raise ValueError(f"the pass from {site} meets no deep water before {island}")


PASSES = (_pass_from(NE_PORT, GRAPHITE_AT), _pass_from(SE_PORT, COBALT_AT))


def _port_ground(site: PortSite, p: Point, y: float) -> float:
    d = site.distance(p, site.margin(GRID.step))
    if d >= PORT_BLEND:
        return y
    along = frame(p, site.centre, site.seaward)[1]
    lot = PORT_GROUND + (PORT_BERTH - PORT_GROUND) * smoothstep(-PORT_QUAY, PORT_QUAY, along)
    if d <= 0.0:
        return lot
    return lot + (y - lot) * smoothstep(0.0, PORT_BLEND, d)


def height(x: float, z: float) -> float:
    p = (x, z)
    y = _seabed(p)
    for gap in PASSES:
        y = gap.carve(p, y)
    for site in PORT_SITES:
        y = _port_ground(site, p, y)
    return y


def _near_pass(p: Point, clear: float) -> bool:
    """Whether p is within `clear` of a pass's edge, round at both its ends."""
    return any(min(gap.reach(p), math.dist(p, gap.end)) <= PASS_WIDTH / 2 + clear for gap in PASSES)


def _on_reef(p: Point) -> bool:
    return REEF_FROM - 1.5 <= MAIN.shore(p) <= REEF_TO + REEF_WALL and not _near_pass(p, 0.0)


def _jungle(p: Point) -> bool:
    along = (frame(p, (0.0, 0.0), yaw)[1] / length + phase for yaw, length, phase in JUNGLE_WAVES)
    return sum(map(math.sin, along)) > JUNGLE_FROM


def _under_water(p: Point, y: float, slope: float) -> Slot:
    """The deep, and the drop-offs falling to it, are dark; the reef and the sand pale."""
    if y < -4.0 or slope > DROP_OFF:
        return Slot.DEEP_SEABED
    return Slot.REEF if _on_reef(p) else Slot.BEACH


def paint(p: Point, y: float, slope: float) -> Slot:
    if y < -0.2:
        return _under_water(p, y, slope)
    if y < 0.3:
        return Slot.WET_SAND
    if slope > 35.0:
        return Slot.BASALT
    if y < 1.25:
        return Slot.BEACH
    return Slot.JUNGLE if _jungle(p) else Slot.GRASS


def _open(p: Point) -> float:
    """Signed distance to the edge of the open level ground: the terraces less the hill, the lots and the ports."""
    terrace = min(island.shore(p) + island.beach for island in ISLANDS)
    taken = min([math.dist(p, HILL_AT) - HILL_RADIUS]
                + [rectangle(p, pad.centre, (pad.size[0] / 2, pad.size[1] / 2)) for pad in PADS]
                + [site.distance(p, port_reach(site)) for site in PORT_SITES])
    return max(terrace, -taken)


def open_ground(p: Point) -> bool:
    return _open(p) <= 0.0


def open_interior(p: Point) -> bool:
    return _open(p) <= -OPEN_EDGE


def _keep_off(p: Point) -> bool:
    return (any(pad.holds(p, SCATTER_CLEAR) for pad in PADS) or _near_pass(p, SCATTER_CLEAR)
            or any(site.holds(p, SCATTER_CLEAR) for site in PORT_SITES))


# The land before anything stands on it. Its mesh is the one LAYOUT's pieces stand on, so the scatter and the spots
# choose their places on it.
_LAND = Layout(planet=Planet.EVE, grid=GRID, sea_level=SEA, plain=None, play_bottom=-20.0, play_top=40.0,
               pads=PADS, pieces=(), spots=(), port_sites=PORT_SITES, height=height, paint=paint,
               open_ground=open_ground, open_interior=open_interior)


def _mesh(p: Point) -> float:
    return ground_height(_LAND, p)


def _coast(p: Point, inland: float) -> bool:
    """Whether p is on dry ground no further than `inland` past an island's beach."""
    return _mesh(p) >= 0.5 and max(-island.shore(p) - island.beach for island in ISLANDS) <= inland


def _by_the_runway(p: Point) -> bool:
    return rectangle(p, RUNWAY_AT, (RUNWAY_LOT[0] / 2, RUNWAY_LOT[1] / 2)) <= OPEN_EDGE


def _reef_top(p: Point) -> bool:
    """The reef down to 0.6 m under the sea. Its mesh rises to REEF_TOP and no higher, so all of it is under the sea."""
    return _on_reef(p) and _mesh(p) >= -0.6


def _rocky(p: Point) -> bool:
    return _coast(p, 2.0) or math.dist(p, HILL_AT) < HILL_RADIUS


CORAL_SPAN = 0.4  # the reef's top under a coral rises or falls at most this, so its whole head breaks the surface
# Each count leaves room: asked for 400, the rules before it at their counts, signs place 5, rocks 39, palms 53,
# corals, on the reef's narrow top, 20 and bushes 140.
RULES = (
    standing(Rule("neon_sign", "Sign", 2, 10.0, _by_the_runway, solid=True, scale=(1.0, 1.0), footprint=2.0,
                  facing=lambda p: bearing(p, RUNWAY_AT)), _mesh, span=SOLID_SPAN),
    standing(Rule("rock_eve", "Rock", 12, 6.0, _rocky, solid=True, scale=(0.7, 1.3), footprint=1.5),
             _mesh, span=SOLID_SPAN),
    standing(Rule("palm_eve", "Palm", 45, 5.0, lambda p: _coast(p, 6.0), solid=True, lean=10.0),
             _mesh, span=SOLID_SPAN),
    # Corals stand by the reef's outer wall, on purpose and where nobody walks: its top is under 3 m wide.
    standing(Rule("coral_eve", "Coral", 18, 4.0, _reef_top, solid=True, scale=(0.7, 1.3)),
             _mesh, span=CORAL_SPAN, off_drops=False),
    standing(Rule("bush_eve", "Bush", 50, 3.0, lambda p: _coast(p, 12.0), solid=False, scale=(0.7, 1.3)), _mesh),
)
PIECES = ((Piece("Runway", "runway_eve", RUNWAY_AT),) + deposits(FOUND)
          + scatter(RULES, _keep_off, open_interior, seed=5))


def _on_beach(p: Point) -> Point:
    """The nearest point to p, within SPAWN_REACH, where both the beach and the ground's mesh are just above the sea."""
    for k in range(round(SPAWN_REACH / 0.25) + 1):
        for yaw in range(0, 360, 5) if k else (0,):
            q = ahead(p, yaw, k * 0.25)
            q = round(q[0], 2), round(q[1], 2)
            if all(SPAWN_SAND[0] <= y <= SPAWN_SAND[1] for y in (height(*q), _mesh(q))):
                return q
    raise ValueError(f"no beach within {SPAWN_REACH} m of {p}")


SPOTS = ((Spot("StartHouse", HOUSE_AT, yaw=bearing(HOUSE_AT, RUNWAY_AT)),)
         + tuple(Spot(f"ClimateSpawn{k}", _on_beach(p), "ClimateSpawns") for k, p in enumerate(CLIMATE_SPAWNS, 1)))
LAYOUT = dataclasses.replace(_LAND, pieces=PIECES, spots=SPOTS)
