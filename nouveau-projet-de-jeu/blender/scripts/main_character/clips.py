"""The main character's clips.

The ten (Idle, Walk, Talk, ...) always come from manager.blend. Every other action keyed later in either outfit's
.blend, looping ("<Clip>-loop") or played once, is carried into each rebuild, so both outfits always have the same
clips and none is lost. When the two outfit files hold different versions of a clip, the most recently saved file
wins, and the build says so. To delete a clip for good, remove its action from both main_character_*.blend files
before rebuilding.
"""
from pathlib import Path
import bpy


def action_keys(act):
    """Every key of an action, comparable: (channel, index, frame, value)."""
    keys = []
    for layer in act.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for fc in bag.fcurves:
                    keys += [(fc.data_path, fc.array_index, round(k.co.x, 4), round(k.co.y, 5))
                             for k in fc.keyframe_points]
    return sorted(keys)


def gather(blends, own=None):
    """Append the actions of the outfit files that are not here yet, newest file first. Returns (names carried,
    warnings): one warning per clip whose version in a file was set aside because it differs from the one used.
    The build's own clips (the ten, his walk among them) are compared only with `own`, the previous file of the
    outfit being built: the other outfit's copy may differ by design (the astronaut swings his arms wider)."""
    files = sorted((Path(b) for b in blends if Path(b).exists()), key=lambda p: p.stat().st_mtime, reverse=True)
    manager = set(bpy.data.actions.keys())  # the ten, his own Walk among them
    carried, warnings = [], []
    for path in files:
        with bpy.data.libraries.load(str(path), link=False) as (source, target):
            names = list(source.actions)
            target.actions = list(names)  # the loader puts the actions in place of the names in this list
        for name, act in zip(names, target.actions):
            if act is None:
                continue
            if name in manager or name in carried:  # a version is already taken: the build's, or a newer file's
                compare = name in carried or (own is not None and path.resolve() == Path(own).resolve())
                if compare and action_keys(act) != action_keys(bpy.data.actions[name]):
                    kept = "the build's own" if name in manager else "the one in the newer file"
                    warnings.append(f"{name} in {path.name} differs; {kept} is used")
                bpy.data.actions.remove(act)
            else:
                carried.append(name)
        release(path)
    return carried, warnings


def release(path):
    """Forget the file as a library, or Blender refuses to save over it."""
    for lib in list(bpy.data.libraries):
        if Path(bpy.path.abspath(lib.filepath)).resolve() == path.resolve():
            bpy.data.libraries.remove(lib)


def install(arm, names):
    """One muted NLA track per action, named after it, with one strip where the action starts, as the manager's
    clips are; each action kept by a fake user."""
    ad = arm.animation_data
    for name in names:
        act = bpy.data.actions[name]
        act.use_fake_user = True
        track = ad.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(act.frame_range[0]), act)
        strip.action_slot = act.slots[0]
        track.mute = True
