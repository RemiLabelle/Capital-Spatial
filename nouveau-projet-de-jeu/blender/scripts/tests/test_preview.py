import math
import unittest

from settlement_kit.mesh_data import loop_uvs, merged
from settlement_kit.model import AssetSpec, Collision, Folder, Model, Planet, Setting
from settlement_kit.palette import Slot, uv
from settlement_kit.preview import EYE_HEIGHT, figure_feet, stage, views
from settlement_kit.shapes import block, box


def asset(setting=Setting.LAND, lowest=0.0):
    return AssetSpec("hut", Folder.BUILDINGS, (4.0, 6.0), 5.0, lowest, 100, (), Collision.BOXES, setting)


HUT = Model(asset(), Planet.EVE, (block("body", (-2, -3, 0), (2, 3, 4), Slot.WHITE),))


class PreviewTest(unittest.TestCase):
    def test_on_land_there_is_only_ground_under_the_lot(self):
        (land,) = stage(asset())
        self.assertEqual((land.name, land.material), ("Land", "ground"))
        self.assertEqual(land.centre[2] + land.size[2] / 2, 0.0)
        self.assertLess(land.centre[1] - land.size[1] / 2, -30)
        self.assertGreater(land.centre[1] + land.size[1] / 2, 30)

    def test_at_the_shore_the_land_stops_at_the_lot_centre_and_the_sea_lies_half_a_metre_down(self):
        land, seabed, water = stage(asset(Setting.SHORE, -2.5))
        self.assertEqual(land.centre[1] + land.size[1] / 2, 0.0)
        self.assertEqual(land.centre[2] + land.size[2] / 2, 0.0)
        self.assertAlmostEqual(water.centre[2], -0.51)
        self.assertEqual(water.material, "water")
        self.assertAlmostEqual(seabed.centre[2], -2.65)

    def test_afloat_the_water_is_at_the_pivot_and_the_ground_under_the_keel(self):
        land, _, water = stage(asset(Setting.WATER, -0.6))
        self.assertAlmostEqual(land.centre[2] + land.size[2] / 2, -0.65)
        self.assertAlmostEqual(water.centre[2], -0.01)

    def test_a_model_that_is_the_ground_stands_on_no_stage(self):
        """The stage's land would hide all of it under its top, the seabed, the lagoon and the reg."""
        self.assertEqual(stage(asset(Setting.GROUND, -40.0)), [])

    def test_the_figure_stands_at_the_front_left_corner_of_the_lot(self):
        self.assertEqual(figure_feet(asset()), (-2.6, -2.7))

    def test_the_front_view_is_at_a_colonists_eye_and_the_top_view_sees_the_whole_lot(self):
        cameras = views(HUT)
        self.assertEqual(set(cameras), {"front", "back", "top"})
        front, back, top = cameras["front"], cameras["back"], cameras["top"]
        self.assertEqual(front.location[2], EYE_HEIGHT)
        self.assertLess(front.location[0], 0)
        self.assertLess(front.location[1], -3)
        self.assertEqual(front.target, (0.0, 0.0, 1.6))
        self.assertEqual(front.ortho, 0.0)
        self.assertGreater(back.location[1], 3)
        self.assertGreater(back.location[2], 4)
        self.assertEqual(top.location, (0.0, 0.0, 24.0))
        self.assertAlmostEqual(top.ortho, 6 * 1.4 + 1.5)

    def test_the_cameras_stand_back_in_proportion_to_the_model(self):
        reach = math.dist(views(HUT)["back"].location, (0.0, 0.0, 1.6))
        self.assertAlmostEqual(reach, 2.6 * math.dist((0, 0, 0), (4, 6, 4)) / 2)

    def test_the_cameras_aim_at_the_middle_of_a_model_off_the_pivot(self):
        shed = Model(asset(), Planet.EVE, (block("shed", (0, 0, 0), (4, 6, 4), Slot.WHITE),))
        front = views(shed)["front"]
        self.assertEqual(front.target, (2.0, 3.0, 1.6))
        reach = 2.6 * math.dist((0, 0, 0), (4, 6, 4)) / 2
        along = reach / math.hypot(0.55, 1.0)
        self.assertAlmostEqual(front.location[0], 2.0 - 0.55 * along)
        self.assertAlmostEqual(front.location[1], 3.0 - 1.0 * along)

    def test_afloat_the_eye_is_higher_above_the_water(self):
        boat = Model(asset(Setting.WATER, -0.6), None, HUT.parts)
        self.assertGreater(views(boat)["front"].location[2], EYE_HEIGHT)


class MeshDataTest(unittest.TestCase):
    def test_parts_merge_into_one_list_with_their_indices_shifted(self):
        a, b = box("a", (1, 1, 1), Slot.WHITE), box("b", (1, 1, 1), Slot.CYAN).moved(2, 0, 0)
        verts, faces, slots = merged([a, b])
        self.assertEqual(len(verts), 16)
        self.assertEqual(faces[6], tuple(i + 8 for i in b.faces[0]))
        self.assertEqual(slots, list(a.slots) + list(b.slots))

    def test_every_corner_of_a_face_reads_its_slot(self):
        flat = loop_uvs([(0, 1, 2), (0, 2, 3, 1)], [Slot.WHITE, Slot.CYAN])
        self.assertEqual(flat, [*uv(Slot.WHITE)] * 3 + [*uv(Slot.CYAN)] * 4)


if __name__ == "__main__":
    unittest.main()
