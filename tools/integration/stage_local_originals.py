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
import shutil
import struct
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
## Deterministic outputs of the three CI steps (19-clip youth mocap), measured
## 01.12.2026 by Bot C; the armoured LODs and both motion manifests match the
## Leitung backup /tmp/imperathen-leitung/sicherung-youth-mocap-19/SHA256SUMS.
## Civil LODs and their motion manifest pin the finished original neck and brow.
PINNED_OUTPUTS = {
    "prototype/assets/characters/hero_meshy_italia_0.glb": "fbdd24f808b97f0b0202dcb0e569090f34e0ba72663b504d650a01b95f24f785",
    "prototype/assets/characters/hero_meshy_italia_1.glb": "00b1541d15f37bb767e1b7b5ca5c8f3ebe87eadd8eb1d3a367a6727da06e89ca",
    "prototype/assets/characters/hero_meshy_italia_2.glb": "4c803f55431792582aa7026f3a3c9bbb04b05cecd6efcb7775debe305dee7794",
    "prototype/assets/characters/hero_meshy_italia_3.glb": "efd8fd99ebcc9270a8e322409bbdd26d7b07ffd6be0d9ce7aeb1b79da9ef9297",
    "prototype/assets/characters/hero_meshy_italia_civil_0.glb": "9e239c976974c27cd1eeaabadc90b1af84aed70d916d30728df81adeb0e04c42",
    "prototype/assets/characters/hero_meshy_italia_civil_1.glb": "bb842bd4f81226df5210f1967c87a504721c2311a11d33aded7706145dc10f2e",
    "prototype/assets/characters/hero_meshy_italia_civil_2.glb": "d7ecd9f570d451a40385f48764376f3fe0fb6502ddb91db64d78f45d5c2188d1",
    "prototype/assets/characters/hero_meshy_italia_civil_3.glb": "3858b59ab587f866156499241e65db31270435972e39ca868cc417eccaca1676",
    "prototype/assets/animations/accad_youth_motion.json": "886b91683fd70c5f5464a07fa18ce12b18a12bccaa11cf74ada6643521180d0d",
    "prototype/assets/animations/accad_youth_civil_motion.json": "a1d81131962822bc8d00f6efce923e4fff3d50f99f7d4d38d59d86538064e50e"
}


PREVIOUS_CIVIL = {
    f"{CHARACTERS}/hero_meshy_italia_civil_0.glb": "ed71106ed8a3cccd9cd3486a2700332dbc2b6728e7d75bb1aa8efed1b49462f6",
    f"{CHARACTERS}/hero_meshy_italia_civil_1.glb": "feba76722e8aedc274c4db635d59125569ef1c00952db0ef4aee345e57956814",
    f"{CHARACTERS}/hero_meshy_italia_civil_2.glb": "730fe2080bd7f45e06b50dd223581e6c4599b1e651a4b9f17ddef9e9977c64f3",
    f"{CHARACTERS}/hero_meshy_italia_civil_3.glb": "7982bbbec304a4e1189dbb37f4f08c885dd10265786e1400c2c981b939d2c12d",
    "prototype/assets/animations/accad_youth_civil_motion.json": "0f9e66cc25c488be48d84af30e0407c5e298d113af76a9f71fbf830391b50ead",
}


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


def run(command: list[str], cwd: Path = ROOT) -> None:
    environment = dict(os.environ, OPENBLAS_NUM_THREADS="2", OMP_NUM_THREADS="2")
    print("+", " ".join(command), flush=True)
    subprocess.run(command, cwd=cwd, env=environment, check=True)


def regular_beneath(root: Path, relative: str) -> Path:
    """Reject symlinks in any part of an input or destination path."""
    target = root / relative
    if not target.resolve().is_relative_to(root.resolve()):
        raise ValueError("Path escapes its staging root: " + relative)
    current = root
    for part in Path(relative).parts:
        if part in ("..", ".") or Path(part).is_absolute():
            raise ValueError("Unsafe relative path: " + relative)
        current = current / part
        if current.is_symlink():
            raise ValueError("Symlink in staging path: " + relative)
    return target


def output_inventory(root: Path) -> dict:
    """Read candidate bytes, without treating a structural result as approval."""
    records = {}
    for item in OUTPUTS:
        path = regular_beneath(root, item)
        record = {"expected_sha256": PINNED_OUTPUTS[item], "present": path.is_file(),
                  "matches_pin": False}
        if path.is_file():
            observed = sha(path)
            record.update(bytes=path.stat().st_size, actual_sha256=observed,
                          matches_pin=observed == PINNED_OUTPUTS[item])
            try:
                if path.suffix == ".glb":
                    with path.open("rb") as stream:
                        header = stream.read(20)
                        magic, version, length, size, kind = struct.unpack("<4sIIII", header)
                        if (magic != b"glTF" or version != 2 or length != path.stat().st_size
                                or kind != 0x4E4F534A or size > min(length - 20, 32_000_000)):
                            raise ValueError("Invalid GLB JSON header")
                        doc = json.loads(stream.read(size))
                    record["animation_names"] = [a.get("name") for a in doc.get("animations", [])]
                    record["animation_count"] = len(record["animation_names"])
                    record["skin_joint_counts"] = [len(skin.get("joints", [])) for skin in doc.get("skins", [])]
                elif path.stat().st_size <= 16_000_000:
                    doc = json.loads(path.read_text(encoding="utf-8"))
                    record["reported_clip_counts"] = [len(lod.get("clips", {})) for lod in doc.get("lods", [])]
            except (OSError, ValueError, TypeError, KeyError, AttributeError, struct.error) as error:
                record["structure_error"] = type(error).__name__ + ": " + str(error)
        records[item] = record
    return records


