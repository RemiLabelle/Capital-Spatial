"""What crap.py and godot_mutants.py share: the HUD's test and the arguments Godot runs a test with."""

HUD_TEST = "res://tests/hud_test.gd"


def fixed_fps_args(test: str) -> list[str]:
    """The HUD's test runs as it always did; every other test runs with fixed steps."""
    return [] if test == HUD_TEST else ["--fixed-fps", "60"]
