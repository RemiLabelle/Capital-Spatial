"""Builds the main character from the manager's rig.

    blender -b blender/manager.blend --python blender/scripts/main_character/build.py -- business|astronaut [--renders DIR]

Keeps the manager's skeleton, Face (24 shape keys driven by 8 handles), eyes, ears, hands, neck and clips; sculpts
the face, builds the outfit, saves blender/main_character_<outfit>.blend and exports
assets/characters/main_character/main_character_<outfit>.glb. It never saves over manager.blend.
"""
import argparse
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent.parent
sys.path.insert(0, str(HERE))

import acting  # noqa: E402
import acting_checks  # noqa: E402
import bpy  # noqa: E402
import checks  # noqa: E402
import clips  # noqa: E402
import export  # noqa: E402
import head  # noqa: E402
import kit  # noqa: E402
import outfits  # noqa: E402
import renders  # noqa: E402
import walk  # noqa: E402

NAME = "MainCharacter"


def main(argv):
    parser = argparse.ArgumentParser(prog="build.py")
    parser.add_argument("outfit", choices=sorted(outfits.OUTFITS))
    parser.add_argument("--renders", type=Path)
    args = parser.parse_args(argv)
    source = Path(bpy.data.filepath).resolve()
    if source.name != "manager.blend":
        raise SystemExit(f"open blender/manager.blend, not {source.name}")

    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    arm.name = arm.data.name = NAME
    body, face = bpy.data.objects["Body"], bpy.data.objects["Face"]
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.location, pb.rotation_quaternion, pb.rotation_euler, pb.scale = (0, 0, 0), (1, 0, 0, 0), (0, 0, 0), (1, 1, 1)

    kit.classify_body(body, head.NECK_SCALE)
    head.apply_head(face, body)
    body_pieces, helmet_pieces = outfits.OUTFITS[args.outfit](body)
    kit.jitter_pieces(body_pieces, seed=7)
    kit.jitter_pieces(helmet_pieces, seed=11)
    near_face = [checks.Part(p, arm) for p in body_pieces + helmet_pieces if p.name in outfits.NEAR_FACE]
    forearms = [checks.Part(p, arm, where=lambda q: abs(q.x) > outfits.ELBOW_X)
                for p in body_pieces if p.name in outfits.FOREARMS]
    trunk = [checks.Part(p, arm) for p in body_pieces if p.name in outfits.TRUNK]
    kit.join_into(kit.make_object(body_pieces, arm, "BodyParts"), body)
    meshes = [body, face]
    if helmet_pieces:
        meshes.append(kit.make_object(helmet_pieces, arm, "Helmet", seed=11))

    # his own walk first, so an outfit file's copy of it is compared with this one, not with the manager's
    walk.install_walk(arm, dict(walk.STEADY, **outfits.WALK[args.outfit]))
    # the clips that are made from his Walk, made again from this one (his feet in them are his Walk's, not the manager's)
    acting.make_walk_clips(arm, body)
    outputs = [PROJECT / "blender" / f"main_character_{o}.blend" for o in sorted(outfits.OUTFITS)]
    extra, warnings = clips.gather(outputs, own=PROJECT / "blender" / f"main_character_{args.outfit}.blend")
    clips.install(arm, extra)
    if extra:
        print(f"CLIPS carried: {', '.join(extra)}")
    for warning in warnings:
        print(f"CLIPS WARNING: {warning}")

    failures = checks.face_clear(arm, face, near_face)
    if failures:
        raise SystemExit(f"CLIPPING {len(failures)} poses, e.g. " + "; ".join(failures[:8]))
    print(f"CLEAR face vs {', '.join(p.name for p in near_face)}")
    failures = checks.parts_clear(arm, forearms, trunk, outfits.ARMS_CLEAR_CLIPS)
    if failures:
        raise SystemExit(f"CLIPPING {len(failures)} arm poses, e.g. " + "; ".join(failures[:8]))
    print(f"CLEAR forearms vs {', '.join(p.name for p in trunk)}")
    failures, report = acting_checks.run(arm, body, face, args.outfit)
    print("\n".join(report))
    if failures:
        raise SystemExit(f"ACTING CHECKS FAILED {len(failures)}, e.g. " + "; ".join(failures[:8]))

    blend = PROJECT / "blender" / f"main_character_{args.outfit}.blend"
    assert blend.resolve() != source
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backup next to the file
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    glb = PROJECT / "assets" / "characters" / "main_character" / f"main_character_{args.outfit}.glb"
    glb.parent.mkdir(parents=True, exist_ok=True)
    export.export_glb(glb, arm, meshes)
    print(f"BUILT {args.outfit}: {blend.name}, {glb.name}, body {len(body.data.polygons)} triangles")
    if args.renders:
        renders.render_all(arm, str(args.renders), args.outfit, renders.POSES)


main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
