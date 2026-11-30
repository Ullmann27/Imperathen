"""Ground the final original-youth derivative, without modifying original source bytes."""
from __future__ import annotations

import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory

from ground_death_clip import Glb, Rig, ground, measure


def ground_final_youth(path: Path) -> dict:
    """Apply the existing skin-aware solver after every deformation/weight pass.

    A candidate must not increase penetration or contact slip. Remaining
    residual slip is measured and remains subject to the existing release gate.
    Only the death animation pelvis translation and appended bytes may change.
    """
    original = Glb(path)
    rig = Rig(original)
    clip = rig.animation("death")
    before = measure(rig, clip)
    with TemporaryDirectory(prefix="imperathen-youth-fall-") as directory:
        candidate = Path(directory) / path.name
        report = ground(path, candidate)
        if report.get("skipped"):
            raise ValueError(f"{path}: expected an ungrounded final derivative")
        final = Glb(candidate)
        after_rig = Rig(final)
        after = measure(after_rig, after_rig.animation("death"))
        for key in ("max_sole_penetration_m", "max_hull_penetration_m",
                    "max_sole_slip_m", "max_contact_slip_m"):
            if after[key] > before[key] + 0.0001:
                raise ValueError(f"{path}: {key} regressed {before[key]} -> {after[key]}")
        if after["max_sole_penetration_m"] > .01 or after["max_hull_penetration_m"] > .01:
            raise ValueError(f"{path}: grounded fall still penetrates the reference plane")
        if final.binary[:len(original.binary)] != original.binary:
            raise ValueError(f"{path}: original derivative binary prefix changed")
        for key in ("meshes", "skins", "nodes", "materials", "textures", "images"):
            if original.document.get(key) != final.document.get(key):
                raise ValueError(f"{path}: {key} changed during death grounding")
        original_animations = [item for item in original.document["animations"] if item.get("name") != "death"]
        final_animations = [item for item in final.document["animations"] if item.get("name") != "death"]
        if original_animations != final_animations:
            raise ValueError(f"{path}: non-death animation changed")
        payload = candidate.read_bytes()
        path.write_bytes(payload)
    report.update({"before": before, "after": after,
                   "sha256_after": hashlib.sha256(payload).hexdigest(),
                   "floor_limit_m": .01,
                   "slip_release_limit_m": .015,
                   "slip_within_release_limit": after["max_sole_slip_m"] <= .015,
                   "original_derivative_prefix_preserved": True,
                   "other_animations_preserved": True})
    print("YOUTH_FALL_GROUNDED", path.name, before, after, flush=True)
    return report
