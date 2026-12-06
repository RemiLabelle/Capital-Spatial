import math
import unittest
from pathlib import Path

from settlement_kit.icon import ICON_VIEW, MARGIN, OUTLINE_RADIUS, RENDER_SIZE, icon_path, icon_view, picture_point
from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import block

# A box of each shape an icon meets: a squat one, a tall one (the drum, the battery) and a flat one (the plates).
SIZES = {"squat": (0.6, 0.3, 0.4), "tall": (0.2, 0.2, 0.8), "flat": (0.5, 0.4, 0.08)}
SPEC = AssetSpec("thing_icon", Folder.NONE, (1.0, 1.0), 1.0, 0.0, 100, (), Collision.NONE, icon="oil")


def boxed(size, centre=(0.0, 0.0)):
    x, y, z = size
    cx, cy = centre
    return Model(SPEC, None, (block("box", (cx - x / 2, cy - y / 2, 0.0), (cx + x / 2, cy + y / 2, z), Slot.OIL),))


def unit(v):
    size = math.sqrt(sum(c * c for c in v))
    return tuple(c / size for c in v)


def points(model, view):
    return [picture_point(view, corner, RENDER_SIZE) for corner in model.parts[0].verts]


class IconFramingTest(unittest.TestCase):
    def test_the_view_looks_along_the_icon_direction(self):
        view = icon_view(boxed(SIZES["squat"]))
        toward = unit(tuple(a - b for a, b in zip(view.location, view.target)))
        for a, b in zip(toward, unit(ICON_VIEW)):
            self.assertAlmostEqual(a, b)
        self.assertGreater(view.ortho, 0)

    def test_every_corner_stays_inside_the_margin(self):
        margin = RENDER_SIZE * (1 - 1 / MARGIN) / 2 - 1e-6
        for name, size in SIZES.items():
            model = boxed(size, centre=(0.3, -0.2))
            for x, y in points(model, icon_view(model)):
                with self.subTest(box=name, point=(x, y)):
                    self.assertTrue(margin <= x <= RENDER_SIZE - margin)
                    self.assertTrue(margin <= y <= RENDER_SIZE - margin)

    def test_the_model_fills_its_picture_along_its_longer_side(self):
        for name, size in SIZES.items():
            model = boxed(size)
            xs, ys = zip(*points(model, icon_view(model)))
            with self.subTest(box=name):
                self.assertAlmostEqual(max(max(xs) - min(xs), max(ys) - min(ys)), RENDER_SIZE / MARGIN, delta=1e-6)

    def test_the_model_is_centred_in_its_picture(self):
        model = boxed(SIZES["squat"], centre=(0.3, -0.2))
        xs, ys = zip(*points(model, icon_view(model)))
        self.assertAlmostEqual((min(xs) + max(xs)) / 2, RENDER_SIZE / 2, delta=1e-6)
        self.assertAlmostEqual((min(ys) + max(ys)) / 2, RENDER_SIZE / 2, delta=1e-6)

    def test_up_is_up_and_x_runs_right_in_the_picture(self):
        view = icon_view(boxed(SIZES["squat"]))
        cx, cy = picture_point(view, view.target, RENDER_SIZE)
        above = picture_point(view, (view.target[0], view.target[1], view.target[2] + 0.1), RENDER_SIZE)
        right = picture_point(view, (view.target[0] + 0.1, view.target[1], view.target[2]), RENDER_SIZE)
        self.assertLess(above[1], cy)
        self.assertGreater(right[0], cx)

    def test_the_margin_leaves_room_for_the_outline(self):
        self.assertGreater(RENDER_SIZE * (1 - 1 / MARGIN) / 2, OUTLINE_RADIUS + 2)

    def test_an_icon_is_named_by_its_resource(self):
        self.assertEqual(icon_path(Path("p"), "iron"), Path("p/assets/ui/resource_icons/iron.png"))


if __name__ == "__main__":
    unittest.main()
