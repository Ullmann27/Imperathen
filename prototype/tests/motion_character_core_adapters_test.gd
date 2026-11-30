extends SceneTree
## Producer regression, including real scene execution and negative evidence.
## Success here means the recorder works, never that its product metrics pass.

const Adapter = preload("res://tests/motion_character_core_adapters.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("CHARACTER_CORE_ADAPTER_FAIL ", label)


func _has(errors: Array[String], fragment: String) -> bool:
	for error: String in errors:
		if fragment in error:
			return true
	return false


func _binding_tests() -> void:
	var subject := "scenes/character_core/imperathen_character.tscn"
	var packed := load("res://" + subject) as PackedScene
	var actor := packed.instantiate() as CharacterCore
	root.add_child(actor)
	actor.set_physics_process(false)
	_check(Adapter.binding_errors(actor, actor, subject).is_empty(), "Real original scene/model/runtime binds")
	_check(not Adapter.binding_errors(actor, actor, "scenes/character_core/equipment_character.tscn").is_empty(), "A different scene cannot be relabelled as this subject")
	var original := actor.get_node("RigRoot/OriginalRig") as Node3D
	var original_path := original.scene_file_path
	original.scene_file_path = "res://assets/characters/not_the_original.glb"
	_check(_has(Adapter.binding_errors(actor, actor, subject), "different original model"), "Wrong live model binding is rejected")
	original.scene_file_path = original_path
	actor.get_animation_tree().active = false
	_check(_has(Adapter.binding_errors(actor, actor, subject), "inactive"), "Inactive native graph is rejected")
	actor.free()


func _run() -> void:
	_binding_tests()
	var contract_path := OS.get_environment("IMPERATHEN_MOTION_CONTRACT")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(contract_path))
	if not parsed is Dictionary:
		push_error("Explicit real motion contract is required")
		quit(2)
		return
	var definition := {}
	for item: Dictionary in parsed.get("families", []):
		if item.id == Adapter.FAMILY:
			definition = item.duplicate(true)
	if definition.is_empty():
		push_error("Registered CharacterCore family is required")
		quit(2)
		return
	var measured: Dictionary = await Adapter.new().measure(self, {"families": [definition]})
	var family: Dictionary = measured.get(Adapter.FAMILY, {})
	_check(not family.is_empty(), "The actual producer returns its registered family")
	_check((family.get("source_bindings", {}) as Dictionary).size() == definition.resources.size(), "All three exact scenes have independent source bindings")
	_check(not bool(family.get("visual_review_accepted", true)), "Numerical sampling never grants a visual review")
	var samples: Array = family.get("scenario_samples", [])
	for subject: String in definition.resources:
		for scenario: String in ["world_displacement", "collision", "walk_run_stop", "terrain_ik"]:
			var found := false
			for sample: Dictionary in samples:
				if sample.subject == subject and sample.scenario == scenario:
					found = found or (int(sample.sample_count) >= 60 and sample.trace.size() == int(sample.sample_count))
			_check(found, "Real 60 Hz trace exists: " + subject + "/" + scenario)
	var real_errors: Array[String] = Adapter.evidence_errors(definition, family)
	_check(not _has(real_errors, "Source binding") and not _has(real_errors, "Source bytes"), "Actual report remains bound to the current scene/model/runtime bytes")
	_check(_has(Adapter.evidence_errors(definition, {}), "Empty or inconsistent"), "Empty family output is rejected")
	var changed: Dictionary = family.duplicate(true)
	changed.scenario_samples[0].sample_count = 1
	changed.scenario_samples[0].trace = changed.scenario_samples[0].trace.slice(0, 1)
	_check(_has(Adapter.evidence_errors(definition, changed), "shortened"), "One-frame output cannot count as a measured scenario")
	changed = family.duplicate(true)
	changed.scenario_samples[0].trace = changed.scenario_samples[0].trace.slice(0, 1)
	_check(_has(Adapter.evidence_errors(definition, changed), "actual recorded frames"), "A declared frame count cannot hide a truncated trace")
	changed = family.duplicate(true)
	changed.scenario_samples = []
	_check(_has(Adapter.evidence_errors(definition, changed), "No actual subject/scenario"), "A total without subject/scenario samples is rejected")
	var first: String = definition.resources[0]
	changed = family.duplicate(true)
	changed.source_bindings[first].original_model = "res://assets/characters/wrong.glb"
	_check(_has(Adapter.evidence_errors(definition, changed), "Source binding"), "A wrong reported original model is rejected")
	changed = family.duplicate(true)
	changed.source_bindings[first].files_sha256[Adapter.MODEL_PATH] = "0".repeat(64)
	_check(_has(Adapter.evidence_errors(definition, changed), "Source bytes"), "A wrong original-model checksum is rejected")
	changed = family.duplicate(true)
	changed.source_bindings[first].loaded_scene = "res://scenes/character_core/phase1_review.tscn"
	_check(_has(Adapter.evidence_errors(definition, changed), "Source binding"), "A relabelled scene receipt is rejected")
	var incomplete_equipment := false
	for sample: Dictionary in samples:
		if sample.scenario == "equipment_transition":
			incomplete_equipment = not bool(sample.diagnostics.production_animation_hookup_verified) and not sample.errors.is_empty()
	_check(incomplete_equipment, "Explicit component marker fixture retains its missing-production-hookup error")
	_check(_has(real_errors, "imperathen_character.tscn/equipment_transition") and _has(real_errors, "phase1_review.tscn/equipment_transition"), "Scenes without EquipmentComponent do not acquire fabricated transition samples")
	var report_path := OS.get_environment("IMPERATHEN_CHARACTER_ADAPTER_REPORT")
	if not report_path.is_empty():
		var handle := FileAccess.open(report_path, FileAccess.WRITE)
		if handle != null:
			handle.store_string(JSON.stringify({"schema_version": 1, "scope": "isolated_real_CharacterCore_adapter_measurement_and_producer_regression",
				"engine": Engine.get_version_info(), "family_metrics": measured, "adapter_regression_checks": checks,
				"adapter_regression_failures": failures, "product_accepted": false, "visual_review_accepted": false,
				"source_files_sha256": {"motion_contract.json": FileAccess.get_sha256(contract_path),
					"motion_character_core_adapters.gd": FileAccess.get_sha256("res://tests/motion_character_core_adapters.gd"),
					"motion_character_core_adapters_test.gd": FileAccess.get_sha256("res://tests/motion_character_core_adapters_test.gd")}}, "  ") + "\n")
			handle.close()
		else:
			_check(false, "Measurement report could not be written")
	print("CHARACTER_CORE_ADAPTER_", "PASS" if failures.is_empty() else "FAIL", " ", checks - failures.size(), "/", checks,
		" producer checks; measured product errors=", family.errors.size(), "; no product or visual acceptance")
	quit(0 if failures.is_empty() else 1)
