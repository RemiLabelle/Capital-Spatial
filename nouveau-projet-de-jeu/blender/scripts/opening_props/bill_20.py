"""The 20 $ bill: a green card, 0.156 x 0.066 m, two faces 0.3 mm apart, a pale « 20 » and an invented border on each.

Its origin is the middle of its short edge, the one the hand grips; the long axis is +Y and the faces look along +Z and -Z.
The border is a plain double frame with a small square at each end, and the figures are blocky seven-segment strokes: nothing
here copies any real banknote.
"""
from __future__ import annotations

from math import radians

from mathutils import Matrix

from props_kit import Mesh, material

LONG, WIDE, GAP = 0.156, 0.066, 0.0003  # the bill's size and the distance between its faces
ABOVE = 0.0002  # how far the ink stands out of a face
MARGIN, LINE = 0.004, 0.0014  # the outer frame's distance from the edge, and the ink lines' width
DIGIT_HEIGHT, DIGIT_WIDTH, STROKE = 0.036, 0.020, 0.0055  # a figure across the bill, along it, and its stroke
DIGIT_GAP = 0.006
# Seven-segment strokes of each figure, as (u0, v0, u1, v1) in the figure's box of 1 x 1.
SEGMENTS = {"top": (0, 1, 1, 1), "middle": (0, 0.5, 1, 0.5), "bottom": (0, 0, 1, 0),
            "upper_left": (0, 0.5, 0, 1), "lower_left": (0, 0, 0, 0.5),
            "upper_right": (1, 0.5, 1, 1), "lower_right": (1, 0, 1, 0.5)}
FIGURES = {"2": ("top", "upper_right", "middle", "lower_left", "bottom"),
           "0": ("top", "upper_right", "lower_right", "bottom", "lower_left", "upper_left")}


def strokes():
    """Every ink stroke as a (u, v) rectangle in the bill's own frame: u along the bill, v across it from its middle."""
    out = []
    total = 2 * DIGIT_WIDTH + DIGIT_GAP
    start = LONG / 2 - total / 2
    for index, figure in enumerate("20"):
        left = start + index * (DIGIT_WIDTH + DIGIT_GAP)
        for name in FIGURES[figure]:
            u0, v0, u1, v1 = SEGMENTS[name]
            x0, x1 = left + u0 * (DIGIT_WIDTH - STROKE), left + u1 * (DIGIT_WIDTH - STROKE) + STROKE
            y0, y1 = (v0 - 0.5) * (DIGIT_HEIGHT - STROKE) - STROKE / 2, (v1 - 0.5) * (DIGIT_HEIGHT - STROKE) + STROKE / 2
            if u0 == u1:
                x1 = x0 + STROKE
            if v0 == v1:
                y0, y1 = y1 - STROKE, y1
            out.append((x0, y0, x1, y1))
    for inset in (MARGIN, MARGIN + 2.5 * LINE):  # the double frame
        a, b, w = inset, LONG - inset, WIDE / 2 - inset
        out += [(a, -w, b, -w + LINE), (a, w - LINE, b, w), (a, -w, a + LINE, w), (b - LINE, -w, b, w)]
    for end in (0.016, LONG - 0.016):  # a small square of ink near each short edge
        out.append((end - 0.003, -0.003, end + 0.003, 0.003))
    return out


def build():
    green = material("OpeningBillGreen", "#3E8F5A", roughness=0.75)
    ink = material("OpeningBillInk", "#E6F1D2", roughness=0.8)
    mesh = Mesh("Bill20", [green, ink])
    half = WIDE / 2
    for side, z in ((1, GAP / 2), (-1, -GAP / 2)):
        # Seen from its own side the face's corners run counter-clockwise: the back is the front turned about Y.
        corners = [(-half, 0, z), (half, 0, z), (half, LONG, z), (-half, LONG, z)]
        mesh.face(corners if side > 0 else corners[::-1], 0)
        for u0, v0, u1, v1 in strokes():
            # u runs along +Y; across the bill v is -X on the front and +X on the back, so each face reads upright.
            x0, x1 = (-v1, -v0) if side > 0 else (v0, v1)
            top = z + side * ABOVE
            rect = [(x0, u0, top), (x1, u0, top), (x1, u1, top), (x0, u1, top)]
            mesh.face(rect if side > 0 else rect[::-1], 1)
    made = mesh.to_object()
    made.data.transform(Matrix.Rotation(radians(90), 4, "X"))  # drawn with Y along the bill and Z through it: Y up in glTF wants Z along and -Y through
    return [made]
