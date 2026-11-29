"""Actual Blender CLI regressions for source/output protection; no fake bpy."""
from __future__ import annotations

import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[3]
BUILD = ROOT / "tools/art/valdora_taberna01/build.py"


class TabernaBuildSafety(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.blender = shutil.which("blender")
        if cls.blender is None:
            raise unittest.SkipTest("Real Blender executable is required")
        cls.temporary = tempfile.TemporaryDirectory(prefix="imperathen-taberna-safety-")
        cls.directory = Path(cls.temporary.name)
        cls.original = cls.directory / "source.blend"
        expression = "import bpy; bpy.ops.wm.save_as_mainfile(filepath=" + repr(str(cls.original)) + ")"
        subprocess.run([cls.blender, "--background", "--factory-startup", "--python-exit-code", "1", "--python-expr", expression], cwd=ROOT, check=True, capture_output=True, timeout=45)

    @classmethod
    def tearDownClass(cls) -> None:
        if hasattr(cls, "temporary"):
            cls.temporary.cleanup()

    def run_build(self, output: Path, extra: list[str] | None = None, startup: list[str] | None = None) -> subprocess.CompletedProcess[str]:
        arguments = startup if startup is not None else ["--background", "--factory-startup"]
        return subprocess.run([self.blender, *arguments, "--python-exit-code", "1", "--python", str(BUILD), "--", "--output", str(output), "--render-engine", "none", *(extra or [])], cwd=ROOT, text=True, capture_output=True, timeout=45)

    def test_nonempty_output_is_untouched(self) -> None:
        output = self.directory / "protected_output"
        output.mkdir()
        original = output / "do_not_replace.bin"
        original.write_bytes(b"Existing production output must remain byte-identical.\x00")
        before = hashlib.sha256(original.read_bytes()).hexdigest()
        result = self.run_build(output)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Output directory must be empty", result.stdout + result.stderr)
        self.assertEqual(hashlib.sha256(original.read_bytes()).hexdigest(), before)
        self.assertEqual([item.name for item in output.iterdir()], [original.name])

    def test_opened_original_blend_is_rejected_without_modification(self) -> None:
        before = hashlib.sha256(self.original.read_bytes()).hexdigest()
        output = self.directory / "opened_scene_rejected"
        result = self.run_build(output, startup=["--background", str(self.original)])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("working scenes must never be replaced", result.stdout + result.stderr)
        self.assertEqual(hashlib.sha256(self.original.read_bytes()).hexdigest(), before)
        self.assertFalse(output.exists())

    def test_factory_startup_is_required(self) -> None:
        output = self.directory / "nonfactory_rejected"
        result = self.run_build(output, startup=["--background"])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("working scenes must never be replaced", result.stdout + result.stderr)
        self.assertFalse(output.exists())

    def test_duplicate_views_cannot_overwrite_a_render(self) -> None:
        output = self.directory / "duplicate_views_rejected"
        result = self.run_build(output, extra=["--views", "front,front"])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("duplicate review views", result.stdout + result.stderr)
        self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
