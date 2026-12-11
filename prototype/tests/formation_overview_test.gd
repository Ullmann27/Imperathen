extends SceneTree
## Native ValleyScene overview. Compare the actual drawn primitive transforms
## to the production slot, movement and facing authority, not a second solver.

const Valley := preload("res://scripts/tactics/valley_scene.gd")
const Soldier := preload("res://scripts/visuals/soldier_visual.gd")
const Roles := preload("res://scripts/visuals/combat_motion_roles.gd")
const Symbols := preload("res://scripts/tactics/formation_overview_marks.gd")
const SHAPES := {"line":"FORMATION_02", "column":"FORMATION_01", "loose":"FORMATION_03", "testudo":"FORMATION_02"}
const ROLE_COMPANIES := {"heavy":"valley_guard", "officer":"valley_guard", "swordsman":"ridge_guard",
	"archer":"valley_bows", "slinger":"overview_slingers", "auxiliary":"ridge_bows",
	"spearman":"valley_spears", "cavalry":"muster_aux_eques_gallicus"}
const EXPECTED_SETTLE := {"heavy":0.18, "officer":0.14,"swordsman":0.10, "archer":0.09,
	"slinger":0.07, "auxiliary":0.11, "spearman":0.14, "cavalry":0.12}

var checks := 0
var failures: PackedStringArray
var stages := {}
var role_counts := {}
var max_position_error := 0.0
var max_yaw_error := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _run() -> void:
	if "--menu" in OS.get_cmdline_user_args():
		await _test_menu()
		return
	root.size = Vector2i(1280, 720)
	_check(not Valley.has_admitted_formation_cast(), "Rendered combat remains blocked without approved models")
	_check(not Soldier.has_admitted_formation_cast(), "No source proxy can be cast")
	for role: String in EXPECTED_SETTLE:
		_check(is_equal_approx(Roles.settling_blend(role, "march", "idle", true), EXPECTED_SETTLE[role]), "Native role settling " + role)
		_check(Roles.settling_blend(role, "attack", "idle", true) == 0.12, "Unchanged combat/action timing for " + role)
	for shape: String in SHAPES:
		_test_shape(shape)
		await process_frame
	var report := {"checks": checks, "failures": failures, "role_counts": role_counts, "formations": stages,
		"max_position_error_m":max_position_error, "max_yaw_error_rad":max_yaw_error,
		"represented_by":"geometric tactical symbols only", "approved_or_rendered_rigs":0,
		"motion_source":"native formation solver; no Rokoko export in delivered ZIP", "crossbow_enabled":false}
	print("FORMATION_OVERVIEW_RESULT ", JSON.stringify(report))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify(report, "\t") + "\n")
			else:
				quit(2)
				return
	quit(0 if failures.is_empty() else 1)


