"""Offline checks for tools/characters/stage_combat_cast.py and its CI wiring.

No network: the archive checkout is simulated in a temporary folder. The workflow
checks make sure the combat cast is staged before the kick rebake measures it.
"""
from __future__ import annotations

import hashlib
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("stage_combat_cast", ROOT / "tools/characters/stage_combat_cast.py")
stage_combat_cast = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(stage_combat_cast)

STAGE_STEP = "Stage the commissioned combat cast from the approved public figure archive"
WORKFLOWS = {
    "fold7-unreleased-qa.yml": ("signed-independent-arm64-city",),
    "fold7-city-apk.yml": ("real-city-arm64-qa-apk", "actual-city-visual-review"),
    "fold7-playable-snapshot.yml": None,
    "fold7-asset-restoration.yml": None,
    "melee-kick-rebake.yml": None,
}


def family_files(family: str) -> dict[str, bytes]:
    files = {}
    for level in range(stage_combat_cast.LEVELS):
        files[f"{family}_{level}.glb"] = f"{family}-{level}-model".encode()
        files[f"{family}_{level}.glb.import"] = f"{family}-{level}-import".encode()
        for texture in range(3):
            name = f"{family}_{level}_texture_{texture}.jpg"
            files[name] = f"{family}-{level}-{texture}".encode()
            files[name + ".import"] = f"{family}-{level}-{texture}-import".encode()
    assert len(files) == stage_combat_cast.FILES_PER_FAMILY
    return files


def build_archive(root: Path, families: list[str]) -> Path:
    archive = root / "archive"
    folder = archive / stage_combat_cast.ARCHIVE_DIR
    folder.mkdir(parents=True)
    lines = []
    for family in families:
        for name, data in family_files(family).items():
            (folder / name).write_bytes(data)
            lines.append(f"{hashlib.sha256(data).hexdigest()}  {stage_combat_cast.ARCHIVE_DIR}/{name}")
    # An unrelated figure must never be selected by family prefix alone.
    other = b"other-figure"
    (folder / "combat_hero_mount_0.glb").write_bytes(other)
    lines.append(f"{hashlib.sha256(other).hexdigest()}  {stage_combat_cast.ARCHIVE_DIR}/combat_hero_mount_0.glb")
    (archive / "MANIFEST.sha256").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return archive


def add_motion_packs(archive: Path, packs: list[str], extra: list[str] = ()) -> None:
    folder = archive / stage_combat_cast.MOTION_DIR
    folder.mkdir(parents=True)
    lines = []
    for pack in [*packs, *extra]:
        for name in (pack + ".glb", pack + ".glb.import"):
            data = f"motion-{name}".encode()
            (folder / name).write_bytes(data)
            lines.append(f"{hashlib.sha256(data).hexdigest()}  {stage_combat_cast.MOTION_DIR}/{name}")
    with (archive / "MANIFEST.sha256").open("a", encoding="utf-8") as stream:
        stream.write("\n".join(lines) + "\n")


