"""Ève's layout keeps the promises of GDD figure 1 and of the planet-surfaces spec.

The figure-1 numbers are written here again on purpose, so the layout is checked against the spec, not itself.
"""
import math
import unittest

from settlement_kit.model import Planet
from settlement_kit.palette import Slot
from surfaces import eve
from surfaces.eve import LAYOUT, PASS_WIDTH, PASSES
from surfaces.layout import PAD_MARGIN, PLAY_HALF, RESOURCES, SCATTER_CLEAR, PortSite, ground_height
from surfaces.scatter import disc
from tests.layout_promises import LayoutPromises, heading, named, over, scenery, segment_distance, steps

ISLAND_CENTRE = (-17.0, 5.0)
GRAPHITE_ISLAND, COBALT_ISLAND = (38.0, -42.0), (38.0, 40.0)
SMALL_ISLANDS = (GRAPHITE_ISLAND, COBALT_ISLAND)
FIGURE_1_DEPOSITS = {
    "Iron1": (-38.0, 12.0), "Iron2": (-32.0, 18.0), "Oil1": (2.0, -12.0), "Oil2": (8.0, -7.0),
    "Graphite1": (35.0, -45.0), "Graphite2": (41.0, -38.0), "Cobalt1": (35.0, 38.0), "Cobalt2": (41.0, 44.0),
}
FIGURE_1_SPAWNS = ((-20.0, -24.0), (-53.0, 0.0), (19.0, 7.0), (-20.0, 38.0), (51.0, -41.0), (51.0, 50.0))
TERRACE, SMALL_TERRACE = 1.5, 1.2
LAGOON, REEF_TOP, OCEAN_FLOOR = -1.2, -0.3, -12.0
PORT_WIDTH, PORT_LENGTH = 6.0, 10.0
PORT_BLEND = 0.5  # past where a port's levels hold, the ground round it meets the ground beyond within this
PORT_QUAY = 0.5  # the ground steps from a port's front half down to its berth within this of the lot's middle
SCATTER = {"Palm": "palm_eve", "Bush": "bush_eve", "Coral": "coral_eve", "Rock": "rock_eve", "Sign": "neon_sign"}
# The solid props, and the most the mesh under each one's footprint rises or falls: 0.4 m under a coral on the reef's
# top, so its whole head breaks the surface.
SOLID = {"palm_eve": 0.6, "coral_eve": 0.4, "rock_eve": 0.6, "neon_sign": 0.6}
# The radius round a solid prop its ground is sampled over: half the sign's 4 m and half the rock's 3 m lot; a palm's
# trunk and a coral's head stand within 1 m.
FOOTPRINT = {"Palm": 1.0, "Coral": 1.0, "Rock": 1.5, "Sign": 2.0}
# Corals stand on the reef's edge on purpose: its top is under 3 m wide and its outer wall falls 11.7 m, and nobody
# walks there.
BY_DROPS = {"coral_eve"}


def height(p):
    return LAYOUT.height(*p)


def mesh(p):
    return ground_height(LAYOUT, p)


def along(a, b, step):
    """Points every `step` or less on the segment from a to b, both ends included."""
    n = max(1, math.ceil(math.dist(a, b) / step))
    return [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n + 1)]


def bearing(a, b):
    """The yaw in degrees that turns +Z to point from a to b."""
    return math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])) % 360.0


def turn_between(a, b):
    return abs((a - b + 180.0) % 360.0 - 180.0)


def port_frame(site, p):
    """(across, along) of p in a port lot, along its seaward axis from its centre."""
    sx, sz = heading(site.seaward)
    dx, dz = p[0] - site.centre[0], p[1] - site.centre[1]
    return dx * sz - dz * sx, dx * sx + dz * sz


def reach(site):
    """How far past its lot a port's ground reaches: its levels hold as far as a cell of the ground's grid over the lot
    reaches past it, then the ground meets the ground beyond within PORT_BLEND."""
    return site.margin(LAYOUT.grid.step) + PORT_BLEND


def by_a_port(site, p):
    """Whether p is on a port's lot or within its reach, where the ground is the port's."""
    across, ahead = port_frame(site, p)
    return abs(across) <= PORT_WIDTH / 2 + reach(site) and abs(ahead) <= PORT_LENGTH / 2 + reach(site)


