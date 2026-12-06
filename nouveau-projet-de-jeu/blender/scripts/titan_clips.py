"""Adds the Titan's parked and take-off clips and its throttle lever to blender/titan.blend, and re-exports titan.glb.

    blender -b --factory-startup --python blender/scripts/titan_clips.py -- [--out DIR]

The model rests with its gear up and its turbines horizontal. Sitting parked, it has its gear down and its turbines
vertical, and flying it has them as they rest: an animatic that played gear_down and engines_down on a ship that
begins parked showed the gear popping out only to fold back. So four clips are built from the three the file has
(gear_down, engines_down, hatch_open), each copied key by key with its handles and easing, shifted in time and, where
it plays the other way, mirrored in time:

    parked              1.0 s, loops. The gear down, the four turbines vertical, the hatch shut: a hold, each part
                        keyed at both ends so that it is a track of its own.
    parked_hatch_open   2.03 s. The hatch as in hatch_open; the gear and turbines held parked.
    parked_hatch_close  2.03 s. The same, mirrored in time: the hatch shuts.
    take_off            4.5 s. Parked at its start; the gear folds over 0 - 1.53 s (gear_down mirrored), the turbines
                        swing back over 1.5 - 4.03 s (engines_down mirrored), the hatch is shut throughout; it ends
                        in the model's rest pose and holds it.

A frame f is f / 30 seconds in the exported clips, the first key being at 1 / 30. Every part a clip holds has its own
keys (the first and the last frame): the importer would drop a part without any, and Godot's import script
(assets/space/titan/titan_import.gd) drops a track of one key.

Each new clip is an action with one slot per part, like engines_down, played by a one-strip NLA track on each part:
the exporter writes the part's active action (the old clips) and its NLA tracks' actions, each as an animation named
by its action. The Throttle is a small faceted lever on the console at the left pilot's right hand, which none of the
cockpit's own levers is near enough to (the four of the centre console are 0.9 m from his shoulder; an arm reaches
0.54 m): a base, a stick leaning toward him and a grip bar across it, an object of its own whose origin is the
grip's centre, so that the imported node `Throttle` is where his right wrist goes.

The script is idempotent: it removes the four actions, their tracks and the Throttle before it builds them again,
then saves the .blend (unless --out is given) and writes the .glb with the settings that reproduce the file as it was
committed before the clips (checked on the untouched .blend: the same nodes, hierarchy, transforms, vertex counts,
materials, lights and the three clips with the same keys; the binary chunk byte for byte). With --out DIR it writes
DIR/titan.glb only and leaves the .blend and the project alone. Prints one JSON line and quits with 1 on an error.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector

PROJECT = Path(__file__).resolve().parents[2]
BLEND = PROJECT / "blender" / "titan.blend"
GLB = PROJECT / "assets" / "space" / "titan" / "titan.glb"

ENGINES = ["EngineFrontLeft", "EngineFrontRight", "EngineRearLeft", "EngineRearRight"]
PARTS = ["LandingGear"] + ENGINES + ["Hatch"]
NEW_CLIPS = ["parked", "parked_hatch_open", "parked_hatch_close", "take_off"]
# Frames of the clips: the keys of the three old ones start at frame 1 and a frame is 1/30 s once exported.
FIRST = 1
GEAR_LAST = 46  # gear_down's last frame
ENGINES_LAST = 76  # engines_down's last frame
HATCH_LAST = 61  # hatch_open's last frame
PARKED_LAST = 30  # 1.0 s
TAKE_OFF_LAST = 135  # 4.5 s
# take_off: the gear folds over frames 1 - 46 (to 1.533 s); the turbines swing over 46 - 121 (1.533 - 4.033 s).
TAKE_OFF_ENGINES_FIRST = 46
THROTTLE = "Throttle"
# The throttle's grip centre in the Titan's frame (Godot: +Y up, the nose toward -Z), in metres. The pilot's right
# shoulder is at (-0.433, 2.113, -1.963) when he braces; this is 0.47 m from it, within his 0.54 m reach.
GRIP = Vector((-0.19, 1.73, -2.10))
BASE_TOP = Vector((-0.095, 1.48, -2.10))  # where the stick leaves the base plate: on the console, whose top is at 1.45


def fail(message: str) -> None:
    print(f"ERROR {message}", file=sys.stderr, flush=True)
    sys.exit(1)


# ---------------------------------------------------------------------------------------------------------------------
# The clips


class Key:
    """A keyframe's frame, value, interpolation, easing and handles, as a plain copy."""

    def __init__(self, point) -> None:
        self.frame, self.value = point.co
        self.interpolation = point.interpolation
        self.easing = point.easing
        self.left_type, self.right_type = point.handle_left_type, point.handle_right_type
        self.left = tuple(point.handle_left)
        self.right = tuple(point.handle_right)

    def moved(self, frame_of) -> "Key":
        """This key at frame_of(frame); frame_of may run backward (a mirror in time), then the handles swap sides."""
        key = object.__new__(Key)
        key.frame, key.value = frame_of(self.frame), self.value
        key.interpolation, key.easing = self.interpolation, self.easing
        mirrored = frame_of(self.frame + 1) < frame_of(self.frame)
        left, right = ((self.right, self.left) if mirrored else (self.left, self.right))
        key.left = (frame_of(left[0]), left[1])
        key.right = (frame_of(right[0]), right[1])
        key.left_type, key.right_type = ((self.right_type, self.left_type) if mirrored
                                         else (self.left_type, self.right_type))
        return key

    @staticmethod
    def held(frame: float, value: float, like: "Key") -> "Key":
        """A key at `frame` with `value`, shaped as `like` (flat handles: a hold)."""
        key = object.__new__(Key)
        key.frame, key.value = frame, value
        key.interpolation, key.easing = like.interpolation, like.easing
        key.left_type, key.right_type = "AUTO_CLAMPED", "AUTO_CLAMPED"
        key.left = (frame - 1.0, value)
        key.right = (frame + 1.0, value)
        return key


