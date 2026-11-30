"""R4 transport and APK inventory regressions with explicitly synthetic bytes.

Native import, collisions and visible materials are tested separately. These
fixtures provide no APK signature, installation, device or visual acceptance.
"""
from __future__ import annotations

import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

from tests.android_workplace_payload_test import SyntheticPayload, digest, encoded


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "fabrica_r4_inputs", ROOT / "tools/integration/stage_nullstand_build_inputs.py")
stage = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(stage)
DIRECTORY = "assets/architecture/workplaces/"
MANIFEST = DIRECTORY + "fabrica_r4_manifest.json"


def fixture_inventory() -> tuple[dict, dict[str, bytes], dict[str, bytes]]:
    manifest = {"schema_version": 1, "asset_id": "valdora_fabrica_01", "revision": 4, "files": []}
    sources: dict[str, bytes] = {}
    parts: dict[str, bytes] = {}
    for identity in sorted(stage.FABRICA_IDS):
        name = identity + ".glb"
        relative = DIRECTORY + ("" if identity == "valdora_fabrica_01" else "fabrica_r4/") + name
        data = ("synthetic original R4 bytes: " + identity).encode()
        sources[relative] = data
        basename = "valdora_fabrica_01_r4" if identity == "valdora_fabrica_01" else identity
        blocks = [data[:20], data[20:]]
        row = {"id": identity, "path": "prototype/" + relative, "bytes": len(data),
               "sha256": digest(data), "parts": []}
        offset = 0
        for index, block in enumerate(blocks):
            path = stage.FABRICA_PARTS + basename + f".glb.part{index:03d}"
            row["parts"].append({"repository_path": path, "offset": offset,
                                 "bytes": len(block), "sha256": digest(block)})
            parts[path] = block
            offset += len(block)
        manifest["files"].append(row)
    return manifest, sources, parts


class FabricaStagingTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.manifest, self.sources, self.parts = fixture_inventory()
        for path, data in self.parts.items():
            self.write(path, data)
        self.write_manifest()
        data = self.sources[DIRECTORY + "valdora_fabrica_01.glb"]
        self.taberna = b"synthetic preserved Taberna"
        patcher = mock.patch.dict(stage.WORKPLACE_FILES, {
            "valdora_fabrica_01.glb": (digest(data), len(data)),
            "valdora_taberna_01.glb": (digest(self.taberna), len(self.taberna)),
        }, clear=True)
        patcher.start()
        self.addCleanup(patcher.stop)

    def write(self, path: str, data: bytes) -> Path:
        target = self.root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        return target

    def write_manifest(self):
        self.write(stage.FABRICA_MANIFEST, encoded(self.manifest))

    def payload(self):
        return {**stage.fabrica_payload(self.root), "original/valdora_taberna_01.glb": self.taberna}

    def test_all_parts_reassemble_exactly_and_stage_without_changing_originals(self):
        payload = self.payload()
        self.assertEqual({key[10:]: data for key, data in payload.items() if key.startswith("prototype/")}, self.sources)
        receipt = stage.stage_workplace_files(self.root, payload)
        self.assertEqual(len(receipt["files"]), 11)
        self.assertFalse(receipt["release_approved"])
        self.assertEqual(receipt, stage.stage_workplace_files(self.root, {}))
        for path, data in self.parts.items():
            self.assertEqual((self.root / path).read_bytes(), data)

    def test_corrupted_part_blocks_before_any_original_is_written(self):
        path = next(iter(self.parts))
        self.write(path, b"x" * len(self.parts[path]))
        with self.assertRaisesRegex(ValueError, "checksum differs"):
            self.payload()
        self.assertFalse((self.root / "prototype" / DIRECTORY / "valdora_fabrica_01.glb").exists())

    def test_missing_last_part_is_not_an_accepted_partial_upload(self):
        (self.root / next(reversed(self.parts))).unlink()
        with self.assertRaisesRegex(ValueError, "Missing or unsafe"):
            self.payload()

    def test_reordered_or_gapped_parts_are_rejected(self):
        row = self.manifest["files"][0]
        original = copy.deepcopy(row["parts"])
        for mode in ("reverse", "gap", "duplicate"):
            row["parts"] = copy.deepcopy(original)
            if mode == "reverse":
                row["parts"].reverse()
            elif mode == "gap":
                row["parts"][1]["offset"] += 1
            else:
                row["parts"][1] = copy.deepcopy(row["parts"][0])
            self.write_manifest()
            with self.subTest(mode=mode), self.assertRaisesRegex(ValueError, "discontinuous"):
                self.payload()

    def test_missing_reusable_original_blocks_the_complete_staging(self):
        payload = self.payload()
        payload.pop("prototype/" + DIRECTORY + "fabrica_r4/fabrica01_work_knife.glb")
        with self.assertRaisesRegex(ValueError, "Required original authored asset is missing"):
            stage.stage_workplace_files(self.root, payload)
        self.assertFalse((self.root / "prototype" / DIRECTORY / "valdora_fabrica_01.glb").exists())

    def test_predecessor_is_preserved_and_rejected_instead_of_overwritten(self):
        path = self.write("prototype/" + DIRECTORY + "valdora_fabrica_01.glb", b"original R3 must survive")
        with self.assertRaisesRegex(ValueError, "another authored asset revision"):
            stage.stage_workplace_files(self.root, self.payload())
        self.assertEqual(path.read_bytes(), b"original R3 must survive")
        self.assertFalse((path.parent / "valdora_taberna_01.glb").exists())

    def test_reusable_destination_directory_symlink_is_rejected(self):
        original = self.root / "preserved"
        original.mkdir()
        (self.root / "prototype" / DIRECTORY / "fabrica_r4").symlink_to(original, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, "Unsafe workplace destination"):
            stage.stage_workplace_files(self.root, self.payload())
        self.assertEqual(list(original.iterdir()), [])

    def test_regular_file_in_destination_ancestors_blocks_all_building_writes(self):
        target = self.write("prototype/" + DIRECTORY + "fabrica_r4", b"preserved user file")
        with self.assertRaisesRegex(ValueError, "parent is not a directory"):
            stage.stage_workplace_files(self.root, self.payload())
        self.assertEqual(target.read_bytes(), b"preserved user file")
        for filename in stage.WORKPLACE_FILES:
            self.assertFalse((target.parent / filename).exists())

    def test_missing_inventory_member_and_foreign_destination_are_rejected(self):
        pristine = copy.deepcopy(self.manifest)
        for mode in ("missing", "foreign"):
            self.manifest = copy.deepcopy(pristine)
            if mode == "missing":
                self.manifest["files"].pop()
            else:
                self.manifest["files"][0]["path"] = "prototype/assets/other.glb"
            self.write_manifest()
            with self.subTest(mode=mode), self.assertRaises(ValueError):
                self.payload()


