"""The registry of the cutscene's acting clips: one entry per clip, read by acting.py (keys them), acting_checks.py
(checks them) and build_cast.py (pairs them). It holds no Blender code, so any script may import it.

Adding a clip means adding one `Clip` entry here and its builder function in acting.py (named by `builder`).

    name       the action's name (the clip's name in Godot)
    length     seconds, to the frame (30 fps)
    builder    the name of the function in acting.py that returns the clip's keys
    played_by  the characters that play it in the cutscene: the clip is tried against their bodies (arms, face)
    skin       the cloth its hands are measured against while it is keyed: "hero" (the business outfit's pieces, built
               from outfits.py) or "body" (the clothes already in the character's own Body)
    marks      pose markers {name: frame at 30 fps}; glTF does not export them, so the cutscene reads them from here.
               A clip with a `give` mark is the character's half of the pair: both `give` frames are the same
    pitch      head pitch limits in degrees (down, up), or None for HEAD_PITCH_DEFAULT
    fitted_for the characters whose own .blend gets a version keyed on their own rig (their proportions differ), over
               the generic one keyed in manager.blend, which every character carries

Every character carries every clip (build.py gathers them from manager.blend, build_cast.py copies those a character
lacks), so handles and head pitch are checked on all of them for each; the crossing checks (arms against the body,
the face against the cloth) only on the clips the character plays.
"""
from dataclasses import dataclass, field

CHARACTERS = ("manager", "driver", "business", "astronaut")  # the hero's two outfits are "business" and "astronaut"
HEAD_PITCH_DEFAULT = (8.0, 8.0)  # degrees (down, up)

# The pair's staging, read by acting.py (where the hands are keyed) and acting_checks.py (where they must be): the
# manager and the driver face each other STAGE_DISTANCE apart, and the bill changes hands at the point midway between
# their origins, MEETING_HEIGHT above the ground.
STAGE_DISTANCE = 1.10  # m between the two origins
MEETING_HEIGHT = 1.15  # m


@dataclass(frozen=True)
class Clip:
    name: str
    length: float
    builder: str
    played_by: tuple
    skin: str
    marks: dict = field(default_factory=dict)
    pitch: tuple = None
    fitted_for: tuple = ()


CLIPS = (
    Clip("PocketSearch", 4.4, "pocket_search", ("business",), "hero", pitch=(20.0, 8.0)),
    Clip("Caught", 2.4, "caught", ("business",), "hero"),
    Clip("Unimpressed", 1.6, "unimpressed", ("driver",), "body", fitted_for=("driver",)),
    Clip("PayBill", 4.2, "pay_bill", ("manager",), "body", marks={"draw": 36, "give": 78}),
    Clip("TakeBill", 4.2, "take_bill", ("driver",), "body", marks={"give": 78, "pocket": 105}, fitted_for=("driver",)),
    Clip("Ask", 2.6, "ask", ("manager",), "body"),
    Clip("Hesitate", 3.6, "hesitate", ("business",), "hero", pitch=(8.0, 6.0)),
    Clip("Accept", 2.6, "accept", ("business",), "hero", pitch=(6.0, 6.0)),
)

BY_NAME = {c.name: c for c in CLIPS}
assert len(BY_NAME) == len(CLIPS), "a clip is registered twice"
assert all(set(c.played_by) <= set(CHARACTERS) and set(c.fitted_for) <= set(CHARACTERS) for c in CLIPS)
assert len({c.marks["give"] for c in CLIPS if "give" in c.marks}) <= 1, "the `give` frames of the pair must agree"


def names():
    return [c.name for c in CLIPS]


def played_by(character, among=None):
    """The names of the clips the character plays (among the named ones, when given)."""
    return [c.name for c in CLIPS if character in c.played_by and (among is None or c.name in among)]


def fitted_for(character):
    return [c.name for c in CLIPS if character in c.fitted_for]


def pitch_limit(name):
    c = BY_NAME.get(name)
    return (c.pitch if c and c.pitch else None) or HEAD_PITCH_DEFAULT


def give_clip(character):
    """The clip in which the character hands over or takes the bill (the one with a `give` mark he plays), or None."""
    found = [c for c in CLIPS if "give" in c.marks and character in c.played_by]
    return found[0] if found else None
