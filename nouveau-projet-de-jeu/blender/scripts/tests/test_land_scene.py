import math
import re
import tempfile
import unittest
from pathlib import Path

from settlement_kit.godot_files import current_header
from settlement_kit.model import Planet
from settlement_kit.palette import PAINTS, Slot
from surfaces import adam, eve
from surfaces.land_scene import land_path, land_scene
from surfaces.layout import RESOURCES, ground_height
from surfaces.shapes import heading

PROJECT = Path(__file__).resolve().parents[3]
LAYOUTS = (eve.LAYOUT, adam.LAYOUT)
SEA_MATERIAL = "res://assets/surface/sea/sea_material.tres"


class Scene:
    """A .tscn read back: its ext_resources by id, its sub_resources by id and its nodes by path from the root."""

    def __init__(self, text: str):
        self.ext, self.sub, self.nodes, self.order = {}, {}, {}, []
        properties = {}
        for line in text.splitlines():
            if line.startswith("["):
                kind, _, rest = line[1:-1].partition(" ")
                head = dict(re.findall(r'(\w+)=("[^"]*"|\w+\("[^"]*"\)|\S+)', rest))
                properties = {}
                if kind == "ext_resource":
                    self.ext[_unquoted(head["id"])] = (_unquoted(head["type"]), _unquoted(head["path"]))
                    self.order.append(_unquoted(head["id"]))
                elif kind == "sub_resource":
                    self.sub[_unquoted(head["id"])] = (_unquoted(head["type"]), properties)
                elif kind == "node":
                    name, parent = _unquoted(head["name"]), head.get("parent")
                    path = "" if parent is None else name if parent == '"."' else f"{_unquoted(parent)}/{name}"
                    self.nodes[path] = (head, properties)
            elif " = " in line:
                key, value = line.split(" = ", 1)
                properties[key] = value

    def instance(self, path: str) -> str:
        """The res:// path of the scene a node instances."""
        return self.ext[re.fullmatch(r'ExtResource\("([^"]*)"\)', self.nodes[path][0]["instance"]).group(1)][1]

    def transform(self, path: str):
        """The node's axes (the basis's columns) and origin. Godot writes the basis row by row, then the origin."""
        numbers = _numbers(self.nodes[path][1]["transform"])
        rows = numbers[0:3], numbers[3:6], numbers[6:9]
        return tuple(tuple(row[j] for row in rows) for j in range(3)), tuple(numbers[9:12])

    def box(self, path: str):
        """The kind of an Area3D's shape, and the (low, high) corners of its box round the area's origin."""
        _, origin = self.transform(path)
        shape = re.fullmatch(r'SubResource\("([^"]*)"\)', self.nodes[f"{path}/Shape"][1]["shape"]).group(1)
        kind, properties = self.sub[shape]
        size = _numbers(properties["size"])
        return kind, tuple(o - s / 2 for o, s in zip(origin, size)), tuple(o + s / 2 for o, s in zip(origin, size))


def _unquoted(text: str) -> str:
    return text[1:-1] if text.startswith('"') else text


def _numbers(value: str) -> list[float]:
    return [float(v) for v in value[value.index("(") + 1:-1].split(",")]


def _sub_id(reference: str) -> str:
    return re.fullmatch(r'SubResource\("([^"]*)"\)', reference).group(1)


def _node_path(thing) -> str:
    return f"{thing.parent}/{thing.name}" if thing.parent else thing.name


def _axes(yaw: float, lean: float, scale: float):
    """Where a node's X, Y and Z axes point: its +Z turned to the yaw's heading, its up leaned that way by `lean`."""
    hx, hz = heading(yaw)
    cl, sl = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    return tuple(tuple(scale * c for c in axis)
                 for axis in ((hz, 0.0, -hx), (sl * hx, cl, sl * hz), (cl * hx, -sl, cl * hz)))


class LandSceneTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.texts = {layout.planet: land_scene(layout) for layout in LAYOUTS}
        cls.scenes = {planet: Scene(text) for planet, text in cls.texts.items()}

    def assert_close(self, got, wanted, places=4):
        for a, b in zip(got, wanted, strict=True):
            self.assertAlmostEqual(a, b, places=places, msg=f"{got} != {wanted}")

    def test_every_piece_and_spot_is_in_the_scene_where_the_layout_puts_it(self):
        for layout in LAYOUTS:
            scene = self.scenes[layout.planet]
            with self.subTest(planet=layout.planet):
                self.assertEqual(scene.nodes[""][0]["type"], '"Node3D"')
                self.assertEqual(_unquoted(scene.nodes[""][0]["name"]), f"{layout.planet.name.title()}Land")
                self.assertEqual(scene.instance("Ground"),
                                 f"res://assets/surface/ground/ground_{layout.planet.value}.tscn")
                instances = [path for path, (head, _) in scene.nodes.items() if "instance" in head]
                self.assertEqual(len(instances), 1 + len(layout.pieces))
                for piece in layout.pieces:
                    path = _node_path(piece)
                    folder = re.sub(r"_(eve|adam)$", "", piece.asset)
                    self.assertEqual(scene.instance(path), f"res://assets/surface/{folder}/{piece.asset}.tscn")
                    axes, origin = scene.transform(path)
                    self.assert_close(origin, (piece.at[0], ground_height(layout, piece.at), piece.at[1]))
                    for axis, wanted in zip(axes, _axes(piece.yaw, piece.lean, piece.scale), strict=True):
                        self.assert_close(axis, wanted, places=3)
                markers = [path for path, (head, _) in scene.nodes.items() if head.get("type") == '"Marker3D"']
                self.assertEqual(sorted(markers), sorted(_node_path(spot) for spot in layout.spots))
                for spot in layout.spots:
                    axes, origin = scene.transform(_node_path(spot))
                    self.assert_close(origin, (spot.at[0], ground_height(layout, spot.at), spot.at[1]))
                    for axis, wanted in zip(axes, _axes(spot.yaw, 0.0, 1.0), strict=True):
                        self.assert_close(axis, wanted, places=3)
                for group in {thing.parent for thing in layout.pieces + layout.spots} - {""}:
                    self.assertEqual(scene.nodes[group][0]["type"], '"Node3D"')

    def test_every_scene_instanced_is_in_the_project(self):
        for scene in self.scenes.values():
            for _, path in scene.ext.values():
                self.assertTrue((PROJECT / path.removeprefix("res://")).is_file(), path)

    def test_resources_are_declared_once_in_the_order_they_are_first_used(self):
        scene = self.scenes[Planet.EVE]
        used = list(dict.fromkeys(re.findall(r'ExtResource\("([^"]*)"\)', self.texts[Planet.EVE])))
        self.assertEqual(scene.order, used)
        self.assertEqual(used[:4], ["1_ground_eve", "2_sea_material", "3_runway_eve", "4_iron_deposit"])
        for id_ in used:
            k, stem = id_.split("_", 1)
            self.assertEqual(Path(scene.ext[id_][1]).stem, stem)
            self.assertEqual(int(k), used.index(id_) + 1)

    def test_pieces_stand_on_the_mesh_not_the_function(self):
        for layout in LAYOUTS:
            scene = self.scenes[layout.planet]
            apart = 0
            for piece in layout.pieces:
                y = scene.transform(_node_path(piece))[1][1]
                self.assertAlmostEqual(y, ground_height(layout, piece.at), places=4)
                apart += abs(y - layout.height(*piece.at)) > 0.01
            self.assertGreater(apart, 0, f"no piece of {layout.planet} tells the mesh from the function")

    def test_deposits_carry_their_resource(self):
        for layout in LAYOUTS:
            scene = self.scenes[layout.planet]
            found = set()
            for piece in layout.pieces:
                metadata = scene.nodes[_node_path(piece)][1].get("metadata/resource")
                if piece.resource is None:
                    self.assertIsNone(metadata, piece.name)
                else:
                    self.assertEqual(metadata, f'"{piece.resource.value}"')
                    self.assertEqual(piece.parent, "Deposits")
                    found.add(piece.resource)
            self.assertEqual(found, RESOURCES[layout.planet])

    def test_only_eve_has_sea_and_water(self):
        scene = self.scenes[Planet.EVE]
        head, properties = scene.nodes["Sea"]
        self.assertEqual(head["type"], '"MeshInstance3D"')
        self.assert_close(scene.transform("Sea")[1], (0.0, eve.LAYOUT.sea_level, 0.0))
        kind, plane = scene.sub[re.fullmatch(r'SubResource\("([^"]*)"\)', properties["mesh"]).group(1)]
        self.assertEqual(kind, "PlaneMesh")
        self.assert_close(_numbers(plane["size"]), (1000.0, 1000.0))
        material = re.fullmatch(r'ExtResource\("([^"]*)"\)', properties["material_override"]).group(1)
        self.assertEqual(scene.ext[material], ("Material", SEA_MATERIAL))
        self.assertEqual(scene.nodes["Water"][0]["type"], '"Area3D"')
        half, floor = eve.LAYOUT.grid.half, eve.LAYOUT.grid.floor
        kind, low, high = scene.box("Water")
        self.assertEqual(kind, "BoxShape3D")
        self.assert_close(low, (-half, floor, -half))
        self.assert_close(high, (half, eve.LAYOUT.sea_level, half))

        scene = self.scenes[Planet.ADAM]
        self.assertNotIn("Sea", scene.nodes)
        self.assertNotIn("Water", scene.nodes)
        self.assertNotIn(SEA_MATERIAL, self.texts[Planet.ADAM])

    def test_a_plain_of_dunes_runs_from_adam_s_ground_to_the_horizon(self):
        """Four strips tile the ring from the ground's edge out to the sea's half width, level with the ground's edge,
        in the dunes' colour, so the end of the ground never shows."""
        scene, layout = self.scenes[Planet.ADAM], adam.LAYOUT
        half, far = layout.grid.half, 500.0
        self.assertEqual(scene.nodes["Plain"][0]["type"], '"Node3D"')
        strips = sorted(path for path in scene.nodes if path.startswith("Plain/"))
        self.assertEqual(strips, ["Plain/East", "Plain/North", "Plain/South", "Plain/West"])
        dune = PAINTS[Slot.DUNE]
        spans = []
        for path in strips:
            head, properties = scene.nodes[path]
            self.assertEqual(head["type"], '"MeshInstance3D"')
            _, (x, y, z) = scene.transform(path)
            self.assertAlmostEqual(y, layout.plain, places=4)
            kind, plane = scene.sub[_sub_id(properties["mesh"])]
            self.assertEqual(kind, "PlaneMesh")
            size_x, size_z = _numbers(plane["size"])
            spans.append((x - size_x / 2, z - size_z / 2, x + size_x / 2, z + size_z / 2))
            kind, material = scene.sub[_sub_id(properties["material_override"])]
            self.assertEqual(kind, "StandardMaterial3D")
            self.assert_close(_numbers(material["albedo_color"]), (*dune.colour, 1.0))
            self.assertAlmostEqual(float(material["roughness"]), dune.roughness)
        out, edge = half + 0.5, far - 0.5
        for p in ((0.0, -out), (0.0, out), (-out, 0.0), (out, 0.0), (out, out), (-edge, -edge), (edge, 0.0),
                  (0.0, edge)):
            self.assertEqual(sum(x0 <= p[0] <= x1 and z0 <= p[1] <= z1 for x0, z0, x1, z1 in spans), 1, p)
        for p in ((0.0, 0.0), (half - 0.5, half - 0.5), (-half + 0.5, 0.0)):
            self.assertFalse(any(x0 < p[0] < x1 and z0 < p[1] < z1 for x0, z0, x1, z1 in spans), p)
        reach = (min(s[0] for s in spans), min(s[1] for s in spans), max(s[2] for s in spans), max(s[3] for s in spans))
        self.assert_close(reach, (-far, -far, far, far))
        self.assertNotIn("Plain", self.scenes[Planet.EVE].nodes, "Ève's sea runs to the horizon")

    def test_the_play_area_is_120_by_120(self):
        for layout in LAYOUTS:
            scene = self.scenes[layout.planet]
            self.assertEqual(scene.nodes["PlayArea"][0]["type"], '"Area3D"')
            kind, low, high = scene.box("PlayArea")
            self.assertEqual(kind, "BoxShape3D")
            self.assert_close(low, (-60.0, layout.play_bottom, -60.0))
            self.assert_close(high, (60.0, layout.play_top, 60.0))

    def test_writing_twice_gives_the_same_text(self):
        text = self.texts[Planet.ADAM]
        self.assertTrue(text.startswith("[gd_scene"))
        self.assertEqual(land_scene(adam.LAYOUT), text)
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "adam_land.tscn"
            path.write_text(text, encoding="utf-8", newline="\n")
            self.assertEqual(land_scene(adam.LAYOUT, current_header(path)), text)

    def test_the_project_s_land_scenes_are_their_layouts(self):
        """The scenes the game loads are written from the layouts as they are now: every piece, spot and height."""
        for layout in LAYOUTS:
            path = land_path(PROJECT, layout.planet)
            with self.subTest(scene=path.name):
                self.assertEqual(land_scene(layout, current_header(path)), path.read_text(encoding="utf-8"),
                                 f"{path.name} is out of date: build.py --land {layout.planet.value} writes it")

    def test_no_number_is_written_as_minus_zero(self):
        """A piece turned by no yaw has a -0.0 in its basis (the -sin of its yaw); it is written 0.0000."""
        for planet, text in self.texts.items():
            with self.subTest(planet=planet.name):
                self.assertIn("Transform3D(1.0000, 0.0000, 0.0000, 0.0000, 1.0000, 0.0000, 0.0000, 0.0000, 1.0000",
                              text)
                self.assertNotIn("-0.0000", text)

    def test_the_header_is_kept(self):
        self.assertTrue(self.texts[Planet.ADAM].startswith("[gd_scene format=3]\n\n"))
        header = '[gd_scene format=3 uid="uid://b1and"]'
        self.assertTrue(land_scene(adam.LAYOUT, header).startswith(header + "\n\n"))

    def test_each_planet_s_scene_has_its_place(self):
        self.assertEqual(land_path(Path("game"), Planet.EVE), Path("game/assets/surface/eve_land.tscn"))
        self.assertEqual(land_path(Path("game"), Planet.ADAM), Path("game/assets/surface/adam_land.tscn"))


if __name__ == "__main__":
    unittest.main()
