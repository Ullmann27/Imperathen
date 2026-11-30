"""Synthetic ZIP regressions for authored workplaces and their material bank.

These fixtures exercise only package inventory and source/receipt binding. They
contain no Android executable, signature or engine-produced model. A successful
content check must not be reported as an installable or visually verified APK.
"""
from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path, PurePosixPath
import tempfile
import unittest
import zipfile


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    "workplace_payload_validator", ROOT / "tools/validate_android_apk.py"
)
V = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(V)

DIRECTORY = "assets/architecture/workplaces/"
SITES = ("valdora_taberna_01", "valdora_fabrica_01")
MANIFEST = DIRECTORY + "build_manifest.json"
GRID = "assets/world/waystation/valdora_walk_grid.json"
MANAGER = "scripts/world/village/authored_workplaces.gd"
CATALOG = "scripts/world/village/authored_workplace_catalog.gd"
COLORS = "scripts/visuals/gltf_vertex_colors.gd"
WORKPLACE_PATHS = {
    MANAGER, CATALOG, COLORS, MANIFEST, GRID,
    *(DIRECTORY + site + suffix
      for site in SITES for suffix in (".glb", ".tscn", "_collision.tres")),
}
CC0_LIBRARY = "scripts/rendering/cc0_material_library.gd"
CC0_PATHS = {
    CC0_LIBRARY, "assets/cc0_foundation/catalog.json",
    *(f"assets/cc0_foundation/{family}/{texture}.png"
      for family in ("fine_grained_wood", "forest_floor", "rock_01")
      for texture in ("albedo", "normal", "orm", "terrain_relief")),
}


def encoded(value: object) -> bytes:
    return (json.dumps(value, sort_keys=True) + "\n").encode("utf-8")


def digest(value: bytes) -> str:
    return hashlib.sha256(value).hexdigest()


class SyntheticPayload:
    def __init__(self, *, workplaces: bool = True, materials: bool = True) -> None:
        self.source: dict[str, bytes] = {}
        if workplaces:
            self.source.update({
                MANAGER: b"extends Node3D\n# Synthetic workplace fixture.\n",
                CATALOG: b"extends RefCounted\n# Synthetic site catalogue.\n",
                COLORS: b"extends RefCounted\n# Synthetic colour adapter.\n",
                GRID: encoded({"origin": [-2.0, -1.0], "cell": 0.5,
                               "rows": ["....", ".##.", "...."]}),
            })
            sites = []
            for site in SITES:
                stem = DIRECTORY + site
                visual = ("Synthetic non-executable GLB fixture: " + site).encode()
                scene = (
                    '[gd_scene load_steps=3 format=3]\n'
                    f'[ext_resource type="PackedScene" path="res://{stem}.glb" id="1"]\n'
                    f'[ext_resource type="Shape3D" path="res://{stem}_collision.tres" id="2"]\n'
                    f'[node name="{site}" type="Node3D"]\n'
                    '[node name="Visuals" parent="." instance=ExtResource("1")]\n'
                    '[node name="Collision" type="StaticBody3D" parent="."]\n'
                    '[node name="Shape" type="CollisionShape3D" parent="Collision"]\n'
                    'shape = ExtResource("2")\n'
                ).encode()
                collision = (
                    '[gd_resource type="ConcavePolygonShape3D" format=3]\n'
                    f'; Synthetic collision for {site}.\n'
                    '[resource]\ndata = PackedVector3Array(0, 0, 0, 1, 0, 0, 0, 0, 1)\n'
                ).encode()
                self.source.update({stem + ".glb": visual, stem + ".tscn": scene,
                                    stem + "_collision.tres": collision})
                sites.append({"id": site, "source_sha256": digest(visual),
                              "scene_sha256": digest(scene),
                              "collision_sha256": digest(collision)})
            self.source[MANIFEST] = encoded({
                "scope": "offline_exact_authored_geometry_bake",
                "passed": True, "errors": [], "sites": sites,
            })
        if materials:
            self.source.update({path: ("Synthetic CC0 fixture: " + path).encode()
                                for path in CC0_PATHS})
            self.source[CC0_LIBRARY] = b"extends RefCounted\n# Synthetic material library.\n"
            self.source["assets/cc0_foundation/catalog.json"] = encoded({
                "schema_version": 1, "license": "CC0-1.0",
                "materials": {family: {"path": family} for family in
                              ("fine_grained_wood", "forest_floor", "rock_01")},
            })
        self.entries: dict[str, bytes] = {
            "assets/project.binary": b"ECFG synthetic configuration",
            **{"assets/" + path: ("Synthetic base resource: " + path).encode()
               for path in V.EXPECTED_RESOURCES},
            **{"assets/" + path: data for path, data in self.source.items()},
        }

    def remap(self, resource: str) -> str:
        """Use the exported naming contract with deliberately synthetic bytes."""
        suffix = PurePosixPath(resource).suffix
        exported_suffix = {".glb": ".scn", ".tscn": ".scn", ".tres": ".res",
                           ".gd": ".gdc", ".png": ".ctex"}[suffix]
        imported = suffix in (".glb", ".png")
        folder = ".godot/imported/" if imported else ".godot/exported/"
        target = folder + digest(resource.encode())[:20] + exported_suffix
        remap = "assets/" + resource + (".import" if imported else ".remap")
        self.entries.pop("assets/" + resource)
        self.entries[remap] = f'[remap]\npath="res://{target}"\n'.encode()
        entry = "assets/" + target
        self.entries[entry] = ("Synthetic transformed payload: " + resource).encode()
        return entry

    def replace_document(self, resource: str, value: object, *, source: bool = True) -> None:
        payload = encoded(value)
        self.entries["assets/" + resource] = payload
        if source:
            self.source[resource] = payload

    def inspect(self, *, current_source: bool = True) -> dict[str, dict]:
        with tempfile.TemporaryDirectory(prefix="imperathen-synthetic-workplace-") as work:
            root = Path(work)
            source = root / "source"
            source.mkdir()
            if current_source:
                for relative, data in self.source.items():
                    path = source / relative
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(data)
            package = root / "synthetic-not-an-android-app.apk"
            with zipfile.ZipFile(package, "w") as archive:
                for entry, data in self.entries.items():
                    archive.writestr(entry, data)
            report = {"checks": []}
            V.inspect_zip(package, report, "arm64-v8a", source)
            return {check["id"]: check for check in report["checks"]}


