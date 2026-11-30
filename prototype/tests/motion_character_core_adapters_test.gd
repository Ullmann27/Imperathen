extends SceneTree
## Producer regression, including real scene execution and negative evidence.
## Success here means the recorder works, never that its product metrics pass.

const Adapter = preload("res://tests/motion_character_core_adapters.gd")
var checks := 0
var failures: Array[String] = []
var contact_negative_control: Dictionary = {}
var sliding_negative_control: Dictionary = {}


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


func _transition_history_tests() -> void:
	var adapter := Adapter.new()
	var actual_pose: Array[Transform3D] = [Transform3D.IDENTITY]
	var absent_pose: Array[Transform3D] = []
	var sample := {"finite": true, "errors": [], "metrics": adapter._metrics(), "worst": {}, "transition_evidence": []}
	adapter._transition(sample, absent_pose, actual_pose, actual_pose, [40, 41, 42], {"scope": "missing-history negative control"})
	_check(not bool(sample.finite) and not sample.errors.is_empty(), "Missing actual pre-command pose cannot become a zero transition")
	sample = {"finite": true, "errors": [], "metrics": adapter._metrics(), "worst": {}, "transition_evidence": []}
	adapter._transition(sample, actual_pose, actual_pose, actual_pose, [40, 40, 41], {"scope": "duplicate-clock negative control"})
	_check(not bool(sample.finite) and not sample.errors.is_empty(), "Repeated physics frame cannot become a measured transition")


func _unlocked_contact_test() -> void:
	var adapter := Adapter.new()
	var fixture: Dictionary = await adapter._fixture(self, "scenes/character_core/imperathen_character.tscn", "unlocked_contact_negative_control")
	if not fixture.errors.is_empty():
		_check(false, "Actual unlocked-contact negative-control fixture binds")
		await adapter._dispose(fixture)
		return
	var actor: CharacterCore = fixture.actor
	actor.set_ik_enabled(false)
	actor.request_motion(Vector3.FORWARD, 1.0, CharacterCore.Gait.WALK)
	var sample: Dictionary = adapter._observer(fixture)
	await adapter._run_frames(self, fixture, sample, 120)
	_check(int(sample.count) == 120, "Unlocked-contact negative control executes all actual physics frames")
	_check(int(sample.contact_samples.L) > 0 and int(sample.contact_samples.R) > 0, "Real near-ground soles remain observed with native locking disabled")
	_check(int(sample.locked_contact_samples.L) == 0 and int(sample.locked_contact_samples.R) == 0, "No fabricated locked contacts in the disabled-IK control")
	_check(int(sample.unlocked_contact_samples.L) > 0 and int(sample.unlocked_contact_samples.R) > 0, "Physical unlocked contacts are counted independently")
	_check(float(sample.metrics.max_support_slip_m) > 0.0, "Unlocking does not erase the measured sliding sole trace")
	contact_negative_control = {"scope": "public set_ik_enabled(false) deliberately used as a negative control",
		"sample_count": sample.count, "contact_samples": sample.contact_samples,
		"locked_contact_samples": sample.locked_contact_samples, "unlocked_contact_samples": sample.unlocked_contact_samples,
		"contact_frames": sample.contact_frames, "locked_contact_frames": sample.locked_contact_frames,
		"geometric_contact_frames": sample.geometric_contact_frames, "geometric_contact_samples": sample.geometric_contact_samples,
		"geometric_max_support_slip_m": sample.geometric_max_support_slip_m,
		"near_ground_max_drift_m": sample.near_ground_max_drift_m,
		"longest_contact_frames": sample.longest_contact_frames, "max_support_slip_m": sample.metrics.max_support_slip_m}
	await adapter._dispose(fixture)