class StageCombatCastTest(unittest.TestCase):
    def setUp(self) -> None:
        self.folder = tempfile.TemporaryDirectory()
        self.root = Path(self.folder.name)
        self.families = ["combat_hero", "combat_raider"]
        self.archive = build_archive(self.root, self.families)
        self.manifest = stage_combat_cast.read_manifest(self.archive / "MANIFEST.sha256")

    def tearDown(self) -> None:
        self.folder.cleanup()

    def test_select_takes_exactly_the_family_files(self) -> None:
        chosen = stage_combat_cast.select(self.manifest, self.families)
        self.assertEqual(sorted(chosen), self.families)
        for family, rows in chosen.items():
            self.assertEqual(len(rows), stage_combat_cast.FILES_PER_FAMILY)
            self.assertTrue(all(Path(name).name.startswith(family + "_") for name in rows))
        self.assertNotIn(f"{stage_combat_cast.ARCHIVE_DIR}/combat_hero_mount_0.glb", chosen["combat_hero"])

    def test_select_refuses_missing_tier(self) -> None:
        manifest = dict(self.manifest)
        del manifest[f"{stage_combat_cast.ARCHIVE_DIR}/combat_raider_3.glb"]
        with self.assertRaisesRegex(ValueError, "four model tiers"):
            stage_combat_cast.select(manifest, self.families)

    def test_manifest_refuses_unsafe_and_duplicate_paths(self) -> None:
        sha = "0" * 64
        for body, message in ((f"{sha}  ../escape.glb\n", "Unsafe"), (f"{sha}  /abs.glb\n", "Unsafe"),
                              (f"{sha}  a.glb\n{sha}  a.glb\n", "Duplicate"), ("not a manifest line\n", "Malformed")):
            path = self.root / "bad.sha256"
            path.write_text(body, encoding="utf-8")
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                stage_combat_cast.read_manifest(path)

    def test_stage_copies_then_reports_already_present(self) -> None:
        chosen = stage_combat_cast.select(self.manifest, self.families)
        destination = self.root / "destination"
        first = stage_combat_cast.stage(self.archive, chosen, destination)
        self.assertEqual({row["action"] for row in first}, {"copied"})
        self.assertEqual(len(first), 2 * stage_combat_cast.FILES_PER_FAMILY)
        self.assertEqual(list(destination.glob("*.staging")), [])
        second = stage_combat_cast.stage(self.archive, chosen, destination)
        self.assertEqual({row["action"] for row in second}, {"already_present"})

    def test_stage_refuses_tampered_archive_before_copying(self) -> None:
        chosen = stage_combat_cast.select(self.manifest, self.families)
        (self.archive / stage_combat_cast.ARCHIVE_DIR / "combat_raider_2.glb").write_bytes(b"tampered")
        destination = self.root / "destination"
        with self.assertRaisesRegex(ValueError, "does not match MANIFEST"):
            stage_combat_cast.stage(self.archive, chosen, destination)
        self.assertFalse(destination.exists())

    def test_stage_refuses_different_bytes_at_destination(self) -> None:
        chosen = stage_combat_cast.select(self.manifest, self.families)
        destination = self.root / "destination"
        destination.mkdir()
        (destination / "combat_hero_1.glb").write_bytes(b"local edit")
        with self.assertRaisesRegex(ValueError, "Different bytes already at the destination"):
            stage_combat_cast.stage(self.archive, chosen, destination)
        self.assertEqual(sorted(path.name for path in destination.iterdir()), ["combat_hero_1.glb"])

    def test_motion_selection_follows_the_tracked_catalog(self) -> None:
        add_motion_packs(self.archive, ["punching", "walking"])
        manifest = stage_combat_cast.read_manifest(self.archive / "MANIFEST.sha256")
        rows = stage_combat_cast.select_motions(manifest, {"punching", "walking"})
        self.assertEqual(sorted(Path(name).name for name in rows),
                         ["punching.glb", "punching.glb.import", "walking.glb", "walking.glb.import"])
        with self.assertRaisesRegex(ValueError, "missing=\\['running'\\]"):
            stage_combat_cast.select_motions(manifest, {"punching", "walking", "running"})
        with self.assertRaisesRegex(ValueError, "extra=\\['walking'\\]"):
            stage_combat_cast.select_motions(manifest, {"punching"})
        del manifest[f"{stage_combat_cast.MOTION_DIR}/walking.glb.import"]
        with self.assertRaisesRegex(ValueError, "missing=\\['walking'\\]"):
            stage_combat_cast.select_motions(manifest, {"punching", "walking"})

    def test_tracked_catalog_names_every_pack_once(self) -> None:
        packs = stage_combat_cast.catalog_packs(stage_combat_cast.MOTION_CATALOG)
        self.assertIn("punching", packs)
        bad = self.root / "catalog.json"
        bad.write_text(json.dumps({"clips": {"a": {"pack": "../escape"}}}), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "invalid pack"):
            stage_combat_cast.catalog_packs(bad)
        bad.write_text(json.dumps({"clips": {}}), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "no clips"):
            stage_combat_cast.catalog_packs(bad)

    def test_motion_packs_go_to_their_own_folder(self) -> None:
        add_motion_packs(self.archive, ["punching"])
        manifest = stage_combat_cast.read_manifest(self.archive / "MANIFEST.sha256")
        chosen = stage_combat_cast.select(manifest, self.families)
        chosen[stage_combat_cast.MOTION_GROUP] = stage_combat_cast.select_motions(manifest, {"punching"})
        characters, motions = self.root / "characters", self.root / "motions"
        files = stage_combat_cast.stage(self.archive, chosen, characters, {stage_combat_cast.MOTION_GROUP: motions})
        self.assertEqual(sorted(path.name for path in motions.iterdir()), ["punching.glb", "punching.glb.import"])
        self.assertFalse((characters / "punching.glb").exists())
        self.assertEqual(len(files), 2 * stage_combat_cast.FILES_PER_FAMILY + 2)

    def test_motion_destination_stays_ignored(self) -> None:
        ignore = {line.strip() for line in (ROOT / ".gitignore").read_text(encoding="utf-8").splitlines()}
        self.assertIn("prototype/assets/meshy/motions/*.glb", ignore)
        self.assertIn("prototype/assets/meshy/motions/*.glb.import", ignore)

    def test_only_the_approved_pin_is_accepted(self) -> None:
        self.assertEqual(stage_combat_cast.APPROVED_COMMIT, "b79405f4a886c5ec20aabf6e380f8275a1cac758")
        self.assertEqual(stage_combat_cast.REPOSITORY, "https://github.com/Ullmann27/Imperathen.git")
        source = (ROOT / "tools/characters/stage_combat_cast.py").read_text(encoding="utf-8")
        self.assertIn('raise SystemExit("Only the owner-approved archive pin may be staged")', source)

    def test_destination_stays_ignored(self) -> None:
        ignore = (ROOT / ".gitignore").read_text(encoding="utf-8")
        for family in stage_combat_cast.COMBAT_FAMILIES:
            with self.subTest(family=family):
                self.assertTrue(any(line.strip().startswith(f"prototype/assets/meshy/characters/{family}")
                                    or line.strip().startswith("prototype/assets/meshy/characters/combat_")
                                    for line in ignore.splitlines()), family)


