#!/usr/bin/env python3
"""Real guard logic and durable local journals; deterministic fake HTTPS registry.

APK bytes, signer replies and remote provider responses are deliberately synthetic.
The actual urllib request paths, streaming hashes, manifest/report joins, deletion
ordering, child-process deaths and journal files are exercised without remote writes.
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
import sys
import tempfile
import unittest
from unittest import mock
import urllib.error
import urllib.parse

ROOT = Path(__file__).resolve().parents[1]
def module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    value = importlib.util.module_from_spec(spec)
    sys.modules[name] = value
    spec.loader.exec_module(value)
    return value
g = module("imperathen_registry_guard_tested", ROOT / "tools/ci/apk_registry_retention.py")
fixtures = module("imperathen_local_retention_fixtures", ROOT / "tests/apk_retention_local_store_test.py")
TOKEN = "SYNTHETIC_JOB_TOKEN_NEVER_LOG"
WORKFLOW = b"name: synthetic snapshot contract fixture\n"
MANIFEST_FACTORY = None  # Optional test harness supplies the actual frozen publisher's pure constructor.


class Package:
    def __init__(self, root, number):
        self.number, self.identifier = number, 100 + number
        self.inputs = fixtures.Inputs(root, number)
        i = self.inputs
        # The preserved isolated QA recipe legitimately has a different certificate per build.
        cert = hashlib.sha256(("test certificate " + str(number)).encode()).hexdigest()
        i.signing["signer_certificates_sha256"] = [cert]
        i.build.update(update_compatible_with_installed_imperathen=False,
                       signing="externally_supplied_debug_key")
        i.write()
        self.source, self.tree = i.build["source_commit"], f"{number:040x}"
        self.control, self.control_tree = "f" * 40, "e" * 40
        self.job, self.pipeline = 2000 + number, 1000 + number
        self.version = self.source + "-" + str(self.job)
        self.metadata = {"id": self.identifier, "name": g.PACKAGE, "version": self.version,
                         "package_type": "generic", "status": "default",
                         "created_at": f"2026-11-30T11:{number:02d}:00+00:00"}
        self.roles = [(i.apk.name, "apk"), (i.build_path.name, "build_report"),
                      (i.validation_path.name, "validation_report"),
                      ("DELIVERY_STATUS.json", "delivery_status"),
                      ("certificate-proof.txt", "signer_report"),
                      ("SHA256SUMS.txt", "checksums"), ("PUBLICATION.json", "source_publication")]
        self.delivery = {"source_commit": self.source, "source_fingerprint": i.build["motion_source_fingerprint"],
                         "functional_validation_sha256": "1" * 64, "motion_gate_sha256": "2" * 64,
                         "motion_quality_gate": "fail", "open_motion_and_coverage_failures": ["synthetic known product failure"],
                         "package": i.build["package"], "release_approved": False,
                         "same_commit_dual_platform_acceptance": False, "original_app_preserved": True,
                         "signature": "isolated QA certificate, not a production update", "physical_fold7_device_test": "not_run"}
        fixtures.save(i.directory / "DELIVERY_STATUS.json", self.delivery)
        (i.directory / "certificate-proof.txt").write_text("Signer #1 certificate SHA-256 digest: " + cert + "\n")
        (i.directory / "SHA256SUMS.txt").write_text(i.sha + "  " + i.apk.name + "\n")
        receipts = [{"file": name, "bytes": (i.directory/name).stat().st_size,
                     "sha256": g.local.digest((i.directory/name).read_bytes())}
                    for name, role in self.roles if role not in {"apk", "source_publication"}]
        self.publication = {"repository": g.REPOSITORY, "provider": "gitlab", "project_id": str(g.PROJECT_ID),
                            "product_source_commit": self.source, "product_source_tree": self.tree,
                            "ci_control_commit": self.control, "ci_control_tree": self.control_tree,
                            "pipeline_id": str(self.pipeline), "job_id": str(self.job),
                            "recipe": "playable-snapshot", "workflow": ".github/workflows/fold7-playable-snapshot.yml",
                            "workflow_sha256": g.local.digest(WORKFLOW), "release_approved": False,
                            "same_commit_dual_platform_acceptance": False,
                            "candidate": {"path": str(i.apk), "bytes": len(i.data), "sha256": i.sha,
                                          "build_receipt_sha256": g.local.digest(i.build_path.read_bytes()),
                                          "signer_certificates_sha256": [cert], "package": i.build["package"],
                                          "recipe": "playable-snapshot", "release_approved": False,
                                          "same_commit_dual_platform_acceptance": False},
                            "receipts": receipts,
                            "gitlab_job_api_readback": {"endpoint": g.API + "/job", "id": self.job,
                                                      "project_id": g.PROJECT_ID, "pipeline_id": self.pipeline,
                                                      "commit_id": self.control}}
        fixtures.save(i.directory / "PUBLICATION.json", self.publication)
        records = [{"filename": name, "role": role, "bytes": (i.directory/name).stat().st_size,
                    "sha256": g.local.digest((i.directory/name).read_bytes())} for name, role in self.roles]
        self.manifest = {"schema_version": 1, "schema": g.MANIFEST_SCHEMA, "repository": g.REPOSITORY,
                         "project_id": str(g.PROJECT_ID), "package_name": g.PACKAGE, "package_version": self.version,
                         "source_commit": self.source, "source_tree": self.tree,
                         "ci_control_commit": self.control, "ci_control_tree": self.control_tree,
                         "pipeline_id": str(self.pipeline), "job_id": str(self.job),
                         "workflow": self.publication["workflow"], "workflow_sha256": g.local.digest(WORKFLOW),
                         "recipe": "playable-snapshot", "package": i.build["package"], "release_approved": False,
                         "same_commit_dual_platform_acceptance": False, "physical_device_test": "not_run",
                         "signer_certificates_sha256": [cert],
                         "apk": {"filename": i.apk.name, "bytes": len(i.data), "sha256": i.sha},
                         "files": records, "complete_readback": True,
                         "retention_scope": "managed GitLab imperathen-qa-apk cohort only",
                         "global_cross_provider_five_version_limit_verified": False,
                         "readback_method": "full HTTPS GET of every declared file before this manifest is published"}
        if MANIFEST_FACTORY is not None:
            self.manifest = MANIFEST_FACTORY(i.directory, self.publication)
        self.publish_manifest()
        self.pipelines = [{"id": self.pipeline, "project_id": g.PROJECT_ID, "sha": self.control, "status": "running"}]

    def publish_manifest(self):
        fixtures.save(self.inputs.directory / g.MANIFEST, self.manifest)
        self.payload = {name: (self.inputs.directory/name).read_bytes() for name, _ in self.roles}
        self.payload[g.MANIFEST] = (self.inputs.directory/g.MANIFEST).read_bytes()
        self.file_rows = [{"id": self.identifier * 100 + n, "package_id": self.identifier, "file_name": name,
                           "size": len(data), "file_sha256": g.local.digest(data)}
                          for n, (name, data) in enumerate(self.payload.items(), 1)]

    def receipt(self):
        files = [{"filename": row["file_name"], "file_id": row["id"], "bytes": row["size"],
                  "sha256": row["file_sha256"], "download_url": g.file_url(self.version, row["file_name"]),
                  "readback": {"method": "GET", "verified": True, "bytes": row["size"], "sha256": row["file_sha256"]}}
                 for row in self.file_rows]
        manifest = next(row for row in files if row["filename"] == g.MANIFEST)
        return {"schema": g.RECEIPT_SCHEMA, "project_id": str(g.PROJECT_ID), "package_name": g.PACKAGE,
                "package_version": self.version, "package_id": self.identifier, "complete_readback": True,
                "manifest": {key: manifest[key] for key in ("filename", "sha256", "bytes")}, "files": files}


class Reply(io.BytesIO):
    def __init__(self, data, url, *, status=200, headers=None, completed=None):
        super().__init__(data)
        self.status, self.headers, self.url, self.completed = status, headers or {}, url, completed
    def geturl(self):
        return self.url
    def read(self, size=-1):
        data = super().read(size)
        if not data and self.completed:
            self.completed()
        return data


class Server:
    def __init__(self, root, count=6):
        self.root = root
        self.packages = {100+i: Package(root, i) for i in range(1, count+1)}
        self.state_path = root / "fake-server-retirement-state.json"
        fixtures.save(self.state_path, {"retired": [], "deleted_file_ids": []})
        self.calls, self.completed, self.deleted_while_reads_incomplete = [], set(), False
        self.page_size = 100
        self.corrupt_body = {}
        self.error_status = {}
        self.wrong_tree = False
        self.wrong_workflow = False
        self.wrong_job_project = False
        self.delete_status = 204
        self.keep_deleted_readable = False
        self.crash_after_delete = False
        self.force_manifest_race = False
        self.drop_receipt_after_delete = None
        self.response_status = {}
        self.response_headers = {}
        self.foreign = {"id": 900, "name": "imperathen-assets-original-2gb", "version": "1.0",
                        "package_type": "generic", "status": "default", "created_at": "2026-01-01T00:00:00Z"}

    def retired(self):
        return json.loads(self.state_path.read_bytes())["retired"]

    def error(self, url, status):
        raise urllib.error.HTTPError(url, status, "synthetic", {}, io.BytesIO(b"never expose provider body"))

    def listing(self, rows, query, url):
        page = int(query.get("page", ["1"])[0])
        size = min(self.page_size, int(query.get("per_page", ["20"])[0]))
        start = (page - 1) * size
        part = rows[start:start+size]
        headers = {"X-Next-Page": str(page+1) if start+size < len(rows) else ""}
        return Reply(g.local.encoded(part), url, headers=headers)

    def open(self, request, timeout=None):
        url, method = request.full_url, request.get_method()
        parsed = urllib.parse.urlsplit(url)
        self.calls.append((method, url, dict(request.header_items())))
        for fragment, status in self.error_status.items():
            if fragment in url:
                self.error(url, status)
        if parsed.hostname != "gitlab.com":
            assert request.get_header("Job-token") is None, "Token escaped to a non-GitLab origin"
            if parsed.hostname == "api.github.com":
                source = parsed.path.rsplit("/", 1)[-1]
                package = next((p for p in self.packages.values() if p.source == source), None)
                if not package:
                    self.error(url, 404)
                return Reply(g.local.encoded({"sha": source, "tree": {"sha": "0"*40 if self.wrong_tree else package.tree}}), url)
            if parsed.hostname == "raw.githubusercontent.com":
                return Reply(b"changed" if self.wrong_workflow else WORKFLOW, url)
            self.error(url, 404)
        path, query = parsed.path, urllib.parse.parse_qs(parsed.query)
        base = "/api/v4/projects/" + str(g.PROJECT_ID) + "/packages"
        if path == "/api/v4/job":
            current = max(self.packages.values(), key=lambda p: p.number)
            return Reply(g.local.encoded({"id": current.job, "commit": {"id": current.control},
                        "pipeline": {"id": current.pipeline, "project_id": 7 if self.wrong_job_project else g.PROJECT_ID}}), url)
        if path == base:
            status = query.get("status", ["default"])[0]
            rows = [deepcopy(p.metadata) for p in self.packages.values()
                    if p.metadata["status"] == status]
            if status == "default":
                rows.append(deepcopy(self.foreign))  # Deliberately overbroad server result; guard must filter it.
            return self.listing(rows, query, url)
        generic = base + "/generic/" + g.PACKAGE + "/"
        if path.startswith(generic):
            version, filename = path[len(generic):].split("/", 1)
            package = next((p for p in self.packages.values() if p.version == version), None)
            if package is None or filename not in package.payload:
                self.error(url, 404)
            if package.identifier in self.retired() and (
                    (filename == package.inputs.apk.name and not self.keep_deleted_readable)
                    or filename == self.drop_receipt_after_delete):
                self.error(url, 404)
            body = self.corrupt_body.get((package.identifier, filename), package.payload[filename])
            if self.force_manifest_race and filename == g.MANIFEST:
                package.file_rows[0]["id"] += 999999
                self.force_manifest_race = False
            return Reply(body, url, status=self.response_status.get(filename, 200),
                         headers=self.response_headers.get(filename, {}),
                         completed=lambda: self.completed.add((package.identifier, filename)))
        relative = path[len(base)+1:] if path.startswith(base + "/") else ""
        parts = relative.split("/")
        if parts and parts[0].isdigit():
            identifier = int(parts[0])
            if identifier == self.foreign["id"]:
                return Reply(g.local.encoded(self.foreign), url)
            package = self.packages.get(identifier)
            if package is None:
                self.error(url, 404)
            if len(parts) == 2 and parts[1] == "package_files":
                rows = [row for row in package.file_rows if identifier not in self.retired()
                        or row["file_name"] not in {package.inputs.apk.name, self.drop_receipt_after_delete}]
                return self.listing(deepcopy(rows), query, url)
            if len(parts) == 2 and parts[1] == "pipelines":
                # This endpoint has a stricter provider limit than package/file
                # listings. The former permissive fixture hid real HTTP 400s.
                if int(query.get("per_page", ["20"])[0]) > 20:
                    self.error(url, 400)
                return self.listing(deepcopy(package.pipelines), query, url)
            if len(parts) == 1 and method == "GET":
                return Reply(g.local.encoded(package.metadata), url)
            if len(parts) == 3 and parts[1] == "package_files" and parts[2].isdigit() and method == "DELETE":
                apk_id = next(row["id"] for row in package.file_rows if row["file_name"] == package.inputs.apk.name)
                assert int(parts[2]) == apk_id, "Attempted to delete an original receipt"
                if self.delete_status != 204:
                    if self.delete_status >= 400:
                        self.error(url, self.delete_status)
                    return Reply(b"", url, status=self.delete_status)
                active = [p for p in self.packages.values() if p.identifier not in self.retired()]
                if not all((p.identifier, p.inputs.apk.name) in self.completed for p in active):
                    self.deleted_while_reads_incomplete = True
                previous = json.loads(self.state_path.read_bytes())
                state = {"retired": self.retired() + [identifier],
                         "deleted_file_ids": previous["deleted_file_ids"] + [apk_id]}
                fixtures.save(self.state_path, state)  # Synthetic remote state survives client-process death.
                if self.crash_after_delete:
                    os._exit(91)
                return Reply(b"", url, status=204)
        self.error(url, 404)


class RegistryTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="imperathen-registry-tests-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.server = Server(self.root)
        self.receipt_path = self.root / "registry-receipt.json"
        self.report_path = self.root / "registry-retention.json"
        self.current = self.server.packages[106]
        fixtures.save(self.receipt_path, self.current.receipt())
        self.bad_signer = False
        self.bad_signer_package_ids = set()
        self.observed_signer_environments = []

    def signer(self, apk, apksigner, *, expected_sha256=None, environment=None):
        self.assertIsInstance(environment, dict)
        self.observed_signer_environments.append(dict(environment))
        self.assertFalse(any(TOKEN in value for value in environment.values()))
        self.assertNotIn("CI_JOB_TOKEN", environment)
        checksum = g.local.digest(Path(apk).read_bytes())
        package = next(p for p in self.server.packages.values() if p.inputs.sha == checksum)
        result = deepcopy(package.inputs.signing)
        if self.bad_signer or package.identifier in self.bad_signer_package_ids:
            result["signer_certificates_sha256"] = ["0"*64]
        return result

    def invoke(self, *, apply=True, signer_environment=None):
        with mock.patch.object(g.urllib.request, "build_opener", return_value=self.server), \
             mock.patch.object(g.local, "verify_signing_identity", side_effect=self.signer), \
             mock.patch.dict(os.environ, {"CI_JOB_TOKEN": TOKEN, "CI_REGISTRY_PASSWORD": TOKEN,
                                         "CI_REPOSITORY_URL": "https://user:" + TOKEN + "@gitlab.com/project"}):
            return g.guard(self.receipt_path, Path("/test-only/apksigner"), self.report_path,
                           apply=apply, token=TOKEN, signer_environment=signer_environment)

    def blocked(self, *, category=None):
        result = self.invoke()
        self.assertFalse(result["rotation_complete"])
        self.assertTrue(result["status"].startswith("blocked"), result)
        self.assertEqual([], self.server.retired())
        if category:
            self.assertEqual("blocked_" + category, result["status"])
        return result

    def test_six_to_five_preserves_all_original_receipts_and_confirms_only_apk_404(self):
        result = self.invoke()
        self.assertEqual("complete", result["status"], result)
        self.assertTrue(result["rotation_complete"])
        self.assertEqual([101], self.server.retired())
        self.assertFalse(self.server.deleted_while_reads_incomplete)
        self.assertEqual([106, 105, 104, 103, 102], [r["package_id"] for r in result["retained"]])
        event = result["deletion_events"][0]
        self.assertEqual(204, event["delete_http_status"])
        self.assertEqual((200, 404), (event["package_get_http_status"], event["apk_get_http_status"]))
        self.assertTrue(event["absence_confirmed"])
        self.assertTrue(event["package_preserved"])
        self.assertTrue(event["evidence_readback_complete"])
        self.assertEqual([], result["deleted_package_ids"])
        self.assertEqual([101], result["retired_package_ids"])
        self.assertEqual([10101], result["deleted_apk_file_ids"])
        self.assertEqual((106, "retained"), (result["current_package_id"], result["current_state"]))
        self.assertEqual([101], [r["package_id"] for r in result["retired"]])
        archived = self.server.packages[101]
        expected_names = set(archived.payload) - {archived.inputs.apk.name}
        self.assertEqual(7, len(expected_names))
        self.assertEqual(expected_names, set(event["preserved_files"]))
        self.assertEqual(expected_names, {r["download_url"].rsplit("/", 1)[1] for r in event["preserved_readbacks"]})
        with mock.patch.object(g.urllib.request, "build_opener", return_value=self.server):
            client = g.Client(TOKEN)
            self.assertEqual(archived.metadata, client.package(101))
            for name in expected_names:
                with client.response(g.file_url(archived.version, name)) as response:
                    self.assertEqual(archived.payload[name], response.read())
        delete_urls = [url for method, url, _ in self.server.calls if method == "DELETE"]
        self.assertEqual([g.BASE + "/packages/101/package_files/10101"], delete_urls)
        self.assertFalse(result["global_storage_limit_verified"])
        self.assertFalse(result["product_release_approved"])
        self.assertNotIn(TOKEN, self.report_path.read_text())
        self.assertFalse(any("/packages/900" in url for _, url, _ in self.server.calls))

    def test_first_candidate_needs_no_delete_permission_or_old_artifact(self):
        for identifier in range(101, 106):
            del self.server.packages[identifier]
        self.server.delete_status = 403
        result = self.invoke()
        self.assertTrue(result["rotation_complete"], result)
        self.assertEqual(1, result["verified_versions_remaining"])
        self.assertEqual([], self.server.retired())

    def test_plan_is_read_only_even_when_six_verified_exist(self):
        result = self.invoke(apply=False)
        self.assertEqual("planned", result["status"])
        self.assertFalse(result["rotation_complete"])
        self.assertEqual([101], [r["package_id"] for r in result["deletion_plan"]])
        self.assertEqual([], self.server.retired())

    def test_seventh_version_retires_exactly_two_oldest_apks_keeps_both_receipt_archives(self):
        seventh = Package(self.root, 7)
        self.server.packages[107] = seventh
        fixtures.save(self.receipt_path, seventh.receipt())
        result = self.invoke()
        self.assertTrue(result["rotation_complete"], result)
        self.assertEqual([101, 102], self.server.retired())
        self.assertEqual([101, 102], [r["package_id"] for r in result["retired"]])
        self.assertEqual([107, 106, 105, 104, 103], [r["package_id"] for r in result["retained"]])

    def test_retired_archive_survives_retry_and_future_version_without_redeletion(self):
        self.assertTrue(self.invoke()["rotation_complete"])
        self.server.calls.clear()
        repeated = self.invoke()
        self.assertTrue(repeated["rotation_complete"], repeated)
        self.assertEqual(1, repeated["retired_versions"])
        self.assertEqual([], repeated["retired_package_ids"])
        self.assertFalse(any(method == "DELETE" for method, _, _ in self.server.calls))
        archived = repeated["retired"][0]
        self.assertEqual("retired", archived["apk_state"])
        self.assertEqual("original_preserved_receipts_only_apk_absent", archived["signature_verification_scope"])
        self.assertNotIn("file_id", archived["apk"])
        self.assertEqual(7, len(archived["readbacks"]))
        seventh = Package(self.root, 7)
        self.server.packages[107] = seventh
        fixtures.save(self.receipt_path, seventh.receipt())
        later = self.invoke()
        self.assertTrue(later["rotation_complete"], later)
        self.assertEqual([101, 102], self.server.retired())
        self.assertEqual([102], later["retired_package_ids"])
        self.assertEqual(2, later["retired_versions"])

    def test_old_input_is_explicitly_retired_and_never_reported_as_current_download(self):
        oldest = self.server.packages[101]
        fixtures.save(self.receipt_path, oldest.receipt())
        result = self.invoke()
        self.assertTrue(result["rotation_complete"], result)
        self.assertEqual((101, "retired"), (result["current_package_id"], result["current_state"]))
        self.assertNotIn(101, [r["package_id"] for r in result["retained"]])
        repeated = self.invoke()
        self.assertTrue(repeated["rotation_complete"], repeated)
        self.assertEqual("retired", repeated["current_state"])
        self.assertEqual([101], self.server.retired())
        self.assertEqual([], repeated["retired_package_ids"])

    def test_retired_input_cannot_authorize_any_new_deletion(self):
        fixtures.save(self.receipt_path, self.server.packages[101].receipt())
        self.assertTrue(self.invoke()["rotation_complete"])
        self.server.packages[107] = Package(self.root, 7)
        self.server.calls.clear()
        result = self.invoke()
        self.assertEqual("blocked_validation", result["status"], result)
        self.assertEqual("retired", result["current_state"])
        self.assertEqual([101], self.server.retired())
        self.assertFalse(any(method == "DELETE" for method, _, _ in self.server.calls))

    def test_pagination_and_fuzzy_name_results_do_not_touch_foreign_assets(self):
        self.server.page_size = 2
        result = self.invoke()
        self.assertTrue(result["rotation_complete"], result)
        self.assertTrue(any("page=2" in url for _, url, _ in self.server.calls))
        self.assertFalse(any("/packages/900" in url for _, url, _ in self.server.calls))
        self.assertEqual([101], self.server.retired())

    def test_package_pipeline_limit_preserves_the_second_page_ci_binding(self):
        # The correct controller is older than the first 20 pipeline entries;
        # a legal page size must not truncate independent provenance checking.
        expected = deepcopy(self.current.pipelines[0])
        self.current.pipelines = [
            {**expected, "id": 8000 + i, "sha": "0" * 40} for i in range(20)
        ] + [expected]
        result = self.invoke(apply=False)
        self.assertEqual("planned", result["status"], result)
        self.assertEqual(6, result["verified_versions"])
        calls = [urllib.parse.parse_qs(urllib.parse.urlsplit(url).query)
                 for method, url, _ in self.server.calls
                 if method == "GET" and f"/packages/{self.current.identifier}/pipelines?" in url]
        self.assertGreaterEqual(len(calls), 2)
        self.assertTrue(all(call["per_page"] == ["20"] for call in calls))
        self.assertEqual({"1", "2"}, {call["page"][0] for call in calls})
        self.assertFalse(any(method == "DELETE" for method, _, _ in self.server.calls))

    def test_failed_upload_receipt_cannot_trigger_any_rotation(self):
        receipt = self.current.receipt()
        receipt["complete_readback"] = False
        fixtures.save(self.receipt_path, receipt)
        self.blocked()

    def test_wrong_project_package_version_manifest_and_file_ids_reject(self):
        for key, value in [("project_id", "7"), ("package_name", "imperathen-assets"),
                           ("package_version", "../assets"), ("package_id", 900)]:
            with self.subTest(field=key):
                receipt = self.current.receipt()
                receipt[key] = value
                fixtures.save(self.receipt_path, receipt)
                self.blocked()
        for field, value in [("file_id", 123), ("sha256", "0"*64), ("bytes", 1), ("download_url", "https://example.test/")]:
            with self.subTest(file_field=field):
                receipt = self.current.receipt()
                receipt["files"][0][field] = value
                fixtures.save(self.receipt_path, receipt)
                self.blocked()

    def test_wrong_or_truncated_apk_stream_never_displaces_old_versions(self):
        key = (106, self.current.inputs.apk.name)
        for body in [self.current.inputs.data[:-1], b"X"+self.current.inputs.data[1:], self.current.inputs.data+b"X"]:
            with self.subTest(bytes=len(body)):
                self.server.corrupt_body[key] = body
                self.blocked()
        self.assertEqual([], self.server.retired())

    def test_partial_http_response_and_content_range_fail(self):
        name = self.current.inputs.apk.name
        self.server.response_status[name] = 206
        self.blocked()
        self.server.response_status[name] = 200
        self.server.response_headers[name] = {"Content-Range": "bytes 0-10/100"}
        self.blocked()

    def test_real_signature_mismatch_is_not_replaced_by_manifest_certificate(self):
        self.bad_signer = True
        self.blocked()

    def test_oldest_apk_with_unexpected_fresh_certificate_blocks_all_retirement(self):
        self.bad_signer_package_ids = {101}
        self.blocked()
        self.assertFalse(any(method == "DELETE" for method, _, _ in self.server.calls))

    def test_oldest_manifest_certificate_cannot_override_actual_apk_signer(self):
        oldest = self.server.packages[101]
        oldest.manifest["signer_certificates_sha256"] = ["0" * 64]
        oldest.publish_manifest()
        self.blocked()

    def test_production_package_identity_is_never_admitted_to_qa_retention(self):
        self.current.manifest["package"] = "at.heinz.imperathen"
        self.current.publish_manifest()
        fixtures.save(self.receipt_path, self.current.receipt())
        self.blocked()

    def test_canonical_tree_workflow_and_ci_pipeline_mismatches_fail(self):
        self.server.wrong_tree = True
        self.blocked()
        self.server.wrong_tree = False
        self.server.wrong_workflow = True
        self.blocked()
        self.server.wrong_workflow = False
        self.current.pipelines[0]["sha"] = "0"*40
        self.blocked()

    def test_explicit_pinned_java_environment_reaches_every_signer_without_tokens(self):
        environment = {"JAVA_HOME": "/verified/toolchain/jdk", "PATH": os.defpath, "LANG": "C.UTF-8",
                       "CI_JOB_TOKEN": TOKEN, "UNSAFE_ALIAS": "prefix-" + TOKEN}
        before = dict(environment)
        with mock.patch.dict(os.environ, {"JAVA_HOME": "/wrong/global/java"}):
            result = self.invoke(signer_environment=environment)
        self.assertTrue(result["rotation_complete"], result)
        self.assertEqual(before, environment)
        expected = {"JAVA_HOME": "/verified/toolchain/jdk", "PATH": os.defpath, "LANG": "C.UTF-8"}
        self.assertEqual([expected] * 6, self.observed_signer_environments)

    def test_publication_workflow_path_must_match_manifest_even_with_equal_bytes(self):
        self.current.publication["workflow"] = ".github/workflows/unrelated.yml"
        fixtures.save(self.current.inputs.directory / "PUBLICATION.json", self.current.publication)
        for row in self.current.manifest["files"]:
            if row["role"] == "source_publication":
                raw = (self.current.inputs.directory / row["filename"]).read_bytes()
                row.update(bytes=len(raw), sha256=g.local.digest(raw))
        self.current.publish_manifest()
        fixtures.save(self.receipt_path, self.current.receipt())
        self.blocked()

    def test_current_job_token_must_belong_to_fixed_project(self):
        self.server.wrong_job_project = True
        self.blocked()

    def test_missing_or_changed_complete_manifest_blocks(self):
        self.current.payload[g.MANIFEST] = b"{}"
        self.blocked()

    def test_extra_foreign_file_prevents_apk_delete(self):
        oldest = self.server.packages[101]
        oldest.file_rows.append({"id": 999, "package_id": 101, "file_name": "private-signing.keystore",
                                "size": 12, "file_sha256": "a"*64})
        self.blocked()

    def test_duplicate_filename_or_file_id_prevents_delete(self):
        oldest = self.server.packages[101]
        original = deepcopy(oldest.file_rows)
        oldest.file_rows.append(deepcopy(oldest.file_rows[0]))
        self.blocked()
        oldest.file_rows = original
        oldest.file_rows[1]["id"] = oldest.file_rows[0]["id"]
        self.blocked()

    def test_changed_file_identity_during_readback_is_detected(self):
        self.server.force_manifest_race = True
        self.blocked()

    def test_api_permission_failures_are_explicit_and_never_modify_permissions(self):
        for endpoint in ["/packages?", "/package_files?", "/pipelines?"]:
            with self.subTest(endpoint=endpoint):
                self.server.error_status = {endpoint: 403}
                result = self.blocked(category="permissions")
                self.assertEqual(403, result["failure"]["http_status"])
        self.assertFalse(any(method not in {"GET", "DELETE"} for method, _, _ in self.server.calls))

    def test_delete_403_is_blocked_without_claiming_five(self):
        self.server.delete_status = 403
        result = self.blocked(category="permissions")
        self.assertEqual("request_outcome_unknown", result["deletion_events"][0]["state"])
        self.assertNotIn("verified_versions_remaining", result)

    def test_delete_202_or_404_is_not_a_confirmed_success(self):
        for status in [202, 404]:
            with self.subTest(status=status):
                self.server.delete_status = status
                self.blocked()

    def test_post_delete_readable_apk_blocks_completion(self):
        self.server.keep_deleted_readable = True
        result = self.invoke()
        self.assertEqual([101], self.server.retired())
        self.assertFalse(result["rotation_complete"])
        self.assertTrue(result["status"].startswith("blocked"))
        self.assertFalse(result["deletion_events"][0]["absence_confirmed"])

    def test_missing_small_receipt_is_never_reclassified_as_retired(self):
        oldest = self.server.packages[101]
        name = "PUBLICATION.json"
        oldest.file_rows = [row for row in oldest.file_rows if row["file_name"] != name]
        oldest.payload.pop(name)
        self.blocked()

    def test_retired_archive_with_changed_receipt_blocks_further_retirement(self):
        self.assertTrue(self.invoke()["rotation_complete"])
        self.server.packages[107] = Package(self.root, 7)
        fixtures.save(self.receipt_path, self.server.packages[107].receipt())
        self.server.corrupt_body[(101, "certificate-proof.txt")] = b"wrong preserved certificate"
        self.server.calls.clear()
        result = self.invoke()
        self.assertEqual("blocked_validation", result["status"], result)
        self.assertEqual([101], self.server.retired())
        self.assertFalse(any(method == "DELETE" for method, _, _ in self.server.calls))

    def test_post_delete_receipt_loss_blocks_completion_and_further_deletions(self):
        seventh = Package(self.root, 7)
        self.server.packages[107] = seventh
        fixtures.save(self.receipt_path, seventh.receipt())
        self.server.drop_receipt_after_delete = "PUBLICATION.json"
        result = self.invoke()
        self.assertEqual("blocked_validation", result["status"], result)
        self.assertFalse(result["rotation_complete"])
        self.assertEqual([101], self.server.retired())
        self.assertFalse(result["deletion_events"][0]["absence_confirmed"])

    def test_incomplete_unmarked_upload_is_untouched_and_not_counted(self):
        seventh = Package(self.root, 7)
        seventh.payload.pop(g.MANIFEST)
        seventh.file_rows = [row for row in seventh.file_rows if row["file_name"] != g.MANIFEST]
        self.server.packages[107] = seventh
        result = self.invoke()
        self.assertEqual([101], self.server.retired())
        self.assertFalse(result["rotation_complete"])
        self.assertEqual([{"package_id": 107, "reason": "no_complete_ownership_manifest"}], result["untouched"])

    def test_guarded_delete_itself_rechecks_name_and_file_ids(self):
        with mock.patch.object(g.urllib.request, "build_opener", return_value=self.server):
            client = g.Client(TOKEN)
            with self.assertRaises(g.RegistryError):
                client.delete_apk(900, expected=self.server.foreign, files={g.MANIFEST: {}}, manifest={}, apk={})
            oldest = self.server.packages[101]
            files = g.catalog(oldest.file_rows, 101)
            for apk in [files["PUBLICATION.json"], {**files[oldest.inputs.apk.name], "file_id": 99999}]:
                with self.subTest(apk=apk), self.assertRaises(g.RegistryError):
                    client.delete_apk(101, expected=oldest.metadata, files=files, manifest=oldest.manifest, apk=apk)
            oldest.file_rows[0]["id"] += 1
            with self.assertRaises(g.RegistryError):
                client.delete_apk(101, expected=oldest.metadata, files=files,
                                  manifest=oldest.manifest, apk=files[oldest.inputs.apk.name])
        self.assertEqual([], self.server.retired())
        self.assertFalse(any(method == "DELETE" for method, _, _ in self.server.calls))

    def test_whole_package_delete_and_unscoped_endpoints_are_rejected_before_http(self):
        with mock.patch.object(g.urllib.request, "build_opener", return_value=self.server):
            client = g.Client(TOKEN)
            for url in [g.BASE + "/packages/101", g.BASE + "/packages/101/package_files",
                        g.BASE + "/packages/101/package_files/10101?extra=1",
                        g.BASE.replace(str(g.PROJECT_ID), "7") + "/packages/101/package_files/10101"]:
                with self.subTest(url=url), self.assertRaises(g.RegistryError):
                    with client.response(url, method="DELETE"):
                        self.fail("Unscoped DELETE reached HTTP transport")
        self.assertEqual([], self.server.calls)

    def test_journal_symlink_or_unrelated_output_is_never_overwritten(self):
        protected = self.root / "protected.json"
        protected.write_text('{"private":"keep"}')
        self.report_path.symlink_to(protected)
        with self.assertRaises((OSError, g.RegistryError, g.local.RetentionError)):
            self.invoke()
        self.assertEqual('{"private":"keep"}', protected.read_text())
        self.report_path.unlink()
        self.report_path.write_text('{"unrelated":"keep"}')
        with self.assertRaises(g.RegistryError):
            self.invoke()
        self.assertEqual([], self.server.retired())

    def test_journal_disk_failure_before_delete_preserves_old_apks(self):
        actual = g.Journal.save
        def fail(journal, report):
            if report["deletion_events"]:
                raise OSError("synthetic disk full")
            return actual(journal, report)
        with mock.patch.object(g.Journal, "save", fail):
            with self.assertRaises(OSError):
                self.invoke()
        self.assertEqual([], self.server.retired())

    def _crash(self, stage):
        actual = g.Journal.save
        def child():
            def crash(journal, report):
                actual(journal, report)
                if report["deletion_events"] and report["deletion_events"][-1]["state"] == stage:
                    os._exit(91)
            if stage == "server_deleted":
                self.server.crash_after_delete = True
                self.invoke()
            else:
                with mock.patch.object(g.Journal, "save", crash):
                    self.invoke()
            os._exit(2)
        process = multiprocessing.get_context("fork").Process(target=child)
        process.start()
        process.join(20)
        if process.is_alive():
            process.terminate()
            process.join()
            self.fail("Bounded crash probe timed out")
        self.assertEqual(91, process.exitcode)

    def test_process_death_after_durable_intent_performs_no_early_delete(self):
        self._crash("prepared")
        self.assertEqual([], self.server.retired())
        self.assertEqual("prepared", json.loads(self.report_path.read_bytes())["deletion_events"][0]["state"])
        result = self.invoke()
        self.assertTrue(result["rotation_complete"], result)
        self.assertEqual([101], self.server.retired())

    def test_process_death_after_server_delete_does_not_delete_a_sixth_survivor(self):
        self._crash("server_deleted")
        self.assertEqual([101], self.server.retired())
        result = self.invoke()
        self.assertTrue(result["rotation_complete"], result)
        self.assertEqual([101], self.server.retired())
        self.assertEqual([], result["deleted_package_ids"])
        self.assertEqual([101], [r["package_id"] for r in result["retired"]])
        self.assertEqual(7, len(result["retired"][0]["readbacks"]))

    def test_process_death_after_204_before_confirmation_is_safely_reaudited(self):
        self._crash("delete_responded")
        self.assertEqual([101], self.server.retired())
        result = self.invoke()
        self.assertTrue(result["rotation_complete"], result)
        self.assertEqual([101], self.server.retired())

    def test_https_redirects_shed_token_and_downgrades_are_blocked(self):
        calls = []
        class Redirect:
            def open(self, request, timeout=None):
                calls.append(request)
                if len(calls) == 1:
                    raise urllib.error.HTTPError(request.full_url, 302, "redirect",
                        {"Location": "https://objects.example.test/blob"}, io.BytesIO())
                return Reply(b"data", request.full_url)
        with mock.patch.object(g.urllib.request, "build_opener", return_value=Redirect()):
            client = g.Client(TOKEN)
            with client.response(g.file_url(self.current.version, self.current.inputs.apk.name), redirects=True) as response:
                self.assertEqual(b"data", response.read())
        self.assertEqual(TOKEN, calls[0].get_header("Job-token"))
        self.assertIsNone(calls[1].get_header("Job-token"))
        class Downgrade:
            def open(self, request, timeout=None):
                raise urllib.error.HTTPError(request.full_url, 302, "redirect", {"Location": "http://objects.example.test/blob"}, io.BytesIO())
        with mock.patch.object(g.urllib.request, "build_opener", return_value=Downgrade()):
            with self.assertRaises(g.local.RetentionError):
                with g.Client(TOKEN).response(g.file_url(self.current.version, self.current.inputs.apk.name), redirects=True):
                    pass


if __name__ == "__main__":
    if "--with-publisher" in sys.argv:
        sys.argv.remove("--with-publisher")
        MANIFEST_FACTORY = module("actual_registry_publisher_contract", ROOT / "tools/ci/gitlab_candidate_package.py").prepare_manifest
    unittest.main(verbosity=2)