def port_point(site, across, ahead):
    """The point whose port_frame is (across, ahead)."""
    sx, sz = heading(site.seaward)
    return site.centre[0] + ahead * sx + across * sz, site.centre[1] + ahead * sz - across * sx


def port_points(site, alongs):
    """Points every 0.5 m across the port lot, at each distance along its seaward axis."""
    return [port_point(site, c, a) for a in alongs for c in steps(-PORT_WIDTH / 2, PORT_WIDTH / 2, 0.5)]


def on_a_small_island(p):
    return any(math.dist(p, centre) < 22.0 for centre in SMALL_ISLANDS)


class EveLayoutTest(LayoutPromises, unittest.TestCase):
    LAYOUT = LAYOUT
    PADS = 10
    SCATTER = SCATTER
    SOLID = SOLID
    FOOTPRINT = FOOTPRINT
    BY_DROPS = BY_DROPS
    SIGNS = 2

    def test_the_layout_is_eve_s(self):
        self.assertEqual((LAYOUT.planet, LAYOUT.sea_level, LAYOUT.plain, LAYOUT.play_bottom, LAYOUT.play_top),
                         (Planet.EVE, 0.0, None, -20.0, 40.0))
        grid = LAYOUT.grid
        self.assertEqual((grid.half, grid.step, grid.floor, grid.jitter), (100.0, 2.5, -30.0, 0.75))

    def test_the_runway_fronts_the_island_s_interior(self):
        runway = named(LAYOUT, "Runway")
        self.assertEqual((runway.asset, runway.parent), ("runway_eve", ""))
        self.assert_on_its_pad(runway, (-20.0, 0.0), (14.0, 8.0), TERRACE)
        self.assertEqual(runway.yaw % 180.0, 0.0, "the runway lies along X")
        front = heading(runway.yaw)
        inward = (ISLAND_CENTRE[0] - runway.at[0], ISLAND_CENTRE[1] - runway.at[1])
        self.assertGreater(front[0] * inward[0] + front[1] * inward[1], 0.0)

    def test_a_sign_stands_within_6_m_of_the_runway_s_lot_on_every_side(self):
        """The runway's 14 x 8 m lot spans x -27 to -13 and z -4 to 4; a sign may stand up to 6 m off any side."""
        sign = next(rule for rule in eve.RULES if rule.prefix == "Sign")
        for inside, outside in (((-20.0, -10.0), (-20.0, -10.25)), ((-20.0, 10.0), (-20.0, 10.25)),
                                ((-33.0, 0.0), (-33.25, 0.0)), ((-7.0, 0.0), (-6.75, 0.0))):
            with self.subTest(inside=inside):
                self.assertTrue(sign.where(inside))
                self.assertFalse(sign.where(outside))

    def test_the_start_house_spot_is_a_5_by_5_pad(self):
        house = named(LAYOUT, "StartHouse")
        self.assertEqual(house.parent, "")
        self.assert_on_its_pad(house, (2.0, 12.0), (5.0, 5.0), TERRACE)

    def test_pads_stand_at_least_0_4_m_above_the_sea(self):
        for pad in LAYOUT.pads:
            self.assertGreaterEqual(pad.level - LAYOUT.sea_level, 0.4)

    def test_the_deposits_are_the_gdd_s(self):
        found = [piece for piece in LAYOUT.pieces if piece.parent == "Deposits"]
        self.assertEqual([piece.name for piece in found], list(FIGURE_1_DEPOSITS))
        self.assertEqual({piece.resource for piece in found}, RESOURCES[Planet.EVE])
        for piece in found:
            with self.subTest(deposit=piece.name):
                self.assertEqual(piece.asset, piece.resource.asset)
                level = SMALL_TERRACE if on_a_small_island(piece.at) else TERRACE
                self.assert_on_its_pad(piece, FIGURE_1_DEPOSITS[piece.name], (4.0, 4.0), level)

    def test_deep_water_separates_the_small_islands(self):
        for small in SMALL_ISLANDS:
            with self.subTest(island=small):
                self.assertLess(min(height(p) for p in along(ISLAND_CENTRE, small, 0.25)), -6.0)

    def test_deep_water_surrounds_each_small_island(self):
        """Every way across from a small island to the main island crosses water over 6 m deep, on the height
        function and on the ground's mesh the game stands on."""
        step = 0.5
        grounds = {"height": height, "mesh": lambda p: ground_height(LAYOUT, p)}
        for small in SMALL_ISLANDS:
            for name, ground in grounds.items():
                with self.subTest(island=small, ground=name):
                    start = (round(small[0] / step), round(small[1] / step))
                    shallows, todo = {start}, [start]
                    while todo:
                        i, j = todo.pop()
                        for cell in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                            p = (cell[0] * step, cell[1] * step)
                            if cell not in shallows and max(map(abs, p)) <= PLAY_HALF and ground(p) >= -6.0:
                                shallows.add(cell)
                                todo.append(cell)
                    main = (round(ISLAND_CENTRE[0] / step), round(ISLAND_CENTRE[1] / step))
                    self.assertFalse(main in shallows, f"the shallows reach the main island ({len(shallows)} cells)")
                    self.assertGreater(len(shallows), 400 / step ** 2, "the island's own shallows were flooded")

    def test_the_small_islands_are_round_round_their_pads(self):
        """Each small island's terrace holds the disc round each pad's lot and margin, except where a port's ground
        meets it, so the island reads round, not as its pads' squares."""
        small_pads = [pad for pad in LAYOUT.pads if pad.level == SMALL_TERRACE]
        self.assertEqual(len(small_pads), 4)
        for pad in small_pads:
            radius = math.hypot(pad.size[0] / 2 + PAD_MARGIN, pad.size[1] / 2 + PAD_MARGIN)
            round_pad = [p for p in disc(pad.centre, radius)
                         if not any(by_a_port(site, p) for site in LAYOUT.port_sites)]
            off = [p for p in round_pad if abs(height(p) - SMALL_TERRACE) > 1e-9]
            with self.subTest(pad=pad.centre):
                self.assertEqual(off, [], "the terrace is not round round this pad")

    def test_the_ocean_floor_falls_from_12_m_to_about_20_m_at_the_ground_s_edge(self):
        for p in ((0.0, -56.0), (-17.0, 56.0), (-56.0, -40.0)):
            self.assertAlmostEqual(height(p), -12.0, places=9)
        for p in ((100.0, 0.0), (0.0, -100.0), (-100.0, 100.0)):
            self.assertAlmostEqual(height(p), -20.0, delta=0.5)

    def test_the_passes_are_deep_enough_for_boats(self):
        self.assertEqual(len(PASSES), 2)
        for gap in PASSES:
            with self.subTest(gap=gap):
                depths = [height(p) for p in along(gap.start, gap.end, 0.25)]
                self.assertLessEqual(max(depths), -2.0)
                self.assertLess(depths[-1], -6.0, "the pass opens on the ocean")

    def test_a_pass_s_sides_slope_from_its_floor_to_the_lagoon_s_over_2_m(self):
        """Each pass cut into the lagoon's floor, half way down it: 3 m from its middle line, the pass's floor, 2 to
        3 m deep; 5 and 6 m from it, the lagoon's floor; 4 m from it, half way between. The north-east pass leaves its
        port's berth basin straight onto the reef, with no lagoon beside it, so the cut is checked on the lagoon's
        level, not sampled from the layout."""
        for gap in PASSES:
            length = math.dist(gap.start, gap.end)
            ux, uz = (gap.end[0] - gap.start[0]) / length, (gap.end[1] - gap.start[1]) / length
            x, z = gap.start[0] + length / 2 * ux, gap.start[1] + length / 2 * uz
            floor, side, lagoon, beyond = (gap.carve((x + d * uz, z - d * ux), LAGOON) for d in (3.0, 4.0, 5.0, 6.0))
            with self.subTest(gap=gap.start):
                self.assertTrue(-3.0 <= floor <= -2.0, floor)
                self.assertAlmostEqual(lagoon, LAGOON, places=9)
                self.assertAlmostEqual(beyond, LAGOON, places=9)
                self.assertAlmostEqual(side, (floor + lagoon) / 2, places=9)

    def test_the_passes_point_north_east_and_south_east_at_the_small_islands(self):
        for gap, small in zip(PASSES, SMALL_ISLANDS):
            with self.subTest(gap=gap):
                self.assertGreater(gap.end[0], gap.start[0])
                self.assertEqual(gap.end[1] > gap.start[1], small[1] > 0)
                self.assertLess(turn_between(bearing(gap.start, gap.end), bearing(gap.start, small)), 15.0)

    def test_a_port_fits_at_each_port_site(self):
        self.assertEqual(len(LAYOUT.port_sites), 4)
        for site in LAYOUT.port_sites:
            with self.subTest(site=site):
                front = [height(p) for p in port_points(site, steps(-5.0, -0.5, 0.5))]
                back = [height(p) for p in port_points(site, steps(0.5, 5.0, 0.5))]
                self.assertGreaterEqual(min(front), 0.3)
                self.assertLessEqual(max(front), 0.7)
                self.assertGreaterEqual(min(back), -2.0)
                self.assertLessEqual(max(back), -1.5)
                sx, sz = heading(site.seaward)
                berth = (site.centre[0] + 2.5 * sx, site.centre[1] + 2.5 * sz)
                self.assertLessEqual(height(berth), -0.6)
                behind = port_points(site, (-PORT_LENGTH / 2 - reach(site),))
                self.assertGreaterEqual(min(height(p) for p in behind), 0.3, "its front half meets dry land")

    def test_a_port_fits_on_the_mesh_but_for_a_cell_each_side_of_its_quay(self):
        """On the ground's mesh too, which steps down at the quay across a grid cell: every point of a lot lies
        between the front half's ground and the berth's, so nothing pokes up through the port's floor and the piles
        reach the seabed; more than a cell from the quay each half lies at its level; the boat has its 0.6 m."""
        for site in LAYOUT.port_sites:
            smear = PORT_QUAY + site.margin(LAYOUT.grid.step)
            alongs = steps(-PORT_LENGTH / 2, PORT_LENGTH / 2, 0.25)
            with self.subTest(site=site):
                lot = [mesh(p) for p in port_points(site, alongs)]
                front = [mesh(p) for p in port_points(site, [a for a in alongs if a <= -smear])]
                back = [mesh(p) for p in port_points(site, [a for a in alongs if a >= smear])]
                self.assertGreaterEqual(min(lot), -2.0, "deeper than the piles reach")
                self.assertLessEqual(max(lot), 0.7, "up through the port's floor")
                self.assertTrue(front and back)
                self.assertGreaterEqual(min(front), 0.3)
                self.assertLessEqual(max(front), 0.7)
                self.assertGreaterEqual(min(back), -2.0)
                self.assertLessEqual(max(back), -1.5)
                self.assertLessEqual(mesh(port_point(site, 0.0, 2.5)), -0.6, "the boat's water at its berth")

    def test_the_ground_round_a_port_meets_the_ground_beyond_it_without_a_step(self):
        """Beside a port lot's front half, 1 mm each side of where its ground meets the ground beyond: a small
        island's side falls up to 7 m in a metre there, so 1 cm each side would read as 0.14 m."""
        for site in LAYOUT.port_sites:
            for ahead in (-4.5, -2.5):
                for side in (-1, 1):
                    inside, outside = (port_point(site, side * (PORT_WIDTH / 2 + reach(site) + d), ahead)
                                       for d in (-0.001, 0.001))
                    with self.subTest(site=site.centre, ahead=ahead, side=side):
                        self.assertAlmostEqual(height(inside), height(outside), delta=0.05)

    def test_two_ports_open_on_the_passes_and_two_face_the_main_island(self):
        for gap in PASSES:
            with self.subTest(gap=gap):
                berths = [site for site in LAYOUT.port_sites
                          if math.dist(gap.start, (site.centre[0] + PORT_LENGTH / 2 * heading(site.seaward)[0],
                                                   site.centre[1] + PORT_LENGTH / 2 * heading(site.seaward)[1]))
                          <= reach(site) + 1.0]
                self.assertEqual(len(berths), 1, "a port's back edge is at the inner end of the pass")
        for small in SMALL_ISLANDS:
            with self.subTest(island=small):
                ports = [site for site in LAYOUT.port_sites if math.dist(site.centre, small) <= 22.0]
                self.assertEqual(len(ports), 1)
                self.assertLess(turn_between(ports[0].seaward, bearing(ports[0].centre, ISLAND_CENTRE)), 60.0)

    def test_the_open_ground_is_level(self):
        points = [p for p in over((0.0, 0.0), (0.0, 0.0), PLAY_HALF, 1.0) if LAYOUT.open_ground(p)]
        main = [p for p in points if not on_a_small_island(p)]
        self.assertGreater(len(main), 1200)
        self.assertEqual([p for p in main if height(p) != TERRACE][:3], [])
        for small in SMALL_ISLANDS:
            with self.subTest(island=small):
                near = [p for p in points if math.dist(p, small) < 22.0]
                self.assertGreater(len(near), 40)
                self.assertEqual([p for p in near if height(p) != SMALL_TERRACE][:3], [])

    def test_the_mesh_is_level_over_the_open_interior(self):
        points = [p for p in over((0.0, 0.0), (0.0, 0.0), PLAY_HALF, 2.0) if LAYOUT.open_interior(p)]
        self.assertGreater(len(points), 90)
        for p in points:
            self.assertAlmostEqual(ground_height(LAYOUT, p), SMALL_TERRACE if on_a_small_island(p) else TERRACE,
                                   delta=1e-9)

    def test_the_hill_rises_about_4_m_in_the_north_west(self):
        top = max(over((0.0, 0.0), (0.0, 0.0), PLAY_HALF, 1.0), key=height)
        self.assertGreaterEqual(height(top), 3.5)
        self.assertLessEqual(height(top), 4.5)
        self.assertLess(top[0], ISLAND_CENTRE[0])
        self.assertLess(top[1], ISLAND_CENTRE[1])

    def test_climate_spawns_are_on_beaches(self):
        spawns = [spot for spot in LAYOUT.spots if spot.parent == "ClimateSpawns"]
        self.assertEqual([spot.name for spot in spawns], [f"ClimateSpawn{k}" for k in range(1, 7)])
        for spot, figure_1 in zip(spawns, FIGURE_1_SPAWNS):
            with self.subTest(spot=spot.name):
                self.assertLessEqual(math.dist(spot.at, figure_1), 6.0)
                for ground in (height(spot.at), ground_height(LAYOUT, spot.at)):
                    self.assertGreaterEqual(ground, -0.3)
                    self.assertLessEqual(ground, 1.0)

    def test_a_spawn_with_no_beach_near_it_is_refused(self):
        with self.assertRaisesRegex(ValueError, r"no beach within 6.0 m of \(0.0, -90.0\)"):
            eve._on_beach((0.0, -90.0))

    def test_a_spawn_finds_a_beach_as_far_as_6_m_away(self):
        """1.1 m further out than figure 1's (-20, 38), whose spawn the beach takes 5 m away, the beach is 6 m off."""
        spawn = (-20.0, 39.1)
        beach = eve._on_beach(spawn)
        self.assertAlmostEqual(math.dist(spawn, beach), 6.0, delta=0.01)
        for ground in (height(beach), mesh(beach)):
            self.assertGreaterEqual(ground, 0.0)
            self.assertLessEqual(ground, 0.7)

    def test_a_pass_that_meets_no_deep_water_is_refused(self):
        inland = PortSite(ISLAND_CENTRE, 270.0)
        with self.assertRaisesRegex(ValueError, "meets no deep water before"):
            eve._pass_from(inland, (-40.0, 5.0))

    def test_everything_is_inside_the_play_area(self):
        corners = [(pad.centre[0] + sx * pad.size[0] / 2, pad.centre[1] + sz * pad.size[1] / 2)
                   for pad in LAYOUT.pads for sx in (-1, 1) for sz in (-1, 1)]
        corners += [p for site in LAYOUT.port_sites for p in port_points(site, (-PORT_LENGTH / 2, PORT_LENGTH / 2))]
        places = corners + [thing.at for thing in LAYOUT.pieces + LAYOUT.spots]
        self.assertEqual([p for p in places if max(map(abs, p)) > PLAY_HALF], [])

    def test_the_scatter_keeps_clear_of_pads_ports_and_passes(self):
        for piece in scenery(LAYOUT):
            with self.subTest(piece=piece.name):
                self.assertFalse(any(pad.holds(piece.at, SCATTER_CLEAR) for pad in LAYOUT.pads))
                for site in LAYOUT.port_sites:
                    across, ahead = port_frame(site, piece.at)
                    self.assertTrue(abs(across) > PORT_WIDTH / 2 + SCATTER_CLEAR
                                    or abs(ahead) > PORT_LENGTH / 2 + SCATTER_CLEAR)
                for gap in PASSES:
                    self.assertGreater(segment_distance(piece.at, gap.start, gap.end), PASS_WIDTH / 2 + SCATTER_CLEAR)

    def test_the_scatter_keeps_3_m_off_a_pass_s_sides_and_ends(self):
        """Near a pass is within SCATTER_CLEAR of its edges, half PASS_WIDTH from its middle line, round its ends."""
        reach = PASS_WIDTH / 2 + SCATTER_CLEAR
        for gap in PASSES:
            length = math.dist(gap.start, gap.end)
            ux, uz = (gap.end[0] - gap.start[0]) / length, (gap.end[1] - gap.start[1]) / length
            middle = ((gap.start[0] + gap.end[0]) / 2, (gap.start[1] + gap.end[1]) / 2)
            for side, origin, (dx, dz) in (("left", middle, (-uz, ux)), ("right", middle, (uz, -ux)),
                                           ("past its end", gap.end, (ux, uz)),
                                           ("behind its start", gap.start, (-ux, -uz))):
                with self.subTest(gap=gap.start, side=side):
                    for distance, near in ((reach - 0.25, True), (reach + 0.25, False)):
                        p = (origin[0] + dx * distance, origin[1] + dz * distance)
                        self.assertEqual(eve._near_pass(p, SCATTER_CLEAR), near, distance)

    def test_each_prop_stands_where_it_belongs(self):
        for piece in scenery(LAYOUT):
            with self.subTest(piece=piece.name):
                ground = height(piece.at)
                if piece.asset == "coral_eve":
                    self.assertGreaterEqual(ground, -0.6, "on the reef's top")
                    self.assertLess(ground, LAYOUT.sea_level)
                else:
                    self.assertGreaterEqual(ground, 0.3, "on dry ground")

    def test_every_coral_breaks_the_surface(self):
        """The mesh a coral stands on is just under the sea, so its head breaks the surface."""
        corals = [piece for piece in scenery(LAYOUT) if piece.asset == "coral_eve"]
        self.assertTrue(corals)
        for piece in corals:
            with self.subTest(piece=piece.name):
                self.assertGreaterEqual(mesh(piece.at), -0.6)
                self.assertLessEqual(mesh(piece.at), -0.2)

    def test_the_reef_breaks_the_lagoon_from_the_ocean(self):
        checked = 0
        for degrees in range(0, 360, 5):
            direction = heading(degrees)
            ray = [(ISLAND_CENTRE[0] + r * direction[0], ISLAND_CENTRE[1] + r * direction[1])
                   for r in steps(0.0, 95.0, 0.25)]
            depths = [height(p) for p in ray]
            shore = next(k for k, y in enumerate(depths) if y < 0.0)
            deep = next(k for k in range(shore, len(depths)) if depths[k] < -6.0)
            if any(segment_distance(p, gap.start, gap.end) < PASS_WIDTH for p in ray[:deep] for gap in PASSES):
                continue
            checked += 1
            with self.subTest(degrees=degrees):
                lagoon = next(k for k in range(shore, deep + 1) if depths[k] <= -1.0)
                self.assertGreaterEqual(max(depths[lagoon:deep + 1]), -0.4, "a reef rises between lagoon and deep")
        self.assertGreater(checked, 50)

    def test_the_reef_s_outer_wall_falls_to_the_ocean_floor_across_its_edge(self):
        """Due north of the island's centre, 11, 12 and 13 m off its waterline: the reef's top, half way down its wall
        at its outer edge, and the ocean's floor."""
        for z, shore, ground in ((-34.5, 11.0, REEF_TOP), (-35.5, 12.0, (REEF_TOP + OCEAN_FLOOR) / 2),
                                 (-36.5, 13.0, OCEAN_FLOOR)):
            p = (ISLAND_CENTRE[0], z)
            with self.subTest(p=p):
                self.assertAlmostEqual(eve.MAIN.shore(p), shore, delta=0.01)
                self.assertAlmostEqual(height(p), ground, delta=0.05)

    def test_the_reef_is_painted_reef_out_to_its_outer_wall(self):
        """Due north of the island's centre, from 9 m off its waterline, across the reef's top, to 11.5 m, where the
        wall has begun to fall: gentle ground there is the reef, not the lagoon's sand."""
        for z in steps(-35.0, -32.5, 0.5):
            p = (ISLAND_CENTRE[0], z)
            with self.subTest(p=p):
                self.assertEqual(LAYOUT.paint(p, height(p), 0.0), Slot.REEF)

    def test_an_octagon_spans_its_half_each_way_with_each_corner_cut_by_its_own_cut(self):
        """A 20 by 16 core round (1, 2), not rounded, its NE, SE, SW and NW corners cut 2, 3, 4 and 5 m along both
        axes; north is -z."""
        self.assertEqual(eve.octagon((1.0, 2.0), (10.0, 8.0), (2.0, 3.0, 4.0, 5.0), 0.0),
                         ((9.0, -6.0), (11.0, -4.0), (11.0, 7.0), (8.0, 10.0),
                          (-5.0, 10.0), (-9.0, 6.0), (-9.0, -1.0), (-4.0, -6.0)))

    def test_paint_follows_height_and_slope(self):
        paint = LAYOUT.paint
        west = [(ISLAND_CENTRE[0] - r, ISLAND_CENTRE[1]) for r in steps(0.0, 70.0, 0.25)]
        lagoon = next(p for p in west if height(p) <= -1.15)
        reef = next(p for p in west if p[0] < lagoon[0] and height(p) >= -0.35)
        self.assertEqual(paint((0.0, -90.0), -15.0, 0.0), Slot.DEEP_SEABED)
        self.assertEqual(paint(lagoon, height(lagoon), 0.0), Slot.BEACH)
        self.assertEqual(paint(reef, height(reef), 0.0), Slot.REEF)
        self.assertEqual(paint(lagoon, -2.0, 30.0), Slot.BEACH, "the sand's slope down to the lagoon")
        small_island_side = (GRAPHITE_ISLAND[0] + 12.0, GRAPHITE_ISLAND[1])
        for p in (reef, small_island_side):
            with self.subTest(p=p):
                self.assertEqual(paint(p, -2.0, 60.0), Slot.DEEP_SEABED,
                                 "a drop-off is as dark as the deep it falls to, or it reads pale through the sea")
        self.assertEqual(paint(ISLAND_CENTRE, 0.0, 5.0), Slot.WET_SAND)
        self.assertEqual(paint(ISLAND_CENTRE, 0.8, 10.0), Slot.BEACH)
        self.assertEqual(paint(ISLAND_CENTRE, 2.0, 40.0), Slot.BASALT)
        terrace = {paint(p, TERRACE, 0.0) for p in over((0.0, 0.0), (0.0, 0.0), PLAY_HALF, 1.0)
                   if LAYOUT.open_ground(p)}
        self.assertEqual(terrace, {Slot.GRASS, Slot.JUNGLE})
        self.assertEqual(paint(GRAPHITE_ISLAND, SMALL_TERRACE, 0.0), Slot.BEACH, "the small islands are sand")

    def test_the_jungle_dots_the_terrace_in_patches(self):
        """Not two big blocks: a tenth to a third of the main island's open terrace, in four patches or more."""
        terrace = {(x, z) for x, z in over(ISLAND_CENTRE, (0.0, 0.0), 45.0, 1.0) if LAYOUT.open_ground((x, z))
                   and math.dist((x, z), ISLAND_CENTRE) < 45.0}
        jungle = {p for p in terrace if LAYOUT.paint(p, TERRACE, 0.0) is Slot.JUNGLE}
        self.assertTrue(0.1 <= len(jungle) / len(terrace) <= 1 / 3, f"{len(jungle) / len(terrace):.0%} jungle")
        patches = []
        while jungle:
            patch, edge = set(), {jungle.pop()}
            while edge:
                patch |= edge
                edge = {q for x, z in edge for q in ((x + 1, z), (x - 1, z), (x, z + 1), (x, z - 1)) if q in jungle}
                jungle -= edge
            patches.append(len(patch))
        self.assertGreaterEqual(sum(size >= 20 for size in patches), 4, f"patches of {sorted(patches)} m²")


if __name__ == "__main__":
    unittest.main()
