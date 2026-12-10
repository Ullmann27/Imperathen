"""Transport/provenance controls only; no simulated engine or APK acceptance."""
from __future__ import annotations

import ast
import importlib.util
import json
from pathlib import Path
import shutil
import shlex
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("cloud_workflow_under_test", ROOT / "tools/ci/cloud_workflow.py")
CI = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CI)


def git(root, *arguments):
    return subprocess.check_output(["git", "-C", str(root), *arguments], text=True, stderr=subprocess.DEVNULL).strip()


def initialize(root):
    root.mkdir()
    git(root, "init", "-q")
    git(root, "config", "user.email", "fixture@example.invalid")
    git(root, "config", "user.name", "Provenance test fixture")
    git(root, "remote", "add", "origin", CI.GITHUB_URL + ".git")


def commit(root, message):
    git(root, "add", ".")
    git(root, "commit", "-q", "--allow-empty", "-m", message)
    return git(root, "rev-parse", "HEAD")


class CanonicalSourceTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.root = self.base / "product"
        initialize(self.root)
        for path in ("tools/ci/cloud_workflow.py", "tools/ci/gitlab_nullstand.py", "tools/ci/source_parity.py"):
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / path, target)
        self.sha = commit(self.root, "canonical product fixture")
        self.tree = git(self.root, "rev-parse", "HEAD^{tree}")
        self.context = CI.provider_identity("local", self.root, {})

    def read(self, expected=None):
        with patch.object(CI.PARITY, "github_tree", return_value=self.tree):
            return CI.source_receipt(self.root, expected or self.sha, self.context)

    def test_exact_source_is_still_only_local_evidence(self):
        value = self.read()
        self.assertEqual(value["provider"], "local_chatgpt")
        self.assertIsNone(value["ci_control_commit"])
        self.assertEqual(value["product_source_commit"], self.sha)
        self.assertEqual(value["product_source_tree"], self.tree)
        self.assertTrue(value["tracked_bytes_verified"])
        self.assertFalse(value["external_inputs_complete"])
        self.assertFalse(value["release_approved"])
        self.assertFalse(value["same_commit_dual_platform_acceptance"])

    def test_identical_tree_at_another_commit_is_not_the_requested_revision(self):
        second = commit(self.root, "different history, same product files")
        self.assertNotEqual(second, self.sha)
        self.assertEqual(git(self.root, "rev-parse", "HEAD^{tree}"), self.tree)
        with self.assertRaisesRegex(ValueError, "commit differs"):
            self.read(self.sha)

    def test_wrong_github_tree_and_unavailable_lookup_fail_closed(self):
        with patch.object(CI.PARITY, "github_tree", return_value="f" * 40):
            with self.assertRaisesRegex(ValueError, "tree differs"):
                CI.source_receipt(self.root, self.sha, self.context)
        with patch.object(CI.PARITY, "github_tree", side_effect=ValueError("GitHub unavailable")):
            with self.assertRaisesRegex(ValueError, "unavailable"):
                CI.source_receipt(self.root, self.sha, self.context)

    def test_altered_missing_or_untracked_source_fails(self):
        path = self.root / "tools/ci/cloud_workflow.py"
        original = path.read_bytes()
        path.write_bytes(original + b"\n# altered\n")
        with self.assertRaisesRegex(ValueError, "local changes"):
            self.read()
        path.write_bytes(original)
        (self.root / "untracked.gd").write_text("extends Node\n")
        with self.assertRaisesRegex(ValueError, "untracked"):
            self.read()
        (self.root / "untracked.gd").unlink()
        path.unlink()
        with self.assertRaises(ValueError):
            self.read()

    def test_foreign_origin_and_stale_generated_outputs_fail(self):
        git(self.root, "remote", "set-url", "origin", "https://github.com/Ullmann27/device-ai.git")
        with self.assertRaisesRegex(ValueError, "canonical GitHub"):
            self.read()
        git(self.root, "remote", "set-url", "origin", CI.GITHUB_URL)
        (self.root / "artifacts").mkdir()
        with self.assertRaisesRegex(ValueError, "prior artifacts"):
            self.read()
        (self.root / "artifacts").rmdir()
        (self.root / "prototype/.godot").mkdir(parents=True)
        with self.assertRaisesRegex(ValueError, "earlier engine import"):
            self.read()

    def test_actual_gitlab_controller_and_product_commits_stay_separate(self):
        control_root = self.base / "controller"
        initialize(control_root)
        (control_root / "controller.txt").write_text("actual pipeline control fixture")
        control = commit(control_root, "independent controller fixture")
        environment = {"GITLAB_CI": "true", "CI_PROJECT_ID": "89577832",
                       "CI_API_V4_URL": "https://gitlab.com/api/v4", "CI_PROJECT_URL": CI.GITLAB_URL,
                       "CI_PROJECT_DIR": str(control_root), "CI_COMMIT_SHA": control,
                       "CI_JOB_ID": "123", "CI_PIPELINE_ID": "456",
                       "CI_JOB_URL": CI.GITLAB_URL + "/-/jobs/123",
                       "CI_PIPELINE_URL": CI.GITLAB_URL + "/-/pipelines/456"}
        before = environment.copy()
        context = CI.provider_identity("gitlab", self.root, environment)
        with patch.object(CI.PARITY, "github_tree", return_value=self.tree):
            value = CI.source_receipt(self.root, self.sha, context)
        self.assertEqual(value["ci_control_commit"], control)
        self.assertEqual(value["product_source_commit"], self.sha)
        self.assertNotEqual(control, self.sha)
        self.assertFalse(value["same_commit_dual_platform_acceptance"])
        self.assertEqual(environment, before)
        environment["CI_COMMIT_SHA"] = self.sha
        with self.assertRaisesRegex(ValueError, "control checkout differs"):
            CI.provider_identity("gitlab", self.root, environment)

    def test_local_cannot_claim_a_provider_and_render_requires_exact_project(self):
        for key in ("GITLAB_CI", "GITHUB_ACTIONS", "RENDER"):
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "relabeled"):
                CI.provider_identity("local", self.root, {key: "true"})
        environment = {"RENDER": "true", "RENDER_GIT_REPO_SLUG": "Ullmann27/device-ai",
                       "RENDER_GIT_COMMIT": self.sha, "RENDER_SERVICE_ID": "srv-fixture"}
        with self.assertRaisesRegex(ValueError, "IMPERATHEN"):
            CI.provider_identity("render", self.root, environment)
        environment["RENDER_GIT_REPO_SLUG"] = CI.REPOSITORY
        context = CI.provider_identity("render", self.root, environment)
        self.assertEqual(context["ci_control_commit"], self.sha)
        context["ci_control_commit"] = "f" * 40
        with patch.object(CI.PARITY, "github_tree", return_value=self.tree):
            with self.assertRaisesRegex(ValueError, "Render control/source"):
                CI.source_receipt(self.root, self.sha, context)


