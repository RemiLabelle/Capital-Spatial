"""The build's rule: check each variant, write only the sound ones, report each, fail if any had a problem."""
from __future__ import annotations

import json
from typing import Callable, Iterable

from .model import Model


def run(names: Iterable[str], variants_of: Callable[[str], list[Model]], check: Callable[[Model], list[str]],
        write: Callable[[Model], dict], say: Callable[[str], None]) -> int:
    failed = False
    for name in names:
        for model in variants_of(name):
            problems = check(model)
            failed = failed or bool(problems)
            say("BUILD " + json.dumps({"model": model.name, "problems": problems} if problems else write(model)))
    return 1 if failed else 0
