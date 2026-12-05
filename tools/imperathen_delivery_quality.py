"""Fail-closed contract for same-source, measured IMPERATHEN build evidence."""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path
import re

FILENAME = "world-release-quality.json"
APPROVALS = Path("prototype/assets/meshy/cast_release_approvals.json")
REFERENCE_SHA256 = "08c2a0c4da2d5e07442290f29a2153057cf45edc61fc462faf63085ac8ad8543"
# Exact former ranks and placeholder legionaries: no alias or rename restores them.
DENIED_CAST_DIGESTS = {
    "03d36a8b00838c43017aaafd31c9ff5d73955e95f3125da33968f513b47c4d31",
    "e643c8d95b32873e4833e7865891d3ffd0e2f1e37a2aa72c544ed6f0ea938850",
    "ff7279745ab8ba3b04a5b6ac4a29c7cd3cf6f02fa364f193bb66ce553613961e",
    "0d6f8b2f2436bafb353df1f57ae68c3eb66fd9f41309e55961e3829fcf73108f",
    "4e03e4d61460f78694997c9b5088df2094a1b582f6a5dc68a94ba1a9ef7ea2aa",
    "a08dda90c48063ee97c00392e26fc0e58f40b62615a3d437b2d28d33a1275976",
    "bc31f3f2a88a2c87418ffb946ee73562689a847ca1715cfa7d1165e787fab133",
    "053c9e92836c749e6ac83cca3a29b23bc8de5675a2b7f10bdff63d691ac0b42d",
}
CATEGORIES = ("cast", "motion", "grasp", "solids", "houses", "family")
MINIMUM = {
    "cast": {"marcus", "julia", "silvanus"},
    "motion": {"marcus/walk", "marcus/jog", "marcus/run", "marcus/sprint", "arena/action_reaction"},
    "grasp": {"julia/cup", "silvanus/cup"},
    "solids": {"walls", "closed_doors", "furniture", "well", "terrain"},
    "houses": {"baker_home"},
    "family": {"julia", "silvanus"},
}


class QualityError(ValueError):
    """Distribution must stop when the exact complete proof is unavailable."""


def _is_digest(value, size=64):
    return type(value) is str and re.fullmatch(r"[0-9a-f]{%d}" % size, value) is not None


def _finite(value, lo, hi):
    return type(value) in (float, int) and lo <= value <= hi and math.isfinite(value)


def _exactly_true(row, *keys):
    return all(row.get(key) is True for key in keys)


def _zero(row, *keys):
    return all(type(row.get(key)) is int and row[key] == 0 for key in keys)


def _passed(cat, row):
    if row.get("status") != "pass":
        return False
    if cat == "cast":
        return (_is_digest(row.get("asset_sha256"))
                and row["asset_sha256"] == row.get("approved_asset_sha256")
                and row.get("old_or_generic") is False
                and _exactly_true(row, "visual_reference_match", "distinct_identity", "actual_lods_reviewed"))
    if cat == "motion":
        return (_exactly_true(row, "native_controller", "transition_or_action_complete")
                and _finite(row.get("sample_fps"), 60, 240)
                and _finite(row.get("planted_slip_m"), 0, .035)
                and _finite(row.get("solid_penetration_m"), 0, .002))
    if cat == "grasp":
        return (_exactly_true(row,"real_meshes", "outer_thumb_contact", "entire_sweep_certified")
                and _finite(row.get("sample_fps"), 60, 240)
                and row.get("sampled_phases") == ["approach", "hold", "release"]
                and type(row.get("outer_finger_zones")) is int and 3 <= row["outer_finger_zones"] <= 5
                and _finite(row.get("palm_gap_m"), 0, .008)
                and _zero(row, "penetrating_pairs", "vertices_inside_object_or_cup")
                and type(row.get("hold_frames")) is int and row["hold_frames"] >= 12)
    if cat == "solids":
        return (_exactly_true(row, "real_scene_geometry", "walk_run_sprint_tested")
                and row.get("traversed") is False and row.get("unresolved_overlap") is False)
    if cat == "houses":
        return _exactly_true(row, "real_door", "enter_exit_reenter", "interior_walkable")
    return _exactly_true(row, "exact_named_actor", "dialogue_and_control_return", "mission_states_checked")


