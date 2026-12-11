#!/usr/bin/env python3
"""Stage the commissioned Meshy combat cast (and optionally the Meshy village boy
and the Meshy motion packs) from the public figure archive into an isolated CI
checkout.

Owner decision of 10.12.2026: GitHub CI may load these figures from the public
archive branch figuren-archiv-20261205 at exactly the pinned commit below. (Since
11.12.2026 the GitLab QA candidate uses figuren-archiv-20261211, a child of this
pin that adds only the boy's face shapes.) Every file is checked against
the archive's MANIFEST.sha256; a different file already at the destination stops
the job. Nothing is committed: the destination stays ignored (.gitignore).

The motion packs are the skeleton-only Meshy library clips the game carries over
to every Meshy figure (meshy_motion_library.gd); the boy strikes with them. They
come from the same pin, and exactly the packs the tracked catalog.json names are
staged, each with its import settings.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[2]
REPOSITORY = "https://github.com/Ullmann27/Imperathen.git"
APPROVED_COMMIT = "b79405f4a886c5ec20aabf6e380f8275a1cac758"
ARCHIVE_DIR = "runtime/prototype/assets/meshy/characters"
COMBAT_FAMILIES = ("combat_archer", "combat_hero", "combat_legionary", "combat_officer", "combat_raider", "combat_spearman")
YOUTH_FAMILY = "story_player_youth"
MOTION_GROUP = "meshy_motions"
MOTION_DIR = "runtime/prototype/assets/meshy/motions"
MOTION_DESTINATION = ROOT / "prototype/assets/meshy/motions"
MOTION_CATALOG = MOTION_DESTINATION / "catalog.json"
FILES_PER_FAMILY = 32
LEVELS = 4


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def family_pattern(family: str) -> re.Pattern:
    # <family>_<level>.glb, <family>_<level>_<texture>.jpg and their .import files.
    return re.compile(r"^" + re.escape(ARCHIVE_DIR) + "/" + re.escape(family) + r"_[0-3](\.|_)[^/]+$")


def read_manifest(path: Path) -> dict[str, str]:
    rows: dict[str, str] = {}
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        match = re.fullmatch(r"([0-9a-f]{64})  (\S.*)", line)
        if match is None:
            raise ValueError(f"Malformed manifest line {number}")
        name = match.group(2)
        posix = PurePosixPath(name)
        if posix.is_absolute() or ".." in posix.parts:
            raise ValueError("Unsafe manifest path: " + name)
        if name in rows:
            raise ValueError("Duplicate manifest path: " + name)
        rows[name] = match.group(1)
    return rows


def select(manifest: dict[str, str], families: list[str]) -> dict[str, dict[str, str]]:
    chosen: dict[str, dict[str, str]] = {}
    for family in families:
        pattern = family_pattern(family)
        rows = {name: sha for name, sha in manifest.items() if pattern.match(name)}
        models = sorted(name for name in rows if name.endswith(".glb"))
        expected = [f"{ARCHIVE_DIR}/{family}_{level}.glb" for level in range(LEVELS)]
        if models != expected:
            raise ValueError(f"{family}: archive does not hold exactly the four model tiers")
        if len(rows) != FILES_PER_FAMILY:
            raise ValueError(f"{family}: expected {FILES_PER_FAMILY} files in the archive, found {len(rows)}")
        chosen[family] = rows
    return chosen


def catalog_packs(path: Path) -> set[str]:
    """The pack names the tracked motion catalog addresses."""
    clips = json.loads(path.read_text(encoding="utf-8")).get("clips")
    if not isinstance(clips, dict) or not clips:
        raise ValueError("Motion catalog lists no clips")
    packs = {str(clip.get("pack", "")) for clip in clips.values() if isinstance(clip, dict)}
    if not packs or any(not re.fullmatch(r"[a-z0-9_]+", pack) for pack in packs):
        raise ValueError("Motion catalog names an invalid pack")
    return packs


def select_motions(manifest: dict[str, str], packs: set[str]) -> dict[str, str]:
    """Exactly one model and one import file for every pack of the catalog, nothing else."""
    pattern = re.compile(r"^" + re.escape(MOTION_DIR) + r"/([a-z0-9_]+)\.glb(\.import)?$")
    rows = {name: sha for name, sha in manifest.items() if pattern.match(name)}
    models = {pattern.match(name).group(1) for name in rows if name.endswith(".glb")}
    imports = {pattern.match(name).group(1) for name in rows if name.endswith(".glb.import")}
    if models != packs or imports != packs:
        missing = sorted(packs - (models & imports))
        extra = sorted((models | imports) - packs)
        raise ValueError(f"Archive motion packs differ from the catalog: missing={missing[:5]} extra={extra[:5]}")
    return rows


def stage(checkout: Path, chosen: dict[str, dict[str, str]], destination: Path,
          destinations: dict[str, Path] | None = None) -> list[dict]:
    """Verify every chosen archive file, then copy it. Nothing is copied unless all files verify.

    destinations maps a group to its own folder; every other group goes to destination.
    """
    verified: list[tuple[str, Path, str, Path]] = []
    for family, rows in chosen.items():
        for name, sha in sorted(rows.items()):
            source = checkout / name
            if not source.is_file() or source.is_symlink():
                raise ValueError("Missing archive file: " + name)
            if digest(source) != sha:
                raise ValueError("Archive file does not match MANIFEST.sha256: " + name)
            target = (destinations or {}).get(family, destination) / PurePosixPath(name).name
            verified.append((family, source, sha, target))
    conflicts = [str(target) for _, _, sha, target in verified
                 if target.exists() and (target.is_symlink() or not target.is_file() or digest(target) != sha)]
    if conflicts:
        raise ValueError("Different bytes already at the destination: " + ", ".join(conflicts[:5]))
    for folder in {target.parent for _, _, _, target in verified} | {destination}:
        folder.mkdir(parents=True, exist_ok=True)
    files = []
    for family, source, sha, target in verified:
        action = "already_present"
        if not target.exists():
            temporary = target.with_name(target.name + ".staging")
            shutil.copyfile(source, temporary)
            if digest(temporary) != sha:
                temporary.unlink()
                raise ValueError("Copy readback mismatch: " + target.name)
            temporary.replace(target)
            action = "copied"
        files.append({"family": family, "path": str(target.relative_to(ROOT) if target.is_relative_to(ROOT) else target),
                      "sha256": sha, "bytes": target.stat().st_size, "action": action})
    return files


def git(*args: str, cwd: Path) -> str:
    result = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)
    if result.returncode != 0:
        # The archive is fetched without a credential; git's last line says why it failed.
        reason = (result.stderr.strip().splitlines() or ["no output"])[-1]
        raise ValueError(f"git {args[0]} failed with exit {result.returncode}: {reason}")
    return result.stdout.strip()


def fetch(checkout: Path, repository: str, commit: str, families: list[str], motions: bool = False) -> None:
    git("init", "-q", str(checkout), cwd=checkout.parent)
    git("fetch", "-q", "--no-tags", "--depth=1", "--filter=blob:none", repository, commit, cwd=checkout)
    if git("rev-parse", "FETCH_HEAD", cwd=checkout) != commit:
        raise ValueError("Fetched commit is not the approved archive pin")
    git("config", "core.sparseCheckout", "true", cwd=checkout)
    patterns = ["/MANIFEST.sha256"] + [f"/{ARCHIVE_DIR}/{family}_*" for family in families]
    if motions:
        patterns.append(f"/{MOTION_DIR}/*")
    (checkout / ".git/info/sparse-checkout").write_text("\n".join(patterns) + "\n", encoding="utf-8")
    git("checkout", "-q", "--detach", "FETCH_HEAD", cwd=checkout)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--with-youth", action="store_true", help="also stage the Meshy village boy (story_player_youth)")
    parser.add_argument("--with-motions", action="store_true",
                        help="also stage the Meshy motion packs the tracked catalog.json names")
    parser.add_argument("--commit", default=APPROVED_COMMIT)
    parser.add_argument("--repository", default=REPOSITORY)
    parser.add_argument("--destination", type=Path, default=ROOT / "prototype/assets/meshy/characters")
    args = parser.parse_args()
    if args.commit != APPROVED_COMMIT or args.repository != REPOSITORY:
        raise SystemExit("Only the owner-approved archive pin may be staged")
    families = list(COMBAT_FAMILIES) + ([YOUTH_FAMILY] if args.with_youth else [])
    try:
        report = stage_pin(args, families)
    except (ValueError, OSError) as error:
        # Stop the job with one readable line; nothing is staged unless every file verified.
        print(f"COMBAT_CAST_STAGE_FAIL commit={args.commit} families={len(families)}: {error}")
        return 1
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    files = report["files"]
    print(f"COMBAT_CAST_STAGED commit={args.commit} families={len(families)} motion_packs={report['motion_packs']} "
          f"files={len(files)} "
          f"copied={report['copied']} already_present={report['already_present']}")
    return 0


def stage_pin(args: argparse.Namespace, families: list[str]) -> dict:
    with tempfile.TemporaryDirectory(prefix="combat-cast-") as folder:
        checkout = Path(folder) / "archive"
        checkout.mkdir()
        fetch(checkout, args.repository, args.commit, families, args.with_motions)
        manifest_path = checkout / "MANIFEST.sha256"
        manifest = read_manifest(manifest_path)
        chosen = select(manifest, families)
        destinations = {}
        if args.with_motions:
            chosen[MOTION_GROUP] = select_motions(manifest, catalog_packs(MOTION_CATALOG))
            destinations[MOTION_GROUP] = MOTION_DESTINATION
        files = stage(checkout, chosen, args.destination, destinations)
        report = {"repository": args.repository, "commit": args.commit, "manifest_sha256": digest(manifest_path),
                  "families": families, "motion_packs": len(chosen.get(MOTION_GROUP, {})) // 2, "files": files,
                  "copied": sum(1 for row in files if row["action"] == "copied"),
                  "already_present": sum(1 for row in files if row["action"] == "already_present"),
                  "committed": False}
    return report


if __name__ == "__main__":
    raise SystemExit(main())