func _test_shape(shape: String) -> void:
	var scene := Valley.new()
	_check(scene.set_tactical_overview(), "Public opt-in explicitly creates an isolated exercise")
	root.add_child(scene)
	scene.set_process(false)
	var marker_root := scene.get_node_or_null("TacticalOverviewMarks")
	_check(marker_root != null and scene.hud.heading.text.contains("Formationsübersicht"), "Local overview has a live marker scene and explicit UI")
	_check(not scene.set_tactical_overview(), "Cannot change the representation after opening")
	var initial: Dictionary = scene.formation_overview_states()
	var counts := {}
	for uid: String in initial:
		var row: Dictionary = initial[uid]
		var role := String(row.motion_profile)
		counts[role] = int(counts.get(role, 0)) + 1
		_check(ROLE_COMPANIES.has(role), "No unsupported or optional crossbow role " + role)
		if ROLE_COMPANIES.has(role) and role != "spearman":
			_check(ROLE_COMPANIES[role] == row.company, "Canonical actual role/company mapping " + role)
		var marker: Node3D = marker_root._nodes[uid]
		_check(marker.get_node("Direction") is MeshInstance3D and marker.get_node("RoleLabel").text == Symbols.LABELS[role], "Visible geometric arrow and correct label " + role)
	_check(counts.size() == ROLE_COMPANIES.size() and initial.size() == scene.agents.agents.size(), "All eight real profiles are represented")
	role_counts = counts
	var checks_before: int = scene.model.steps
	var commanded := ["valley_guard"]
	var other_allies := ["valley_spears", "valley_bows", "overview_slingers", "muster_aux_eques_gallicus"]
	if shape != "testudo":
		commanded.append_array(other_allies)
	else:
		for id: String in other_allies:
			_check(not scene.model.order([id], "form", shape).ok, "Ineligible company cannot enter testudo: " + id)
	for id: String in commanded:
		scene._action("select", id)
		scene._action("form", shape)
		var squad: Dictionary = scene.model.squads[id]
		_check(squad.pending_formation == shape or squad.formation == shape, "Existing UI issues legal " + shape + " order to " + id)
	_check(not scene.model.order(["valley_guard"], "form", shape, "praefectus_valley_bows").ok, "Overview cannot grant a new command right")
	for id: String in ["ridge_guard", "ridge_bows"]:
		_check(not scene.model.order([id], "form", shape).ok, "Hostile role keeps its original authority")
	var guard: Dictionary = scene.model.squads.valley_guard
	var position_before: Vector2 = Vector2(guard.x, guard.z)
	_check(scene.model.order(["valley_guard"], "face", position_before + Vector2(12, -3)).ok, "Real face command")
	scene._action("pause")
	var finite_samples := 0
	var moved_yaw := 0.0
	var moved_marks := 0.0
	var live := {}
	for frame in range(132):
		scene._process(1.0 / 60.0)
		if frame % 12 != 11:
			continue
		live = scene.formation_overview_states()
		var fraction: float = scene.agents.render_fraction(scene.model)
		for uid: String in live:
			var row: Dictionary = live[uid]
			var actor = scene.agents.agents[uid]
			var expected: Dictionary = scene.agents.present_state(actor, fraction)
			var pos_delta := Vector3(row.position).distance_to(expected.position)
			var yaw_delta := absf(angle_difference(float(row.yaw), float(expected.yaw)))
			max_position_error = maxf(max_position_error, pos_delta)
			max_yaw_error = maxf(max_yaw_error, yaw_delta)
			if row.company == "valley_guard" and initial.has(uid):
				moved_yaw = maxf(moved_yaw, absf(angle_difference(float(initial[uid].yaw), float(row.yaw))))
				moved_marks = maxf(moved_marks, Vector3(initial[uid].position).distance_to(row.position))
			if pos_delta < 0.00001 and yaw_delta < 0.00001 and row.marker_visible and row.source == "tactical_marker" and row.slot == actor.slot:
				finite_samples += 1
	_check(scene.model.steps > checks_before, "The production local formation clock advanced")
	for id: String in commanded:
		_check(scene.model.squads[id].formation == shape, "Local model really resolved " + shape + " for " + id)
	_check(moved_marks > 0.10 and moved_yaw > 0.08, "Slots and heading react to the actual live model")
	_check(finite_samples >= initial.size() * 10, "Every marker follows the live solver trajectory, slots and facing: " + shape)
	var guard_slots := {}
	var commanded_roles := {}
	var active_count := 0
	for row: Dictionary in live.values():
		if row.company not in commanded:
			continue
		_check(row.shape == shape and row.formation_cue == SHAPES[shape], "Correct cue on actually settled " + shape + " role " + String(row.motion_profile))
		commanded_roles[row.motion_profile] = int(commanded_roles.get(row.motion_profile, 0)) + 1
		if row.company == "valley_guard":
			guard_slots[row.slot] = true
			active_count += 1
	_check(commanded_roles.size() == (2 if shape == "testudo" else 6), "All roles allowed for this local exercise's commanded formation are observed")
	_check(guard_slots.size() == active_count and guard_slots.size() == int(guard.strength), "One unique authoritative slot per real agent")
	_check(scene.formation_rig_nodes().is_empty() and scene.far_index.is_empty() and scene.find_children("*", "Skeleton3D", true, false).is_empty(), "No generic adult, body rig, or far silhouette may load")
	scene.set_quality("low")
	scene.set_quality("very_high")
	_check(scene.formation_rig_nodes().is_empty() and scene.formation_overview_states().size() == live.size(), "Display quality cannot change representation or IDs")
	stages[shape] = {"cue": SHAPES[shape], "steps": scene.model.steps, "solver_samples": finite_samples,
		"guard_slots": guard_slots.size(), "commanded_roles":commanded_roles,
		"max_heading_change_deg":rad_to_deg(moved_yaw), "max_marker_travel_m":moved_marks}
	scene.free()


func _test_menu() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui._finish_intro()
	await process_frame
	var state := JSON.stringify(game.model.data)
	for option: Button in game.ui._screen.find_children("*", "Button", true, false):
		if option.text == "Extras":
			option.pressed.emit()
			break
	await process_frame
	var button: Button
	for option: Node in game.ui._screen.find_children("*", "Button", true, false):
		if option.text == "Formationsübersicht":
			button = option
	_check(is_instance_valid(button) and not button.disabled, "Public local Formationsübersicht menu action")
	if is_instance_valid(button):
		button.pressed.emit()
		await process_frame
		var scene: Node3D = game.valley
		_check(game.screen == "valley" and game.valley_demo and is_instance_valid(scene), "Existing Main opens a separate local exercise")
		if is_instance_valid(scene):
			var profiles := {}
			for row: Dictionary in scene.formation_overview_states().values():
				profiles[row.motion_profile] = true
			_check(profiles.size() == 8 and profiles.has("slinger") and profiles.has("cavalry"), "Normal menu retains all eight roster roles")
			_check(scene.tactical_overview and scene.formation_rig_nodes().is_empty() and scene.far_index.is_empty(), "Menu route never materializes a cast")
			_check(scene.hud.heading.text.contains("Formationsübersicht"), "User-facing mode label is unambiguous")
			scene.hud.requested.emit("leave", "")
			await process_frame
			_check(game.screen == "menu" and not is_instance_valid(game.valley), "Return to the normal menu")
			_check(JSON.stringify(game.model.data) == state, "Opening and leaving the local simulation does not alter campaign data")
	game.free()
	await process_frame
	print("FORMATION_OVERVIEW_MAIN ", checks - failures.size(), "/", checks)
	quit(0 if failures.is_empty() else 1)
