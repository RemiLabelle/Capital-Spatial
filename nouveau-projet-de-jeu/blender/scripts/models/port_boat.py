"""Port boat: the small launch that carries colonists between the ports of two islands.

About 5 m long, bow toward +Y. A white V hull with a cyan stripe; abaft the foredeck the hull is open in a well
whose floor (the sole) sits just over the water, so that a glass cabin under a white roof with a glowing edge
stays low over the gunwale. Four colonists ride standing in the cabin, under 1.9 m of headroom, holding two lean
bars; they step aboard over the gunwale of the open aft deck, between the engine hatch and the cabin, where the
roof (it stops just behind the back pillars) leaves them open sky. A bow rail, an engine hatch, and a water jet with a
glowing outlet under a swim platform at the stern. The pivot is on the water line (z = 0): the keel goes 0.42 m
under it and the beacon on the roof 2.23 m over it, so at the port's Berth (0.5 m under the quay) the boat spans
about -0.9 to +1.7.

The kit has no loft for a hull through cross-sections: `loft` below draws one.
"""
from __future__ import annotations

from typing import Sequence

from settlement_kit.model import AssetSpec, Collision, Folder, Marker, Model, Setting
from settlement_kit.palette import Slot
from settlement_kit.shapes import Part, beam, block, cylinder, extrude_x, make_part, sphere

ASSET = AssetSpec("port_boat", Folder.VEHICLES, lot=(2.2, 5.2), max_height=2.5, lowest=-0.6, budget=1500,
                  markers=("Seat1", "Seat2", "Seat3", "Seat4"), collision=Collision.NONE, setting=Setting.WATER)

Point2 = tuple[float, float]

TRANSOM, STEM = -2.4, 2.58
CABIN_BACK, CABIN_FRONT = -1.3, 0.9  # the cabin's open back, and the foredeck's end where the windscreen stands
ROOF_BACK = -1.4  # the roof's aft edge, just behind the back pillars: the boarding gap abaft it stays open
SOLE = 0.1  # the floor of the well, where the colonists stand
GUNWALE = 0.1  # the width of the gunwale round the well
SILL = 0.9  # top of the cabin's white lower walls, foot of the glass
EAVES = 2.0  # underside of the roof: 1.9 m over the sole
ROOF_TOP = 2.08
SCREEN_TOP_Y = 0.44  # the windscreen leans back from CABIN_FRONT to here
GLASS_X = 0.98  # inner face of the side windows

# The hull's cross-sections from the stern to the bow, each at its y: the keel's height, then the chine, the
# bottom and top of the cyan stripe and the gunwale (or the foredeck's edge), as (x, z) on the starboard side.
AFT = (
    (TRANSOM, -0.28, (0.88, -0.12), (0.975, 0.30), (0.99, 0.46), (1.00, 0.62)),
    (-1.2, -0.40, (0.96, -0.16), (1.035, 0.30), (1.05, 0.46), (1.06, 0.65)),
    (CABIN_FRONT, -0.42, (0.93, -0.14), (1.025, 0.30), (1.04, 0.46), (1.05, 0.65)),
)
FORE = AFT[-1:] + (
    (1.6, -0.34, (0.76, -0.04), (0.88, 0.36), (0.90, 0.52), (0.92, 0.70)),
    (2.1, -0.18, (0.50, 0.08), (0.62, 0.42), (0.64, 0.58), (0.66, 0.76)),
    (2.4, 0.0, (0.26, 0.20), (0.34, 0.48), (0.355, 0.63), (0.37, 0.81)),
    (STEM, 0.25, (0.03, 0.35), (0.04, 0.53), (0.045, 0.68), (0.05, 0.85)),
)
# One slot per edge of a section, from the keel round the starboard side, over the top and back down.
SIDE_BANDS = (Slot.PANEL, Slot.WHITE, Slot.CYAN, Slot.WHITE)
WELL_BANDS = (*SIDE_BANDS, Slot.WHITE, Slot.WHITE, Slot.PANEL, Slot.WHITE, Slot.WHITE, *reversed(SIDE_BANDS))
DECK_BANDS = (*SIDE_BANDS, Slot.PANEL, *reversed(SIDE_BANDS))

