"""APK byte-presence and exact data regressions for the current Valdora additions.
Synthetic ZIP fixtures only; not a device or functional gameplay pass.
"""
from __future__ import annotations

import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("valdora_apk_validator", ROOT / "tools/validate_android_apk.py")
V = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(V)
CATALOG = (ROOT / "prototype" / V.VILLAGE_BARK_CATALOG).read_bytes()


class ValdoraRuntimePayloadTests(unittest.TestCase):
    def inspect(self, group, omitted=None, exported=CATALOG, packed=False, no_source=False):
        with tempfile.TemporaryDirectory(prefix="valdora-apk-test-") as work:
            root = Path(work)
            source = root / "prototype"
            source.mkdir()
            apk = root / "fixture.apk"
            for name in group:
                if no_source and name == V.VILLAGE_BARK_CATALOG:
                    continue
                path = source / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(CATALOG if name == V.VILLAGE_BARK_CATALOG else b"fixture")
            resources = set(V.EXPECTED_RESOURCES) | set(group)
            if set(group) == set(V.VALDORA_WATER_FX_RESOURCES):
                resources.update(V.FIRST_MORNING_RESOURCES)
            with zipfile.ZipFile(apk, "w") as archive:
                archive.writestr("assets/project.pck" if packed else "assets/project.binary", b"fixture" if packed else b"ECFG")
                if not packed:
                    for name in sorted(resources):
                        if name != omitted:
                            archive.writestr("assets/" + name, exported if name == V.VILLAGE_BARK_CATALOG else b"fixture")
            report = {"checks": []}
            V.inspect_zip(apk, report, "arm64-v8a", source)
            return {item["id"]: item for item in report["checks"]}

    def test_exact_village_catalog_in_all_presets(self):
        filters = [line.split("=", 1)[1].strip('"').split(",")
                   for line in (ROOT / "prototype/export_presets.cfg").read_text().splitlines()
                   if line.startswith("include_filter=")]
        self.assertEqual(len(filters), 3)
        for items in filters:
            self.assertEqual(items.count(V.VILLAGE_BARK_CATALOG), 1)

    def test_complete_smart_object_payload(self):
        rows = self.inspect(V.VALDORA_SMART_OBJECT_RESOURCES)
        self.assertEqual(rows["valdora_smart_objects_content"]["status"], "pass")
        check = rows["valdora_bark_catalog_source_match"]
        self.assertEqual(check["status"], "pass")
        self.assertEqual(check["evidence"]["apk_sha256"], hashlib.sha256(CATALOG).hexdigest())

    def test_each_smart_object_resource_required(self):
        for name in V.VALDORA_SMART_OBJECT_RESOURCES:
            with self.subTest(name=name):
                row = self.inspect(V.VALDORA_SMART_OBJECT_RESOURCES, omitted=name)["valdora_smart_objects_content"]
                self.assertEqual(row["status"], "fail")
                self.assertIn(name, row["evidence"]["missing_resources"])

    def test_stale_nonempty_barks_fail_exact_byte_check(self):
        rows = self.inspect(V.VALDORA_SMART_OBJECT_RESOURCES, exported=b'{"format":"imperathen-village-barks","schema":1,"lines":{}}')
        self.assertEqual(rows["valdora_smart_objects_content"]["status"], "pass")
        self.assertEqual(rows["valdora_bark_catalog_source_match"]["status"], "fail")

    def test_missing_bark_catalog_fails_exact_check(self):
        rows = self.inspect(V.VALDORA_SMART_OBJECT_RESOURCES, omitted=V.VILLAGE_BARK_CATALOG)
        self.assertEqual(rows["valdora_bark_catalog_source_match"]["status"], "fail")

    def test_source_absent_cannot_claim_exact_match(self):
        rows = self.inspect(V.VALDORA_SMART_OBJECT_RESOURCES, no_source=True)
        self.assertEqual(rows["valdora_bark_catalog_source_match"]["status"], "incomplete")

    def test_uninspected_pck_cannot_claim_exact_match(self):
        rows = self.inspect(V.VALDORA_SMART_OBJECT_RESOURCES, packed=True)
        self.assertEqual(rows["valdora_bark_catalog_source_match"]["status"], "incomplete")

    def test_full_water_payload_and_all_missing_items(self):
        group = V.VALDORA_WATER_FX_RESOURCES
        self.assertEqual(self.inspect(group)["valdora_water_fx_content"]["status"], "pass")
        for name in group:
            with self.subTest(name=name):
                row = self.inspect(group, omitted=name)["valdora_water_fx_content"]
                self.assertEqual(row["status"], "fail")
                self.assertIn(name, row["evidence"]["missing_resources"])


if __name__ == "__main__":
    unittest.main()
