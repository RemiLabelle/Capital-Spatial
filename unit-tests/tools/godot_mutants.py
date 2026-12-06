"""Mutation testing of the HUD's Godot-side C#, which Stryker.NET cannot run: its tests run inside Godot.

    py -3.12 tools/godot_mutants.py --godot <Godot console executable> [--report <file>] [files...]
    (run from unit-tests/; default file: the presenter, scripts/hud/Hud.cs)

Each mutant is one operator at one place: a comparison or logical operator flipped, true and false swapped, a « ! »
dropped, or a call statement removed. For each, the file is rewritten, the game built and tests/hud_test.gd run
headless; a mutant the tests still pass is a survivor. The file is restored after every mutant (git holds it too).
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


def passes(godot: str) -> bool | None:
    """True when the tests pass, False when they fail, None when the mutant does not compile."""
    build = subprocess.run(["dotnet", "build", str(GAME / "Nouveau projet de jeu.sln"), "-nologo", "-v", "q"],
                           capture_output=True)
    if build.returncode != 0:
        return None
    try:
        run = subprocess.run([godot, "--headless", "--path", str(GAME), "-s", "res://tests/hud_test.gd"],
                             capture_output=True, timeout=240)
    except subprocess.TimeoutExpired:
        return False
    return run.returncode == 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    parser.add_argument("--report", default="godot-mutants.txt")
    parser.add_argument("files", nargs="*", default=[str(GAME / "scripts/hud/Hud.cs")])
    args = parser.parse_args()
    survivors, killed, broken = [], 0, 0
    with open(args.report, "w", encoding="utf-8") as report:
        for name in args.files:
            path = pathlib.Path(name)
            original = path.read_bytes()  # bytes: the file goes back exactly, line endings included
            lines = original.decode("utf-8").splitlines(keepends=True)
            try:
                for i, what, mutated in mutants(lines):
                    path.write_bytes("".join(lines[:i] + [mutated] + lines[i + 1:]).encode("utf-8"))
                    result = passes(args.godot)
                    status = {True: "SURVIVED", False: "killed", None: "no build"}[result]
                    killed += result is False
                    broken += result is None
                    if result:
                        survivors.append(f"{path.name}:{i + 1} {what}: {lines[i].strip()}")
                    report.write(f"{status}  {path.name}:{i + 1} {what}: {lines[i].strip()}\n")
                    report.flush()
            finally:
                path.write_bytes(original)
        passes(args.godot)  # leave the game built from the real sources
        summary = f"{killed} killed, {len(survivors)} survived, {broken} did not build"
        report.write(summary + "\n")
    print("\n".join(survivors))
    print(summary)
    return 2 if survivors else 0


if __name__ == "__main__":
    sys.exit(main())
