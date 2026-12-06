"""The rooftop launch pad: a round deck of dark blue-grey, its top at y = 0, 12.5 m in radius, on a closed skirt that
reaches 9.5 m below it, with a lit neon ring and an N for the Neon company on the deck.

In Blender the deck's top is z = 0 (glTF's y = 0) and the skirt goes down to z = -9.5. The skirt is a closed wall all round,
since the roof it stands on is stepped and nothing may show through; eight pylons and four ribs make it
read as built on the roof. The ring and the N stand a few centimetres proud so they catch the light; everything else of
the deck is flat.
"""
from __future__ import annotations

import math

from props_kit import Mesh, material

DECK_RADIUS, DECK_THICK = 12.5, 0.5  # the deck's radius and the thickness of its slab
SKIRT_RADIUS, SKIRT_WALL, DEPTH = 12.0, 0.25, 9.5  # the skirt's outer radius, its wall's thickness, and how far down it goes
SIDES = 96  # the circle's facets: more than the 48 sectors of the tests, so each sector has some
RIB_AT, RIB_OUT, RIB_HIGH = (1.5, 4.5, 7.5, 9.0), 0.15, 0.2  # the ribs round the skirt: their depths, projection and height
PYLONS, PYLON_SIZE = 8, 0.6  # the buttresses round the skirt, and their side
RING = (10.4, 10.9, 0.03)  # the lit ring's radii and how far it stands out of the deck
RIM = (12.1, 12.4, 0.02)  # a thin lit strip round the deck's edge: radii and height
MARK_RING = (6.6, 6.9, 0.02)  # the thin ring round the N
N_HIGH, N_WIDE, N_STROKE, MARK_HIGH = 6.0, 4.4, 1.0, 0.02  # the N's size, its strokes' width and how far it stands out
DECK, LIT, MARK = 0, 1, 2  # material slots


def circle(radius: float, z: float, half_step: bool = True):
    offset = math.pi / SIDES if half_step else 0.0
    return [(radius * math.cos(offset + 2 * math.pi * i / SIDES), radius * math.sin(offset + 2 * math.pi * i / SIDES), z)
            for i in range(SIDES)]


def tube(mesh: Mesh, outer: float, inner: float, top: float, bottom: float, slot: int) -> None:
    """A closed ring of wall: its outside, inside, top and bottom."""
    a_top, a_bot, b_top, b_bot = circle(outer, top), circle(outer, bottom), circle(inner, top), circle(inner, bottom)
    for i in range(SIDES):
        j = (i + 1) % SIDES
        mesh.face([a_bot[i], a_bot[j], a_top[j], a_top[i]], slot)  # outside
        mesh.face([b_bot[j], b_bot[i], b_top[i], b_top[j]], slot)  # inside
        mesh.face([a_top[i], a_top[j], b_top[j], b_top[i]], slot)  # top
        mesh.face([a_bot[j], a_bot[i], b_bot[i], b_bot[j]], slot)  # bottom


def annulus(mesh: Mesh, inner: float, outer: float, rise: float, slot: int) -> None:
    """A flat ring lying on the deck's top, `rise` high."""
    tube(mesh, outer, inner, rise, 0.0, slot)


def slab(mesh: Mesh) -> None:
    """The deck: a disc whose top is z = 0, with its edge and underside."""
    top, bottom = circle(DECK_RADIUS, 0.0), circle(DECK_RADIUS, -DECK_THICK)
    mesh.face(top, DECK)
    mesh.face(bottom[::-1], DECK)
    for i in range(SIDES):
        j = (i + 1) % SIDES
        mesh.face([bottom[i], bottom[j], top[j], top[i]], DECK)


def skirt(mesh: Mesh) -> None:
    """The closed wall from under the deck down to DEPTH, with a rib round it at each depth of RIB_AT."""
    tube(mesh, SKIRT_RADIUS, SKIRT_RADIUS - SKIRT_WALL, -DECK_THICK, -DEPTH, DECK)
    for depth in RIB_AT:
        tube(mesh, SKIRT_RADIUS + RIB_OUT, SKIRT_RADIUS - 0.01, -depth + RIB_HIGH / 2, -depth - RIB_HIGH / 2, DECK)


def pylons(mesh: Mesh) -> None:
    """Square buttresses against the skirt, from its foot up to the deck's underside, within the deck's radius."""
    half = PYLON_SIZE / 2
    centre = math.sqrt(DECK_RADIUS ** 2 - half ** 2) - half  # the outer corners are on the deck's radius, not beyond it
    for k in range(PYLONS):
        angle = 2 * math.pi * k / PYLONS
        c, s = math.cos(angle), math.sin(angle)
        plan = [(centre * c + dx * c - dy * s, centre * s + dx * s + dy * c) for dx, dy in
                ((-half, -half), (half, -half), (half, half), (-half, half))]
        top, bottom = [(x, y, -DECK_THICK) for x, y in plan], [(x, y, -DEPTH) for x, y in plan]
        mesh.face(top, DECK)
        mesh.face(bottom[::-1], DECK)
        for i in range(4):
            j = (i + 1) % 4
            mesh.face([bottom[i], bottom[j], top[j], top[i]], DECK)


def lights(mesh: Mesh) -> None:
    """The lit ring and the rim strip, and the thin ring round the N."""
    annulus(mesh, RING[0], RING[1], RING[2], LIT)
    annulus(mesh, RIM[0], RIM[1], RIM[2], LIT)
    annulus(mesh, MARK_RING[0], MARK_RING[1], MARK_RING[2], MARK)


def letter_n(mesh: Mesh) -> None:
    """A big N on the deck, its up toward +Y, as three flat prisms: two uprights and the slanting bar between them."""
    wide, high, stroke, rise = N_WIDE, N_HIGH, N_STROKE, MARK_HIGH
    left, right = -wide / 2, wide / 2
    bottom, top = -high / 2, high / 2
    shapes = [((left, bottom), (left + stroke, bottom), (left + stroke, top), (left, top)),
              ((right - stroke, bottom), (right, bottom), (right, top), (right - stroke, top)),
              ((left, top), (right - stroke, bottom), (right, bottom), (left + stroke, top))]
    for shape in shapes:
        top_face = [(x, y, rise) for x, y in shape]
        low_face = [(x, y, 0.0) for x, y in shape]
        mesh.face(top_face, MARK)
        for i in range(4):
            j = (i + 1) % 4
            mesh.face([low_face[i], low_face[j], top_face[j], top_face[i]], MARK)


def build():
    mats = [material("OpeningPadDeck", "#11181F", roughness=0.6), material("OpeningPadRing", "#33E6FF", roughness=0.3, glow=1.5),
            material("OpeningPadMark", "#33E6FF", roughness=0.3, glow=1.5)]
    mesh = Mesh("LaunchPad", mats)
    slab(mesh)
    skirt(mesh)
    pylons(mesh)
    lights(mesh)
    letter_n(mesh)
    return [mesh.to_object()]