def verify_outputs(root: Path | None = None) -> list[str]:
    return [item for item, row in output_inventory(ROOT if root is None else root).items()
            if not row["matches_pin"]]


def require_destination(item: str) -> Path:
    if item not in PINNED_OUTPUTS or tracked(item) or not ignored(item):
        raise SystemExit(f"Refusing to write {item}: tracked, unknown or not git-ignored")
    path = regular_beneath(ROOT, item)
    if path.exists() and not path.is_file():
        raise ValueError("Destination is not a regular file: " + item)
    return path


def publish_verified(candidates: dict[str, Path]) -> None:
    """Validate the entire requested batch before changing any runtime file.

    Each replacement is atomic. Existing bytes are backed up for rollback on
    ordinary exceptions. No claim of multi-file atomicity on a process crash.
    """
    if not candidates:
        raise ValueError("Empty candidate set")
    destinations = {}
    for item, source in candidates.items():
        dest = require_destination(item)
        if source.is_symlink() or not source.is_file() or sha(source) != PINNED_OUTPUTS[item]:
            raise ValueError("Unpinned candidate: " + item)
        destinations[item] = dest
    with tempfile.TemporaryDirectory(prefix="imperathen-publish-", dir=ROOT) as folder:
        temporary = Path(folder)
        prepared, backups, changed = {}, {}, []
        for i, (item, source) in enumerate(candidates.items()):
            dest = destinations[item]
            temp = temporary / f"candidate-{i}"
            shutil.copyfile(source, temp)
            if sha(temp) != PINNED_OUTPUTS[item]:
                raise ValueError("Candidate changed during copy: " + item)
            prepared[item] = temp
            if dest.exists():
                backup = temporary / f"previous-{i}"
                shutil.copyfile(dest, backup)
                backups[item] = backup
        try:
            for item, dest in destinations.items():
                dest.parent.mkdir(parents=True, exist_ok=True)
                os.replace(prepared[item], dest)
                changed.append(item)
                if sha(dest) != PINNED_OUTPUTS[item]:
                    raise ValueError("Installed readback mismatch: " + item)
        except BaseException:
            for item in reversed(changed):
                dest = destinations[item]
                if item in backups:
                    os.replace(backups[item], dest)
                else:
                    dest.unlink(missing_ok=True)
            raise


def copy_prebuilt(prebuilt: Path) -> None:
    """Validate the complete listed subset before publishing any pinned file."""
    sums = regular_beneath(prebuilt, "SHA256SUMS")
    if not sums.is_file():
        raise SystemExit(f"{MISSING} no SHA256SUMS in {prebuilt}")
    candidates = {}
    for line in sums.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        checksum, name = line.split(maxsplit=1)
        source = regular_beneath(prebuilt, name.strip().lstrip("*"))
        base = source.name
        target = f"{CHARACTERS}/{base}" if base.endswith(".glb") else f"prototype/assets/animations/{base}"
        if target in candidates or target not in PINNED_OUTPUTS or checksum not in (PINNED_OUTPUTS[target], PREVIOUS_CIVIL.get(target)):
            raise SystemExit(f"{MISSING} duplicate or unpinned prebuilt output: {base}")
        if not source.is_file() or sha(source) != checksum:
            raise ValueError("Private input differs from its declared digest: " + base)
        candidates[target] = source
    previous = [item for item in candidates if item in PREVIOUS_CIVIL and sha(candidates[item]) == PREVIOUS_CIVIL[item]]
    if not previous:
        publish_verified(candidates)
        return
    if set(previous) != set(PREVIOUS_CIVIL):
        raise SystemExit(f"{MISSING} mixed private youth revisions in {prebuilt}")
    sys.path.insert(0, str(ROOT / "tools/characters"))
    from finish_youth_civil_neck import finish_neck_and_brow
    with tempfile.TemporaryDirectory(prefix="imperathen-civil-finish-") as temp:
        for index in range(4):
            item = f"{CHARACTERS}/hero_meshy_italia_civil_{index}.glb"
            target = Path(temp) / candidates[item].name
            target.write_bytes(finish_neck_and_brow(candidates[item].read_bytes()))
            candidates[item] = target
        item = "prototype/assets/animations/accad_youth_civil_motion.json"
        motion = json.loads(candidates[item].read_text(encoding="utf-8"))
        for index, level in enumerate(motion["lods"]):
            level["installed_sha256"] = sha(candidates[f"{CHARACTERS}/hero_meshy_italia_civil_{index}.glb"])
        target = Path(temp) / candidates[item].name
        target.write_text(json.dumps(motion, indent=2) + "\n", encoding="utf-8")
        candidates[item] = target
        publish_verified(candidates)


