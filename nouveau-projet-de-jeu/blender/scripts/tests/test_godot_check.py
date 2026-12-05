import contextlib
import io
import tempfile
import threading
import time
import unittest
from pathlib import Path
from types import SimpleNamespace

from godot_check import Lock, commands, main


class GodotCheckTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.path = Path(self.folder.name) / "nested" / "godot.lock"

    def tearDown(self):
        self.folder.cleanup()

    def test_it_imports_then_tests_only_the_assets_asked(self):
        imports, test = commands("godot.exe", Path("game"), ["house", "port"])
        self.assertEqual(imports, ["godot.exe", "--headless", "--path", "game", "--import"])
        self.assertEqual(test, ["godot.exe", "--headless", "--path", "game", "-s", "tests/building_models_test.gd",
                                "--", "house", "port"])

    def test_one_holder_at_a_time(self):
        first = Lock(self.path, wait=0.0)
        self.assertTrue(first.acquire())
        self.assertFalse(Lock(self.path, wait=0.0).acquire())
        first.release()
        second = Lock(self.path, wait=0.0)
        self.assertTrue(second.acquire())
        second.release()
        self.assertFalse(self.path.exists())

    def test_a_caller_waits_its_turn(self):
        holder = Lock(self.path)
        holder.acquire()
        threading.Timer(0.05, holder.release).start()
        self.assertTrue(Lock(self.path, wait=5.0, poll=0.01).acquire())

    def test_a_caller_gives_up_after_its_wait(self):
        Lock(self.path).acquire()
        start = time.monotonic()
        self.assertFalse(Lock(self.path, wait=0.05, poll=0.01).acquire())
        self.assertGreaterEqual(time.monotonic() - start, 0.05)

    def run_main(self, code, held=False):
        calls = []

        def run(command, **options):
            calls.append((command, options))
            return SimpleNamespace(returncode=code)

        if held:
            Lock(self.path).acquire()
        said = io.StringIO()
        with contextlib.redirect_stdout(said):
            result = main(["house"], run=run, lock=Lock(self.path, wait=0.0), godot="godot.exe", project=Path("game"))
        self.said = said.getvalue()
        return result, calls

    def test_the_check_hides_the_import_and_returns_the_test_result(self):
        result, calls = self.run_main(3)
        self.assertEqual(result, 3)
        self.assertEqual([c[0][-1] for c in calls], ["--import", "house"])
        self.assertEqual(calls[0][1], {"capture_output": True})
        self.assertFalse(self.path.exists())

    def test_the_check_runs_nothing_when_the_lock_stays_held(self):
        result, calls = self.run_main(0, held=True)
        self.assertEqual((result, calls), (2, []))
        self.assertIn("Another Godot check held the lock", self.said)


if __name__ == "__main__":
    unittest.main()
