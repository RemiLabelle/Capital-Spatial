"""Exports the main character as the manager was exported: deform bones only, the handle-driven shape keys baked
into morph weights, one animation per action, vertex colours, materials by name."""
import bpy


def export_glb(path, arm, meshes, **overrides):
    """`overrides` replace single settings: build_cast.py keeps the morph normals and material vertex colours the manager and the driver have."""
    bpy.ops.object.select_all(action='DESELECT')
    for ob in [arm] + list(meshes):
        ob.hide_set(False)
        ob.select_set(True)
    bpy.context.view_layer.objects.active = arm
    settings = dict(
        export_format='GLB', use_selection=True, export_apply=False, export_yup=True,
        export_def_bones=True, export_skins=True, export_animations=True, export_animation_mode='ACTIONS',
        export_force_sampling=True, export_frame_step=1, export_morph=True, export_morph_normal=False,
        export_morph_animation=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False,
        export_materials='EXPORT', export_texcoords=False, export_normals=True, export_cameras=False,
        export_lights=False, export_extras=False)
    settings.update(overrides)
    bpy.ops.export_scene.gltf(filepath=str(path), **settings)
