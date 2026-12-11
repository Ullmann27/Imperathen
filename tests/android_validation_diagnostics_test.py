"""Real failing subprocesses must retain diagnostics without promoting an APK."""
from __future__ import annotations

from argparse import Namespace
from contextlib import redirect_stdout
import io
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import build_android_prototype as builder


class ValidationDiagnosticsTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="imperathen-validation-diagnostics-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.project = self.root / "prototype"
        self.project.mkdir()
        (self.project / "project.godot").write_text("explicit builder control-flow fixture")
        (self.project / "assets").mkdir()
        (self.project / "assets/original.glb").write_bytes(b"explicit original-resource control fixture")
        (self.project / "fixture.gd").write_text("extends Node\n")
        (self.project / "metadata.json").write_text('{"explicit_control_fixture":true}\n')
        self.output = self.root / "out/candidate.apk"
        self.output.parent.mkdir()
        self.previous = {self.output: b"previous verified APK",
                         self.output.with_suffix(".validation.json"): b'{"previous_validation":true}\n',
                         self.output.with_suffix(".build.json"): b'{"previous_build":true}\n'}
        for path, body in self.previous.items():
            path.write_bytes(body)
        self.validator = self.root / "validator_fixture.py"
        self.validator.write_text('''import hashlib,json,os,sys,time
from pathlib import Path
apk=Path(sys.argv[sys.argv.index("--apk")+1])
report=Path(sys.argv[sys.argv.index("--report")+1])
mode=os.environ["FIXTURE_REPORT_MODE"]
document={"overall_status":mode,"passed":mode=="pass",
          "apk":{"path":str(apk),"sha256":hashlib.sha256(apk.read_bytes()).hexdigest()},
          "checks":[{"id":"launcher_activity","status":"incomplete","required":True}],
          "inventory":"x"*20000}
if mode=="malformed":report.write_text("{broken fixture report")
elif mode!="missing":report.write_text(json.dumps(document)+"\\n")
print("validator began "+os.environ["FIXTURE_TEST_TOKEN"],flush=True)
print("x"*20000,flush=True)
print("validator ended",flush=True)
if mode=="timeout":time.sleep(5)
sys.exit(int(os.environ["FIXTURE_EXIT"]))
''')
        self.toolchain = {"project": str(self.project), "source_sha256": builder.source_fingerprint(self.project),
                          "godot": "explicit-fixture-engine", "validator": str(self.validator),
                          "sdk_root": str(self.root / "sdk"), "expected_signer_sha256": None}
        self.proof = {"source_commit": "a" * 40, "source_fingerprint": "b" * 64}

    def execute(self, *, mode="incomplete", exit_code=2, timeout=5, copy_mutation=None,
                mutate_before_promotion=None):
        args = Namespace(output=self.output, motion_evidence=self.root / "motion-evidence", abi="arm64-v8a",
                         renderer="compatibility", timeout=timeout, qa_package=True)
        environment = {"PATH": os.defpath, "LANG": "C.UTF-8", "FIXTURE_REPORT_MODE": mode,
                       "FIXTURE_EXIT": str(exit_code), "FIXTURE_TEST_TOKEN": "private-fixture-token"}
        original_run = builder.run
        self.import_project = None
        self.export_project = None
        self.validator_project = None

        def actual_validator_only(command, env, label, **kwargs):
            if "--editor" in command:
                self.import_project = Path(command[command.index("--path") + 1])
                cache = self.import_project / ".godot/imported/explicit-cache-fixture.scn"
                cache.parent.mkdir(parents=True)
                cache.write_bytes(b"explicit newly imported cache fixture")
                return ""
            if "--export-debug" in command:
                self.export_project = Path(command[command.index("--path") + 1])
                if copy_mutation is not None:
                    changed = self.export_project / copy_mutation
                    changed.write_bytes(changed.read_bytes() + b"changed during export")
                Path(command[-1]).write_bytes(b"new unvalidated export fixture")
                return ""
            if len(command) > 1 and command[1] == str(self.validator):
                self.validator_project = Path(command[command.index("--source-root") + 1])
                return original_run(command, env, label, **kwargs)
            return ""

        self.console = io.StringIO()
        with mock.patch.object(builder, "REPOSITORY", self.root), \
                mock.patch.object(builder, "require_export", return_value=self.proof), \
                mock.patch.object(builder, "gate_digest", return_value="c" * 64), \
                mock.patch.object(builder, "verify_world_quality", return_value="e" * 64), \
                mock.patch.object(builder, "verify_build_source"), \
                mock.patch.object(builder, "configure_copy"), \
                mock.patch.object(builder, "write_isolated_settings"), \
                mock.patch.object(builder, "verify_version_identity"), \
                mock.patch.object(builder, "verify_signing_identity") as signer, \
                mock.patch.object(builder, "run", side_effect=actual_validator_only), redirect_stdout(self.console):
            if mutate_before_promotion is not None:
                def signed_fixture(apk, *unused, **unused_options):
                    changed = self.export_project / mutate_before_promotion
                    changed.write_bytes(changed.read_bytes() + b"changed after successful validation")
                    return {"apk_sha256": builder.file_sha256(apk)}
                signer.side_effect = signed_fixture
            with self.assertRaises((builder.BuildError, ValueError)) as rejected:
                builder.build(args, self.toolchain, environment)
            self.rejection = str(rejected.exception)
            if mutate_before_promotion is None:
                signer.assert_not_called()
            else:
                signer.assert_called_once()
        for path, original in self.previous.items():
            self.assertEqual(path.read_bytes(), original, str(path))
        self.assertNotIn("ANDROID_BUILD_PASS", self.console.getvalue())
        self.assertLess(len(self.console.getvalue()), 4000)
        self.assertNotIn("private-fixture-token", self.console.getvalue())

    def test_validator_binds_the_actual_freshly_imported_export_copy(self):
        self.execute()
        self.assertEqual(self.validator_project, self.import_project)
        self.assertEqual(self.validator_project, self.export_project)
        self.assertNotEqual(self.validator_project, self.project)
        self.assertFalse((self.project / ".godot").exists())
        self.assertEqual(builder.source_fingerprint(self.project), self.toolchain["source_sha256"])

    def test_changed_raw_export_source_is_rejected_before_validation_or_promotion(self):
        for relative in ("assets/original.glb", "fixture.gd", "metadata.json", "project.godot"):
            with self.subTest(source=relative):
                self.execute(copy_mutation=relative)
                self.assertIn("configured export source changed during Godot", self.rejection)
                self.assertIsNone(self.validator_project)
                self.assertEqual(builder.source_fingerprint(self.project), self.toolchain["source_sha256"])
                self.assertFalse(list(self.output.parent.glob("candidate.validation-*.json")))

    def test_source_change_after_successful_validation_stops_promotion(self):
        self.execute(mode="pass", exit_code=0, mutate_before_promotion="fixture.gd")
        self.assertIn("configured export source changed before APK promotion", self.rejection)
        self.assertEqual(self.validator_project, self.export_project)
        report = json.loads(next(self.output.parent.glob("candidate.validation-*.json")).read_text())
        self.assertEqual(report["overall_status"], "pass")
        self.assertTrue(report["passed"])
        self.assertEqual(builder.source_fingerprint(self.project), self.toolchain["source_sha256"])

    def test_failed_validator_retains_full_report_and_redacted_log_after_temp_cleanup(self):
        self.execute()
        reports = list(self.output.parent.glob("candidate.validation-*.json"))
        self.assertEqual(len(reports), 1)
        report = json.loads(reports[0].read_text())
        self.assertEqual(report["inventory"], "x" * 20000)
        self.assertEqual(report["overall_status"], "incomplete")
        self.assertFalse(Path(report["apk"]["path"]).exists())
        raw_log = reports[0].with_suffix(".log").read_text()
        self.assertIn("validator began [REDACTED]", raw_log)
        self.assertIn("x" * 20000, raw_log)
        self.assertIn("validator ended", raw_log)
        self.assertNotIn("private-fixture-token", raw_log)
        self.assertIn('"required_nonpass_count": 1', self.console.getvalue())
        self.assertIn('"id": "launcher_activity"', self.console.getvalue())

    def test_repeated_failures_preserve_both_independent_attempts(self):
        self.execute()
        first = set(self.output.parent.glob("candidate.validation-*.json"))
        self.execute()
        second = set(self.output.parent.glob("candidate.validation-*.json"))
        self.assertEqual(len(first), 1)
        self.assertEqual(len(second), 2)
        self.assertTrue(first < second)

    def test_exit_zero_cannot_promote_a_failed_report(self):
        self.execute(mode="fail", exit_code=0)
        report = json.loads(next(self.output.parent.glob("candidate.validation-*.json")).read_text())
        self.assertEqual(report["overall_status"], "fail")

    def test_missing_report_keeps_actual_stderr_stdout_without_using_old_success(self):
        self.execute(mode="missing")
        self.assertEqual(list(self.output.parent.glob("candidate.validation-*.json")), [])
        log = next(self.output.parent.glob("candidate.validation-*.log")).read_text()
        self.assertIn("validator ended", log)
        self.assertIn('"report": null', self.console.getvalue())

    def test_malformed_report_is_retained_verbatim_but_cannot_promote(self):
        self.execute(mode="malformed", exit_code=0)
        report = next(self.output.parent.glob("candidate.validation-*.json"))
        self.assertEqual(report.read_text(), "{broken fixture report")
        self.assertIn('"report_parse_error": true', self.console.getvalue())

    def test_timeout_retains_report_and_partial_output_without_success(self):
        self.execute(mode="timeout", timeout=0.5)
        report = next(self.output.parent.glob("candidate.validation-*.json"))
        self.assertEqual(json.loads(report.read_text())["overall_status"], "timeout")
        self.assertIn("validator began [REDACTED]", report.with_suffix(".log").read_text())


if __name__ == "__main__":
    unittest.main()
