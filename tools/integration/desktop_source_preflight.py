#!/usr/bin/env python3
"""Bind IMPERATHEN's original FDX dialogue rows to stable source IDs, not runtime.

Inputs are the checked R04 prepare output, the four original DOCX files and
an inventory from the repository's existing authoring_review.py. No native
provider service, runtime resource or save file is written or executed.
"""
from __future__ import annotations

import argparse
from collections import Counter
from dataclasses import dataclass
import hashlib
import io
import json
from pathlib import Path
import re
import sys
from typing import Any
from xml.etree import ElementTree as ET
import zipfile

MAX_BYTES = 16 * 1024 * 1024
PREPARED = {
    "main": ("IMPERATHEN_Band_1-4_Gesamtimport.fdx", 3624, 113, 1130),
    "side": ("IMPERATHEN_Nebenquests_96_Articy_Import.fdx", 2016, 96, 192),
}
INDEX_FILE = "mission_production_index.json"
SOURCE_SCHEMA = "imperathen.authoring-production-index/v1"
TARGET_SCHEMA = "imperathen.authoring-targets/v1"
SHA256 = re.compile(r"[0-9a-f]{64}\Z")
SCENE_ID = re.compile(r"(?:(?:IV|III|II|I)-[0-9]{2}|NQ-[1-4]-[0-9]{2})\Z")
DOCX_DIALOGUE = re.compile(r"^(?:[0-9]{2} · [^:]+:|(?:AUFTRAGGEBER|SPIELER) \[[^]]+\]:)")


def require(condition: object, message: str) -> None:
    if not condition:
        raise ValueError(message)


def raw(path: Path) -> bytes:
    require(path.is_file() and not path.is_symlink(), f"Missing or unsafe input: {path.name}")
    with path.open("rb") as stream:
        data = stream.read(MAX_BYTES + 1)
    require(0 < len(data) <= MAX_BYTES, f"Input size outside limits: {path.name}")
    return data


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def text_digest(value: str) -> str:
    return digest(value.encode("utf-8"))


