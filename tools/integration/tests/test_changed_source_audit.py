"""Actual file fixtures for lexical checks; no GDScript compilation is implied."""
from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from audit_changed_sources import AUTHORITY_FILES, AUTHORITY_SCENES, Audit, Contracts, inspect_diff

ROOT = Path(__file__).resolve().parents[3]


class ChangedSourceAuditTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.api = Path(os.environ.get("IMPERATHEN_NATIVE_CONTRACTS", str(ROOT / "artifacts/source-audit/native_api/native_contracts.json"))).resolve()
        if not cls.api.is_file() or json.loads(cls.api.read_text()).get("metadata_source") != "ClassDB":
            raise RuntimeError("Run dump_godot_contracts.gd and set IMPERATHEN_NATIVE_CONTRACTS first")
        cls.directory = ROOT / "artifacts/source-audit/fixtures"
        cls.directory.mkdir(parents=True, exist_ok=True)

    def setUp(self) -> None:
        self.temporary = tempfile.TemporaryDirectory(prefix="case_", dir=self.directory)
        self.addCleanup(self.temporary.cleanup)
        self.folder = Path(self.temporary.name)

    def inspect(self, filename: str, source: str, old: str = "") -> Audit:
        path = self.folder / filename
        path.write_text(source)
        audit = Audit(Contracts(ROOT, self.api))
        audit.check_file(path.relative_to(ROOT).as_posix(), old)
        return audit

    def codes(self, audit: Audit) -> set[str]:
        return {item["code"] for item in audit.findings if item["severity"] == "error"}

    def test_python_compiler_rejects_return_outside_function(self) -> None:
        self.assertIn("PYTHON_COMPILE", self.codes(self.inspect("invalid.py", "return 4\n")))

    def test_python_compiles_without_executing_application(self) -> None:
        audit = self.inspect("valid.py", "def complete(value: int) -> int:\n    return value + 1\n\nraise RuntimeError('must never execute')\n")
        self.assertEqual(set(), self.codes(audit))
        self.assertTrue(any(item["kind"] == "python_ast_and_compile" for item in audit.proofs))

    def test_python_pass_including_exception_handler_is_rejected(self) -> None:
        audit = self.inspect("empty.py", "def empty():\n    pass\n\ntry:\n    int('x')\nexcept ValueError:\n    pass\n")
        self.assertEqual(2, sum(item["code"] == "EMPTY_PASS" for item in audit.findings))

    def test_python_other_unimplemented_bodies_are_rejected(self) -> None:
        audit = self.inspect("stubs.py", "def one():\n    ...\n\ndef two():\n    'only documentation'\n\ndef three():\n    raise NotImplementedError('missing')\n")
        self.assertTrue({"EMPTY_ELLIPSIS", "EMPTY_FUNCTION", "UNIMPLEMENTED_RAISE"} <= self.codes(audit))

    def test_new_gd_function_requires_both_types(self) -> None:
        audit = self.inspect("untyped.gd", "extends RefCounted\nfunc broken(value):\n\treturn value\n")
        self.assertEqual({"UNTYPED_PARAMETER", "UNTYPED_RETURN"}, self.codes(audit))

    def test_typed_multiline_static_function_with_nested_defaults(self) -> None:
        audit = self.inspect("typed.gd", 'extends RefCounted\nstatic func correct(\n\tname: String = "a,b:c",\n\toptions: Dictionary = {"items": [1, 2]},\n) -> Array[String]:\n\treturn [name, str(options)]\n')
        self.assertEqual(set(), self.codes(audit))

    def test_unchanged_legacy_signature_not_mislabelled_as_new(self) -> None:
        old = "extends RefCounted\nfunc legacy(value):\n\treturn value\n"
        audit = self.inspect("delta.gd", old + "\nfunc added(value: int) -> int:\n\treturn value + 1\n", old)
        self.assertEqual(set(), self.codes(audit))

    def test_legacy_api_comment_marker_and_empty_gd_body(self) -> None:
        audit = self.inspect("legacy.gd", "extends Spatial\n# TODO finish later\nfunc bad() -> void:\n\tpass\n")
        self.assertTrue({"LEGACY_GODOT_API", "UNFINISHED_COMMENT", "EMPTY_PASS"} <= self.codes(audit))

    def test_quoted_words_are_not_executable_placeholders(self) -> None:
        audit = self.inspect("quoted.gd", 'extends RefCounted\nfunc wording() -> String:\n\treturn "TODO pass Spatial # string content"\n')
        self.assertEqual(set(), self.codes(audit))

    def test_signal_typo_against_real_character_contract(self) -> None:
        source = "extends RefCounted\nfunc bind(actor: CharacterCore) -> void:\n\tactor.rig_buond.connect(_bound)\nfunc _bound(skeleton: Skeleton3D) -> void:\n\tprint(skeleton.name)\n"
        audit = self.inspect("signal_typo.gd", source)
        self.assertIn("UNKNOWN_SIGNALS", self.codes(audit))
        self.assertTrue(any("rig_buond" in item["message"] for item in audit.findings))

    def test_real_character_equipment_and_native_free(self) -> None:
        source = "extends RefCounted\nfunc bind(actor: CharacterCore, equipment: EquipmentComponent) -> void:\n\tactor.rig_bound.connect(_bound)\n\tequipment.switch_finished.connect(_switched)\n\tactor.free()\nfunc _bound(skeleton: Skeleton3D) -> void:\n\tprint(skeleton.name)\nfunc _switched(slot: String, committed: bool) -> void:\n\tprint(slot, committed)\n"
        audit = self.inspect("signals.gd", source)
        self.assertEqual(set(), self.codes(audit))
        self.assertTrue({"rig_bound", "switch_finished", "free"} <= {item["target"] for item in audit.proofs})

    def test_melee_preload_uses_real_source(self) -> None:
        source = 'extends RefCounted\nconst Melee = preload("res://scripts/domain/melee/melee_core.gd")\nfunc state() -> Dictionary:\n\treturn Melee.new_state(1)\n'
        self.assertEqual(set(), self.codes(self.inspect("melee.gd", source)))
        self.assertIn("UNKNOWN_METHODS", self.codes(self.inspect("bad_melee.gd", source.replace("Melee.new_state", "Melee.new_stat"))))

    def test_missing_node_against_actual_character_scene(self) -> None:
        source = 'extends RefCounted\nconst ActorScene: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")\nfunc inspect() -> Node:\n\tvar actor: CharacterCore = ActorScene.instantiate() as CharacterCore\n\treturn actor.get_node("RigRoot/MissingSkeleton")\n'
        self.assertIn("MISSING_NODE", self.codes(self.inspect("missing_node.gd", source)))
        valid = self.inspect("valid_node.gd", source.replace("RigRoot/MissingSkeleton", "FootPlacement/LeftRay"))
        self.assertEqual(set(), self.codes(valid))
        self.assertTrue(any(item["kind"] == "serialized_node" and item["target"] == "FootPlacement/LeftRay" for item in valid.proofs))

    def test_imported_subtree_is_unresolved_never_invented(self) -> None:
        source = 'extends RefCounted\nconst ActorScene: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")\nfunc inspect() -> Node:\n\tvar actor: CharacterCore = ActorScene.instantiate() as CharacterCore\n\treturn actor.get_node("RigRoot/OriginalRig/UnknownImportedNode")\n'
        audit = self.inspect("opaque.gd", source)
        self.assertEqual(set(), self.codes(audit))
        self.assertTrue(any(item["code"] == "UNRESOLVED_IMPORTED_SUBTREE" for item in audit.findings))
        self.assertFalse(any(item["kind"] == "serialized_node" for item in audit.proofs))

    def test_dynamic_node_path_is_explicitly_unresolved(self) -> None:
        audit = self.inspect("dynamic.gd", "extends RefCounted\nfunc inspect(actor: CharacterCore, path: NodePath) -> Node:\n\treturn actor.get_node(path)\n")
        self.assertEqual(set(), self.codes(audit))
        self.assertTrue(any(item["code"] == "UNRESOLVED_NODE_PATH" for item in audit.findings))

    def test_serialized_missing_parent_and_signal_typo(self) -> None:
        missing = self.inspect("missing_parent.tscn", '[gd_scene format=3]\n[node name="Root" type="Node"]\n[node name="Child" type="Node" parent="Absent"]\n')
        self.assertIn("SCENE_CONTRACT", self.codes(missing))
        wrong = self.inspect("connection.tscn", '[gd_scene format=3]\n[node name="Root" type="Button"]\n[connection signal="presssed" from="." to="." method="queue_free"]\n')
        self.assertIn("UNKNOWN_SIGNALS", self.codes(wrong))

    def test_nested_class_members_are_not_members_of_outer_script(self) -> None:
        source = "extends RefCounted\nclass Inner:\n\tsignal inner_only_signal\n\tfunc inner_only_method() -> int:\n\t\treturn 1\nfunc outer() -> void:\n\tself.inner_only_signal.emit()\n\tself.inner_only_method()\n"
        audit = self.inspect("nested.gd", source)
        self.assertTrue({"UNKNOWN_SIGNALS", "UNKNOWN_METHODS"} <= self.codes(audit))
        self.assertFalse(any(item["target"] in {"inner_only_signal", "inner_only_method"} for item in audit.proofs))

    def test_stringname_signal_typo_and_valid_signal(self) -> None:
        wrong = self.inspect("stringname.gd", 'extends RefCounted\nfunc bind(actor: CharacterCore) -> void:\n\tactor.connect(&"rig_buond", Callable())\n')
        self.assertTrue(any(item["code"] == "UNKNOWN_SIGNALS" and "rig_buond" in item["message"] for item in wrong.findings))
        good = self.inspect("good_stringname.gd", 'extends RefCounted\nfunc bind(actor: CharacterCore) -> void:\n\tactor.connect(&"rig_bound", Callable())\n')
        self.assertEqual(set(), self.codes(good))
        self.assertTrue(any(item["kind"] == "signals" and item["target"] == "rig_bound" for item in good.proofs))

    def test_nested_class_field_cannot_prove_an_outer_receiver(self) -> None:
        source = "extends RefCounted\nclass Inner:\n\tvar actor: CharacterCore\nfunc outer() -> void:\n\tactor.rig_bound.emit()\n"
        audit = self.inspect("nested_field.gd", source)
        self.assertTrue(any(item["code"] == "UNRESOLVED_RECEIVER" for item in audit.findings))
        self.assertFalse(any(item["target"] == "rig_bound" for item in audit.proofs))

    def test_nested_class_preload_cannot_prove_an_outer_alias(self) -> None:
        source = 'extends RefCounted\nclass Inner:\n\tconst Melee = preload("res://scripts/domain/melee/melee_core.gd")\nfunc outer() -> Dictionary:\n\treturn Melee.new_state(1)\n'
        audit = self.inspect("nested_alias.gd", source)
        self.assertTrue(any(item["code"] == "UNRESOLVED_RECEIVER" for item in audit.findings))
        self.assertFalse(any(item["kind"] == "methods" and item["target"] == "new_state" for item in audit.proofs))

    def test_outer_field_cannot_prove_a_nested_receiver(self) -> None:
        source = "extends RefCounted\nvar outer_node: Node\nclass Inner:\n\tfunc bad() -> void:\n\t\touter_node.tree_entered.emit()\n"
        audit = self.inspect("outer_field_in_nested.gd", source)
        self.assertTrue(any(item["code"] == "UNRESOLVED_RECEIVER" for item in audit.findings))
        self.assertFalse(any(item["target"] == "tree_entered" for item in audit.proofs))

    def test_nested_scope_with_own_typed_receiver_remains_unresolved(self) -> None:
        source = "extends RefCounted\nclass Inner:\n\tfunc local(actor: CharacterCore) -> void:\n\t\tactor.rig_bound.emit()\n"
        audit = self.inspect("bounded_nested.gd", source)
        self.assertTrue(any(item["code"] == "UNRESOLVED_RECEIVER" for item in audit.findings))
        self.assertFalse(any(item["target"] == "rig_bound" for item in audit.proofs))

    def test_dynamic_signal_name_is_not_silently_skipped(self) -> None:
        audit = self.inspect("dynamic_signal.gd", 'extends RefCounted\nfunc bind(actor: CharacterCore, name: StringName) -> void:\n\tactor.connect(name, Callable())\n')
        self.assertEqual(set(), self.codes(audit))
        self.assertTrue(any(item["code"] == "UNRESOLVED_SIGNAL" for item in audit.findings))

    def test_exact_git_scope_staged_untracked_ignored_and_deleted(self) -> None:
        repo = self.folder / "isolated_git_fixture"
        repo.mkdir()
        for relative in (*AUTHORITY_FILES, *AUTHORITY_SCENES):
            target = repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / relative, target)
        (repo / ".gitignore").write_text("artifacts/\nignored.py\n")
        (repo / "changed.py").write_text("value = 1\n")
        (repo / "deleted.py").write_text("value = 1\n")
        def command(*args: str) -> str:
            return subprocess.check_output(["git", "-C", str(repo), *args], text=True, stderr=subprocess.STDOUT)
        command("init", "-q", "-b", "audit-fixture")
        command("add", ".")
        command("-c", "user.name=Audit Fixture", "-c", "user.email=audit-fixture@example.invalid", "commit", "-qm", "Fixture baseline")
        base = command("rev-parse", "HEAD").strip()
        (repo / "changed.py").write_text("value = 2\n")
        (repo / "new.gd").write_text("extends RefCounted\nfunc value() -> int:\n\treturn 1\n")
        (repo / "staged.tscn").write_text('[gd_scene format=3]\n[node name="Root" type="Node"]\n')
        command("add", "staged.tscn")
        (repo / "ignored.py").write_text("return invalid\n")
        (repo / "notes.md").write_text("Documentation\n")
        (repo / "deleted.py").unlink()
        report = inspect_diff(repo, base, None)
        self.assertTrue(report["passed"], report["findings"])
        self.assertEqual({"changed.py", "new.gd", "staged.tscn"}, {item["path"] for item in report["checked_files"]})


if __name__ == "__main__":
    unittest.main(verbosity=2)