SEAT_DOC = ("A riding colonist stands here, its feet on the cabin floor, under 1.9 m of headroom; "
            "-Z points to the bow.")
SEATS = (("Seat1", -0.45, 0.25), ("Seat2", 0.45, 0.25), ("Seat3", -0.45, -0.65), ("Seat4", 0.45, -0.65))


def loft(name: str, sections: Sequence[tuple[float, Sequence[Point2]]], bands: Sequence[Slot],
         stern: Slot, bow: Slot) -> Part:
    """A closed hull through cross-sections drawn in (x, z), each set at its y, from the stern to the bow.

    Every section has as many points, counter-clockwise seen from astern (x to the right, z up). Each band, one
    per edge of a section, keeps its slot along the whole hull; the stern and bow caps take their own.
    """
    count = len(sections[0][1])
    if any(len(outline) != count for _, outline in sections) or len(bands) != count:
        raise ValueError(f"{name}: every section needs as many points, and one band per edge")
    verts = [(x, y, z) for y, outline in sections for x, z in outline]
    faces, slots = [], []
    for i in range(len(sections) - 1):
        a, b = i * count, (i + 1) * count
        for k in range(count):
            faces.append((a + k, b + k, b + (k + 1) % count, a + (k + 1) % count))
            slots.append(bands[k])
    last = (len(sections) - 1) * count
    faces += [tuple(range(count)), tuple(reversed(range(last, last + count)))]
    slots += [stern, bow]
    return make_part(name, verts, faces, slots)


def mirrored_section(keel: float, starboard: Sequence[Point2]) -> list[Point2]:
    """A cross-section from its keel and its starboard points, mirrored to port."""
    return [(0.0, keel), *starboard, *[(-x, z) for x, z in reversed(starboard)]]


def well_section(keel: float, *starboard: Point2) -> list[Point2]:
    """A section of the open hull: its sides, the gunwale, and down into the well to the sole."""
    x, top = starboard[-1]
    return mirrored_section(keel, [*starboard, (x - GUNWALE, top), (x - GUNWALE, SOLE)])


def deck_height(y: float) -> float:
    """The foredeck's height at y, along its edge."""
    rows = [(s[0], s[5][1]) for s in FORE]
    for (y0, z0), (y1, z1) in zip(rows, rows[1:]):
        if y0 <= y <= y1:
            return z0 + (z1 - z0) * (y - y0) / (y1 - y0)
    raise ValueError(f"no foredeck at y = {y}")


def hull() -> list[Part]:
    """The open hull round the well, and the closed bow, whose back face is the well's front wall."""
    aft = [(y, well_section(keel, *points)) for y, keel, *points in AFT]
    fore = [(y, mirrored_section(keel, points)) for y, keel, *points in FORE]
    return [
        loft("AfterHull", aft, WELL_BANDS, Slot.WHITE, Slot.WHITE),
        loft("Bow", fore, DECK_BANDS, Slot.WHITE, Slot.WHITE),
        block("TransomWall", (-0.92, TRANSOM + 0.01, SOLE - 0.02), (0.92, TRANSOM + 0.09, 0.5), Slot.WHITE),
    ]


def stern() -> list[Part]:
    """The swim platform, the water jet under it with a glowing outlet, and the engine hatch."""
    return [
        block("SwimPlatform", (-0.8, TRANSOM - 0.18, 0.0), (0.8, TRANSOM + 0.02, 0.08), Slot.PANEL),
        cylinder("JetNozzle", 0.12, 0.17, 8, Slot.MACHINERY).turned("x", 90).moved(0, TRANSOM + 0.02, -0.13),
        cylinder("JetOutlet", 0.14, 0.06, 8, Slot.CYAN_GLOW).turned("x", 90).moved(0, TRANSOM - 0.14, -0.13),
        block("EngineHatch", (-0.55, -2.3, SOLE - 0.02), (0.55, -1.9, 0.5), Slot.PANEL),
        block("EngineVent", (-0.4, -2.22, 0.49), (0.4, -1.98, 0.52), Slot.CYAN_GLOW),
    ]


