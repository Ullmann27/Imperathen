"""Exercise exact dialogue coverage with synthetic ZIPs, never runnable APKs."""
from __future__ import annotations

from argparse import Namespace
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))


def load(name: str, filename: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / "tools" / filename)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


VALIDATOR = load("authored_dialogue_apk_validator", "validate_android_apk.py")
BUILDER = load("authored_dialogue_android_builder", "build_android_prototype.py")


def line(identity: str, speaker: str, text: str) -> dict:
    return {"line_id": identity, "speaker_id": speaker, "text": text,
            "text_key": hashlib.sha256(text.encode("utf-8")).hexdigest()[:16]}


class AuthoredDialogueCoverageTest(unittest.TestCase):
    def inspect(self, expected, recorded, *, missing_input=False, language="de", packed=False):
        with tempfile.TemporaryDirectory(prefix="imperathen-synthetic-voice-") as temporary:
            authored = Path(temporary) / "exact-runtime.json"
            if not missing_input:
                authored.write_text(json.dumps(expected, ensure_ascii=False), encoding="utf-8")
            buffer = io.BytesIO()
            with zipfile.ZipFile(buffer, "w") as archive:
                archive.writestr("assets/" + VALIDATOR.VOICE_MANIFEST,
                                 json.dumps({"language": language, "lines": recorded}, ensure_ascii=False))
            buffer.seek(0)
            report = {"checks": []}
            with zipfile.ZipFile(buffer) as archive:
                VALIDATOR.inspect_authored_dialogue(archive, set(archive.namelist()), report,
                                                   authored, packed_only=packed)
            return report["checks"][0]

    def test_exact_runtime_export_passes_and_records_input_digest(self):
        lines = [line("test.smith", "silvanus", "Prüfe den Amboss."),
                 line("test.result", "narrator", "Du hast geholfen.")]
        check = self.inspect({"lines": lines}, lines)
        self.assertEqual(check["status"], "pass")
        self.assertEqual(check["evidence"]["accepted"], 2)
        self.assertEqual(len(check["evidence"]["authored_export_sha256"]), 64)

    def test_consistently_missing_whole_recording_fails(self):
        lines = [line("test.present", "silvanus", "Das ist vorhanden."),
                 line("test.missing", "narrator", "Diese ganze Zeile fehlt.")]
        check = self.inspect({"lines": lines}, lines[:1])
        self.assertEqual(check["status"], "fail")
        self.assertEqual(check["evidence"]["missing_or_invalid"][0]["line_id"], "test.missing")

    def test_runtime_aliases_can_share_the_same_exact_recording(self):
        first = line("test.first", "silvanus", "Guten Morgen.")
        alias = {**first, "line_id": "test.alias"}
        check = self.inspect({"lines": [first, alias]}, [first])
        self.assertEqual(check["status"], "pass")
        self.assertEqual(check["evidence"]["accepted"], 2)

    def test_same_words_spoken_by_wrong_person_fail(self):
        expected = line("test.first", "silvanus", "Guten Morgen.")
        check = self.inspect({"lines": [expected]}, [{**expected, "speaker_id": "narrator"}])
        self.assertEqual(check["status"], "fail")

    def test_catalogue_duplicates_are_not_accepted_as_coverage(self):
        expected = line("test.first", "silvanus", "Guten Morgen.")
        check = self.inspect({"lines": [expected]}, [expected, {**expected, "line_id": "duplicate"}])
        self.assertEqual(check["status"], "fail")
        self.assertEqual(check["evidence"]["missing_or_invalid"][0]["reason"], "ambiguous_recording")

    def test_different_subtitle_cannot_keep_an_old_text_hash(self):
        expected = line("test.first", "silvanus", "Guten Morgen.")
        check = self.inspect({"lines": [expected]}, [{**expected, "text": "Anderer Text."}])
        self.assertEqual(check["status"], "fail")
        self.assertEqual(check["evidence"]["missing_or_invalid"][0]["reason"], "subtitle_mismatch")

    def test_missing_empty_and_malformed_expected_exports_fail_closed(self):
        for expected, missing in (({"lines": []}, False), ({"lines": "bad"}, False),
                                  ({"lines": [{}]}, False), ({"lines": []}, True)):
            with self.subTest(expected=expected, missing=missing):
                self.assertEqual(self.inspect(expected, [], missing_input=missing)["status"], "fail")

    def test_authored_hash_mismatch_and_wrong_language_fail(self):
        expected = line("test.first", "silvanus", "Guten Morgen.")
        self.assertEqual(self.inspect({"lines": [{**expected, "text_key": "0" * 16}]}, [expected])["status"], "fail")
        self.assertEqual(self.inspect({"lines": [expected]}, [expected], language="en")["status"], "fail")

    def test_uninspected_pck_is_incomplete(self):
        self.assertEqual(self.inspect({"lines": []}, [], packed=True)["status"], "incomplete")

    def test_builder_rejects_bad_dialogue_input_before_running_engine(self):
        with tempfile.TemporaryDirectory(prefix="imperathen-build-input-") as temporary:
            root = Path(temporary)
            project = root / "prototype"
            project.mkdir()
            (project / "project.godot").write_text("config_version=5\n")
            expected = root / "authored.json"
            toolchain = {"project": str(project), "source_sha256": BUILDER.source_fingerprint(project)}
            proof = {"source_commit": "a" * 40, "source_fingerprint": "b" * 64}
            args = Namespace(motion_evidence=root / "evidence", renderer="compatibility",
                             output=root / "result.apk", abi="arm64-v8a", authored_dialogue=expected)
            for contents in (None, {"lines": []}):
                if contents is not None:
                    expected.write_text(json.dumps(contents))
                with self.subTest(contents=contents), \
                     mock.patch.object(BUILDER, "REPOSITORY", root), \
                     mock.patch.object(BUILDER, "require_export", return_value=proof), \
                     mock.patch.object(BUILDER, "gate_digest", return_value="d" * 64), \
                     mock.patch.object(BUILDER, "verify_world_quality", return_value="e" * 64), \
                     mock.patch.object(BUILDER, "run") as run:
                    with self.assertRaisesRegex(BUILDER.BuildError, "runtime dialogue export"):
                        BUILDER.build(args, toolchain, {})
                    run.assert_not_called()
                self.assertFalse(args.output.exists())

    def test_dialogue_mutation_or_missing_coverage_never_replaces_existing_apk(self):
        # Keep the synthetic version valid so these cases reach the dialogue gate.
        presets = BUILDER.read_config(ROOT / "prototype/export_presets.cfg")
        section = next(section for section in presets.sections()
                       if BUILDER.unquote(presets.get(section, "name", fallback='""')) == BUILDER.PRESET)
        options = presets[section + ".options"]
        version = {"version_code": options.getint("version/code"),
                   "version_name": BUILDER.unquote(options["version/name"])}
        for mode in ("mutate_source", "missing_coverage", "wrong_coverage_hash"):
            with self.subTest(mode=mode), tempfile.TemporaryDirectory(prefix="imperathen-voice-promotion-") as temporary:
                root = Path(temporary)
                project = root / "prototype"
                project.mkdir()
                (project / "project.godot").write_text("config_version=5\n")
                authored = root / "authored.json"
                original = json.dumps({"lines": [line("test.line", "silvanus", "Guten Morgen.")]}).encode()
                authored.write_bytes(original)
                output = root / "previous.apk"
                output.write_bytes(b"previous successful artifact fixture")
                args = Namespace(motion_evidence=root / "evidence", renderer="compatibility", timeout=5,
                                 output=output, abi="arm64-v8a", authored_dialogue=authored)
                toolchain = {"project": str(project), "source_sha256": BUILDER.source_fingerprint(project),
                             "godot": "godot", "sdk_root": str(root / "sdk"), "validator": "validator.py",
                             **version}
                proof = {"source_commit": "a" * 40, "source_fingerprint": "b" * 64}

                def run(command, environment, label, **kwargs):
                    if "--export-debug" in command:
                        Path(command[-1]).write_bytes(b"synthetic export bytes")
                        if mode == "mutate_source":
                            authored.write_bytes(b'{"lines":[]}')
                    elif "validator.py" in command:
                        snapshot = Path(command[command.index("--authored-dialogue") + 1])
                        self.assertNotEqual(snapshot, authored)
                        self.assertEqual(snapshot.read_bytes(), original)
                        apk = Path(command[command.index("--apk") + 1])
                        checks = [] if mode == "missing_coverage" else [{
                            "id": "authored_dialogue_coverage", "status": "pass",
                            "evidence": {"authored_export_sha256": "0" * 64 if mode == "wrong_coverage_hash"
                                         else hashlib.sha256(original).hexdigest()}}]
                        Path(command[command.index("--report") + 1]).write_text(json.dumps({
                            "overall_status": "pass", "checks": checks,
                            "manifest": {**version, "version_code": str(version["version_code"])},
                            "apk": {"sha256": BUILDER.file_sha256(apk)}}))
                    return ""

                def signing(apk, *args, **kwargs):
                    return {"apk_sha256": BUILDER.file_sha256(apk)}

                with mock.patch.object(BUILDER, "REPOSITORY", root), \
                     mock.patch.object(BUILDER, "require_export", return_value=proof), \
                     mock.patch.object(BUILDER, "gate_digest", return_value="c" * 64), \
                     mock.patch.object(BUILDER, "verify_world_quality", return_value="e" * 64), \
                     mock.patch.object(BUILDER, "configure_copy"), \
                     mock.patch.object(BUILDER, "write_isolated_settings"), \
                     mock.patch.object(BUILDER, "run", side_effect=run), \
                     mock.patch.object(BUILDER, "verify_signing_identity", side_effect=signing):
                    with self.assertRaisesRegex(BUILDER.BuildError, "runtime dialogue export"):
                        BUILDER.build(args, toolchain, {})
                self.assertEqual(output.read_bytes(), b"previous successful artifact fixture")
                self.assertFalse(output.with_suffix(".build.json").exists())
                self.assertFalse(output.with_suffix(".validation.json").exists())


if __name__ == "__main__":
    unittest.main()
