#!/usr/bin/env python3
"""Prove staged rendered GLBs and Meshy review tiers are in the actual Android export.

Source originals are excluded deliberately; only game derivatives must resolve.
Presence is not a claim of animation, collision, role assignment or device FPS.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path, PurePosixPath
import zipfile

from validate_android_apk import resolve_resource, record_payload_hash


def runtime_glbs(project: Path) -> list[str]:
    root = project / "assets"
    result = []
    for path in sorted(root.rglob("*.glb")):
        relative = path.relative_to(project)
        if path.is_symlink() or any((ancestor / ".gdignore").is_file()
                                   for ancestor in path.parents if ancestor == root or root in ancestor.parents):
            continue
        if "source" in relative.parts:
            continue
        result.append(relative.as_posix())
    return result


def verify_staged_derivatives(project: Path, receipt: dict, catalog: dict) -> None:
    rows = receipt["assets"]
    if receipt["requested"] != 19 or receipt["staged"] != 19 or len(rows) != 19 or len({r["task_id"] for r in rows}) != 19:
        raise ValueError("Incomplete exact original family inventory")
    roles = {"static_review": 13, "animated_candidate": 3, "owner_story": 2, "world_temple": 1}
    expected_files = set()
    stable_ids = set()
    expected_review = {}
    expected_city = {}
    for role, count in roles.items():
        if sum(r["role"] == role for r in rows) != count:
            raise ValueError("Wrong staged role count")
    for row in rows:
        role = row["role"]
        stable_id = row["stable_id"]
        if not isinstance(stable_id, str) or not re.fullmatch(r"[a-z0-9_]+", stable_id) or stable_id in stable_ids:
            raise ValueError("Invalid or duplicate stable family identity")
        stable_ids.add(stable_id)
        levels = {0,1,2,3} if role in ("animated_candidate","owner_story") else {0,1,2} if role=="world_temple" else {0,1}
        if len(row["tiers"]) != len(levels) or {t["level"] for t in row["tiers"]} != levels:
            raise ValueError("Incomplete LODs")
        family_tiers = {}
        for tier in row["tiers"]:
            level = tier["level"]
            if role in ("animated_candidate", "owner_story"):
                expected = f"assets/meshy/characters/{stable_id}_{level}.glb"
            elif role == "static_review":
                expected = f"assets/meshy/recovery/{stable_id}_{level}.glb"
            elif role == "world_temple" and stable_id == "building_roman_imperial_temple":
                expected = f"assets/world/roman_meshy_temple_{level}.glb"
            else:
                raise ValueError("Invalid derivative role or temple identity")
            if tier["path"] != expected:
                raise ValueError("Derivative path does not match family and LOD: " + stable_id)
            family_tiers[level] = "res://" + expected
            path = PurePosixPath(tier["path"])
            if path.is_absolute() or ".." in path.parts or path.suffix != ".glb" or str(path) in expected_files:
                raise ValueError("Invalid or duplicate derivative")
            expected_files.add(str(path))
            target = project / str(path)
            if target.is_symlink() or target.stat().st_size != tier["bytes"]:
                raise ValueError("Derivative missing or size changed: " + str(path))
            with target.open("rb") as stream:
                if hashlib.file_digest(stream,"sha256").hexdigest()!=tier["sha256"]:
                    raise ValueError("Derivative changed: " + str(path))
        if role == "static_review":
            expected_review[row["task_id"]] = (stable_id, family_tiers)
        elif role in ("animated_candidate", "owner_story"):
            expected_city["meshy/characters/" + stable_id] = family_tiers
    if len(expected_files)!=49 or receipt["runtime_glbs"]!=49:
        raise ValueError("Wrong exact derivative inventory size")
    if not expected_files.issubset(runtime_glbs(project)):
        raise ValueError("Derivative would be excluded from the game export")
    def exact_tiers(family: dict, expected: dict) -> bool:
        tiers = family["tiers"]
        return len(tiers) == len(expected) and {t["level"]: t["path"] for t in tiers} == expected

    review_rows = catalog["families"]
    if (catalog.get("format") != "imperathen-meshy-recovery-catalog"
            or len(review_rows) != len(expected_review)
            or {r["source_task_id"] for r in review_rows} != set(expected_review)):
        raise ValueError("Recovery catalogue must contain only unresolved static review models")
    for family in review_rows:
        stable_id, tiers = expected_review[family["source_task_id"]]
        if (family.get("id") != "recovered_" + stable_id
                or family.get("category") != "source_review"
                or family.get("rig_status") != "review_only_not_an_npc"
                or not exact_tiers(family, tiers)):
            raise ValueError("Review catalogue binding mismatch: " + stable_id)
    for name,key in (("assets/meshy/recovery_catalog.json","catalog_sha256"),("assets/world/city_catalog.json","city_catalog_sha256")):
        if hashlib.sha256((project/name).read_bytes()).hexdigest()!=receipt[key]:
            raise ValueError("Catalogue changed after stage")
    city = json.loads((project / "assets/world/city_catalog.json").read_text(encoding="utf-8"))
    for identity, tiers in expected_city.items():
        matches = [family for family in city["families"] if family.get("id") == identity]
        if len(matches) != 1 or matches[0].get("category") != "models" or not exact_tiers(matches[0], tiers):
            raise ValueError("Runtime city catalogue binding mismatch: " + identity)


def verify(apk: Path, project: Path, recovery_report: Path) -> dict:
    receipt = json.loads(recovery_report.read_text(encoding="utf-8"))
    catalog_path = project / "assets/meshy/recovery_catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    if receipt.get("format") == "imperathen-rendered-runtime-stage-v2":
        verify_staged_derivatives(project,receipt,catalog)
        families=catalog["families"]
    else:
        rows = receipt["assets"]
        by_task = {r["task_id"]:r for r in rows}
        families = catalog["families"]
        if (len(rows) != len(by_task) or receipt["requested"] != len(rows)
                or receipt["requested"] == 0 or receipt["staged"] != receipt["requested"]
                or len(families) != len(rows)
                or {f["source_task_id"] for f in families} != set(by_task)):
            raise ValueError("Incomplete or duplicate canonical Meshy recovery")
        for family in families:
            row = by_task[family["source_task_id"]]
            if (row["status"] != "review_derivative_staged" or not row.get("private_original_verified")
                    or family["rig_status"] != "review_only_not_an_npc"
                    or {t["level"] for t in family["tiers"]} != {0, 1}
                    or {t["level"] for t in row["tiers"]} != {0, 1}):
                raise ValueError("Missing or misclassified recovered model: " + row["stable_id"])
            for tier in family["tiers"]:
                expected = next(t for t in row["tiers"] if t["level"] == tier["level"])
                resource = "assets/meshy/recovery/" + expected["path"]
                if (tier["path"] != "res://" + resource or PurePosixPath(expected["path"]).name != expected["path"]):
                    raise ValueError("Unexpected recovered model path")
                p = project / resource
                with p.open("rb") as stream:
                    if hashlib.file_digest(stream,"sha256").hexdigest() != expected["sha256"]:
                        raise ValueError("Recovered derivative changed: " + resource)
                if p.stat().st_size != expected["bytes"]:
                    raise ValueError("Recovered derivative size changed: " + resource)
    expected = runtime_glbs(project)
    for level in range(3):
        if "assets/world/roman_meshy_temple_%d.glb" % level not in expected:
            raise ValueError("Missing original temple derivative")
    if not expected:
        raise ValueError("Empty asset inventory")
    with zipfile.ZipFile(apk) as archive:
        names = set(archive.namelist())
        raw_catalog = "assets/assets/meshy/recovery_catalog.json"
        if raw_catalog not in names or archive.read(raw_catalog) != catalog_path.read_bytes():
            raise ValueError("Recovered catalogue absent or different in APK")
        if receipt.get("format") == "imperathen-rendered-runtime-stage-v2":
            city_catalog = project / "assets/world/city_catalog.json"
            if "assets/assets/world/city_catalog.json" not in names or archive.read("assets/assets/world/city_catalog.json") != city_catalog.read_bytes():
                raise ValueError("City catalogue absent or different in APK")
        payloads = [resolve_resource(archive,names,path) for path in expected]
        missing = [row["source"] for row in payloads if row["entry"] is None]
        for row in payloads:
            record_payload_hash(archive,row)
    return {"passed":not missing, "runtime_glbs":len(expected), "missing":missing,
            "recovered_review_families":len(families), "payloads":payloads,
            "recovered_original_families":receipt.get("staged"), "recovered_derivative_glbs":receipt.get("runtime_glbs"),
            "scope":"Actual APK GLB payloads; not a rig, role, visual or device acceptance"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--project", type=Path, required=True)
    parser.add_argument("--recovery-report", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        report = verify(args.apk, args.project, args.recovery_report)
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile) as exc:
        report = {"passed":False,"error":str(exc)}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print("RENDERED_APK_ASSET_INVENTORY", report.get("runtime_glbs",0), "passed", report["passed"])
    if not report["passed"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
