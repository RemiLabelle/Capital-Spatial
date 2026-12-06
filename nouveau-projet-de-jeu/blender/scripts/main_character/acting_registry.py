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
    loop       the clip loops: its action is named "<name>-loop" in Blender and imports as looping
    walk_feet  its feet are Walk's own, frame for frame (cycle after cycle): checked within 5 mm at each contact
    from_walk  the clip is made from the character's own Walk (its legs, hips and feet are the Walk's keys, or solved
               onto foot paths worked out from them), so its feet land where his Walk's do. manager.blend carries the
               versions made from the manager's Walk; build.py makes the hero's again from his own Walk (his is wider
               and straighter) before it gathers clips, so the two always agree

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

# The walkers' staging (WalkTalk / WalkListen): side by side, heading west, the hero on the south lane and the manager on
# the north lane, WALKER_DISTANCE between their origins. Each stands on the other's side: the hero's partner is on his
# right and the manager's on his left. Their steps are in any phase of each other (the check tries them all, a quarter
# of a cycle apart).
WALKER_DISTANCE = 0.95  # m

# LeanWait's staging, in the taxi's own frame as taxi.tscn has it (the Car instance at the origin, no transform; in
# Blender's axes the nose is toward +Y and the kerb-side, right flank is at +X): the driver stands LEAN_FROM_FLANK from
# the kerb-side flank (the car's widest point at that place, which is its sill at 0.5 m up: the hull flares out below the
# roof, 0.97 m from the middle), LEAN_ALONG along the car from its middle (+ toward the nose, level with the front seat), his
# back to the car: he faces straight away from it (+X), turned LEAN_TURN degrees toward the tail. His body (his heels, 0.135 m
# behind his origin, are the nearest) must keep LEAN_CLEARANCE from the car's body all through the clip.
LEAN_FROM_FLANK = 0.15  # m
LEAN_ALONG = 0.45  # m
LEAN_TURN = 20.0  # degrees
LEAN_CLEARANCE = 0.03  # m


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
    loop: bool = False
    from_walk: bool = False
    walk_feet: bool = False

    @property
    def action(self):
        """The action's name in Blender."""
        return self.name + "-loop" if self.loop else self.name


WALK_FRAMES = 32  # Walk's cycle: both feet, 32 frames at 30 fps (1.07 s)
TWO_CYCLES = 2 * WALK_FRAMES / 30  # WalkTalk and WalkListen: 2.13 s

CLIPS = (
    Clip("PocketSearch", 4.4, "pocket_search", ("business",), "hero", pitch=(20.0, 8.0)),
    Clip("Caught", 2.4, "caught", ("business",), "hero"),
    Clip("Unimpressed", 1.6, "unimpressed", ("driver",), "body", fitted_for=("driver",)),
    Clip("PayBill", 4.2, "pay_bill", ("manager",), "body", marks={"draw": 36, "give": 78}),
    Clip("TakeBill", 4.2, "take_bill", ("driver",), "body", marks={"give": 78, "pocket": 105}, fitted_for=("driver",)),
    Clip("Ask", 2.6, "ask", ("manager",), "body"),
    Clip("Hesitate", 3.6, "hesitate", ("business",), "hero", pitch=(8.0, 6.0)),
    Clip("Accept", 2.6, "accept", ("business",), "hero", pitch=(6.0, 6.0)),
    # --- Task 7b. WalkTalk and WalkListen come in two mirrored variants each: Left or Right is the side the PARTNER is
    # on (the head turns that way; WalkTalk's gesture is made with the other hand). The hero (his partner is on his right)
    # plays the Right ones, the manager (partner on his left) the Left ones. StopTurnLeft/Right: the way he turns.
    Clip("LeanWait", 4.0, "lean_wait", ("driver",), "body", fitted_for=("driver",), loop=True),
    Clip("WatchGo", 6.0, "watch_go", ("manager",), "body"),
    Clip("WalkTalkLeft", TWO_CYCLES, "walk_talk_left", ("manager",), "body",
         loop=True, from_walk=True, walk_feet=True),
    Clip("WalkTalkRight", TWO_CYCLES, "walk_talk_right", ("business",), "body",
         loop=True, from_walk=True, walk_feet=True),
    Clip("WalkListenLeft", TWO_CYCLES, "walk_listen_left", ("manager",), "body",
         loop=True, from_walk=True, walk_feet=True),
    Clip("WalkListenRight", TWO_CYCLES, "walk_listen_right", ("business",), "body",
         loop=True, from_walk=True, walk_feet=True),
    Clip("StopTurnLeft", 1.6, "stop_turn_left", ("manager",), "body", from_walk=True),
    Clip("StopTurnRight", 1.6, "stop_turn_right", ("business",), "body", from_walk=True),
    Clip("Board", WALK_FRAMES / 30, "board", ("astronaut",), "body", loop=True, from_walk=True),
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


def walk_matched():
    """The clips whose feet are Walk's, frame for frame."""
    return [c.name for c in CLIPS if c.walk_feet]