def cabin() -> list[Part]:
    """White lower walls, glass above them, a raked windscreen, four pillars and a roof with a glowing edge."""
    lean = (SCREEN_TOP_Y - CABIN_FRONT) / (EAVES - SILL)  # how far back the windscreen goes per metre up
    screen = [(CABIN_FRONT - 0.06, SILL), (CABIN_FRONT, SILL), (SCREEN_TOP_Y + 0.06, EAVES), (SCREEN_TOP_Y, EAVES)]
    side = [(CABIN_BACK, SILL), (CABIN_FRONT - 0.01, SILL), (SCREEN_TOP_Y - 0.01, EAVES), (CABIN_BACK, EAVES)]
    parts = [
        block("Dash", (-0.96, 0.6, SOLE - 0.02), (0.96, CABIN_FRONT + 0.02, SILL), Slot.WHITE),
        block("Screen", (-0.7, 0.66, SILL), (-0.15, 0.82, SILL + 0.05), Slot.CYAN_GLOW),
        extrude_x("Windscreen", screen, -GLASS_X, GLASS_X, Slot.GLASS),
        # The roof stops just behind the back pillars, so a colonist stepping aboard abaft it has open sky.
        block("Roof", (-1.06, ROOF_BACK, EAVES), (1.06, 0.5, ROOF_TOP), Slot.WHITE),
        block("RoofEdge", (-1.08, ROOF_BACK - 0.02, EAVES + 0.02), (1.08, 0.52, ROOF_TOP - 0.02), Slot.CYAN_GLOW),
        beam("Mast", (0, -0.5, ROOF_TOP - 0.01), (0, -0.5, 2.15), 0.05, Slot.STEEL),
        sphere("Beacon", 0.05, 8, 4, Slot.CYAN_GLOW).moved(0, -0.5, 2.18),
    ]
    for name, y in (("FrontLeanBar", -0.16), ("BackLeanBar", -1.04)):
        parts.append(block(name, (-0.97, y - 0.06, SILL - 0.02), (0.97, y + 0.06, SILL + 0.1), Slot.PANEL))
    for side_name, sign in (("Left", -1), ("Right", 1)):
        x = sign * (GLASS_X + 0.01)
        pane = extrude_x(f"Window{side_name}", side, GLASS_X, GLASS_X + 0.04, Slot.GLASS)
        parts += [
            block(f"Wall{side_name}", (sign * 0.96, CABIN_BACK, 0.6), (sign * 1.03, CABIN_FRONT, SILL), Slot.WHITE),
            pane if sign > 0 else pane.mirrored("x"),
            beam(f"BackPillar{side_name}", (x, CABIN_BACK, SILL - 0.01), (x, CABIN_BACK, EAVES + 0.01), 0.08, Slot.WHITE),
            beam(f"MidPillar{side_name}", (x, -0.16, SILL - 0.01), (x, -0.16, EAVES + 0.01), 0.08, Slot.WHITE),
            beam(f"FrontPillar{side_name}", (x, CABIN_FRONT - 0.01, SILL - 0.01),
                 (x, CABIN_FRONT - 0.01 + lean * (EAVES - SILL + 0.02), EAVES + 0.01), 0.08, Slot.WHITE),
        ]
    return parts


def bow_rail() -> list[Part]:
    """A steel rail round the foredeck, 0.45 m over it, on five posts."""
    feet = [(-0.72, 1.4), (-0.45, 2.0), (0.0, 2.45), (0.45, 2.0), (0.72, 1.4)]
    tops = [(x, y, deck_height(y) + 0.45) for x, y in feet]
    parts = [beam(f"RailPost{i}", (x, y, deck_height(y) - 0.03), top, 0.04, Slot.STEEL)
             for i, ((x, y), top) in enumerate(zip(feet, tops))]
    parts += [beam(f"Rail{i}", a, b, 0.04, Slot.STEEL) for i, (a, b) in enumerate(zip(tops, tops[1:]))]
    return parts


def seats() -> tuple[Marker, ...]:
    return tuple(Marker(name, (x, y, SOLE), (0, 1, 0), SEAT_DOC) for name, x, y in SEATS)


def variants() -> list[Model]:
    parts = hull() + stern() + cabin() + bow_rail()
    return [Model(ASSET, None, tuple(parts), seats())]
