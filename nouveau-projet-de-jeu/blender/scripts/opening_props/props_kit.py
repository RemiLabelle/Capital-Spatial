"""What the three opening props share: plain glTF materials, a small mesh builder and block letters.

Nothing here knows the settlement kit; it needs Blender's own Python (bpy, mathutils).
"""
from __future__ import annotations

import bpy
from mathutils import Vector


def linear(hex_colour: str) -> tuple[float, float, float]:
    """An sRGB '#RRGGBB' as the linear channels Blender's shaders and glTF store."""
    channels = [int(hex_colour.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels)


def material(name: str, colour: str, roughness: float = 0.5, glow: float = 0.0):
    """A plain principled material; `glow` above 0 makes it emit its own colour at that strength. No textures."""
    made = bpy.data.materials.new(name)
    shader = made.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*linear(colour), 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = 0.0
    if glow > 0.0:
        shader.inputs["Emission Color"].default_value = (*linear(colour), 1.0)
        shader.inputs["Emission Strength"].default_value = glow
    return made


class Mesh:
    """Vertices and faces (with a material slot each) that become one object."""

    def __init__(self, name: str, materials: list) -> None:
        self.name, self.materials = name, materials
        self.verts: list[tuple[float, float, float]] = []
        self.faces: list[tuple[tuple[int, ...], int]] = []

    def vertex(self, point) -> int:
        self.verts.append(tuple(point))
        return len(self.verts) - 1

    def face(self, points, slot: int) -> None:
        self.faces.append((tuple(self.vertex(p) for p in points), slot))

    def box(self, low, high, slot: int) -> None:
        """An axis-aligned box, its faces outward."""
        (x0, y0, z0), (x1, y1, z1) = low, high
        for ring in (((x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)),  # bottom
                     ((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)),  # top
                     ((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)),  # -Y
                     ((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)),  # +X
                     ((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)),  # +Y
                     ((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1))):  # -X
            self.face(list(ring), slot)

    def to_object(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts, [], [face for face, _ in self.faces])
        for made in self.materials:
            mesh.materials.append(made)
        mesh.polygons.foreach_set("material_index", [slot for _, slot in self.faces])
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


# Block letters, drawn in a box one unit high from the bottom left: each stroke is four corners (x, y), counter-clockwise.
# T, A, X and I are the only ones the opening needs; ADVANCE is how far each moves the pen.
GLYPHS = {
    "T": [((0.0, 0.8), (0.7, 0.8), (0.7, 1.0), (0.0, 1.0)), ((0.25, 0.0), (0.45, 0.0), (0.45, 0.8), (0.25, 0.8))],
    "A": [((0.0, 0.0), (0.2, 0.0), (0.45, 1.0), (0.25, 1.0)), ((0.5, 0.0), (0.7, 0.0), (0.45, 1.0), (0.25, 1.0)),
          ((0.12, 0.25), (0.58, 0.25), (0.58, 0.42), (0.12, 0.42))],
    "X": [((0.0, 0.0), (0.2, 0.0), (0.7, 1.0), (0.5, 1.0)), ((0.5, 0.0), (0.7, 0.0), (0.2, 1.0), (0.0, 1.0))],
    "I": [((0.0, 0.0), (0.2, 0.0), (0.2, 1.0), (0.0, 1.0))],
}
ADVANCE = {"T": 0.9, "A": 0.9, "X": 0.9, "I": 0.4}


def text_width(text: str, height: float) -> float:
    return (sum(ADVANCE[c] for c in text) - 0.2) * height


def text_glyphs(text: str, height: float):
    """Each letter of `text` with its strokes as (u, v) quads, u from 0 along the line, v up from 0, `height` tall."""
    pen = 0.0
    for letter in text:
        yield letter, [[(pen + x * height, y * height) for x, y in stroke] for stroke in GLYPHS[letter]]
        pen += ADVANCE[letter] * height


def text_quads(text: str, height: float):
    """The strokes of `text` as (u, v) quads, u from 0 along the line, v up from 0, `height` tall."""
    for _, quads in text_glyphs(text, height):
        yield from quads


def cells(quad, size: float):
    """A (u, v) quad cut into a grid of cells about `size` wide, each a quad with its corners counter-clockwise."""
    (a, b, c, d) = [Vector(p) for p in quad]
    nu = max(1, round(max((b - a).length, (c - d).length) / size))
    nv = max(1, round(max((d - a).length, (c - b).length) / size))

    def at(i: float, j: float) -> Vector:
        bottom, top = a.lerp(b, i / nu), d.lerp(c, i / nu)
        return bottom.lerp(top, j / nv)

    for i in range(nu):
        for j in range(nv):
            yield [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)]
