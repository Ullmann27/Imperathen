"""Publication/retention integration tests; all APK bytes here are synthetic.

These tests do not publish, sign, build, or approve any real game package.
"""
from __future__ import annotations

import copy
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
SPEC = importlib.util.spec_from_file_location("retention_publisher", ROOT / "tools/publish_village_download.py")
PUBLISHER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PUBLISHER)
RETENTION = PUBLISHER.apk_retention


def fixture(public: Path) -> tuple[str, dict, dict]:
    source, tree, certificate = "a" * 40, "b" * 40, "c" * 64
    prefix = "IMPERATHEN-" + source[:8]
    apk = public / (prefix + "-arm64.apk")
    apk.write_bytes(b"SYNTHETIC BYTES FOR OFFLINE PUBLICATION TEST ONLY")
    sha, size = PUBLISHER.digest(apk), apk.stat().st_size
    proof = {"apk": apk.name, "sha256": sha, "size_bytes": size}
    reports = {
        "-Buildnachweis.json": {
            "source_commit": source, "apk": apk.name, "apk_sha256": sha,
            "apk_size_bytes": size, "package": RETENTION.PACKAGE, "abi": "arm64-v8a",
            "status": "verified_release_apk",
            "signing_identity": {
                "schema_version": 1, "status": "verified", "apk_sha256": sha,
                "signer_certificates_sha256": [certificate],
                "expected_certificate_sha256": certificate,
                "comparison": "matched_expected_certificate",
            },
        },
        "-APK-Pruefung.json": {
            "passed": True, "overall_status": "pass", "apk": {"sha256": sha, "size_bytes": size},
            "manifest": {"package": RETENTION.PACKAGE, "version_code": "999", "version_name": "fixture"},
            "checks": [{"id": name, "required": True, "status": "pass"} for name in
                       ("apk_file", "package_identity", "signature_verification", "apk_unchanged")],
        },
        "-Godot-Pruefungen.json": {
            "source_commit": source, "passed": True, "checks": [{"passed": True}],
        },
        "-Emulatorpruefung.json": {
            "source_commit": source, "test_harness_commit": source, "status": "passed",
            "errors": [], "checks": [{"passed": True}],
            "arm64_package": {"sha256": sha, "name": apk.name},
        },
    }
    for suffix, report in reports.items():
        (public / (prefix + suffix)).write_text(json.dumps(report), encoding="utf-8")
    acceptance = {
        "schema": "game.dual-ci-acceptance/v1", "status": "passed",
        "provider_status_verified": True, "verified_at": "2026-11-30T09:00:00Z",
        "source": {"repository": RETENTION.REPOSITORY, "commit": source, "tree": tree},
        "artifacts": [{"kind": "apk", "source_commit": source, "sha256": sha, "bytes": size,
                       "signing_certificate_sha256": certificate}],
        "github_artifacts": [],
    }
    return source, proof, acceptance


