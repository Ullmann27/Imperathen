"""A pinned fictional voice must survive new recordings without selecting another voice."""
import hashlib
from pathlib import Path
import tempfile
import unittest

from produce_dialogue_candidates import select_reference, verify


class ExistingReferenceTest(unittest.TestCase):
    def setUp(self):
        self.row = {"line_id": "established", "speaker_id": "silvanus",
                    "model": "Qwen/existing-model", "duration_s": 10.0,
                    "asr_wer": 0.0, "asr_text": "Vorhandene fiktive Stimme.",
                    "file": "lines/established.ogg", "sha256": "a" * 64}
        self.manifest = {"lines": [self.row]}

    def test_default_selection_preserves_existing_ranking(self):
        closer = {**self.row, "line_id": "newer", "duration_s": 9.0}
        self.manifest["lines"].append(closer)
        self.assertIs(select_reference(self.manifest, "silvanus"), closer)
        self.assertIsNone(select_reference(self.manifest, "narrator"))

    def test_pin_preserves_reference_when_newer_line_ranks_first(self):
        self.manifest["lines"].append({**self.row, "line_id": "newer", "duration_s": 9.0})
        self.assertIs(select_reference(self.manifest, "silvanus", "established", "a" * 64), self.row)

    def test_missing_or_duplicate_pin_never_falls_back(self):
        with self.assertRaises(ValueError):
            select_reference(self.manifest, "silvanus", "absent", "a" * 64)
        self.manifest["lines"].append(dict(self.row))
        with self.assertRaises(ValueError):
            select_reference(self.manifest, "silvanus", "established", "a" * 64)

    def test_wrong_speaker_or_ineligible_recording_is_rejected(self):
        with self.assertRaises(ValueError):
            select_reference(self.manifest, "narrator", "established", "a" * 64)
        for change in ({"asr_wer": 0.12001}, {"asr_text": ""}, {"duration_s": 2.99},
                       {"duration_s": 20.01}, {"model": "unregistered-model"}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                select_reference({"lines": [{**self.row, **change}]}, "silvanus", "established", "a" * 64)

    def test_reference_requires_both_well_formed_pin_fields(self):
        for line_id, checksum in (("established", None), (None, "a" * 64),
                                  ("established", "not-a-sha"), ("established", "b" * 64)):
            with self.subTest(line_id=line_id, checksum=checksum), self.assertRaises(ValueError):
                select_reference(self.manifest, "silvanus", line_id, checksum)

    def test_actual_bytes_must_still_match_the_pinned_manifest(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "lines").mkdir()
            path = root / self.row["file"]
            raw = b"checksum fixture, not an accepted recording"
            path.write_bytes(raw)
            row = {**self.row, "sha256": hashlib.sha256(raw).hexdigest()}
            selected = select_reference({"lines": [row]}, "silvanus", "established", row["sha256"])
            self.assertEqual(verify(selected, "file", "sha256", root), path)
            path.write_bytes(b"changed bytes")
            with self.assertRaises(ValueError):
                verify(selected, "file", "sha256", root)


if __name__ == "__main__":
    unittest.main()
