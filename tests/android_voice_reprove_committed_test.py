"""Committed recovery voices must equal their immutable originals before the fresh proof restages them."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "nullstand_voice_reprove", ROOT / "tools/integration/reprove_nullstand_voices.py")
reprove = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(reprove)

TARGETS = {"I-04.line": ("silvanus", "aaaaaaaaaaaaaaaa"), "I-07.line": ("narrator", "bbbbbbbbbbbbbbbb")}


class WithdrawCommittedTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.audio = Path(self.temp.name) / "voice"
        (self.audio / "lines").mkdir(parents=True)
        (self.audio / "visemes").mkdir()
        self.rows = []
        self.receipt = {"lines": []}
        for line_id, (speaker, key) in TARGETS.items():
            self.rows.append(self.committed(line_id, speaker, key))
        self.rows.append(self.committed("I-01.unrelated", "julia", "cccccccccccccccc", receipt=False))
        self.write_manifest()

    def tearDown(self):
        self.temp.cleanup()

    def committed(self, line_id, speaker, key, receipt=True):
        data = ("ogg:" + line_id).encode()
        (self.audio / "lines" / (line_id + ".ogg")).write_bytes(data)
        (self.audio / "lines" / (line_id + ".ogg.import")).write_bytes(b"import")
        (self.audio / "visemes" / (line_id + ".json")).write_bytes(b"{}")
        digest = hashlib.sha256(data).hexdigest()
        if receipt:
            self.receipt["lines"].append({"line_id": line_id, "sha256": digest})
        return {"line_id": line_id, "speaker_id": speaker, "text_key": key, "file": f"lines/{line_id}.ogg",
                "sha256": digest, "visemes": f"visemes/{line_id}.json"}

    def write_manifest(self):
        (self.audio / "manifest.json").write_text(json.dumps({"language": "de", "lines": self.rows}), encoding="utf-8")

    def test_byte_identical_committed_targets_leave_the_probe(self):
        withdrawn = reprove.withdraw_committed(self.audio, TARGETS, self.receipt)
        self.assertEqual(set(withdrawn), set(TARGETS))
        remaining = json.loads((self.audio / "manifest.json").read_text(encoding="utf-8"))["lines"]
        self.assertEqual([row["line_id"] for row in remaining], ["I-01.unrelated"])
        for line_id in TARGETS:
            self.assertFalse((self.audio / "lines" / (line_id + ".ogg")).exists())
            self.assertFalse((self.audio / "lines" / (line_id + ".ogg.import")).exists())
            self.assertFalse((self.audio / "visemes" / (line_id + ".json")).exists())
        self.assertTrue((self.audio / "lines" / "I-01.unrelated.ogg").exists())

    def test_uncommitted_targets_change_nothing(self):
        self.rows = [row for row in self.rows if row["line_id"] not in TARGETS]
        self.write_manifest()
        before = (self.audio / "manifest.json").read_bytes()
        self.assertEqual(reprove.withdraw_committed(self.audio, TARGETS, self.receipt), {})
        self.assertEqual((self.audio / "manifest.json").read_bytes(), before)

    def test_changed_committed_recording_fails_instead_of_being_skipped(self):
        (self.audio / "lines" / "I-04.line.ogg").write_bytes(b"replacement")
        with self.assertRaisesRegex(ValueError, "differs from its immutable original"):
            reprove.withdraw_committed(self.audio, TARGETS, self.receipt)

    def test_manifest_checksum_that_disagrees_with_the_receipt_fails(self):
        self.rows[0]["sha256"] = "0" * 64
        self.write_manifest()
        with self.assertRaisesRegex(ValueError, "differs from its immutable original"):
            reprove.withdraw_committed(self.audio, TARGETS, self.receipt)

    def test_changed_wording_or_speaker_fails(self):
        self.rows[1]["speaker_id"] = "silvanus"
        self.write_manifest()
        with self.assertRaisesRegex(ValueError, "words or cast changed"):
            reprove.withdraw_committed(self.audio, TARGETS, self.receipt)

    def test_duplicate_committed_identity_fails(self):
        self.rows.append(dict(self.rows[0]))
        self.write_manifest()
        with self.assertRaisesRegex(ValueError, "Duplicate committed voice identity"):
            reprove.withdraw_committed(self.audio, TARGETS, self.receipt)

    def test_recording_outside_the_lines_directory_fails(self):
        self.rows[0]["file"] = "../I-04.line.ogg"
        self.write_manifest()
        with self.assertRaisesRegex(ValueError, "differs from its immutable original"):
            reprove.withdraw_committed(self.audio, TARGETS, self.receipt)


if __name__ == "__main__":
    unittest.main()
