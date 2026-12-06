"""Rebuilds the manager's and the taxi driver's .glb from their .blend files, with the export settings of export.py.

    blender -b --factory-startup --python blender/scripts/main_character/build_cast.py -- [manager|driver] [--out DIR]

With no name it builds both. Each .blend is opened here, never saved. Before the driver is exported, every action of
manager.blend that the driver lacks is copied into it in memory (one muted NLA track each, as clips.install does), so
a clip keyed on the manager reaches the driver at the next rebuild. Writes
assets/characters/manager/manager.glb and assets/characters/taxi_driver/taxi_driver.glb, or <name>.glb in DIR.
Prints one PROPORTIONS line per character (bone lengths and standing shoulder height, in metres), and with both
built, whether the driver's differ from the manager's by more than 5 mm.
"""
import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent.parent
sys.path.insert(0, str(HERE))

import acting  # noqa: E402
import acting_checks  # noqa: E402
import acting_registry as registry  # noqa: E402
import bpy  # noqa: E402
import clips  # noqa: E402
import export  # noqa: E402

MANAGER = PROJECT / "blender" / "manager.blend"
CAST = {"manager": (MANAGER, PROJECT / "assets" / "characters" / "manager" / "manager.glb"),
        "driver": (PROJECT / "blender" / "taxi_driver.blend",
                   PROJECT / "assets" / "characters" / "taxi_driver" / "taxi_driver.glb")}
HERO = PROJECT / "blender" / "main_character_business.blend"  # read for the walkers' check only, never saved
# The walkers' pairs: the hero's clip with the manager's (the hero's partner is on his right, the manager's on his left)
WALKERS = (("WalkTalkRight", "WalkListenLeft"), ("WalkListenRight", "WalkTalkLeft"), ("WalkListenRight", "WalkListenLeft"))
# What the two were exported with by hand: morph normals, and the vertex colours that the materials name (floats).
AS_EXPORTED = dict(export_morph_normal=True, export_vertex_color="MATERIAL")
TOLERANCE = 0.005  # metres: the driver's arms and shoulders may differ from the manager's by this much


def proportions(arm):
    """Each arm bone's length and the standing (rest pose) shoulder height, in metres, in the world."""
    world = arm.matrix_world
    values = {}
    for side in ("Left", "Right"):
        for part in ("UpperArm", "LowerArm", "Hand"):
            bone = arm.data.bones[side + part]
            values[side + part] = (world @ bone.tail_local - world @ bone.head_local).length
    heads = [(world @ arm.data.bones[side + "UpperArm"].head_local).z for side in ("Left", "Right")]
    values["ShoulderHeight"] = sum(heads) / 2
    return {key: round(value, 4) for key, value in values.items()}


def copy_missing_actions(arm, source):
    """Copy into the open file every action of `source` that it lacks, installed as clips. Returns their names."""
    with bpy.data.libraries.load(str(source), link=False) as (loaded, target):
        names = [n for n in loaded.actions if n not in bpy.data.actions]
        target.actions = list(names)
    clips.release(source)
    clips.install(arm, names)
    return names


def open_character(name):
    """Open the character's .blend (never saved); the driver gets the manager's actions he lacks. Returns his
    armature, Body and Face."""
    bpy.ops.wm.open_mainfile(filepath=str(CAST[name][0]))
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    if name == "driver":
        copied = copy_missing_actions(arm, MANAGER)
        print(f"CLIPS copied into the driver: {', '.join(copied) if copied else 'none'}")
    return arm, bpy.data.objects["Body"], bpy.data.objects["Face"]


def check(name, run_checks):
    """The acting checks of one character, before anything is exported: returns his `give` snapshot for the pair
    check, and the manager's walkers (placed WALKER_DISTANCE from the hero, on his left) for the walkers' check (and,
    when run_checks, first the character's own checks, which stop the build on a failure)."""
    arm, body, face = open_character(name)
    if run_checks:
        failures, report = acting_checks.run(arm, body, face, name)
        print("\n".join(report))
        if failures:
            raise SystemExit(f"ACTING CHECKS FAILED for {name}, {len(failures)}, e.g. " + "; ".join(failures[:8]))
    snap = {"give": acting_checks.snapshot(arm, body, name, acting.GRIP_LOCAL)}
    if name == "manager":
        snap["walkers"] = acting_checks.walker_snapshot(arm, body, sorted({m for _, m in WALKERS}),
                                                        (-registry.WALKER_DISTANCE, 0.0, 0.0))
    return snap


def hero_walkers():
    """The hero's walkers (WalkTalkRight, WalkListenRight) at the origin, from the .blend that build.py made."""
    if not HERO.exists():
        raise SystemExit(f"{HERO.name} is not built: run build.py business first")
    bpy.ops.wm.open_mainfile(filepath=str(HERO))
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    return acting_checks.walker_snapshot(arm, bpy.data.objects["Body"], sorted({h for h, _ in WALKERS}))


def build(name, out):
    blend, glb = CAST[name]
    arm, _, _ = open_character(name)
    meshes = [o for o in arm.children if o.type == 'MESH']
    target = Path(out) / glb.name if out else glb
    target.parent.mkdir(parents=True, exist_ok=True)
    export.export_glb(target, arm, meshes, **AS_EXPORTED)
    shape = proportions(arm)
    print(f"PROPORTIONS {name} {json.dumps(shape)}")
    print(f"BUILT {name}: {target}, {', '.join(m.name for m in meshes)}, {len(bpy.data.actions)} actions")
    return shape


def main(argv):
    parser = argparse.ArgumentParser(prog="build_cast.py")
    parser.add_argument("which", nargs="?", choices=sorted(CAST))
    parser.add_argument("--out", type=Path, help="write <name>.glb here instead of into assets/")
    args = parser.parse_args(argv)
    names = [args.which] if args.which else list(CAST)
    # every check first, so that a failure leaves the .glb as they were: each character's own, then the pair (the
    # other half of it is read from his .blend when only one is asked for, without its own checks or an export)
    snapshots = {name: check(name, name in names) for name in CAST}
    if len(names) < len(CAST):
        print(f"PAIR check used the other character's .blend as it is ({', '.join(sorted(set(CAST) - set(names)))}):"
              " his own checks and export were not asked for")
    failures, lines = acting_checks.pair_check(snapshots["manager"]["give"], snapshots["driver"]["give"])
    print("\n".join(lines))
    bad, lines = acting_checks.walkers_check(hero_walkers(), snapshots["manager"]["walkers"], WALKERS)
    print("\n".join(lines))
    failures += bad
    if failures:
        raise SystemExit("ACTING CHECKS FAILED for the pair: " + "; ".join(failures[:8]))
    shapes = {name: build(name, args.out) for name in names}
    if len(shapes) == 2:
        worst = max(abs(shapes["driver"][k] - shapes["manager"][k]) for k in shapes["manager"])
        print(f"DRIVER VS MANAGER largest difference {worst * 1000:.1f} mm, "
              f"{'more' if worst > TOLERANCE else 'not more'} than {TOLERANCE * 1000:.0f} mm")


main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
