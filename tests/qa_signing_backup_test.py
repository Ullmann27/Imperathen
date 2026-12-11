"""Real CMS envelope/retention controls using known non-key fixture bytes.

No production signing key, recovery private key or APK is created or accessed.
Only keytool's public-certificate export is mocked; OpenSSL encryption and
envelope parsing run against the existing public project recipient.
"""
from __future__ import annotations

import importlib.util
import json
import os
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


QA = load("qa_backup_test", ROOT / "tools/ci/qa_signing_backup.py")
CS = load("canonical_backup_test", ROOT / "tools/ci/canonical_source.py")


class SigningBackupTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.root = self.base / "source"
        (self.root / "tools/ci").mkdir(parents=True)
        shutil.copyfile(ROOT / QA.RECIPIENT, self.root / QA.RECIPIENT)
        shutil.copyfile(ROOT / "tools/ci/qa_signing_backup.py", self.root / "tools/ci/qa_signing_backup.py")
        self.non_key_bytes = b"KNOWN NON-KEY BYTES: encrypted-backup transport fixture only\n"
        self.private = self.base / "not-a-real-qa-key.jks"
        self.private.write_bytes(self.non_key_bytes)
        self.commit = "a" * 40
        self.directory = self.root / QA.DIRECTORY
        self.keytool = Path("/fixture-only/keytool")

    def create(self):
        real = QA.command

        def commands(arguments):
            if arguments[0] == str(self.keytool):
                self.assertIn("-storepass:env", arguments)
                self.assertNotIn("android", arguments)
                return (ROOT / QA.RECIPIENT).read_bytes()
            return real(arguments)

        with patch.dict(os.environ, {"GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD": "android"}), \
                patch.object(QA, "command", side_effect=commands):
            return QA.backup(self.root, self.private, self.keytool, self.commit)

    def test_native_authenticated_envelope_is_bound_to_commit_and_public_certificates(self):
        value = self.create()
        self.assertEqual(value, QA.validate(self.root, self.commit))
        self.assertEqual(value["qa_signer_sha256"], QA.RECIPIENT_SHA256)
        self.assertFalse(value["private_key_recovery_tested"])
        self.assertNotIn(self.non_key_bytes, (self.directory / "qa-keystore.cms").read_bytes())
        self.assertEqual(self.private.read_bytes(), self.non_key_bytes)
        self.assertFalse(any(path.suffix in (".jks", ".keystore") for path in self.directory.iterdir()))
        with self.assertRaisesRegex(ValueError, "another product commit"):
            QA.validate(self.root, "b" * 40)

    def test_canonical_collection_keeps_only_the_verified_encrypted_bundle(self):
        value = self.create()
        mobile = self.root / "artifacts/mobile"
        mobile.mkdir()
        (mobile / "private.jks").write_bytes(self.non_key_bytes)
        (mobile / "unreviewed.cms").write_bytes(self.non_key_bytes)
        output = self.base / "output"
        output.mkdir()
        manifest = CS.collect_diagnostics(self.root, output)
        self.assertEqual(manifest["encrypted_qa_recovery"], value)
        copied = output / "evidence" / QA.DIRECTORY
        for name in (*QA.FILES, QA.RECEIPT):
            self.assertEqual((copied / name).read_bytes(), (self.directory / name).read_bytes())
        self.assertFalse((output / "evidence/artifacts/mobile/private.jks").exists())
        self.assertFalse((output / "evidence/artifacts/mobile/unreviewed.cms").exists())
        self.assertEqual(len(manifest["omitted_files"]), 2)

    def test_changed_envelope_and_plaintext_renamed_as_cms_are_rejected(self):
        self.create()
        envelope = self.directory / "qa-keystore.cms"
        envelope.write_bytes(self.non_key_bytes)
        with self.assertRaisesRegex(ValueError, "bytes differ"):
            QA.validate(self.root)
        receipt = self.directory / QA.RECEIPT
        value = json.loads(receipt.read_text())
        value["files"][envelope.name] = {"bytes": envelope.stat().st_size, "sha256": QA.sha256(envelope)}
        receipt.write_text(json.dumps(value))
        with self.assertRaisesRegex(ValueError, "Signing recovery command failed"):
            QA.validate(self.root)

    def test_unexpected_plaintext_and_escaping_symlink_block_collection(self):
        self.create()
        unexpected = self.directory / "extra-private.jks"
        unexpected.write_bytes(self.non_key_bytes)
        with self.assertRaisesRegex(ValueError, "unexpected files"):
            QA.validate(self.root)
        unexpected.unlink()
        envelope = self.directory / "qa-keystore.cms"
        original = envelope.read_bytes()
        envelope.unlink()
        target = self.base / "outside.cms"
        target.write_bytes(original)
        envelope.symlink_to(target)
        with self.assertRaisesRegex(ValueError, "path or file size"):
            QA.validate(self.root)

    def test_private_input_inside_product_and_nonstandard_password_policy_are_rejected(self):
        inside = self.root / "key.jks"
        inside.write_bytes(self.non_key_bytes)
        with self.assertRaisesRegex(ValueError, "outside product source"):
            QA.backup(self.root, inside, self.keytool, self.commit)
        with patch.dict(os.environ, {"GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD": "fixture-other-policy"}):
            with self.assertRaisesRegex(ValueError, "debug-password policy"):
                QA.backup(self.root, self.private, self.keytool, self.commit)
        self.assertFalse(self.directory.exists())

    def test_missing_files_or_changed_public_signer_pin_are_rejected(self):
        self.create()
        receipt = self.directory / QA.RECEIPT
        value = json.loads(receipt.read_text())
        value["qa_signer_sha256"] = "0" * 64
        receipt.write_text(json.dumps(value))
        with self.assertRaisesRegex(ValueError, "signer certificate differs"):
            QA.validate(self.root)
        (self.directory / "qa-signer-certificate.txt").unlink()
        with self.assertRaisesRegex(ValueError, "missing or unexpected"):
            QA.validate(self.root)

    def test_candidate_receipt_cannot_claim_a_different_signer_than_the_encrypted_backup(self):
        # Deliberately non-APK bytes: tests the provenance boundary, not signing.
        self.create()
        mobile = self.root / "artifacts/mobile"
        mobile.mkdir()
        apk = mobile / "IMPERATHEN-contract-fixture.apk"
        apk.write_bytes(b"not an APK; signing-receipt mismatch must be rejected")
        checksum = QA.sha256(apk)
        build = {"status": "verified_test_snapshot_apk", "source_commit": self.commit,
                 "apk": apk.name, "apk_sha256": checksum, "apk_size_bytes": apk.stat().st_size,
                 "signing_identity": {"status": "verified", "apk_sha256": checksum,
                                      "signer_certificates_sha256": ["0" * 64]},
                 "release_approved": False, "package": "at.heinz.imperathen.qa",
                 "update_compatible_with_installed_imperathen": False,
                 "test_snapshot_evidence_sha256": "b" * 64}
        apk.with_suffix(".build.json").write_text(json.dumps(build))
        apk.with_suffix(".validation.json").write_text('{"passed": true}\n')
        with self.assertRaisesRegex(ValueError, "signer differs from the preserved"):
            CS.CI.verify_candidate(self.root, {"product_source_commit": self.commit}, "playable-snapshot")

    def test_receipt_or_certificate_cannot_smuggle_additional_plaintext(self):
        self.create()
        receipt = self.directory / QA.RECEIPT
        value = json.loads(receipt.read_text())
        value["unexpected_private_value"] = "known synthetic marker"
        receipt.write_text(json.dumps(value))
        with self.assertRaisesRegex(ValueError, "identity or acceptance"):
            QA.validate(self.root)
        value.pop("unexpected_private_value")
        certificate = self.directory / "qa-signer-certificate.txt"
        certificate.write_bytes(certificate.read_bytes() + b"\nknown synthetic extra plaintext\n")
        value["files"][certificate.name] = {"bytes": certificate.stat().st_size, "sha256": QA.sha256(certificate)}
        receipt.write_text(json.dumps(value))
        with self.assertRaisesRegex(ValueError, "only one public PEM certificate"):
            QA.validate(self.root)


if __name__ == "__main__":
    unittest.main()
