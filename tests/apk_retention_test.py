"""Retention protocol regressions using files and a controlled concurrent transport.

All APK bytes and approval reports below are explicitly synthetic protocol
fixtures. They are neither real Android packages nor game/release approvals.
No test contacts GitHub or changes an actual release.
"""
from __future__ import annotations

from concurrent.futures import ThreadPoolExecutor
import copy
from datetime import datetime, timedelta, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import apk_retention as R

CERTIFICATE = "a" * 64


class SimulatedCrash(BaseException):
    """Abrupt client loss, outside normal error recovery."""


class Server:
    """Durable-for-client-restarts service state; unique names and IDs are atomic."""

    def __init__(self):
        self.lock = threading.RLock()
        self.releases = {}
        self.assets = {}
        self.payloads = {}
        self.next_asset = 1000
        self.events = []
        self.corrupt_downloads = {}
        self.upload_faults = {}
        self.delete_fault = None
        self.foreign_live_asset = None
        self.confirmation_barrier = None
        self.barrier_releases = set()
        self.denied_releases = set()

    def create_release(self, ident, marker_path=None, *, timestamp=None, draft=False):
        with self.lock:
            marker = json.loads(marker_path.read_bytes()) if marker_path else None
            source = marker["source_commit"] if marker else "b" * 40
            tree = marker["source_tree"] if marker else "c" * 40
            published = timestamp or (datetime(2026, 11, 30, tzinfo=timezone.utc) + timedelta(seconds=ident)).isoformat()
            self.releases[ident] = {
                "id": ident, "url": f"https://api.github.com/repos/{R.REPOSITORY}/releases/{ident}",
                "target_commitish": source, "tag_name": "retention-fixture-" + str(ident),
                "draft": draft, "published_at": None if draft else published,
                "_tree": tree,
            }
            if marker_path:
                for path in sorted(marker_path.parent.iterdir()):
                    if path.is_file():
                        self.put_asset(ident, path.name, path.read_bytes())

    def put_asset(self, release_id, name, data):
        with self.lock:
            if any(row["_release_id"] == release_id and row["name"] == name for row in self.assets.values()):
                raise R.TransportError("Asset name exists", status=422)
            ident = self.next_asset
            self.next_asset += 1
            row = {"id": ident, "name": name, "size": len(data), "state": "uploaded",
                   "digest": "sha256:" + hashlib.sha256(data).hexdigest(),
                   "url": f"https://api.github.com/repos/{R.REPOSITORY}/releases/assets/{ident}",
                   "_release_id": release_id}
            self.assets[ident], self.payloads[ident] = row, data
            return copy.deepcopy(row)

    def named(self, release_id, name):
        with self.lock:
            return next((copy.deepcopy(row) for row in self.assets.values()
                         if row["_release_id"] == release_id and row["name"] == name), None)

    def apk_ids(self):
        with self.lock:
            return {row["_release_id"]: row["id"] for row in self.assets.values() if row["name"].endswith(".apk")}

    def public_row(self, row):
        return copy.deepcopy({key: value for key, value in row.items() if not key.startswith("_")})


