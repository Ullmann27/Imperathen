#!/usr/bin/env python3
"""Read-only, fail-closed IMPERATHEN first-pass NPC speech coverage audit.

No synthesis or fabricated recordings: real source voice manifest lines only.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys

CORE = ("marcus", "julia", "silvanus", "sextus", "cassia", "aurelia")
CATEGORIES = ("woman", "man", "girl", "boy", "old_woman", "old_man")
POOL_VARIANTS = 4
REQUIRED_BARKS = ("greeting", "alarm")

def audit(manifest: dict) -> dict:
    speakers = manifest.get("speakers", {})
    lines = manifest.get("lines", [])
    if not isinstance(speakers, dict) or not isinstance(lines, list):
        raise ValueError("Invalid voice manifest structure")
    recorded = {}
    seen_ids = set()
    errors = []
    for line in lines:
        if not isinstance(line, dict):
            errors.append("Non-object voice manifest entry")
            continue
        key = line.get("line_id")
        sid = line.get("speaker_id")
        if not isinstance(key, str) or not key or key in seen_ids:
            errors.append("Missing or repeated line_id")
            continue
        seen_ids.add(key)
        if not isinstance(sid, str) or not sid:
            errors.append("Missing speaker_id")
            continue
        recorded[sid] = recorded.get(sid, 0) + 1
    core_missing = [name for name in CORE if recorded.get(name, 0) < 1]
    pool_missing = []
    for category in CATEGORIES:
        for index in range(POOL_VARIANTS):
            sid = f"npc_{category}_{index}"
            for bark in REQUIRED_BARKS:
                if f"pool.{sid}.{bark}" not in seen_ids:
                    pool_missing.append(f"pool.{sid}.{bark}")
    named_unvoiced = sorted(name for name in speakers if recorded.get(name, 0) == 0)
    # Pitch separation is a measurable voice-design dimension, not proof of
    # actual perceptual distinction. Speech/character reviews remain mandatory.
    f0 = {}
    for sid, spec in speakers.items():
        median = spec.get("reference_f0_median_hz") if isinstance(spec, dict) else None
        if type(median) in (int, float) and median > 0:
            f0[sid] = float(median)
    enough_pitch_profiles = len({round(value / 10) for value in f0.values()}) >= 4
    approved = not (errors or core_missing or pool_missing or named_unvoiced) and enough_pitch_profiles
    return {
        "schema": "imperathen.first-pass-voice-coverage/v1",
        "manifest_speaker_count": len(speakers),
        "recorded_line_count": len(lines),
        "named_unvoiced": named_unvoiced,
        "core_missing": core_missing,
        "npc_pool_missing_count": len(pool_missing),
        "npc_pool_missing_sample": pool_missing[:18],
        "distinct_reference_pitch_bands_10hz": len({round(value / 10) for value in f0.values()}),
        "manifest_errors": errors,
        "voice_coverage_approved": approved,
        "device_voice_review_approved": False,
        "note": "Unique speaker ID or synthetic pitch alone does not establish a distinctive natural voice.",
    }

def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--manifest", type=Path, default=Path("prototype/assets/audio/voice/manifest.json"))
    p.add_argument("--report", type=Path)
    p.add_argument("--strict", action="store_true", help="Block APK when first-pass dialogue/pool assets are missing")
    args = p.parse_args()
    try:
        result = audit(json.loads(args.manifest.read_text(encoding="utf-8")))
        if args.report:
            args.report.parent.mkdir(parents=True, exist_ok=True)
            args.report.write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(json.dumps(result, ensure_ascii=False))
        return 2 if args.strict and not result["voice_coverage_approved"] else 0
    except (OSError, ValueError, TypeError, json.JSONDecodeError) as error:
        print(f"IMPERATHEN_VOICE_GATE_BLOCKED: {type(error).__name__}: {error}", file=sys.stderr)
        return 2

if __name__ == "__main__":
    raise SystemExit(main())
