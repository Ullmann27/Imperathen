"""Structural fixtures test provenance and scoring; none are voice acceptance."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import wave

import recheck_recovery_asr as REVIEW


class ArchivedAsrReviewTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.line_id = "I-04.smith_trial.result"
        self.canonical = []
        targets = {}
        for line_id, (speaker, _) in REVIEW.TARGETS.items():
            text = "Structural fixture " + line_id
            key = hashlib.sha256(text.encode()).hexdigest()[:16]
            targets[line_id] = (speaker, key)
            self.canonical.append({"line_id": line_id, "speaker_id": speaker, "text_key": key, "text": text})
        patcher = mock.patch.dict(REVIEW.TARGETS, targets, clear=True)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.line = next(row for row in self.canonical if row["line_id"] == self.line_id)
        self.pin = REVIEW.REFERENCES["narrator"]
        self.seed = int(hashlib.sha256(self.line_id.encode()).hexdigest()[:6], 16) + 32
        self.wav = self.root / "raw" / f"{self.line_id}_{self.seed}.wav"
        self.wav.parent.mkdir()
        with wave.open(str(self.wav), "wb") as wav:
            wav.setnchannels(1)
            wav.setsampwidth(2)
            wav.setframerate(16000)
            wav.writeframes(b"\0\0" * 16000)
        self.receipt = {"source_commit": REVIEW.RAW_SOURCE, "line_id": self.line_id,
                        "diagnostic_only": True, "not_for_runtime_staging": True,
                        "raw_attempts": [{"file": "raw/" + self.wav.name, "sha256": REVIEW.sha(self.wav),
                                          "bytes": self.wav.stat().st_size}]}
        self.inventory = {"source_commit": REVIEW.RAW_SOURCE, "references": REVIEW.REFERENCES,
                          "lines": self.canonical}
        self.write("diagnostic-receipt.json", self.receipt)
        self.write("four-lines.json", self.inventory)
        self.write("wanted.json", {"lines": [self.line]})
        self.write("refs.json", {"narrator": {"seed": self.pin["reference_seed"], "line_id": self.pin["line_id"], "sha256": "a" * 64}})
        (self.root / "generation.log").write_text(
            f"line {self.line_id} [narrator] seed={self.seed} wer=0.00 gen=1s :: {self.line['text']}\n")
        patcher = mock.patch("produce_dialogue_candidates.select_reference", return_value=self.pin)
        patcher.start()
        self.addCleanup(patcher.stop)
        patcher = mock.patch("produce_dialogue_candidates.verify", return_value=Path("fixture-not-a-recording.ogg"))
        patcher.start()
        self.addCleanup(patcher.stop)

    def write(self, name, value):
        (self.root / name).write_text(json.dumps(value))

    def validate(self):
        return REVIEW.validate_bundle(self.root, self.canonical, {}, self.root)

    def test_policy_is_identical_to_existing_producer(self):
        self.assertEqual(len(REVIEW.verify_existing_policy()), 64)
        self.assertGreater(REVIEW.wer("Probemorgen ruhst hergetragen dauerhaftem", "Probe morgen rust her getragen dauerhaft im"), .12)
        self.assertEqual(REVIEW.MAX_WER, .12)

    def test_valid_receipt_preserves_every_original_attempt(self):
        result = self.validate()
        self.assertEqual(result["raw_attempts"][0]["seed"], self.seed)
        self.assertEqual(result["raw_attempts"][0]["small_asr_text"], self.line["text"])
        self.assertEqual(result["reference"]["sha256"], self.pin["sha256"])
        self.assertEqual(REVIEW.validate_bundle(self.root, iter(self.canonical), {}, self.root), result)

    def test_mismatched_source_text_and_voice_are_rejected(self):
        for field, value in (("source_commit", "0" * 40), ("line_id", "unknown"), ("diagnostic_only", False)):
            changed = {**self.receipt, field: value}
            self.write("diagnostic-receipt.json", changed)
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.validate()
        self.write("diagnostic-receipt.json", self.receipt)
        changed = copy.deepcopy(self.inventory)
        changed["lines"][0]["text"] += " changed"
        self.write("four-lines.json", changed)
        with self.assertRaises(ValueError):
            self.validate()
        self.write("four-lines.json", self.inventory)
        self.write("refs.json", {"narrator": {"seed": 1, "line_id": self.pin["line_id"], "sha256": "a" * 64}})
        with self.assertRaises(ValueError):
            self.validate()

    def test_hash_count_path_and_duplicate_attempts_are_rejected(self):
        for update in ({"sha256": "b" * 64}, {"bytes": True}, {"bytes": 10},
                       {"file": "../outside.wav"}, {"file": "raw/unknown_32.wav"}):
            changed = copy.deepcopy(self.receipt)
            changed["raw_attempts"][0].update(update)
            self.write("diagnostic-receipt.json", changed)
            with self.subTest(update=update), self.assertRaises(ValueError):
                self.validate()
        changed = copy.deepcopy(self.receipt)
        changed["raw_attempts"].append(changed["raw_attempts"][0])
        self.write("diagnostic-receipt.json", changed)
        with self.assertRaises(ValueError):
            self.validate()

    def test_extra_raw_audio_symlinks_and_changed_original_log_are_rejected(self):
        extra = self.root / "raw" / "extra.wav"
        extra.write_bytes(b"fixture")
        with self.assertRaises(ValueError):
            self.validate()
        extra.unlink()
        saved = self.wav.read_bytes()
        target = self.root / "elsewhere.wav"
        target.write_bytes(saved)
        self.wav.unlink()
        self.wav.symlink_to(target)
        with self.assertRaises(ValueError):
            self.validate()
        self.wav.unlink()
        self.wav.write_bytes(saved)
        (self.root / "generation.log").write_text("")
        with self.assertRaises(ValueError):
            self.validate()

    def test_all_transcripts_are_retained_including_failures_without_a_text_prompt(self):
        bundle = self.validate()
        bundle["raw_attempts"].append({**bundle["raw_attempts"][0], "seed": self.seed + 1})
        transcribe = mock.Mock(side_effect=["actual unrelated fixture words", self.line["text"]])
        measured = list(REVIEW.review_attempts(self.root, bundle, transcribe))
        self.assertEqual(transcribe.call_args_list, [mock.call(self.wav), mock.call(self.wav)])
        self.assertEqual([row["asr_within_existing_limit"] for row in measured], [False, True])
        self.assertEqual(measured[0]["independent_asr_text"], "actual unrelated fixture words")
        self.assertEqual(len(measured), 2)
        self.assertFalse(any("prompt" in key for key in REVIEW.GENERATE_KWARGS))

    def test_missing_independent_transcription_never_becomes_acceptance(self):
        for result in (None, "", " "):
            with self.subTest(result=result), self.assertRaises(ValueError):
                list(REVIEW.review_attempts(self.root, self.validate(), lambda path: result))

    def test_duplicate_json_keys_are_rejected(self):
        path = self.root / "duplicate.json"
        path.write_text('{"line_id":"one","line_id":"two"}')
        with self.assertRaises(ValueError):
            REVIEW.read_json(path)


if __name__ == "__main__":
    unittest.main()
