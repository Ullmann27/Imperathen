"""The strict APK and visual jobs must use the same verified asset stage."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class FinalPipelineParityTest(unittest.TestCase):
    def setUp(self):
        text = (ROOT / ".github/workflows/fold7-city-apk.yml").read_text(encoding="utf-8")
        self.android, self.visual = text.split("  actual-city-visual-review:", 1)

    def test_both_jobs_stage_pinned_runtime_before_consumption(self):
        for job in (self.android, self.visual):
            with self.subTest(job=job[:40]):
                self.assertEqual(job.count("tools/art/stage_rendered_runtime.py"), 1)
                self.assertEqual(job.count("tools/characters/stage_owner_runtime.py"), 2)
                self.assertLess(job.index("tools/characters/stage_owner_runtime.py"),
                                job.index("tools/art/stage_rendered_runtime.py"))
                self.assertLess(job.index("tools/art/stage_rendered_runtime.py"),
                                job.index("tools/world/build_roman_test_city.py"))
                self.assertIn("--require-private-temple", job)
                self.assertNotIn("tools/art/recover_meshy_sources.py", job)
                self.assertNotIn("PRIVATE_MESHY_TEMPLE_URL", job)
                self.assertIn("tools/characters/build_marcus.py", job)
                self.assertIn("tools/integration/prepare_vegetation_assets.sh", job)
                self.assertIn("tools/rebake_melee_kicks.py", job)

    def test_strict_export_checks_and_no_failed_apk_artifact(self):
        self.assertIn("native_core engine_full motion_quality", self.android)
        self.assertIn("test \"$failed\" -eq 0", self.android)
        self.assertIn("tools/audio/audit_german_dialogue.py artifacts/voice/authored.json --report artifacts/voice/coverage.json --strict", self.android)
        self.assertIn("tools/check_meshy_core_runtime.py", self.android)
        self.assertLess(self.android.index("tools/build_android_prototype.py \\"),
                        self.android.index("tools/verify_rendered_apk_assets.py --apk"))
        self.assertIn("Upload validated APK only after all release and payload gates\n        if: success()", self.android)
        diagnostic = self.android.split("Preserve source-bound diagnostic evidence even when export is blocked", 1)[1]
        self.assertIn("if: always()", diagnostic)
        self.assertIn("!artifacts/mobile/**/*.apk", diagnostic)
        self.assertNotIn("            artifacts/mobile/\n", diagnostic)
        self.assertNotIn("--test-snapshot", self.android)


if __name__ == "__main__":
    unittest.main()
