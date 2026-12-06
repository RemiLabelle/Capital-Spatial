"""The only part of the kit that talks to Blender: a Model becomes objects, a .blend, a .glb, pictures and icons.

Each function does one Blender thing; the decisions live in the pure modules beside it (mesh_data, preview,
godot_files, icon, outline), where the unit tests reach them.
"""
from __future__ import annotations

import math
import tempfile
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

from .icon import KEY, OUTLINE_COLOUR, OUTLINE_RADIUS, RENDER_SIZE, RIM, WORLD, icon_view
from .mesh_data import loop_uvs, merged
from .model import Marker, Model
from .outline import halved, outlined
from .palette import WIDTH, Slot, colour_row, light_row, rough_metal_row
from .preview import FIGURE_HEIGHT, GROUND_COLOURS, WATER_COLOUR, View, figure_feet, stage, views
from .shapes import Part, box, cylinder, sphere

PREVIEW_SIZE = (960, 720)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _use_nodes(owner) -> None:
    if hasattr(owner, "use_nodes"):  # Blender 5 always uses nodes and is dropping the switch
        owner.use_nodes = True


def _node(tree, kind: str):
    return next(node for node in tree.nodes if node.type == kind)


def _palette_image(name: str, row: list[float], colour_space: str):
    image = bpy.data.images.new(name, width=WIDTH, height=1, alpha=False, float_buffer=False)
    image.colorspace_settings.name = colour_space
    image.pixels.foreach_set(row)
    image.file_format = "PNG"
    image.pack()
    return image


def _texture(nodes, image, x: float, y: float):
    node = nodes.new("ShaderNodeTexImage")
    node.image, node.interpolation, node.location = image, "Closest", (x, y)
    return node


def palette_material(name: str):
    material = bpy.data.materials.new(name)
    material.use_backface_culling = True
    _use_nodes(material)
    tree, shader = material.node_tree, _node(material.node_tree, "BSDF_PRINCIPLED")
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


def _mesh(name: str, parts):
    verts, faces, slots = merged(parts)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    if mesh.validate(clean_customdata=False):
        raise ValueError(f"{name}: Blender had to repair the mesh")
    return mesh, faces, slots


def _linked(obj, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def mesh_object(model: Model):
    mesh, faces, slots = _mesh(model.name, model.parts)
    mesh.uv_layers.new(name="Palette").data.foreach_set("uv", loop_uvs(faces, slots))
    mesh.materials.append(palette_material(model.name))
    return _linked(bpy.data.objects.new(model.name, mesh))


def solid_object(parts, parent):
    """Godot turns an object named Solid-colonly into a StaticBody3D named Solid."""
    mesh, _, _ = _mesh("Solid", parts)
    obj = _linked(bpy.data.objects.new("Solid-colonly", mesh), parent)
    obj.hide_render, obj.display_type = True, "WIRE"
    return obj


def marker_object(marker: Marker, parent):
    empty = bpy.data.objects.new(marker.name, None)
    empty.empty_display_type, empty.empty_display_size = "ARROWS", 0.4
    empty.location, empty.rotation_euler = marker.position, marker.euler
    return _linked(empty, parent)


def _attach_solids(model: Model, body) -> None:
    for parts in model.solid_groups:
        solid_object(parts, body)


def _attach_markers(model: Model, body) -> None:
    for marker in model.markers:
        marker_object(marker, body)


def build(model: Model):
    body = mesh_object(model)
    _attach_solids(model, body)
    _attach_markers(model, body)
    return body


def save_blend(path: Path) -> None:
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backups: the scripts are the source
    bpy.ops.wm.save_as_mainfile(filepath=str(path), check_existing=False)


def export_glb(path: Path) -> None:
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_apply=True, export_yup=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT", export_image_format="AUTO", export_cameras=False,
        export_lights=False, export_animations=False, export_extras=False)


# Previews: the stage of preview.py under daylight, a 1.8 m figure for scale, three cameras.

