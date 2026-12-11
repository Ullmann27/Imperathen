import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("candidate_status", ROOT / "tools/ci/record_test_candidate_status.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class CandidateStatusTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.proof = {"source_commit": "a" * 40, "source_fingerprint": "b" * 64,
                      "validation_sha256": "c" * 64,
                      "evolution_capture": {"manifest_sha256": "d" * 64}}
        self.report = {"passed": True, "source_unchanged_during_checks": True,
                       "scope": "selected check groups", "engine": "4.7.2.stable.official.ed1daf0bf",
                       "source_commit": self.proof["source_commit"],
                       "motion_source_fingerprint": self.proof["source_fingerprint"],
                       "selected_checks": ["import", "motion_measurement"],
                       "checks": [{"check": name, "passed": True, "exit_code": 0,
                                   "expected_marker": marker, "log": name + ".log"}
                                  for name, marker in (("import", None), ("motion_measurement", "MOTION_MEASURED"))]}
        self.gate = {"passed": False, "source_commit": self.proof["source_commit"],
                     "source_fingerprint": self.proof["source_fingerprint"],
                     "failures": ["Frontier: measured support slip exceeds unchanged limit"]}
        (self.root / "import.log").write_text("Godot imported actual resources\n")
        (self.root / "motion_measurement.log").write_text("MOTION_MEASURED\n")
        self.write()

    def write(self, report=None, gate=None):
        (self.root / "validation_report.json").write_text(json.dumps(self.report if report is None else report))
        (self.root / "motion-gate.json").write_text(json.dumps(self.gate if gate is None else gate))

    def test_actual_red_gate_remains_visible_and_never_approves_release(self):
        with patch.object(module, "require_test_snapshot", return_value=self.proof), \
             patch.object(module, "source_commit", return_value=self.proof["source_commit"]), \
             patch.object(module, "source_fingerprint", return_value=self.proof["source_fingerprint"]):
            result = module.record(self.root, self.root, self.root, self.root / "delivery.json")
        self.assertEqual(result["open_motion_and_coverage_failures"], self.gate["failures"])
        self.assertEqual(result["motion_quality_gate"], "failed")
        self.assertIs(result["release_approved"], False)
        self.assertIs(result["same_commit_dual_platform_acceptance"], False)
        self.assertEqual(result["evolution_capture_manifest_sha256"], "d" * 64)
        self.assertEqual(json.loads((self.root / "delivery.json").read_text())["evolution_capture_manifest_sha256"], "d" * 64)

    def test_missing_duplicate_foreign_or_empty_producer_rows_fail(self):
        for rows in ([], self.report["checks"][:1], self.report["checks"] * 2,
                     [self.report["checks"][0], {**self.report["checks"][1], "check": "foreign"}]):
            with self.subTest(rows=rows):
                report = copy.deepcopy(self.report)
                report["checks"] = rows
                self.write(report)
                with self.assertRaises(ValueError): module.read_motion(self.proof, self.root)

    def test_wrong_engine_source_scope_and_mutated_source_fail(self):
        for key, value in (("engine", "4.4.stable.x"), ("source_commit", "d" * 40),
                           ("motion_source_fingerprint", "d" * 64), ("scope", "full"),
                           ("source_unchanged_during_checks", False), ("selected_checks", [])):
            with self.subTest(key=key):
                self.write({**self.report, key: value})
                with self.assertRaises(ValueError): module.read_motion(self.proof, self.root)

    def test_bool_exit_code_or_failed_marker_and_path_are_rejected(self):
        for key, value in (("exit_code", False), ("exit_code", 1), ("passed", False),
                           ("expected_marker", None), ("log", "../elsewhere.log")):
            with self.subTest(key=key, value=value):
                report = copy.deepcopy(self.report)
                report["checks"][1][key] = value
                self.write(report)
                with self.assertRaises(ValueError): module.read_motion(self.proof, self.root)

    def test_empty_error_or_missing_marker_logs_fail(self):
        for body in ("", "Godot completed without required marker", "MOTION_MEASURED\nSCRIPT ERROR: broken"):
            with self.subTest(body=body):
                (self.root / "motion_measurement.log").write_text(body)
                with self.assertRaises(ValueError): module.read_motion(self.proof, self.root)

    def test_symlinked_log_is_not_valid_evidence(self):
        log = self.root / "motion_measurement.log"
        log.rename(self.root / "elsewhere")
        log.symlink_to(self.root / "elsewhere")
        with self.assertRaises(ValueError): module.read_motion(self.proof, self.root)

    def test_contradictory_gate_or_source_change_is_rejected(self):
        for extra in ({"passed": True}, {"passed": 0}, {"failures": [""]},
                      {"source_fingerprint": "e" * 64}, {"source_commit": "e" * 40}):
            with self.subTest(extra=extra):
                self.write(gate={**self.gate, **extra})
                with self.assertRaises(ValueError): module.read_motion(self.proof, self.root)
        self.write()
        with patch.object(module, "require_test_snapshot", return_value=self.proof), \
             patch.object(module, "source_commit", return_value="e" * 40):
            with self.assertRaises(ValueError):
                module.record(self.root, self.root, self.root, self.root / "delivery.json")
        self.assertFalse((self.root / "delivery.json").exists())


if __name__ == "__main__":
    unittest.main()