func _geometric_sliding_test() -> void:
	var adapter := Adapter.new()
	var fixture: Dictionary = await adapter._fixture(self, "scenes/character_core/imperathen_character.tscn", "geometric_sliding_negative_control")
	if not fixture.errors.is_empty():
		_check(false, "Actual geometric sliding negative-control fixture binds")
		await adapter._dispose(fixture)
		return
	var sample: Dictionary = adapter._observer(fixture)
	var observed: bool = await adapter._tick(self, fixture, sample)
	_check(observed, "Geometric sliding control seeds its anchors on an actual native physics frame")
	_check(int(sample.geometric_contact_samples.L) > 0 and int(sample.geometric_contact_samples.R) > 0, "Sliding control starts from independently observed actual sole support")
	var actor: CharacterCore = fixture.actor
	# Deliberate fault injection after native evaluation: move the actual actor,
	# skeleton and skinned soles 25 mm along the real physical floor. This is a
	# negative observer control, not a production motion sample or fake frame.
	actor.global_position += Vector3(0.025, 0.0, 0.0)
	adapter._contacts(fixture, sample)
	var actual := float(sample.metrics.max_support_slip_m)
	_check(actual > 0.015 and absf(actual - 0.025) < 0.0001, "Actual 25 mm geometric sole slip exceeds the unchanged 15 mm gate")
	sliding_negative_control = {"scope": "deliberate 25 mm post-native physical actor/skin offset; geometric observer only",
		"injected_world_offset_m": 0.025, "geometric_max_support_slip_m": actual,
		"near_ground_max_drift_m": sample.near_ground_max_drift_m,
		"geometric_contact_samples": sample.geometric_contact_samples}
	await adapter._dispose(fixture)


func _run() -> void:
	_binding_tests()
	_transition_history_tests()
	await _unlocked_contact_test()
	await _geometric_sliding_test()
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
	for count in [2, 60, 359]:
		changed = family.duplicate(true)
		changed.sample_count = int(changed.sample_count) - int(changed.scenario_samples[0].sample_count) + count
		changed.scenario_samples[0].sample_count = count
		changed.scenario_samples[0].trace = changed.scenario_samples[0].trace.slice(0, count)
		changed.scenario_samples[0].duration_s = float(count) / 60.0
		_check(_has(Adapter.evidence_errors(definition, changed), "complete prescribed"), "Internally consistent but shortened scenario is rejected: " + str(count) + " frames")
	changed = family.duplicate(true)
	changed.scenario_samples[0].trace = changed.scenario_samples[0].trace.slice(0, 1)
	_check(_has(Adapter.evidence_errors(definition, changed), "actual recorded frames"), "A declared frame count cannot hide a truncated trace")
	changed = family.duplicate(true)
	changed.scenario_samples[0].trace[1].physics_frame = changed.scenario_samples[0].trace[0].physics_frame
	_check(_has(Adapter.evidence_errors(definition, changed), "consecutive actual physics"), "Duplicated real-clock receipts cannot claim a full 60 Hz trace")
	changed = family.duplicate(true)
	changed.scenario_samples[0].metrics.max_support_slip_m = float(changed.scenario_samples[0].diagnostics.geometric_max_support_slip_m) + 0.1
	_check(_has(Adapter.evidence_errors(definition, changed), "independently measured geometric support"), "A substituted support-slip metric cannot replace the geometric observation")
	changed = family.duplicate(true)
	changed.scenario_samples = []
	_check(_has(Adapter.evidence_errors(definition, changed), "No actual subject/scenario"), "A total without subject/scenario samples is rejected")
	changed = family.duplicate(true)
	for index in changed.scenario_samples.size():
		if changed.scenario_samples[index].scenario == "terrain_ik" and changed.scenario_samples[index].segment == "step":
			changed.sample_count -= int(changed.scenario_samples[index].sample_count)
			changed.scenario_samples.remove_at(index)
			break
	_check(_has(Adapter.evidence_errors(definition, changed), "/terrain_ik/step"), "Slope-only output cannot hide the missing actual stair segment")
	changed = family.duplicate(true)
	for index in changed.scenario_samples[0].trace.size():
		changed.scenario_samples[0].trace[index].left_near_ground = index == 0
		changed.scenario_samples[0].trace[index].left_locked_contact = index == 0
		changed.scenario_samples[0].trace[index].left_geometric_support = index == 0
	for field: String in ["contact_frames", "locked_contact_frames", "longest_contact_frames", "longest_locked_contact_frames", "geometric_contact_frames", "longest_geometric_contact_frames"]:
		changed.scenario_samples[0].diagnostics[field].L = 1
	_check(_has(Adapter.evidence_errors(definition, changed), "contact-duration"), "One physical contact probe cannot claim a sustained actual/locked stance")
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
				"unlocked_contact_negative_control": contact_negative_control,
				"geometric_sliding_negative_control": sliding_negative_control,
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
