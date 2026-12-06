"""Ève's layout keeps the promises of GDD figure 1 and of the planet-surfaces spec.

The figure-1 numbers are written here again on purpose, so the layout is checked against the spec, not itself.
"""
import math
import unittest

from settlement_kit.model import Planet
from settlement_kit.palette import Slot
from surfaces.eve import LAYOUT, PASS_WIDTH, PASSES
from surfaces.layout import (PAD_MARGIN, PLAY_HALF, RESOURCES, SCATTER_CLEAR, Pad, blender_xy, ground_height,
                             ground_of)

ISLAND_CENTRE = (-17.0, 5.0)
GRAPHITE_ISLAND, COBALT_ISLAND = (38.0, -42.0), (38.0, 40.0)
SMALL_ISLANDS = (GRAPHITE_ISLAND, COBALT_ISLAND)
FIGURE_1_DEPOSITS = {
    "Iron1": (-38.0, 12.0), "Iron2": (-32.0, 18.0), "Oil1": (2.0, -12.0), "Oil2": (8.0, -7.0),
    "Graphite1": (35.0, -45.0), "Graphite2": (41.0, -38.0), "Cobalt1": (35.0, 38.0), "Cobalt2": (41.0, 44.0),
}
FIGURE_1_SPAWNS = ((-20.0, -24.0), (-53.0, 0.0), (19.0, 7.0), (-20.0, 38.0), (51.0, -41.0), (51.0, 50.0))
TERRACE, SMALL_TERRACE = 1.5, 1.2
PORT_WIDTH, PORT_LENGTH = 6.0, 10.0
PORT_BLEND = 2.0  # the ground round a port meets its lot within this
SCATTER = {"Palm": "palm_eve", "Bush": "bush_eve", "Coral": "coral_eve", "Rock": "rock_eve", "Sign": "neon_sign"}
SOLID = {"palm_eve", "coral_eve", "rock_eve", "neon_sign"}
# The radius round a solid prop its ground is sampled over: half the sign's 4 m and half the rock's 3 m lot; a palm's
# trunk and a coral's head stand within 1 m.
FOOTPRINT = {"Palm": 1.0, "Coral": 1.0, "Rock": 1.5, "Sign": 2.0}


def height(p):
    return LAYOUT.height(*p)


def mesh(p):
    return ground_height(LAYOUT, p)


def steps(a, b, step):
    """a, a + step, ... b, both ends included."""
    return [a + k * step for k in range(round((b - a) / step) + 1)]


def over(centre, size, margin, step):
    """Points every `step` over a lot grown by `margin` on each side, its edges included."""
    xs = steps(centre[0] - size[0] / 2 - margin, centre[0] + size[0] / 2 + margin, step)
    zs = steps(centre[1] - size[1] / 2 - margin, centre[1] + size[1] / 2 + margin, step)
    return [(x, z) for x in xs for z in zs]


def disc(centre, radius, step=0.25):
    """Points every `step` within `radius` of centre, centre included."""
    k = round(radius / step)
    return [(centre[0] + i * step, centre[1] + j * step) for i in range(-k, k + 1) for j in range(-k, k + 1)
            if i * i + j * j <= k * k]


def along(a, b, step):
    """Points every `step` or less on the segment from a to b, both ends included."""
    n = max(1, math.ceil(math.dist(a, b) / step))
    return [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n + 1)]


def heading(degrees):
    """The Godot (x, z) a yaw in degrees turns +Z to."""
    return math.sin(math.radians(degrees)), math.cos(math.radians(degrees))


def heading(degrees):
    """The Godot (x, z) a yaw in degrees turns +Z to."""
    return math.sin(math.radians(degrees)), math.cos(math.radians(degrees))


def bearing(a, b):
    """The yaw in degrees that turns +Z to point from a to b."""
    return math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])) % 360.0


def turn_between(a, b):
    return abs((a - b + 180.0) % 360.0 - 180.0)


def segment_distance(p, a, b):
    ex, ez = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ez) / (ex * ex + ez * ez)))
    return math.dist(p, (a[0] + ex * t, a[1] + ez * t))


def port_frame(site, p):
    """(across, along) of p in a port lot, along its seaward axis from its centre."""
    sx, sz = heading(site.seaward)
    dx, dz = p[0] - site.centre[0], p[1] - site.centre[1]
    return dx * sz - dz * sx, dx * sx + dz * sz


def by_a_port(site, p):
    """Whether p is on a port's lot or within PORT_BLEND of it, where the ground meets the port's."""
    across, ahead = port_frame(site, p)
    return abs(across) <= PORT_WIDTH / 2 + PORT_BLEND and abs(ahead) <= PORT_LENGTH / 2 + PORT_BLEND


def port_points(site, alongs):
    """Points every 0.5 m across the port lot, at each distance along its seaward axis."""
    sx, sz = heading(site.seaward)
    return [(site.centre[0] + a * sx + c * sz, site.centre[1] + a * sz - c * sx)
            for a in alongs for c in steps(-PORT_WIDTH / 2, PORT_WIDTH / 2, 0.5)]


