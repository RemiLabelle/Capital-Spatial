"""Adam's layout keeps the promises of GDD figure 1 and of the planet-surfaces spec.

The figure-1 numbers are written here again on purpose, so the layout is checked against the spec, not itself.
"""
import math
import unittest

from settlement_kit.model import Planet
from settlement_kit.palette import Slot
from surfaces import adam
from surfaces.adam import LAYOUT
from surfaces.layout import PAD_MARGIN, PLAY_HALF, RESOURCES, SCATTER_CLEAR, ground_height
from tests.layout_promises import LayoutPromises, heading, kind, named, over, scenery, segment_distance, steps

TOP, REG, SALAR, CANYON_FLOOR = 0.0, -1.5, -2.5, -6.5
PLATEAU_CENTRE, PLATEAU_SIZE = (0.0, 15.0), (30.0, 20.0)
PLATEAU_INNER = (PLATEAU_SIZE[0] - 4.0, PLATEAU_SIZE[1] - 4.0)  # clear of the 2 m a figure-1 place may move
RAMP_SIDES = ("west", "south")
SALAR_SIZE = (32.0, 20.0)
CANYON_COURSE = ((-58.0, 33.0), (-44.0, 39.0), (-32.0, 46.0), (-19.0, 52.0))  # through its phosphate deposits
VOLCANO_AT, VOLCANO_LOT = (10.0, -45.0), (30.0, 30.0)
# The north edge the volcano closes: its lot, its margin, and a grid step for the crevasse's end walls.
VOLCANO_STRETCH = VOLCANO_LOT[0] / 2 + PAD_MARGIN + 2.5
FIGURE_1_DEPOSITS = {
    "Iron1": (-10.0, 32.0), "Iron2": (-4.0, 36.0), "Oil1": (12.0, 32.0), "Oil2": (17.0, 36.0),
    "Phosphate1": (-44.0, 39.0), "Phosphate2": (-32.0, 46.0), "Lithium1": (38.0, -12.0), "Lithium2": (47.0, -7.0),
}
DEPOSIT_LEVELS = {"Iron": REG, "Oil": REG, "Phosphate": CANYON_FLOOR, "Lithium": SALAR}
FIGURE_1_SPAWNS = ((-25.0, -21.0), (-35.0, 15.0), (31.0, 10.0), (5.0, 45.0))
SCATTER = {"Rock": "rock_adam", "Spire": "spire_adam", "Shrub": "dry_shrub_adam", "Sign": "neon_sign"}
# The solid props, and the most the mesh under each one's footprint rises or falls: a sign's 4 m stand off the
# plateau's side.
SOLID = {"rock_adam": 0.6, "spire_adam": 0.6, "neon_sign": 0.6}
# The radius round a solid prop its ground is sampled over: half the sign's 4 m, the spire's 4 m and the rock's 3 m
# lot.
FOOTPRINT = {"Rock": 1.5, "Spire": 2.0, "Sign": 2.0}
GENTLE = 20.0  # degrees
AT_THE_BOTTOM = 0.1  # a shrub stands within this share of its trough's depth above the trough's lowest ground


def height(p):
    return LAYOUT.height(*p)


def mesh(p):
    return ground_height(LAYOUT, p)


def rectangle_distance(p, centre, size):
    dx, dz = abs(p[0] - centre[0]) - size[0] / 2, abs(p[1] - centre[1]) - size[1] / 2
    return math.hypot(max(dx, 0.0), max(dz, 0.0)) + min(max(dx, dz), 0.0)


def course_distance(p):
    return min(segment_distance(p, a, b) for a, b in zip(CANYON_COURSE, CANYON_COURSE[1:]))


def on_the_course(across, step):
    """Points every `step` along the canyon's course, and `across` metres to each side of it."""
    points = []
    for a, b in zip(CANYON_COURSE, CANYON_COURSE[1:]):
        length = math.dist(a, b)
        ux, uz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
        for t in steps(0.0, length, step):
            for c in steps(-across, across, step) if across else (0.0,):
                points.append((a[0] + ux * t - uz * c, a[1] + uz * t + ux * c))
    return points


def edge(p):
    """How far out p is, on the square rings round the zone's centre the play area's edge is one of."""
    return max(map(abs, p))