class AcceptanceBindingTest(unittest.TestCase):
    def setUp(self):
        self.work = tempfile.TemporaryDirectory(prefix="apk-retention-publication-test-")
        self.addCleanup(self.work.cleanup)
        self.public = Path(self.work.name)
        self.source, self.proof, self.acceptance = fixture(self.public)

    def prepare(self, acceptance=None):
        return PUBLISHER.prepare_apk_retention(
            self.public, self.source, self.proof,
            self.acceptance if acceptance is None else acceptance)

    def test_exact_acceptance_reports_and_marker_are_hash_bound(self):
        marker_path = self.prepare()
        marker = json.loads(marker_path.read_text())
        binding = self.public / marker["approval_files"]["dual_platform"]["name"]
        acceptance = json.loads(binding.read_text())
        self.assertNotIn("verified_at", acceptance)
        self.assertEqual(acceptance["source"], self.acceptance["source"])
        self.assertEqual(marker["source_tree"], self.acceptance["source"]["tree"])
        self.assertEqual(marker["apk"]["sha256"], self.proof["sha256"])
        for descriptor in marker["approval_files"].values():
            path = self.public / descriptor["name"]
            self.assertEqual(PUBLISHER.digest(path), descriptor["sha256"])
            self.assertEqual(path.stat().st_size, descriptor["bytes"])
        sums = self.public / ("IMPERATHEN-" + self.source[:8] + "-SHA256SUMS.txt")
        indexed = dict(line.split("  ", 1)[::-1] for line in sums.read_text().splitlines())
        self.assertEqual(indexed[marker_path.name], PUBLISHER.digest(marker_path))
        self.assertEqual(indexed[binding.name], PUBLISHER.digest(binding))
        self.assertNotIn(sums.name, indexed)

    def test_fresh_verification_timestamp_does_not_break_retry(self):
        marker = self.prepare()
        original = {path.name: path.read_bytes() for path in self.public.iterdir()}
        again = copy.deepcopy(self.acceptance)
        again["verified_at"] = "2026-11-30T10:00:00Z"
        self.assertEqual(self.prepare(again), marker)
        self.assertEqual({path.name: path.read_bytes() for path in self.public.iterdir()}, original)

    def test_failed_or_unverified_acceptance_cannot_create_marker(self):
        for mutation in ({"status": "failed"}, {"provider_status_verified": False}, {"schema": "fake/v1"}):
            with self.subTest(mutation=mutation):
                acceptance = {**self.acceptance, **mutation}
                with self.assertRaises(RuntimeError):
                    self.prepare(acceptance)
                self.assertFalse((self.public / RETENTION.MARKER_NAME).exists())

    def test_wrong_source_or_signer_is_rejected(self):
        changes = []
        other_source = copy.deepcopy(self.acceptance)
        other_source["source"]["commit"] = "d" * 40
        changes.append(other_source)
        other_signer = copy.deepcopy(self.acceptance)
        other_signer["artifacts"][0]["signing_certificate_sha256"] = "e" * 64
        changes.append(other_signer)
        ambiguous = copy.deepcopy(self.acceptance)
        ambiguous["github_artifacts"] = [{**ambiguous["artifacts"][0], "signing_certificate_sha256": "e" * 64}]
        changes.append(ambiguous)
        for acceptance in changes:
            with self.subTest(acceptance=acceptance):
                with self.assertRaises(RuntimeError):
                    self.prepare(acceptance)
                self.assertFalse((self.public / RETENTION.MARKER_NAME).exists())

    def test_changed_bound_report_is_not_silently_replaced(self):
        marker = self.prepare()
        old_marker = marker.read_bytes()
        report = self.public / ("IMPERATHEN-" + self.source[:8] + "-Godot-Pruefungen.json")
        altered = json.loads(report.read_text())
        altered["diagnostic"] = "a changed report is a different immutable input"
        report.write_text(json.dumps(altered), encoding="utf-8")
        with self.assertRaisesRegex(RuntimeError, "marker differs"):
            self.prepare()
        self.assertEqual(marker.read_bytes(), old_marker)

    def test_symlink_input_is_rejected_before_checksum_read(self):
        with tempfile.TemporaryDirectory(prefix="outside-publication-") as outside:
            target = Path(outside) / "outside.txt"
            target.write_text("Must not be read into the public checksum inventory")
            (self.public / "extra.txt").symlink_to(target)
            with self.assertRaisesRegex(RuntimeError, "symlinks"):
                self.prepare()
            self.assertFalse((self.public / RETENTION.MARKER_NAME).exists())


