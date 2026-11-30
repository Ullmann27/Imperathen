"""Integrity, privacy and non-destructive recovery tests using real ZIP/GLB bytes."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import stat
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch
from uuid import UUID
import warnings
import zipfile

ART = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ART))
from restore_meshy_backup import BackupError, main, restore_backup


ARCHIVE = "meshy_imperathen_fixture.zip"
PUBLIC_ID = str(UUID(int=1))
SECOND_ID = str(UUID(int=2))
PRIVATE_ID = str(UUID(int=3))
OTHER_ID = str(UUID(int=4))


def triangle_glb() -> bytes:
    positions = struct.pack("<18f", 0, 0, 0, 1, 0, 0, 0, 1, 0,
                            0, 0, 1, 0, 0, 1, 0, 0, 1)
    document = {
        "asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0}], "buffers": [{"byteLength": len(positions)}],
        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 36},
                        {"buffer": 0, "byteOffset": 36, "byteLength": 36}],
        "accessors": [{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3",
                       "min": [0, 0, 0], "max": [1, 1, 0]},
                      {"bufferView": 1, "componentType": 5126, "count": 3, "type": "VEC3"}],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1}, "material": 0}]}],
        "materials": [{"pbrMetallicRoughness": {"roughnessFactor": 0.8, "metallicFactor": 0.0}}],
    }
    encoded = json.dumps(document, separators=(",", ":")).encode()
    encoded += b" " * (-len(encoded) % 4)
    return (struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(encoded) + 8 + len(positions))
            + struct.pack("<II", len(encoded), 0x4E4F534A) + encoded
            + struct.pack("<II", len(positions), 0x004E4942) + positions)


class BackupFixture:
    def __init__(self, root: Path) -> None:
        self.root = root
        self.parts = root / "parts"
        self.parts.mkdir()
        self.part_hashes = root / "PRUEFSUMMEN_TEILE.sha256"
        self.zip_hashes = root / "PRUEFSUMMEN_ZIPS.sha256"
        self.manifest = root / "MANIFEST.json"
        self.output = root / "recovered"
        self.tasks: list[dict[str, object]] = []
        self.files: list[tuple[str | zipfile.ZipInfo, bytes]] = []
        self.add_model(PUBLIC_ID, "imperathen/public_fixture.glb")

    def add_model(self, identity: str, path: str, project: str = "imperathen", payload: bytes | None = None) -> None:
        data = triangle_glb() if payload is None else payload
        self.tasks.append({"id": identity, "project": project, "api": "text-to-3d",
                           "file": path, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()})
        self.files.append((path, data))

    def write(self, embedded: bytes | None = None) -> None:
        body = json.dumps({"tasks": self.tasks}, indent=2).encode()
        self.manifest.write_bytes(body)
        combined = self.root / "source.zip"
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(combined, "w", compression=zipfile.ZIP_STORED) as archive:
                archive.writestr("MANIFEST.json", body if embedded is None else embedded)
                for name, content in self.files:
                    archive.writestr(name, content)
        data = combined.read_bytes()
        rows: list[str] = []
        # Three or more true byte segments, not three copies of the ZIP.
        for index, offset in enumerate(range(0, len(data), 401)):
            name = f"{ARCHIVE}.teil{index:03d}"
            part = data[offset:offset + 401]
            (self.parts / name).write_bytes(part)
            rows.append(hashlib.sha256(part).hexdigest() + "  " + name)
        self.part_hashes.write_text("\n".join(rows) + "\n")
        self.zip_hashes.write_text(hashlib.sha256(data).hexdigest() + "  " + ARCHIVE + "\n")

    def recover(self, **changes: object) -> dict[str, object]:
        options: dict[str, object] = {
            "parts_dir": self.parts, "parts_sha256": self.part_hashes,
            "zips_sha256": self.zip_hashes, "manifest_path": self.manifest,
            "archive_name": ARCHIVE, "output_dir": self.output,
        }
        options.update(changes)
        return restore_backup(**options)


class RestoreBackupTests(unittest.TestCase):
    def setUp(self) -> None:
        self.scratch = tempfile.TemporaryDirectory(prefix="imperathen-backup-test-")
        self.root = Path(self.scratch.name)
        self.fixture = BackupFixture(self.root)

    def tearDown(self) -> None:
        self.scratch.cleanup()

    def reject(self, code: str, **changes: object) -> None:
        with self.assertRaisesRegex(BackupError, "^" + code + "$"):
            self.fixture.recover(**changes)
        self.assertFalse(self.fixture.output.exists())
        self.assertEqual(list(self.root.glob(".imperathen-restore-*")), [])

    def test_restores_exact_bytes_and_preserves_originals(self) -> None:
        self.fixture.add_model(SECOND_ID, "imperathen/second_fixture.glb")
        self.fixture.write()
        before = {path.name: path.read_bytes() for path in self.fixture.parts.iterdir()}
        result = self.fixture.recover()
        after = {path.name: path.read_bytes() for path in self.fixture.parts.iterdir()}
        self.assertEqual(before, after)
        self.assertEqual(result["restored_models"], 2)
        self.assertEqual(result["verified_archive_models"], 2)
        self.assertEqual(result["zip_crc"], "passed")
        for identity in (PUBLIC_ID, SECOND_ID):
            self.assertEqual((self.fixture.output / "models" / (identity + ".glb")).read_bytes(), triangle_glb())
        self.assertFalse((self.fixture.output / "MANIFEST.json").exists())
        receipt = json.loads((self.fixture.output / "receipt.json").read_text())
        self.assertEqual(receipt, result)
        self.assertEqual(receipt["acceptance"]["android_runtime"], "not_run")
        self.assertFalse(receipt["assets"][0]["inspection"]["character_rig_gate"])
        if os.name == "posix":
            self.assertEqual(stat.S_IMODE(self.fixture.output.stat().st_mode), 0o700)
            self.assertEqual(stat.S_IMODE((self.fixture.output / "receipt.json").stat().st_mode), 0o600)

    def test_missing_part_refused_without_partial_output(self) -> None:
        self.fixture.write()
        (self.fixture.parts / (ARCHIVE + ".teil001")).unlink()
        self.reject("missing_or_unexpected_archive_parts")

    def test_part_hash_failure_refused(self) -> None:
        self.fixture.write()
        path = self.fixture.parts / (ARCHIVE + ".teil001")
        data = bytearray(path.read_bytes())
        data[0] ^= 1
        path.write_bytes(data)
        self.reject("part_sha256_mismatch")

    def test_full_zip_hash_is_checked_independently(self) -> None:
        self.fixture.write()
        self.fixture.zip_hashes.write_text("0" * 64 + "  " + ARCHIVE + "\n")
        self.reject("archive_sha256_mismatch")

    def test_unexpected_extra_part_refused(self) -> None:
        self.fixture.write()
        (self.fixture.parts / (ARCHIVE + ".teil999")).write_bytes(b"unexpected")
        self.reject("missing_or_unexpected_archive_parts")

    def test_nonzero_start_sequence_refused(self) -> None:
        self.fixture.write()
        lines = self.fixture.part_hashes.read_text().splitlines()
        self.fixture.part_hashes.write_text("\n".join(lines[1:]) + "\n")
        self.reject("noncontiguous_part_sequence")

    def test_duplicate_checksum_filename_refused(self) -> None:
        self.fixture.write()
        first = self.fixture.part_hashes.read_text().splitlines()[0]
        with self.fixture.part_hashes.open("a") as target:
            target.write(first + "\n")
        self.reject("duplicate_checksum_filename")

    def test_external_manifest_must_match_embedded_copy(self) -> None:
        self.fixture.write(embedded=b'{"tasks": []}')
        self.reject("embedded_manifest_mismatch")

    def test_historical_failed_download_record_does_not_block_valid_archive(self) -> None:
        self.fixture.tasks.append({"id": OTHER_ID, "project": "other",
                                   "file": "other/unavailable.glb", "error": "download failed"})
        self.fixture.write()
        result = self.fixture.recover()
        self.assertEqual(result["restored_models"], 1)
        self.assertEqual(result["verified_archive_models"], 1)
        self.assertNotIn("unavailable", (self.fixture.output / "receipt.json").read_text())

    def test_model_hash_is_checked_after_valid_zip_hash(self) -> None:
        self.fixture.tasks[0]["sha256"] = "0" * 64
        self.fixture.write()
        self.reject("model_sha256_or_size_mismatch")

    def test_corrupt_but_hash_pinned_glb_is_not_accepted(self) -> None:
        self.fixture.tasks.clear()
        self.fixture.files.clear()
        self.fixture.add_model(PUBLIC_ID, "imperathen/broken.glb", payload=b"not a GLB")
        self.fixture.write()
        self.reject("invalid_source_glb")

    def test_private_and_foreign_models_are_verified_but_not_exported(self) -> None:
        self.fixture.add_model(PRIVATE_ID, "imperathen/private_youth_not_touched.glb")
        self.fixture.add_model(OTHER_ID, "other/foreign_model.glb", project="other")
        self.fixture.write()
        result = self.fixture.recover()
        self.assertEqual(result["restored_models"], 1)
        self.assertEqual(result["verified_archive_models"], 3)
        self.assertEqual(result["excluded"], {"other_project": 1, "private_asset": 1, "not_selected": 0})
        self.assertEqual([p.name for p in (self.fixture.output / "models").iterdir()], [PUBLIC_ID + ".glb"])
        receipt = (self.fixture.output / "receipt.json").read_text()
        for sensitive in (PRIVATE_ID, OTHER_ID, "private_youth_not_touched", "foreign_model"):
            self.assertNotIn(sensitive, receipt)

    def test_explicit_selection_cannot_override_privacy(self) -> None:
        self.fixture.add_model(PRIVATE_ID, "imperathen/private_youth_not_touched.glb")
        self.fixture.write()
        self.reject("requested_task_missing_or_not_exportable", task_ids=[PRIVATE_ID])

    def test_selected_public_asset_does_not_export_other_public_assets(self) -> None:
        self.fixture.add_model(SECOND_ID, "imperathen/second_fixture.glb")
        self.fixture.write()
        result = self.fixture.recover(task_ids=[SECOND_ID])
        self.assertEqual(result["excluded"]["not_selected"], 1)
        self.assertEqual([p.name for p in (self.fixture.output / "models").iterdir()], [SECOND_ID + ".glb"])

    def test_requested_task_must_be_in_this_archive(self) -> None:
        self.fixture.write()
        self.reject("requested_task_missing_or_not_exportable", task_ids=[SECOND_ID])

    def test_unknown_zip_member_refused(self) -> None:
        self.fixture.files.append(("imperathen/unlisted.glb", triangle_glb()))
        self.fixture.write()
        self.reject("archive_member_not_in_manifest")

    def test_zip_path_traversal_refused(self) -> None:
        self.fixture.files.append(("../outside.glb", triangle_glb()))
        self.fixture.write()
        self.reject("invalid_archive_member_path")
        self.assertFalse((self.root.parent / "outside.glb").exists())

    def test_zip_symlink_refused(self) -> None:
        info = zipfile.ZipInfo("imperathen/link.glb")
        info.create_system = 3
        info.external_attr = (stat.S_IFLNK | 0o777) << 16
        self.fixture.files.append((info, b"../../private"))
        self.fixture.write()
        self.reject("archive_symlink_rejected")

    def test_duplicate_zip_member_refused(self) -> None:
        self.fixture.files.append(self.fixture.files[0])
        self.fixture.write()
        self.reject("duplicate_archive_member")

    def test_duplicate_manifest_identity_refused(self) -> None:
        self.fixture.tasks.append(dict(self.fixture.tasks[0]))
        self.fixture.write()
        self.reject("duplicate_or_noncanonical_task_identity")

    def test_existing_output_is_preserved(self) -> None:
        self.fixture.write()
        self.fixture.output.mkdir()
        sentinel = self.fixture.output / "important_original.glb"
        sentinel.write_bytes(b"must remain unchanged")
        with self.assertRaisesRegex(BackupError, "output_already_exists"):
            self.fixture.recover()
        self.assertEqual(sentinel.read_bytes(), b"must remain unchanged")

    def test_any_git_checkout_is_rejected(self) -> None:
        self.fixture.write()
        (self.root / ".git").mkdir()
        self.reject("output_inside_repository")

    def test_git_worktree_marker_is_rejected(self) -> None:
        self.fixture.write()
        (self.root / ".git").write_text("gitdir: /different/checkout/.git/worktrees/test\n")
        self.reject("output_inside_repository")

    def test_symlink_part_is_rejected(self) -> None:
        self.fixture.write()
        path = self.fixture.parts / (ARCHIVE + ".teil001")
        source = self.root / "unaltered-original-part"
        path.rename(source)
        path.symlink_to(source)
        self.reject("input_symlink_rejected")

    def test_archive_limit_stops_assembly(self) -> None:
        self.fixture.write()
        self.reject("archive_size_limit", max_archive_bytes=100)

    def test_model_limit_stops_before_extracting(self) -> None:
        self.fixture.write()
        self.reject("model_size_limit", max_model_bytes=100)

    def test_expanded_limit_stops_before_extracting(self) -> None:
        self.fixture.write()
        self.reject("expanded_archive_size_limit", max_expanded_bytes=100)

    def test_publishing_failure_rolls_back_only_new_output(self) -> None:
        self.fixture.write()
        with patch("restore_meshy_backup.os.link", side_effect=OSError("simulated storage failure")):
            with self.assertRaises(OSError):
                self.fixture.recover()
        self.assertFalse(self.fixture.output.exists())
        self.assertTrue(self.fixture.manifest.is_file())
        self.assertEqual(list(self.root.glob(".imperathen-restore-*")), [])

    def test_cli_reports_real_failure_without_raw_exception_detail(self) -> None:
        self.fixture.write()
        arguments = ["--parts-dir", str(self.fixture.parts), "--parts-sha256", str(self.fixture.part_hashes),
                     "--zips-sha256", str(self.fixture.zip_hashes), "--manifest", str(self.fixture.manifest),
                     "--archive", ARCHIVE, "--output-dir", str(self.fixture.output)]
        with patch("restore_meshy_backup._metadata_bytes", side_effect=OSError("PRIVATE_DO_NOT_PRINT")):
            with patch("sys.stderr") as stderr:
                self.assertEqual(main(arguments), 1)
                self.assertNotIn("PRIVATE_DO_NOT_PRINT", str(stderr.write.call_args_list))


if __name__ == "__main__":
    unittest.main()
