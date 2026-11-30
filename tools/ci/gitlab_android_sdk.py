#!/usr/bin/env python3
"""Install a byte-pinned Android command-line tool and the original SDK versions."""
from __future__ import annotations

import argparse
import io
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import subprocess
import tempfile
import zipfile

from gitlab_nullstand import fetch_exact, write_json


# Official repository2-1.xml observed 2026-11-30; the complete download was
# independently hashed and matched Google's published SHA1 and byte count.
URL = "https://dl.google.com/android/repository/commandlinetools-linux-16111833_latest.zip"
SIZE = 181052239
SHA256 = "0877a1d048fe4a24efe2eff536ca4223f7adeb58648bb81909d33c446918cfa8"
OFFICIAL_SHA1 = "e025545c62a8e64c7559119566a569fb1dec5f60"


def install(root: Path, report: Path) -> None:
    if root.exists():
        raise ValueError("SDK installation requires an empty destination; do not trust an inherited SDK")
    data = fetch_exact(URL, SIZE, SHA256)
    root.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="imperathen-sdk-", dir=root.parent) as temporary:
        stage = Path(temporary)
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            entries = archive.infolist()
            if len(entries) > 10000 or sum(entry.file_size for entry in entries) > 1_000_000_000:
                raise ValueError("Unexpected SDK archive expansion")
            names = set()
            for entry in entries:
                path = PurePosixPath(entry.filename)
                mode = stat.S_IFMT(entry.external_attr >> 16)
                if (not path.parts or path.parts[0] != "cmdline-tools" or path.is_absolute()
                        or ".." in path.parts or "\\" in entry.filename or ":" in entry.filename
                        or path.as_posix() in names or mode not in (0, stat.S_IFDIR, stat.S_IFREG)):
                    raise ValueError("Unsafe SDK archive member")
                names.add(path.as_posix())
            if archive.testzip() is not None:
                raise ValueError("SDK archive CRC failed")
            for entry in entries:
                target = stage / entry.filename
                if entry.is_dir():
                    target.mkdir(parents=True, exist_ok=True)
                else:
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(archive.read(entry))
                    target.chmod(0o755 if PurePosixPath(entry.filename).parent.name == "bin" else 0o644)
        root.mkdir()
        (root / "cmdline-tools").mkdir()
        shutil.move(str(stage / "cmdline-tools"), root / "cmdline-tools/latest")
    manager = root / "cmdline-tools/latest/bin/sdkmanager"
    environment = {**os.environ, "ANDROID_HOME": str(root), "ANDROID_SDK_ROOT": str(root)}
    subprocess.run([str(manager), "--sdk_root=" + str(root), "--licenses"],
                   input="y\n" * 1000, text=True, env=environment, check=True, timeout=300)
    subprocess.run([str(manager), "--sdk_root=" + str(root), "platform-tools", "platforms;android-35", "build-tools;35.0.1"],
                   input="y\n" * 1000, text=True, env=environment, check=True, timeout=900)
    for relative in ("build-tools/35.0.1/apksigner", "build-tools/35.0.1/aapt", "platforms/android-35/android.jar"):
        if not (root / relative).is_file():
            raise ValueError("Required Android SDK output is absent: " + relative)
    write_json(report, {"commandline_tools": {"url": URL, "bytes": SIZE, "sha256": SHA256,
                                               "official_sha1": OFFICIAL_SHA1},
                        "platform": "android-35", "build_tools": "35.0.1", "release_approved": False})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    install(args.root.resolve(), args.report)
