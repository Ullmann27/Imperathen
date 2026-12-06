"""Private workshop source inspection without changing runtime data."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

REPO = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("parent_workbench", REPO / "tools/characters/install_parent_workbench.py")
workbench = importlib.util.module_from_spec(spec)
spec.loader.exec_module(workbench)


class WorkshopInspectionTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.sources = {"Julia": b"julia workshop fixture", "Silvanus": b"silvanus workshop fixture"}
        self.pins = {"kit_root": "workbench/Originale", "user_subdir": "parents", "sources": {
            name: {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
            for name, data in self.sources.items()
        }}
        pinpath = self.root / "pins.json"
        pinpath.write_text(json.dumps(self.pins))
        pinpatch = patch.object(workbench, "PINS", pinpath)
        pinpatch.start()
        self.addCleanup(pinpatch.stop)

    def kit(self, override=None):
        data = override or self.sources
        p = self.root / "workshop.zip"
        with ZipFile(p, "w") as archive:
            for name, value in data.items():
                archive.writestr(f"workbench/Originale/{name}.glb", value)
        return p

    def test_exact_sources_reported_without_install(self):
        archive = self.kit()
        report = workbench.inspect(archive)
        self.assertEqual(report, self.pins["sources"])
        self.assertEqual({f.name for f in self.root.iterdir()}, {"workshop.zip", "pins.json"})

    def test_wrong_bytes_of_same_size_rejected(self):
        p = self.kit({**self.sources, "Julia": b"X" * len(self.sources["Julia"])})
        with self.assertRaisesRegex(ValueError, "SHA-256 mismatch: Julia.glb"):
            workbench.inspect(p)

    def test_missing_source_rejected_without_state(self):
        p = self.kit({"Julia": self.sources["Julia"]})
        with self.assertRaisesRegex(ValueError, "Missing, duplicate or wrong-sized original: Silvanus.glb"):
            workbench.inspect(p)
        self.assertFalse((self.root / "parents").exists())

    def test_install_still_checks_exact_pair_and_never_overwrites(self):
        p = self.kit()
        target = workbench.install(p, self.root / "user")
        target.joinpath("Julia.glb").write_bytes(b"edited")
        with self.assertRaisesRegex(ValueError, "Nothing overwritten"):
            workbench.install(p, self.root / "user")
        self.assertEqual(target.joinpath("Julia.glb").read_bytes(), b"edited")
