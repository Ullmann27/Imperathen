"""Boundary tests only: these fixtures are not Android builds or device tests."""
import base64
import hashlib
import http.client
from http.server import ThreadingHTTPServer
import importlib.util
import json
from pathlib import Path
import tempfile
import threading
import unittest

ROOT = Path(__file__).resolve().parents[1]


def module(name):
    spec = importlib.util.spec_from_file_location(name, ROOT / "infra/render" / (name + ".py"))
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


PUBLISH = module("publish_status")
RUN = module("run_build")
SERVER = module("status_server")


def receipt():
    return {
        "repository": "Ullmann27/Imperathen", "provider": "render", "passed": True,
        "release_approved": False, "same_commit_dual_platform_acceptance": False,
        "product_source_commit": "a" * 40, "product_source_tree": "b" * 40,
        "recipe": "release", "job": "real-city-arm64-qa-apk",
        "private_input": "NEVER-PUBLISH-THIS",
    }


class DeliveryTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.apk = self.root / "fixture.apk"
        self.apk.write_bytes(bytes(range(256)) * 1024)
        sha = hashlib.sha256(self.apk.read_bytes()).hexdigest()
        self.identity = {
            "filename": "IMPERATHEN-" + sha + ".apk",
            "sha256": sha, "bytes": self.apk.stat().st_size,
            "separate_qa_application": True,
        }
        self.output = self.root / "public/status.json"

    def tearDown(self):
        self.temporary.cleanup()

    def test_failing_job_cannot_publish(self):
        value = receipt()
        value["passed"] = False
        with self.assertRaises(ValueError):
            PUBLISH.publish(value, self.output, self.apk, self.identity)
        self.assertFalse(self.output.parent.exists())

    def test_changed_apk_cannot_publish(self):
        self.apk.write_bytes(b"changed")
        with self.assertRaises(ValueError):
            PUBLISH.publish(receipt(), self.output, self.apk, self.identity)
        self.assertFalse(self.output.parent.exists())

    def test_path_escape_cannot_publish(self):
        self.identity["filename"] = "../outside.apk"
        with self.assertRaises(ValueError):
            PUBLISH.publish(receipt(), self.output, self.apk, self.identity)
        self.assertFalse((self.root / "outside.apk").exists())

    def test_previous_publication_is_preserved(self):
        self.output.parent.mkdir()
        self.output.write_text("existing")
        with self.assertRaises(ValueError):
            PUBLISH.publish(receipt(), self.output, self.apk, self.identity)
        self.assertEqual(self.output.read_text(), "existing")

    def test_receipt_is_bounded_and_honest(self):
        PUBLISH.publish(receipt(), self.output, self.apk, self.identity)
        value = json.loads(self.output.read_text())
        self.assertTrue(value["apk_published"])
        self.assertFalse(value["release_approved"])
        self.assertEqual(value["physical_device_test"], "not_run")
        self.assertNotIn("NEVER-PUBLISH-THIS", self.output.read_text())
        copied = self.output.parent / self.identity["filename"]
        self.assertEqual(copied.read_bytes(), self.apk.read_bytes())
        self.assertEqual(copied.stat().st_mode & 0o777, 0o644)

    def test_partial_signer_is_rejected(self):
        with self.assertRaises(ValueError):
            RUN.signing_environment(self.root / "missing", {RUN.SIGNING_KEYS[0]: "sensitive"})

    def test_secret_does_not_override_other_configuration(self):
        secret = self.root / "signing.json"
        values = dict(zip(RUN.SIGNING_KEYS, [base64.b64encode(b"fixture").decode(), "c" * 64, "owner", "private"]))
        secret.write_text(json.dumps({**values, "RENDER_GIT_COMMIT": "d" * 40}))
        with self.assertRaises(ValueError):
            RUN.signing_environment(secret, {})
        secret.write_text(json.dumps(values))
        self.assertEqual(RUN.signing_environment(secret, {"unchanged": "yes"})["unchanged"], "yes")

    def test_actual_render_sha_needs_no_manual_keyword(self):
        environment = {"RENDER": "true", "RENDER_GIT_REPO_SLUG": "Ullmann27/Imperathen",
                       "RENDER_GIT_COMMIT": "a" * 40}
        self.assertEqual(RUN.expected_commit(environment), "a" * 40)
        environment["IMPERATHEN_EXPECTED_SOURCE_SHA"] = "b" * 40
        with self.assertRaises(ValueError):
            RUN.expected_commit(environment)

    def test_ranges(self):
        self.assertEqual(SERVER.range_bounds("bytes=2-5", 10), (2, 5))
        self.assertEqual(SERVER.range_bounds("bytes=-3", 10), (7, 9))
        self.assertEqual(SERVER.range_bounds("bytes=7-", 10), (7, 9))
        for value in ("bytes=-0", "bytes=10-", "bytes=5-1", "bytes=0-1,4-5"):
            with self.assertRaises(ValueError):
                SERVER.range_bounds(value, 10)

    def test_streaming_download_head_resume_and_private_paths(self):
        PUBLISH.publish(receipt(), self.output, self.apk, self.identity)
        previous = SERVER.PUBLIC
        SERVER.PUBLIC = self.output.parent
        server = ThreadingHTTPServer(("127.0.0.1", 0), SERVER.Handler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        connection = http.client.HTTPConnection("127.0.0.1", server.server_port)
        try:
            target = "/" + self.identity["filename"]
            connection.request("GET", target, headers={"Range": "bytes=100-999"})
            response = connection.getresponse()
            self.assertEqual(response.status, 206)
            self.assertEqual(response.read(), self.apk.read_bytes()[100:1000])
            connection.request("HEAD", target)
            response = connection.getresponse()
            self.assertEqual(response.status, 200)
            self.assertEqual(int(response.getheader("Content-Length")), self.identity["bytes"])
            self.assertEqual(response.read(), b"")
            for target in ("/../fixture.apk", "/%2e%2e/fixture.apk", "/run/secrets/imperathen-signing.json"):
                connection.request("GET", target)
                response = connection.getresponse()
                self.assertEqual(response.status, 404)
                response.read()
        finally:
            connection.close()
            server.shutdown()
            server.server_close()
            thread.join()
            SERVER.PUBLIC = previous


if __name__ == "__main__":
    unittest.main()
