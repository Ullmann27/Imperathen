#!/usr/bin/env python3
"""Read-only recovery of existing, hash-pinned Meshy tasks. No generation or upload."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from urllib.parse import urlsplit
from urllib.request import Request, build_opener, HTTPRedirectHandler
from urllib.error import HTTPError
from inspect_meshy_glb import inspect_glb

ROOT = Path(__file__).resolve().parents[2]
AUDIT = ROOT / "docs/20_meshy_assets/ACCOUNT_RUNTIME_RECOVERY_20261127.json"
LIMIT = 200 * 1024 * 1024
API = {"text-to-3d": "/openapi/v2/text-to-3d/", "image-to-3d": "/openapi/v1/image-to-3d/"}

class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

OPENER = build_opener(NoRedirect())

def candidates(rows):
    result = {}
    for row in rows:
        if (row.get("state") != "needs_source_or_derivative_review"
                or row.get("status") != "SUCCEEDED" or not row.get("has_glb")
                or row.get("api") not in API or not row.get("source_sha256")
                or row.get("role") == "duplicate_refine"
                or not 0 < int(row.get("source_bytes") or 0) <= LIMIT):
            continue
        key = row["stable_id"]
        if not re.fullmatch(r"[a-z0-9_]+", key):
            continue
        old = result.get(key)
        if old is None or (row.get("textured", False) and not old.get("textured", False)):
            result[key] = row
    return [result[k] for k in sorted(result)]

def fetch(row, key, directory):
    task = row["task_id"]
    if not re.fullmatch(r"[0-9a-f-]{36}", task):
        raise ValueError("invalid_task_id")
    with OPENER.open(Request("https://api.meshy.ai" + API[row["api"]] + task,
                             headers={"Authorization": "Bearer " + key}), timeout=30) as response:
        data = json.loads(response.read(1024 * 1024))
    if data.get("id") != task or data.get("status") != "SUCCEEDED":
        raise ValueError("task_identity_or_status_mismatch")
    return fetch_signed(row, data.get("model_urls", {}).get("glb", ""), directory)


def fetch_signed(row, url, directory):
    """Read an existing signed URL without revealing it or trusting its bytes."""
    parsed = urlsplit(url)
    if (parsed.scheme != "https" or parsed.hostname != "assets.meshy.ai"
            or parsed.username or parsed.password or parsed.port not in (None, 443)
            or ("/tasks/" + row["task_id"] + "/") not in parsed.path):
        raise ValueError("unapproved_asset_host")
    target = directory / (row["stable_id"] + ".glb")
    digest = hashlib.sha256()
    size = 0
    with OPENER.open(Request(url), timeout=45) as response, target.open("wb") as output:
        while chunk := response.read(1024 * 1024):
            size += len(chunk)
            if size > row["source_bytes"] or size > LIMIT:
                raise ValueError("source_size_exceeded")
            digest.update(chunk)
            output.write(chunk)
    if size != row["source_bytes"] or digest.hexdigest() != row["source_sha256"]:
        raise ValueError("source_hash_or_size_mismatch")
    metrics = inspect_glb(target)
    if not metrics["self_contained"] or metrics["triangles"] <= 0:
        raise ValueError("invalid_source_glb")
    return target

def fetch_backup(row, directory, backup):
    """Recover only the exact pinned original; do not modify the backup."""
    task = row["task_id"]
    if not re.fullmatch(r"[0-9a-f-]{36}", task):
        raise ValueError("invalid_task_id")
    original = backup / (task + ".glb")
    target = directory / (row["stable_id"] + ".glb")
    digest = hashlib.sha256()
    size = 0
    with original.open("rb") as source, target.open("wb") as output:
        while chunk := source.read(1024 * 1024):
            size += len(chunk)
            if size > row["source_bytes"] or size > LIMIT:
                raise ValueError("source_size_exceeded")
            digest.update(chunk)
            output.write(chunk)
    if size != row["source_bytes"] or digest.hexdigest() != row["source_sha256"]:
        raise ValueError("source_hash_or_size_mismatch")
    metrics = inspect_glb(target)
    if not metrics["self_contained"] or metrics["triangles"] <= 0:
        raise ValueError("invalid_source_glb")
    return target

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--blender", default="blender")
    parser.add_argument("--local-models", type=Path, help="Private, extracted task-ID GLBs; preferred over provider downloads")
    parser.add_argument("--source-output", type=Path, help="Retain verified originals outside the public checkout for dedicated runtime conversion")
    parser.add_argument("--require-all", action="store_true", help="Fail after writing the receipt if any canonical source/derivative is missing")
    parser.add_argument("--high-detail", action="store_true", help="Also generate a close-range static review derivative (not a rig)")
    args = parser.parse_args()
    if args.source_output is not None:
        args.source_output = args.source_output.resolve()
        if args.source_output == ROOT or ROOT in args.source_output.parents:
            parser.error("--source-output must be outside the repository")
        args.source_output.mkdir(parents=True, exist_ok=True, mode=0o700)
    if args.local_models is not None and not args.local_models.is_dir():
        parser.error("--local-models must be an existing directory")
    rows = candidates(json.loads(AUDIT.read_text())["rows"])
    key = os.getenv("MESHY_API_KEY", "").strip()
    # Optional private repository secret with task-ID -> signed GLB URL.
    # This never enters the checkout, reports, command line or Blender process.
    try:
        links = json.loads(os.getenv("IMPERATHEN_MESHY_SOURCE_LINKS", "") or "{}")
        if not isinstance(links, dict) or any(not isinstance(k, str) or not isinstance(v, str) for k, v in links.items()):
            raise ValueError()
    except (ValueError, TypeError):
        parser.error("IMPERATHEN_MESHY_SOURCE_LINKS must be a JSON object")
    dest = ROOT / "prototype/assets/meshy/recovery"
    catalog = dest.parent / "recovery_catalog.json"
    dest.mkdir(parents=True, exist_ok=True)
    report = {"mode": "existing_tasks_read_only", "credential_available": bool(key),
              "local_backup_available": args.local_models is not None,
              "private_links_available": bool(links), "high_detail_requested": args.high_detail,
              "requested": len(rows), "assets": []}
    families = []
    with tempfile.TemporaryDirectory(prefix="meshy-source-") as scratch:
        for row in rows:
            name = row["stable_id"]
            entry = {"stable_id": name, "task_id": row["task_id"], "source_sha256": row["source_sha256"],
                     "status": "missing_repository_credential"}
            report["assets"].append(entry)
            local = args.local_models is not None and (args.local_models / (row["task_id"] + ".glb")).is_file()
            signed = links.get(row["task_id"])
            if not local and not key and not signed:
                entry["status"] = "source_not_available"
                continue
            try:
                if local:
                    entry["source_origin"] = "verified_local_backup"
                    source = fetch_backup(row, Path(scratch), args.local_models)
                elif signed:
                    entry["source_origin"] = "private_signed_link"
                    source = fetch_signed(row, signed, Path(scratch))
                else:
                    entry["source_origin"] = "meshy_api"
                    source = fetch(row, key, Path(scratch))
                if args.source_output is not None:
                    original = args.source_output / (row["task_id"] + ".glb")
                    if original.exists():
                        if original.stat().st_size != row["source_bytes"]:
                            raise ValueError("private_original_size_mismatch")
                        with original.open("rb") as stream:
                            if hashlib.file_digest(stream, "sha256").hexdigest() != row["source_sha256"]:
                                raise ValueError("private_original_hash_mismatch")
                    else:
                        temp_original = original.with_suffix(".tmp")
                        shutil.copyfile(source, temp_original)
                        temp_original.chmod(0o600)
                        temp_original.replace(original)
                    entry["private_original_verified"] = True
                # Both tiers are independently generated from the same exact original.
                # Never remove an existing derivative before a replacement passes.
                specifications = [(1, 9000, 12000, 1024)]
                if args.high_detail:
                    specifications.insert(0, (0, 30000, 36000, 2048))
                receipt_tiers, catalog_tiers = [], []
                with tempfile.TemporaryDirectory(prefix="meshy-optimized-") as output_dir:
                    staged = []
                    for level, target_triangles, max_triangles, texture_size in specifications:
                        path = dest / (name + "_" + str(level) + ".glb")
                        temporary = Path(output_dir) / path.name
                        env = dict(os.environ)
                        env.pop("MESHY_API_KEY", None)
                        env.pop("IMPERATHEN_MESHY_SOURCE_LINKS", None)
                        run = subprocess.run([args.blender, "-b", "-t", "2", "--python-exit-code", "1",
                                              "--python", str(ROOT / "tools/art/build_meshy_review.py"),
                                              "--", str(source), str(temporary), str(target_triangles), str(texture_size)],
                                             env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=300)
                        if run.returncode != 0 or not temporary.is_file():
                            raise ValueError("blender_optimization_failed")
                        metrics = inspect_glb(temporary)
                        if (not metrics["self_contained"] or not 0 < metrics["triangles"] <= max_triangles
                                or metrics["primitives_with_normals"] != metrics["primitives"]
                                or (row.get("textured") and not metrics["static_binary_gate"])
                                or any(not item["size"] or max(item["size"]) > texture_size for item in metrics["images"])):
                            raise ValueError("optimized_glb_validation_failed")
                        staged.append((temporary, path))
                        receipt_tiers.append({"level":level, "triangles":metrics["triangles"],
                                              "sha256":metrics["sha256"], "bytes":metrics["size_bytes"],
                                              "max_texture_edge":texture_size, "path":path.name})
                        catalog_tiers.append({"level":level, "path":"res://assets/meshy/recovery/" + path.name})
                    for temporary, path in staged:
                        # All requested tiers validated before writing any.
                        replacement = path.with_suffix(".glb.tmp")
                        shutil.copyfile(temporary, replacement)
                        replacement.replace(path)
                entry.update(status="review_derivative_staged", tiers=receipt_tiers,
                             triangles=receipt_tiers[-1]["triangles"],
                             sha256=receipt_tiers[-1]["sha256"], bytes=receipt_tiers[-1]["bytes"])
                families.append({"id": "recovered_" + name, "name": name.replace("_", " ").title(),
                                 "category": "source_review", "scale_status": "unverified_source_units",
                                 "rig_status": "review_only_not_an_npc", "source_task_id": row["task_id"],
                                 "tiers": catalog_tiers})
            except HTTPError as exc:
                entry["status"] = "provider_http_" + str(exc.code)
            except (OSError, ValueError, subprocess.SubprocessError, TypeError, KeyError) as exc:
                # Never expose URLs, credentials, API bodies or exception text.
                entry["status"] = "recovery_failed_" + type(exc).__name__
            finally:
                (Path(scratch) / (name + ".glb")).unlink(missing_ok=True)
    report["staged"] = len(families)
    catalog.write_text(json.dumps({"format": "imperathen-meshy-recovery-catalog", "families": families}, indent=2) + "\n")
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + "\n")
    print("MESHY_RECOVERY", report["staged"], "/", report["requested"],
          "credential_available", report["credential_available"])
    if args.require_all and report["staged"] != report["requested"]:
        raise SystemExit("Required Meshy recovery incomplete; see per-asset receipt.")

if __name__ == "__main__":
    main()
