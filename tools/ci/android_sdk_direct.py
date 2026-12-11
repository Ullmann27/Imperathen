#!/usr/bin/env python3
"""Install explicit official SDK archives without a floating CLI bootstrap."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import tempfile
import zipfile

from bootstrap_local_android import ROOT, REPOSITORY, fetch, sha, write_json


def extract(archive_path: Path, destination: Path, archive_root: str) -> None:
    with zipfile.ZipFile(archive_path) as archive:
        entries = archive.infolist()
        if len(entries) > 100000 or sum(item.file_size for item in entries) > 2_000_000_000:
            raise ValueError("Unexpected Android SDK archive expansion")
        seen = set()
        for entry in entries:
            path = PurePosixPath(entry.filename)
            kind = stat.S_IFMT(entry.external_attr >> 16)
            if (not path.parts or path.parts[0] != archive_root or path.is_absolute()
                    or ".." in path.parts or "\\" in entry.filename or ":" in entry.filename
                    or path.as_posix() in seen or kind not in (0, stat.S_IFREG, stat.S_IFDIR)):
                raise ValueError("Unsafe or unexpected Android SDK archive entry")
            seen.add(path.as_posix())
            if len(path.parts) == 1:
                if not entry.is_dir():
                    raise ValueError("SDK archive root must be a directory")
                continue
            target = destination.joinpath(*path.parts[1:])
            if entry.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(entry) as source, target.open("xb") as output:
                    shutil.copyfileobj(source, output, 1024 * 1024)
                target.chmod(0o755 if (entry.external_attr >> 16) & 0o111 else 0o644)


def install(root: Path, cache: Path, report: Path, lock: Path) -> None:
    root, cache, report = root.resolve(), cache.resolve(), report.resolve()
    if root.exists() or root.is_relative_to(ROOT) or cache.is_relative_to(ROOT) or report.is_relative_to(ROOT):
        raise ValueError("SDK requires a new external destination and external cache/receipt")
    data = json.loads(lock.read_text())
    if data.get("schema_version") != 1 or data.get("repository") != REPOSITORY:
        raise ValueError("Unexpected SDK project lock")
    packages = data.get("packages", [])
    expected = {"platforms;android-35": ("platforms/android-35", "android-35"),
                "build-tools;35.0.1": ("build-tools/35.0.1", "android-15"),
                "platform-tools": ("platform-tools", "platform-tools"),
                "cmdline-tools;23.0": ("cmdline-tools/23.0", "cmdline-tools")}
    if len(packages) != len(expected) or {row.get("package") for row in packages} != set(expected):
        raise ValueError("Expected exactly the reviewed Android SDK packages")
    root.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="imperathen-sdk-direct-", dir=root.parent) as folder:
        stage = Path(folder) / "sdk"
        stage.mkdir()
        for row in packages:
            if ((row.get("install_path"), row.get("archive_root")) != expected[row["package"]]
                    or not row.get("url", "").startswith("https://dl.google.com/android/repository/")
                    or not re.fullmatch(r"[0-9a-f]{40}", row.get("sha1", ""))
                    or not re.fullmatch(r"[0-9a-f]{64}", row.get("sha256", ""))):
                raise ValueError("Unreviewed SDK path or checksum")
            archive = fetch(row, cache / Path(row["url"]).name)
            destination = stage / row["install_path"]
            extract(archive, destination, row["archive_root"])
            properties = (destination / "source.properties").read_text()
            revision = re.search(r"^Pkg\.Revision\s*=\s*(\S+)\s*$", properties, re.MULTILINE)
            if revision is None or revision[1] != row["revision"]:
                raise ValueError("Installed SDK revision differs from its pin")
            archive.unlink()
        for relative in ("build-tools/35.0.1/apksigner", "build-tools/35.0.1/lib/apksigner.jar",
                         "build-tools/35.0.1/aapt", "build-tools/35.0.1/zipalign",
                         "platform-tools/adb", "platforms/android-35/android.jar",
                         "cmdline-tools/23.0/bin/apkanalyzer",
                         "cmdline-tools/23.0/lib/apkanalyzer-classpath.jar"):
            if not (stage / relative).is_file():
                raise ValueError("Required actual Android SDK file is missing: " + relative)
        os.replace(stage, root)
    write_json(report, {"schema_version": 1, "repository": REPOSITORY,
                        "method": "official_pinned_archives", "lock_sha256": sha(lock),
                        "metadata_url": data["metadata_url"], "packages": packages,
                        "floating_cli_download": False, "release_approved": False})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--cache", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--lock", type=Path, default=ROOT / "config/android-sdk-packages.lock.json")
    args = parser.parse_args()
    install(args.root, args.cache, args.report, args.lock)