class Curve:
    """One animated channel of a source action: a part's property and index, with its keys."""

    def __init__(self, part: str, data_path: str, index: int, keys: list[Key]) -> None:
        self.part, self.data_path, self.index, self.keys = part, data_path, index, keys

    @property
    def start(self) -> float:
        return self.keys[0].value

    @property
    def end(self) -> float:
        return self.keys[-1].value


def read_curves(action_name: str) -> list[Curve]:
    """Every channel of the action, by part (its slots are named for their object)."""
    action = bpy.data.actions[action_name]
    curves = []
    for slot in action.slots:
        part = slot.identifier[2:]  # OB<name>
        for layer in action.layers:
            for strip in layer.strips:
                bag = strip.channelbag(slot)
                if bag is None:
                    continue
                for fcurve in bag.fcurves:
                    keys = [Key(point) for point in fcurve.keyframe_points]
                    curves.append(Curve(part, fcurve.data_path, fcurve.array_index, keys))
    return curves


def sources() -> dict[str, list[Curve]]:
    """The three old clips' channels, by clip."""
    result = {name: read_curves(name) for name in ("gear_down", "engines_down", "hatch_open")}
    expected = {"gear_down": 3, "engines_down": 12, "hatch_open": 3}
    for name, count in expected.items():
        if len(result[name]) != count or any(len(c.keys) != 2 for c in result[name]):
            fail(f"{name} is not as the clips were derived from it: {len(result[name])} channels of two keys expected")
    return result


def write_clip(name: str, channels: dict[tuple[str, str, int], list[Key]]) -> bpy.types.Action:
    """Makes the action `name`: a slot per part, its channels' keys, each curve's handles then recomputed."""
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    layer = action.layers.new("Layer")
    strip = layer.strips.new(type="KEYFRAME")
    slots = {}
    for part in PARTS:
        slots[part] = action.slots.new(id_type="OBJECT", name=part)
    for (part, data_path, index), keys in channels.items():
        bag = strip.channelbag(slots[part], ensure=True)
        fcurve = bag.fcurves.new(data_path, index=index, group_name="Object Transforms")
        fcurve.extrapolation = "CONSTANT"
        for key in sorted(keys, key=lambda k: k.frame):
            point = fcurve.keyframe_points.insert(key.frame, key.value, options={"FAST"})
            point.interpolation = key.interpolation
            point.easing = key.easing
            point.handle_left_type, point.handle_right_type = key.left_type, key.right_type
            if key.left_type not in ("AUTO", "AUTO_CLAMPED", "VECTOR"):
                point.handle_left = key.left
            if key.right_type not in ("AUTO", "AUTO_CLAMPED", "VECTOR"):
                point.handle_right = key.right
        fcurve.update()
    return action