def verify(path: Path, expected_commit: str, expected_fingerprint: str,
           approved_cast_path: Path) -> str:
    """Return the digest for the builder receipt. Never substitute old QA."""
    if path.is_symlink() or not path.is_file() or not 1 <= path.stat().st_size <= 16 * 1024**2:
        raise QualityError("World release evidence is missing, linked, or outside the size limit: "+str(path))
    data = path.read_bytes()
    try:
        proof = json.loads(data)
    except (ValueError, UnicodeError) as err:
        raise QualityError("World release evidence is not a valid JSON object") from err
    if (not isinstance(proof, dict) or type(proof.get("schema_version")) is not int
            or proof["schema_version"] != 1):
        raise QualityError("World release evidence schema v1 is required")
    if (not _is_digest(expected_commit, 40) or not _is_digest(expected_fingerprint)
            or proof.get("source_commit") != expected_commit
            or proof.get("source_fingerprint") != expected_fingerprint):
        raise QualityError("World release evidence belongs to a different source")
    inventory = proof.get("inventory")
    cases = proof.get("cases")
    if (proof.get("inventory_extractor") != "native_loaded_world_v1"
            or proof.get("inventory_closed") is not True
            or not isinstance(inventory, dict) or not isinstance(cases, dict)
            or set(inventory) != set(CATEGORIES) or set(cases) != set(CATEGORIES)):
        raise QualityError("World release inventory is not complete and closed")
    if approved_cast_path.is_symlink() or not approved_cast_path.is_file():
        raise QualityError("cast: source-controlled visual approvals are missing")
    try:
        approval = json.loads(approved_cast_path.read_bytes())
    except (ValueError, UnicodeError) as err:
        raise QualityError("cast: malformed source-controlled visual approvals") from err
    if (not isinstance(approval, dict) or approval.get("reference_sha256") != REFERENCE_SHA256
            or not isinstance(approval.get("accepted_assets"), dict)):
        raise QualityError("cast: reference is unpinned or visual approvals are missing")
    accepted = approval["accepted_assets"]
    cast_seen = set()
    for cat in CATEGORIES:
        ids = inventory[cat]
        rows = cases[cat]
        if (not isinstance(ids, list) or not ids or not all(type(i) is str and i.strip() == i and i for i in ids)
                or len(set(ids)) != len(ids) or not MINIMUM[cat].issubset(ids)
                or not isinstance(rows, list) or any(not isinstance(row, dict) for row in rows)):
            raise QualityError(f"{cat}: missing, duplicate, or malformed inventory")
        actual = [row.get("id") for row in rows]
        if (any(type(i) is not str for i in actual) or len(actual) != len(ids)
                or set(actual) != set(ids)):
            raise QualityError(f"{cat}: every inventoried case needs exactly one result")
        for row in rows:
            if not _passed(cat,row):
                raise QualityError(f"{cat}: {row['id']} is skipped, unapproved, or failed")
            if cat == "cast":
                pinned = accepted.get(row["id"])
                digest = row["asset_sha256"]
                if digest in DENIED_CAST_DIGESTS:
                    raise QualityError(f"cast: {row['id']} reused a forbidden earlier model")
                if (not isinstance(pinned,dict) or pinned.get("asset_sha256") != digest
                        or not _is_digest(pinned.get("actual_scene_review_sha256"))
                        or row.get("actual_scene_review_sha256") != pinned["actual_scene_review_sha256"]
                        or digest in cast_seen):
                    raise QualityError(f"cast: {row['id']} lacks an exact registered visual approval or repeats a model")
                cast_seen.add(digest)
    return hashlib.sha256(data).hexdigest()
