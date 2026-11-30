"""Recovery provenance/negative tests; fixtures are not audio acceptance."""
import copy
import hashlib
import io
import json
from pathlib import Path
import stat
import tempfile
import unittest
from unittest import mock
import zipfile

import recover_reviewed_dialogue as recovery


class ReviewedRecoveryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.path = self.root / "independent-asr.json"
        self.line_id = "I-04.smith_trial.result"
        self.line = {"line_id": self.line_id, "speaker_id": "narrator",
                     "text": "eins zwei drei vier fünf sechs sieben acht neun zehn", "text_key": "fixture"}
        self.bundle = {"line": self.line, "source_commit": recovery.review.RAW_SOURCE,
                       "source_run_id": recovery.review.RAW_RUN,
                       "reference": {"line_id": "fixture-existing-reference"},
                       "diagnostic_receipt_sha256": "b" * 64,
                       "generation_log_sha256": "c" * 64,
                       "raw_attempts": [{"seed": index, "sha256": str(index) * 64,
                                         "duration_s": 2.0, "file": f"raw/fixture_{index}.wav",
                                         "small_asr_wer": .2, "small_asr_text": "preserved rejected fixture"}
                                        for index in (1, 2)]}
        self.report = {"schema_version": 1, "complete": True, "diagnostic_only": True,
                       "not_for_runtime_staging": True, "mode": "independent_asr",
                       "existing_max_wer": .12, "existing_scoring_source_sha256": "d" * 64,
                       "independent_asr": {"model": recovery.review.ASR_MODEL,
                                           "revision": recovery.review.ASR_REVISION,
                                           "license": recovery.review.ASR_LICENSE,
                                           "authored_text_prompt": False,
                                           "generate_kwargs": recovery.review.GENERATE_KWARGS.copy()},
                       **copy.deepcopy(self.bundle), "measurements": [], "attempts_within_existing_limit": 2}
        for raw, text in zip(self.bundle["raw_attempts"],
                             (self.line["text"].replace("eins", "falsch"), self.line["text"])):
            error = recovery.review.wer(self.line["text"], text)
            self.report["measurements"].append({**raw, "independent_asr_text": text,
                                                 "independent_asr_wer": error, "duration_penalty": 0.0,
                                                 "scored_error": error, "asr_within_existing_limit": True})
        pins = copy.deepcopy(recovery.ARCHIVES)
        patcher = mock.patch.dict(recovery.ARCHIVES, pins, clear=True)
        patcher.start()
        self.addCleanup(patcher.stop)
        patcher = mock.patch.object(recovery.review, "verify_existing_policy", return_value="d" * 64)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.write(self.report)

    def write(self, report, repin=True):
        self.path.write_text(json.dumps(report))
        if repin:
            recovery.ARCHIVES[self.line_id]["report_sha256"] = recovery.review.sha(self.path)

    def validate(self):
        return recovery.validated_review(self.path, self.bundle)

    def test_deterministic_selection_preserves_all_original_rejection_receipts(self):
        rows = self.validate()
        self.assertEqual([row["seed"] for row in rows], [2, 1])
        self.assertTrue(all(row["small_asr_wer"] == .2 for row in rows))
        self.assertEqual(rows[0]["independent_asr_text"], self.line["text"])

    def test_changed_report_bytes_and_symlink_are_rejected(self):
        self.write({**self.report, "complete": False}, repin=False)
        with self.assertRaises(ValueError):
            self.validate()
        self.write(self.report)
        original = self.root / "original.json"
        self.path.rename(original)
        self.path.symlink_to(original)
        with self.assertRaises(ValueError):
            self.validate()

    def test_source_completeness_and_policy_changes_are_rejected(self):
        for key, value in (("complete", False), ("source_commit", "other"),
                           ("existing_max_wer", .16), ("diagnostic_only", False),
                           ("source_run_id", 1), ("existing_scoring_source_sha256", "f" * 64)):
            self.write({**self.report, key: value})
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.validate()

    def test_recognizer_prompt_model_or_settings_changes_are_rejected(self):
        for key, value in (("authored_text_prompt", True), ("revision", "unknown"),
                           ("model", "another-recognizer"), ("generate_kwargs", {"prompt": "authored"})):
            data = copy.deepcopy(self.report)
            data["independent_asr"][key] = value
            self.write(data)
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.validate()

    def test_missing_duplicated_reordered_and_changed_waveform_attempts_are_rejected(self):
        for mode in ("missing", "duplicate", "order", "bytes"):
            data = copy.deepcopy(self.report)
            if mode == "missing":
                data["measurements"].pop()
            elif mode == "duplicate":
                data["measurements"][1] = data["measurements"][0]
            elif mode == "order":
                data["measurements"].reverse()
            else:
                data["measurements"][0]["sha256"] = "f" * 64
            self.write(data)
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                self.validate()

    def test_scores_cannot_be_relaxed_or_replaced_by_a_boolean_claim(self):
        for key, value in (("scored_error", 0), ("independent_asr_wer", 0),
                           ("duration_penalty", .01), ("asr_within_existing_limit", False),
                           ("asr_within_existing_limit", 1), ("independent_asr_text", "")):
            data = copy.deepcopy(self.report)
            data["measurements"][0][key] = value
            self.write(data)
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.validate()

    def test_no_eligible_attempt_never_becomes_a_candidate(self):
        data = copy.deepcopy(self.report)
        for row in data["measurements"]:
            text = "unrelated fixture"
            error = recovery.review.wer(self.line["text"], text)
            row.update(independent_asr_text=text, independent_asr_wer=error,
                       scored_error=error, asr_within_existing_limit=False)
        data["attempts_within_existing_limit"] = 0
        self.write(data)
        with self.assertRaises(ValueError):
            self.validate()

    def test_new_output_directories_cannot_overlap_or_mutate_runtime_assets(self):
        recovery.verify_output_locations(self.root / "work", self.root / "out")
        for work, out in ((self.root, self.root / "out"),
                          (self.root / "work", self.root / "work"),
                          (self.root / "work", self.root / "work" / "out"),
                          (self.root / "work" / "nested", self.root / "work"),
                          (self.root / "work", recovery.ROOT / "prototype" / "fixture-candidate")):
            with self.subTest(work=work, out=out), self.assertRaises(ValueError):
                recovery.verify_output_locations(work, out)


class ArchiveRecoveryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def archive(self, name="safe/member.json", link=False):
        output = io.BytesIO()
        with zipfile.ZipFile(output, "w") as archive:
            info = zipfile.ZipInfo(name)
            if link:
                info.create_system = 3
                info.external_attr = (stat.S_IFLNK | 0o777) << 16
            archive.writestr(info, b"structural fixture")
        return output.getvalue()

    def test_pinned_archive_is_extracted_without_replacing_an_existing_directory(self):
        data = self.archive()
        digest = hashlib.sha256(data).hexdigest()
        recovery.unpack_archive(data, digest, self.root / "new")
        self.assertEqual((self.root / "new/safe/member.json").read_bytes(), b"structural fixture")
        with self.assertRaises(ValueError):
            recovery.unpack_archive(data, digest, self.root / "new")

    def test_wrong_digest_traversal_absolute_path_and_symlink_write_nothing(self):
        for name, link, changed_digest in (("safe/member.json", False, True),
                                           ("../outside", False, False),
                                           ("/absolute", False, False),
                                           ("safe\\member", False, False),
                                           ("safe/member", True, False)):
            data = self.archive(name, link)
            digest = "0" * 64 if changed_digest else hashlib.sha256(data).hexdigest()
            with self.subTest(name=name, link=link), self.assertRaises(ValueError):
                recovery.unpack_archive(data, digest, self.root / "new")
            self.assertFalse((self.root / "new").exists())


if __name__ == "__main__":
    unittest.main()
