"""The explicitly requested interim APK cannot weaken production export."""
from argparse import Namespace
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import build_android_prototype as builder
import android_test_snapshot_evidence as gate

class TestSnapshotEvidence(unittest.TestCase):
    def make_evidence(self,root):
        d=root/"evidence"
        d.mkdir()
        checks=[]
        for name,marker in gate.REQUIRED_CHECKS.items():
            body=marker or "Engine import completed"
            if name=="qa_real_walk":
                body+='\n{"original_youth_active":true,"mocap_active":true}'
            (d/(name+".log")).write_text(body)
            checks.append({"check":name,"passed":True,"exit_code":0,
                           "expected_marker":marker,"log":name+".log"})
        receipt={"passed":True,"source_unchanged_during_checks":True,
                 "scope":"selected check groups","motion_quality_measurement":"not_run_selected_subset",
                 "engine":"4.7.2.stable.official","source_commit":"a"*40,
                 "motion_source_fingerprint":"b"*64,"checks":checks,
                 "selected_checks":list(gate.REQUIRED_CHECKS)}
        (d/"validation_report.json").write_text(json.dumps(receipt))
        return d
    def test_exact_checks_and_original_youth_required(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);d=self.make_evidence(root)
            with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                proof=gate.require_test_snapshot(root,d)
                self.assertFalse(proof["release_approved"])
                (d/"qa_real_walk.log").write_text("ROMAN_CITY_REAL_WALK_PASS")
                with self.assertRaisesRegex(ValueError,"Original youth"):
                    gate.require_test_snapshot(root,d)
    def test_stale_evidence_rejected(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);d=self.make_evidence(root)
            with mock.patch.object(gate,"source_commit",return_value="c"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                with self.assertRaisesRegex(ValueError,"stale"):
                    gate.require_test_snapshot(root,d)
    def test_required_snapshot_cannot_omit_r4_runtime_checks(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);d=self.make_evidence(root)
            path=d/"validation_report.json"
            report=json.loads(path.read_text())
            omitted={"fabrica_r4_runtime","authored_workplace_bellows"}
            report["checks"]=[row for row in report["checks"] if row["check"] not in omitted]
            report["selected_checks"]=[name for name in report["selected_checks"] if name not in omitted]
            self.assertEqual(len(report["checks"]),25)
            path.write_text(json.dumps(report))
            with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                with self.assertRaisesRegex(ValueError,"Incomplete or unexpected"):
                    gate.require_test_snapshot(root,d)
    def test_missing_camera_group_blocks_snapshot_export(self):
        for name in ("opening_director","opening_well_camera","camera_collision","camera_shoulder_framing","companion_dialog_camera"):
            with self.subTest(check=name), tempfile.TemporaryDirectory() as work:
                self.assertIn(name,gate.REQUIRED_CHECKS)
                root=Path(work);d=self.make_evidence(root)
                path=d/"validation_report.json"
                report=json.loads(path.read_text())
                report["checks"]=[row for row in report["checks"] if row["check"]!=name]
                report["selected_checks"].remove(name)
                path.write_text(json.dumps(report))
                with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                    with self.assertRaisesRegex(ValueError,"Incomplete or unexpected"):
                        gate.require_test_snapshot(root,d)
    def test_native_camera_error_cannot_be_masked_by_pass_marker(self):
        for name in ("opening_director","opening_well_camera","camera_collision","camera_shoulder_framing","companion_dialog_camera"):
            with self.subTest(check=name), tempfile.TemporaryDirectory() as work:
                root=Path(work);d=self.make_evidence(root)
                (d/(name+".log")).write_text(gate.REQUIRED_CHECKS[name]+"\nSCRIPT ERROR: native assertion failed\n")
                with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                    with self.assertRaisesRegex(ValueError,"Invalid functional log"):
                        gate.require_test_snapshot(root,d)
    def test_native_r4_error_cannot_be_masked_by_pass_marker(self):
        for name in ("fabrica_r4_runtime","authored_workplace_bellows"):
            with self.subTest(check=name), tempfile.TemporaryDirectory() as work:
                root=Path(work);d=self.make_evidence(root)
                (d/(name+".log")).write_text(gate.REQUIRED_CHECKS[name]+"\nSCRIPT ERROR: native assertion failed\n")
                with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                    with self.assertRaisesRegex(ValueError,"Invalid functional log"):
                        gate.require_test_snapshot(root,d)
    def test_snapshot_cannot_target_production_package_or_pinned_signer(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);project=root/"prototype";project.mkdir()
            with mock.patch.object(builder,"REPOSITORY",root), mock.patch.object(builder,"run") as run:
                for qa,signer in [(False,None),(True,"a"*64)]:
                    args=Namespace(test_snapshot=True,qa_package=qa,motion_evidence=root/"evidence")
                    with self.assertRaisesRegex(builder.BuildError,"isolated QA"):
                        builder.build(args,{"project":str(project),"expected_signer_sha256":signer},{})
                run.assert_not_called()
if __name__=="__main__":
    unittest.main()
