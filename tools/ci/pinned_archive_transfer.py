#!/usr/bin/env python3
"""Lossless transfer of pinned official tool archives and reviewed Android members.

No network, no release approval, no credentials. Full-archive pins remain
authoritative. The extracted Android subset is a separate transport artifact,
not proof that its recipient has verified the full upstream archive locally.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
LOCK = ROOT / "config/local-android-toolchain.json"
COMPONENTS = {"engine": "godot_engine", "jdk": "jdk", "templates": "godot_templates"}
PART_LIMIT = 200_000_000
CHUNK = 1024 * 1024
MEMBERS = ("android_debug.apk", "android_release.apk", "version.txt")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def regular(path):
    require(path.is_file() and not path.is_symlink() and stat.S_ISREG(path.stat().st_mode),
            "Expected regular non-symlink file: " + path.name)


def sha(path, algorithm="sha256"):
    regular(path)
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def read_pin(component):
    doc = json.loads(LOCK.read_text(encoding="utf-8"))
    require(doc.get("schema_version") == 1 and doc.get("repository") == "Ullmann27/Imperathen",
            "Wrong production toolchain lock")
    pin = doc[COMPONENTS[component]]
    require(type(pin.get("bytes")) is int and pin["bytes"] > 0
            and re.fullmatch(r"[0-9a-f]{64}", pin.get("sha256", "")),
            "Invalid source pin")
    return pin


def verify(path, pin):
    regular(path)
    require(path.stat().st_size == pin["bytes"], "Pinned archive size differs")
    algorithms = {k: hashlib.new(k) for k in ("sha1", "sha256", "sha512") if k in pin}
    with path.open("rb") as stream:
        while block := stream.read(CHUNK):
            for digest in algorithms.values():
                digest.update(block)
    require(all(d.hexdigest() == pin[k] for k, d in algorithms.items()),
            "Pinned archive digest differs")


def write_json(path, value):
    with path.open("x", encoding="utf-8") as stream:
        json.dump(value, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")


def new_destination(path):
    require(not path.exists() and not path.is_symlink(), "Destination already exists")
    require(path.parent.is_dir(), "Destination parent must exist")


def split_archive(source, destination, component, part_size=PART_LIMIT):
    pin = read_pin(component)
    require(type(part_size) is int and 1 <= part_size <= PART_LIMIT, "Invalid part size")
    require((pin["bytes"] + part_size - 1) // part_size <= 10000, "Too many parts")
    new_destination(destination)
    verify(source, pin)
    destination.mkdir()
    try:
        parts = []
        total_hash = hashlib.sha256()
        with source.open("rb") as incoming:
            remaining = pin["bytes"]
            while remaining:
                n = min(part_size, remaining)
                name = "part-%04d.bin" % (len(parts) + 1)
                digest = hashlib.sha256()
                with (destination / name).open("xb") as outgoing:
                    left = n
                    while left:
                        block = incoming.read(min(CHUNK, left))
                        require(bool(block), "Source truncated during split")
                        outgoing.write(block)
                        digest.update(block)
                        total_hash.update(block)
                        left -= len(block)
                parts.append({"name": name, "bytes": n, "sha256": digest.hexdigest()})
                remaining -= n
            require(not incoming.read(1), "Source grew during split")
        require(total_hash.hexdigest() == pin["sha256"], "Source changed during split")
        manifest = {"schema": "imperathen.pinned-archive-parts/v1", "component": component,
                    "archive": pin, "part_size": part_size, "parts": parts}
        write_json(destination / "manifest.json", manifest)
        return manifest
    except BaseException:
        shutil.rmtree(destination)
        raise


def join_archive(directory, destination, component):
    pin = read_pin(component)
    new_destination(destination)
    require(directory.is_dir() and not directory.is_symlink(), "Unsafe parts directory")
    manifest_path = directory / "manifest.json"
    regular(manifest_path)
    require(manifest_path.stat().st_size <= 4_000_000, "Oversized manifest")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    require(manifest.get("schema") == "imperathen.pinned-archive-parts/v1"
            and manifest.get("component") == component and manifest.get("archive") == pin,
            "Parts manifest differs from official pin")
    size = manifest.get("part_size")
    require(type(size) is int and 1 <= size <= PART_LIMIT, "Invalid part size")
    count = (pin["bytes"] + size - 1) // size
    parts = manifest.get("parts")
    require(isinstance(parts, list) and len(parts) == count <= 10000, "Wrong part count")
    expected_names = {"manifest.json"} | {"part-%04d.bin" % i for i in range(1, count + 1)}
    require({p.name for p in directory.iterdir()} == expected_names, "Missing or unexpected part")
    with tempfile.TemporaryDirectory(prefix="join-pinned-", dir=destination.parent) as temp:
        output = Path(temp) / "assembled"
        with output.open("xb") as outgoing:
            remaining = pin["bytes"]
            for i, part in enumerate(parts, 1):
                name = "part-%04d.bin" % i
                length = min(size, remaining)
                require(part.get("name") == name and part.get("bytes") == length
                        and re.fullmatch(r"[0-9a-f]{64}", part.get("sha256", "")),
                        "Invalid part order or metadata")
                path = directory / name
                regular(path)
                require(path.stat().st_size == length, "Part size mismatch: " + name)
                digest = hashlib.sha256()
                with path.open("rb") as incoming:
                    left = length
                    while left:
                        block = incoming.read(min(CHUNK, left))
                        require(bool(block), "Part truncated: " + name)
                        outgoing.write(block)
                        digest.update(block)
                        left -= len(block)
                    require(not incoming.read(1), "Part grew: " + name)
                require(digest.hexdigest() == part["sha256"], "Part hash mismatch: " + name)
                remaining -= length
        verify(output, pin)
        # Exclusive publication; no replacement of a previous good archive.
        os.link(output, destination)
    return {"component": component, "bytes": pin["bytes"], "sha256": pin["sha256"],
            "full_archive_verified_locally": True}


def android_members(source, destination):
    pin = read_pin("templates")
    new_destination(destination)
    verify(source, pin)
    destination.mkdir()
    try:
        records = []
        with zipfile.ZipFile(source) as bundle:
            for name in MEMBERS:
                selected = [x for x in bundle.infolist() if x.filename == "templates/" + name]
                require(len(selected) == 1 and not selected[0].is_dir(), "Missing or duplicate template member: " + name)
                info = selected[0]
                require(0 < info.file_size < PART_LIMIT, "Template member exceeds single-transfer limit: " + name)
                target = destination / name
                with bundle.open(info) as incoming, target.open("xb") as outgoing:
                    shutil.copyfileobj(incoming, outgoing, CHUNK)
                require(target.stat().st_size == info.file_size, "Incomplete template member")
                if name.endswith(".apk"):
                    with zipfile.ZipFile(target) as apk:
                        require("AndroidManifest.xml" in apk.namelist() and apk.testzip() is None,
                                "Invalid Android template APK")
                records.append({"name": name, "bytes": info.file_size, "sha256": sha(target)})
        version = json.loads(LOCK.read_text(encoding="utf-8"))["godot_version"]
        require((destination / "version.txt").read_text().strip() == version, "Template version mismatch")
        # Confirm upstream bytes again after extraction, not just before it.
        verify(source, pin)
        receipt = {"schema": "imperathen.android-template-subset/v1", "original": pin,
                   "original_archive_verified_by_extractor": True, "godot_version": version,
                   "files": records, "local_installation_verified": False, "release_approved": False}
        write_json(destination / "receipt.json", receipt)
        return receipt
    except BaseException:
        shutil.rmtree(destination)
        raise


def verify_android_members(directory, receipt_sha256):
    require(directory.is_dir() and not directory.is_symlink(), "Unsafe subset directory")
    require(re.fullmatch(r"[0-9a-f]{64}", receipt_sha256) is not None, "Independent receipt digest required")
    receipt_path = directory / "receipt.json"
    require(sha(receipt_path) == receipt_sha256, "Receipt digest mismatch")
    receipt = json.loads(receipt_path.read_text())
    require(receipt.get("schema") == "imperathen.android-template-subset/v1"
            and receipt.get("original") == read_pin("templates")
            and receipt.get("original_archive_verified_by_extractor") is True
            and receipt.get("godot_version") == json.loads(LOCK.read_text())["godot_version"]
            and receipt.get("release_approved") is False,
            "Wrong subset provenance or version")
    records = receipt.get("files")
    require(isinstance(records, list) and [r.get("name") for r in records] == list(MEMBERS),
            "Wrong subset inventory")
    require({x.name for x in directory.iterdir()} == set(MEMBERS) | {"receipt.json"}, "Unexpected subset files")
    for row in records:
        p = directory / row["name"]
        regular(p)
        require(p.stat().st_size == row["bytes"] and sha(p) == row["sha256"], "Subset member mismatch: " + row["name"])
    return {"subset_verified_against_independent_receipt": True,
            "original_archive_verified_locally": False, "release_approved": False,
            "receipt_sha256": receipt_sha256}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("split", "join"):
        p = sub.add_parser(name)
        p.add_argument("--component", choices=COMPONENTS, required=True)
        p.add_argument("--source", type=Path, required=True)
        p.add_argument("--destination", type=Path, required=True)
        if name == "split":
            p.add_argument("--part-size", type=int, default=PART_LIMIT)
    p = sub.add_parser("android-members")
    p.add_argument("--source", type=Path, required=True)
    p.add_argument("--destination", type=Path, required=True)
    p = sub.add_parser("verify-android-members")
    p.add_argument("--source", type=Path, required=True)
    p.add_argument("--receipt-sha256", required=True)
    args = parser.parse_args()
    if args.command == "split":
        result = split_archive(args.source, args.destination, args.component, args.part_size)
    elif args.command == "join":
        result = join_archive(args.source, args.destination, args.component)
    elif args.command == "android-members":
        result = android_members(args.source, args.destination)
    else:
        result = verify_android_members(args.source, args.receipt_sha256)
    print(json.dumps(result, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
