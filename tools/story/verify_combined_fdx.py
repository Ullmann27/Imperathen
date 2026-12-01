#!/usr/bin/env python3
"""Verify the combined Final Draft (FDX) import file against the four original
screenplay DOCX volumes without publishing any dialogue text.

Checks (all text-free, only counts and SHA-256 fingerprints are reported):
  * paragraph type counts of the FDX (Scene Heading, Character, Dialogue, Action),
  * every FDX scene heading maps to exactly one DOCX main mission (ID + title),
  * per scene: same speaker sequence and same spoken line fingerprints,
  * optional expected counts (defaults: the handoff values 113/1130/1130/1251).

Exit 0: FDX matches the DOCX sources and the expected counts; 1: mismatch;
2: unreadable input. A pass is not a native articy import or runtime approval.
"""

from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parent))
import audit_screenplays as screenplays  # noqa: E402

EXPECTED = {"Scene Heading": 113, "Character": 1130, "Dialogue": 1130, "Action": 1251}
HEADING = re.compile(r"^(I|II|III|IV)-(\d{2})\s*·\s*(.+)$")
MAX_FDX_BYTES = 32 * 1024 * 1024


def sha(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def strip_quotes(value: str) -> str:
    value = value.strip()
    for left, right in (("„", "“"), ('"', '"'), ("»", "«")):
        if value.startswith(left) and value.endswith(right) and len(value) >= 2:
            return value[len(left):-len(right)].strip()
    return value


def read_fdx(path: Path) -> list[tuple[str, str]]:
    raw = path.read_bytes()
    if len(raw) > MAX_FDX_BYTES:
        raise ValueError("FDX exceeds 32 MiB")
    if b"<!DOCTYPE" in raw or b"<!ENTITY" in raw:
        raise ValueError("DTD/entity declarations are not supported")
    root = ET.fromstring(raw)
    if root.tag != "FinalDraft":
        raise ValueError("not a Final Draft document")
    result = []
    for paragraph in root.iterfind("./Content/Paragraph"):
        text = "".join(part.text or "" for part in paragraph.iter("Text"))
        result.append((paragraph.get("Type", ""), screenplays.normalized(text)))
    return result


def fdx_scenes(paragraphs: list[tuple[str, str]]) -> tuple[list[dict], list[str]]:
    scenes: list[dict] = []
    problems: list[str] = []
    speaker = None
    for kind, text in paragraphs:
        if kind == "Scene Heading":
            match = HEADING.fullmatch(text)
            if not match:
                problems.append(f"unparsed_scene_heading:{sha(text)[:12]}")
                scenes.append({"id": None, "title": text, "lines": []})
            else:
                scenes.append({"id": f"{match.group(1)}-{match.group(2)}", "title": match.group(3), "lines": []})
            speaker = None
        elif kind == "Character":
            speaker = text
        elif kind == "Dialogue":
            if not scenes or speaker is None:
                problems.append("dialogue_without_scene_or_speaker")
                continue
            scenes[-1]["lines"].append((speaker, strip_quotes(text)))
            speaker = None
    return scenes, problems


def verify(fdx: Path, sources: list[Path], expected: dict) -> dict:
    paragraphs = read_fdx(fdx)
    counts = Counter(kind for kind, _ in paragraphs)
    scenes, problems = fdx_scenes(paragraphs)
    missions = {}
    volumes = []
    for source in sources:
        parsed = screenplays.parse_source(source)
        volumes.append({"band": parsed["band"], "sha256": parsed["sha256"], "missions": len(parsed["missions"])})
        for mission in parsed["missions"]:
            missions[mission["id"]] = mission
    findings: list[dict] = [{"code": code} for code in problems]
    for kind, value in expected.items():
        if counts.get(kind, 0) != value:
            findings.append({"code": "count_mismatch", "type": kind, "expected": value, "actual": counts.get(kind, 0)})
    seen = set()
    matched_lines = 0
    per_scene = []
    for scene in scenes:
        sid = scene["id"]
        entry = {"id": sid, "lines": len(scene["lines"]), "status": "match"}
        if sid is None or sid not in missions:
            entry["status"] = "missing_in_docx"
            findings.append({"code": "scene_missing_in_docx", "id": sid})
        elif sid in seen:
            entry["status"] = "duplicate"
            findings.append({"code": "duplicate_scene", "id": sid})
        else:
            seen.add(sid)
            mission = missions[sid]
            if screenplays.normalized(mission["title"]) != scene["title"]:
                entry["status"] = "title_mismatch"
                findings.append({"code": "title_mismatch", "id": sid})
            docx_lines = [(d["speaker"].strip().upper(), screenplays.normalized(d["text"])) for d in mission["dialogue"]]
            fdx_lines = [(s.strip().upper(), t) for s, t in scene["lines"]]
            if [s for s, _ in docx_lines] != [s for s, _ in fdx_lines]:
                entry["status"] = "speaker_sequence_mismatch"
                findings.append({"code": "speaker_sequence_mismatch", "id": sid,
                                 "docx_lines": len(docx_lines), "fdx_lines": len(fdx_lines)})
            else:
                differing = [i for i, (a, b) in enumerate(zip(docx_lines, fdx_lines)) if a[1] != b[1]]
                matched_lines += len(fdx_lines) - len(differing)
                if differing:
                    entry["status"] = "line_text_mismatch"
                    entry["differing_line_indexes"] = differing
                    findings.append({"code": "line_text_mismatch", "id": sid, "count": len(differing)})
            entry["fingerprint"] = sha("\0".join(s + "\x1f" + t for s, t in fdx_lines))
        per_scene.append(entry)
    for missing in sorted(set(missions) - seen):
        findings.append({"code": "docx_mission_missing_in_fdx", "id": missing})
    return {
        "schema_version": 1,
        "tool": "tools/story/verify_combined_fdx.py",
        "fdx_sha256": screenplays.file_fingerprint(fdx),
        "fdx_bytes": fdx.stat().st_size,
        "paragraph_counts": dict(sorted(counts.items())),
        "paragraphs_total": len(paragraphs),
        "expected_counts": expected,
        "volumes": sorted(volumes, key=lambda v: v["band"]),
        "scenes": len(scenes),
        "docx_main_missions": len(missions),
        "dialogue_lines_matched_exactly": matched_lines,
        "per_scene": per_scene,
        "findings": findings,
        "status": "match" if not findings else "mismatch",
        "scope": "Text-free structural comparison; not a native articy import, voice or runtime approval.",
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("fdx", type=Path)
    parser.add_argument("sources", type=Path, nargs="+", help="Private local DOCX volumes")
    parser.add_argument("--report", type=Path)
    args = parser.parse_args(argv)
    try:
        report = verify(args.fdx, args.sources, dict(EXPECTED))
    except (OSError, ValueError, ET.ParseError, KeyError) as error:
        print(f"unreadable input: {error}", file=sys.stderr)
        return 2
    summary = {k: report[k] for k in ("status", "paragraph_counts", "paragraphs_total", "scenes",
                                       "docx_main_missions", "dialogue_lines_matched_exactly")}
    summary["findings"] = len(report["findings"])
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    if args.report:
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return 0 if report["status"] == "match" else 1


if __name__ == "__main__":
    raise SystemExit(main())