class RecipeExecutionTest(unittest.TestCase):
    def test_original_release_and_current_snapshot_are_byte_pinned(self):
        release, build = CI.recipe(ROOT, "release", "build", execute=True)
        _, visual = CI.recipe(ROOT, "release", "visual", execute=True)
        self.assertEqual(release["sha256"], CI.LEGACY.WORKFLOW_SHA256)
        self.assertEqual(len(build["steps"]), 28)
        self.assertEqual(len(visual["steps"]), 16)
        self.assertIn("motion_quality", "\n".join(s.get("run", "") for s in build["steps"]))
        snapshot_spec, snapshot = CI.recipe(ROOT, "playable-snapshot", "build", execute=True)
        self.assertEqual(snapshot_spec["sha256"], "e90f7e6beb06ef7195aa816b8ef5a7e3d182a62629f6a273b97c55cf4c60a26a")
        self.assertEqual(len(snapshot["steps"]), 31)
        self.assertEqual(snapshot["steps"][:22], build["steps"][:22])
        self.assertIn("character_contact character_visibility", snapshot["steps"][23]["run"])
        self.assertIn("--only import motion_measurement", snapshot["steps"][24]["run"])
        self.assertIn("xvfb-run -a", snapshot["steps"][25]["run"])
        self.assertIn("capture_evolution_snapshot.py", snapshot["steps"][25]["run"])
        self.assertIn("artifacts/test-snapshot/evolution-capture", snapshot["steps"][25]["run"])
        self.assertNotIn("continue-on-error", snapshot["steps"][25])
        self.assertIn("record_test_candidate_status.py", snapshot["steps"][26]["run"])
        self.assertIn("--test-snapshot --qa-package", snapshot["steps"][28]["run"])
        with self.assertRaisesRegex(ValueError, "does not define"):
            CI.recipe(ROOT, "playable-snapshot", "visual", execute=False)

    def test_snapshot_executes_exact_registered_gameplay_groups_once(self):
        sys.path.insert(0,str(ROOT/"tools"))
        from android_test_snapshot_evidence import REQUIRED_CHECKS, RESULT_FILES
        _,job=CI.recipe(ROOT,"playable-snapshot","build",execute=True)
        core=job["steps"][22]["run"].replace("\\\n","")
        command=shlex.split(core[core.index("python3"):])
        selected=command[command.index("--only")+1:]
        self.assertEqual(len(selected),45)
        self.assertEqual(len(selected),len(set(selected)))
        self.assertEqual(set(selected),set(REQUIRED_CHECKS))
        source=(ROOT/"tools/check_prototype.py").read_text()
        entries={}
        for node in ast.walk(ast.parse(source)):
            if (isinstance(node,ast.Tuple) and len(node.elts)==3
                    and isinstance(node.elts[0],ast.Constant) and isinstance(node.elts[0].value,str)
                    and isinstance(node.elts[1],ast.List)):
                entries.setdefault(node.elts[0].value,[]).append(node)
        for name,marker in REQUIRED_CHECKS.items():
            with self.subTest(check=name):
                self.assertEqual(len(entries.get(name,[])),1)
                entry=entries[name][0]
                self.assertEqual(ast.literal_eval(entry.elts[2]),marker)
                arguments=[part.value if isinstance(part,ast.Constant) else None for part in entry.elts[1].elts]
                if "--script" in arguments:
                    path=arguments[arguments.index("--script")+1]
                    self.assertTrue(path.startswith("res://tests/"))
                    self.assertTrue((ROOT/"prototype"/path.removeprefix("res://")).is_file())
                if name=="i01_playthrough":
                    self.assertIn("--bis-marcus",arguments)
                if name in RESULT_FILES:
                    self.assertIn("--",arguments)
                    self.assertIn("--output=",ast.get_source_segment(source,entry))
                    self.assertIn(RESULT_FILES[name],ast.get_source_segment(source,entry))
        self.assertTrue({"youth_combat_profile","youth_combat_entry","youth_melee_presenter","i00_weather"}<=set(RESULT_FILES))

    def test_changed_workflow_cannot_remove_a_gate(self):
        for recipe, gate in (("release", "motion_quality"), ("playable-snapshot", "opening_well_camera"),
                             ("playable-snapshot", "companion_dialog_camera"),
                             ("playable-snapshot", "evolution_locomotion"),
                             ("playable-snapshot", "i01_playthrough"), ("playable-snapshot", "i00_stage"),
                             ("playable-snapshot", "youth_combat_profile"), ("playable-snapshot", "youth_combat_entry"),
                             ("playable-snapshot", "youth_melee_presenter"), ("playable-snapshot", "i00_weather"),
                             ("playable-snapshot", "well_rope_splash"),
                             ("playable-snapshot", "i01_water_fx_native"),
                             ("playable-snapshot", "locomotion_phase"),
                             ("playable-snapshot", "character_visibility"),
                             ("playable-snapshot", "capture_evolution_snapshot.py")):
            with self.subTest(recipe=recipe, gate=gate), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                path = root / CI.RECIPES[recipe]["path"]
                path.parent.mkdir(parents=True)
                path.write_text((ROOT / CI.RECIPES[recipe]["path"]).read_text().replace(gate, "omitted_quality"))
                with self.assertRaisesRegex(ValueError, "Workflow bytes changed"):
                    CI.recipe(root, recipe, "build", execute=True)

    def test_environment_keeps_actual_ci_ids_and_exact_product_sha(self):
        _, job = CI.recipe(ROOT, "release", "build", execute=True)
        incoming = {"PATH": "/usr/bin", "HOME": "/tmp/unit-fixture", "CI_COMMIT_SHA": "c" * 40,
                    "CI_JOB_ID": "123", "GITHUB_SHA": "e" * 40, "GH_TOKEN": "not-a-real-token",
                    "MESHY_API_KEY": "unrelated-token", "GODOT_BIN": "/old/godot"}
        before = incoming.copy()
        env = CI.job_environment(ROOT, job, {"product_source_commit": "a" * 40}, Path("/tmp/test"), incoming, "release")
        self.assertEqual(env["CI_COMMIT_SHA"], "c" * 40)
        self.assertEqual(env["CI_JOB_ID"], "123")
        self.assertEqual(env["GITHUB_SHA"], "a" * 40)
        self.assertNotIn("GITHUB_ACTIONS", env)
        self.assertNotIn("GH_TOKEN", env)
        self.assertNotIn("MESHY_API_KEY", env)
        self.assertNotIn("GODOT_BIN", env)
        self.assertEqual(incoming, before)

    def test_existing_host_proxy_settings_reach_a_real_tool_without_unrelated_secrets(self):
        proxies = {
            "HTTP_PROXY": "http://upper-http.example.invalid:8080",
            "HTTPS_PROXY": "http://upper-https.example.invalid:8443",
            "ALL_PROXY": "http://upper-all.example.invalid:8081",
            "NO_PROXY": "localhost,.upper.example.invalid",
            "http_proxy": "http://lower-http.example.invalid:9080",
            "https_proxy": "http://lower-https.example.invalid:9443",
            "all_proxy": "http://lower-all.example.invalid:9081",
            "no_proxy": "localhost,.lower.example.invalid",
        }
        secret_names = ("CI_TOKEN", "CI_JOB_TOKEN", "GH_TOKEN", "GITHUB_TOKEN",
                        "GITLAB_TOKEN", "MESHY_API_KEY", "OPENAI_API_KEY",
                        "AWS_SECRET_ACCESS_KEY", "UNRELATED_SECRET")
        incoming = {"PATH": "/usr/bin", **proxies,
                    **{key: "synthetic-secret-must-not-reach-tool" for key in secret_names}}
        before = incoming.copy()
        script = (
            "import json, os, sys, urllib.request\n"
            "proxy_keys, secret_keys = json.loads(sys.argv[1])\n"
            "print(json.dumps({'settings': {key: os.environ.get(key) for key in proxy_keys}, "
            "'secret_keys': [key for key in secret_keys if key in os.environ], "
            "'urllib_proxies': urllib.request.getproxies_environment()}))\n"
        )
        for recipe in ("release", "playable-snapshot"):
            with self.subTest(recipe=recipe), tempfile.TemporaryDirectory() as folder:
                _, job = CI.recipe(ROOT, recipe, "build", execute=True)
                env = CI.job_environment(ROOT, job, {"product_source_commit": "a" * 40},
                                         Path(folder), incoming, recipe)
                result = subprocess.run(
                    [sys.executable, "-B", "-c", script, json.dumps([list(proxies), secret_names])],
                    env=CI.step_environment({"env": {"IMPERATHEN_FULL_ASSET_ACCEPTANCE": "1"}}, env),
                    cwd=folder, text=True, capture_output=True, timeout=15, check=True,
                )
                observed = json.loads(result.stdout)
                self.assertEqual(observed["settings"], proxies)
                self.assertEqual(observed["secret_keys"], [])
                self.assertEqual(observed["urllib_proxies"], {
                    "http": proxies["http_proxy"], "https": proxies["https_proxy"],
                    "all": proxies["all_proxy"], "no": proxies["no_proxy"],
                })
        self.assertEqual(incoming, before)

    def test_no_proxy_route_is_invented_when_the_host_has_none(self):
        _, job = CI.recipe(ROOT, "release", "build", execute=True)
        env = CI.job_environment(ROOT, job, {"product_source_commit": "a" * 40},
                                 Path("/tmp/unit-fixture"), {"PATH": "/usr/bin"}, "release")
        for key in ("HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "NO_PROXY",
                    "http_proxy", "https_proxy", "all_proxy", "no_proxy"):
            self.assertNotIn(key, env)

    def test_host_network_settings_do_not_weaken_the_existing_signing_boundary(self):
        credentials = {"IMPERATHEN_UPDATE_" + key: "synthetic-signing-fixture-" + key
                       for key in CI.LEGACY.SIGNING}
        incoming = {"HTTPS_PROXY": "http://existing-host-route.example.invalid:8080", **credentials}
        _, release_job = CI.recipe(ROOT, "release", "build", execute=True)
        env = CI.job_environment(ROOT, release_job, {"product_source_commit": "a" * 40},
                                 Path("/tmp/unit-fixture"), incoming, "release")
        for key in CI.LEGACY.SIGNING:
            self.assertEqual(env["UPDATE_" + key], credentials["IMPERATHEN_UPDATE_" + key])
            self.assertNotIn("IMPERATHEN_UPDATE_" + key, env)
        _, snapshot_job = CI.recipe(ROOT, "playable-snapshot", "build", execute=True)
        with self.assertRaisesRegex(ValueError, "installed application's signing identity"):
            CI.job_environment(ROOT, snapshot_job, {"product_source_commit": "a" * 40},
                               Path("/tmp/unit-fixture"), incoming, "playable-snapshot")

    def test_partial_signing_and_unknown_step_credentials_fail(self):
        _, job = CI.recipe(ROOT, "release", "build", execute=True)
        with self.assertRaisesRegex(ValueError, "All four"):
            CI.job_environment(ROOT, job, {"product_source_commit": "a" * 40}, Path("/tmp/test"),
                               {"IMPERATHEN_UPDATE_KEYSTORE_B64": "unit-fixture"}, "release")
        with self.assertRaisesRegex(ValueError, "credential mapping"):
            CI.step_environment({"env": {"MESHY_API_KEY": "${{ secrets.MESHY_API_KEY }}"}}, {})

    def test_required_failure_stops_later_shell_and_never_promotes_candidate(self):
        spec = {"path": "unit-fixture", "sha256": "b" * 64, "jobs": {"build": "fixture"}}
        job = {"timeout-minutes": 1, "steps": [{"run": "actual required gate", "name": "required"},
               {"run": "must never run", "name": "export"}, {"uses": CI.LEGACY.UPLOAD, "if": "always()"}]}
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            with patch.object(CI, "recipe", return_value=(spec, job)), patch.object(CI.LEGACY, "source_module"), \
                 patch.object(CI.LEGACY, "execute_shell", return_value=9) as shell, \
                 patch.object(CI, "verify_candidate") as candidate:
                code = CI.run_job(root, "release", "build", {"product_source_commit": "a" * 40}, root / "report", {})
            self.assertEqual(code, 1)
            self.assertEqual(shell.call_count, 1)
            self.assertEqual(shell.call_args.args[0], "actual required gate")
            candidate.assert_not_called()
            result = json.loads((root / "report/result.json").read_text())
            self.assertFalse(result["passed"])
            self.assertFalse(result["release_approved"])
            self.assertFalse(result["same_commit_dual_platform_acceptance"])
            self.assertEqual(result["steps"][1]["status"], "skipped_after_required_failure")

    def test_unmodified_shell_and_literal_step_environment_reach_existing_executor(self):
        script = "printf '%s\\n' 'literal $() is text here'\nfalse\n"
        spec = {"path": "unit-fixture", "sha256": "b" * 64, "jobs": {"visual": "fixture"}}
        job = {"timeout-minutes": 1, "steps": [{"run": script, "name": "native gate",
                "env": {"IMPERATHEN_FULL_ASSET_ACCEPTANCE": "1"}}]}
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            with patch.object(CI, "recipe", return_value=(spec, job)), patch.object(CI.LEGACY, "source_module"), \
                 patch.object(CI.LEGACY, "execute_shell", return_value=1) as shell:
                self.assertEqual(CI.run_job(root, "release", "visual", {"product_source_commit": "a" * 40}, root / "report", {}), 1)
            self.assertEqual(shell.call_args.args[0], script)
            self.assertEqual(shell.call_args.args[2]["IMPERATHEN_FULL_ASSET_ACCEPTANCE"], "1")

    def test_a_fake_or_stale_apk_receipt_is_not_a_candidate(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            mobile = root / "artifacts/mobile"
            mobile.mkdir(parents=True)
            apk = mobile / "IMPERATHEN-fixture.apk"
            apk.write_bytes(b"not an APK; intentionally rejected fixture")
            apk.with_suffix(".build.json").write_text(json.dumps({"source_commit": "b" * 40,
                "status": "verified_test_snapshot_apk", "apk": apk.name, "apk_sha256": CI.sha256(apk),
                "apk_size_bytes": apk.stat().st_size}))
            with self.assertRaisesRegex(ValueError, "stale or differs"):
                CI.verify_candidate(root, {"product_source_commit": "a" * 40}, "playable-snapshot")
            with self.assertRaisesRegex(ValueError, "verified APK signing"):
                CI.verify_candidate(root, {"product_source_commit": "b" * 40}, "playable-snapshot")

    def test_candidate_receipts_bind_the_same_capture_manifest(self):
        # Transport-only fixture; APK validation and key recovery are not run.
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder);mobile=root/"artifacts/mobile";mobile.mkdir(parents=True)
            apk=mobile/"IMPERATHEN-contract-fixture.apk";apk.write_bytes(b"not an APK; receipt-binding fixture")
            source={"source_commit":"a"*40,"source_fingerprint":"b"*64}
            capture_path=root/"artifacts/test-snapshot/evolution-capture/capture-manifest.json"
            capture_path.parent.mkdir(parents=True)
            capture={"status":"captured_unreviewed","capture_completed":True,"errors":[],"source_before":source,"source_after":source}
            capture_path.write_text(json.dumps(capture))
            gate_path=root/"artifacts/snapshot-motion/motion-gate.json";gate_path.parent.mkdir(parents=True)
            gate_path.write_text(json.dumps({**source,"failures":["existing motion failure"]}))
            build={"source_commit":source["source_commit"],"motion_source_fingerprint":source["source_fingerprint"],
                   "status":"verified_test_snapshot_apk","apk":apk.name,"apk_sha256":CI.sha256(apk),"apk_size_bytes":apk.stat().st_size,
                   "package":"at.heinz.imperathen.qa","release_approved":False,"update_compatible_with_installed_imperathen":False,
                   "test_snapshot_evidence_sha256":"c"*64,"evolution_capture_manifest_sha256":CI.sha256(capture_path),
                   "world_quality_sha256":"f"*64,
                   "signing_identity":{"status":"verified","apk_sha256":CI.sha256(apk),"signer_certificates_sha256":["d"*64]}}
            delivery={**source,"release_approved":False,"same_commit_dual_platform_acceptance":False,
                      "motion_gate_sha256":CI.sha256(gate_path),"open_motion_and_coverage_failures":["existing motion failure"],
                      "evolution_capture_manifest_sha256":CI.sha256(capture_path)}
            apk.with_suffix(".validation.json").write_text(json.dumps({"passed":True}))
            from types import SimpleNamespace
            with (patch.object(CI,"_module",return_value=SimpleNamespace(validate=lambda *_: {"qa_signer_sha256":"d"*64})),
                  patch.object(CI,"candidate_world_quality",return_value="f"*64)):
                for changed in (None,"build","delivery","world"):
                    with self.subTest(changed=changed):
                        current_build=dict(build);current_delivery=dict(delivery)
                        if changed=="build": current_build["evolution_capture_manifest_sha256"]="e"*64
                        if changed=="delivery": current_delivery["evolution_capture_manifest_sha256"]="e"*64
                        if changed=="world": current_build["world_quality_sha256"]="a"*64
                        apk.with_suffix(".build.json").write_text(json.dumps(current_build))
                        (mobile/"DELIVERY_STATUS.json").write_text(json.dumps(current_delivery))
                        if changed is None:
                            result=CI.verify_candidate(root,{"product_source_commit":source["source_commit"]},"playable-snapshot")
                            self.assertIs(result["release_approved"],False)
                        else:
                            reason = "exact APK builder receipt" if changed == "world" else "exact current capture manifest"
                            with self.assertRaisesRegex(ValueError,reason):
                                CI.verify_candidate(root,{"product_source_commit":source["source_commit"]},"playable-snapshot")


class ToolchainReuseTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.root = self.base / "source"
        (self.root / "config").mkdir(parents=True)
        self.pins = {"schema_version": 1, "jdk": {"version": "17.0.21.1+2", "sha256": "a" * 64},
                     "godot_templates": {"sha512": "b" * 128}, "godot_engine": {"sha256": "c" * 64},
                     "android_sdk_lock": "config/android-sdk-packages.lock.json"}
        self.sdk_pins = {"schema_version": 1, "packages": [{"sha256": "d" * 64, "bytes": 123}]}
        self.sdk_lock = self.root / self.pins["android_sdk_lock"]
        self.sdk_lock.write_text(json.dumps(self.sdk_pins))
        self.lock = self.root / "config/local-android-toolchain.json"
        self.lock.write_text(json.dumps(self.pins))
        self.tools = self.base / "tools"
        self.paths = {"godot_bin": str(self.tools / "godot"), "template_dir": str(self.tools / "templates"),
                      "java_home": str(self.tools / "jdk"), "android_sdk_root": str(self.tools / "sdk")}
        names = ["godot", "templates/android_debug.apk", "templates/android_release.apk", "templates/version.txt",
                 "jdk/bin/java", "jdk/bin/javac", "jdk/bin/keytool", "jdk/lib/modules",
                 "sdk/build-tools/35.0.1/apksigner", "sdk/build-tools/35.0.1/aapt",
                 "sdk/build-tools/35.0.1/lib/apksigner.jar", "sdk/build-tools/35.0.1/source.properties",
                 "sdk/platforms/android-35/android.jar"]
        for name in names:
            target = self.tools / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(b"non-executable byte fixture, never a real tool")
        (self.tools / "templates/version.txt").write_text("4.7.2.stable\n")
        (self.tools / "sdk/build-tools/35.0.1/source.properties").write_text("Pkg.Revision=35.0.1\n")
        self.value = {"schema_version": 1, "repository": CI.REPOSITORY, "toolchain_lock_sha256": CI.sha256(self.lock),
                      "toolchain": self.paths, "tools": {"jdk": {"original": self.pins["jdk"]},
                      "templates": {"original": self.pins["godot_templates"]},
                      "engine": {"original": self.pins["godot_engine"]},
                      "sdk": {"original": self.sdk_pins}}, "complete": True, "files": []}
        self.receipt = self.base / "receipt.json"
        self.record()

    def record(self):
        self.value["files"] = [{"path": str(path), "bytes": path.stat().st_size, "sha256": CI.sha256(path)}
                               for path in sorted(self.tools.rglob("*")) if path.is_file()]
        self.receipt.write_text(json.dumps(self.value))

    def test_full_byte_closure_is_read_without_claiming_real_tool_execution(self):
        result = CI.toolchain_receipt(self.receipt, self.root, versions=False)
        self.assertEqual(result["file_count"], 13)
        self.assertEqual(result["versions"], {})
        self.assertIn("host OS is not a hermetic image", result["scope"])

    def test_changed_dependency_jar_and_missing_closure_are_rejected(self):
        jar = self.tools / "sdk/build-tools/35.0.1/lib/apksigner.jar"
        jar.write_bytes(b"changed executable dependency")
        with self.assertRaisesRegex(ValueError, "bytes changed"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)
        self.record()
        extra = self.tools / "jdk/lib/unbound-dependency.so"
        extra.write_bytes(b"unrecorded dependency")
        with self.assertRaisesRegex(ValueError, "Incomplete toolchain closure"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)

    def test_missing_payload_or_wrong_sdk_version_is_rejected(self):
        self.value["files"] = [x for x in self.value["files"] if not x["path"].endswith("apksigner.jar")]
        self.receipt.write_text(json.dumps(self.value))
        with self.assertRaisesRegex(ValueError, "not byte-bound"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)
        (self.tools / "sdk/build-tools/35.0.1/source.properties").write_text("Pkg.Revision=36.0.0\n")
        self.record()
        with self.assertRaisesRegex(ValueError, "build-tools version differs"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)

    def test_other_lock_or_archive_provenance_cannot_be_reused(self):
        self.value["tools"]["jdk"]["original"] = {"version": "17.0.1"}
        self.receipt.write_text(json.dumps(self.value))
        with self.assertRaisesRegex(ValueError, "original pinned archives"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)
        self.value["toolchain_lock_sha256"] = "f" * 64
        self.receipt.write_text(json.dumps(self.value))
        with self.assertRaisesRegex(ValueError, "another source lock"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)

    def test_versions_are_probed_and_the_exact_jdk_pin_is_required(self):
        with patch.object(CI, "probe", side_effect=["4.7.2.stable.official.fixture", 'openjdk version "17.0.1"', "javac 17.0.1"]):
            with self.assertRaisesRegex(ValueError, "exact source version"):
                CI.toolchain_receipt(self.receipt, self.root)
        with patch.object(CI, "probe", return_value="4.4.1.stable.official.fixture"):
            with self.assertRaisesRegex(ValueError, "official Godot 4.7.2"):
                CI.toolchain_receipt(self.receipt, self.root)

    def test_changed_engine_sdk_archives_and_partial_installation_are_rejected(self):
        original = json.loads(json.dumps(self.value))
        for mutation in ("engine", "sdk", "incomplete"):
            self.value = json.loads(json.dumps(original))
            if mutation == "incomplete":
                self.value["complete"] = False
            else:
                self.value["tools"][mutation]["original"] = {"sha256": "f" * 64}
            self.record()
            with self.subTest(mutation=mutation), self.assertRaisesRegex(ValueError, "original pinned archives"):
                CI.toolchain_receipt(self.receipt, self.root, versions=False)
        self.value = json.loads(json.dumps(original))
        self.record()
        self.sdk_lock.write_text(json.dumps({"schema_version": 1, "packages": [{"sha256": "e" * 64}]}))
        with self.assertRaisesRegex(ValueError, "original pinned archives"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)

    def test_outside_closure_symlink_is_not_a_pinned_dependency(self):
        (self.tools / "jdk/lib/outside.so").symlink_to(self.receipt)
        with self.assertRaisesRegex(ValueError, "symlink escapes"):
            CI.toolchain_receipt(self.receipt, self.root, versions=False)

    def test_installed_dependency_translation_keeps_the_real_framebuffer_gate(self):
        script = "set -euo pipefail\nsudo apt-get update -q\nsudo apt-get install -y --no-install-recommends xvfb xauth libgl1-mesa-dri\nbash tools/integration/check_vegetation_safe_render.sh \"$GODOT_BIN\" artifacts/engine-checks/vegetation-render\n"
        step = {"name": "Verify Android-safe vegetation in a real Compatibility framebuffer", "run": script}
        with patch.object(CI, "prerequisites", return_value={}), patch.object(CI, "probe", return_value="unit-fixture"):
            preserved, evidence = CI.infrastructure_step(step, self.root, {}, {"receipt_sha256": "c" * 64})
        self.assertEqual(preserved, "set -euo pipefail\n" + script.split("\n", 3)[3])
        self.assertIn("check_vegetation_safe_render.sh", preserved)
        self.assertNotIn("apt-get", preserved)
        self.assertFalse(evidence["product_gate_removed"])