def on_the_ring(m, step):
    """Points every `step` round the square ring at `edge` m."""
    along = steps(-m, m, step)
    return [(a, s * m) for a in along for s in (-1, 1)] + [(s * m, a) for a in along for s in (-1, 1)]


def by_the_volcano(p):
    """Whether p is on the stretch of the north edge where the volcano's flank closes the map."""
    return p[1] < 0.0 and abs(p[0] - VOLCANO_AT[0]) <= VOLCANO_STRETCH


def slope(p, step=0.5):
    """The slope in degrees of the height function at p, by finite differences."""
    y = height(p)
    dx = (height((p[0] + step, p[1])) - y) / step
    dz = (height((p[0], p[1] + step)) - y) / step
    return math.degrees(math.atan(math.hypot(dx, dz)))


def walkable(line):
    """Whether every 0.5 m step along a line of points 0.5 m apart climbs or falls at under 20 degrees."""
    ys = [height(p) for p in line]
    return all(math.degrees(math.atan(abs(b - a) / 0.5)) < GENTLE for a, b in zip(ys, ys[1:]))


def halfway(line, low, high):
    """The point of a line whose height is nearest halfway between low and high."""
    return min(line, key=lambda p: abs(height(p) - (low + high) / 2))


def down_the_plateau():
    """For each side, lines of points 0.5 m apart from the plateau's inner top down to the reg, every 1 m along the
    side: 14 m out on the west and east, 7 m on the north and 12 m on the south."""
    west, east = PLATEAU_CENTRE[0] - PLATEAU_INNER[0] / 2, PLATEAU_CENTRE[0] + PLATEAU_INNER[0] / 2
    north, south = PLATEAU_CENTRE[1] - PLATEAU_INNER[1] / 2, PLATEAU_CENTRE[1] + PLATEAU_INNER[1] / 2
    across_z, across_x = steps(north, south, 1.0), steps(west, east, 1.0)
    return {
        "west": [[(west - k * 0.5, z) for k in range(29)] for z in across_z],
        "south": [[(x, south + k * 0.5) for k in range(25)] for x in across_x],
        "east": [[(east + k * 0.5, z) for k in range(29)] for z in across_z],
        "north": [[(x, north - k * 0.5) for k in range(15)] for x in across_x],
    }


def walks_out_of_the_canyon():
    """Straight walks of 25 m from figure 1's east end of the canyon, within 30 degrees of east, that climb under 20
    degrees to the reg."""
    end = CANYON_COURSE[-1]
    walks = [[(end[0] + k * 0.5 * heading(yaw)[0], end[1] + k * 0.5 * heading(yaw)[1]) for k in range(51)]
             for yaw in range(60, 121)]
    return [walk for walk in walks if walkable(walk) and height(walk[-1]) >= REG]


def in_the_salar(p, centre, shrink=0.0):
    rx, rz = SALAR_SIZE[0] / 2 - shrink, SALAR_SIZE[1] / 2 - shrink
    return ((p[0] - centre[0]) / rx) ** 2 + ((p[1] - centre[1]) / rz) ** 2 <= 1.0


def trough_round(p):
    """On the mesh, along the line north and south through p: the highest ground within 15 m on each side (its
    crests), and the lowest ground between them (its bottom)."""
    x, z = p
    sides = [[mesh(q) for q in [(x, z + side * k) for k in steps(0.0, 15.0, 0.25)] if edge(q) <= 58.0]
             for side in (-1, 1)]  # each from p out
    crests = [max(ys) for ys in sides]
    return crests, min(min(ys[:ys.index(crest) + 1]) for ys, crest in zip(sides, crests))


def rule(prefix):
    return next(found for found in adam.RULES if found.prefix == prefix)


