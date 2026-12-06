import tempfile
import unittest
from pathlib import Path

from settlement_kit.godot_files import asset_dir, current_header, icon_import_settings, import_settings, wrapper_scene
from settlement_kit.model import AssetSpec, Collision, Folder, Marker, Model, Planet

DOCK = AssetSpec("receiving_dock", Folder.BUILDINGS, (8, 8), 8, 0, 3000, ("LandingSpot",), Collision.BOXES)
SPOT = Marker("LandingSpot", (0, 0, 0.4), (0, 0, -1), "The capsule lands \"here\".")
MODEL = Model(DOCK, Planet.EVE, (), (SPOT,), ())
GODOT_WROTE = """[remap]

importer="scene"
importer_version=1
type="PackedScene"
uid="uid://d1p0tefget4c1"
path="res://.godot/imported/receiving_dock_eve.glb-c2ef.scn"

[deps]

source_file="res://assets/buildings/receiving_dock/receiving_dock_eve.glb"

[params]

nodes/root_name="SomethingElse"
meshes/ensure_tangents=true
meshes/generate_lods=true
meshes/light_baking=1
gltf/embedded_image_handling=1
"""


GODOT_WROTE_ICON = """[remap]

importer="texture"
type="CompressedTexture2D"
uid="uid://abc"
path="res://.godot/imported/iron.png-5f1e.ctex"
metadata={
"vram_texture": false
}

[deps]

source_file="res://assets/ui/resource_icons/iron.png"
dest_files=["res://.godot/imported/iron.png-5f1e.ctex"]

[params]

compress/mode=0
mipmaps/generate=false
mipmaps/limit=-1
"""


class IconImportTest(unittest.TestCase):
    def test_a_first_icon_import_asks_for_mipmaps(self):
        text = icon_import_settings("iron")
        self.assertIn('importer="texture"\n', text)
        self.assertIn('type="CompressedTexture2D"\n', text)
        self.assertIn('source_file="res://assets/ui/resource_icons/iron.png"\n', text)
        self.assertTrue(text.endswith("mipmaps/generate=true\n"), text)
        self.assertLess(text.index("[params]"), text.index("mipmaps/generate=true"))

    def test_a_rebuild_keeps_what_godot_wrote_in_an_icon_import(self):
        text = icon_import_settings("iron", GODOT_WROTE_ICON)
        self.assertEqual(text, GODOT_WROTE_ICON.replace("mipmaps/generate=false", "mipmaps/generate=true"))

    def test_setting_an_icon_import_twice_changes_nothing(self):
        once = icon_import_settings("iron", GODOT_WROTE_ICON)
        self.assertEqual(icon_import_settings("iron", once), once)


class GodotFilesTest(unittest.TestCase):
    def test_files_live_in_the_asset_folder(self):
        self.assertEqual(asset_dir(Path("game"), MODEL), Path("game/assets/buildings/receiving_dock"))

    def test_a_first_import_names_the_root_and_keeps_the_mesh_and_palette_whole(self):
        text = import_settings(MODEL)
        self.assertIn("source_file=\"res://assets/buildings/receiving_dock/receiving_dock_eve.glb\"", text)
        for line in ("nodes/root_name=\"ReceivingDockEve\"", "meshes/force_disable_compression=true",
                     "gltf/embedded_image_handling=3", "meshes/ensure_tangents=false", "meshes/generate_lods=false"):
            self.assertIn(line + "\n", text)

    def test_a_later_import_keeps_what_godot_wrote_and_sets_ours(self):
        text = import_settings(MODEL, GODOT_WROTE)
        self.assertIn("uid=\"uid://d1p0tefget4c1\"\n", text)
        self.assertIn("meshes/light_baking=1\n", text)
        self.assertIn("nodes/root_name=\"ReceivingDockEve\"\n", text)
        self.assertIn("meshes/ensure_tangents=false\n", text)
        self.assertIn("gltf/embedded_image_handling=3\n", text)
        self.assertIn("meshes/force_disable_compression=true\n", text)
        self.assertNotIn("SomethingElse", text)
        self.assertEqual(text.count("nodes/root_name"), 1)

    def test_setting_our_import_twice_changes_nothing(self):
        once = import_settings(MODEL, GODOT_WROTE)
        self.assertEqual(import_settings(MODEL, once), once)

    def test_our_settings_stay_where_godot_put_them(self):
        lines = import_settings(MODEL, GODOT_WROTE).splitlines()
        self.assertEqual(lines[lines.index("[params]") + 2], "nodes/root_name=\"ReceivingDockEve\"")
        self.assertEqual(lines[lines.index("[params]") + 3], "meshes/ensure_tangents=false")
        self.assertEqual(lines[lines.index("[params]") + 6], "gltf/embedded_image_handling=3")
        self.assertEqual(lines[-1], "meshes/force_disable_compression=true")

    def test_the_wrapper_puts_the_solid_in_its_group(self):
        ground = AssetSpec("ground", Folder.SURFACE, (8, 8), 4, -1, 3000, (), Collision.MESH, group="ground")
        text = wrapper_scene(Model(ground, Planet.EVE, ()))
        self.assertIn("[node name=\"Solid\" parent=\"GroundEve\" groups=[\"ground\"]]\n", text)
        self.assertNotIn("Solid", wrapper_scene(MODEL))

    def test_the_wrapper_instances_the_model_and_documents_its_markers(self):
        text = wrapper_scene(MODEL)
        self.assertTrue(text.startswith("[gd_scene format=3]\n"))
        self.assertIn("path=\"res://assets/buildings/receiving_dock/receiving_dock_eve.glb\" id=\"1_model\"", text)
        self.assertIn("[node name=\"ReceivingDockEve\" instance=ExtResource(\"1_model\")]", text)
        self.assertIn("[node name=\"LandingSpot\" parent=\"ReceivingDockEve\"]\n"
                      "editor_description = \"The capsule lands \\\"here\\\".\"", text)

    def test_an_undocumented_marker_gets_no_description(self):
        quiet = Model(DOCK, Planet.EVE, (), (Marker("LandingSpot", (0, 0, 0)),), ())
        self.assertNotIn("editor_description", wrapper_scene(quiet))

    def test_the_wrapper_keeps_the_uid_godot_gave_it(self):
        header = "[gd_scene format=3 uid=\"uid://abc\"]"
        self.assertTrue(wrapper_scene(MODEL, header).startswith(header + "\n"))
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "dock.tscn"
            self.assertIsNone(current_header(path))
            path.write_text(wrapper_scene(MODEL, header), encoding="utf-8")
            self.assertEqual(current_header(path), header)
            path.write_text("garbage\n", encoding="utf-8")
            self.assertIsNone(current_header(path))


if __name__ == "__main__":
    unittest.main()