class FabricaPackageTests(unittest.TestCase):
    def bind_native_import(self, fixture, resource, target):
        fixture.source[resource + ".import"] = (fixture.entries["assets/" + resource + ".import"]
                                                 + f'[deps]\nsource_file="res://{resource}"\n'.encode())
        relative = target[len("assets/"):]
        fixture.source[relative] = fixture.entries[target]
        source_md5 = hashlib.md5(fixture.source[resource]).hexdigest()
        target_md5 = hashlib.md5(fixture.source[relative]).hexdigest()
        fixture.source[str(Path(relative).with_suffix(".md5"))] = (
            f'source_md5="{source_md5}"\ndest_md5="{target_md5}"\n'.encode())

    def fixture(self):
        fixture = SyntheticPayload()
        manifest, sources, _ = fixture_inventory()
        # The existing synthetic building bake and R4 source must describe the
        # same bytes, just as the real two-stage materializer and baker do.
        for row in manifest["files"]:
            relative = row["path"][10:]
            if row["id"] == "valdora_fabrica_01":
                sources[relative] = fixture.source[relative]
                row["bytes"] = len(sources[relative])
                row["sha256"] = digest(sources[relative])
        fixture.source.update(sources)
        fixture.entries.update({"assets/" + path: data for path, data in sources.items()})
        fixture.replace_document(MANIFEST, manifest)
        return fixture

    def test_all_ten_original_payloads_have_separate_provenance(self):
        checks = self.fixture().inspect()
        self.assertEqual(checks["fabrica_r4_content"]["status"], "pass")
        self.assertEqual(checks["fabrica_r4_provenance"]["status"], "pass")
        self.assertEqual(len(checks["fabrica_r4_provenance"]["evidence"]["resources"]), 10)

    def test_missing_tool_or_manifest_fails_with_current_and_unknown_source(self):
        for resource in (MANIFEST, DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb"):
            for current_source in (True, False):
                fixture = self.fixture()
                fixture.entries.pop("assets/" + resource)
                checks = fixture.inspect(current_source=current_source)
                self.assertEqual(checks["fabrica_r4_content"]["status"], "fail")
                self.assertEqual(checks["fabrica_r4_provenance"]["status"], "fail")

    def test_wrong_direct_bytes_and_changed_staged_source_are_rejected(self):
        resource = DIRECTORY + "fabrica_r4/fabrica01_long_tongs.glb"
        for mode in ("export", "source"):
            fixture = self.fixture()
            if mode == "export":
                fixture.entries["assets/" + resource] = b"stale earlier revision"
            else:
                fixture.source[resource] = b"stale earlier revision"
            self.assertEqual(fixture.inspect()["fabrica_r4_provenance"]["status"], "fail")

    def test_import_remap_is_resolved_and_the_actual_payload_is_recorded(self):
        fixture = self.fixture()
        resource = DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb"
        target = fixture.remap(resource)
        self.bind_native_import(fixture, resource, target)
        check = fixture.inspect()["fabrica_r4_provenance"]
        self.assertEqual(check["status"], "pass")
        row = next(row for row in check["evidence"]["resources"] if row["source"] == resource)
        self.assertEqual(row["entry"], target)
        self.assertEqual(row["sha256"], digest(fixture.entries[target]))

    def test_arbitrary_compiled_payload_cannot_pass_as_the_native_import(self):
        fixture = self.fixture()
        resource = DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb"
        target = fixture.remap(resource)
        self.bind_native_import(fixture, resource, target)
        fixture.entries[target] = b"Unrelated nonempty compiled payload"
        self.assertEqual(fixture.inspect()["fabrica_r4_provenance"]["status"], "fail")

    def test_old_native_import_stamp_cannot_certify_new_r4_source_bytes(self):
        fixture = self.fixture()
        resource = DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb"
        target = fixture.remap(resource)
        self.bind_native_import(fixture, resource, target)
        stamp = str(Path(target[len("assets/"):]).with_suffix(".md5"))
        fixture.source[stamp] = fixture.source[stamp].replace(hashlib.md5(fixture.source[resource]).hexdigest().encode(), b"0" * 32)
        self.assertEqual(fixture.inspect()["fabrica_r4_provenance"]["status"], "fail")

    def test_correct_raw_original_cannot_hide_corrupted_active_import(self):
        fixture = self.fixture()
        resource = DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb"
        target = fixture.remap(resource)
        self.bind_native_import(fixture, resource, target)
        fixture.entries[target] = b"Unrelated nonempty compiled payload"
        fixture.entries["assets/" + resource] = fixture.source[resource]
        self.assertEqual(fixture.inspect()["fabrica_r4_provenance"]["status"], "fail")

    def test_remapped_inventory_without_native_source_identity_is_incomplete(self):
        fixture = self.fixture()
        fixture.remap(DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb")
        for current_source in (True, False):
            checks = fixture.inspect(current_source=current_source)
            self.assertEqual(checks["fabrica_r4_content"]["status"], "pass")
            self.assertEqual(checks["fabrica_r4_provenance"]["status"], "incomplete")

    def test_incomplete_or_wrong_revision_manifest_is_rejected(self):
        for mode in ("missing", "revision", "duplicate"):
            fixture = self.fixture()
            manifest = json.loads(fixture.source[MANIFEST])
            if mode == "missing":
                manifest["files"].pop()
            elif mode == "revision":
                manifest["revision"] = 3
            else:
                manifest["files"][-1] = manifest["files"][0]
            fixture.replace_document(MANIFEST, manifest)
            self.assertEqual(fixture.inspect()["fabrica_r4_provenance"]["status"], "fail")

    def test_whole_r4_omission_is_detected_from_staged_source(self):
        fixture = self.fixture()
        fixture.entries = {path: data for path, data in fixture.entries.items()
                           if path != "assets/" + MANIFEST and "/fabrica_r4/" not in path}
        checks = fixture.inspect()
        self.assertEqual(checks["fabrica_r4_content"]["status"], "fail")
        self.assertEqual(checks["fabrica_r4_provenance"]["status"], "fail")


if __name__ == "__main__":
    unittest.main()
