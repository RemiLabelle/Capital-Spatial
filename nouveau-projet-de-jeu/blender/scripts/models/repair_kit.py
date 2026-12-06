"""Kit de réparation: the hard tool case that appears at the centre of a climate event's zone once it is over, and
gives 50 HP back to every building within 10 m of where the player picks it up (GDD tableaux 6 and 10).

A white case on four rubber feet, its lid closed on a cyan band that stands out round the seam; a cyan stripe along
the lid and down each end, two steel latches across the band at the front, and a dark grip on two steel posts on
top. A glowing cyan wrench, turned 45 degrees, is set in the front face under the band, and the same wrench in the
back face, so the kit reads as a repair kit from either side. Nothing collides: the player walks into it, and the
pickup's Area3D is the game's to add. One model for both planets.
"""
from __future__ import annotations

from settlement_kit.model import AssetSpec, Collision, Folder, Model
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, chamfered_box, extrude_y

ASSET = AssetSpec("repair_kit", Folder.PICKUPS, lot=(0.8, 0.45), max_height=0.55, lowest=0.0, budget=400,
                  markers=(), collision=Collision.NONE)

WIDTH, DEPTH, CHAMFER = 0.72, 0.38, 0.05  # the shell and the lid, across X and Y; their upright edges cut at 45 degrees
FRONT = -DEPTH / 2  # the front face; the back face is at -FRONT
FEET = (0.29, 0.12, 0.04)  # each foot's centre, out from the middle along X and Y, and its half width
FOOT_TOP, SEAM, LID_TOP = 0.03, 0.245, 0.39  # the shell stands on the feet up to the seam, the lid from it
BAND, PROUD = 0.05, 0.01  # how high the seam's band is, and how far it stands out of the case
STRIPE = 0.015  # how thick the stripes stand out of the lid and the ends
# The flat wrench, drawn in (x, z) from the end of its handle up to its open jaw, before it is scaled and turned.
WRENCH = ((-0.04, 0.0), (0.04, 0.0), (0.04, 0.47), (0.11, 0.51), (0.14, 0.60), (0.12, 0.70), (0.05, 0.73),
          (0.04, 0.64), (-0.04, 0.64), (-0.05, 0.73), (-0.12, 0.70), (-0.14, 0.60), (-0.11, 0.51), (-0.04, 0.47))
WRENCH_MIDDLE, WRENCH_SCALE, WRENCH_TURN = 0.365, 0.30, 45.0
EMBLEM_AT, EMBLEM_IN, EMBLEM_OUT = 0.12, 0.01, 0.015  # its middle's height; how deep it sits in the face, how proud


def case() -> list[Part]:
    """The feet, the shell, the band round the seam and the lid."""
    x, y, half = FEET
    parts = [block(f"Foot{k}", (sx * x - half, sy * y - half, 0.0), (sx * x + half, sy * y + half, FOOT_TOP), Slot.RUBBER)
             for k, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1)))]
    shell_low = SEAM - BAND / 2 + PROUD  # the shell's top hides inside the band
    lid_low = SEAM + BAND / 2
    parts += [
        chamfered_box("Shell", (WIDTH, DEPTH, shell_low - FOOT_TOP), CHAMFER, Slot.WHITE).moved(0, 0, (FOOT_TOP + shell_low) / 2),
        chamfered_box("Band", (WIDTH + 2 * PROUD, DEPTH + 2 * PROUD, BAND), CHAMFER, Slot.CYAN).moved(0, 0, SEAM),
        chamfered_box("Lid", (WIDTH, DEPTH, LID_TOP - lid_low), CHAMFER, Slot.WHITE).moved(0, 0, (lid_low + LID_TOP) / 2),
    ]
    return parts


def trim() -> list[Part]:
    """The stripes, the latches and the handle."""
    end = WIDTH / 2
    top = LID_TOP + STRIPE
    return [
        block("LidStripe", (-0.30, -0.06, LID_TOP), (0.30, 0.06, top), Slot.CYAN),
        block("EndStripeL", (-end - STRIPE / 2, -0.12, 0.05), (-end + STRIPE / 2, 0.12, SEAM - BAND / 2), Slot.CYAN),
        block("EndStripeR", (end - STRIPE / 2, -0.12, 0.05), (end + STRIPE / 2, 0.12, SEAM - BAND / 2), Slot.CYAN),
        block("LatchL", (-0.27, FRONT - PROUD - 0.01, 0.20), (-0.21, FRONT + 0.01, 0.30), Slot.STEEL),
        block("LatchR", (0.21, FRONT - PROUD - 0.01, 0.20), (0.27, FRONT + 0.01, 0.30), Slot.STEEL),
        block("PostL", (-0.17, -0.02, top), (-0.13, 0.02, 0.47), Slot.STEEL),
        block("PostR", (0.13, -0.02, top), (0.17, 0.02, 0.47), Slot.STEEL),
        beam("Grip", (-0.18, 0.0, 0.48), (0.18, 0.0, 0.48), 0.045, Slot.MACHINERY),
    ]


def emblems() -> list[Part]:
    """The glowing wrench in the front face, and the same, turned round, in the back face."""
    outline = [(x * WRENCH_SCALE, (z - WRENCH_MIDDLE) * WRENCH_SCALE) for x, z in WRENCH]
    front = extrude_y("EmblemFront", outline, FRONT - EMBLEM_OUT, FRONT + EMBLEM_IN, Slot.CYAN_GLOW)
    front = front.turned("y", WRENCH_TURN).moved(0.0, 0.0, EMBLEM_AT)
    return [front, front.turned("z", 180).named("EmblemBack")]


def variants() -> list[Model]:
    return [Model(ASSET, None, tuple(case() + trim() + emblems()))]
