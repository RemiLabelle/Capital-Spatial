"""The only part of the kit that talks to Blender: a Model becomes objects, a .blend, a .glb and pictures.

Each function does one Blender thing; the decisions live in the pure modules beside it.
"""
from __future__ import annotations

import math
from pathlib import Path

import bpy
from mathutils import Vector

from .model import Box, Marker, Model, Planet, Setting
from .palette import SIZE, Slot, colour_row, light_row, rough_metal_row, uv
from .shapes import Part, box, cylinder, sphere

EYE_HEIGHT = 1.7
FIGURE_HEIGHT = 1.8
PREVIEW_SIZE = (960, 720)
GROUND_COLOURS = {Planet.EVE: (0.86, 0.80, 0.62), Planet.ADAM: (0.80, 0.55, 0.35), None: (0.70, 0.70, 0.68)}


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _palette_image(name: str, row: list[float], colour_space: str):
    image = bpy.data.images.new(name, width=SIZE, height=1, alpha=False, float_buffer=False)
    image.colorspace_settings.name = colour_space
    image.pixels.foreach_set(row)
    image.file_format = "PNG"
    image.pack()
    return image


def _texture(nodes, image, x: float, y: float):
    node = nodes.new("ShaderNodeTexImage")
    node.image, node.interpolation, node.location = image, "Closest", (x, y)
    return node


def _shader(material):
    if hasattr(material, "use_nodes"):
        material.use_nodes = True
    return material.node_tree, next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def palette_material(name: str):
    material = bpy.data.materials.new(name)
    material.use_backface_culling = True
    tree, shader = _shader(material)
    colour = _texture(tree.nodes, _palette_image(name + "Colour", colour_row(), "sRGB"), -700, 300)
    rough_metal = _texture(tree.nodes, _palette_image(name + "RoughMetal", rough_metal_row(), "Non-Color"), -700, 0)
    light = _texture(tree.nodes, _palette_image(name + "Light", light_row(), "sRGB"), -700, -300)
    split = tree.nodes.new("ShaderNodeSeparateColor")
    split.location = (-400, 0)
    tree.links.new(colour.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(rough_metal.outputs["Color"], split.inputs["Color"])
    tree.links.new(split.outputs["Green"], shader.inputs["Roughness"])
    tree.links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    tree.links.new(light.outputs["Color"], shader.inputs["Emission Color"])
    shader.inputs["Emission Strength"].default_value = 1.0
    return material


def _merged(parts: list[Part]):
    verts, faces, slots = [], [], []
    for part in parts:
        faces += [tuple(i + len(verts) for i in face) for face in part.faces]
        verts += part.verts
        slots += part.slots
    return verts, faces, slots


def _mesh(name: str, parts: list[Part]):
    verts, faces, slots = _merged(parts)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    if mesh.validate(clean_customdata=False):
        raise ValueError(f"{name}: Blender had to repair the mesh")
    return mesh, slots


def _linked(obj, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def mesh_object(model: Model):
    mesh, slots = _mesh(model.name, list(model.parts))
    layer = mesh.uv_layers.new(name="Palette")
    for polygon, slot in zip(mesh.polygons, slots):
        for loop in polygon.loop_indices:
            layer.data[loop].uv = uv(slot)
    mesh.materials.append(palette_material(model.name))
    return _linked(bpy.data.objects.new(model.name, mesh))


def solid_object(solids: tuple[Box, ...], parent):
    """Godot turns an object named Solid-colonly into a StaticBody3D named Solid."""
    mesh, _ = _mesh("Solid", [box("solid", s.size, Slot.WHITE).moved(*s.centre) for s in solids])
    obj = _linked(bpy.data.objects.new("Solid-colonly", mesh), parent)
    obj.hide_render = True
    obj.display_type = "WIRE"
    return obj


def marker_object(marker: Marker, parent):
    empty = bpy.data.objects.new(marker.name, None)
    empty.empty_display_type, empty.empty_display_size = "ARROWS", 0.4
    empty.location, empty.rotation_euler = marker.position, marker.euler
    return _linked(empty, parent)


def build(model: Model):
    body = mesh_object(model)
    if model.solids:
        solid_object(model.solids, body)
    for marker in model.markers:
        marker_object(marker, body)
    return body


def save_blend(path: Path) -> None:
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backups: the scripts are the source
    bpy.ops.wm.save_as_mainfile(filepath=str(path), check_existing=False)


def export_glb(path: Path) -> None:
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_apply=True, export_yup=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT", export_image_format="AUTO", export_cameras=False,
        export_lights=False, export_animations=False, export_extras=False)


# Previews: a rough stage under daylight, a 1.8 m figure for scale, three cameras.

def _flat_material(name: str, colour, alpha: float = 1.0):
    material = bpy.data.materials.new(name)
    _, shader = _shader(material)
    shader.inputs["Base Color"].default_value = (*colour, 1.0)
    shader.inputs["Roughness"].default_value = 0.9
    shader.inputs["Alpha"].default_value = alpha
    if alpha < 1.0 and hasattr(material, "surface_render_method"):
        material.surface_render_method = "BLENDED"
    return material


def _prop(name: str, part: Part, material):
    mesh, _ = _mesh(name, [part])
    mesh.materials.append(material)
    return _linked(bpy.data.objects.new(name, mesh))


def _stage(model: Model) -> None:
    ground = _flat_material("Ground", GROUND_COLOURS[model.planet])
    water = _flat_material("Water", (0.10, 0.45, 0.55), 0.55)
    setting, lowest = model.asset.setting, model.asset.lowest
    land_top = {Setting.LAND: 0.0, Setting.SHORE: 0.0, Setting.WATER: lowest - 0.05}[setting]
    land_back = 0.0 if setting is Setting.SHORE else 40.0
    _prop("Land", box("land", (80, 40 + land_back, 3), Slot.WHITE).moved(0, (land_back - 40) / 2, land_top - 1.5), ground)
    if setting is not Setting.LAND:
        _prop("Seabed", box("seabed", (80, 80, 0.2), Slot.WHITE).moved(0, 0, lowest - 0.15), ground)
        _prop("Water", box("water", (80, 80, 0.02), Slot.WHITE).moved(0, 0, -0.51 if setting is Setting.SHORE else -0.01), water)


def _figure(model: Model) -> None:
    grey = _flat_material("Figure", (0.35, 0.37, 0.40))
    x, y = -model.asset.lot[0] / 2 - 0.6, -model.asset.lot[1] / 2 + 0.3
    _prop("FigureBody", cylinder("body", 0.22, 1.45, 10, Slot.WHITE).moved(x, y, 0), grey)
    _prop("FigureHead", sphere("head", 0.17, 10, 6, Slot.WHITE).moved(x, y, FIGURE_HEIGHT - 0.17), grey)


def _light() -> None:
    world = bpy.data.worlds.new("Sky")
    bpy.context.scene.world = world
    if hasattr(world, "use_nodes"):
        world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs["Color"].default_value = (0.55, 0.70, 0.85, 1.0)
    background.inputs["Strength"].default_value = 0.8
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy, sun.angle = 3.5, math.radians(3)
    _linked(bpy.data.objects.new("Sun", sun)).rotation_euler = (math.radians(50), 0.0, math.radians(-35))


def _camera(name: str, location: Vector, target: Vector, orthographic: float = 0.0):
    data = bpy.data.cameras.new(name)
    data.lens, data.clip_end = 30, 500
    if orthographic:
        data.type, data.ortho_scale = "ORTHO", orthographic
    camera = _linked(bpy.data.objects.new(name, data))
    camera.location = location
    camera.rotation_euler = (target - location).to_track_quat("-Z", "Y").to_euler()
    return camera


def _engine() -> str:
    engines = bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items.keys()
    return next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in engines)