def scenery():
    return [piece for piece in LAYOUT.pieces if piece.parent == "Scenery"]


def on_a_small_island(p):
    return any(math.dist(p, centre) < 22.0 for centre in SMALL_ISLANDS)


def named(name):
    found = [thing for thing in LAYOUT.pieces + LAYOUT.spots if thing.name == name]
    if len(found) != 1:
        raise AssertionError(f"{len(found)} things named {name}")
    return found[0]


class EveLayoutTest(unittest.TestCase):
    def test_the_layout_is_eve_s(self):
        self.assertEqual((LAYOUT.planet, LAYOUT.sea_level, LAYOUT.plain, LAYOUT.play_bottom, LAYOUT.play_top),
                         (Planet.EVE, 0.0, None, -20.0, 40.0))
        grid = LAYOUT.grid
        self.assertEqual((grid.half, grid.step, grid.floor, grid.jitter), (100.0, 2.5, -30.0, 0.75))

    def test_the_runway_fronts_the_island_s_interior(self):
        runway = named("Runway")
        self.assertEqual((runway.asset, runway.parent), ("runway_eve", ""))
        self.assertLessEqual(math.dist(runway.at, (-20.0, 0.0)), 2.0)
        self.assertEqual(runway.yaw % 180.0, 0.0, "the runway lies along X")
        front = heading(runway.yaw)
        inward = (ISLAND_CENTRE[0] - runway.at[0], ISLAND_CENTRE[1] - runway.at[1])
        self.assertGreater(front[0] * inward[0] + front[1] * inward[1], 0.0)
        self.assertIn(Pad(runway.at, (14.0, 8.0), TERRACE), LAYOUT.pads)

    def test_the_start_house_spot_is_a_5_by_5_pad(self):
        house = named("StartHouse")
        self.assertEqual(house.parent, "")
        self.assertLessEqual(math.dist(house.at, (2.0, 12.0)), 2.0)
        self.assertIn(Pad(house.at, (5.0, 5.0), TERRACE), LAYOUT.pads)

    def test_every_pad_is_level_over_its_lot_and_margin(self):
        self.assertEqual(len(LAYOUT.pads), 10)
        for pad in LAYOUT.pads:
            with self.subTest(pad=pad):
                off = [(p, height(p)) for p in over(pad.centre, pad.size, PAD_MARGIN, 0.5) if height(p) != pad.level]
                self.assertEqual(off[:3], [])

    def test_the_mesh_is_level_under_every_pad(self):
        ground = ground_of(LAYOUT)
        grid = ground.grid
        n = grid.n
        for pad in LAYOUT.pads:
            west, east = pad.centre[0] - pad.size[0] / 2 - 1.0, pad.centre[0] + pad.size[0] / 2 + 1.0
            north, south = pad.centre[1] - pad.size[1] / 2 - 1.0, pad.centre[1] + pad.size[1] / 2 + 1.0
            (x0, y0), (x1, y1) = blender_xy((west, south)), blender_xy((east, north))
            cells = [(i, j) for j in range(n) for i in range(n)
                     if -grid.half + i * grid.step <= x1 and -grid.half + (i + 1) * grid.step >= x0
                     and -grid.half + j * grid.step <= y1 and -grid.half + (j + 1) * grid.step >= y0]
            with self.subTest(pad=pad):
                self.assertGreaterEqual(len(cells), 4)
                corners = {(j + b) * (n + 1) + i + a for i, j in cells for a in (0, 1) for b in (0, 1)}
                for k in corners:
                    self.assertAlmostEqual(ground.tops[k][2], pad.level, delta=1e-9)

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
                self.assertLessEqual(math.dist(piece.at, FIGURE_1_DEPOSITS[piece.name]), 2.0)
                level = SMALL_TERRACE if on_a_small_island(piece.at) else TERRACE
                self.assertIn(Pad(piece.at, (4.0, 4.0), level), LAYOUT.pads)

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
            round_pad = [p for p in disc(pad.centre, radius, 0.5) if math.dist(p, pad.centre) <= radius
                         and not any(by_a_port(site, p) for site in LAYOUT.port_sites)]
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
                behind = port_points(site, (-PORT_LENGTH / 2 - 2.0,))
                self.assertGreaterEqual(min(height(p) for p in behind), 0.3, "its front half meets dry land")

    def test_two_ports_open_on_the_passes_and_two_face_the_main_island(self):
        for gap in PASSES:
            with self.subTest(gap=gap):
                berths = [site for site in LAYOUT.port_sites
                          if math.dist(gap.start, (site.centre[0] + PORT_LENGTH / 2 * heading(site.seaward)[0],
                                                   site.centre[1] + PORT_LENGTH / 2 * heading(site.seaward)[1])) <= 3.0]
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
        self.assertGreater(len(points), 100)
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

    def test_everything_is_inside_the_play_area(self):
        corners = [(pad.centre[0] + sx * pad.size[0] / 2, pad.centre[1] + sz * pad.size[1] / 2)
                   for pad in LAYOUT.pads for sx in (-1, 1) for sz in (-1, 1)]
        corners += [p for site in LAYOUT.port_sites for p in port_points(site, (-PORT_LENGTH / 2, PORT_LENGTH / 2))]
        places = corners + [thing.at for thing in LAYOUT.pieces + LAYOUT.spots]
        self.assertEqual([p for p in places if max(map(abs, p)) > PLAY_HALF], [])

    def test_the_scatter_is_eve_s(self):
        pieces = scenery()
        self.assertEqual({piece.name.rstrip("0123456789") for piece in pieces}, set(SCATTER))
        for piece in pieces:
            self.assertEqual(piece.asset, SCATTER[piece.name.rstrip("0123456789")])
        names = [thing.name for thing in LAYOUT.pieces + LAYOUT.spots]
        self.assertEqual(len(names), len(set(names)))

    def test_the_scatter_keeps_clear_of_pads_ports_and_passes(self):
        for piece in scenery():
            with self.subTest(piece=piece.name):
                self.assertFalse(any(pad.holds(piece.at, SCATTER_CLEAR) for pad in LAYOUT.pads))
                for site in LAYOUT.port_sites:
                    across, ahead = port_frame(site, piece.at)
                    self.assertTrue(abs(across) > PORT_WIDTH / 2 + SCATTER_CLEAR
                                    or abs(ahead) > PORT_LENGTH / 2 + SCATTER_CLEAR)
                for gap in PASSES:
                    self.assertGreater(segment_distance(piece.at, gap.start, gap.end), PASS_WIDTH / 2 + SCATTER_CLEAR)

    def test_the_signs_face_the_runway(self):
        """A sign's front, its +Z, turns to the runway's centre."""
        runway = named("Runway").at
        signs = [piece for piece in scenery() if piece.asset == "neon_sign"]
        self.assertEqual(len(signs), 2)
        for sign in signs:
            with self.subTest(sign=sign.name):
                to_runway = (runway[0] - sign.at[0], runway[1] - sign.at[1])
                front = heading(sign.yaw)
                self.assertAlmostEqual((front[0] * to_runway[0] + front[1] * to_runway[1]) / math.hypot(*to_runway),
                                       1.0, places=9)

    def test_each_prop_stands_where_it_belongs(self):
        for piece in scenery():
            with self.subTest(piece=piece.name):
                ground = height(piece.at)
                if piece.asset == "coral_eve":
                    self.assertGreaterEqual(ground, -0.6, "on the reef's top")
                    self.assertLess(ground, LAYOUT.sea_level)
                else:
                    self.assertGreaterEqual(ground, 0.3, "on dry ground")

    def test_every_coral_breaks_the_surface(self):
        """The mesh a coral stands on is just under the sea, so its head breaks the surface."""
        corals = [piece for piece in scenery() if piece.asset == "coral_eve"]
        self.assertTrue(corals)
        for piece in corals:
            with self.subTest(piece=piece.name):
                self.assertGreaterEqual(mesh(piece.at), -0.6)
                self.assertLessEqual(mesh(piece.at), -0.2)

    def test_solid_props_stand_on_gentle_mesh(self):
        """The mesh under a solid prop's footprint spans at most 0.6 m, and 0.4 m under a coral on the reef's top."""
        solid = [piece for piece in scenery() if piece.asset in SOLID]
        self.assertGreater(len(solid), 20)
        for piece in solid:
            ys = [mesh(p) for p in disc(piece.at, FOOTPRINT[piece.name.rstrip("0123456789")])]
            with self.subTest(piece=piece.name):
                self.assertLessEqual(max(ys) - min(ys), 0.4 if piece.asset == "coral_eve" else 0.6)

    def test_no_prop_stands_by_a_drop(self):
        """No mesh within 3 m of a prop lies more than 1.5 m below the prop's own: not the shore of an island's
        terrace, nor the reef's wall. Corals stand on the reef's edge on purpose: its top is under 3 m wide and its
        outer wall falls 11.7 m, and nobody walks there."""
        props = [piece for piece in scenery() if piece.asset != "coral_eve"]
        self.assertGreater(len(props), 20)
        for piece in props:
            drop = mesh(piece.at) - min(mesh(p) for p in disc(piece.at, 3.0))
            with self.subTest(piece=piece.name):
                self.assertLessEqual(drop, 1.5)

    def test_solid_props_keep_to_the_edges_of_open_ground(self):
        solid = [piece for piece in scenery() if piece.asset in SOLID]
        self.assertGreater(len(solid), 20)
        for piece in solid:
            around = [(piece.at[0] + r * math.cos(math.radians(a)), piece.at[1] + r * math.sin(math.radians(a)))
                      for r in steps(0.0, 6.0, 1.0) for a in range(0, 360, 10)]
            with self.subTest(piece=piece.name):
                self.assertFalse(all(LAYOUT.open_ground(p) for p in around))

    def test_at_most_200_instances(self):
        self.assertLessEqual(1 + len(LAYOUT.pieces), 200)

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