class MarcusBlenderReuseTest(unittest.TestCase):
    """Bound infrastructure fixtures; these do not simulate a real model export."""

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.root = self.base / "source"
        self.installer = self.root / "tools/characters/install_marcus_blender.sh"
        self.installer.parent.mkdir(parents=True)
        shutil.copyfile(ROOT / "tools/characters/install_marcus_blender.sh", self.installer)
        self.binary = self.base / "host/bin/blender"
        self.binary.parent.mkdir(parents=True)
        self.binary.write_text("#!/bin/sh\nexit 0\n")
        self.binary.chmod(0o755)
        self.receipt = self.base / "receipt.json"
        self.receipt.write_text(json.dumps({"repository": CI.REPOSITORY, "complete": True}))
        self.toolchain = {
            "receipt_path": str(self.receipt), "receipt_sha256": CI.sha256(self.receipt),
            "system_tools": {"blender": str(self.binary)},
            "files": [{"path": str(self.binary), "bytes": self.binary.stat().st_size,
                       "sha256": CI.sha256(self.binary)}],
        }
        self.runner = self.base / "runner"
        self.runner.mkdir()
        self.environment = {"PATH": str(self.binary.parent), "RUNNER_TEMP": str(self.runner)}
        _, job = CI.recipe(ROOT, "playable-snapshot", "build", execute=True)
        self.step = next(step for step in job["steps"]
                         if step.get("name") == "Build the distinct authored Marcus family")
        self.runtime = {"version": [4, 3, 2], "version_string": "4.3.2", "numpy_version": "2.2.4",
                        "numpy_dot": 14, "gltf_exporter": "EXPORT_SCENE_OT_gltf"}

    def observations(self, version="Blender 4.3.2", runtime=None):
        return [version, "IMPERATHEN_MARCUS_BLENDER_PROBE " + json.dumps(runtime or self.runtime)]

    def translate(self):
        return CI.infrastructure_step(self.step, self.root, self.environment, self.toolchain)

    def test_verified_host_preserves_all_product_commands_for_both_recipe_variants(self):
        for recipe, kind in (("release", "build"), ("release", "visual"), ("playable-snapshot", "build")):
            _, job = CI.recipe(ROOT, recipe, kind, execute=True)
            self.step = next(step for step in job["steps"]
                             if step.get("name") == "Build the distinct authored Marcus family")
            with self.subTest(recipe=recipe, kind=kind), patch.object(CI, "probe", side_effect=self.observations()) as observed:
                result = self.translate()
            self.assertIsNotNone(result, "The already byte-bound exact Blender must replace its redundant download")
            script, evidence = result
            original_product = self.step["run"].split("\n", 2)[2]
            self.assertTrue(script.endswith(original_product))
            self.assertNotIn("install_marcus_blender.sh", script)
            self.assertIn("ln -s --", script)
            self.assertIn("validate_hero.py", script)
            self.assertFalse(evidence["product_gate_removed"])
            self.assertFalse(evidence["official_archive_download_verified"])
            self.assertEqual(evidence["blender_probe"], self.runtime)
            self.assertEqual(evidence["host_tools"]["blender"]["sha256"], CI.sha256(self.binary))
            self.assertEqual(observed.call_args_list[0].args[0], [str(self.binary), "--version"])
            self.assertIn("--python-exit-code", observed.call_args_list[1].args[0])
            self.assertIn("io_scene_gltf2", observed.call_args_list[1].args[0][-1])

    def test_modified_step_or_product_validation_is_rejected_before_any_probe(self):
        original = self.step
        for change in (original["run"] + "\necho extra\n",
                       original["run"].replace("python3 tools/characters/validate_hero.py", "true")):
            self.step = {**original, "run": change}
            with self.subTest(script=change), patch.object(CI, "probe") as probe:
                with self.assertRaisesRegex(ValueError, "Marcus.*step.*changed"):
                    self.translate()
                probe.assert_not_called()

    def test_modified_installer_cannot_silently_change_the_required_version(self):
        self.installer.write_text(self.installer.read_text().replace("version=4.3.2", "version=4.4.0"))
        with patch.object(CI, "probe") as probe:
            with self.assertRaisesRegex(ValueError, "Marcus.*installer.*changed"):
                self.translate()
            probe.assert_not_called()

    def test_missing_or_changed_receipt_is_rejected_before_any_probe(self):
        original = self.receipt.read_bytes()
        for mode in ("missing", "changed"):
            if mode == "missing":
                self.receipt.unlink()
            else:
                self.receipt.write_bytes(original + b"\n")
            with self.subTest(mode=mode), patch.object(CI, "probe") as probe:
                with self.assertRaisesRegex(ValueError, "[Rr]eceipt"):
                    self.translate()
                probe.assert_not_called()

    def test_unbound_or_changed_binary_and_wrong_path_are_rejected(self):
        original = self.binary.read_bytes()
        for mode in ("unbound", "bytes", "path"):
            toolchain = json.loads(json.dumps(self.toolchain))
            if mode == "unbound":
                toolchain["files"] = []
            elif mode == "bytes":
                self.binary.write_bytes(original + b"# changed\n")
            else:
                toolchain["system_tools"]["blender"] = str(self.base / "other/blender")
            with self.subTest(mode=mode), patch.object(CI, "probe") as probe:
                with self.assertRaisesRegex(ValueError, "byte-bound|PATH differs"):
                    CI.infrastructure_step(self.step, self.root, self.environment, toolchain)
                probe.assert_not_called()
            self.binary.write_bytes(original)

    def test_wrong_version_or_runtime_capabilities_are_rejected(self):
        for version, changes in (("Blender 4.3.1", {}), ("Blender 4.3.2 RC", {}),
                                 ("Blender 4.3.2", {"version": [4, 4, 0]}),
                                 ("Blender 4.3.2", {"gltf_exporter": "unregistered"}),
                                 ("Blender 4.3.2", {"numpy_dot": 0})):
            with self.subTest(version=version, changes=changes), patch.object(
                    CI, "probe", side_effect=self.observations(version, {**self.runtime, **changes})):
                with self.assertRaisesRegex(ValueError, "Blender 4.3.2|Marcus.*capability"):
                    CI.marcus_blender_step(self.step, self.root, self.environment, self.toolchain)

    def test_distribution_blender_executes_the_unchanged_official_marcus_step(self):
        toolchain = json.loads(json.dumps(self.toolchain))
        toolchain["toolchain"] = {"java_home": str(self.base / "unused-jdk"),
                                  "android_sdk_root": str(self.base / "unused-sdk")}
        spec = {"path": "explicit-adapter-fixture", "sha256": "b" * 64,
                "jobs": {"visual": "fixture"}}
        job = {"timeout-minutes": 1, "steps": [self.step]}
        report = self.base / "original-installer-dispatch"
        with patch.object(CI, "recipe", return_value=(spec, job)), \
                patch.object(CI.LEGACY, "source_module"), \
                patch.object(CI, "probe", return_value="Blender 4.0.2\nbuild type: Release") as observed, \
                patch.object(CI.LEGACY, "execute_shell", return_value=0) as shell, \
                patch.object(CI, "toolchain_receipt", return_value=toolchain):
            code = CI.run_job(self.root, "release", "visual",
                              {"product_source_commit": "a" * 40, "release_approved": False},
                              report, self.environment, toolchain)
        self.assertEqual(code, 0)
        shell.assert_called_once()
        self.assertEqual(shell.call_args.args[0], self.step["run"])
        self.assertIn('bash tools/characters/install_marcus_blender.sh "$RUNNER_TEMP/marcus-blender"',
                      shell.call_args.args[0])
        self.assertIn("validate_hero.py", shell.call_args.args[0])
        observed.assert_called_once_with([str(self.binary), "--version"], shell.call_args.args[2])
        result = json.loads((report / "result.json").read_text())
        self.assertNotIn("infrastructure_translation", result["steps"][0])
        self.assertFalse(result["release_approved"])

    def test_unrecognized_version_does_not_hide_a_failed_reuse_probe(self):
        for version in ("", "Blender 4.3.2 RC", "not a Blender version"):
            with self.subTest(version=version), patch.object(CI, "probe", return_value=version) as observed:
                with self.assertRaisesRegex(ValueError, "Marcus requires exactly Blender 4.3.2"):
                    self.translate()
                observed.assert_called_once()

    def test_failed_or_ambiguous_capability_probe_is_rejected(self):
        for observation in ("", "IMPERATHEN_MARCUS_BLENDER_PROBE {}", "\n".join(self.observations()[1:] * 2)):
            with self.subTest(output=observation), patch.object(CI, "probe", side_effect=["Blender 4.3.2", observation]):
                with self.assertRaisesRegex(ValueError, "Marcus.*capability"):
                    self.translate()
        with patch.object(CI, "probe", side_effect=ValueError("Required tool probe failed: blender")):
            with self.assertRaisesRegex(ValueError, "probe failed"):
                self.translate()

    def test_existing_runner_target_is_not_overwritten(self):
        destination = self.runner / "marcus-blender"
        destination.mkdir()
        sentinel = destination / "existing-owner.txt"
        sentinel.write_text("preserve this existing file")
        with patch.object(CI, "probe", side_effect=self.observations()):
            script, _ = self.translate()
        environment = {**self.environment, "PATH": "/usr/bin:/bin"}
        result = subprocess.run(["/bin/bash", "-c", script], env=environment, cwd=self.root,
                                text=True, capture_output=True, timeout=10, check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(sentinel.read_text(), "preserve this existing file")
        self.assertFalse((destination / "blender").exists())


if __name__ == "__main__":
    unittest.main()
