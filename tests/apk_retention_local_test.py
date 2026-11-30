#!/usr/bin/env python3
"""Real local retention and crash tests with explicitly synthetic delivery/signing fixtures.

These tests do not manufacture a product APK acceptance: APK/signature/Library
receipts are test doubles. Files, full byte reads, locking, atomic ledger writes,
renames, unlink operations and child-process deaths are real.
"""
from __future__ import annotations

from copy import deepcopy
import hashlib
import importlib.util
import io
import json
import multiprocessing
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("apk_retention_local_store", ROOT / "tools/ci/apk_retention.py")
r = importlib.util.module_from_spec(spec)
spec.loader.exec_module(r)
CERTIFICATE = "a" * 64
CRASH_CODE = 91


def save(path, data):
    path.write_bytes(r.encoded(data))


class Inputs:
    def __init__(self, root, number, *, day=30):
        self.directory = root / ("input-" + str(number))
        self.directory.mkdir()
        self.apk = self.directory / ("IMPERATHEN-test-" + str(number) + ".apk")
        self.data = ("SYNTHETIC RETENTION TEST BYTES; NOT AN APK; " + str(number)).encode() * 25
        self.apk.write_bytes(self.data)
        self.sha = r.digest(self.data)
        self.returned = self.directory / "actual-returned-copy.apk"
        self.returned.write_bytes(self.data)
        self.validation_path = self.apk.with_suffix(".validation.json")
        self.build_path = self.apk.with_suffix(".build.json")
        self.attestation_path = self.directory / "connector-readback.json"
        self.signing = {"schema_version": 1, "status": "verified", "apk_sha256": self.sha,
                        "signer_certificates_sha256": [CERTIFICATE],
                        "expected_certificate_sha256": None, "comparison": "not_checked"}
        self.build = {"status": "verified_test_snapshot_apk", "created_utc": f"2026-11-{day:02d}T10:{number:02d}:00+00:00",
                      "apk": self.apk.name, "apk_sha256": self.sha, "apk_size_bytes": len(self.data),
                      "package": "at.heinz.imperathen.qa", "abi": "arm64-v8a",
                      "source_commit": hashlib.sha1(str(number).encode()).hexdigest(),
                      "source_sha256": r.digest(b"test source " + str(number).encode()),
                      "motion_source_fingerprint": r.digest(b"test motion " + str(number).encode()),
                      "signing_identity": self.signing,
                      "validation_report": self.validation_path.name,
                      "release_approved": False}
        self.validation = {"schema_version": 1, "overall_status": "pass", "passed": True,
                           "apk": {"path": str(self.apk), "sha256": self.sha, "size_bytes": len(self.data)},
                           "expected_package": self.build["package"], "expected_abi": "arm64-v8a",
                           "manifest": {"package": self.build["package"]},
                           "source_snapshot": {"status": "recorded", "sha256": {"project.godot": r.digest(b"test project")}},
                           "checks": [{"id": name, "status": "pass", "required": True}
                                      for name in sorted(r.BASE_VALIDATION_CHECKS | {"authored_workplace_provenance"})] +
                                     [{"id": "zip_alignment", "status": "not_run", "required": False}]}
        self.file_id = "file_imperathen_test_" + str(number)
        response = {"library_file_id": self.file_id, "test_fixture_only": True, "returned_size_bytes": len(self.data)}
        self.attestation = {"schema": "imperathen.library-readback/v1", "project": r.PROJECT,
                            "library_file_id": self.file_id, "apk_sha256": self.sha, "apk_size_bytes": len(self.data),
                            "api_tool": "mcp__codex_apps__library_prepare_file",
                            "api_response": response, "api_response_sha256": r.digest(r.encoded(response)),
                            "readback_complete": True, "verified_utc": "2026-11-30T11:00:00+00:00"}
        self.write()

    def write(self):
        save(self.build_path, self.build)
        save(self.validation_path, self.validation)
        save(self.attestation_path, self.attestation)

    def args(self):
        return self.apk, self.build_path, self.validation_path, Path("/unused-in-signing-test-double/apksigner")

    def readback(self):
        return {"library_receipt": self.attestation_path, "returned_file": self.returned}