class AdamLayoutTest(LayoutPromises, unittest.TestCase):
    LAYOUT = LAYOUT
    PADS = 11
    SCATTER = SCATTER
    SOLID = SOLID
    FOOTPRINT = FOOTPRINT
    BY_DROPS = set()
    SIGNS = 3

    def test_the_layout_is_adam_s(self):
        self.assertEqual((LAYOUT.planet, LAYOUT.sea_level, LAYOUT.play_bottom, LAYOUT.play_top),
                         (Planet.ADAM, None, -8.0, 52.0))
        grid = LAYOUT.grid
        self.assertEqual((grid.half, grid.step, grid.floor, grid.jitter), (110.0, 2.5, -40.0, 0.75))
        self.assertEqual(LAYOUT.port_sites, ())

    def test_the_runway_lies_on_the_plateau_facing_south(self):
        runway = named(LAYOUT, "Runway")
        self.assertEqual((runway.asset, runway.parent), ("runway_adam", ""))
        self.assert_on_its_pad(runway, (-5.0, 14.0), (14.0, 8.0), TOP)
        self.assertAlmostEqual(heading(runway.yaw)[1], 1.0, places=9, msg="its front faces south, along X")

    def test_the_supply_drop_stands_on_the_plateau(self):
        drop = named(LAYOUT, "SupplyDrop")
        self.assertEqual((drop.asset, drop.parent), ("supply_drop_adam", ""))
        self.assert_on_its_pad(drop, (8.0, 14.0), (3.0, 3.0), TOP)

    def test_the_salt_flat_lies_at_the_salar_s_centre(self):
        flat = named(LAYOUT, "SaltFlat")
        self.assertEqual((flat.asset, flat.parent), ("salt_flat_adam", ""))
        self.assertLessEqual(math.dist(flat.at, (42.0, -10.0)), 2.0)
        self.assertEqual(flat.yaw % 180.0, 0.0, "its 32 m lie along X, as the salar's")

    def test_the_volcano_stands_north(self):
        volcano = named(LAYOUT, "Volcano")
        self.assertEqual((volcano.asset, volcano.parent), ("volcano_adam", ""))
        self.assert_on_its_pad(volcano, VOLCANO_AT, VOLCANO_LOT, REG)
        self.assertAlmostEqual(heading(volcano.yaw)[1], 1.0, places=9, msg="its lava faces south, to the player")

    def test_the_deposits_are_the_gdd_s(self):
        found = [piece for piece in LAYOUT.pieces if piece.parent == "Deposits"]
        self.assertEqual([piece.name for piece in found], list(FIGURE_1_DEPOSITS))
        self.assertEqual({piece.resource for piece in found}, RESOURCES[Planet.ADAM])
        for piece in found:
            with self.subTest(deposit=piece.name):
                self.assertEqual(piece.asset, piece.resource.asset)
                self.assert_on_its_pad(piece, FIGURE_1_DEPOSITS[piece.name], (4.0, 4.0), DEPOSIT_LEVELS[kind(piece)])

    def test_the_crevasse_drops_below_the_play_area(self):
        """From 61 to 67 m out, past the play area's edge at 60, the ground is below the play area's bottom, on
        the height function and on the ground's mesh, except where the volcano closes the north.

        The volcano's pad is level over its margin out to z = -65, inside this band, and the spec's Edge row has
        "the volcano's flank closes the north between crevasses". So the north edge from x -12.5 to 32.5 is left
        out here, and test_the_volcano_closes_the_north_between_crevasses checks it instead."""
        band = [p for p in over((0.0, 0.0), (0.0, 0.0), 67.0, 0.5) if 61.0 <= edge(p) and not by_the_volcano(p)]
        self.assertGreater(len(band), 5000)
        for name, ground in (("height", height), ("mesh", mesh)):
            with self.subTest(ground=name):
                above = [(p, ground(p)) for p in band if ground(p) >= LAYOUT.play_bottom]
                self.assertEqual(above[:3], [])

    def test_the_crevasse_is_about_8_m_wide_and_25_m_deep(self):
        band = [p for p in over((0.0, 0.0), (0.0, 0.0), 68.0, 0.5) if 60.0 <= edge(p) and not by_the_volcano(p)]
        self.assertEqual([(p, height(p)) for p in band if height(p) >= -25.0][:3], [])
        near, far = on_the_ring(58.0, 1.0), on_the_ring(71.0, 1.0)
        self.assertEqual([(p, height(p)) for p in near if height(p) < LAYOUT.play_bottom][:3], [], "still the play area")
        self.assertEqual([(p, height(p)) for p in far if height(p) < REG][:3], [], "dunes past its far wall")

    def test_the_crevasse_s_cliffs_fall_across_their_widths(self):
        """The near cliff falls over the last metre inside the play area's edge, the far one rises over 2 m past the
        floor's 8 m: half way across each, the ground is half way down, not at a step's top or foot."""
        for p in ((59.5, 30.0), (30.0, 59.5), (69.0, 30.0), (30.0, 69.0)):
            with self.subTest(p=p):
                self.assertTrue(-20.0 < height(p) < -6.0, height(p))

    def test_the_dunes_a_prop_may_stand_on_stop_2_m_before_the_cliff(self):
        """The near cliff falls over the last metre inside the play area's edge; the dunes a spire or a rock may
        stand on end 2 m before it, 57 m out, however far from the level ground."""
        end = PLAY_HALF - 1.0 - 2.0
        for z in (-20.0, 0.0, 20.0):
            with self.subTest(z=z):
                self.assertTrue(adam._on_dunes((-end, z), 4.0))
                self.assertFalse(adam._on_dunes((-end - 0.25, z), 1.0))

    def test_the_volcano_closes_the_north_between_crevasses(self):
        flank = [(x, -62.0) for x in steps(VOLCANO_AT[0] - VOLCANO_LOT[0] / 2, VOLCANO_AT[0] + VOLCANO_LOT[0] / 2, 1.0)]
        self.assertEqual([(p, height(p)) for p in flank if height(p) != REG][:3], [])
        for x in (VOLCANO_AT[0] - VOLCANO_STRETCH - 2.0, VOLCANO_AT[0] + VOLCANO_STRETCH + 2.0):
            with self.subTest(x=x):
                self.assertLess(height((x, -64.0)), -25.0)
                self.assertLess(mesh((x, -64.0)), LAYOUT.play_bottom)

    def test_the_far_side_rises_again(self):
        ring = on_the_ring(80.0, 1.0)
        for name, ground in (("height", height), ("mesh", mesh)):
            with self.subTest(ground=name):
                self.assertEqual([(p, ground(p)) for p in ring if ground(p) <= -2.0][:3], [])

    def test_the_far_dunes_flatten_into_the_plain_past_the_ground_s_edge(self):
        """The plain the land scene draws to the horizon meets the ground's edge level, so no end of the dunes shows
        from high up; the dunes beyond the crevasse still roll."""
        self.assertIsNotNone(LAYOUT.plain)
        self.assertTrue(-1.5 < LAYOUT.plain < 2.5, "about the far dunes' mid-height")
        edge = on_the_ring(LAYOUT.grid.half, 2.5)
        for name, ground in (("height", height), ("mesh", mesh)):
            with self.subTest(ground=name):
                self.assertEqual([(p, ground(p)) for p in edge if abs(ground(p) - LAYOUT.plain) > 1e-9][:3], [])
        rolling = [height(p) for p in on_the_ring(85.0, 1.0)]
        self.assertGreater(max(rolling) - min(rolling), 1.0)

    def test_the_salar_and_canyon_floor_are_level(self):
        centre = named(LAYOUT, "SaltFlat").at
        salar = [p for p in over(centre, SALAR_SIZE, 0.0, 0.5) if in_the_salar(p, centre)]
        self.assertGreater(len(salar), 1900)
        self.assertEqual([(p, height(p)) for p in salar if height(p) != SALAR][:3], [])
        floor = [p for p in on_the_course(3.0, 0.5) if edge(p) <= 58.0]
        self.assertGreater(len(floor), 1000)
        self.assertEqual([(p, height(p)) for p in floor if height(p) != CANYON_FLOOR][:3], [])

    def test_the_salar_and_canyon_floor_are_level_on_the_mesh(self):
        centre = named(LAYOUT, "SaltFlat").at
        salar = [p for p in over(centre, SALAR_SIZE, 0.0, 0.5) if in_the_salar(p, centre, shrink=4.0)]
        floor = [p for p in on_the_course(0.0, 0.5) if edge(p) <= 57.0]
        for name, points, level in (("salar", salar, SALAR), ("canyon", floor, CANYON_FLOOR)):
            with self.subTest(ground=name):
                self.assertGreater(len(points), 80)
                self.assertEqual([(p, mesh(p)) for p in points if abs(mesh(p) - level) > 1e-9][:3], [])

    def test_the_plateau_stands_1_5_m_over_the_reg_with_ramps_south_and_west(self):
        self.assertEqual([p for p in over(PLATEAU_CENTRE, PLATEAU_INNER, 0.0, 1.0) if height(p) != TOP][:3], [])
        for side, lines in down_the_plateau().items():
            with self.subTest(side=side):
                self.assertTrue(all(height(line[-1]) == REG for line in lines), "down to the reg")
                ramps = [line for line in lines if walkable(line)]
                if side in RAMP_SIDES:
                    self.assertGreaterEqual(len(ramps), 3, "a ramp at least 3 m wide")
                else:
                    self.assertEqual(ramps, [], "a side dropping to the reg")

    def test_a_ramp_s_sides_slope_down_to_the_reg(self):
        """Across the middle of each ramp (the west one 6 m wide, the south one 4 m), from its axis out past its side,
        the ground falls to the reg over about a metre, never in a step."""
        for name, axis, across in (("west", (-19.0, 14.0), (0.0, 1.0)), ("south", (1.0, 26.5), (1.0, 0.0))):
            for side in (-1, 1):
                line = [height((axis[0] + side * across[0] * k * 0.1, axis[1] + side * across[1] * k * 0.1))
                        for k in range(61)]
                with self.subTest(ramp=name, side=side):
                    self.assertGreater(line[0], REG + 0.5, "the ramp's surface, half way down")
                    self.assertEqual(line[-1], REG)
                    self.assertLess(max(abs(b - a) for a, b in zip(line, line[1:])), 0.2)

    def test_the_plateau_s_top_is_open_up_to_its_pads(self):
        """The open ground runs up to the runway's and the supply drop's lots, on each of their sides."""
        for name, lot in (("Runway", (14.0, 8.0)), ("SupplyDrop", (3.0, 3.0))):
            at = named(LAYOUT, name).at
            for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                p = (at[0] + dx * (lot[0] / 2 + 1.0), at[1] + dz * (lot[1] / 2 + 1.0))
                with self.subTest(pad=name, p=p):
                    self.assertTrue(LAYOUT.open_ground(p))

    def test_the_open_ground_starts_at_the_foot_of_each_ramp(self):
        """A metre up a ramp is no open ground; a metre past its foot, on the reg, is. The west ramp's foot is at
        x -23, the south one's at z 29."""
        for name, foot, out in (("west", (-23.0, 14.0), (-1.0, 0.0)), ("south", (1.0, 29.0), (0.0, 1.0))):
            up, past = ((foot[0] + k * out[0], foot[1] + k * out[1]) for k in (-1.0, 1.0))
            with self.subTest(ramp=name):
                self.assertTrue(REG < height(up) < TOP, "on the ramp")
                self.assertFalse(LAYOUT.open_ground(up))
                self.assertEqual(height(past), REG, "on the reg")
                self.assertTrue(LAYOUT.open_ground(past))

    def test_the_canyon_is_walled_5_m_high_with_a_ramp_in_at_its_east_end(self):
        for a, b in zip(CANYON_COURSE, CANYON_COURSE[1:]):
            length = math.dist(a, b)
            ux, uz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
            for t in steps(0.0, length, 2.0):
                p = (a[0] + ux * t, a[1] + uz * t)
                if edge(p) > 54.0:
                    continue  # where it opens on the crevasse
                for side in (-1, 1):
                    out = [(p[0] - uz * side * k, p[1] + ux * side * k) for k in steps(0.0, 16.0, 0.5)]
                    with self.subTest(p=p, side=side):
                        self.assertGreaterEqual(max(height(q) for q in out if edge(q) <= 58.0) - CANYON_FLOOR, 5.0,
                                                "walking out of it, its wall climbs to the rim")
        self.assertNotEqual(walks_out_of_the_canyon(), [],
                            "a straight walk under 20 degrees climbs east out of it to the reg")

    def test_the_dunes_stay_gentle(self):
        """Under 20 degrees everywhere in the play area but the plateau's sides and ramps, the canyon's walls and
        ramp (the ground below the reg near its course), and the crevasse."""
        checked = 0
        steep = []
        for p in over((0.0, 0.0), (0.0, 0.0), PLAY_HALF, 1.0):
            if edge(p) > 58.5 or rectangle_distance(p, PLATEAU_CENTRE, PLATEAU_SIZE) <= 12.0:
                continue
            near = (p, (p[0] + 0.5, p[1]), (p[0], p[1] + 0.5))
            if course_distance(p) <= 25.0 and min(height(q) for q in near) < REG:
                continue
            checked += 1
            if slope(p) >= GENTLE:
                steep.append((p, round(slope(p), 1)))
        self.assertGreater(checked, 9000)
        self.assertEqual(steep[:3], [])

    def test_the_dunes_rise_1_to_4_m_15_to_25_m_apart_running_east_west(self):
        """Across the dunes, north to south, past the crevasse where nothing else stands."""
        for x in (-100.0, -85.0, 85.0, 100.0):
            with self.subTest(x=x):
                line = [(x, z) for z in steps(-100.0, 100.0, 0.5)]
                ys = [height(p) for p in line]
                crests = [k for k in range(1, len(ys) - 1) if ys[k - 1] < ys[k] >= ys[k + 1]]
                self.assertGreaterEqual(len(crests), 7)
                self.assertEqual([(line[k], ys[k]) for k in crests if not 1.0 <= ys[k] - REG <= 4.0], [])
                gaps = [line[b][1] - line[a][1] for a, b in zip(crests, crests[1:])]
                self.assertEqual([gap for gap in gaps if not 15.0 <= gap <= 25.0], [])

    def test_climate_spawns_are_figure_1_s(self):
        spawns = [spot for spot in LAYOUT.spots if spot.parent == "ClimateSpawns"]
        self.assertEqual([spot.name for spot in spawns], [f"ClimateSpawn{k}" for k in range(1, 5)])
        for spot, figure_1 in zip(spawns, FIGURE_1_SPAWNS):
            with self.subTest(spot=spot.name):
                self.assertLessEqual(math.dist(spot.at, figure_1), 2.0)
                self.assertLess(edge(spot.at), 58.0, "not on the crevasse's cliff")
                self.assertGreaterEqual(height(spot.at), REG, "the canyon and the crevasse are below the reg")
                self.assertGreaterEqual(mesh(spot.at), REG - 1e-9)

    def test_the_open_ground_is_level(self):
        points = [p for p in over((0.0, 0.0), (0.0, 0.0), PLAY_HALF, 1.0) if LAYOUT.open_ground(p)]
        self.assertGreater(len(points), 2000)
        self.assertEqual({height(p) for p in points}, {TOP, REG, SALAR}, "the plateau, the reg and the salar")
        for level, least in ((TOP, 150), (REG, 1200), (SALAR, 250)):
            with self.subTest(level=level):
                self.assertGreater(len([p for p in points if height(p) == level]), least)

    def test_the_mesh_is_level_over_the_open_interior(self):
        points = [p for p in over((0.0, 0.0), (0.0, 0.0), PLAY_HALF, 1.0) if LAYOUT.open_interior(p)]
        self.assertGreater(len(points), 120)
        self.assertEqual([(p, mesh(p), height(p)) for p in points if abs(mesh(p) - height(p)) > 1e-9][:3], [])

    def test_everything_is_inside_the_play_area(self):
        corners = [(pad.centre[0] + sx * pad.size[0] / 2, pad.centre[1] + sz * pad.size[1] / 2)
                   for pad in LAYOUT.pads for sx in (-1, 1) for sz in (-1, 1)]
        places = corners + [thing.at for thing in LAYOUT.pieces + LAYOUT.spots]
        self.assertEqual([p for p in places if edge(p) > PLAY_HALF], [])

    def test_the_scatter_keeps_clear_of_the_pads(self):
        for piece in scenery(LAYOUT):
            with self.subTest(piece=piece.name):
                self.assertFalse(any(pad.holds(piece.at, SCATTER_CLEAR) for pad in LAYOUT.pads))

    def test_each_prop_stands_where_it_belongs(self):
        for piece in scenery(LAYOUT):
            with self.subTest(piece=piece.name):
                ground = height(piece.at)
                self.assertLess(edge(piece.at), 58.0, "off the crevasse's cliff")
                if piece.asset == "neon_sign":
                    self.assertEqual(ground, REG, "on the reg")
                    self.assertLessEqual(rectangle_distance(piece.at, PLATEAU_CENTRE, PLATEAU_SIZE), 10.0,
                                         "by the plateau")
                    continue
                self.assertGreaterEqual(ground, REG, "on the dunes: not in the salar, the canyon or the crevasse")
                self.assertFalse(LAYOUT.open_ground(piece.at), "on the dunes, off the open level ground")

    def test_every_shrub_stands_at_the_bottom_of_a_trough(self):
        """On the mesh, along the line north and south through a shrub: a crest on each side stands at least 0.5 m
        above it, and it stands within a tenth of the trough's depth above the lowest ground between those crests."""
        shrubs = [piece for piece in scenery(LAYOUT) if piece.asset == "dry_shrub_adam"]
        self.assertGreater(len(shrubs), 10)
        for piece in shrubs:
            crests, bottom = trough_round(piece.at)
            ground = mesh(piece.at)
            with self.subTest(piece=piece.name):
                self.assertGreaterEqual(min(crests) - ground, 0.5, "a crest higher on each side")
                self.assertLessEqual(ground - bottom, AT_THE_BOTTOM * (max(crests) - bottom), "at the bottom")

    def test_a_shrub_may_stand_up_to_a_tenth_of_its_trough_s_depth_above_the_bottom(self):
        """Not only on the trough's lowest ground: (-41, -11) is 0.12 m above the bottom of a trough 1.67 m deep."""
        p = (-41.0, -11.0)
        crests, bottom = trough_round(p)
        depth = max(crests) - bottom
        self.assertTrue(0.05 * depth < mesh(p) - bottom <= AT_THE_BOTTOM * depth)
        self.assertTrue(rule("Shrub").where(p))

    def test_a_trough_whose_crest_fades_into_the_level_ground_holds_no_shrub(self):
        """Between the reg and the canyon, (-42, 19) is at the bottom of a trough, on the dunes 10 m from the reg, and
        the trough's north crest stands on the dunes too; but its south crest fades into the canyon's rim."""
        p = (-42.0, 19.0)
        crests, bottom = trough_round(p)
        self.assertLessEqual(mesh(p) - bottom, AT_THE_BOTTOM * (max(crests) - bottom), "at the bottom")
        spacing = adam._dune_shape(p)[1]
        self.assertTrue(adam._on_dunes(p, adam.DUNE_FADE), "on the dunes")
        self.assertTrue(adam._on_dunes((p[0], p[1] - spacing / 2), adam.DUNE_FADE), "its north crest")
        self.assertFalse(adam._on_dunes((p[0], p[1] + spacing / 2), adam.DUNE_FADE), "its south crest")
        self.assertFalse(rule("Shrub").where(p))

    def test_the_dunes_spacing_is_the_distance_between_the_crests_round_each_trough(self):
        """A shrub's trough looks for its crests half the dunes' spacing north and south of it: across the dunes past
        the crevasse, the spacing at each trough is within a metre of the distance between the crests round it."""
        for x in (-85.0, 85.0):
            line = [(x, z) for z in steps(-90.0, 90.0, 0.05)]
            ys = [height(p) for p in line]
            crests = [k for k in range(1, len(ys) - 1) if ys[k - 1] < ys[k] >= ys[k + 1]]
            troughs = [k for k in range(1, len(ys) - 1) if ys[k - 1] > ys[k] <= ys[k + 1]]
            pairs = [(a, b, t) for a, b in zip(crests, crests[1:]) for t in troughs if a < t < b]
            self.assertGreaterEqual(len(pairs), 8)
            for a, b, t in pairs:
                with self.subTest(trough=line[t]):
                    self.assertAlmostEqual(adam._dune_shape(line[t])[1], line[b][1] - line[a][1], delta=1.0)

    def test_paint_follows_the_ground(self):
        paint = LAYOUT.paint
        reg = (20.0, 40.0)
        salar = named(LAYOUT, "SaltFlat").at
        self.assertEqual(paint(reg, REG, 0.0), Slot.SAND)
        margin = (53.0, -2.0)  # Lithium2's margin: level with the salar, past the salt flat's ellipse
        self.assertEqual(height(margin), SALAR, "level with the salar")
        for p in (salar, margin):
            with self.subTest(p=p):
                self.assertEqual(paint(p, SALAR, 0.0), Slot.DUNE,
                                 "the salar's floor is the dunes' sand, as its rim: the salt flat model is its white")
        self.assertEqual(paint((-90.0, 0.0), 1.0, 10.0), Slot.DUNE)
        self.assertEqual(paint((-50.0, -40.0), 1.0, 10.0), Slot.DUNE)
        self.assertEqual(paint(PLATEAU_CENTRE, TOP, 0.0), Slot.SAND,
                         "the plateau's top: the reg's packed sand, so behind the runway it reads as ground")
        for side, lines in down_the_plateau().items():
            if side in RAMP_SIDES:
                lines = [line for line in lines if walkable(line)]
            p = halfway(lines[len(lines) // 2], REG, TOP)
            with self.subTest(side=side, p=p):
                self.assertTrue(REG < height(p) < TOP, "halfway down")
                self.assertEqual(paint(p, height(p), slope(p)), Slot.SAND if side in RAMP_SIDES else Slot.DARK_ROCK,
                                 "the plateau's ramps are the reg's sand, its sides rock")
        self.assertEqual(paint((64.0, 0.0), -15.0, 70.0), Slot.DARK_ROCK, "the crevasse's walls")
        self.assertEqual(paint(CANYON_COURSE[1], CANYON_FLOOR, 0.0), Slot.DUNE, "the canyon's floor")
        walks = walks_out_of_the_canyon()
        p = halfway(walks[len(walks) // 2], CANYON_FLOOR, REG)
        self.assertTrue(CANYON_FLOOR + 1.0 < height(p) < REG - 1.0, "halfway up the canyon's ramp")
        self.assertEqual(paint(p, height(p), slope(p)), Slot.DUNE, "the canyon's sand ramp: the dunes' ochre sand")
        wall = (-54.0, 28.0)  # about 6 m north of the course, west of the first deposit's margin
        self.assertAlmostEqual(course_distance(wall), 6.0, delta=0.5)
        bands = {paint(wall, y, 60.0) for y in steps(CANYON_FLOOR + 0.25, REG - 0.25, 0.25)}
        self.assertTrue({Slot.BRICK, Slot.CREAM} <= bands <= {Slot.BRICK, Slot.CREAM, Slot.DUNE},
                        f"the canyon's walls are banded: {bands}")
        self.assertEqual([paint(wall, CANYON_FLOOR + 0.6 + 1.25 * k, 60.0) for k in range(4)],
                         [Slot.BRICK, Slot.CREAM, Slot.DUNE, Slot.BRICK], "1.25 m each, from the floor up")

    def test_the_crevasse_is_dark_rock_from_its_floor_to_its_cliff_s_top(self):
        """Its floor, however flat, and any steep face from 1.5 m inside the near cliff's top, 59 m out, where the
        mesh's triangles straddle the top; steep ground further in is not the crevasse."""
        paint = LAYOUT.paint
        self.assertEqual(paint((64.0, 0.0), REG - 25.0, 0.0), Slot.DARK_ROCK, "its floor")
        for p in ((58.0, 0.0), (-58.0, 20.0), (20.0, 58.0)):
            with self.subTest(p=p):
                self.assertEqual(paint(p, height(p), 40.0), Slot.DARK_ROCK)
        self.assertEqual(paint((57.0, 0.0), height((57.0, 0.0)), 40.0), Slot.DUNE)

    def test_the_plateau_s_rock_side_rises_from_the_reg_s_sand(self):
        """Just off its east, north and south sides, its foot, level with the reg, is the reg's sand; a little above
        the reg, its side is rock."""
        for p in ((15.5, 14.0), (-8.0, 3.5), (8.0, 24.5)):
            with self.subTest(p=p):
                self.assertEqual(LAYOUT.paint(p, REG, 0.0), Slot.SAND)
                self.assertEqual(LAYOUT.paint(p, REG + 0.1, 30.0), Slot.DARK_ROCK)


if __name__ == "__main__":
    unittest.main()
