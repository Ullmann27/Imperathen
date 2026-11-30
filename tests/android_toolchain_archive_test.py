"""Supply-chain and extraction failures must never yield a usable SDK receipt."""
import hashlib
import json
from pathlib import Path
import stat
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools/ci"))
import android_sdk_direct as sdk
import bootstrap_local_android as bootstrap


class ToolchainArchiveTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def archive(self, name, kind=stat.S_IFREG, body=b"fixture"):
        target = self.root / "package.zip"
        with zipfile.ZipFile(target, "w") as archive:
            entry = zipfile.ZipInfo(name)
            entry.external_attr = (kind | 0o755) << 16
            archive.writestr(entry, body)
        return target

    def test_exact_root_and_executable_payload_are_preserved(self):
        package = self.archive("android-15/aapt")
        sdk.extract(package, self.root / "out", "android-15")
        actual = self.root / "out/aapt"
        self.assertEqual(actual.read_bytes(), b"fixture")
        self.assertTrue(actual.stat().st_mode & stat.S_IXUSR)

    def test_traversal_wrong_root_and_symlink_are_rejected(self):
        for name, kind in (("android-15/../../escaped", stat.S_IFREG),
                           ("/android-15/file", stat.S_IFREG), ("wrong/aapt", stat.S_IFREG),
                           ("android-15/aapt", stat.S_IFLNK), ("android-15/dir\\file", stat.S_IFREG)):
            with self.subTest(name=name, kind=kind), self.assertRaises(ValueError):
                sdk.extract(self.archive(name, kind), self.root / "out", "android-15")
        self.assertFalse((self.root / "escaped").exists())

    def test_cached_bytes_are_fully_rehashed_not_trusted_by_filename(self):
        archive = self.root / "pinned.zip"
        archive.write_bytes(b"correct")
        pin = {"url": "https://dl.google.com/android/repository/test.zip", "bytes": 7,
               "sha256": hashlib.sha256(b"correct").hexdigest()}
        self.assertEqual(bootstrap.fetch(pin, archive), archive)
        archive.write_bytes(b"corrupt")
        with self.assertRaises(ValueError): bootstrap.fetch(pin, archive)

    def test_reuse_requires_complete_unchanged_component_closure(self):
        component = self.root / "jdk"
        component.mkdir()
        (component / "modules").write_bytes(b"actual fixture")
        receipt = self.root / "jdk.json"
        pin = {"version": "fixture"}
        bootstrap.write_json(receipt, {"original": pin, "files": bootstrap.file_manifest(component)})
        self.assertIsNotNone(bootstrap.reusable(component, receipt, pin))
        (component / "new-unbound-file").write_bytes(b"unbound")
        with self.assertRaises(ValueError): bootstrap.reusable(component, receipt, pin)

    def test_outward_component_link_is_rejected(self):
        directory = self.root / "sdk"
        directory.mkdir()
        elsewhere = self.root / "outside"
        elsewhere.write_text("not inside the pinned closure")
        (directory / "link").symlink_to(elsewhere)
        with self.assertRaises(ValueError): bootstrap.file_manifest(directory)

    def test_unknown_existing_sdk_is_never_overwritten(self):
        target = self.root / "sdk"
        target.mkdir()
        marker = target / "previous"
        marker.write_text("preserve")
        with self.assertRaises(ValueError):
            sdk.install(target, self.root / "cache", self.root / "receipt.json", self.root / "missing-lock")
        self.assertEqual(marker.read_text(), "preserve")
        self.assertFalse((self.root / "receipt.json").exists())


if __name__ == "__main__":
    unittest.main()
