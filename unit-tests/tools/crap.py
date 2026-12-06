"""CRAP scores for the C# under unit-tests, the way crapper scores other languages (crapper does not read C#).

    py -3.12 tools/crap.py [--threshold 10] [--godot <Godot console executable>]      (run from unit-tests/)

Runs the tests with coverlet, reads its Cobertura report and prints every method, worst first:
CRAP = CC^2 * (1 - coverage)^3 + CC. CC is coverlet's per-method complexity (branch points + 1, counted in IL);
coverage is the lower of the method's line and branch rates. Exits 2 when a score is above the threshold.

--godot also scores the HUD's Godot-side C# (scripts/hud, the model aside): it builds the game, instruments its
assembly with coverlet.console and runs tests/hud_test.gd headless under it. Coverlet instruments the neighbours of
the assembly it is given, so a throwaway copy of HudModel.dll stands beside the game's as that anchor.
"""
import argparse
import pathlib
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


def crap(complexity: int, coverage: float) -> float:
    return complexity * complexity * (1.0 - coverage) ** 3 + complexity


def run_coverage(out_dir: pathlib.Path) -> pathlib.Path:
    subprocess.run(["dotnet", "test", "-nologo", "-v", "q", "--collect:XPlat Code Coverage",
                    "--settings", "coverage.runsettings", "--results-directory", str(out_dir)], check=True)
    return next(out_dir.rglob("coverage.cobertura.xml"))


GAME = pathlib.Path("../nouveau-projet-de-jeu").resolve()
GAME_BIN = GAME / ".godot/mono/temp/bin/Debug"


def run_godot_coverage(godot: str, out_dir: pathlib.Path) -> pathlib.Path:
    subprocess.run(["dotnet", "build", str(GAME / "Nouveau projet de jeu.sln"), "-nologo", "-v", "q"], check=True)
    anchor = GAME_BIN / "zz_coverage_anchor.dll"
    shutil.copy(next(pathlib.Path("HudModel/bin").rglob("HudModel.dll")), anchor)
    report = out_dir / "godot.cobertura.xml"
    try:
        subprocess.run(["dotnet", "coverlet", str(anchor), "--target", godot,
                        "--targetargs", f'--headless --path "{GAME}" -s res://tests/hud_test.gd',
                        "--format", "cobertura", "--output", str(report),
                        "--exclude-by-file", "**/*.generated.cs"],
                       check=True)
    finally:
        anchor.unlink(missing_ok=True)
    return report


HUD = "CapitalSpatial.Hud."
MODEL = "CapitalSpatial.Hud.Model."


def is_godot_side_hud(class_name: str) -> bool:
    """The game's assembly holds the routes and the model too: the model is scored from the unit tests."""
    return class_name.startswith(HUD) and not class_name.startswith(MODEL)


def methods(report: pathlib.Path, keep=lambda class_name: True):
    for cls in ET.parse(report).getroot().iter("class"):
        if not keep(cls.get("name")):
            continue
        for method in cls.iter("method"):
            coverage = min(float(method.get("line-rate")), float(method.get("branch-rate")))
            complexity = int(method.get("complexity"))
            name = f"{cls.get('name')}.{method.get('name')}"
            yield crap(complexity, coverage), complexity, coverage, name


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--threshold", type=float, default=10.0)
    parser.add_argument("--godot", help="the Godot console executable: also score scripts/hud under tests/hud_test.gd")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        rows = list(methods(run_coverage(pathlib.Path(tmp))))
        if args.godot:
            rows += methods(run_godot_coverage(args.godot, pathlib.Path(tmp)), is_godot_side_hud)
        rows.sort(reverse=True)
    print(f"{'CRAP':>7} {'CC':>4} {'cov':>5}  method")
    for score, complexity, coverage, name in rows:
        print(f"{score:7.1f} {complexity:4d} {coverage:5.0%}  {name}")
    worst = rows[0][0] if rows else 0.0
    print(f"{len(rows)} methods, worst {worst:.1f}, threshold {args.threshold}")
    return 2 if worst > args.threshold else 0


if __name__ == "__main__":
    sys.exit(main())