def prepare_producer(work: Path) -> Path:
    """Copy the existing Python producer and its manifest, not runtime assets."""
    producer = work / "producer"
    files = sorted((ROOT / "tools/characters").glob("*.py"))
    relatives = [str(path.relative_to(ROOT)) for path in files]
    relatives += ["tools/art/inspect_meshy_glb.py", "docs/28_city_sandbox/original-youth-runtime.json"]
    for relative in relatives:
        source = regular_beneath(ROOT, relative)
        if not source.is_file():
            raise ValueError("Missing producer dependency: " + relative)
        target = producer / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
    for item in OUTPUTS:
        (producer / item).parent.mkdir(parents=True, exist_ok=True)
    return producer


def write_report(path: Path, value: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False) as stream:
        temp = Path(stream.name)
        json.dump(value, stream, indent=2, sort_keys=True)
        stream.write("\n")
    try:
        os.replace(temp, path)
    finally:
        temp.unlink(missing_ok=True)


def stage(source: Path, receipt: Path) -> dict:
    for item in OUTPUTS:
        require_destination(item)
    youth, accad = verify_source(source)
    python = sys.executable
    failure_receipt = receipt.with_name(receipt.name + ".failure.json")
    with tempfile.TemporaryDirectory(prefix="imperathen-originals-") as work:
        work_path = Path(work)
        producer = prepare_producer(work_path)
        run([python, "tools/characters/stage_original_youth.py", "--archive", str(youth.resolve()),
             "--report", str(work_path / "original-youth-status.json")], cwd=producer)
        run([python, "tools/characters/stage_youth_civil.py", "--source", CHARACTERS,
             "--accad-archive", str(accad.resolve()), "--work", str(work_path / "youth-civil")], cwd=producer)
        mocap = work_path / "youth-mocap"
        mocap.mkdir()
        report = work_path / "youth-mocap-report.json"
        run([python, "tools/characters/retarget_accad_youth.py", "--archive", str(accad.resolve()),
             "--input", CHARACTERS, "--output", str(mocap), "--report", str(report)], cwd=producer)
        for index in range(4):
            shutil.copyfile(mocap / f"hero_meshy_italia_{index}.glb",
                            producer / CHARACTERS / f"hero_meshy_italia_{index}.glb")
        shutil.copyfile(report, producer / "prototype/assets/animations/accad_youth_motion.json")
        inventory = output_inventory(producer)
        wrong = [item for item, row in inventory.items() if not row["matches_pin"]]
        result = {"source": str(source), "youth_archive_sha256": sha(youth),
                  "accad_sha256": ACCAD_SHA256, "candidate_inventory": inventory,
                  "all_output_pins_match": not wrong, "runtime_published": False}
        if wrong:
            result["mismatched_or_missing"] = wrong
            write_report(failure_receipt, result)
            print("IMPERATHEN_LOCAL_ORIGINALS_DIAGNOSTIC", json.dumps(result, sort_keys=True), flush=True)
            raise SystemExit(f"{MISSING} isolated candidate mismatch; runtime unchanged: {wrong}")
        publish_verified({item: producer / item for item in OUTPUTS})
    result["outputs"] = {item: sha(ROOT / item) for item in OUTPUTS}
    result["runtime_published"] = True
    write_report(receipt, result)
    print("IMPERATHEN_LOCAL_ORIGINALS_STAGED", len(result["outputs"]), flush=True)
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--receipt", type=Path, default=Path(tempfile.gettempdir()) / "imperathen-local-originals.json")
    parser.add_argument("--check", action="store_true", help="Only report missing/unpinned outputs (exit 3 when incomplete).")
    parser.add_argument("--prebuilt", type=Path, help="Already staged 19-clip set with SHA256SUMS, e.g. "
                        "/tmp/imperathen-leitung/sicherung-youth-mocap-19 (read only); civil LODs are then rebuilt only if absent.")
    args = parser.parse_args()
    if args.prebuilt:
        copy_prebuilt(args.prebuilt.resolve())
        if not verify_outputs():
            print("IMPERATHEN_LOCAL_ORIGINALS_STAGED prebuilt", len(OUTPUTS))
            return
    if args.check:
        missing = verify_outputs()
        if missing:
            print(MISSING, json.dumps(missing), "- run: python3 tools/integration/stage_local_originals.py --source <dir>")
            raise SystemExit(3)
        print("IMPERATHEN_LOCAL_ORIGINALS_PRESENT", len(OUTPUTS))
        return
    stage(args.source.resolve(), args.receipt)


if __name__ == "__main__":
    main()
