#!/usr/bin/env python3
"""Stage exact rendered derivatives. Original GLBs and temporary source URLs never enter the checkout."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import stat
import struct
import tempfile
import urllib.request
from urllib.parse import urlsplit
import zipfile

from inspect_meshy_glb import inspect_glb
from recover_meshy_sources import candidates, AUDIT

ROOT = Path(__file__).resolve().parents[2]
MANIFESTS = ROOT / "docs/20_meshy_assets"
MANIFEST = MANIFESTS / "FOLD7_RENDERED_ARCHIVES_20261128.json"
RIGGED = {"unit_legacy_mail_soldier", "unit_legacy_roman_legionary_segmentata", "unit_legacy_gladiator"}
OWNER = {"unit_legacy_blacksmith": "SEXTUS", "unit_legacy_tunic_villager": "VIBIUS"}
TEMPLE = "building_roman_imperial_temple"
CLIPS = {"idle", "march", "run", "talk", "work", "gather", "train", "attack", "block", "hit", "death"}
ARCHIVE_HOST = "d2ol7oe51mr4n9.cloudfront.net"


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def check_bytes(path: Path, entry: dict) -> None:
    if not path.is_file() or path.is_symlink() or path.stat().st_size != entry["bytes"] or digest(path) != entry["sha256"]:
        raise ValueError("Pinned file mismatch: " + path.name)


def get_archive(spec: dict, directory: Path) -> Path:
    path = directory / ("runtime-" + spec["label"] + ".zip")
    url = urlsplit(spec["url"])
    if (url.scheme != "https" or url.hostname != ARCHIVE_HOST or url.username
            or url.password or url.port not in (None, 443) or url.query or url.fragment):
        raise ValueError("Unexpected derivative host or URL")
    if not path.exists():
        temp = path.with_suffix(".part")
        try:
            with urllib.request.urlopen(spec["url"], timeout=90) as response, temp.open("wb") as stream:
                final = urlsplit(response.geturl())
                if final.scheme != "https" or final.hostname != ARCHIVE_HOST:
                    raise ValueError("Unexpected archive redirect")
                count = 0
                while chunk := response.read(1024 * 1024):
                    count += len(chunk)
                    if count > spec["bytes"]:
                        raise ValueError("Derivative archive larger than pinned receipt")
                    stream.write(chunk)
            check_bytes(temp, spec)
            temp.replace(path)
        finally:
            temp.unlink(missing_ok=True)
    check_bytes(path, spec)
    return path


def tier_path(name: str, role: str, level: int) -> str:
    if role == "animated_candidate":
        return f"assets/meshy/characters/{name}_{level}.glb"
    if role == "static_review":
        return f"assets/meshy/recovery/{name}_{level}.glb"
    if role == "world_temple" and name == TEMPLE:
        return f"assets/world/roman_meshy_temple_{level}.glb"
    raise ValueError("Unknown derivative role")


def check_model(path: Path, row: dict, tier: dict, animated: bool) -> None:
    check_bytes(path, tier)
    metrics = inspect_glb(path)
    if (not metrics["self_contained"] or metrics["triangles"] != tier["triangles"]
            or not 0 < metrics["triangles"] or metrics["primitives_with_normals"] != metrics["primitives"]):
        raise ValueError("Invalid derivative geometry " + path.name)
    if row["source_textured"] and not metrics["static_binary_gate"]:
        raise ValueError("Original material/texture contract failed " + path.name)
    if any(not img["size"] or max(img["size"]) > tier["max_texture_edge"] for img in metrics["images"]):
        raise ValueError("Invalid texture limit " + path.name)
    if animated:
        if not metrics["character_rig_gate"] or tier["bones"] != 15 or tier["tear_events"] != 0 or tier["tested_frames"] < 761:
            raise ValueError("Missing animated deformation proof " + path.name)
        with path.open("rb") as stream:
            header = stream.read(20)
            length = struct.unpack_from("<I", header, 12)[0]
            doc = json.loads(stream.read(length))
        if (len(doc["skins"]) != 1 or len(doc["skins"][0]["joints"]) != 15
                or {item["name"] for item in doc["animations"]} != CLIPS or set(tier["clips"]) != CLIPS):
            raise ValueError("CharacterCore bone/clip inventory mismatch " + path.name)


def unpack_archive(spec: dict, archive: Path, staging: Path, pinned: dict) -> list[dict]:
    with zipfile.ZipFile(archive) as z:
        info = z.infolist()
        names = [entry.filename for entry in info]
        if (len(names) != len(set(names)) or "receipt.json" not in names
                or sum(entry.file_size for entry in info) > 160_000_000
                or any(stat.S_ISLNK(entry.external_attr >> 16) or entry.flag_bits & 1 for entry in info)):
            raise ValueError("Unsafe or unexpected derivative archive")
        if z.getinfo("receipt.json").file_size > 1_000_000:
            raise ValueError("Oversized derivative receipt")
        receipt = json.loads(z.read("receipt.json"))
        if receipt["format"] != "imperathen-rendered-meshy-derivatives-v1" or receipt["source_verified"] is not True:
            raise ValueError("Missing source provenance")
        rows = receipt["families"]
        if len(rows) != len(spec["families"]) or {r["stable_id"] for r in rows} != set(spec["families"]):
            raise ValueError("Archive family set differs from pinned manifest")
        expected = {"receipt.json"}
        for row in rows:
            name = row["stable_id"]
            original = pinned[name]
            if (row["task_id"] != original["task_id"] or row["source_sha256"] != original["source_sha256"]
                    or row["source_bytes"] != original["source_bytes"]
                    or row["source_textured"] != bool(original.get("textured", False))):
                raise ValueError("Wrong original source for " + name)
            role = "animated_candidate" if spec["label"] == "R" else "world_temple" if name == TEMPLE else "static_review"
            levels = set(range(4)) if role == "animated_candidate" else {0, 1, 2} if role == "world_temple" else {0, 1}
            if row["role"] != role or {t["level"] for t in row["tiers"]} != levels or len(row["tiers"]) != len(levels):
                raise ValueError("Invalid role or LOD set " + name)
            for tier in row["tiers"]:
                if tier["path"] != tier_path(name, role, tier["level"]):
                    raise ValueError("Unexpected path")
                expected.add(tier["path"])
            extras = row.get("additional_files", [])
            if [x["path"] for x in extras] != (["assets/world/roman_temple_review.json"] if role == "world_temple" else []):
                raise ValueError("Unexpected additional files")
            expected.update(x["path"] for x in extras)
        if set(names) != expected:
            raise ValueError("Archive members differ from pinned role contract")
        # No extractall; only exact allowlisted game-resource paths.
        for row in rows:
            for tier in row["tiers"] + row.get("additional_files", []):
                path = PurePosixPath(tier["path"])
                if path.is_absolute() or ".." in path.parts or z.getinfo(str(path)).file_size != tier["bytes"]:
                    raise ValueError("Invalid archive member")
                # Static copies of the three now-animated families are validated but
                # not installed into the game. The archive is not used as padding.
                target = staging / spec["label"] / str(path)
                target.parent.mkdir(parents=True, exist_ok=True)
                with z.open(str(path)) as source, target.open("wb") as stream:
                    shutil.copyfileobj(source, stream, 1024 * 1024)
                if path.suffix == ".glb":
                    check_model(target, row, tier, row["role"] == "animated_candidate")
                else:
                    check_bytes(target, tier)
        return rows


def stage(project: Path, cache: Path, output: Path) -> dict:
    pinned = {row["stable_id"]: row for row in candidates(read_json(AUDIT)["rows"])}
    if len(pinned) != 19:
        raise ValueError("Canonical recovery inventory changed; review its exact task identities")
    config = read_json(MANIFEST)
    if config["schema"] != 1 or [s["label"] for s in config["archives"]] != ["A", "B", "C", "R"]:
        raise ValueError("Invalid archive manifest")
    cache.mkdir(parents=True, exist_ok=True)
    result = {}
    paths = {}
    review = []
    rig_catalog = []
    with tempfile.TemporaryDirectory(prefix="meshy-derived-stage-") as work:
        staging = Path(work)
        for spec in config["archives"]:
            rows = unpack_archive(spec, get_archive(spec, cache), staging, pinned)
            for row in rows:
                name, role = row["stable_id"], row["role"]
                if name in RIGGED and role == "static_review":
                    continue
                if name in result:
                    raise ValueError("Duplicate live family " + name)
                result[name] = row
                for item in row["tiers"] + row.get("additional_files", []):
                    if item["path"] in paths:
                        raise ValueError("Duplicate derivative path")
                    paths[item["path"]] = (staging / spec["label"] / item["path"], item)
                tiers = [{"level":t["level"], "path":"res://" + t["path"]} for t in row["tiers"]]
                if role == "static_review":
                    review.append({"id":"recovered_" + name,"name":name.replace("_"," ").title(),
                                   "category":"source_review","scale_status":"unverified_source_units",
                                   "rig_status":"review_only_not_an_npc","source_task_id":row["task_id"],"tiers":tiers})
                elif role == "animated_candidate":
                    rig_catalog.append({"id":"meshy/characters/" + name,"name":name.replace("_"," ").title(),
                                        "category":"models","tiers":tiers})
        # The two original owner identities are already staged by their dedicated,
        # stricter existing runtime importer. Verify the exact same original + LODs.
        for name, owner in OWNER.items():
            cfg = read_json(MANIFESTS / (owner + "_RUNTIME_CANDIDATE.json"))
            original = pinned[name]
            if cfg["asset"] != name or cfg["source_sha256"] != original["source_sha256"]:
                raise ValueError("Owner character original mismatch")
            row = {"stable_id":name,"task_id":original["task_id"],"source_sha256":original["source_sha256"],
                   "source_bytes":original["source_bytes"],"source_textured":True,
                   "role":"owner_story","tiers":[]}
            for i, item in enumerate(cfg["files"]):
                relative = tier_path(name,"animated_candidate",i)
                if item["name"] != Path(relative).name:
                    raise ValueError("Owner tier name mismatch")
                tier = dict(item, level=i, path=relative, bones=cfg["bones"], clips=cfg["clips"],
                            max_texture_edge=(2048,1024,512,256)[i])
                check_model(project / relative,row,tier,True)
                row["tiers"].append(tier)
            result[name] = row
        if set(result) != set(pinned) or len(review) != 13 or len(rig_catalog) != 3:
            raise ValueError("Incomplete staged source family set")
        # Check all collisions before mutating; never silently replace a different asset.
        for relative,(source,item) in paths.items():
            target=project/relative
            if target.exists():
                check_bytes(target,item)
        for relative,(source,item) in paths.items():
            target=project/relative
            target.parent.mkdir(parents=True,exist_ok=True)
            if not target.exists():
                temporary=target.with_suffix(target.suffix+".stage")
                shutil.copyfile(source,temporary)
                check_bytes(temporary,item)
                temporary.replace(target)
        catalog_path=project/"assets/meshy/recovery_catalog.json"
        catalog_path.write_text(json.dumps({"format":"imperathen-meshy-recovery-catalog","families":review},indent=2)+"\n",encoding="utf-8")
        city_path=project/"assets/world/city_catalog.json"
        city=read_json(city_path)
        for family in rig_catalog:
            existing=[r for r in city["families"] if r["id"]==family["id"]]
            if existing and existing!=[family]:
                raise ValueError("Conflicting city catalogue family")
            if not existing:
                city["families"].append(family)
        city["families"].sort(key=lambda r:(r["category"],r["id"]))
        city["family_count"]=len(city["families"])
        city["binary_count"]=sum(len(r["tiers"]) for r in city["families"])
        city_path.write_text(json.dumps(city,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    files=[t for row in result.values() for t in row["tiers"]]
    report={"format":"imperathen-rendered-runtime-stage-v2","requested":19,"staged":len(result),
            "assets":[result[k] for k in sorted(result)],"runtime_glbs":len(files),
            "static_review_families":len(review),"new_animated_families":len(rig_catalog),
            "owner_story_families":len(OWNER),"world_temple_families":1,
            "unique_derivative_bytes":sum(t["bytes"] for t in files),
            "catalog_sha256":digest(catalog_path),"city_catalog_sha256":digest(city_path),
            "source_originals_committed":False,"apk_verified":False}
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    return report


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project",type=Path,default=ROOT/"prototype")
    parser.add_argument("--cache",type=Path,required=True)
    parser.add_argument("--report",type=Path,required=True)
    args=parser.parse_args()
    report=stage(args.project.resolve(),args.cache.resolve(),args.report)
    print("MESHY_DERIVED_STAGE_PASS",report["staged"],"families",report["runtime_glbs"],"GLBs",report["unique_derivative_bytes"],"bytes")


if __name__=="__main__":
    main()
