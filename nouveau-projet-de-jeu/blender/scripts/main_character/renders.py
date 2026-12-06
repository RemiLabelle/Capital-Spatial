"""Pictures of a built main character, to check him by eye: front, back, four expressions, and clip frames."""
import math
import os
import bpy
from mathutils import Vector

# Handle positions (x, y[, rot z]) for the four test expressions, in the handles' own space (see the drivers).
EXPRESSIONS = {
    "neutral": {},
    "grin": {"CtrlMouthLeft": (0, 0.03), "CtrlMouthRight": (0, 0.03), "CtrlBrowLeft": (0, 0.012),
             "CtrlBrowRight": (0, 0.004), "CtrlLidLeft": (0.01, 0), "CtrlLidRight": (0.006, 0),
             "CtrlJaw": (0.012, -0.007)},
    "determined": {"CtrlBrowLeft": (0, -0.012, 0.32), "CtrlBrowRight": (0, -0.012, -0.32),
                   "CtrlLidLeft": (0.014, 0), "CtrlLidRight": (0.014, 0), "CtrlJaw": (0.006, 0.006),
                   "CtrlLips": (0, 0.012), "CtrlMouthLeft": (0, -0.006), "CtrlMouthRight": (0, -0.006)},
    "surprised": {"CtrlBrowLeft": (0, 0.03), "CtrlBrowRight": (0, 0.03), "CtrlLidLeft": (0, 0.024),
                  "CtrlLidRight": (0, 0.024), "CtrlJaw": (-0.008, -0.03)},
}
POSES = (("Idle", 30), ("Walk", 8), ("TalkHappy", 40), ("Sad", 60), ("Angry", 30))  # clip frames to look at
HANDLES = ("CtrlMouthLeft", "CtrlMouthRight", "CtrlBrowLeft", "CtrlBrowRight", "CtrlLidLeft", "CtrlLidRight",
           "CtrlJaw", "CtrlLips")


class Stage:
    def __init__(self, out, prefix):
        self.out, self.prefix = out, prefix
        os.makedirs(out, exist_ok=True)
        sc = self.sc = bpy.context.scene
        for o in bpy.data.objects:
            if o.name.startswith("Widget") or o.type == 'ARMATURE':
                o.hide_render = True
        self.cam_data = bpy.data.cameras.new("PreviewCam")
        self.cam = bpy.data.objects.new("PreviewCam", self.cam_data)
        sc.collection.objects.link(self.cam)
        sc.camera = self.cam
        for name, energy, rot in (("Key", 3.2, (52, 8, -35)), ("Fill", 0.8, (70, 0, 140))):
            light = bpy.data.lights.new(name, 'SUN')
            light.energy = energy
            ob = bpy.data.objects.new(name, light)
            sc.collection.objects.link(ob)
            ob.rotation_euler = tuple(math.radians(a) for a in rot)
        world = sc.world or bpy.data.worlds.new("World")
        sc.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        bg.inputs[0].default_value = (0.42, 0.46, 0.54, 1)
        bg.inputs[1].default_value = 0.9
        sc.render.engine = 'BLENDER_EEVEE'
        sc.eevee.taa_render_samples = 24
        sc.view_settings.view_transform = 'Standard'

    def aim(self, loc, target, lens):
        self.cam.location = loc
        self.cam_data.lens = lens
        self.cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()

    def shot(self, name, w, h):
        self.sc.render.resolution_x, self.sc.render.resolution_y = w, h
        path = os.path.join(self.out, f"{self.prefix}_{name}.png")
        self.sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        return path


def set_expression(arm, name):
    for b in HANDLES:
        pb = arm.pose.bones[b]
        v = EXPRESSIONS[name].get(b, (0, 0))
        pb.location = (v[0], v[1], 0)
        pb.rotation_euler = (0, 0, v[2] if len(v) > 2 else 0)
    bpy.context.view_layer.update()


def render_all(arm, out, prefix, clip_frames=()):
    """Front and back at rest, the four expressions, then (clip, frame) poses front and side."""
    stage = Stage(out, prefix)
    set_expression(arm, "neutral")
    stage.aim((2.1, -5.9, 1.25), (0, 0, 1.0), 98)
    stage.shot("front", 900, 1400)
    stage.aim((-1.6, 5.9, 1.25), (0, 0, 1.0), 98)
    stage.shot("back", 900, 1400)
    for e in EXPRESSIONS:
        set_expression(arm, e)
        stage.aim((0.42, -1.55, 1.8), (0.0, -0.04, 1.72), 85)
        stage.shot("face_" + e, 450, 450)
    set_expression(arm, "neutral")
    ad = arm.animation_data
    for clip, frame in clip_frames:
        act = bpy.data.actions[clip + "-loop"]
        mutes = [(t, t.mute) for t in ad.nla_tracks]
        for t, _ in mutes:
            t.mute = True
        ad.action = act
        ad.action_slot = act.slots[0]
        stage.sc.frame_set(frame)
        stage.aim((2.4, -5.6, 1.2), (0, 0, 1.0), 98)
        stage.shot(f"{clip}_{frame}", 600, 900)
        stage.aim((5.9, -0.6, 1.25), (0, 0, 1.0), 98)
        stage.shot(f"{clip}_{frame}_side", 600, 900)
        ad.action = None
        for t, m in mutes:
            t.mute = m
        stage.sc.frame_set(0)