def render_previews(model: Model, folder: Path) -> list[Path]:
    """Front at a colonist's eye, back from above, and the lot from the top."""
    scene = bpy.context.scene
    scene.render.engine = _engine()
    scene.render.resolution_x, scene.render.resolution_y = PREVIEW_SIZE
    scene.view_settings.view_transform = "Standard"
    _stage(model)
    _figure(model)
    _light()
    (x0, y0, z0), (x1, y1, z1) = model.bounds
    centre = Vector(((x0 + x1) / 2, (y0 + y1) / 2, max(z1 * 0.4, 0.5)))
    reach = 2.6 * max(Vector((x1 - x0, y1 - y0, z1 - z0)).length / 2, 2.5)
    front = centre + Vector((-0.55, -1.0, 0.0)).normalized() * reach
    front.z = EYE_HEIGHT if model.asset.setting is not Setting.WATER else EYE_HEIGHT + 0.5
    views = {
        "front": _camera("Front", front, centre),
        "back": _camera("Back", centre + Vector((0.8, 1.0, 0.75)).normalized() * reach, centre),
        "top": _camera("Top", Vector((0, 0, z1 + 20)), Vector((0, 0, 0)), max(model.asset.lot) * 1.4 + 1.5),
    }
    folder.mkdir(parents=True, exist_ok=True)
    paths = []
    for view, camera in views.items():
        scene.camera = camera
        scene.render.filepath = str(folder / f"{model.file}_{view}.png")
        bpy.ops.render.render(write_still=True)
        paths.append(Path(scene.render.filepath))
    return paths