def unique_pairs(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    result: dict[str, Any] = {}
    for key, value in pairs:
        require(key not in result, f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def invalid_number(constant: str) -> None:
    raise ValueError(f"Invalid JSON number: {constant}")


def json_object(data: bytes) -> dict[str, Any]:
    result = json.loads(data, object_pairs_hook=unique_pairs, parse_constant=invalid_number)
    require(isinstance(result, dict), "Expected a JSON object")
    return result


@dataclass(frozen=True)
class FdxLine:
    speaker: str
    text: str
    parenthetical: str | None


@dataclass
class FdxScene:
    source_id: str
    title: str
    dialogue: list[FdxLine]


def parse_fdx(data: bytes) -> tuple[list[FdxScene], int]:
    require(b"<!DOCTYPE" not in data.upper() and b"<!ENTITY" not in data.upper(), "FDX must not define a DTD or entities")
    root = ET.fromstring(data.decode("utf-8-sig"))
    require(root.tag == "FinalDraft" and root.get("DocumentType") == "Script", "Expected a Final Draft Script")
    content = root.findall("Content")
    require(len(content) == 1 and all(e.tag == "Paragraph" for e in content[0]), "Invalid FDX Content")
    scenes: list[FdxScene] = []
    ids: set[str] = set()
    speaker: str | None = None
    parenthetical: str | None = None
    for paragraph in content[0]:
        kind = paragraph.get("Type")
        value = "".join(node.text or "" for node in paragraph.findall("Text"))
        if kind == "Scene Heading":
            sid, delim, title = value.partition(" · ")
            require(speaker is None and delim and title and SCENE_ID.fullmatch(sid), "Invalid scene heading or orphaned speaker")
            require(sid not in ids, f"Duplicate FDX scene ID: {sid}")
            ids.add(sid)
            scenes.append(FdxScene(sid, title, []))
        elif kind == "Character":
            require(scenes and speaker is None and value.strip(), "Missing previous line or invalid FDX speaker")
            speaker, parenthetical = value, None
        elif kind == "Parenthetical":
            require(speaker is not None and parenthetical is None and value.startswith("(") and value.endswith(")"), "Unexpected FDX parenthetical")
            parenthetical = value[1:-1]
        elif kind == "Dialogue":
            require(scenes and speaker is not None and value.strip(), "FDX Dialogue has no valid Character")
            assert speaker is not None
            scenes[-1].dialogue.append(FdxLine(speaker, value, parenthetical))
            speaker, parenthetical = None, None
        elif kind == "Action":
            require(speaker is None, "FDX Action breaks a Character-to-Dialogue binding")
        else:
            raise ValueError(f"Unreviewed FDX paragraph type: {kind}")
    require(speaker is None and scenes, "Invalid FDX ending or no scenes")
    return scenes, len(content[0])


WORD_NS = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"


def docx_paragraphs(data: bytes) -> list[str]:
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        members = [r for r in archive.infolist() if r.filename == "word/document.xml"]
        require(len(members) == 1 and 0 < members[0].file_size <= MAX_BYTES, "Invalid DOCX main document member")
        with archive.open(members[0]) as source:
            markup = source.read(MAX_BYTES + 1)
    require(len(markup) == members[0].file_size and b"<!DOCTYPE" not in markup.upper() and b"<!ENTITY" not in markup.upper(), "Invalid DOCX document XML")
    document = ET.fromstring(markup.decode("utf-8-sig"))
    require(document.tag == WORD_NS + "document", "Unexpected DOCX document root")
    body = document.find(WORD_NS + "body")
    require(body is not None, "Missing DOCX document body")
    assert body is not None
    result: list[str] = []
    for paragraph in body.findall(WORD_NS + "p"):
        content: list[str] = []
        for item in paragraph:
            if item.tag == WORD_NS + "r":
                runs = [item]
            elif item.tag == WORD_NS + "hyperlink":
                runs = item.findall(WORD_NS + "r")
            else:
                continue
            for run in runs:
                for token in run:
                    if token.tag == WORD_NS + "t":
                        content.append(token.text or "")
                    elif token.tag in (WORD_NS + "tab", WORD_NS + "ptab"):
                        content.append("\t")
                    elif token.tag == WORD_NS + "cr" or (token.tag == WORD_NS + "br" and token.get(WORD_NS + "type", "textWrapping") == "textWrapping"):
                        content.append("\n")
                    elif token.tag == WORD_NS + "noBreakHyphen":
                        content.append("-")
        result.append("".join(content))
    return result


def original_paragraphs(index: dict[str, Any], directory: Path) -> tuple[dict[int, list[str]], dict[str, str]]:
    matches: dict[str, list[bytes]] = {}
    for path in sorted(directory.glob("*.docx")):
        data = raw(path)
        matches.setdefault(digest(data), []).append(data)
    result: dict[int, list[str]] = {}
    hashes: dict[str, str] = {}
    for row in index["sources"]:
        band, expected = row["band"], row["sha256"]
        require(type(band) is int and band in range(1, 5) and band not in result, "Invalid or repeated source band")
        require(isinstance(expected, str) and SHA256.fullmatch(expected), f"Invalid DOCX SHA for band {band}")
        candidates = matches.get(expected, [])
        require(len(candidates) == 1, f"Expected exactly one byte-matched original DOCX for band {band}")
        result[band] = docx_paragraphs(candidates[0])
        hashes[str(band)] = expected
    require(set(result) == {1, 2, 3, 4}, "Four original screenplay bands required")
    return result, hashes


def verify_runtime(target: dict[str, Any], timeline: dict[str, Any], main_ids: set[str]) -> dict[str, Any]:
    require(target["schema"] == TARGET_SCHEMA, "Use the existing repo authoring inventory")
    timeline_ids = [row["id"] for row in timeline["missions"]]
    require(len(timeline_ids) == len(set(timeline_ids)) and set(timeline_ids) == main_ids, "FDX main IDs differ from campaign timeline")
    runtime_order: list[str] = target["mission_order"]
    require(bool(runtime_order) and len(runtime_order) == len(set(runtime_order)) and set(runtime_order) <= main_ids, "Runtime inventory has unrecognized scene IDs")
    stable_save: list[str] = target["indexed_steps"]
    require(len(stable_save) == len(set(stable_save)) and all(isinstance(s, str) for s in stable_save), "Invalid save step sequence")
    signature = digest(json.dumps(stable_save, ensure_ascii=True, separators=(",", ":")).encode())
    require(signature == target["save_order_sha256"], "Runtime save-order digest is inconsistent")
    by_mission: dict[str, list[dict[str, Any]]] = {sid: [] for sid in runtime_order}
    target_keys: set[str] = set()
    indexed_found: dict[int, str] = {}
    option_count = 0
    for row in target["targets"]:
        key, index, options = row["key"], row["save_index"], row["choices"]
        parts = key.split("/")
        require(len(parts) == 3 and parts[0] in by_mission and parts[1] in {"step", "bridge", "slice"} and bool(parts[2]), "Unknown runtime target type")
        require(key not in target_keys and len(options) == len(set(options)) and all(isinstance(s, str) and s for s in options), f"Duplicate target or choices: {key}")
        target_keys.add(key)
        if parts[1] == "step":
            require(type(index) is int and 0 <= index < len(stable_save) and index not in indexed_found and stable_save[index] == parts[2], f"Save order changed: {key}")
            indexed_found[index] = parts[2]
        else:
            require(index is None, f"Optional path cannot occupy a base save index: {key}")
        by_mission[parts[0]].append({"key": key, "save_index": index, "choices": options})
        option_count += len(options)
    require(len(indexed_found) == len(stable_save), "Model does not account for every persistent index")
    target_hashes = target["files_sha256"]
    require(set(target_hashes) == {"index.json", *(f"{m}.json" for m in runtime_order)} and all(SHA256.fullmatch(x) for x in target_hashes.values()), "Wrong hashed runtime inventory")
    return {"campaign_timeline_missions": len(timeline_ids), "band1_runtime_missions": len(runtime_order), "stable_save_steps": len(stable_save), "save_order_sha256": signature, "runtime_targets": len(target_keys), "runtime_choices": option_count, "target_files_sha256": target_hashes, "missions": by_mission}


def audit(inputs: Path, docx_dir: Path, target_data: bytes, timeline_data: bytes) -> dict[str, Any]:
    index_raw = raw(inputs / INDEX_FILE)
    index = json_object(index_raw)
    require(index["schema"] == SOURCE_SCHEMA, "Wrong private authoring source inventory")
    paragraphs, docx_hashes = original_paragraphs(index, docx_dir)
    all_document_lines = {(band, i) for band, items in paragraphs.items() for i, text in enumerate(items) if DOCX_DIALOGUE.match(text)}
    seen_paragraphs: set[tuple[int, int]] = set()
    seen_scene_ids: set[str] = set()
    seen_dialogue_ids: set[str] = set()
    ledger: list[dict[str, Any]] = []
    sections: dict[str, Any] = {}
    cast_rows = index["unresolved_cast_bindings"]
    unresolved = {row["dialogue_id"]: row for row in cast_rows}
    require(len(unresolved) == len(cast_rows), "Duplicate unresolved dialogue binding")
    verified_unresolved: set[str] = set()
    for kind, (filename, expected_paragraphs, expected_scenes, expected_lines) in PREPARED.items():
        source = raw(inputs / filename)
        scenes, count = parse_fdx(source)
        expected = [row for row in index["missions"] if row["kind"] == kind]
        require(count == expected_paragraphs and len(scenes) == expected_scenes and sum(len(s.dialogue) for s in scenes) == expected_lines, f"FDX {kind} dimensions changed")
        require([scene.source_id for scene in scenes] == [row["id"] for row in expected], f"FDX {kind} scene sequence differs")
        talk_counter: Counter[str] = Counter()
        for scene, mission in zip(scenes, expected, strict=True):
            sid, band = scene.source_id, mission["band"]
            require(sid not in seen_scene_ids and scene.title == mission["title"], f"Repeated scene or changed title: {sid}")
            require(mission["source_sha256"] == docx_hashes[str(band)], f"Source band hash changed: {sid}")
            heading = mission["heading_paragraphs"][0]
            heading_index = heading["paragraph_index"]
            require(type(heading_index) is int and 0 <= heading_index < len(paragraphs[band])
                    and paragraphs[band][heading_index] == heading["text"] == f"{sid} · {scene.title}",
                    f"Original DOCX scene heading mismatch: {sid}")
            seen_scene_ids.add(sid)
            require(len(scene.dialogue) == len(mission["dialogues"]), f"FDX Dialogue count changed: {sid}")
            fragments: list[dict[str, Any]] = []
            for i, (fdx, line) in enumerate(zip(scene.dialogue, mission["dialogues"], strict=True), start=1):
                did = line["id"]
                require(did == f"{sid}:D{i:02}" and did not in seen_dialogue_ids, f"Wrong or repeated dialogue ID: {did}")
                seen_dialogue_ids.add(did)
                require((fdx.speaker, fdx.text, fdx.parenthetical) == (line["speaker"], line["text"], line.get("direction")), f"FDX speaker, text or direction changed: {did}")
                doc_row = line["source"]
                doc_index = doc_row["paragraph_index"]
                key = (band, doc_index)
                require(key in all_document_lines and key not in seen_paragraphs and paragraphs[band][doc_index] == doc_row["text"], f"Original DOCX dialogue paragraph mismatch: {did}")
                require(doc_row["text"].endswith(": " + fdx.text) and (f" · {fdx.speaker}: " in doc_row["text"] or doc_row["text"].startswith(f"{fdx.speaker} [")), f"Original speaker/text parse mismatch: {did}")
                seen_paragraphs.add(key)
                resolved = "authoring_role_only"
                if did in unresolved:
                    item = unresolved[did]
                    require(item["mission_id"] == sid and item["speaker"] == fdx.speaker and item["source_paragraph"] == doc_index and item["state"] == "requires_director_review", f"Unresolved role record mismatch: {did}")
                    verified_unresolved.add(did)
                    resolved = "requires_director_review"
                elif line.get("role_binding") == "runtime_actor_required":
                    resolved = "runtime_actor_required"
                talk_counter[" ".join(fdx.text.split())] += 1
                fragments.append({"source_dialogue_id": did, "source_role": fdx.speaker, "role_state": resolved, "original_docx_paragraph_zero_based": doc_index, "exact_text_sha256": text_digest(fdx.text), "native_fragment_id": None, "runtime_target": None})
            ledger.append({"scene_id": sid, "source_kind": kind, "source_band": band, "native_scene_id": None, "dialogues": fragments})
        sections[kind] = {"source_sha256": digest(source), "fdx_paragraphs": count, "scenes": len(scenes), "dialogues": expected_lines, "distinct_normalized_dialogue_texts": len(talk_counter), "most_repeated_dialogue_count": max(talk_counter.values())}
    require(seen_paragraphs == all_document_lines and len(seen_scene_ids) == len(index["missions"]) == 209, "Source scenes or dialogue paragraphs omitted")
    require(verified_unresolved == set(unresolved), "Unreviewed unresolved-role record")
    main_ids = {row["scene_id"] for row in ledger if row["source_kind"] == "main"}
    runtime = verify_runtime(json_object(target_data), json_object(timeline_data), main_ids)
    return {"schema": "imperathen.desktop-source-preflight/v1", "source_only": True, "native_articy_project": False, "native_generic_engine_export_verified": False, "native_rokoko_skeleton_verified": False, "runtime_approved": False, "source_parity_verified": True, "sources": sections, "original_docx_sha256_by_band": docx_hashes, "source_index_sha256": digest(index_raw), "target_inventory_sha256": digest(target_data), "timeline_sha256": digest(timeline_data), "runtime_reference_only": runtime, "require_director_review": sorted(verified_unresolved), "dynamic_runtime_actor_rows": sum(line["role_state"] == "runtime_actor_required" for m in ledger for line in m["dialogues"]), "scene_and_dialogue_ledger": ledger}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--prepared", required=True, type=Path, help="R04 prepare output directory")
    parser.add_argument("--docx-directory", required=True, type=Path, help="Directory with four byte-identical screenplay DOCX originals")
    parser.add_argument("--runtime-targets", required=True, type=Path, help="Existing authoring_review.py inventory JSON")
    parser.add_argument("--timeline", required=True, type=Path, help="Tracked mission_timeline.json from the same commit")
    parser.add_argument("--output", required=True, type=Path, help="New report path outside runtime")
    args = parser.parse_args()
    try:
        output_parts = args.output.resolve().parts
        require("prototype" not in output_parts, "The source-only report must not enter the game runtime")
        report = audit(args.prepared / "01_Quellen", args.docx_directory, raw(args.runtime_targets), raw(args.timeline))
        encoded = (json.dumps(report, ensure_ascii=False, indent=2, allow_nan=False) + "\n").encode("utf-8")
        with args.output.open("xb") as stream:
            stream.write(encoded)
        require(args.output.read_bytes() == encoded, "Report readback failed")
    except (OSError, ValueError, KeyError, TypeError, ET.ParseError, zipfile.BadZipFile) as error:
        print(f"DESKTOP_SOURCE_PREFLIGHT_BLOCKED: {error}", file=sys.stderr)
        return 2
    print("DESKTOP_SOURCE_PARITY_PASS: 209 scenes and 1,322 dialogue fragments; native export and runtime remain unverified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
