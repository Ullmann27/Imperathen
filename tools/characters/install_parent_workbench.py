#!/usr/bin/env python3
"""Install the exact optional Julia/Silvanus GLBs from the owner's workshop ZIP."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import sys
import tempfile
from zipfile import BadZipFile, ZipFile

REPO = Path(__file__).resolve().parents[2]
PINS = REPO / "prototype/assets/meshy/parent_figure_workbench.json"


def expected(path: Path, pin: dict) -> bool:
    if path.is_symlink() or not path.is_file() or path.stat().st_size != pin["bytes"]:
        return False
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest() == pin["sha256"]


def install(archive: Path, user_directory: Path) -> Path:
    pins = json.loads(PINS.read_text(encoding="utf-8"))
    destination = user_directory / pins["user_subdir"]
    members = {f"{name}.glb": pin for name, pin in pins["sources"].items()}
    destination.parent.mkdir(parents=True, exist_ok=True)
    stage = Path(tempfile.mkdtemp(prefix=".parent-workbench-", dir=destination.parent))
    try:
        with ZipFile(archive) as kit:
            for filename, pin in members.items():
                wanted = f'{pins["kit_root"]}/{filename}'
                entries = [info for info in kit.infolist() if info.filename == wanted]
                if len(entries) != 1 or entries[0].file_size != pin["bytes"]:
                    raise ValueError(f"Missing, duplicate or wrong-sized original: {filename}")
                output = stage / filename
                with kit.open(entries[0]) as source, output.open("xb") as target:
                    shutil.copyfileobj(source, target, 1024 * 1024)
                if not expected(output, pin):
                    raise ValueError(f"SHA-256 mismatch: {filename}")
        if destination.exists() or destination.is_symlink():
            if destination.is_symlink() or not all(expected(destination / name, pin) for name, pin in members.items()):
                raise ValueError(f"Existing installation differs. Nothing overwritten at {destination}")
        else:
            stage.rename(destination)
        return destination
    finally:
        if stage.exists():
            shutil.rmtree(stage)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="owner's IMPERATHEN-Julia-Silvanus-Detailentwuerfe.zip")
    parser.add_argument("--godot-user-dir", type=Path, required=True, help="this installation's user:// directory")
    args = parser.parse_args()
    user_dir = args.godot_user_dir.resolve()
    if user_dir.is_relative_to(REPO):
        parser.error("The optional private sources must stay outside the repository")
    try:
        target = install(args.archive, user_dir)
    except (OSError, KeyError, ValueError, BadZipFile, RuntimeError) as error:
        print(f"Parent workbench was not installed. {error}", file=sys.stderr)
        return 1
    print(f"Parent workbench verified: {target}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
