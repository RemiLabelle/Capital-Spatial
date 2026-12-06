"""Piste: the concrete pad where the player's ship lands on each planet's surface.

A concrete slab along X, its top at 0.15 m, framed by cyan edge stripes, a white dashed centreline down its middle
and a lamp at each corner. The ship stands at `ShipPad`, in the middle of the centreline, and takes off along +X;
the player appears at `Arrival`, beside it on the front edge (-Y), which the layouts turn toward the island's
interior on Ève and south on Adam. One box covers the slab.
Ève: a wooden curb round the slab. Adam: the slab over an ochre dust skirt out to the lot's edge, as the buildings'
plinths.
"""
from __future__ import annotations

from settlement_kit.grounds import SKIRT_HEIGHT
from settlement_kit.model import AssetSpec, Box, Collision, Folder, Marker, Model, Planet
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, cylinder, sphere

ASSET = AssetSpec("runway", Folder.SURFACE, lot=(14.0, 8.0), max_height=1.0, lowest=0.0, budget=1500,
                  markers=("ShipPad", "Arrival"), collision=Collision.BOXES)

HALF_X, HALF_Y = 6.6, 3.6  # the slab's half length and half width
TOP = 0.15  # the slab's top, where the ship and the player stand
PAINT = (TOP - 0.02, TOP + 0.01)  # the stripes' and the centreline's bottom and top: 1 cm proud of the slab
STRIPE, STRIPE_INSET = 0.2, 0.25  # the cyan stripes' width, and their outer edge's distance from the slab's edge
DASH, DASH_WIDTH, DASH_PITCH, DASHES = 1.0, 0.15, 1.7, 7  # the centreline's dashes
LAMP_INSET = 0.13  # from the slab's edges to each lamp's axis
LAMP_POST, LAMP_HEIGHT = 0.75, 0.8  # the post's top, inside the lamp, and the lamp's centre
CURB_WIDTH, CURB_TOP = 0.3, 0.22
SOLID = Box((0.0, 0.0, TOP / 2), (2 * HALF_X, 2 * HALF_Y, TOP))  # the slab, from the ground
SHIP_DOC = ("Where the ship stands on the runway, in the middle of its centreline: -Z points along the runway, the "
            "way the ship takes off.")
ARRIVAL_DOC = ("Where the player appears after the fade, beside the ship on the runway's front edge: -Z points off "
               "the runway's front, at the island's interior on Ève and south on Adam.")


def stripes() -> list[Part]:
    """A cyan frame inside the slab's edges: a stripe along each side and one across each end, between them."""
    outer_x, outer_y = HALF_X - STRIPE_INSET, HALF_Y - STRIPE_INSET
    inner_x, inner_y = outer_x - STRIPE, outer_y - STRIPE
    return [
        block("StripeFront", (-outer_x, -outer_y, PAINT[0]), (outer_x, -inner_y, PAINT[1]), Slot.CYAN),
        block("StripeBack", (-outer_x, inner_y, PAINT[0]), (outer_x, outer_y, PAINT[1]), Slot.CYAN),
        block("StripeLeft", (-outer_x, -inner_y, PAINT[0]), (-inner_x, inner_y, PAINT[1]), Slot.CYAN),
        block("StripeRight", (inner_x, -inner_y, PAINT[0]), (outer_x, inner_y, PAINT[1]), Slot.CYAN),
    ]


def centreline() -> list[Part]:
    middle = (DASHES - 1) / 2
    return [block(f"Dash{k}", ((k - middle) * DASH_PITCH - DASH / 2, -DASH_WIDTH / 2, PAINT[0]),
                  ((k - middle) * DASH_PITCH + DASH / 2, DASH_WIDTH / 2, PAINT[1]), Slot.WHITE)
            for k in range(DASHES)]


def lamps() -> list[Part]:
    """A white post on a dark foot at each corner of the slab, outside the stripes, carrying a glowing lamp."""
    parts = []
    for side, x, y in (("BackRight", 1, 1), ("BackLeft", -1, 1), ("FrontLeft", -1, -1), ("FrontRight", 1, -1)):
        at = (x * (HALF_X - LAMP_INSET), y * (HALF_Y - LAMP_INSET))
        parts += [
            cylinder(f"LampFoot{side}", 0.1, 0.05, 8, Slot.MACHINERY, z0=TOP).moved(*at),
            beam(f"LampPost{side}", (*at, TOP + 0.05), (*at, LAMP_POST), 0.06, Slot.WHITE),
            sphere(f"Lamp{side}", 0.09, 8, 4, Slot.LAMP).moved(*at, LAMP_HEIGHT),
        ]
    return parts


def runway(bottom: float) -> list[Part]:
    """The slab from `bottom` up to TOP, and what is painted and stands on it."""
    slab = block("Slab", (-HALF_X, -HALF_Y, bottom), (HALF_X, HALF_Y, TOP), Slot.CONCRETE)
    return [slab] + stripes() + centreline() + lamps()


def markers() -> tuple[Marker, ...]:
    return (Marker("ShipPad", (0.0, 0.0, TOP), (1.0, 0.0, 0.0), SHIP_DOC),
            Marker("Arrival", (0.0, -3.2, TOP), (0.0, -1.0, 0.0), ARRIVAL_DOC))


def eve() -> Model:
    """A wooden curb round the slab, a little higher than it."""
    x, y, w = HALF_X, HALF_Y, CURB_WIDTH
    curb = [
        block("CurbFront", (-x - w, -y - w, 0.0), (x + w, -y, CURB_TOP), Slot.WOOD),
        block("CurbBack", (-x - w, y, 0.0), (x + w, y + w, CURB_TOP), Slot.WOOD),
        block("CurbLeft", (-x - w, -y, 0.0), (-x, y, CURB_TOP), Slot.WOOD),
        block("CurbRight", (x, -y, 0.0), (x + w, y, CURB_TOP), Slot.WOOD),
    ]
    return Model(ASSET, Planet.EVE, tuple(runway(0.0) + curb), markers(), (SOLID,))


def adam() -> Model:
    """The slab over an ochre dust skirt out to the lot's edge, its foot inside the skirt, as a building's plinth. A
    skirt only a plinth's SKIRT_MARGIN wider than the slab read as a line round it."""
    x, y = ASSET.lot[0] / 2, ASSET.lot[1] / 2
    skirt = block("Skirt", (-x, -y, 0.0), (x, y, SKIRT_HEIGHT), Slot.OCHRE)
    return Model(ASSET, Planet.ADAM, tuple([skirt] + runway(0.05)), markers(), (SOLID,))


def variants() -> list[Model]:
    return [eve(), adam()]
