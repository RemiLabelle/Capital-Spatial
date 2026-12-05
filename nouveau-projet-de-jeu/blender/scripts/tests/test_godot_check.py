import tempfile
import unittest
from pathlib import Path

from godot_check import Lock, commands


class GodotCheckTest(unittest.TestCase):
    def test_it_imports_then_tests_only_the_assets_asked(self):
        imports, test = commands("godot.exe", Path("game"), ["house", "port"])
        self.assertEqual(imports, ["godot.exe", "--headless", "--path", "game", "--import"])
        self.assertEqual(test, ["godot.exe", "--headless", "--path", "game", "-s", "tests/building_models_test.gd",
                                "--", "house", "port"])

    def test_one_holder_at_a_time(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "godot.lock"
            first = Lock(path, wait=0.0)
            self.assertTrue(first.acquire())
            self.assertFalse(Lock(path, wait=0.0).acquire())
            first.release()
            second = Lock(path, wait=0.0)
            self.assertTrue(second.acquire())
            second.release()
            self.assertFalse(path.exists())


if __name__ == "__main__":
    unittest.main()