class CombatCastWorkflowOrderTest(unittest.TestCase):
    def test_stage_runs_before_every_kick_measurement(self) -> None:
        for name, jobs in WORKFLOWS.items():
            data = yaml.safe_load((ROOT / ".github/workflows" / name).read_text(encoding="utf-8"))
            for job_name, job in data["jobs"].items():
                if jobs is not None and job_name not in jobs:
                    continue
                steps = job.get("steps", [])
                runs = [str(step.get("run", "")) for step in steps]
                rebake = [index for index, run in enumerate(runs) if "rebake_melee_kicks.py" in run]
                if not rebake:
                    continue
                with self.subTest(workflow=name, job=job_name):
                    staged = [index for index, step in enumerate(steps) if step.get("name") == STAGE_STEP]
                    self.assertEqual(len(staged), 1)
                    self.assertLess(staged[0], min(rebake))
                    self.assertIn("python3 tools/characters/stage_combat_cast.py --report artifacts/", runs[staged[0]])
                    self.assertNotIn("--commit", runs[staged[0]])
                    self.assertNotIn("continue-on-error", steps[staged[0]])

    def test_every_listed_workflow_has_a_staged_kick_job(self) -> None:
        for name in WORKFLOWS:
            text = (ROOT / ".github/workflows" / name).read_text(encoding="utf-8")
            with self.subTest(workflow=name):
                self.assertIn(STAGE_STEP, text)
                self.assertIn("rebake_melee_kicks.py", text)

    def test_npc_regressions_stage_the_meshy_boy_before_import(self) -> None:
        # natural_motion measures the boy the game shows today; owner decision
        # of 10.12.2026 covers the Meshy boy from the same archive pin.
        data = yaml.safe_load((ROOT / ".github/workflows/npc-regressions.yml").read_text(encoding="utf-8"))
        steps = data["jobs"]["headless-regressions"]["steps"]
        runs = [str(step.get("run", "")) for step in steps]
        staged = [index for index, run in enumerate(runs) if "tools/characters/stage_combat_cast.py" in run]
        self.assertEqual(len(staged), 1)
        self.assertIn("--with-youth", runs[staged[0]])
        # The boy strikes with the Meshy motion packs; without them every
        # technique check fails on a missing clip.
        self.assertIn("--with-motions", runs[staged[0]])
        self.assertNotIn("--commit", runs[staged[0]])
        self.assertNotIn("continue-on-error", steps[staged[0]])
        imported = [index for index, step in enumerate(steps) if step.get("name") == "Import actual project assets"]
        measured = [index for index, run in enumerate(runs) if "natural_motion_test" in run]
        self.assertEqual(len(imported), 1)
        self.assertTrue(measured)
        self.assertLess(staged[0], imported[0])
        self.assertLess(staged[0], min(measured))


if __name__ == "__main__":
    unittest.main()