class Transport:
    repository = R.REPOSITORY

    def __init__(self, server):
        self.server = server

    def list_releases(self, page, per_page):
        with self.server.lock:
            self.server.events.append(("list_releases", page))
            rows = [self.server.public_row(row) for _, row in sorted(self.server.releases.items(), reverse=True)]
            return rows[(page - 1) * per_page:page * per_page]

    def get_release(self, release_id):
        with self.server.lock:
            if release_id in self.server.denied_releases:
                raise R.TransportError("Hidden or denied release", status=404)
            if release_id not in self.server.releases:
                raise R.TransportError("Missing release", status=404)
            return self.server.public_row(self.server.releases[release_id])

    def list_assets(self, release_id, page, per_page):
        self.get_release(release_id)
        with self.server.lock:
            self.server.events.append(("list_assets", release_id, page))
            rows = [self.server.public_row(row) for _, row in sorted(self.server.assets.items())
                    if row["_release_id"] == release_id]
            return rows[(page - 1) * per_page:page * per_page]

    def get_asset(self, asset_id):
        with self.server.lock:
            row = self.server.assets.get(asset_id)
            if row is None:
                raise R.TransportError("Missing asset", status=404)
            if self.server.foreign_live_asset == asset_id:
                result = self.server.public_row(row)
                result["id"] += 900000
                result["url"] = "https://api.github.com/repos/Other/project/releases/assets/" + str(result["id"])
                return result
            return self.server.public_row(row)

    def iter_asset(self, asset_id):
        with self.server.lock:
            self.server.events.append(("download", asset_id))
            if asset_id not in self.server.payloads:
                raise R.TransportError("Missing asset", status=404)
            data = self.server.corrupt_downloads.get(asset_id, self.server.payloads[asset_id])
        for start in range(0, len(data), 97):
            yield data[start:start + 97]

    def upload_asset(self, release_id, name, content):
        barrier = self.server.confirmation_barrier
        if name == R.CONFIRMATION_NAME and release_id in self.server.barrier_releases and barrier is not None:
            barrier.wait(timeout=15)
        row = self.server.put_asset(release_id, name, content)
        with self.server.lock:
            self.server.events.append(("upload", release_id, name, row["id"]))
            fault = self.server.upload_faults.pop((release_id, name), None)
        if fault == "crash":
            raise SimulatedCrash("Upload persisted before client stopped")
        if fault == "lost_ack":
            raise R.TransportError("Upload acknowledgement lost", status=502)
        return self.server.public_row(row)

    def delete_asset(self, asset_id):
        with self.server.lock:
            row = self.server.assets.get(asset_id)
            if row is None:
                raise R.TransportError("Already deleted", status=404)
            # This is a real safety assertion over every mutation by the module.
            if not row["name"].endswith(".apk"):
                raise AssertionError("Attempt to delete protected non-APK asset")
            fault = self.server.delete_fault
            self.server.delete_fault = None
            if fault == "forbidden":
                raise R.TransportError("Permission denied", status=403)
            if fault == "opaque_404":
                raise R.TransportError("Opaque permission response", status=404)
            if fault == "crash_before":
                raise SimulatedCrash("Client stopped before DELETE")
            self.server.events.append(("delete", asset_id, row["name"], row["_release_id"]))
            del self.server.assets[asset_id]
            del self.server.payloads[asset_id]
            if fault == "crash_after":
                raise SimulatedCrash("DELETE persisted before client stopped")

    def resolve_tag(self, tag):
        with self.server.lock:
            for row in self.server.releases.values():
                if row["tag_name"] == tag:
                    return {"commit": row["target_commitish"], "tree": row["_tree"]}
        raise R.TransportError("Missing tag", status=404)


class RetentionTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="imperathen-retention-protocol-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.server = Server()
        self.markers = {}

    def fixture(self, ident, *, certificate=CERTIFICATE):
        folder = self.root / str(ident)
        folder.mkdir()
        source, tree = f"{ident:040x}", f"{ident + 500:040x}"
        apk_name = "IMPERATHEN-fixture-" + str(ident) + "-arm64.apk"
        data = b"SYNTHETIC PROTOCOL BYTES, NOT AN ANDROID APK\n" + str(ident).encode() + bytes(range(256)) * 8
        (folder / apk_name).write_bytes(data)
        checksum = hashlib.sha256(data).hexdigest()
        build = {
            "source_commit": source, "apk": apk_name, "apk_sha256": checksum, "apk_size_bytes": len(data),
            "abi": "arm64-v8a", "package": R.PACKAGE, "status": "verified_debug_apk",
            "signing_identity": {"schema_version": 1, "status": "verified", "apk_sha256": checksum,
                "signer_certificates_sha256": [certificate], "expected_certificate_sha256": certificate,
                "comparison": "matched_expected_certificate"},
        }
        validation = {
            "passed": True, "overall_status": "pass", "apk": {"sha256": checksum, "size_bytes": len(data)},
            "manifest": {"package": R.PACKAGE, "version_code": str(ident), "version_name": "fixture-" + str(ident)},
            "checks": [{"id": name, "status": "pass", "required": True}
                       for name in ["apk_file", "package_identity", "signature_verification", "apk_unchanged"]],
        }
        engine = {"source_commit": source, "passed": True, "checks": [{"check": "synthetic_engine_contract", "passed": True}]}
        runtime = {"source_commit": source, "test_harness_commit": source, "status": "passed", "errors": [],
                   "checks": [{"name": "synthetic_runtime_contract", "passed": True}],
                   "arm64_package": {"sha256": checksum, "name": apk_name}}
        dual = {"schema": "synthetic-protocol-evidence/v1", "source_commit": source, "source_tree": tree,
                "note": "Not a real provider run or game approval"}
        reports = {"build": build, "apk_validation": validation, "engine": engine, "runtime": runtime, "dual_platform": dual}
        names = {}
        for role, value in reports.items():
            names[role] = role + ".json"
            (folder / names[role]).write_bytes(R.json_bytes(value))
        args = {"source_commit": source, "source_tree": tree, "apk_name": apk_name,
                "expected_signer_sha256": certificate, "approval_files": names}
        return folder, args

    def add(self, ident, *, certificate=CERTIFICATE, timestamp=None, draft=False):
        folder, args = self.fixture(ident, certificate=certificate)
        marker = R.prepare_marker(folder, **args)
        self.markers[ident] = marker
        self.server.create_release(ident, marker, timestamp=timestamp, draft=draft)
        return marker

    def finish(self, ident):
        return R.finalize_publication(Transport(self.server), release_id=ident, expected_marker=self.markers[ident])

    def seed(self, count=5):
        for ident in range(1, count + 1):
            self.add(ident)
            self.assertTrue(self.finish(ident)["complete"])

    def active(self):
        inventory = R.inspect_inventory(Transport(self.server))
        return sorted(row["release_id"] for row in inventory["versions"] if row["active"])

    def deleted(self):
        return [event for event in self.server.events if event[0] == "delete"]

    def test_fifo_one_to_seven_and_protected_assets(self):
        for ident in range(1, 8):
            self.add(ident)
            for name in ["original.glb", "project.godot", "signing-backup.keystore.enc", "save.json"]:
                self.server.put_asset(ident, name, b"PROTECTED SYNTHETIC SENTINEL")
            result = self.finish(ident)
            self.assertTrue(result["complete"])
            self.assertEqual(self.active(), list(range(max(1, ident - 4), ident + 1)))
        self.assertEqual([event[3] for event in self.deleted()], [1, 2])
        for ident in range(1, 8):
            for name in ["original.glb", "project.godot", "signing-backup.keystore.enc", "save.json",
                         "build.json", "engine.json", R.MARKER_NAME, R.CONFIRMATION_NAME]:
                self.assertIsNotNone(self.server.named(ident, name))
        self.assertEqual(len(self.server.releases), 7)

    def test_idempotent_preparation_and_successful_retry(self):
        folder, args = self.fixture(1)
        first = R.prepare_marker(folder, **args)
        data = first.read_bytes()
        self.assertEqual(R.prepare_marker(folder, **args).read_bytes(), data)
        self.markers[1] = first
        self.server.create_release(1, first)
        self.finish(1)
        confirmation_id = self.server.named(1, R.CONFIRMATION_NAME)["id"]
        self.finish(1)
        self.assertEqual(self.server.named(1, R.CONFIRMATION_NAME)["id"], confirmation_id)
        self.assertEqual(self.active(), [1])

    def test_boolean_and_failed_build_cannot_prepare_marker(self):
        folder, args = self.fixture(1)
        with self.assertRaises(R.RetentionError):
            R.prepare_marker(folder, **{**args, "approval_files": True})
        build_path = folder / "build.json"
        build = json.loads(build_path.read_bytes())
        build["status"] = "unreleased_qa_snapshot"
        build_path.write_bytes(R.json_bytes(build))
        with self.assertRaises(R.RetentionError):
            R.prepare_marker(folder, **args)
        self.assertFalse((folder / R.MARKER_NAME).exists())

    def test_unpinned_signature_and_source_mismatch_are_rejected(self):
        for ident, mutation in [(1, "signature"), (2, "source")]:
            folder, args = self.fixture(ident)
            build_path = folder / "build.json"
            build = json.loads(build_path.read_bytes())
            if mutation == "signature":
                build["signing_identity"]["expected_certificate_sha256"] = None
                build["signing_identity"]["comparison"] = "not_checked"
            else:
                build["source_commit"] = "f" * 40
            build_path.write_bytes(R.json_bytes(build))
            with self.assertRaises(R.RetentionError):
                R.prepare_marker(folder, **args)

    def test_matching_api_digest_never_replaces_full_download(self):
        self.seed()
        self.add(6)
        asset = self.server.named(6, json.loads(self.markers[6].read_bytes())["apk"]["name"])
        self.server.corrupt_downloads[asset["id"]] = b"x" * asset["size"]
        with self.assertRaisesRegex(R.RetentionError, "download readback"):
            self.finish(6)
        self.assertIn(("download", asset["id"]), self.server.events)
        self.assertIsNone(self.server.named(6, R.CONFIRMATION_NAME))
        self.assertEqual(self.active(), [1, 2, 3, 4, 5])
        self.assertEqual(self.deleted(), [])

    def test_truncated_readback_cannot_displace_a_version(self):
        self.seed()
        self.add(6)
        asset = self.server.named(6, json.loads(self.markers[6].read_bytes())["apk"]["name"])
        self.server.corrupt_downloads[asset["id"]] = self.server.payloads[asset["id"]][:-1]
        with self.assertRaisesRegex(R.RetentionError, "truncated"):
            self.finish(6)
        self.assertEqual(self.deleted(), [])

    def test_remote_evidence_readback_is_bound(self):
        self.seed()
        self.add(6)
        asset = self.server.named(6, "dual_platform.json")
        self.server.corrupt_downloads[asset["id"]] = b" " * asset["size"]
        with self.assertRaises(R.RetentionError):
            self.finish(6)
        self.assertEqual(self.deleted(), [])

    def test_lost_confirmation_ack_is_recovered_by_immutable_name(self):
        self.seed()
        self.add(6)
        self.server.upload_faults[(6, R.CONFIRMATION_NAME)] = "lost_ack"
        result = self.finish(6)
        self.assertTrue(result["complete"])
        uploads = [event for event in self.server.events if event[:3] == ("upload", 6, R.CONFIRMATION_NAME)]
        self.assertEqual(len(uploads), 1)
        self.assertEqual(self.active(), [2, 3, 4, 5, 6])

    def test_crash_after_confirmation_resumes_without_duplicate(self):
        self.seed()
        self.add(6)
        self.server.upload_faults[(6, R.CONFIRMATION_NAME)] = "crash"
        with self.assertRaises(SimulatedCrash):
            self.finish(6)
        confirmation_id = self.server.named(6, R.CONFIRMATION_NAME)["id"]
        self.assertEqual(self.deleted(), [])
        self.assertTrue(self.finish(6)["complete"])
        self.assertEqual(self.server.named(6, R.CONFIRMATION_NAME)["id"], confirmation_id)
        self.assertEqual(self.active(), [2, 3, 4, 5, 6])

    def test_crash_before_delete_retains_and_reuses_prune_intent(self):
        self.seed()
        self.add(6)
        self.server.delete_fault = "crash_before"
        with self.assertRaises(SimulatedCrash):
            self.finish(6)
        intent_id = self.server.named(1, R.PRUNE_NAME)["id"]
        self.assertEqual(len(self.server.apk_ids()), 6)
        self.assertTrue(self.finish(6)["complete"])
        self.assertEqual(self.server.named(1, R.PRUNE_NAME)["id"], intent_id)
        self.assertEqual(self.active(), [2, 3, 4, 5, 6])

    def test_crash_after_delete_is_not_confused_with_unexplained_loss(self):
        self.seed()
        self.add(6)
        self.server.delete_fault = "crash_after"
        with self.assertRaises(SimulatedCrash):
            self.finish(6)
        self.assertNotIn(1, self.server.apk_ids())
        self.assertTrue(self.finish(6)["complete"])
        self.assertEqual(len(self.deleted()), 1)

    def test_forbidden_cleanup_is_honestly_blocked_then_resumable(self):
        self.seed()
        self.add(6)
        self.server.delete_fault = "forbidden"
        with self.assertRaises(R.RetentionError) as failure:
            self.finish(6)
        self.assertFalse(failure.exception.report["complete"])
        self.assertTrue(failure.exception.report["download_verified"])
        self.assertEqual(failure.exception.report["status"], "blocked")
        self.assertEqual(len(self.server.apk_ids()), 6)
        self.assertTrue(self.finish(6)["complete"])

    def test_opaque_delete_404_is_not_confirmed_absence(self):
        self.seed()
        self.add(6)
        self.server.delete_fault = "opaque_404"
        with self.assertRaisesRegex(R.RetentionError, "deletion was not confirmed"):
            self.finish(6)
        self.assertEqual(len(self.server.apk_ids()), 6)
        self.assertEqual(self.deleted(), [])

    def test_missing_confirmed_apk_without_intent_blocks(self):
        self.seed()
        asset_id = self.server.apk_ids()[1]
        del self.server.assets[asset_id]
        del self.server.payloads[asset_id]
        self.add(6)
        with self.assertRaisesRegex(R.RetentionError, "without a prune intent"):
            self.finish(6)
        self.assertEqual(self.deleted(), [])

    def test_retired_retry_never_resurrects_or_redownloads(self):
        self.seed(7)
        before = dict(self.server.apk_ids())
        event_index = len(self.server.events)
        result = self.finish(1)
        self.assertTrue(result["complete"])
        self.assertIn(1, result["managed_retired_release_ids"])
        self.assertFalse(result["download_verified"])
        self.assertEqual(self.server.apk_ids(), before)
        later = self.server.events[event_index:]
        self.assertFalse(any(event[0] in {"upload", "delete"} for event in later))
        self.assertEqual(self.active(), [3, 4, 5, 6, 7])

    def test_full_release_and_asset_pagination_preserves_legacy(self):
        for ident in range(100, 207):
            self.server.create_release(ident)
            self.server.put_asset(ident, "unverified-legacy.apk", b"UNVERIFIED LEGACY")
        self.add(1)
        for index in range(125):
            self.server.put_asset(1, f"historical-proof-{index:03d}.json", b"{}")
        self.finish(1)
        for ident in range(2, 8):
            self.add(ident)
            self.finish(ident)
        self.assertEqual(self.active(), [3, 4, 5, 6, 7])
        self.assertIn(("list_releases", 2), self.server.events)
        self.assertIn(("list_assets", 1, 2), self.server.events)
        self.assertTrue(all(self.server.named(ident, "unverified-legacy.apk") is not None for ident in range(100, 207)))
        self.assertEqual([event[3] for event in self.deleted()], [1, 2])

    def test_server_timestamp_then_id_defines_fifo(self):
        same = "2026-11-30T00:00:01Z"
        for ident in [20, 10, 30, 40, 50, 60]:
            self.add(ident, timestamp=same)
            self.finish(ident)
        self.assertEqual([event[3] for event in self.deleted()], [10])
        self.assertEqual(self.active(), [20, 30, 40, 50, 60])

    def test_multiple_managed_signing_cohorts_block_globally(self):
        self.seed()
        self.add(6, certificate="d" * 64)
        with self.assertRaisesRegex(R.RetentionError, "Multiple managed signing cohorts"):
            self.finish(6)
        self.assertEqual(self.deleted(), [])
        self.assertIsNone(self.server.named(6, R.CONFIRMATION_NAME))

    def test_foreign_cohort_arriving_after_prune_intent_blocks_delete(self):
        self.seed()
        self.add(6)
        owner = self

        class InterleavedTransport(Transport):
            def upload_asset(self, release_id, name, content):
                result = super().upload_asset(release_id, name, content)
                if name == R.PRUNE_NAME and release_id == 1:
                    owner.add(7, certificate="d" * 64)
                    owner.server.events.append(("foreign_cohort_created", 7))
                return result

        with self.assertRaisesRegex(R.RetentionError, "Multiple managed signing cohorts"):
            R.finalize_publication(InterleavedTransport(self.server), release_id=6,
                                   expected_marker=self.markers[6])
        self.assertIn(("foreign_cohort_created", 7), self.server.events)
        self.assertEqual(self.deleted(), [])
        self.assertIsNotNone(self.server.named(1, R.PRUNE_NAME))
        self.assertEqual(sorted(self.server.apk_ids()), [1, 2, 3, 4, 5, 6, 7])

    def test_foreign_live_asset_id_is_never_deleted(self):
        self.seed()
        self.add(6)
        self.server.foreign_live_asset = self.server.apk_ids()[1]
        with self.assertRaisesRegex(R.RetentionError, "Live APK ID"):
            self.finish(6)
        self.assertEqual(self.deleted(), [])
        self.assertEqual(len(self.server.apk_ids()), 6)

    def test_foreign_transport_and_changed_tag_are_rejected(self):
        self.add(1)
        transport = Transport(self.server)
        transport.repository = "Other/project"
        with self.assertRaisesRegex(R.RetentionError, "another repository"):
            R.finalize_publication(transport, release_id=1, expected_marker=self.markers[1])
        self.server.releases[1]["_tree"] = "f" * 40
        with self.assertRaisesRegex(R.RetentionError, "tag commit/tree"):
            self.finish(1)
        self.assertEqual(self.deleted(), [])

    def test_extra_apk_and_foreign_prune_intent_are_rejected(self):
        self.add(1)
        self.server.put_asset(1, "foreign.apk", b"FOREIGN UNMANAGED PACKAGE")
        with self.assertRaisesRegex(R.RetentionError, "more than one APK"):
            self.finish(1)
        self.assertEqual(self.deleted(), [])

    def test_prune_intent_cannot_authorize_another_asset(self):
        self.seed()
        marker = json.loads(self.markers[1].read_bytes())
        marker_asset = self.server.named(1, R.MARKER_NAME)
        confirmation = self.server.named(1, R.CONFIRMATION_NAME)
        protected = self.server.put_asset(1, "signing-backup.enc", b"PROTECTED")
        bad_intent = {
            "schema": R.PRUNE_SCHEMA, "repository": R.REPOSITORY, "release_id": 1,
            "marker_sha256": marker_asset["digest"][7:], "apk_asset_id": protected["id"],
            "confirmation_asset_id": confirmation["id"], "keep_successful_versions": 5,
        }
        self.server.put_asset(1, R.PRUNE_NAME, R.json_bytes(bad_intent))
        self.add(6)
        with self.assertRaisesRegex(R.RetentionError, "Prune intent"):
            self.finish(6)
        self.assertIsNotNone(self.server.named(1, "signing-backup.enc"))
        self.assertEqual(self.deleted(), [])

    def test_symlink_and_path_traversal_inputs_are_rejected(self):
        folder, args = self.fixture(1)
        build = folder / "build.json"
        target = folder / "saved-build.json"
        build.rename(target)
        build.symlink_to(target)
        with self.assertRaisesRegex(R.RetentionError, "Symlink"):
            R.prepare_marker(folder, **args)
        with self.assertRaisesRegex(R.RetentionError, "Unsafe"):
            R.prepare_marker(folder, **{**args, "apk_name": "../outside.apk"})
        self.assertFalse((folder / R.MARKER_NAME).exists())

    @unittest.skipUnless(hasattr(os, "mkfifo"), "FIFO file type requires POSIX")
    def test_fifo_input_is_rejected_without_waiting_for_writer(self):
        folder, args = self.fixture(1)
        build = folder / "build.json"
        build.unlink()
        os.mkfifo(build)
        child = """
import json
from pathlib import Path
import sys
sys.path.insert(0, sys.argv[1])
import apk_retention as R
try:
    R.prepare_marker(Path(sys.argv[2]), **json.loads(sys.argv[3]))
except R.RetentionError as exc:
    print(str(exc))
    sys.exit(0 if 'not a regular file' in str(exc) else 3)
sys.exit(4)
"""
        try:
            result = subprocess.run(
                [sys.executable, "-c", child, str(Path(R.__file__).resolve().parent),
                 str(folder), json.dumps(args)],
                capture_output=True, text=True, timeout=2, check=False,
            )
        except subprocess.TimeoutExpired:
            self.fail("FIFO input blocked instead of being rejected as a non-regular file")
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertIn("not a regular file", result.stdout)
        self.assertFalse((folder / R.MARKER_NAME).exists())

    def test_parallel_confirmation_of_same_release_is_idempotent(self):
        self.seed()
        self.add(6)
        self.server.confirmation_barrier = threading.Barrier(2)
        self.server.barrier_releases = {6}
        with ThreadPoolExecutor(max_workers=2) as pool:
            jobs = [pool.submit(self.finish, 6) for _ in range(2)]
            outcomes = []
            for job in jobs:
                try:
                    outcomes.append(job.result(timeout=30))
                except R.RetentionError as exc:
                    self.assertFalse(exc.report["complete"])
        self.server.confirmation_barrier = None
        self.assertTrue(self.finish(6)["complete"])
        uploads = [event for event in self.server.events if event[:3] == ("upload", 6, R.CONFIRMATION_NAME)]
        self.assertEqual(len(uploads), 1)
        self.assertEqual(self.active(), [2, 3, 4, 5, 6])
        self.assertEqual([event[3] for event in self.deleted()], [1])

    def test_two_parallel_candidates_converge_without_foreign_deletes(self):
        self.seed()
        self.add(6)
        self.add(7)
        self.server.confirmation_barrier = threading.Barrier(2)
        self.server.barrier_releases = {6, 7}
        with ThreadPoolExecutor(max_workers=2) as pool:
            jobs = [pool.submit(self.finish, ident) for ident in (6, 7)]
            for job in jobs:
                try:
                    result = job.result(timeout=30)
                    self.assertTrue(result["complete"])
                except R.RetentionError as exc:
                    # A changing complete inventory may explicitly block one
                    # client. Its next attempt must safely finish, never claim PASS.
                    self.assertFalse(exc.report["complete"])
        self.server.confirmation_barrier = None
        self.assertTrue(self.finish(7)["complete"])
        self.assertEqual(self.active(), [3, 4, 5, 6, 7])
        self.assertEqual(sorted(event[3] for event in self.deleted()), [1, 2])

    def test_changed_local_marker_never_matches_existing_publication(self):
        self.add(1)
        data = json.loads(self.markers[1].read_bytes())
        data["apk"]["version_name"] = "different"
        self.markers[1].write_bytes(R.json_bytes(data))
        with self.assertRaisesRegex(R.RetentionError, "exact marker"):
            self.finish(1)
        self.assertIsNone(self.server.named(1, R.CONFIRMATION_NAME))

    def test_retention_policy_cannot_silently_reduce_keep_count(self):
        self.add(1)
        policy = {**R.DEFAULT_POLICY, "keep_successful_versions": 1}
        with self.assertRaisesRegex(R.RetentionError, "Unsupported retention policy"):
            R.finalize_publication(Transport(self.server), release_id=1,
                                   expected_marker=self.markers[1], policy=policy)
        self.assertEqual(self.deleted(), [])


if __name__ == "__main__":
    unittest.main()
