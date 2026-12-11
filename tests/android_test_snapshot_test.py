"""The explicitly requested interim APK cannot weaken production export."""
from argparse import Namespace
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import build_android_prototype as builder
import android_test_snapshot_evidence as gate
import check_prototype as runner

class TestSnapshotEvidence(unittest.TestCase):
    def setUp(self):
        # Capture byte/renderer validation has its own negative-control suite.
        # These fixtures isolate the native-functional export contract.
        patcher=mock.patch.object(gate,"validate_evolution_capture",return_value={"status":"captured_unreviewed","manifest_sha256":"d"*64})
        self.capture=patcher.start()
        self.addCleanup(patcher.stop)

    def make_evidence(self,root):
        d=root/"evidence"
        d.mkdir()
        checks=[]
        for name,marker in gate.REQUIRED_CHECKS.items():
            body=marker or "Engine import completed"
            if name in gate.JSON_RESULTS:
                result={"checks":3,"failures":[],"measurements":[{"fixture":True}]}
                body=gate.JSON_RESULTS[name]+" "+json.dumps(result)+"\n"+body
                if name in gate.RESULT_FILES:
                    (d/gate.RESULT_FILES[name]).write_text(json.dumps(result))
            if name in gate.COUNT_RESULTS:
                body=gate.COUNT_RESULTS[name]+" checks=3 failures=0\n"+body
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
            self.assertEqual(len(report["checks"]),len(gate.REQUIRED_CHECKS)-len(omitted))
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

    def test_missing_evolution_group_blocks_snapshot_export(self):
        for name in ("evolution_locomotion","youth_authored_support","unmet_companion_ground",
                     "city_training","combat_actions","melee_tracks","i01_water_interaction",
                     "i01_well_asset_contract","well_rope_splash","i01_water_fx_native","locomotion_phase",
                     "i01_flow","i01_playthrough","i00_stage","i00_weather",
                     "youth_combat_profile","youth_combat_entry","youth_melee_presenter"):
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

    def test_result_name_does_not_replace_successful_native_checks(self):
        invalid=[{"checks":0,"failures":[]},{"checks":True,"failures":[]},
                 {"checks":1.0,"failures":[]},{"checks":3,"failures":["native failure"]},
                 {"checks":3},{"checks":3,"failures":[],"success":False}]
        for name,prefix in gate.JSON_RESULTS.items():
            for result in invalid:
                with self.subTest(check=name,result=result), tempfile.TemporaryDirectory() as work:
                    root=Path(work);d=self.make_evidence(root)
                    (d/(name+".log")).write_text(prefix+" "+json.dumps(result)+"\n"+gate.REQUIRED_CHECKS[name])
                    with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                        with self.assertRaisesRegex(ValueError,"Failed or empty native result"):
                            gate.require_test_snapshot(root,d)

    def test_ambiguous_or_malformed_native_results_are_rejected(self):
        prefix="EVOLUTION_LOCOMOTION_RESULT "
        bodies=[prefix,prefix+'{"checks":3,"checks":0,"failures":[]}',
                prefix+'{"checks":3,"failures":[],"measurement":NaN}',
                prefix+'{"checks":3,"failures":[],"measurement":1e9999}',
                prefix+'{"checks":3,"failures":[]}\n'+prefix+'{"checks":3,"failures":[]}']
        for body in bodies:
            with self.subTest(body=body), tempfile.TemporaryDirectory() as work:
                root=Path(work);d=self.make_evidence(root)
                (d/"evolution_locomotion.log").write_text(body)
                with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                    with self.assertRaises(ValueError):
                        gate.require_test_snapshot(root,d)

    def test_native_counter_failures_cannot_be_masked_by_pass_marker(self):
        for name,prefix in gate.COUNT_RESULTS.items():
            for counters in ("checks=0 failures=0","checks=3 failures=1"):
                with self.subTest(check=name,counters=counters), tempfile.TemporaryDirectory() as work:
                    root=Path(work);d=self.make_evidence(root)
                    (d/(name+".log")).write_text(prefix+" "+counters+"\n"+gate.REQUIRED_CHECKS[name])
                    with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                        with self.assertRaisesRegex(ValueError,"Failed or empty native counters"):
                            gate.require_test_snapshot(root,d)

    def test_missing_changed_or_linked_measurement_json_blocks_export(self):
        for name,filename in gate.RESULT_FILES.items():
            for mutation in ("missing","changed","symlink"):
                with self.subTest(check=name,mutation=mutation), tempfile.TemporaryDirectory() as work:
                    root=Path(work);d=self.make_evidence(root)
                    path=d/filename
                    if mutation=="changed":
                        path.write_text(json.dumps({"checks":4,"failures":[]}))
                    else:
                        original=path.read_bytes()
                        path.unlink()
                        if mutation=="symlink":
                            other=root/"external-result.json";other.write_bytes(original)
                            path.symlink_to(other)
                    with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                        with self.assertRaisesRegex(ValueError,"native measurement JSON|Native measurement JSON"):
                            gate.require_test_snapshot(root,d)

    def test_measurement_bytes_are_bound_into_export_proof(self):
        for name,filename in gate.RESULT_FILES.items():
            with self.subTest(check=name), tempfile.TemporaryDirectory() as work:
                root=Path(work);d=self.make_evidence(root)
                with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                    first=gate.require_test_snapshot(root,d)
                    result={"checks":3,"failures":[],"measurements":[{"fixture":"different result"}]}
                    (d/filename).write_text(json.dumps(result))
                    (d/(name+".log")).write_text(gate.JSON_RESULTS[name]+" "+json.dumps(result))
                    second=gate.require_test_snapshot(root,d)
                    self.assertNotEqual(first["result_sha256"][name],second["result_sha256"][name])
                    self.assertNotEqual(first,second)

    def test_duplicate_selected_group_is_not_complete_evidence(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);d=self.make_evidence(root)
            path=d/"validation_report.json";report=json.loads(path.read_text())
            report["selected_checks"].append("domain")
            path.write_text(json.dumps(report))
            with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                with self.assertRaisesRegex(ValueError,"Incomplete or unexpected"):
                    gate.require_test_snapshot(root,d)

    def test_missing_or_failed_capture_blocks_snapshot_export(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);d=self.make_evidence(root)
            self.capture.side_effect=ValueError("Capture is missing or stale")
            with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                with self.assertRaisesRegex(ValueError,"Capture is missing or stale"):
                    gate.require_test_snapshot(root,d)
            self.capture.assert_called_once_with(root.resolve(),d.resolve()/"evolution-capture")

    def test_capture_bytes_are_bound_into_export_proof(self):
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);d=self.make_evidence(root)
            with mock.patch.object(gate,"source_commit",return_value="a"*40), mock.patch.object(gate,"source_fingerprint",return_value="b"*64):
                first=gate.require_test_snapshot(root,d)
                self.capture.return_value={"status":"captured_unreviewed","manifest_sha256":"e"*64}
                second=gate.require_test_snapshot(root,d)
                self.assertNotEqual(first["evolution_capture"],second["evolution_capture"])
                self.assertNotEqual(first,second)


