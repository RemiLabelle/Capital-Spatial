"""Mutation testing of the HUD's Godot-side C#, which Stryker.NET cannot run: its tests run inside Godot.

    py -3.12 tools/godot_mutants.py --godot <Godot console executable> [--report <file>] [--test <res path>]... [files...]
    (run from unit-tests/; default file: the presenter, scripts/hud/Hud.cs; default test: res://tests/hud_test.gd)

Each mutant is one operator at one place: a comparison or logical operator flipped, true and false swapped, a « ! »
dropped, or a call statement removed. For each, the file is rewritten, the game built and tests/hud_test.gd run
headless (every --test, a mutant is killed when any fails); a mutant the tests still pass is a survivor. A test
other than the HUD's runs with --fixed-fps 60. The file is restored after every mutant (git holds it too).
About half a minute per mutant. Exits 2 when any mutant survives.
"""
import argparse
import pathlib
import re
import subprocess
import sys

GAME = pathlib.Path("../nouveau-projet-de-jeu").resolve()
OPERATORS = [
    (r"==", "!="), (r"!=", "=="), (r"&&", "||"), (r"\|\|", "&&"),
    (r"\btrue\b", "false"), (r"\bfalse\b", "true"),
    (r" < ", " >= "), (r" > ", " <= "), (r" <= ", " > "), (r" >= ", " < "),
    (r"!(?=[A-Za-z_(])", ""),
]
CALL = re.compile(r"^(\s*)[A-Za-z_][\w.]*\(.*\);\s*$")
SKIP = re.compile(r"^\s*(//|using |\[|namespace )|\+=|-=")


def mutants(lines: list[str]):
    """(line index, description, mutated line) for every mutant of the file."""
    for i, line in enumerate(lines):
        if SKIP.search(line):
            continue
        for pattern, replacement in OPERATORS:
            for match in re.finditer(pattern, line):
                mutated = line[:match.start()] + replacement + line[match.end():]
                yield i, f"{match.group()!r} -> {replacement!r}", mutated
        if CALL.match(line):
            ending = line[len(line.rstrip("\r\n")):]
            yield i, "call removed", CALL.match(line).group(1) + ";" + ending


HUD_TEST = "res://tests/hud_test.gd"
RERUNS = 2


def command(godot: str, test: str) -> list[str]:
    """The Godot command line of a test: the HUD's as it always was, every other test with fixed steps."""
    fixed = [] if test == HUD_TEST else ["--fixed-fps", "60"]
    return [godot, "--headless", "--path", str(GAME), *fixed, "-s", test]


def passes(godot: str, tests: list[str]) -> bool | None:
    """True when the tests pass, False when they fail, None when the mutant does not compile."""
    build = subprocess.run(["dotnet", "build", str(GAME / "Nouveau projet de jeu.sln"), "-nologo", "-v", "q"],
                           capture_output=True)
    if build.returncode != 0:
        return None
    for test in tests:
        try:
            returncode = verdict(godot, test)
        except subprocess.TimeoutExpired:
            return False
        if returncode != 0:
            return False
    return True


def verdict(godot: str, test: str) -> int:
    """The test's exit code: 0 passed, 1 failed (the cutscene harness's verdicts). Any other code is a crash of the
    Godot process (a GC finalizer race in the C# bindings sometimes kills it): it is run again, up to RERUNS times, so
    that a crash is not taken for a failed assertion."""
    for _ in range(1 + RERUNS):
        returncode = subprocess.run(command(godot, test), capture_output=True, timeout=240).returncode
        if returncode in (0, 1):
            break
    return returncode


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    parser.add_argument("--report", default="godot-mutants.txt")
    parser.add_argument("--test", action="append", help=f"a Godot test to run per mutant (default {HUD_TEST})")
    parser.add_argument("files", nargs="*", default=[str(GAME / "scripts/hud/Hud.cs")])
    args = parser.parse_args()
    tests = args.test or [HUD_TEST]
    survivors, killed, broken = [], 0, 0
    with open(args.report, "w", encoding="utf-8") as report:
        for name in args.files:
            path = pathlib.Path(name)
            original = path.read_bytes()  # bytes: the file goes back exactly, line endings included
            lines = original.decode("utf-8").splitlines(keepends=True)
            try:
                for i, what, mutated in mutants(lines):
                    path.write_bytes("".join(lines[:i] + [mutated] + lines[i + 1:]).encode("utf-8"))
                    result = passes(args.godot, tests)
                    status = {True: "SURVIVED", False: "killed", None: "no build"}[result]
                    killed += result is False
                    broken += result is None
                    if result:
                        survivors.append(f"{path.name}:{i + 1} {what}: {lines[i].strip()}")
                    report.write(f"{status}  {path.name}:{i + 1} {what}: {lines[i].strip()}\n")
                    report.flush()
            finally:
                path.write_bytes(original)
        passes(args.godot, tests)  # leave the game built from the real sources
        summary = f"{killed} killed, {len(survivors)} survived, {broken} did not build"
        report.write(summary + "\n")
    print("\n".join(survivors))
    print(summary)
    return 2 if survivors else 0


if __name__ == "__main__":
    sys.exit(main())
