"""Registry protocol controls with synthetic bytes; no real APK or network acceptance."""
from __future__ import annotations

import hashlib
import importlib.util
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("candidate_package_under_test", ROOT / "tools/ci/gitlab_candidate_package.py")
R = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(R)


class Response:
    def __init__(self, status, body=b"", headers=None):
        self.status, self.body, self.headers = status, io.BytesIO(body), headers or {}
        self.read_sizes = []

    def getheader(self, name):
        return self.headers.get(name)

    def read(self, size):
        self.read_sizes.append(size)
        return self.body.read(size)


class Connection:
    def __init__(self, network, host):
        self.network, self.host = network, host
        self.headers, self.sent, self.max_chunk, self.checksum = {}, 0, 0, hashlib.sha256()
        network.connections.append(self)

    def request(self, method, path, headers):
        self.method, self.path, self.headers = method, path, headers

    def putrequest(self, method, path):
        self.method, self.path = method, path

    def putheader(self, key, value):
        self.headers[key] = value

    def endheaders(self):
        pass

    def send(self, data):
        self.sent += len(data)
        self.max_chunk = max(self.max_chunk, len(data))
        self.checksum.update(data)

    def getresponse(self):
        return self.network.responses.pop(0)

    def close(self):
        pass


class Network:
    def __init__(self, *responses):
        self.responses, self.connections = list(responses), []

    def connect(self, host, timeout):
        return Connection(self, host)


class ProtocolTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        self.path = self.directory / "IMPERATHEN-transport-fixture.apk"
        self.data = b"transport-only, not an APK\n" * 50000
        self.path.write_bytes(self.data)
        self.record = R.file_record(self.path, "apk")
        self.version = "a" * 40 + "-123"
        self.url = R.package_url(self.version, self.path.name)

    def test_full_streaming_get_reads_every_byte(self):
        response = Response(200, self.data, {"Content-Length": str(len(self.data))})
        network = Network(response)
        value = R.RegistryClient("unit-token-not-real", network.connect).readback(self.url, self.record)
        self.assertEqual(value["bytes"], len(self.data))
        self.assertEqual(value["sha256"], hashlib.sha256(self.data).hexdigest())
        self.assertEqual(value["access"], "public")
        self.assertTrue(value["verified"])
        self.assertTrue(all(size <= R.CHUNK for size in response.read_sizes))
        self.assertNotIn("JOB-TOKEN", network.connections[0].headers)

    def test_truncation_hash_length_partial_response_and_encoding_fail(self):
        cases = [
            Response(200, self.data[:-1]),
            Response(200, b"x" + self.data[1:]),
            Response(200, self.data, {"Content-Length": str(len(self.data) + 1)}),
            Response(206, self.data),
            Response(200, self.data, {"Content-Encoding": "gzip"}),
        ]
        for response in cases:
            with self.subTest(status=response.status, headers=response.headers), self.assertRaises(R.RegistryError):
                network = Network(response)
                R.RegistryClient("unit-token-not-real", network.connect).readback(self.url, self.record)

    def test_authenticated_redirect_never_leaks_token_to_storage(self):
        network = Network(Response(403), Response(302, headers={
            "Location": "https://storage.googleapis.com/gitlab-fixture/object?signature=not-a-real-signature"}),
            Response(200, self.data))
        result = R.RegistryClient("unit-token-not-real", network.connect).readback(self.url, self.record)
        self.assertEqual(result["access"], "gitlab-authenticated")
        self.assertNotIn("JOB-TOKEN", network.connections[0].headers)
        self.assertEqual(network.connections[1].headers["JOB-TOKEN"], "unit-token-not-real")
        self.assertNotIn("JOB-TOKEN", network.connections[2].headers)
        self.assertNotIn("signature", json.dumps(result))
        for url in ("http://gitlab.com/path", "https://localhost/path", "https://gitlab.com.evil.invalid/path",
                    "https://user:password@gitlab.com/path", "https://gitlab.com:444/path"):
            with self.subTest(url=url), self.assertRaises(R.RegistryError):
                R.RegistryClient._destination(url, self.url)

    def test_put_streams_bounded_chunks_and_requires_201(self):
        network = Network(Response(201, b'{"message":"201 Created"}'))
        R.RegistryClient("unit-token-not-real", network.connect).put(self.url, self.path, self.record)
        connection = network.connections[0]
        self.assertEqual(connection.sent, len(self.data))
        self.assertLessEqual(connection.max_chunk, R.CHUNK)
        self.assertEqual(connection.checksum.hexdigest(), self.record["sha256"])
        self.assertEqual(connection.headers["Content-Length"], str(len(self.data)))
        self.assertEqual(connection.headers["JOB-TOKEN"], "unit-token-not-real")
        network = Network(Response(403, b"body intentionally never printed"))
        with self.assertRaisesRegex(R.RegistryError, "201 Created"):
            R.RegistryClient("unit-token-not-real", network.connect).put(self.url, self.path, self.record)

    def test_local_change_and_foreign_upload_destination_are_rejected(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        with self.assertRaisesRegex(R.RegistryError, "fixed project"):
            client.put(self.url.replace("89577832", "88341388"), self.path, self.record)
        self.path.write_bytes(b"changed local bytes")
        with self.assertRaisesRegex(R.RegistryError, "changed before"):
            client.put(self.url, self.path, self.record)

    def test_existing_identical_file_is_reused_without_put(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        readback = {"verified": True, "bytes": self.record["bytes"], "sha256": self.record["sha256"]}
        with patch.object(client, "readback", return_value=readback), patch.object(client, "put") as put:
            value = client.ensure_file(self.version, self.directory, self.record)
        self.assertFalse(value["uploaded"])
        put.assert_not_called()

    def test_missing_get_cannot_overwrite_registered_filename(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        packages = [{"id": 7, "name": R.PACKAGE_NAME, "version": self.version, "package_type": "generic"}]
        with patch.object(client, "list_all", side_effect=[packages, [{"file_name": self.path.name}]]), \
                patch.object(client, "readback", return_value=None), patch.object(client, "put") as put:
            with self.assertRaisesRegex(R.RegistryError, "never overwrite"):
                client.ensure_file(self.version, self.directory, self.record)
        put.assert_not_called()

    def test_manifested_version_with_retired_apk_cannot_be_resurrected(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        packages = [{"id": 7, "name": R.PACKAGE_NAME, "version": self.version, "package_type": "generic"}]
        files = [{"file_name": R.MANIFEST_NAME}, {"file_name": "PUBLICATION.json"}]
        with patch.object(client, "list_all", side_effect=[packages, files]), \
                patch.object(client, "readback", return_value=None), patch.object(client, "put") as put:
            with self.assertRaisesRegex(R.RegistryError, "completed.*never resurrect"):
                client.ensure_file(self.version, self.directory, self.record)
        put.assert_not_called()

    def test_incomplete_version_without_manifest_can_resume_missing_file(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        packages = [{"id": 7, "name": R.PACKAGE_NAME, "version": self.version, "package_type": "generic"}]
        readback = {"verified": True, "bytes": self.record["bytes"], "sha256": self.record["sha256"]}
        with patch.object(client, "list_all", side_effect=[packages, [{"file_name": "PUBLICATION.json"}]]), \
                patch.object(client, "readback", side_effect=[None, readback]), patch.object(client, "put") as put:
            result = client.ensure_file(self.version, self.directory, self.record)
        self.assertTrue(result["uploaded"])
        put.assert_called_once()

    def test_all_metadata_pages_are_read_and_loops_rejected(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        with patch.object(client, "json_get", side_effect=[([{"id": i} for i in range(100)], "2"),
                                                         ([{"id": 100}], "")]) as call:
            rows = client.list_all(R.API_ROOT, {"package_name": R.PACKAGE_NAME})
        self.assertEqual(len(rows), 101)
        self.assertIn("page=2", call.call_args.args[0])
        with patch.object(client, "json_get", return_value=([{"id": 1}], "1")):
            with self.assertRaisesRegex(R.RegistryError, "looping"):
                client.list_all(R.API_ROOT)


class PublicationFixture(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.directory = self.base / "verified"
        self.directory.mkdir()
        # Synthetic transport bytes only. Real APK acceptance remains upstream
        # and the retention guard invokes the original signer verifier again.
        self.apk = self.directory / "IMPERATHEN-fixture.apk"
        self.apk.write_bytes(b"synthetic transport fixture, not a valid Android APK\n")
        checksum = R.digest(self.apk)
        signer = "f" * 64
        self.publication = {"repository": R.REPOSITORY, "project_id": R.PROJECT_ID, "provider": "gitlab",
            "recipe": "playable-snapshot", "product_source_commit": "a" * 40, "product_source_tree": "b" * 40,
            "ci_control_commit": "c" * 40, "ci_control_tree": "d" * 40, "pipeline_id": "456", "job_id": "123",
            "workflow": ".github/workflows/fold7-playable-snapshot.yml", "workflow_sha256": "e" * 64,
            "release_approved": False, "same_commit_dual_platform_acceptance": False,
            "candidate": {"path": "artifacts/mobile/" + self.apk.name, "bytes": self.apk.stat().st_size,
                          "sha256": checksum, "recipe": "playable-snapshot", "release_approved": False,
                          "same_commit_dual_platform_acceptance": False, "package": "at.heinz.imperathen.qa",
                          "signer_certificates_sha256": [signer]}, "receipts": []}
        build = {"status": "verified_test_snapshot_apk", "source_commit": "a" * 40, "apk": self.apk.name,
                 "apk_sha256": checksum, "apk_size_bytes": self.apk.stat().st_size, "package": "at.heinz.imperathen.qa",
                 "release_approved": False, "update_compatible_with_installed_imperathen": False,
                 "signing_identity": {"status": "verified", "apk_sha256": checksum,
                                      "signer_certificates_sha256": [signer]}}
        values = {self.apk.with_suffix(".build.json").name: build,
                  self.apk.with_suffix(".validation.json").name: {"passed": True},
                  "DELIVERY_STATUS.json": {"source_commit": "a" * 40, "release_approved": False,
                    "same_commit_dual_platform_acceptance": False, "open_motion_and_coverage_failures": ["unit-fixture"]}}
        for name, value in values.items():
            (self.directory / name).write_text(json.dumps(value))
        (self.directory / "certificate-proof.txt").write_text("Signer #1 certificate SHA-256 digest: " + signer + "\n")
        (self.directory / "SHA256SUMS.txt").write_text(checksum + "  artifacts/mobile/" + self.apk.name + "\n")
        for name in (*values, "certificate-proof.txt", "SHA256SUMS.txt"):
            path = self.directory / name
            self.publication["receipts"].append({"file": name, "bytes": path.stat().st_size, "sha256": R.digest(path)})
        self.publication["candidate"]["build_receipt_sha256"] = R.digest(self.apk.with_suffix(".build.json"))
        R.write_json(self.directory / "PUBLICATION.json", self.publication)
        self.job = {"id": 123, "pipeline": {"id": 456, "project_id": 89577832}, "commit": {"id": "c" * 40}}

    def test_manifest_contains_only_seven_exact_files_and_open_findings(self):
        (self.directory / "original-model.glb").write_bytes(b"never upload this source asset")
        value = R.prepare_manifest(self.directory, self.publication)
        self.assertEqual(len(value["files"]), 7)
        self.assertNotIn("original-model.glb", [row["filename"] for row in value["files"]])
        self.assertEqual(value["package_version"], "a" * 40 + "-123")
        self.assertFalse(value["release_approved"])
        self.assertFalse(value["same_commit_dual_platform_acceptance"])
        self.assertEqual(value["source_commit"], "a" * 40)

    def test_wrong_source_signer_or_mutated_receipt_blocks_before_upload(self):
        for mutation in ("source", "signer", "receipt"):
            with self.subTest(mutation=mutation):
                if mutation == "source":
                    value = dict(self.publication, project_id="88341388")
                else:
                    value = self.publication
                path = self.directory / ("certificate-proof.txt" if mutation == "signer" else "SHA256SUMS.txt")
                before = path.read_bytes()
                if mutation != "source":
                    path.write_bytes(b"changed evidence\n")
                try:
                    with self.assertRaises(R.RegistryError):
                        R.prepare_manifest(self.directory, value)
                finally:
                    path.write_bytes(before)

    def test_actual_job_api_binds_project_pipeline_and_control_commit(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        with patch.object(client, "json_get", return_value=(self.job, None)):
            value = R.actual_job(client, self.publication)
        self.assertEqual(value["project_id_source_fields"], {"pipeline.project_id": 89577832})
        for bad in (dict(self.job, id=999), dict(self.job, commit={"id": "e" * 40}),
                    dict(self.job, pipeline={"id": 456, "project_id": 88341388}),
                    dict(self.job, pipeline={"id": 999, "project_id": 89577832})):
            with self.subTest(bad=bad), patch.object(client, "json_get", return_value=(bad, None)):
                with self.assertRaises(R.RegistryError):
                    R.actual_job(client, self.publication)

    def test_signer_report_must_have_exact_digest_and_contiguous_signer_numbers(self):
        signer = self.publication["candidate"]["signer_certificates_sha256"][0]
        proof = self.directory / "certificate-proof.txt"
        record = next(row for row in self.publication["receipts"] if row["file"] == proof.name)
        for text in ("certificate SHA-256 digest: " + signer + "\n",
                     "Signer #1 certificate SHA-256 digest: " + signer + "0\n",
                     "Signer #2 certificate SHA-256 digest: " + signer + "\n",
                     "Signer #1 certificate SHA-256 digest: " + signer + "\n"
                     + "Source Stamp Signer certificate SHA-256 digest: " + "1" * 64 + "\n"):
            with self.subTest(text=text):
                proof.write_text(text)
                record.update(bytes=proof.stat().st_size, sha256=R.digest(proof))
                with self.assertRaises(R.RegistryError):
                    R.prepare_manifest(self.directory, self.publication)

    def test_metadata_duplicate_foreign_missing_and_wrong_hash_are_rejected(self):
        manifest = R.prepare_manifest(self.directory, self.publication)
        records = manifest["files"]
        package = {"id": 7, "name": R.PACKAGE_NAME, "version": manifest["package_version"], "package_type": "generic"}
        rows = [{"id": index + 1, "package_id": 7, "file_name": row["filename"], "size": row["bytes"],
                 "file_sha256": row["sha256"]} for index, row in enumerate(records)]
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        with patch.object(client, "list_all", side_effect=[[package], rows]):
            bound = R.bind_package_ids(client, manifest, records)
        self.assertEqual(bound["package_id"], 7)
        cases = [rows[:-1], rows + [rows[0]], [dict(rows[0], package_id=9)] + rows[1:],
                 [dict(rows[0], file_sha256="0" * 64)] + rows[1:],
                 [rows[0], dict(rows[1], id=rows[0]["id"])] + rows[2:]]
        for changed in cases:
            with self.subTest(count=len(changed)), patch.object(client, "list_all", side_effect=[[package], changed]):
                with self.assertRaises(R.RegistryError):
                    R.bind_package_ids(client, manifest, records)

    def test_manifest_is_last_and_success_requires_all_gets_and_metadata(self):
        fixture = self

        class FakeRegistry:
            def __init__(self):
                self.records = []

            def json_get(self, path):
                return fixture.job, None

            def ensure_file(self, version, directory, record):
                self.records.append(record)
                return {**record, "download_url": R.package_url(version, record["filename"]), "uploaded": True,
                        "readback": {"verified": True, "bytes": record["bytes"], "sha256": record["sha256"],
                                     "method": "unit HTTP boundary fixture", "access": "public"}}

            def list_all(self, path, parameters=None):
                if path == R.API_ROOT:
                    return [{"id": 7, "name": R.PACKAGE_NAME, "version": "a" * 40 + "-123", "package_type": "generic"}]
                return [{"id": index + 1, "package_id": 7, "file_name": row["filename"],
                         "size": row["bytes"], "file_sha256": row["sha256"]} for index, row in enumerate(self.records)]

        client = FakeRegistry()
        result = R.publish(self.directory, self.publication, "unit-token-not-real", self.base / "receipt.json", client=client)
        self.assertEqual(client.records[-1]["filename"], "REGISTRY_MANIFEST.json")
        self.assertEqual(len(result["files"]), 8)
        self.assertTrue(result["complete_readback"])
        self.assertEqual(result["package_id"], 7)
        self.assertEqual(result["remote_retention"]["status"], "not_yet_executed")
        self.assertNotIn("unit-token-not-real", json.dumps(result))
        self.assertNotIn("unit-token-not-real", (self.directory / "REGISTRY_MANIFEST.json").read_text())

    def test_failed_get_preserves_partial_receipt_without_complete_manifest(self):
        client = R.RegistryClient("unit-token-not-real", Network().connect)
        with patch.object(client, "json_get", return_value=(self.job, None)), \
                patch.object(client, "ensure_file", side_effect=R.RegistryError("Full GET mismatch")):
            with self.assertRaisesRegex(R.RegistryError, "Full GET mismatch"):
                R.publish(self.directory, self.publication, "unit-token-not-real", self.base / "blocked.json", client=client)
        result = json.loads((self.base / "blocked.json").read_text())
        self.assertFalse(result["complete_readback"])
        self.assertFalse((self.directory / "REGISTRY_MANIFEST.json").exists())


if __name__ == "__main__":
    unittest.main()