class TestRunnerContracts(unittest.TestCase):
    """Controlled process fixtures test orchestration, not Godot or gameplay."""

    def test_runner_rejects_failed_json_despite_zero_process_exit(self):
        body='EVOLUTION_LOCOMOTION_RESULT {"checks":3,"failures":["measured failure"]}\n'
        with tempfile.TemporaryDirectory() as work, mock.patch.object(runner.subprocess,"run",return_value=subprocess.CompletedProcess([],0,body,"")), mock.patch("builtins.print"):
            report=Path(work)
            row=runner.run_check("fixture-engine","evolution_locomotion",[],"EVOLUTION_LOCOMOTION_RESULT",{},report)
            self.assertFalse(row["passed"])
            self.assertIn("Failed or empty native result",row["result_error"])
            self.assertEqual((report/"evolution_locomotion.log").read_text(),body)

    def test_runner_removes_old_measurement_before_invoking_producer(self):
        for name,filename in gate.RESULT_FILES.items():
            body=gate.JSON_RESULTS[name]+' {"checks":3,"failures":[]}\n'
            with self.subTest(check=name), tempfile.TemporaryDirectory() as work, mock.patch.object(runner.subprocess,"run",return_value=subprocess.CompletedProcess([],0,body,"")), mock.patch("builtins.print"):
                report=Path(work)
                (report/filename).write_text('{"checks":3,"failures":[]}')
                row=runner.run_check("fixture-engine",name,[],gate.JSON_RESULTS[name],{},report)
                self.assertFalse(row["passed"])
                self.assertIn("Missing native measurement JSON",row["result_error"])

    def test_each_native_group_receives_separate_disposable_settings(self):
        observed={}
        def capture(_engine,name,_arguments,marker,environment,_report):
            observed[name]={key:environment[key] for key in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME")}
            self.assertEqual(environment["IMPERATHEN_ISOLATED_TEST"],"1")
            self.assertTrue(all(Path(path).is_dir() for path in observed[name].values()))
            return {"check":name,"passed":True,"exit_code":0,"expected_marker":marker}
        with tempfile.TemporaryDirectory() as work:
            root=Path(work);project=root/"prototype";project.mkdir()
            arguments=["check_prototype.py","--only","domain","combat_actions","--report",str(root/"report")]
            with mock.patch.object(runner,"ROOT",root), mock.patch.object(runner,"PROJECT",project), \
                 mock.patch.object(sys,"argv",arguments), mock.patch.object(runner.shutil,"which",return_value="fixture-engine"), \
                 mock.patch.object(runner.subprocess,"run",return_value=subprocess.CompletedProcess([],0,"4.7.2.stable.official\n","")), \
                 mock.patch.object(runner,"motion_fingerprint",return_value="b"*64), mock.patch.object(runner,"source_commit",return_value="a"*40), \
                 mock.patch.object(runner,"run_check",side_effect=capture):
                with self.assertRaises(SystemExit) as stopped:
                    runner.main()
                self.assertEqual(stopped.exception.code,0)
            self.assertEqual(set(observed),{"domain","combat_actions"})
            paths=[path for group in observed.values() for path in group.values()]
            self.assertEqual(len(set(paths)),6)
            self.assertTrue(all(not Path(path).exists() for path in paths))
if __name__=="__main__":
    unittest.main()
