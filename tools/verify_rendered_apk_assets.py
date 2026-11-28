#!/usr/bin/env python3
"""Prove staged rendered GLBs and Meshy review tiers are in the actual Android export.

Source originals are excluded deliberately; only game derivatives must resolve.
Presence is not a claim of animation, collision, role assignment or device FPS.
"""
from __future__ import annotations

import argparse
import hashlib
import json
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
    for role, count in roles.items():
        if sum(r["role"] == role for r in rows) != count:
            raise ValueError("Wrong staged role count")
    for row in rows:
        levels = {0,1,2,3} if row["role"] in ("animated_candidate","owner_story") else {0,1,2} if row["role"]=="world_temple" else {0,1}
        if len(row["tiers"]) != len(levels) or {t["level"] for t in row["tiers"]} != levels:
            raise ValueError("Incomplete LODs")
        for tier in row["tiers"]:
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
    if len(expected_files)!=49 or receipt["runtime_glbs"]!=49:
        raise ValueError("Wrong exact derivative inventory size")
    if not expected_files.issubset(runtime_glbs(project)):
        raise ValueError("Derivative would be excluded from the game export")
    review = {row["task_id"] for row in rows if row["role"]=="static_review"}
    if {r["source_task_id"] for r in catalog["families"]} != review or len(catalog["families"]) != 13:
        raise ValueError("Recovery catalogue must contain only unresolved static review models")
    for name,key in (("assets/meshy/recovery_catalog.json","catalog_sha256"),("assets/world/city_catalog.json","city_catalog_sha256")):
        if hashlib.sha256((project/name).read_bytes()).hexdigest()!=receipt[key]:
            raise ValueError("Catalogue changed after stage")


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