def build_clips(src: dict[str, list[Curve]]) -> dict[str, dict]:
    """Each new clip's channels: {(part, data_path, index): [Key, ...]}."""
    gear = [c for c in src["gear_down"]]
    engines = [c for c in src["engines_down"]]
    hatch = [c for c in src["hatch_open"]]
    clips: dict[str, dict] = {name: {} for name in NEW_CLIPS}

    def hold(channels, curve: Curve, value: float, first: int, last: int) -> None:
        """The channel held at `value` from `first` to `last`: a key at each end."""
        channels[(curve.part, curve.data_path, curve.index)] = [
            Key.held(first, value, curve.keys[0]), Key.held(last, value, curve.keys[0])]

    def copy(channels, curve: Curve, frame_of, extra=()) -> None:
        keys = [key.moved(frame_of) for key in curve.keys]
        channels[(curve.part, curve.data_path, curve.index)] = keys + list(extra)

    def parked(channels, last: int) -> None:
        for c in gear:
            hold(channels, c, c.end, FIRST, last)
        for c in engines:
            hold(channels, c, c.end, FIRST, last)

    # parked: every part held, the hatch at the start of hatch_open (shut)
    channels = clips["parked"]
    parked(channels, PARKED_LAST)
    for c in hatch:
        hold(channels, c, c.start, FIRST, PARKED_LAST)

    # parked_hatch_open: the hatch as hatch_open; the others parked
    channels = clips["parked_hatch_open"]
    parked(channels, HATCH_LAST)
    for c in hatch:
        copy(channels, c, lambda f: f)

    # parked_hatch_close: hatch_open mirrored in time
    channels = clips["parked_hatch_close"]
    parked(channels, HATCH_LAST)
    for c in hatch:
        copy(channels, c, lambda f: FIRST + HATCH_LAST - f)

    # take_off: the gear folds (gear_down mirrored, frames 1 - 46) and stays up; the turbines hold, swing back (mirrored,
    # frames 46 - 121) and stay; the hatch is shut throughout
    channels = clips["take_off"]
    for c in gear:
        up = c.start  # gear_down starts with the gear up: the model's rest
        copy(channels, c, lambda f: FIRST + GEAR_LAST - f, extra=[Key.held(TAKE_OFF_LAST, up, c.keys[0])])
    for c in engines:
        copy(channels, c, lambda f: TAKE_OFF_ENGINES_FIRST + ENGINES_LAST - f,
             extra=[Key.held(FIRST, c.end, c.keys[0]), Key.held(TAKE_OFF_LAST, c.start, c.keys[0])])
    for c in hatch:
        hold(channels, c, c.start, FIRST, TAKE_OFF_LAST)
    return clips


def add_tracks(clips: dict[str, dict]) -> None:
    """Writes the actions and plays each part's through a one-strip NLA track named for the clip."""
    for obj_name in PARTS:
        animation = bpy.data.objects[obj_name].animation_data
        for track in list(animation.nla_tracks):
            if track.name in NEW_CLIPS:
                animation.nla_tracks.remove(track)
    for name in NEW_CLIPS:
        old = bpy.data.actions.get(name)
        if old is not None:
            bpy.data.actions.remove(old)
    for name, channels in clips.items():
        action = write_clip(name, channels)
        for part in PARTS:
            animation = bpy.data.objects[part].animation_data
            track = animation.nla_tracks.new()
            track.name = name
            strip = track.strips.new(name, FIRST, action)
            strip.action_slot = next(slot for slot in action.slots if slot.identifier == "OB" + part)


# ---------------------------------------------------------------------------------------------------------------------
# The throttle


def ring(center: Vector, axis: Vector, radius: float, sides: int, phase: float) -> list[Vector]:
    """The corners of a regular polygon around `center`, in the plane across `axis`."""
    axis = axis.normalized()
    ref = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
    u = axis.cross(ref).normalized()
    v = axis.cross(u).normalized()
    return [center + radius * (math.cos(phase + 2 * math.pi * i / sides) * u
                               + math.sin(phase + 2 * math.pi * i / sides) * v) for i in range(sides)]


