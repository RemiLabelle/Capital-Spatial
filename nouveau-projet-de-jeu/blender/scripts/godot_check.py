"""Imports the project in Godot, then runs the settlement scene test on some assets, one caller at a time.

    python godot_check.py house port_boat

Several builders may call it together: Godot's import writes one shared cache, so a lock folder makes the calls
take turns. Godot is $GODOT, or the console build next to the project's usual one. Quits with Godot's test code.
"""
from __future__ import annotations

import os
import subprocess
import sys
import time
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent.parent
GODOT = os.environ.get("GODOT", r"C:\Users\Remi\Downloads\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe")
TEST = "tests/building_models_test.gd"
LOCK = PROJECT / ".godot" / "settlement_check.lock"


def commands(godot: str, project: Path, assets: list[str]) -> tuple[list[str], list[str]]:
    base = [godot, "--headless", "--path", str(project)]
    return base + ["--import"], base + ["-s", TEST, "--", *assets]


class Lock:
    """A folder only one caller can create; the others try again every `poll` seconds, for up to `wait`."""

    def __init__(self, path: Path, wait: float = 900.0, poll: float = 2.0):
        self.path, self.wait, self.poll = path, wait, poll

    def acquire(self) -> bool:
        deadline = time.monotonic() + self.wait
        while True:
            try:
                self.path.mkdir(parents=True)
                return True
            except FileExistsError:
                if time.monotonic() >= deadline:
                    return False
                time.sleep(self.poll)

    def release(self) -> None:
        self.path.rmdir()


def main(assets: list[str], run=subprocess.run, lock: Lock | None = None, godot: str = GODOT,
         project: Path = PROJECT) -> int:
    lock = lock or Lock(LOCK)
    if not lock.acquire():
        print("Another Godot check held the lock for 15 minutes; try again.")
        return 2
    try:
        imports, test = commands(godot, project, assets)
        run(imports, capture_output=True)
        return run(test).returncode
    finally:
        lock.release()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
