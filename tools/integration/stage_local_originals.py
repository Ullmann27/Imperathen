#!/usr/bin/env python3
"""Provide the private original-youth runtime files for LOCAL Godot gates.

Reproduces exactly the three steps of .github/workflows/fold7-playable-snapshot.yml
("Import the user's already rigged original boy" and "Retarget recorded human
walk run and unarmed combat onto the exact original youth") from a configurable
local source directory, without network, credentials or committing anything.

Source layout (default /tmp/imperathen-keep, or $IMPERATHEN_ORIGINALS_DIR):
  stage/original-youth.zip   pinned by docs/28_city_sandbox/original-youth-runtime.json
  stage/accad-male2.zip      pinned below (public ACCAD Male2 BVH archive)

Every destination must already be ignored by .gitignore; otherwise the script
refuses to write. `--check` only reports and exits 3 when files are missing, so
gates can print a clear skip/fail reason instead of an engine stack trace.

Not covered (built elsewhere in CI, see the report of Bot C, 01.12.2026):
Marcus family (Blender build_marcus.py), unit_legacy_* / owner families
(tools/art/stage_rendered_runtime.py, tools/characters/stage_owner_runtime.py).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = Path(os.environ.get("IMPERATHEN_ORIGINALS_DIR", "/tmp/imperathen-keep"))
ACCAD_SHA256 = "f30dc56f8557d4b9f1bd6b8b0c4218c076471de0a9c1a20f3bc4a8b776cc14b1"
ACCAD_BYTES = 7242625
CHARACTERS = "prototype/assets/characters"
OUTPUTS = ([f"{CHARACTERS}/hero_meshy_italia_{i}.glb" for i in range(4)]
           + [f"{CHARACTERS}/hero_meshy_italia_civil_{i}.glb" for i in range(4)]
           + ["prototype/assets/animations/accad_youth_motion.json",
              "prototype/assets/animations/accad_youth_civil_motion.json"])
MISSING = "IMPERATHEN_LOCAL_ORIGINALS_MISSING"


def sha(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def ignored(relative: str) -> bool:
    return subprocess.run(["git", "check-ignore", "-q", relative], cwd=ROOT).returncode == 0


def tracked(relative: str) -> bool:
    return subprocess.run(["git", "ls-files", "--error-unmatch", relative], cwd=ROOT,
                          capture_output=True).returncode == 0


def check() -> list[str]:
    return [item for item in OUTPUTS if not (ROOT / item).is_file()]


def verify_source(source: Path) -> tuple[Path, Path]:
    youth = source / "stage/original-youth.zip"
    accad = source / "stage/accad-male2.zip"
    for path in (youth, accad):
        if not path.is_file():
            raise SystemExit(f"{MISSING} source file not found: {path} (set --source or IMPERATHEN_ORIGINALS_DIR)")
    if accad.stat().st_size != ACCAD_BYTES or sha(accad) != ACCAD_SHA256:
        raise SystemExit(f"{MISSING} ACCAD archive differs from its pinned size/SHA-256: {accad}")
    # original-youth.zip is pinned and validated by stage_original_youth.py itself.
    return youth, accad


def run(command: list[str]) -> None:
    environment = dict(os.environ, OPENBLAS_NUM_THREADS="2", OMP_NUM_THREADS="2")
    print("+", " ".join(command), flush=True)
    subprocess.run(command, cwd=ROOT, env=environment, check=True)


def stage(source: Path, receipt: Path) -> dict:
    for item in OUTPUTS:
        if tracked(item) or not ignored(item):
            raise SystemExit(f"Refusing to write {item}: it is tracked or not git-ignored")
    youth, accad = verify_source(source)
    python = sys.executable
    with tempfile.TemporaryDirectory(prefix="imperathen-originals-") as work:
        work_path = Path(work)
        run([python, "tools/characters/stage_original_youth.py", "--archive", str(youth),
             "--report", str(work_path / "original-youth-status.json")])
        run([python, "tools/characters/stage_youth_civil.py", "--source", CHARACTERS,
             "--accad-archive", str(accad), "--work", str(work_path / "youth-civil")])
        mocap = work_path / "youth-mocap"
        mocap.mkdir()
        report = work_path / "youth-mocap-report.json"
        run([python, "tools/characters/retarget_accad_youth.py", "--archive", str(accad),
             "--input", CHARACTERS, "--output", str(mocap), "--report", str(report)])
        for index in range(4):
            (ROOT / CHARACTERS / f"hero_meshy_italia_{index}.glb").write_bytes(
                (mocap / f"hero_meshy_italia_{index}.glb").read_bytes())
        (ROOT / "prototype/assets/animations/accad_youth_motion.json").write_bytes(report.read_bytes())
    missing = check()
    if missing:
        raise SystemExit(f"{MISSING} after staging: {missing}")
    result = {"source": str(source), "youth_archive_sha256": sha(youth), "accad_sha256": ACCAD_SHA256,
              "outputs": {item: sha(ROOT / item) for item in OUTPUTS}}
    receipt.parent.mkdir(parents=True, exist_ok=True)
    receipt.write_text(json.dumps(result, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    print("IMPERATHEN_LOCAL_ORIGINALS_STAGED", len(result["outputs"]), flush=True)
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--receipt", type=Path, default=Path(tempfile.gettempdir()) / "imperathen-local-originals.json")
    parser.add_argument("--check", action="store_true", help="Only report missing outputs (exit 3 when incomplete).")
    args = parser.parse_args()
    if args.check:
        missing = check()
        if missing:
            print(MISSING, json.dumps(missing), "- run: python3 tools/integration/stage_local_originals.py --source <dir>")
            raise SystemExit(3)
        print("IMPERATHEN_LOCAL_ORIGINALS_PRESENT", len(OUTPUTS))
        return
    stage(args.source.resolve(), args.receipt)


if __name__ == "__main__":
    main()