class PublicationOrderTest(unittest.TestCase):
    def setUp(self):
        self.work = tempfile.TemporaryDirectory(prefix="apk-retention-order-test-")
        self.addCleanup(self.work.cleanup)
        self.temporary = Path(self.work.name)
        self.public = self.temporary / "public"
        self.public.mkdir()
        self.source, self.proof, self.acceptance = fixture(self.public)
        self.marker = PUBLISHER.prepare_apk_retention(self.public, self.source, self.proof, self.acceptance)
        self.tag = "village-2026-11-23-" + self.source[:8]
        self.release = {
            "id": 123, "tag_name": self.tag, "target_commitish": self.source,
            "prerelease": True, "draft": True, "assets": [],
        }
        self.events = []

    def api(self, path, **kwargs):
        self.assertEqual(path, "releases/123")
        self.events.append("read-draft-" + str(self.release["draft"]))
        return copy.deepcopy(self.release)

    def gh(self, *args, **kwargs):
        if args[:2] == ("release", "upload"):
            self.events.append("upload")
            for filename in args[5:]:
                path = Path(filename)
                self.release["assets"].append({
                    "name": path.name, "state": "uploaded", "size": path.stat().st_size,
                    "digest": "sha256:" + PUBLISHER.digest(path),
                })
            return ""
        if args[:2] == ("api", "repos/" + PUBLISHER.REPO + "/releases/123"):
            self.assertEqual(args[2:4], ("--method", "PATCH"))
            self.assertFalse(json.loads(Path(args[-1]).read_text())["draft"])
            self.events.append("publish")
            self.release["draft"] = False
            return json.dumps(self.release)
        self.fail("Unexpected GitHub mutation: " + repr(args))

    def publish(self):
        return PUBLISHER.publish(self.public, self.temporary, self.source, "456", self.proof)

    def test_retention_runs_only_after_release_is_published_and_read_back(self):
        def finish(*args, **kwargs):
            self.assertFalse(self.release["draft"])
            self.assertEqual(self.events[-1], "read-draft-False")
            self.assertEqual(kwargs["expected_marker"], self.marker)
            self.assertEqual(kwargs["policy"]["keep_successful_versions"], 5)
            self.events.append("readback-and-rotation")
            return {"complete": True, "download_verified": True, "retained_release_ids": [123]}

        with mock.patch.object(PUBLISHER, "require_dual_platform_release", return_value=self.acceptance), \
                mock.patch.object(PUBLISHER, "find_release", return_value=self.release), \
                mock.patch.object(PUBLISHER, "gh", side_effect=self.gh), \
                mock.patch.object(PUBLISHER, "api", side_effect=self.api), \
                mock.patch.object(RETENTION, "GhReleaseTransport"), \
                mock.patch.object(RETENTION, "finalize_publication", side_effect=finish) as finalizer:
            result = self.publish()
        self.assertEqual(result, "https://github.com/" + PUBLISHER.REPO + "/releases/tag/" + self.tag)
        self.assertLess(self.events.index("upload"), self.events.index("publish"))
        self.assertEqual(self.events[-1], "readback-and-rotation")
        finalizer.assert_called_once()

    def test_failed_remote_readback_cannot_return_publication_success(self):
        with mock.patch.object(PUBLISHER, "require_dual_platform_release", return_value=self.acceptance), \
                mock.patch.object(PUBLISHER, "find_release", return_value=self.release), \
                mock.patch.object(PUBLISHER, "gh", side_effect=self.gh), \
                mock.patch.object(PUBLISHER, "api", side_effect=self.api), \
                mock.patch.object(RETENTION, "GhReleaseTransport"), \
                mock.patch.object(RETENTION, "finalize_publication",
                                  side_effect=RETENTION.RetentionError("Complete APK download readback failed")):
            with self.assertRaisesRegex(RETENTION.RetentionError, "readback failed"):
                self.publish()
        self.assertFalse(self.release["draft"])

    def test_concurrently_retired_version_cannot_be_reported_as_a_download(self):
        with mock.patch.object(PUBLISHER, "require_dual_platform_release", return_value=self.acceptance), \
                mock.patch.object(PUBLISHER, "find_release", return_value=self.release), \
                mock.patch.object(PUBLISHER, "gh", side_effect=self.gh), \
                mock.patch.object(PUBLISHER, "api", side_effect=self.api), \
                mock.patch.object(RETENTION, "GhReleaseTransport"), \
                mock.patch.object(RETENTION, "finalize_publication", return_value={
                    "complete": True, "download_verified": True,
                    "retained_release_ids": [124, 125, 126, 127, 128]}):
            with self.assertRaisesRegex(RuntimeError, "retired during publication"):
                self.publish()

    def test_provider_gate_failure_precedes_all_retention_or_network_operations(self):
        with mock.patch.object(PUBLISHER, "require_dual_platform_release", side_effect=RuntimeError("provider gate")), \
                mock.patch.object(PUBLISHER, "prepare_apk_retention") as prepare, \
                mock.patch.object(PUBLISHER, "find_release") as find, \
                mock.patch.object(PUBLISHER, "gh") as gh, \
                mock.patch.object(RETENTION, "finalize_publication") as finalizer:
            with self.assertRaisesRegex(RuntimeError, "provider gate"):
                self.publish()
        for operation in (prepare, find, gh, finalizer):
            operation.assert_not_called()

    def test_bad_marker_stops_before_release_lookup_or_upload(self):
        with mock.patch.object(PUBLISHER, "require_dual_platform_release", return_value=self.acceptance), \
                mock.patch.object(PUBLISHER, "prepare_apk_retention", side_effect=RuntimeError("bad marker")), \
                mock.patch.object(PUBLISHER, "find_release") as find, \
                mock.patch.object(PUBLISHER, "gh") as gh:
            with self.assertRaisesRegex(RuntimeError, "bad marker"):
                self.publish()
        find.assert_not_called()
        gh.assert_not_called()

    def test_retired_release_is_never_resurrected_by_missing_apk_upload(self):
        self.release["draft"] = False
        self.release["assets"] = [{"name": RETENTION.PRUNE_NAME, "state": "uploaded"}]
        with mock.patch.object(PUBLISHER, "require_dual_platform_release", return_value=self.acceptance), \
                mock.patch.object(PUBLISHER, "find_release", return_value=self.release), \
                mock.patch.object(PUBLISHER, "gh") as gh, \
                mock.patch.object(RETENTION, "finalize_publication") as finalizer:
            with self.assertRaisesRegex(RuntimeError, "retired"):
                self.publish()
        gh.assert_not_called()
        finalizer.assert_not_called()

    def test_confirmation_receipt_is_preserved_on_retry(self):
        self.release["assets"].append({"name": RETENTION.CONFIRMATION_NAME, "state": "uploaded"})
        with mock.patch.object(PUBLISHER, "require_dual_platform_release", return_value=self.acceptance), \
                mock.patch.object(PUBLISHER, "find_release", return_value=self.release), \
                mock.patch.object(PUBLISHER, "gh", side_effect=self.gh), \
                mock.patch.object(PUBLISHER, "api", side_effect=self.api), \
                mock.patch.object(RETENTION, "GhReleaseTransport"), \
                mock.patch.object(RETENTION, "finalize_publication", return_value={"complete": True, "download_verified": True, "retained_release_ids": [123]}) as finalizer:
            self.publish()
        self.assertEqual(sum(row["name"] == RETENTION.CONFIRMATION_NAME for row in self.release["assets"]), 1)
        finalizer.assert_called_once()


if __name__ == "__main__":
    unittest.main()
