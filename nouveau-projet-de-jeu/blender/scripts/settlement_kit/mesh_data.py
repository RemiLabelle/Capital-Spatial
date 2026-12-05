"""The flat lists Blender's mesh API takes: the parts merged into one mesh, and the palette UV of each corner."""
from __future__ import annotations

from typing import Sequence

from .palette import Slot, uv
from .shapes import Part


def merged(parts: Sequence[Part]):
    """All vertices, all faces (their indices shifted past the earlier parts' vertices) and each face's slot."""
    verts, faces, slots = [], [], []
    for part in parts:
        faces += [tuple(i + len(verts) for i in face) for face in part.faces]
        verts += part.verts
        slots += part.slots
    return verts, faces, slots


def loop_uvs(faces: Sequence[tuple[int, ...]], slots: Sequence[Slot]) -> list[float]:
    """u, v of every corner, in Blender's loop order (face by face): the centre of its face's slot."""
    return [c for face, slot in zip(faces, slots) for _ in face for c in uv(slot)]
