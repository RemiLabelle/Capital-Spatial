"""What the tests of Ève's and Adam's layouts share: the helpers that sample a layout, and the promises every
planet's layout keeps, which each planet's test case mixes in."""
import math

from surfaces.layout import PAD_MARGIN, Pad, blender_xy, ground_height, ground_of
from surfaces.scatter import disc


def steps(a, b, step):
    """a, a + step, ... b, both ends included."""
    return [a + k * step for k in range(round((b - a) / step) + 1)]


def over(centre, size, margin, step):
    """Points every `step` over a lot grown by `margin` on each side, its edges included."""
    xs = steps(centre[0] - size[0] / 2 - margin, centre[0] + size[0] / 2 + margin, step)
    zs = steps(centre[1] - size[1] / 2 - margin, centre[1] + size[1] / 2 + margin, step)
    return [(x, z) for x in xs for z in zs]


def heading(degrees):
    """The Godot (x, z) a yaw in degrees turns +Z to."""
    return math.sin(math.radians(degrees)), math.cos(math.radians(degrees))


def segment_distance(p, a, b):
    ex, ez = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ez) / (ex * ex + ez * ez)))
    return math.dist(p, (a[0] + ex * t, a[1] + ez * t))


def named(layout, name):
    found = [thing for thing in layout.pieces + layout.spots if thing.name == name]
    if len(found) != 1:
        raise AssertionError(f"{len(found)} things named {name}")
    return found[0]


def scenery(layout):
    return [piece for piece in layout.pieces if piece.parent == "Scenery"]


def kind(piece):
    """What a scattered piece is, its name without its number: Palm for Palm12."""
    return piece.name.rstrip("0123456789")


class LayoutPromises:
    """The promises every planet's layout keeps. A planet's test case mixes this in before unittest.TestCase and sets:

    LAYOUT; PADS, how many pads it has; SCATTER, the asset of each kind of scattered piece; SOLID, each solid asset
    and the most the mesh under its footprint may rise or fall; FOOTPRINT, the radius of the ground under each solid
    kind; BY_DROPS, the assets that may stand by a drop; SIGNS, how many signs face the runway.
    """

    def height(self, p):
        return self.LAYOUT.height(*p)

    def mesh(self, p):
        return ground_height(self.LAYOUT, p)

    def assert_on_its_pad(self, thing, figure_1, lot, level):
        """A thing stands within the 2 m a figure-1 place may move, on a pad of its lot at that level."""
        self.assertLessEqual(math.dist(thing.at, figure_1), 2.0)
        self.assertIn(Pad(thing.at, lot, level), self.LAYOUT.pads)

    def test_every_pad_is_level_over_its_lot_and_margin(self):
        self.assertEqual(len(self.LAYOUT.pads), self.PADS)
        for pad in self.LAYOUT.pads:
            with self.subTest(pad=pad):
                off = [(p, self.height(p)) for p in over(pad.centre, pad.size, PAD_MARGIN, 0.5)
                       if self.height(p) != pad.level]
                self.assertEqual(off[:3], [])

    def test_the_mesh_is_level_under_every_pad(self):
        ground = ground_of(self.LAYOUT)
        grid = ground.grid
        n = grid.n
        for pad in self.LAYOUT.pads:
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

    def test_no_lot_is_open_ground(self):
        """The lots are taken: the open ground, where solid props keep to the edges, stops at each."""
        for pad in self.LAYOUT.pads:
            inside = (pad.size[0] - 1.0, pad.size[1] - 1.0)  # 0.5 m in from the lot's edges
            with self.subTest(pad=pad):
                self.assertEqual([p for p in over(pad.centre, inside, 0.0, 0.5) if self.LAYOUT.open_ground(p)], [])

    def test_the_scatter_is_the_planet_s(self):
        pieces = scenery(self.LAYOUT)
        self.assertEqual({kind(piece) for piece in pieces}, set(self.SCATTER))
        for piece in pieces:
            self.assertEqual(piece.asset, self.SCATTER[kind(piece)])
        names = [thing.name for thing in self.LAYOUT.pieces + self.LAYOUT.spots]
        self.assertEqual(len(names), len(set(names)))

    def test_the_signs_face_the_runway(self):
        """A sign's front, its +Z, turns to the runway's centre."""
        runway = named(self.LAYOUT, "Runway").at
        signs = [piece for piece in scenery(self.LAYOUT) if piece.asset == "neon_sign"]
        self.assertEqual(len(signs), self.SIGNS)
        for sign in signs:
            to_runway = (runway[0] - sign.at[0], runway[1] - sign.at[1])
            front = heading(sign.yaw)
            with self.subTest(sign=sign.name):
                self.assertAlmostEqual((front[0] * to_runway[0] + front[1] * to_runway[1]) / math.hypot(*to_runway),
                                       1.0, places=9)

    def test_solid_props_stand_on_gentle_mesh(self):
        """The mesh under a solid prop's footprint rises or falls at most its asset's span: a sign's 4 m stand off
        the plateau's side, and a coral's head breaks the surface."""
        solid = [piece for piece in scenery(self.LAYOUT) if piece.asset in self.SOLID]
        self.assertGreater(len(solid), 20)
        for piece in solid:
            ys = [self.mesh(p) for p in disc(piece.at, self.FOOTPRINT[kind(piece)])]
            with self.subTest(piece=piece.name):
                self.assertLessEqual(max(ys) - min(ys), self.SOLID[piece.asset])

    def test_no_prop_stands_by_a_drop(self):
        """No mesh within 3 m of a prop lies more than 1.5 m below the prop's own: not an island's shore, the reef's
        wall, the crevasse's cliff or the canyon's rim."""
        props = [piece for piece in scenery(self.LAYOUT) if piece.asset not in self.BY_DROPS]
        self.assertGreater(len(props), 20)
        for piece in props:
            drop = self.mesh(piece.at) - min(self.mesh(p) for p in disc(piece.at, 3.0))
            with self.subTest(piece=piece.name):
                self.assertLessEqual(drop, 1.5)

    def test_solid_props_keep_to_the_edges_of_open_ground(self):
        solid = [piece for piece in scenery(self.LAYOUT) if piece.asset in self.SOLID]
        self.assertGreater(len(solid), 20)
        for piece in solid:
            around = [(piece.at[0] + r * math.cos(math.radians(a)), piece.at[1] + r * math.sin(math.radians(a)))
                      for r in steps(0.0, 6.0, 1.0) for a in range(0, 360, 10)]
            with self.subTest(piece=piece.name):
                self.assertFalse(all(self.LAYOUT.open_ground(p) for p in around))

    def test_at_most_200_instances(self):
        self.assertLessEqual(1 + len(self.LAYOUT.pieces), 200)
