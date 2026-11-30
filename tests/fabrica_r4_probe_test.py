"""Focused adapter controls. Synthetic bytes and Python processes are not Godot proofs."""
from __future__ import annotations

import importlib.util
import json
import os
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest

import yaml

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("fabrica_r4_probe_under_test", ROOT / "tools/ci/fabrica_r4_probe.py")
P = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(P)


class NativeProbeControls(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.base = Path(work.name)
        self.pattern = P.original_failure_pattern(ROOT)
        self.environment = P.CS.execution_environment({"PATH": os.environ["PATH"]})

    def native_output(self, name, text, code=0):
        return P.run_logged([os.sys.executable, "-c", "import sys; print(sys.argv[1]); sys.exit(int(sys.argv[2]))",
                             text, str(code)], self.base, self.environment, self.base / (name + ".log"),
                            10, self.pattern, "NATIVE_PASS")

    def test_zero_exit_with_engine_errors_never_passes(self):
        for index, prefix in enumerate(("SCRIPT ERROR:", "Parse Error:", "ERROR:", "USER ERROR:")):
            with self.subTest(prefix=prefix):
                result = self.native_output("bad-" + str(index), prefix + " actual error\nNATIVE_PASS")
                self.assertEqual(result["exit_code"], 0)
                self.assertFalse(result["passed"])
                self.assertIn(prefix, (self.base / result["log"]).read_text())

    def test_marker_exit_and_original_log_are_required(self):
        self.assertFalse(self.native_output("no-marker", "quiet output")["passed"])
        self.assertFalse(self.native_output("bad-exit", "NATIVE_PASS", 3)["passed"])
        result = self.native_output("good", "NATIVE_PASS")
        self.assertTrue(result["passed"])
        self.assertEqual(result["log_sha256"], P.CI.sha256(self.base / result["log"]))
        self.assertGreater(result["log_bytes"], 0)

    def test_existing_log_cannot_be_replaced(self):
        log = self.base / "preserved.log"
        log.write_text("original evidence")
        with self.assertRaises(FileExistsError):
            P.run_logged(["not-executed"], self.base, self.environment, log, 1)
        self.assertEqual(log.read_text(), "original evidence")

    def test_fixture_keeps_exact_inputs_and_detects_a_changed_original(self):
        source, fixture = self.base / "source", self.base / "fixture"
        module = SimpleNamespace(FABRICA_MANIFEST="prototype/assets/architecture/workplaces/fabrica_r4_manifest.json")
        files = [{"path": "prototype/assets/architecture/workplaces/original_" + str(i) + ".glb"} for i in range(11)]
        for relative in (*P.SOURCES, module.FABRICA_MANIFEST, *(row["path"] for row in files)):
            path = source / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(("explicitly synthetic fixture: " + relative).encode())
        records = P.prepare_fixture(source, fixture, {"files": files}, module)
        P.verify_fixture(fixture, records)
        self.assertFalse((fixture / "prototype/.godot").exists())
        self.assertEqual({row["path"] for row in records},
                         {*P.SOURCES, module.FABRICA_MANIFEST, *(row["path"] for row in files)})
        changed = fixture / files[-1]["path"]
        changed.write_bytes(changed.read_bytes() + b"changed")
        with self.assertRaisesRegex(ValueError, "changed an original"):
            P.verify_fixture(fixture, records)
        with self.assertRaisesRegex(ValueError, "already exists"):
            P.prepare_fixture(source, fixture, {"files": files}, module)

    def test_missing_native_test_stops_before_creating_fixture(self):
        source, fixture = self.base / "source", self.base / "fixture"
        source.mkdir()
        module = SimpleNamespace(FABRICA_MANIFEST="prototype/manifest.json")
        files = [{"path": "prototype/original_" + str(i) + ".glb"} for i in range(11)]
        with self.assertRaises(ValueError):
            P.prepare_fixture(source, fixture, {"files": files}, module)
        self.assertFalse(fixture.exists())

    def test_reports_need_actual_checks_and_explicit_acceptance_limits(self):
        path = self.base / "runtime.json"
        base = {"passed": True, "failures": [], "checks": 1, "render_accepted": False,
                "full_world_accepted": False, "android_accepted": False, "release_approved": False}
        path.write_text(json.dumps(base))
        self.assertTrue(P.verify_native_report(path)["passed"])
        for key, value in (("passed", "true"), ("failures", ["real failure"]), ("checks", True),
                           ("checks", 0), ("render_accepted", True), ("full_world_accepted", True),
                           ("android_accepted", True), ("release_approved", True)):
            path.write_text(json.dumps({**base, key: value}))
            with self.subTest(field=key, value=value), self.assertRaises(ValueError):
                P.verify_native_report(path)

    def test_fixed_probe_ref_does_not_change_original_canonical_source_or_forward_secrets(self):
        spec = importlib.util.spec_from_file_location("independent_original_canonical", ROOT / "tools/ci/canonical_source.py")
        original = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(original)
        self.assertEqual(P.CS.CANONICAL_REF, "refs/heads/integration/aeterna-resume-r4-20261130")
        self.assertEqual(original.CANONICAL_REF, "refs/heads/integration/github-gitlab-quality-local-apk-20261130")
        clean = P.CS.execution_environment({"CI_JOB_TOKEN": "synthetic-not-a-token",
                                            "IMPERATHEN_R4_REF": "refs/heads/main", "CI_COMMIT_SHA": "a" * 40})
        self.assertEqual(clean["CI_COMMIT_SHA"], "a" * 40)
        self.assertNotIn("CI_JOB_TOKEN", clean)
        self.assertNotIn("IMPERATHEN_R4_REF", clean)

    def test_job_remains_manual_supplemental_and_has_no_full_recipe_dependency(self):
        job = yaml.safe_load((ROOT / ".gitlab/ci/fabrica-r4.yml").read_text())["fabrica-r4-native-probe"]
        base = yaml.safe_load((ROOT / ".gitlab/ci/canonical-source.yml").read_text())[".canonical-source-manual"]
        self.assertEqual(job["extends"], ".canonical-source-manual")
        self.assertEqual(base["needs"], [])
        self.assertEqual(base["rules"][0]["when"], "manual")
        self.assertTrue(base["rules"][0]["allow_failure"])
        self.assertEqual(job["script"], ["python3 -B tools/ci/fabrica_r4_probe.py"])
        self.assertEqual(job["artifacts"]["when"], "always")
        self.assertIn("artifacts/**/*.apk", job["artifacts"]["exclude"])


if __name__ == "__main__":
    unittest.main()
