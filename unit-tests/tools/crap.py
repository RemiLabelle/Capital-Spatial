"""CRAP scores for the C# under unit-tests, the way crapper scores other languages (crapper does not read C#).

    py -3.12 tools/crap.py [--threshold 10]      (run from unit-tests/)

Runs the tests with coverlet, reads its Cobertura report and prints every method, worst first:
CRAP = CC^2 * (1 - coverage)^3 + CC. CC is coverlet's per-method complexity (branch points + 1, counted in IL);
coverage is the lower of the method's line and branch rates. Exits 2 when a score is above the threshold.
"""
import argparse
import pathlib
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


def methods(report: pathlib.Path):
    for cls in ET.parse(report).getroot().iter("class"):
        for method in cls.iter("method"):
            coverage = min(float(method.get("line-rate")), float(method.get("branch-rate")))
            complexity = int(method.get("complexity"))
            name = f"{cls.get('name')}.{method.get('name')}"
            yield crap(complexity, coverage), complexity, coverage, name


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--threshold", type=float, default=10.0)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        rows = sorted(methods(run_coverage(pathlib.Path(tmp))), reverse=True)
    print(f"{'CRAP':>7} {'CC':>4} {'cov':>5}  method")
    for score, complexity, coverage, name in rows:
        print(f"{score:7.1f} {complexity:4d} {coverage:5.0%}  {name}")
    worst = rows[0][0] if rows else 0.0
    print(f"{len(rows)} methods, worst {worst:.1f}, threshold {args.threshold}")
    return 2 if worst > args.threshold else 0


if __name__ == "__main__":
    sys.exit(main())