def prism(bm, a: Vector, b: Vector, radius_a: float, radius_b: float, sides: int, material: int, phase: float = 0.0):
    """A prism (a cone frustum if the radii differ) from `a` to `b`, capped at both ends."""
    axis = b - a
    ra = [bm.verts.new(p) for p in ring(a, axis, radius_a, sides, phase)]
    rb = [bm.verts.new(p) for p in ring(b, axis, radius_b, sides, phase)]
    faces = [bm.faces.new((ra[i], ra[(i + 1) % sides], rb[(i + 1) % sides], rb[i])) for i in range(sides)]
    faces.append(bm.faces.new(list(reversed(ra))))
    faces.append(bm.faces.new(rb))
    for face in faces:
        face.material_index = material
        face.smooth = False


def box(bm, center: Vector, size: Vector, material: int) -> None:
    half = size / 2
    corners = [bm.verts.new(center + Vector((sx * half.x, sy * half.y, sz * half.z)))
               for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    index = {(sx, sy, sz): corners[i] for i, (sx, sy, sz) in enumerate(
        (sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1))}
    sides = [((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)), ((1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)),
             ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)), ((-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)),
             ((-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)), ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]
    for side in sides:
        face = bm.faces.new([index[c] for c in side])
        face.material_index = material
        face.smooth = False


def to_blender(point: Vector) -> Vector:
    """A point of the Titan's frame (Godot: Y up, the nose toward -Z) in Blender's (Z up, the nose toward +Y)."""
    return Vector((point.x, -point.z, point.y))


def build_throttle() -> bpy.types.Object:
    """The lever, an object of its own with its origin at the grip's centre."""
    old = bpy.data.objects.get(THROTTLE)
    if old is not None:
        bpy.data.objects.remove(old, do_unlink=True)
    old_mesh = bpy.data.meshes.get(THROTTLE)
    if old_mesh is not None:
        bpy.data.meshes.remove(old_mesh)
    materials = [bpy.data.materials[name] for name in ("TitanDark", "TitanMetal", "TitanBlack", "TitanAmber")]
    dark, metal, black, amber = range(4)
    mesh = bpy.data.meshes.new(THROTTLE)
    for material in materials:
        mesh.materials.append(material)
    bm = bmesh.new()

    def local(point: Vector) -> Vector:
        return to_blender(point - GRIP)

    # the base plate on the console (its size in Blender's axes: 10 cm across, 14 cm along the ship, 2.5 cm high)
    box(bm, local(Vector((BASE_TOP.x, BASE_TOP.y - 0.0125, BASE_TOP.z))), Vector((0.10, 0.14, 0.025)), dark)
    # the stick, from the collar to the grip's underside, leaning toward the pilot
    grip_foot = Vector((GRIP.x, GRIP.y - 0.02, GRIP.z))
    prism(bm, local(BASE_TOP), local(grip_foot), 0.016, 0.011, 6, metal)
    # the grip: a bar across the lever, eight sided, the end caps flat
    half = 0.055
    prism(bm, local(GRIP - Vector((half, 0, 0))), local(GRIP + Vector((half, 0, 0))), 0.022, 0.022, 8, black,
          phase=math.pi / 8)
    # an amber cap on the grip's far end, as the cockpit's own levers have
    prism(bm, local(GRIP + Vector((half, 0, 0))), local(GRIP + Vector((half + 0.012, 0, 0))), 0.018, 0.018, 8, amber,
          phase=math.pi / 8)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(THROTTLE, mesh)
    obj.location = to_blender(GRIP)
    cockpit = bpy.data.objects["Cockpit"]
    for collection in cockpit.users_collection:
        collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------------------------------------------------------------
# The export


def export(path: Path) -> None:
    """The settings that reproduce the .glb as it was committed before the clips."""
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_animation_mode="ACTIONS",
                              export_lights=True, export_import_convert_lighting_mode="COMPAT")


def main(argv: list[str]) -> int:
    out = Path(argv[argv.index("--out") + 1]).resolve() if "--out" in argv else None
    bpy.ops.wm.open_mainfile(filepath=str(BLEND))
    missing = [n for n in PARTS + ["Cockpit"] if n not in bpy.data.objects]
    if missing:
        fail(f"titan.blend has no {missing}")
    src = sources()
    build_throttle()
    add_tracks(build_clips(src))
    target = out / "titan.glb" if out else GLB
    if out is None:
        bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    export(target)
    print("BUILD " + json.dumps({"glb": str(target), "clips": NEW_CLIPS, "throttle": list(GRIP),
                                 "blend_saved": out is None}), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
