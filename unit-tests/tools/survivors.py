"""Lists the mutants Stryker.NET left alive, one line each, from its newest JSON report.

    dotnet stryker; py -3.12 tools/survivors.py      (run from unit-tests/)

Prints file:line, the status (Survived or NoCoverage), the mutator and the replacement code. Exits 2 when any is left.
"""
import json
import pathlib
import sys

ALIVE = {"Survived", "NoCoverage"}


def newest_report() -> pathlib.Path:
    return max(pathlib.Path("StrykerOutput").glob("*/reports/mutation-report.json"), key=lambda p: p.stat().st_mtime)


def main() -> int:
    report = json.loads(newest_report().read_text(encoding="utf-8"))
    alive = []
    for path, entry in sorted(report["files"].items()):
        source = entry["source"].splitlines()
        for mutant in entry["mutants"]:
            if mutant["status"] in ALIVE:
                line = mutant["location"]["start"]["line"]
                alive.append((pathlib.Path(path).name, line, mutant["status"], mutant["mutatorName"],
                              mutant.get("replacement", "").replace("\n", " ")[:70], source[line - 1].strip()[:70]))
    for name, line, status, mutator, replacement, code in alive:
        print(f"{name}:{line} {status} {mutator}: `{code}` -> `{replacement}`")
    print(f"{len(alive)} alive")
    return 2 if alive else 0


if __name__ == "__main__":
    sys.exit(main())