class Response(io.BytesIO):
    def __init__(self, data, *, status=200, headers=None, url="https://download.example.test/a.apk"):
        super().__init__(data)
        self.status, self.headers, self.url = status, headers or {}, url

    def geturl(self):
        return self.url


class RetentionTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="imperathen-retention-test-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.path = self.root / "managed"
        with r.Store(self.path, initialize=True):
            pass
        self.inputs = {}

    def item(self, number, **kwargs):
        if number not in self.inputs:
            self.inputs[number] = Inputs(self.root, number, **kwargs)
        return self.inputs[number]

    def admit(self, item, *, signer=None, **readback):
        with mock.patch.object(r, "verify_signing_identity", return_value=signer or deepcopy(item.signing)) as signing:
            with r.Store(self.path) as store:
                result = store.add(*item.args(), **(readback or item.readback()))
            signing.assert_called_once_with(item.apk, item.args()[3], expected_sha256=None)
        return result

    def seed(self):
        for number in range(1, 6):
            self.admit(self.item(number))

    def snapshot(self):
        return {p.name: p.read_bytes() for p in self.path.iterdir() if p.is_file() and not p.is_symlink()}

    def reject(self, item, *, signer=None, **readback):
        before = self.snapshot()
        with self.assertRaises((r.RetentionError, OSError, ValueError, TypeError)):
            self.admit(item, signer=signer, **readback)
        self.assertEqual(before, self.snapshot(), "A rejected attempt must not mutate or rotate the store")

    def _assert_fifo_rejected(self, mode, target):
        child = """
import importlib.util
from pathlib import Path
import sys
spec = importlib.util.spec_from_file_location('apk_retention_local_store', sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
try:
    if sys.argv[2] == 'source':
        with module.source_file(Path(sys.argv[3])):
            pass
    else:
        with module.Store(Path(sys.argv[3])) as store:
            with store._file('fifo.apk'):
                pass
except module.RetentionError as error:
    print(str(error))
    sys.exit(0 if 'regular file' in str(error) else 3)
sys.exit(4)
"""
        try:
            result = subprocess.run(
                [sys.executable, "-B", "-c", child, str(ROOT / "tools/ci/apk_retention.py"),
                 mode, str(target)],
                capture_output=True, text=True, check=False, timeout=2,
            )
        except subprocess.TimeoutExpired:
            self.fail("FIFO open blocked instead of rejecting a non-regular file")
        self.assertEqual(0, result.returncode, result.stderr + result.stdout)
        self.assertIn("regular file", result.stdout)

    def test_source_fifo_is_rejected_without_waiting_for_writer(self):
        target = self.root / "input.apk"
        os.mkfifo(target)
        before = self.snapshot()
        self._assert_fifo_rejected("source", target)
        self.assertEqual(before, self.snapshot())

    def test_managed_fifo_is_rejected_without_waiting_for_writer(self):
        os.mkfifo(self.path / "fifo.apk")
        before = self.snapshot()
        self._assert_fifo_rejected("managed", self.path)
        self.assertEqual(before, self.snapshot())

    def test_local_cache_schema_and_scope_cannot_claim_release_authority(self):
        with r.Store(self.path) as store:
            result = store.result("status")
            self.assertEqual("imperathen.apk-local-cache/v1", store.state["schema"])
        self.assertEqual("imperathen.apk-local-cache/v1", json.loads((self.path / r.MARKER).read_bytes())["schema"])
        self.assertEqual("imperathen.apk-local-cache/v1", result["schema"])
        self.assertEqual("local_cache_and_transport", result["scope"])
        self.assertFalse(result["release_inventory_authority"])
        self.assertFalse(result["global_storage_limit_verified"])
        self.assertFalse(result["product_release_approved"])
        self.assertFalse(result["remote_deletion_performed_by_this_tool"])


    def test_individually_valid_signing_and_package_variants_share_only_local_cache(self):
        # This cache never claims update compatibility or a global published FIFO.
        # Each candidate must still pass the unchanged fresh individual verifier.
        for number in range(1, 7):
            item = self.item(number)
            item.signing["signer_certificates_sha256"] = [hashlib.sha256(str(number).encode()).hexdigest()]
            if number % 2 == 0:
                item.build["package"] = "at.heinz.imperathen"
                item.validation["expected_package"] = item.build["package"]
                item.validation["manifest"]["package"] = item.build["package"]
            item.write()
            # HTTPS readback creates no remote deletion plan for the cache.
            with mock.patch.object(r.urllib.request, "build_opener",
                                   return_value=mock.Mock(open=mock.Mock(return_value=Response(item.data)))):
                result = self.admit(item, url="https://download.example.test/a.apk")
        self.assertEqual(5, len(result["retained"]))
        self.assertEqual({self.item(n).sha for n in range(2, 7)},
                         {entry["sha256"] for entry in result["retained"]})
        self.assertFalse((self.path / (self.item(1).sha + ".apk")).exists())
        self.assertTrue(all(self.item(n).apk.read_bytes() == self.item(n).data for n in range(1, 7)))
        self.assertEqual([], result["remote_delete_plan"])
        self.assertFalse(result["release_inventory_authority"])
        self.assertFalse(result["global_storage_limit_verified"])
        self.assertFalse(result["product_release_approved"])

    def test_pinned_signer_environment_survives_local_cache_merge_without_ambient_token(self):
        item = self.item(1)
        environment = {"JAVA_HOME": "/pinned/test-jdk", "PATH": os.defpath, "LANG": "C.UTF-8"}
        with mock.patch.dict(os.environ, {"JAVA_HOME": "/wrong/global-jdk", "CI_JOB_TOKEN": "SYNTHETIC_SECRET"}), \
                mock.patch.object(r, "verify_signing_identity", return_value=deepcopy(item.signing)) as signing:
            proof = r.verify_reports(*item.args()[:3], item.sha, len(item.data), item.args()[3],
                                     signer_environment=environment)
        signing.assert_called_once_with(item.apk, item.args()[3], expected_sha256=None,
                                        environment=environment)
        self.assertNotIn("CI_JOB_TOKEN", signing.call_args.kwargs["environment"])
        self.assertEqual(item.signing, proof["fresh_signing_identity"])

    def test_legacy_store_is_rejected_without_migration_or_deletion(self):
        for name in [r.MARKER, r.LEDGER]:
            path = self.path / name
            record = json.loads(path.read_bytes())
            record["schema"] = "imperathen.apk-retention/v1"
            save(path, record)
        (self.path / "historical.apk").write_bytes(b"UNMANAGED HISTORICAL TEST SENTINEL")
        before = self.snapshot()
        with self.assertRaisesRegex(r.RetentionError, "Foreign or incompatible managed store"):
            with r.Store(self.path):
                pass
        self.assertEqual(before, self.snapshot())

    def test_sixth_fully_readback_apk_evicts_only_oldest_and_preserves_sources(self):
        self.seed()
        foreign = {"private-signing.keystore": b"do not touch", "original_source.gd": b"keep", "foreign.apk": b"unmanaged"}
        for name, content in foreign.items():
            (self.path / name).write_bytes(content)
        result = self.admit(self.item(6))
        self.assertEqual([self.item(i).sha for i in range(6, 1, -1)], [e["sha256"] for e in result["retained"]])
        self.assertFalse((self.path / (self.item(1).sha + ".apk")).exists())
        self.assertTrue((self.path / (self.item(1).sha + ".provenance.json")).exists())
        self.assertTrue(all(self.item(i).apk.read_bytes() == self.item(i).data for i in range(1, 7)))
        self.assertEqual(foreign, {name: (self.path / name).read_bytes() for name in foreign})
        self.assertEqual(5, len([p for p in self.path.glob("*.apk") if p.name != "foreign.apk"]))
        plan = result["remote_delete_plan"]
        self.assertEqual([self.item(1).file_id], [p["library_file_id"] for p in plan])
        self.assertFalse(result["remote_rotation_complete"])
        self.assertFalse(result["remote_deletion_performed_by_this_tool"])
        self.assertFalse(plan[0]["remote_deleted"])
        self.assertFalse(result["product_release_approved"])
        self.assertEqual(5, len(plan[0]["retained_successors"]))
        with r.Store(self.path) as store:
            self.assertEqual(result["retained"], store.recover()["retained"])

    def test_backdated_successful_candidate_does_not_evict_newer_five(self):
        self.seed()
        before = [self.item(i).sha for i in range(5, 0, -1)]
        item = self.item(6, day=29)
        result = self.admit(item)
        self.assertEqual(before, [e["sha256"] for e in result["retained"]])
        self.assertFalse((self.path / (item.sha + ".apk")).exists())
        self.assertEqual(item.file_id, result["remote_delete_plan"][0]["library_file_id"])

    def test_duplicate_is_not_new_version_or_timestamp_promotion(self):
        self.seed()
        item = self.item(1)
        item.build["created_utc"] = "2026-12-01T00:00:00+00:00"
        item.write()
        result = self.admit(item)
        self.assertEqual("already_retained", result["status"])
        self.assertEqual(self.item(5).sha, result["retained"][0]["sha256"])
        self.assertEqual([], result["remote_delete_plan"])

    def test_duplicate_cannot_be_relabelled_or_new_remote_id(self):
        self.seed()
        item = self.item(1)
        item.build["source_commit"] = "0" * 40
        item.write()
        self.reject(item)
        item.build["source_commit"] = hashlib.sha1(b"1").hexdigest()
        item.attestation["library_file_id"] = "file_different_test_id"
        item.attestation["api_response"]["library_file_id"] = "file_different_test_id"
        item.attestation["api_response_sha256"] = r.digest(r.encoded(item.attestation["api_response"]))
        item.write()
        self.reject(item)

    def test_bad_build_hash_size_package_and_commit_do_not_evict(self):
        self.seed()
        item = self.item(6)
        original = deepcopy(item.build)
        for key, value in [("apk_sha256", "0" * 64), ("apk_size_bytes", len(item.data) + 1),
                           ("package", "another.project"), ("source_commit", "main"),
                           ("source_sha256", "not-a-fingerprint"), ("created_utc", "2026-11-30T10:06:00"),
                           ("status", "export_failed"), ("validation_report", "summary.json")]:
            with self.subTest(field=key):
                item.build = deepcopy(original)
                item.build[key] = value
                item.write()
                self.reject(item)

    def test_incomplete_full_validation_and_hidden_failure_reject(self):
        self.seed()
        item = self.item(6)
        original = deepcopy(item.validation)
        changes = [lambda v: v.update(passed=False),
                   lambda v: v["apk"].update(sha256="0" * 64),
                   lambda v: v["checks"].pop(0),
                   lambda v: v["checks"][0].update(required=False),
                   lambda v: v["checks"][0].update(status="not_run"),
                   lambda v: v["checks"].append({"id": "motion_or_new_feature", "required": True, "status": "fail"}),
                   lambda v: v["checks"].append(deepcopy(v["checks"][0])),
                   lambda v: v.update(source_snapshot={"status": "not_run"}),
                   lambda v: v["manifest"].update(package="foreign.package")]
        for index, change in enumerate(changes):
            with self.subTest(case=index):
                item.validation = deepcopy(original)
                change(item.validation)
                item.write()
                self.reject(item)

    def test_fresh_signature_hash_certificate_and_pin_mismatches_reject(self):
        self.seed()
        item = self.item(6)
        for key, value in [("apk_sha256", "0" * 64), ("signer_certificates_sha256", ["b" * 64]), ("status", "invalid")]:
            with self.subTest(field=key):
                fresh = deepcopy(item.signing)
                fresh[key] = value
                self.reject(item, signer=fresh)
        item.build["signing_identity"]["expected_certificate_sha256"] = "b" * 64
        item.write()
        self.reject(item)

    def test_source_change_after_download_rejects_before_store_mutation(self):
        self.seed()
        item = self.item(6)
        original_delivery = r.delivery
        def changed(*args, **kwargs):
            value = original_delivery(*args, **kwargs)
            item.apk.write_bytes(b"changed after readback")
            return value
        with mock.patch.object(r, "delivery", side_effect=changed):
            self.reject(item)

    def test_bad_library_response_hash_id_project_and_bytes_reject(self):
        self.seed()
        item = self.item(6)
        original = deepcopy(item.attestation)
        changes = [lambda a: a.update(api_response_sha256="0" * 64),
                   lambda a: a.update(api_response={}),
                   lambda a: a.update(project="OTHER"),
                   lambda a: a.update(library_file_id="../file_other"),
                   lambda a: a.update(readback_complete=False),
                   lambda a: a.update(apk_sha256="0" * 64),
                   lambda a: a.update(api_tool="manual_boolean"),
                   lambda a: a.update(verified_utc="2026-11-30")]
        for index, change in enumerate(changes):
            with self.subTest(case=index):
                item.attestation = deepcopy(original)
                change(item.attestation)
                item.write()
                self.reject(item)
        item.attestation = original
        item.write()
        item.returned.write_bytes(item.data[:-1])
        self.reject(item)

    def test_library_readback_must_be_separate_real_bytes(self):
        self.seed()
        item = self.item(6)
        self.reject(item, library_receipt=item.attestation_path, returned_file=item.apk)
        item.returned.unlink()
        os.link(item.apk, item.returned)
        self.reject(item)
        self.reject(item, library_receipt=item.attestation_path)

    def test_full_https_stream_success_and_no_claim_of_remote_deletion(self):
        item = self.item(1)
        opener = mock.Mock()
        opener.open.return_value = Response(item.data)
        with mock.patch.object(r.urllib.request, "build_opener", return_value=opener):
            result = self.admit(item, url="https://download.example.test/a.apk")
        self.assertIsNone(result["remote_rotation_complete"])
        self.assertEqual([], result["remote_delete_plan"])
        self.assertFalse(result["remote_deletion_performed_by_this_tool"])
        proof = json.loads((self.path / (item.sha + ".provenance.json")).read_bytes())
        self.assertEqual(item.sha, proof["delivery"]["sha256"])
        self.assertEqual(item.validation, proof["validation_report"])
        self.assertEqual(item.build, proof["build_report"])
        self.assertEqual(r.digest(item.validation_path.read_bytes()), proof["validation_report_sha256"])
        self.assertEqual(r.digest(item.build_path.read_bytes()), proof["build_report_sha256"])

    def test_truncated_wrong_oversized_partial_and_downgraded_https_reject(self):
        self.seed()
        item = self.item(6)
        cases = [(item.data[:-1], {}), (b"X" + item.data[1:], {}), (item.data + b"X", {}),
                 (item.data, {"status": 206}), (item.data, {"headers": {"Content-Range": "bytes 0-99/100"}}),
                 (item.data, {"url": "http://download.example.test/a.apk"})]
        for index, (body, kwargs) in enumerate(cases):
            with self.subTest(case=index):
                opener = mock.Mock()
                opener.open.return_value = Response(body, **kwargs)
                with mock.patch.object(r.urllib.request, "build_opener", return_value=opener):
                    self.reject(item, url="https://download.example.test/a.apk")
        for url in ["http://download.example.test/a.apk", "https://user:pass@download.example.test/a.apk", "file:///a.apk"]:
            with self.subTest(url=url):
                self.reject(item, url=url)
        with self.assertRaises(r.RetentionError):
            r.HttpsRedirect().redirect_request(urllib.request.Request("https://example.test/"), None, 302, "Found", {}, "http://example.test/")

    def test_network_failure_and_unknown_https_library_binding_reject(self):
        self.seed()
        item = self.item(6)
        opener = mock.Mock()
        opener.open.side_effect = TimeoutError("test interrupted transfer")
        with mock.patch.object(r.urllib.request, "build_opener", return_value=opener):
            self.reject(item, url="https://download.example.test/a.apk")
        self.reject(item, url="https://download.example.test/a.apk", library_receipt=item.attestation_path)

    def test_unmanaged_directory_is_not_touched_even_by_init(self):
        foreign = self.root / "project-source"
        foreign.mkdir()
        (foreign / "source.gd").write_text("keep")
        for initialize in [False, True]:
            with self.subTest(initialize=initialize):
                with self.assertRaises(r.RetentionError):
                    with r.Store(foreign, initialize=initialize):
                        pass
                self.assertEqual(["source.gd"], sorted(p.name for p in foreign.iterdir()))

    def test_symlink_store_ancestor_source_ledger_and_hardlink_rejected(self):
        alias = self.root / "alias"
        alias.symlink_to(self.root, target_is_directory=True)
        with self.assertRaises(OSError):
            with r.Store(alias / "managed"):
                pass
        item = self.item(1)
        real = item.directory / "original.apk"
        item.apk.rename(real)
        item.apk.symlink_to(real)
        self.reject(item)
        item.apk.unlink()
        real.rename(item.apk)
        self.admit(item)
        ledger = self.path / r.LEDGER
        external = self.root / "outside-ledger.json"
        ledger.rename(external)
        ledger.symlink_to(external)
        with self.assertRaises(OSError):
            with r.Store(self.path):
                pass
        ledger.unlink()
        external.rename(ledger)
        os.link(self.path / (item.sha + ".apk"), self.root / "hard-linked-managed.apk")
        with r.Store(self.path) as store:
            with self.assertRaises(r.RetentionError):
                store._verify_entry(store.state["entries"][0])

    def test_path_traversal_and_corrupt_eviction_ledger_fail_closed(self):
        with self.assertRaises(r.RetentionError):
            with r.Store(self.path / ".." / "managed"):
                pass
        self.seed()
        ledger = self.path / r.LEDGER
        state = json.loads(ledger.read_bytes())
        state["pending_evictions"] = [self.item(1).sha]
        save(ledger, state)
        with self.assertRaises(r.RetentionError):
            with r.Store(self.path):
                pass
        self.assertTrue(all((self.path / (self.item(i).sha + ".apk")).exists() for i in range(1, 6)))

    def test_json_duplicate_keys_and_nonfinite_numbers_fail_closed(self):
        self.seed()
        item = self.item(6)
        item.build_path.write_text('{"status":"export_failed","status":"verified_debug_apk"}')
        self.reject(item)
        item.build_path.write_text('{"bad":NaN}')
        self.reject(item)

    def test_exclusive_lock_blocks_second_writer_without_mutation(self):
        before = self.snapshot()
        with r.Store(self.path):
            with self.assertRaises(r.RetentionError):
                with r.Store(self.path):
                    pass
        self.assertEqual(before, self.snapshot())

    def _crash(self, boundary):
        item = self.item(6)
        target_old = self.item(1).sha + ".apk"
        def child():
            real_save, real_replace, real_unlink, real_fdopen = r.Store._save, r.os.replace, r.os.unlink, r.os.fdopen
            def save_and_die(store):
                real_save(store)
                transaction = store.state["transaction"]
                if boundary == "copying" and transaction and transaction["phase"] == "copying":
                    os._exit(CRASH_CODE)
                if boundary == "ready" and transaction and transaction["phase"] == "ready":
                    os._exit(CRASH_CODE)
                if boundary == "committed" and store.state["pending_evictions"]:
                    os._exit(CRASH_CODE)
            def replace_and_die(source, target, *args, **kwargs):
                result = real_replace(source, target, *args, **kwargs)
                if boundary == "renamed" and str(target) == item.sha + ".apk":
                    os._exit(CRASH_CODE)
                return result
            def unlink_and_die(name, *args, **kwargs):
                result = real_unlink(name, *args, **kwargs)
                if boundary == "unlinked" and str(name) == target_old:
                    os._exit(CRASH_CODE)
                return result
            def fdopen_and_die(fd, *args, **kwargs):
                name = os.readlink("/proc/self/fd/" + str(fd))
                stream = real_fdopen(fd, *args, **kwargs)
                if boundary == "half_copy" and Path(name).name.startswith("incoming-"):
                    class HalfCopy:
                        def __enter__(self):
                            return self
                        def __exit__(self, *unused):
                            stream.close()
                        def write(self, data):
                            stream.write(data[:max(1, len(data) // 2)])
                            stream.flush()
                            os.fsync(stream.fileno())
                            os._exit(CRASH_CODE)
                    return HalfCopy()
                return stream
            with mock.patch.object(r.Store, "_save", save_and_die), mock.patch.object(r.os, "replace", replace_and_die), mock.patch.object(r.os, "unlink", unlink_and_die), mock.patch.object(r.os, "fdopen", fdopen_and_die):
                self.admit(item)
            os._exit(2)  # The requested crash boundary must actually be reached.
        process = multiprocessing.get_context("fork").Process(target=child)
        process.start()
        process.join(15)
        if process.is_alive():
            process.terminate()
            process.join()
            self.fail("Crash probe exceeded its bounded timeout")
        self.assertEqual(CRASH_CODE, process.exitcode)
        return item

    def test_crash_after_journal_before_copy_keeps_five_and_allows_same_retry(self):
        self.seed()
        item = self._crash("copying")
        with r.Store(self.path) as store:
            result = store.recover()
        self.assertEqual(5, len(result["retained"]))
        self.assertEqual([], result["remote_delete_plan"])
        self.assertTrue((self.path / (self.item(1).sha + ".apk")).exists())
        self.assertEqual(5, len(self.admit(item)["retained"]))

    def test_process_death_during_half_copy_aborts_without_eviction_then_retries(self):
        self.seed()
        item = self._crash("half_copy")
        with r.Store(self.path) as store:
            stage = self.path / store.state["transaction"]["temporary"]
            self.assertLess(stage.stat().st_size, len(item.data))
            result = store.recover()
        self.assertFalse(stage.exists())
        self.assertEqual(5, len(result["retained"]))
        self.assertEqual([], result["remote_delete_plan"])
        self.assertTrue((self.path / (self.item(1).sha + ".apk")).exists())
        self.assertEqual(1, len(list(self.path.glob("*.aborted-provenance.json"))))
        self.admit(item)

    def test_ready_crash_requires_explicit_recovery_before_failed_new_attempt(self):
        self.seed()
        item = self._crash("ready")
        bad = self.item(7)
        bad.apk.write_bytes(b"invalid")
        self.reject(bad)
        self.assertTrue((self.path / (self.item(1).sha + ".apk")).exists())
        with r.Store(self.path) as store:
            result = store.recover()
        self.assertEqual(item.sha, result["retained"][0]["sha256"])
        self.assertFalse((self.path / (self.item(1).sha + ".apk")).exists())

    def test_crash_after_promotion_before_ledger_is_idempotently_recovered(self):
        self.seed()
        item = self._crash("renamed")
        self.assertTrue((self.path / (item.sha + ".apk")).exists())
        self.assertTrue((self.path / (self.item(1).sha + ".apk")).exists())
        with r.Store(self.path) as store:
            result = store.recover()
        self.assertEqual(5, len(result["retained"]))
        with r.Store(self.path) as store:
            self.assertEqual(result["retained"], store.recover()["retained"])

    def test_crash_after_six_committed_before_eviction_has_all_bytes(self):
        self.seed()
        item = self._crash("committed")
        self.assertEqual(6, len(list(self.path.glob("*.apk"))))
        with r.Store(self.path) as store:
            self.assertEqual([self.item(1).sha], store.state["pending_evictions"])
            result = store.recover()
        self.assertEqual(5, len(result["retained"]))
        self.assertEqual(item.sha, result["retained"][0]["sha256"])

    def test_crash_after_old_unlink_preserves_plan_and_is_idempotent(self):
        self.seed()
        self._crash("unlinked")
        self.assertEqual(5, len(list(self.path.glob("*.apk"))))
        with r.Store(self.path) as store:
            self.assertEqual(6, len(store.state["entries"]))
            result = store.recover()
        self.assertEqual(5, len(result["retained"]))
        self.assertEqual([self.item(1).file_id], [p["library_file_id"] for p in result["remote_delete_plan"]])
        with r.Store(self.path) as store:
            self.assertEqual(result["remote_delete_plan"], store.recover()["remote_delete_plan"])

    def test_corrupt_new_successor_or_symlink_old_target_never_evicts(self):
        self.seed()
        item = self._crash("committed")
        new_path = self.path / (item.sha + ".apk")
        new_path.write_bytes(b"corrupt successor")
        with r.Store(self.path) as store:
            with self.assertRaises(r.RetentionError):
                store.recover()
        old_path = self.path / (self.item(1).sha + ".apk")
        self.assertTrue(old_path.exists())
        new_path.write_bytes(item.data)
        protected = self.root / "protected-original.apk"
        old_path.rename(protected)
        old_path.symlink_to(protected)
        with r.Store(self.path) as store:
            with self.assertRaises(OSError):
                store.recover()
        self.assertTrue(old_path.is_symlink())
        self.assertEqual(self.item(1).data, protected.read_bytes())
        old_path.unlink()
        protected.rename(old_path)
        with r.Store(self.path) as store:
            self.assertEqual(5, len(store.recover()["retained"]))

    def test_new_bytes_cannot_reuse_retained_or_evicted_library_file_id(self):
        self.seed()
        item = self.item(6)
        old_id = self.item(1).file_id
        item.attestation["library_file_id"] = old_id
        item.attestation["api_response"]["library_file_id"] = old_id
        item.attestation["api_response_sha256"] = r.digest(r.encoded(item.attestation["api_response"]))
        item.write()
        self.reject(item)
        item.attestation["library_file_id"] = item.file_id
        item.attestation["api_response"]["library_file_id"] = item.file_id
        item.attestation["api_response_sha256"] = r.digest(r.encoded(item.attestation["api_response"]))
        item.write()
        self.admit(item)
        seventh = self.item(7)
        seventh.attestation["library_file_id"] = old_id
        seventh.attestation["api_response"]["library_file_id"] = old_id
        seventh.attestation["api_response_sha256"] = r.digest(r.encoded(seventh.attestation["api_response"]))
        seventh.write()
        self.reject(seventh)

    def test_tampered_remote_file_id_cannot_be_reported_as_guarded_plan(self):
        self.seed()
        self.admit(self.item(6))
        ledger = self.path / r.LEDGER
        state = json.loads(ledger.read_bytes())
        state["remote_delete_plan"][0]["library_file_id"] = "file_other_project"
        save(ledger, state)
        with self.assertRaises(r.RetentionError):
            with r.Store(self.path):
                pass


if __name__ == "__main__":
    unittest.main(verbosity=2)