class WorkplacePayloadTest(unittest.TestCase):
    def test_complete_direct_contract_records_actual_payload_hashes(self):
        fixture = SyntheticPayload()
        checks = fixture.inspect()
        for name, expected in (("authored_workplace_content", WORKPLACE_PATHS),
                               ("cc0_material_content", CC0_PATHS)):
            check = checks[name]
            self.assertEqual(check["status"], "pass")
            payloads = check["evidence"]["resources"]
            self.assertEqual({row["source"] for row in payloads}, expected)
            self.assertEqual({row["source"]: row["sha256"] for row in payloads},
                             {path: digest(fixture.source[path]) for path in expected})
        self.assertEqual(checks["authored_workplace_provenance"]["status"], "pass")
        self.assertEqual(checks["godot_project_content"]["status"], "pass")
        self.assertEqual(checks["apk_core_entries"]["status"], "fail")
        self.assertEqual(checks["godot_native_library"]["status"], "fail")

    def test_every_workplace_resource_is_required_with_current_or_unknown_source(self):
        for path in sorted(WORKPLACE_PATHS):
            for current_source in (True, False):
                with self.subTest(resource=path, current_source=current_source):
                    fixture = SyntheticPayload(materials=False)
                    fixture.entries.pop("assets/" + path)
                    checks = fixture.inspect(current_source=current_source)
                    check = checks["authored_workplace_content"]
                    self.assertEqual(check["status"], "fail")
                    self.assertEqual(check["evidence"]["missing_resources"], [path])
                    self.assertEqual(checks["godot_project_content"]["status"], "fail")

    def test_complete_remaps_accept_transformed_bytes_and_record_target_hashes(self):
        fixture = SyntheticPayload()
        targets = {path: fixture.remap(path) for path in sorted(WORKPLACE_PATHS | CC0_PATHS)
                   if not path.endswith(".json")}
        checks = fixture.inspect()
        for name in ("authored_workplace_content", "cc0_material_content"):
            self.assertEqual(checks[name]["status"], "pass")
            for row in checks[name]["evidence"]["resources"]:
                if row["source"] in targets:
                    self.assertEqual(row["mode"], "remapped")
                    self.assertEqual(row["entry"], targets[row["source"]])
                    self.assertEqual(row["sha256"], digest(fixture.entries[row["entry"]]))
                    self.assertNotEqual(row["sha256"], digest(fixture.source[row["source"]]))
        self.assertEqual(checks["authored_workplace_provenance"]["status"], "pass")

    def test_dangling_or_empty_remap_target_fails(self):
        for path in sorted(WORKPLACE_PATHS | CC0_PATHS):
            if path.endswith(".json"):
                continue
            for empty in (False, True):
                with self.subTest(resource=path, empty=empty):
                    fixture = SyntheticPayload()
                    target = fixture.remap(path)
                    if empty:
                        fixture.entries[target] = b""
                    else:
                        fixture.entries.pop(target)
                    checks = fixture.inspect()
                    group = "authored_workplace_content" if path in WORKPLACE_PATHS else "cc0_material_content"
                    self.assertEqual(checks[group]["status"], "fail")
                    self.assertIn(path, checks[group]["evidence"]["missing_resources"])

    def test_source_only_activation_rejects_the_entire_omitted_feature(self):
        for marker in (MANAGER, CATALOG, MANIFEST, DIRECTORY + SITES[0] + ".glb"):
            with self.subTest(marker=marker):
                fixture = SyntheticPayload(materials=False)
                fixture.source = {marker: fixture.source[marker]}
                for path in WORKPLACE_PATHS:
                    fixture.entries.pop("assets/" + path)
                checks = fixture.inspect()
                check = checks["authored_workplace_content"]
                self.assertEqual(check["status"], "fail")
                self.assertTrue(check["evidence"]["required_by_source"])
                self.assertFalse(check["evidence"]["detected_in_archive"])
                self.assertEqual(set(check["evidence"]["missing_resources"]), WORKPLACE_PATHS)
                self.assertEqual(checks["authored_workplace_provenance"]["status"], "fail")

    def test_packaged_only_activation_checks_content_and_provenance(self):
        checks = SyntheticPayload().inspect(current_source=False)
        for name in ("authored_workplace_content", "cc0_material_content"):
            self.assertEqual(checks[name]["status"], "pass")
            self.assertFalse(checks[name]["evidence"]["required_by_source"])
            self.assertTrue(checks[name]["evidence"]["detected_in_archive"])
        self.assertEqual(checks["authored_workplace_provenance"]["status"], "pass")

    def test_partial_packaged_only_feature_is_not_treated_as_historical(self):
        for marker in (MANAGER, CATALOG, MANIFEST, DIRECTORY + SITES[1] + ".tscn"):
            with self.subTest(marker=marker):
                fixture = SyntheticPayload(materials=False)
                for path in WORKPLACE_PATHS - {marker}:
                    fixture.entries.pop("assets/" + path)
                checks = fixture.inspect(current_source=False)
                self.assertEqual(checks["authored_workplace_content"]["status"], "fail")
                self.assertEqual(checks["authored_workplace_provenance"]["status"], "fail")

    def test_historical_shared_grid_and_colour_adapter_do_not_activate_workplaces(self):
        fixture = SyntheticPayload(workplaces=False, materials=False)
        fixture.source = {COLORS: b"Existing shared colour adapter", GRID: encoded({"legacy": True})}
        fixture.entries.update({"assets/" + path: data for path, data in fixture.source.items()})
        checks = fixture.inspect()
        for name in ("authored_workplace_content", "authored_workplace_provenance", "cc0_material_content"):
            self.assertNotIn(name, checks)
        self.assertEqual(checks["godot_project_content"]["status"], "pass")

    def test_changed_route_bytes_fail_even_when_the_grid_still_parses(self):
        fixture = SyntheticPayload(materials=False)
        grid = json.loads(fixture.source[GRID])
        grid["rows"][0] = ".#.."
        fixture.replace_document(GRID, grid, source=False)
        checks = fixture.inspect()
        self.assertEqual(checks["authored_workplace_content"]["status"], "pass")
        check = checks["authored_workplace_provenance"]
        self.assertEqual(check["status"], "fail")
        self.assertIn("Exported workplace data differs from staged source: " + GRID,
                      check["evidence"]["errors"])

    def test_stale_exported_manifest_fails_against_the_staged_receipt(self):
        fixture = SyntheticPayload(materials=False)
        manifest = json.loads(fixture.source[MANIFEST])
        manifest["sites"][0]["scene_sha256"] = "0" * 64
        fixture.replace_document(MANIFEST, manifest, source=False)
        check = fixture.inspect()["authored_workplace_provenance"]
        self.assertEqual(check["status"], "fail")
        self.assertIn("Exported workplace data differs from staged source: " + MANIFEST,
                      check["evidence"]["errors"])

    def test_staged_model_scene_or_collision_change_invalidates_its_receipt(self):
        for site in SITES:
            for suffix in (".glb", ".tscn", "_collision.tres"):
                with self.subTest(site=site, suffix=suffix):
                    fixture = SyntheticPayload(materials=False)
                    path = DIRECTORY + site + suffix
                    fixture.source[path] += b"\nchanged after bake"
                    fixture.remap(path)
                    check = fixture.inspect()["authored_workplace_provenance"]
                    self.assertEqual(check["status"], "fail")
                    self.assertIn("Stale workplace bake receipt: " + path, check["evidence"]["errors"])

    def test_raw_exported_model_scene_or_collision_change_fails_without_source(self):
        for site in SITES:
            for suffix in (".glb", ".tscn", "_collision.tres"):
                with self.subTest(site=site, suffix=suffix):
                    fixture = SyntheticPayload(materials=False)
                    path = DIRECTORY + site + suffix
                    fixture.entries["assets/" + path] += b"\nwrong exported revision"
                    check = fixture.inspect(current_source=False)["authored_workplace_provenance"]
                    self.assertEqual(check["status"], "fail")
                    self.assertIn("Exported raw workplace asset differs from bake receipt: " + path,
                                  check["evidence"]["errors"])

    def test_duplicate_site_id_is_rejected_even_when_json_matches_source(self):
        fixture = SyntheticPayload(materials=False)
        manifest = json.loads(fixture.source[MANIFEST])
        manifest["sites"][1] = manifest["sites"][0].copy()
        fixture.replace_document(MANIFEST, manifest)
        check = fixture.inspect()["authored_workplace_provenance"]
        self.assertEqual(check["status"], "fail")
        self.assertIn("Workplace bake receipt must pass for both unique authored buildings",
                      check["evidence"]["errors"])

    def test_failed_bake_or_invalid_hash_cannot_be_certified_by_matching_json(self):
        for defect in ("failed", "errors", "scope", "hash"):
            with self.subTest(defect=defect):
                fixture = SyntheticPayload(materials=False)
                manifest = json.loads(fixture.source[MANIFEST])
                if defect == "failed":
                    manifest["passed"] = False
                elif defect == "errors":
                    manifest["errors"] = ["bake failed"]
                elif defect == "scope":
                    manifest["scope"] = "unrelated_scope"
                else:
                    manifest["sites"][0]["source_sha256"] = "not-a-sha256"
                fixture.replace_document(MANIFEST, manifest)
                self.assertEqual(fixture.inspect()["authored_workplace_provenance"]["status"], "fail")

    def test_invalid_grid_is_rejected_even_when_source_and_package_match(self):
        for grid in ({"origin": [0, 0], "cell": 0, "rows": [".."]},
                     {"origin": [0, 0], "cell": True, "rows": [".."]},
                     {"origin": [0, float("inf")], "cell": 1, "rows": [".."]},
                     {"origin": [0, 0], "cell": 1, "rows": ["..", "."]},
                     {"origin": [0, 0], "cell": 1, "rows": [".X"]},
                     {"origin": [0, 0], "cell": 1, "rows": []}):
            with self.subTest(grid=grid):
                fixture = SyntheticPayload(materials=False)
                fixture.replace_document(GRID, grid)
                check = fixture.inspect()["authored_workplace_provenance"]
                self.assertEqual(check["status"], "fail")
                self.assertIn("Invalid baked Valdora walk grid", check["evidence"]["errors"])

    def test_every_cc0_resource_including_each_relief_is_required(self):
        for path in sorted(CC0_PATHS):
            with self.subTest(resource=path):
                fixture = SyntheticPayload(workplaces=False)
                fixture.entries.pop("assets/" + path)
                check = fixture.inspect()["cc0_material_content"]
                self.assertEqual(check["status"], "fail")
                self.assertEqual(check["evidence"]["missing_resources"], [path])

    def test_entire_cc0_payload_omission_is_detected_from_source_library(self):
        fixture = SyntheticPayload(workplaces=False)
        for path in CC0_PATHS:
            fixture.entries.pop("assets/" + path)
        check = fixture.inspect()["cc0_material_content"]
        self.assertEqual(check["status"], "fail")
        self.assertTrue(check["evidence"]["required_by_source"])
        self.assertFalse(check["evidence"]["detected_in_archive"])
        self.assertEqual(set(check["evidence"]["missing_resources"]), CC0_PATHS)

    def test_pck_only_workplace_evidence_remains_incomplete(self):
        fixture = SyntheticPayload(materials=False)
        fixture.entries = {"assets/game.pck": b"Synthetic unreadable PCK fixture"}
        checks = fixture.inspect()
        for name in ("authored_workplace_content", "authored_workplace_provenance", "godot_project_content"):
            self.assertEqual(checks[name]["status"], "incomplete")


if __name__ == "__main__":
    unittest.main()
