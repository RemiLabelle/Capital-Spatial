"""CRAP scores for the C# under unit-tests, the way crapper scores other languages (crapper does not read C#).

    py -3.12 tools/crap.py [--threshold 10] [--godot <Godot console executable>]
                           [--test <res path>]... [--namespace <prefix>]...      (run from unit-tests/)

Runs the tests with coverlet, reads its Cobertura report and prints every method, worst first:
CRAP = CC^2 * (1 - coverage)^3 + CC. CC is coverlet's per-method complexity (branch points + 1, counted in IL);
coverage is the lower of the method's line and branch rates. Exits 2 when a score is above the threshold.

--godot also scores the HUD's Godot-side C# (scripts/hud, the model aside): it builds the game, instruments its
assembly with coverlet.console and runs tests/hud_test.gd headless under it. Coverlet instruments the neighbours of
the assembly it is given, so a throwaway copy of HudModel.dll stands beside the game's as that anchor.
--test (repeatable, default res://tests/hud_test.gd) names the tests to run; with several, coverlet runs once per
test and each method is scored by its best coverage across the runs. --namespace (repeatable, default
CapitalSpatial.Hud.) names the class prefixes kept. Any test other than the HUD's runs with --fixed-fps 60.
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


HUD_TEST = "res://tests/hud_test.gd"


def godot_args(test: str) -> str:
    """The Godot command line of a test: the HUD's as it always was, every other test with fixed steps."""
    fixed = "" if test == HUD_TEST else "--fixed-fps 60 "
    return f'--headless --path "{GAME}" {fixed}-s {test}'


def build_game() -> None:
    subprocess.run(["dotnet", "build", str(GAME / "Nouveau projet de jeu.sln"), "-nologo", "-v", "q"], check=True)


def run_godot_coverage(godot: str, test: str, report: pathlib.Path) -> pathlib.Path:
    anchor = GAME_BIN / "zz_coverage_anchor.dll"
    shutil.copy(next(pathlib.Path("HudModel/bin").rglob("HudModel.dll")), anchor)
    try:
        subprocess.run(["dotnet", "coverlet", str(anchor), "--target", godot,
                        "--targetargs", godot_args(test),
                        "--format", "cobertura", "--output", str(report),
                        "--exclude-by-file", "**/*.generated.cs"],
                       check=True)
    finally:
        anchor.unlink(missing_ok=True)
    return report


HUD = "CapitalSpatial.Hud."
MODEL = "CapitalSpatial.Hud.Model."


def is_godot_side(class_name: str, prefixes=(HUD,)) -> bool:
    """The game's assembly holds the routes and the model too: the model is scored from the unit tests."""
    return class_name.startswith(tuple(prefixes)) and not class_name.startswith(MODEL)


def methods(report: pathlib.Path, keep=lambda class_name: True):
    for cls in ET.parse(report).getroot().iter("class"):
        if not keep(cls.get("name")):
            continue
        for method in cls.iter("method"):
            coverage = min(float(method.get("line-rate")), float(method.get("branch-rate")))
            complexity = int(method.get("complexity"))
            name = f"{cls.get('name')}.{method.get('name')}"
            yield crap(complexity, coverage), complexity, coverage, name


def best_coverage(rows):
    """One row per method: the best coverage any run reached (rows are (crap, cc, coverage, name) from every run)."""
    best = {}
    for _, complexity, coverage, name in rows:
        if name not in best or coverage > best[name][1]:
            best[name] = (complexity, coverage)
    return [(crap(cc, cov), cc, cov, name) for name, (cc, cov) in best.items()]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--threshold", type=float, default=10.0)
    parser.add_argument("--godot", help="the Godot console executable: also score the Godot-side C# under the tests")
    parser.add_argument("--test", action="append", help=f"a Godot test to run under coverlet (default {HUD_TEST})")
    parser.add_argument("--namespace", action="append", help=f"a class-name prefix to score (default {HUD})")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        rows = list(methods(run_coverage(pathlib.Path(tmp))))
        if args.godot:
            build_game()
            prefixes = args.namespace or [HUD]
            godot_rows = []
            for number, test in enumerate(args.test or [HUD_TEST]):
                report = run_godot_coverage(args.godot, test, pathlib.Path(tmp) / f"godot{number}.cobertura.xml")
                godot_rows += methods(report, lambda name: is_godot_side(name, prefixes))
            rows += best_coverage(godot_rows)
        rows.sort(reverse=True)
    print(f"{'CRAP':>7} {'CC':>4} {'cov':>5}  method")
    for score, complexity, coverage, name in rows:
        print(f"{score:7.1f} {complexity:4d} {coverage:5.0%}  {name}")
    worst = rows[0][0] if rows else 0.0
    print(f"{len(rows)} methods, worst {worst:.1f}, threshold {args.threshold}")
    return 2 if worst > args.threshold else 0


if __name__ == "__main__":
    sys.exit(main())