def _flat_material(name: str, colour):
    material = bpy.data.materials.new(name)
    _use_nodes(material)
    shader = _node(material.node_tree, "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*colour, 1.0)
    shader.inputs["Roughness"].default_value = 0.9
    return material, shader


def _water_material():
    material, shader = _flat_material("Water", WATER_COLOUR)
    shader.inputs["Alpha"].default_value = 0.55
    if hasattr(material, "surface_render_method"):
        material.surface_render_method = "BLENDED"
    return material


def _prop(name: str, part: Part, material):
    mesh, _, _ = _mesh(name, [part])
    mesh.materials.append(material)
    return _linked(bpy.data.objects.new(name, mesh))


def _stage(model: Model) -> None:
    materials = {"ground": _flat_material("Ground", GROUND_COLOURS[model.planet])[0], "water": _water_material()}
    for prop in stage(model.asset):
        _prop(prop.name, box(prop.name, prop.size, Slot.WHITE).moved(*prop.centre), materials[prop.material])


def _figure(model: Model) -> None:
    grey, _ = _flat_material("Figure", (0.35, 0.37, 0.40))
    x, y = figure_feet(model.asset)
    _prop("FigureBody", cylinder("body", 0.22, 1.45, 10, Slot.WHITE).moved(x, y, 0), grey)
    _prop("FigureHead", sphere("head", 0.17, 10, 6, Slot.WHITE).moved(x, y, FIGURE_HEIGHT - 0.17), grey)


def _world(colour, strength: float) -> None:
    world = bpy.data.worlds.new("Sky")
    bpy.context.scene.world = world
    _use_nodes(world)
    background = _node(world.node_tree, "BACKGROUND")
    background.inputs["Color"].default_value = (*colour, 1.0)
    background.inputs["Strength"].default_value = strength


def _light() -> None:
    _world((0.55, 0.70, 0.85), 0.8)
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy, sun.angle = 3.5, 0.0524  # about 3 degrees
    _linked(bpy.data.objects.new("Sun", sun)).rotation_euler = (0.8727, 0.0, -0.6109)  # 50 and -35 degrees


def _camera(name: str, view: View):
    data = bpy.data.cameras.new(name)
    data.lens, data.clip_end = 30, 500
    if view.ortho:
        data.type, data.ortho_scale = "ORTHO", view.ortho
    camera = _linked(bpy.data.objects.new(name, data))
    camera.location = view.location
    camera.rotation_euler = (Vector(view.target) - Vector(view.location)).to_track_quat("-Z", "Y").to_euler()
    return camera


def _engine() -> str:
    engines = bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items.keys()
    return next(e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in engines)


def render_previews(model: Model, folder: Path) -> list[Path]:
    scene = bpy.context.scene
    scene.render.engine = _engine()
    scene.render.resolution_x, scene.render.resolution_y = PREVIEW_SIZE
    scene.view_settings.view_transform = "Standard"
    _stage(model)
    _figure(model)
    _light()
    folder.mkdir(parents=True, exist_ok=True)
    paths = []
    for name, view in views(model).items():
        scene.camera = _camera(name.title(), view)
        scene.render.filepath = str(folder / f"{model.file}_{name}.png")
        bpy.ops.render.render(write_still=True)
        paths.append(Path(scene.render.filepath))
    return paths


# Icons: the model alone on a transparent picture, framed and lit by icon.py, outlined and halved by outline.py.

def _sun(name: str, energy: float, degrees) -> None:
    sun = bpy.data.lights.new(name, "SUN")
    sun.energy, sun.angle = energy, 0.05
    _linked(bpy.data.objects.new(name, sun)).rotation_euler = tuple(math.radians(d) for d in degrees)


def _icon_scene(model: Model):
    scene = bpy.context.scene
    scene.render.engine = _engine()
    scene.render.resolution_x = scene.render.resolution_y = RENDER_SIZE
    scene.view_settings.view_transform = "Standard"
    scene.render.film_transparent = True
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "PNG", "RGBA"
    mesh_object(model)
    _world(*WORLD)
    _sun("Key", *KEY)
    _sun("Rim", *RIM)
    scene.camera = _camera("Icon", icon_view(model))
    return scene


def _pixels(path: str) -> np.ndarray:
    image = bpy.data.images.load(path)
    width, height = image.size
    return np.array(image.pixels[:], dtype=np.float32).reshape(height, width, 4)


def _save_png(rgba: np.ndarray, path: Path) -> None:
    height, width, _ = rgba.shape
    image = bpy.data.images.new(path.stem, width, height, alpha=True)
    image.pixels.foreach_set(np.clip(rgba, 0.0, 1.0).ravel())
    image.filepath_raw, image.file_format = str(path), "PNG"
    image.save()


def render_icon(model: Model, path: Path) -> Path:
    """The model's HUD icon, saved at `path`."""
    reset_scene()
    scene = _icon_scene(model)
    with tempfile.TemporaryDirectory() as folder:
        scene.render.filepath = str(Path(folder) / "render.png")
        bpy.ops.render.render(write_still=True)
        picture = _pixels(scene.render.filepath)
    path.parent.mkdir(parents=True, exist_ok=True)
    _save_png(halved(outlined(picture, OUTLINE_RADIUS, OUTLINE_COLOUR)), path)
    return path
