"""Real Git/ZIP regressions for immutable, non-overwriting source delivery."""

from __future__ import annotations

import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
import zipfile


MODULE_PATH = Path(__file__).resolve().parents[1] / "package_source_delta.py"
SPEC = importlib.util.spec_from_file_location("package_source_delta", MODULE_PATH)
assert SPEC is not None and SPEC.loader is not None
PACKAGE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PACKAGE)


class SourcePackageTests(unittest.TestCase):
    def setUp(self) -> None:
        artifacts = Path(__file__).resolve().parents[3] / "artifacts" / "package_tests"
        artifacts.mkdir(parents=True, exist_ok=True)
        self.temporary = tempfile.TemporaryDirectory(dir=artifacts)
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.repo = self.root / "repo"
        self.repo.mkdir()
        self.git("init", "-q")
        self.git("config", "user.name", "Package Test")
        self.git("config", "user.email", "package-test@example.invalid")
        self.put("prototype/scripts/example.gd", b"extends Node\n")
        self.put("docs/obsolete.json", b"{}\n")
        self.base = self.commit("base")

    def git(self, *arguments: str) -> bytes:
        return subprocess.check_output(["git", "-C", str(self.repo), *arguments], stderr=subprocess.PIPE)

    def put(self, relative: str, content: bytes) -> Path:
        path = self.repo / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
        return path

    def commit(self, message: str) -> str:
        self.git("add", "--all")
        self.git("commit", "-qm", message)
        return self.git("rev-parse", "HEAD").decode().strip()

    def test_exact_committed_bytes_patch_tree_modes_and_dirty_worktree_preserved(self) -> None:
        committed = b"extends Node\nsignal ready_for_test\n"
        changed = self.put("prototype/scripts/example.gd", committed)
        changed.chmod(0o755)
        self.put("docs/Überblick.md", "Geprüfte Quelle.\n".encode())
        (self.repo / "docs/obsolete.json").unlink()
        head = self.commit("target")
        changed.write_bytes(b"Uncommitted user work must survive.\n")
        self.put("local_note.txt", b"Do not include untracked work.\n")
        before_status = self.git("status", "--porcelain=v1", "-z")
        before_index = self.git("ls-files", "--stage", "-z")
        result = PACKAGE.build_package(self.repo, self.base, head, self.root / "delivery")
        self.assertTrue(result["patch_reconstructed_exact_head_tree"])
        self.assertEqual(result["head_tree"], self.git("rev-parse", head + "^{tree}").decode().strip())
        archive_path = next((self.root / "delivery").glob("*.zip"))
        with zipfile.ZipFile(archive_path) as archive:
            self.assertIsNone(archive.testzip())
            self.assertEqual(archive.read("prototype/scripts/example.gd"), committed)
            self.assertEqual(archive.getinfo("prototype/scripts/example.gd").external_attr >> 16, 0o100755)
            self.assertNotIn("docs/obsolete.json", archive.namelist())
            self.assertNotIn("local_note.txt", archive.namelist())
            manifest = json.loads(archive.read(PACKAGE.MANIFEST_NAME))
            self.assertEqual(next(entry for entry in manifest["files"] if entry["path"] == "docs/obsolete.json")["status"], "D")
            self.assertEqual(archive.read(PACKAGE.PATCH_NAME), next((self.root / "delivery").glob("*.patch")).read_bytes())
        self.assertEqual(self.git("status", "--porcelain=v1", "-z"), before_status)
        self.assertEqual(self.git("ls-files", "--stage", "-z"), before_index)
        self.assertEqual(changed.read_bytes(), b"Uncommitted user work must survive.\n")

    def test_existing_output_is_never_overwritten(self) -> None:
        output = self.root / "delivery"
        output.mkdir()
        protected = output / "original.txt"
        protected.write_bytes(b"preserve")
        with self.assertRaises(FileExistsError):
            PACKAGE.build_package(self.repo, self.base, self.base, output)
        self.assertEqual(protected.read_bytes(), b"preserve")
        self.assertEqual(len(list(output.iterdir())), 1)

    def test_binary_asset_requires_separate_reviewed_delivery(self) -> None:
        self.put("prototype/assets/character.glb", b"glTF\x00private-fixture")
        head = self.commit("binary")
        output = self.root / "delivery"
        with self.assertRaisesRegex(ValueError, "source-file extension"):
            PACKAGE.build_package(self.repo, self.base, head, output)
        self.assertFalse(output.exists())

    def test_symlink_source_is_rejected_without_following_target(self) -> None:
        external = self.root / "private.txt"
        external.write_bytes(b"private target")
        os.symlink(external, self.repo / "prototype/scripts/link.gd")
        head = self.commit("symlink")
        with self.assertRaisesRegex(ValueError, "regular source files"):
            PACKAGE.build_package(self.repo, self.base, head, self.root / "delivery")
        self.assertEqual(external.read_bytes(), b"private target")

    def test_nul_in_claimed_source_is_rejected(self) -> None:
        self.put("prototype/scripts/binary.gd", b"a\x00b")
        head = self.commit("disguised binary")
        with self.assertRaisesRegex(ValueError, "Binary data"):
            PACKAGE.build_package(self.repo, self.base, head, self.root / "delivery")

    def test_bad_ref_does_not_create_delivery(self) -> None:
        output = self.root / "delivery"
        with self.assertRaises(ValueError):
            PACKAGE.build_package(self.repo, self.base, "missing-commit", output)
        self.assertFalse(output.exists())

    def test_deleted_binary_source_cannot_leak_through_patch(self) -> None:
        self.put("docs/old.json", b"old\x00binary-fixture")
        base = self.commit("old binary")
        (self.repo / "docs/old.json").unlink()
        head = self.commit("remove binary")
        with self.assertRaisesRegex(ValueError, "Binary data"):
            PACKAGE.build_package(self.repo, base, head, self.root / "delivery")
        self.assertFalse((self.root / "delivery").exists())

    def test_replaced_binary_source_cannot_leak_through_patch(self) -> None:
        self.put("docs/old.json", b"old\x00binary-fixture")
        base = self.commit("old binary")
        self.put("docs/old.json", b"{}\n")
        head = self.commit("replace binary with text")
        with self.assertRaisesRegex(ValueError, "Binary data"):
            PACKAGE.build_package(self.repo, base, head, self.root / "delivery")
        self.assertFalse((self.root / "delivery").exists())


if __name__ == "__main__":
    unittest.main()
