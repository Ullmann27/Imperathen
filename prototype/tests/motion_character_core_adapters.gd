extends RefCounted
## Measure the shipped CharacterCore scenes through their existing public API.
## Native poses are read only at skeleton_updated. Missing equipment ownership
## remains an error; a deliberately supplied test marker is not a shipped one.

const SkinMeasurement = preload("res://tests/motion_skin_measurement.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const Gear = preload("res://scripts/domain/gear_market.gd")
const FAMILY := "character_core_adapters"
const MODEL_PATH := "res://assets/characters/frontier_legionary_0.glb"
const CORE_PATH := "res://scripts/character_core/character_core.gd"
const SCENES: Array[String] = [
	"scenes/character_core/equipment_character.tscn",
	"scenes/character_core/imperathen_character.tscn",
	"scenes/character_core/phase1_review.tscn"]
const INPUTS: Array[String] = [CORE_PATH, MODEL_PATH,
	"res://scripts/character_core/locomotion_graph.gd",
	"res://scripts/character_core/foot_placement.gd",
	"res://scripts/character_core/foot_alignment_modifier.gd",
	"res://scripts/character_core/body_pose_modifier.gd",
	"res://scripts/character_core/equipment_component.gd",
	"res://scripts/character_core/armor_piece_resource.gd",
	"res://tests/motion_skin_measurement.gd"]
const DT := 1.0 / 60.0
const SITES := {"outfitter": Vector3(16, 1, 4), "smith": Vector3(10, 1, 4),
	"home": Vector3(-12.05, 1, 10.55), "market": Vector3(-10, 1, 4), "stable": Vector3(16, 1, -8)}


static func binding_errors(scene: Node, actor: CharacterCore, subject: String) -> Array[String]:
	var errors: Array[String] = []
	if subject not in SCENES or scene == null or scene.scene_file_path != "res://" + subject:
		errors.append("Loaded PackedScene differs from the registered subject")
	if actor == null or not actor.is_character_ready():
		errors.append("Original CharacterCore did not bind its physical/native runtime")
		return errors
	if actor.get_script().resource_path != CORE_PATH:
		errors.append("The actor does not use the production CharacterCore script")
	var model := actor.get_node_or_null("RigRoot/OriginalRig") as Node3D
	if model == null or model.scene_file_path != MODEL_PATH:
		errors.append("The scene contains a different original model")
	if not actor.get_animation_tree().active:
		errors.append("The actual production AnimationTree is inactive")
	return errors


static func evidence_errors(definition: Dictionary, measured: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var samples: Array = measured.get("scenario_samples", [])
	var bindings: Dictionary = measured.get("source_bindings", {})
	var total := 0
	var coverage := {}
	for sample: Dictionary in samples:
		var subject := String(sample.get("subject", ""))
		var scenario := String(sample.get("scenario", ""))
		if subject not in definition.resources or scenario not in definition.review_scope:
			errors.append("Unregistered subject/scenario in adapter output")
		var count := int(sample.get("sample_count", 0))
		if count < 2 or int(sample.get("sample_hz", 0)) != 60 or not bool(sample.get("finite", false)):
			errors.append("Missing, shortened or invalid 60 Hz samples: " + subject + "/" + scenario)
		if (sample.get("trace", []) as Array).size() != count:
			errors.append("Sample count differs from actual recorded frames: " + subject + "/" + scenario)
		total += count
		coverage[subject + "/" + scenario] = true
	if total != int(measured.get("sample_count", -1)) or total < 60:
		errors.append("Empty or inconsistent adapter frame total")
	for subject: String in definition.resources:
		var binding: Dictionary = bindings.get(subject, {})
		if binding.get("loaded_scene", "") != "res://" + subject or binding.get("original_model", "") != MODEL_PATH or binding.get("runtime_script", "") != CORE_PATH:
			errors.append("Source binding does not identify the registered scene/model/runtime: " + subject)
		var hashes: Dictionary = binding.get("files_sha256", {})
		for path: String in INPUTS + ["res://" + subject]:
			var digest := FileAccess.get_sha256(path)
			if digest.is_empty() or hashes.get(path, "") != digest:
				errors.append("Source bytes differ or are absent: " + subject + " / " + path)
		for scenario: String in definition.review_scope:
			if not coverage.has(subject + "/" + scenario):
				errors.append("No actual subject/scenario samples: " + subject + "/" + scenario)
	return errors


func _family() -> Dictionary:
	return {"subjects": [], "sample_hz": 60, "sample_count": 0, "scenarios": [],
		"metrics": {}, "scenario_samples": [], "source_bindings": {}, "errors": [],
		"visual_review_accepted": false,
		"fixture_notes": "Exact shipped scenes and original model; CharacterCore public commands with one external 60 Hz physics tick; final native poses at Skeleton3D.skeleton_updated. Root travel and actual collision contacts are measured independently of root-relative command transition poses. Equipment test-marker events are explicitly identified and never certify a production animation hookup."}


func _metrics() -> Dictionary:
	return {"max_root_step_m": 0.0, "max_collision_overlap_m": 0.0,
		"max_support_slip_m": 0.0, "max_transition_position_jump_m": 0.0,
		"max_transition_rotation_jump_deg": 0.0}


func _error(sample: Dictionary, message: String) -> void:
	if message not in sample.errors:
		sample.errors.append(message)


func _maximum(sample: Dictionary, metric: String, value: float, context: Dictionary) -> void:
	if not is_finite(value):
		sample.finite = false
		_error(sample, "Nonfinite measurement: " + metric)
	elif value > float(sample.metrics[metric]):
		sample.metrics[metric] = value
		sample.worst[metric] = context.duplicate(true)


func _box(parent: Node3D, name: String, at: Vector3, size: Vector3, angle: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.position = at
	body.rotation = angle
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


func _fixture(tree: SceneTree, subject: String, segment: String) -> Dictionary:
	var fixture := {"errors": [], "subject": subject, "segment": segment}
	if subject not in SCENES or not ResourceLoader.exists("res://" + subject, "PackedScene"):
		fixture.errors.append("Registered original scene is unavailable: " + subject)
		return fixture
	var packed := load("res://" + subject) as PackedScene
	if packed == null:
		fixture.errors.append("Original scene could not be loaded: " + subject)
		return fixture
	var stage := Node3D.new()
	tree.root.add_child(stage)
	fixture["stage"] = stage
	var scene := packed.instantiate()
	stage.add_child(scene)
	var actor := scene as CharacterCore
	if actor == null:
		actor = scene.get_node_or_null("ImperathenCharacter") as CharacterCore
		# The review's keyboard driver would overwrite every scripted command.
		# Disable that test input owner, not the native graph or foot modifiers.
		scene.set_physics_process(false)
		scene.set_process(false)
	fixture.errors.append_array(binding_errors(scene, actor, subject))
	if not fixture.errors.is_empty():
		return fixture
	actor.set_physics_process(false)
	fixture["actor"] = actor
	fixture["scene"] = scene
	if scene.get_node_or_null("Ground") == null:
		_box(stage, "MeasuredFloor", Vector3(0, -0.1, 0), Vector3(44, 0.2, 44))
	actor.position = Vector3(0, 0.05, 0)
	if segment == "wall":
		fixture["obstacle"] = _box(stage, "MeasuredWall", Vector3(0, 1, -2), Vector3(3, 2, 0.2))
	elif segment == "slope":
		var slope := scene.get_node_or_null("Slope") as StaticBody3D
		if slope == null:
			slope = _box(stage, "MeasuredSlope", Vector3(4, 0.45, -5), Vector3(5, 0.3, 5), Vector3(deg_to_rad(12), 0, 0))
		fixture["obstacle"] = slope
		actor.position = Vector3(4, 0.85, -5)
	elif segment == "step":
		var step := scene.get_node_or_null("Step") as StaticBody3D
		if step == null:
			step = _box(stage, "MeasuredStep", Vector3(-3, 0.09, -4), Vector3(2.2, 0.18, 2.2))
		fixture["obstacle"] = step
		actor.position = Vector3(-3, 0.05, -1.7)
	var skin := SkinMeasurement.new()
	skin.bind(actor.get_node("RigRoot/OriginalRig"))
	fixture["skin"] = skin
	fixture.errors.append_array(skin.errors)
	var hashes := {}
	for path: String in INPUTS + ["res://" + subject]:
		hashes[path] = FileAccess.get_sha256(path)
	fixture["binding"] = {"loaded_scene": scene.scene_file_path, "original_model": MODEL_PATH,
		"runtime_script": actor.get_script().resource_path, "files_sha256": hashes,
		"native_graph": actor.get_animation_tree().active, "bone_count": actor.get_character_skeleton().get_bone_count(),
		"equipment_component_present": actor.get_node_or_null("EquipmentComponent") != null}
	for frame in 90:
		if not await _tick(tree, fixture):
			fixture.errors.append("Native CharacterCore clock failed during settling")
			break
	return fixture


func _snapshot(actor: CharacterCore) -> Dictionary:
	var rig := actor.get_character_skeleton()
	var pose: Array[Transform3D] = []
	var relative := actor.global_transform.affine_inverse() * rig.global_transform
	for bone in rig.get_bone_count():
		pose.append(relative * rig.get_bone_global_pose(bone))
	var props := {}
	var component := actor.get_node_or_null("EquipmentComponent") as EquipmentComponent
	if component != null:
		for slot: String in ["main_hand", "shield"]:
			var attachment := component.get_attachment(slot)
			if attachment != null:
				var prop := attachment.get_node_or_null("Grip/Prop") as Node3D
				if prop != null:
					props[slot] = actor.global_transform.affine_inverse() * prop.global_transform
	return {"root": actor.global_position, "pose": pose, "props": props}


func _tick(tree: SceneTree, fixture: Dictionary, sample: Dictionary = {}, command_boundary: bool = false) -> bool:
	await tree.physics_frame
	var actor: CharacterCore = fixture.actor
	if not actor.advance_external_tick(DT):
		return false
	var rig := actor.get_character_skeleton()
	await rig.skeleton_updated
	if not actor.is_character_ready():
		return false
	var snapshot := _snapshot(actor)
	if not sample.is_empty():
		_observe(fixture, sample, snapshot, command_boundary)
	fixture["snapshot"] = snapshot
	return true


func _observer(fixture: Dictionary) -> Dictionary:
	return {"count": 0, "finite": true, "metrics": _metrics(), "errors": [], "worst": {},
		"previous": fixture.snapshot, "anchors": {}, "contact_samples": {"L": 0, "R": 0},
		"native_contact_samples": {"L": 0, "R": 0}, "trace": [], "command_boundaries": [],
		"wall_contacts": 0, "distance_m": 0.0, "max_planar_speed_m_s": 0.0,
		"max_native_receipt_error_m": 0.0, "max_ground_normal_tilt_deg": 0.0,
		"max_solved_target_error_m": 0.0, "minimum_sole_clearance_m": INF,
		"maximum_root_height_m": -INF, "states": {}}


func _collision_depth(actor: CharacterCore) -> float:
	var shape := actor.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = actor.collision_mask
	query.exclude = [actor.get_rid()]
	var pairs := actor.get_world_3d().direct_space_state.collide_shape(query, 32)
	var depth := 0.0
	for index in range(0, pairs.size() - 1, 2):
		depth = maxf(depth, pairs[index].distance_to(pairs[index + 1]))
	return depth


func _transition(sample: Dictionary, before: Array, after: Array, context: Dictionary) -> void:
	if before.size() != after.size():
		sample.finite = false
		_error(sample, "Native pose size changed during the observation")
		return
	for bone in after.size():
		var a: Transform3D = before[bone]
		var b: Transform3D = after[bone]
		context["bone_index"] = bone
		_maximum(sample, "max_transition_position_jump_m", a.origin.distance_to(b.origin), context)
		_maximum(sample, "max_transition_rotation_jump_deg", rad_to_deg(a.basis.orthonormalized().get_rotation_quaternion().angle_to(b.basis.orthonormalized().get_rotation_quaternion())), context)


func _contacts(fixture: Dictionary, sample: Dictionary) -> void:
	var actor: CharacterCore = fixture.actor
	var skin: RefCounted = fixture.skin
	var measured: Dictionary = skin.sample()
	sample.finite = bool(sample.finite) and bool(measured.finite)
	var rig := actor.get_character_skeleton()
	var receipts: Array[Dictionary] = []
	for side in 2:
		var receipt := actor.get_foot_contact(side)
		receipts.append(receipt)
		if receipt.is_empty():
			sample.finite = false
			_error(sample, "Native foot contact receipt is unavailable")
			continue
		var name := "L" if side == 0 else "R"
		var bone := rig.find_bone("Foot_" + name)
		var actual: Vector3 = rig.global_transform * rig.get_bone_global_pose(bone).origin
		sample.max_native_receipt_error_m = maxf(float(sample.max_native_receipt_error_m), actual.distance_to(receipt.solved_ankle))
		if bool(receipt.grounded) and bool(receipt.locked):
			sample.native_contact_samples[name] += 1
			sample.max_solved_target_error_m = maxf(float(sample.max_solved_target_error_m), actual.distance_to(receipt.target))
			sample.max_ground_normal_tilt_deg = maxf(float(sample.max_ground_normal_tilt_deg), rad_to_deg(Vector3.UP.angle_to(receipt.normal)))
	var anchors := {}
	for surface: Dictionary in skin.surfaces:
		var feet: PackedInt32Array = surface.feet
		var posed: PackedVector3Array = surface.last_posed
		var surface_rig: Skeleton3D = surface.rig
		for vertex in feet.size():
			if feet[vertex] == 0:
				continue
			var side := feet[vertex] - 1
			var receipt: Dictionary = receipts[side]
			if receipt.is_empty() or not bool(receipt.grounded) or not bool(receipt.locked):
				continue
			var point: Vector3 = surface_rig.global_transform * posed[vertex]
			# Query the actual support beneath each skinned foot vertex. A fixed
			# y=0 plane would silently mismeasure the shipped slope and stair.
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.25, point + Vector3.DOWN * 0.6, actor.collision_mask, [actor.get_rid()])
			var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty():
				continue
			var normal: Vector3 = hit.normal
			var clearance := (point - Vector3(hit.position)).dot(normal)
			sample.minimum_sole_clearance_m = minf(float(sample.minimum_sole_clearance_m), clearance)
			# The existing skin observer uses this same 2 cm support band. It is
			# a sample-membership rule, not the stricter 15 mm slip acceptance.
			if clearance > 0.02:
				continue
			var key := (int(surface.ordinal) << 32) | (vertex << 1) | side
			var anchor: Dictionary = sample.anchors.get(key, {"point": point, "normal": normal, "collider": hit.rid})
			if anchor.collider != hit.rid:
				anchor = {"point": point, "normal": normal, "collider": hit.rid}
			anchors[key] = anchor
			var displacement: Vector3 = point - Vector3(anchor.point)
			var tangent := displacement - Vector3(anchor.normal) * displacement.dot(anchor.normal)
			_maximum(sample, "max_support_slip_m", tangent.length(), {"frame": sample.count, "side": side, "surface": surface.surface, "vertex": vertex})
			sample.contact_samples["L" if side == 0 else "R"] += 1
	sample.anchors = anchors


func _observe(fixture: Dictionary, sample: Dictionary, snapshot: Dictionary, command_boundary: bool) -> void:
	var actor: CharacterCore = fixture.actor
	var previous: Dictionary = sample.previous
	var root_step: Vector3 = snapshot.root - previous.root
	var context := {"frame": sample.count, "segment": fixture.segment, "state": actor.get_motion_state()}
	_maximum(sample, "max_root_step_m", root_step.length(), context)
	_maximum(sample, "max_collision_overlap_m", _collision_depth(actor), context)
	sample.distance_m += Vector2(root_step.x, root_step.z).length()
	sample.max_planar_speed_m_s = maxf(float(sample.max_planar_speed_m_s), actor.get_planar_speed())
	sample.maximum_root_height_m = maxf(float(sample.maximum_root_height_m), actor.global_position.y)
	sample.states[str(actor.get_motion_state())] = true
	for pose: Transform3D in snapshot.pose:
		if not pose.is_finite() or pose.basis.determinant() == 0.0:
			sample.finite = false
	for index in actor.get_slide_collision_count():
		var collision := actor.get_slide_collision(index)
		if absf(collision.get_normal().y) < 0.2:
			sample.wall_contacts += 1
	if command_boundary:
		_transition(sample, previous.pose, snapshot.pose, context)
		for slot: String in snapshot.props:
			if previous.props.has(slot):
				_transition(sample, [previous.props[slot]], [snapshot.props[slot]], {"frame": sample.count, "equipment_slot": slot})
		sample.command_boundaries.append({"frame": sample.count, "root_step_m": root_step.length(), "state": actor.get_motion_state()})
	_contacts(fixture, sample)
	sample.trace.append({"frame": sample.count, "root": [actor.global_position.x, actor.global_position.y, actor.global_position.z],
		"speed_m_s": actor.get_planar_speed(), "state": actor.get_motion_state(), "grounded": actor.is_on_floor(),
		"left_locked": bool(actor.get_foot_contact(0).get("locked", false)), "right_locked": bool(actor.get_foot_contact(1).get("locked", false))})
	sample.previous = snapshot
	sample.count += 1


func _run_frames(tree: SceneTree, fixture: Dictionary, sample: Dictionary, count: int, boundary: bool = true) -> void:
	for frame in count:
		if not await _tick(tree, fixture, sample, boundary and frame == 0):
			_error(sample, "Production CharacterCore stopped accepting its physical clock")
			break


func _add(family: Dictionary, subject: String, scenario: String, segment: String, sample: Dictionary) -> void:
	if int(sample.count) == 0:
		family.errors.append(subject + "/" + scenario + ": no actual frames were observed")
		return
	for side: String in ["L", "R"]:
		if int(sample.contact_samples[side]) == 0:
			_error(sample, "No actual locked sole-surface samples for foot " + side)
	if float(sample.max_native_receipt_error_m) > 0.00002:
		_error(sample, "Sampled pose differs from the native modifier receipt")
	var diagnostics: Dictionary = sample.duplicate()
	for key: String in ["previous", "anchors", "trace", "metrics", "errors", "finite", "count", "worst"]:
		diagnostics.erase(key)
	if not is_finite(float(diagnostics.minimum_sole_clearance_m)):
		diagnostics.minimum_sole_clearance_m = null
	family.scenario_samples.append({"subject": subject, "scenario": scenario, "segment": segment,
		"sample_hz": 60, "sample_count": sample.count, "duration_s": float(sample.count) * DT,
		"finite": sample.finite, "metrics": sample.metrics.duplicate(), "errors": sample.errors.duplicate(),
		"worst": sample.worst.duplicate(true), "diagnostics": diagnostics, "trace": sample.trace.duplicate(true)})
	if subject not in family.subjects:
		family.subjects.append(subject)
	if scenario not in family.scenarios:
		family.scenarios.append(scenario)
	family.sample_count += int(sample.count)
	for metric: String in sample.metrics:
		family.metrics[metric] = maxf(float(family.metrics.get(metric, 0.0)), float(sample.metrics[metric]))
	for message: String in sample.errors:
		family.errors.append(subject + "/" + scenario + ": " + message)


func _dispose(fixture: Dictionary) -> void:
	if fixture.has("stage"):
		var stage: Node = fixture.stage
		# Leave the native skeleton signal before freeing its emitter.
		await stage.get_tree().process_frame
		stage.free()


func _travel(tree: SceneTree, subject: String, family: Dictionary) -> void:
	var fixture := await _fixture(tree, subject, "walk_run_stop")
	if not fixture.errors.is_empty():
		family.errors.append_array(fixture.errors)
		await _dispose(fixture)
		return
	family.source_bindings[subject] = fixture.binding
	var actor: CharacterCore = fixture.actor
	var sample := _observer(fixture)
	for gait in [CharacterCore.Gait.WALK, CharacterCore.Gait.RUN, CharacterCore.Gait.IDLE]:
		if gait == CharacterCore.Gait.IDLE:
			actor.stop_motion()
		elif not actor.request_motion(Vector3.FORWARD, 1.0, gait):
			_error(sample, "Production movement command was rejected")
		await _run_frames(tree, fixture, sample, 120)
	if float(sample.distance_m) < 1.0 or not sample.states.has(str(CharacterCore.Gait.WALK)) or not sample.states.has(str(CharacterCore.Gait.RUN)) or actor.get_motion_state() != CharacterCore.Gait.IDLE:
		_error(sample, "The actual walk/run/stop sequence did not complete")
	# Both classifications explicitly refer to the same real command trace.
	_add(family, subject, "world_displacement", "walk_run_stop", sample)
	_add(family, subject, "walk_run_stop", "walk_run_stop", sample)
	await _dispose(fixture)


func _terrain(tree: SceneTree, subject: String, family: Dictionary, segment: String) -> void:
	var fixture := await _fixture(tree, subject, segment)
	if not fixture.errors.is_empty():
		family.errors.append_array(fixture.errors)
		await _dispose(fixture)
		return
	var actor: CharacterCore = fixture.actor
	var sample := _observer(fixture)
	if segment == "slope":
		await _run_frames(tree, fixture, sample, 60)
		actor.request_motion(Vector3.FORWARD, 1.0, CharacterCore.Gait.WALK)
		await _run_frames(tree, fixture, sample, 60)
		if float(sample.max_ground_normal_tilt_deg) < 5.0:
			_error(sample, "No actual nonhorizontal terrain contact was observed")
	else:
		actor.request_motion(Vector3.FORWARD, 1.0, CharacterCore.Gait.WALK)
		await _run_frames(tree, fixture, sample, 240)
		if float(sample.maximum_root_height_m) < 0.15 or actor.position.z > -4.2:
			_error(sample, "The actual 18 cm stair was not traversed")
	_add(family, subject, "terrain_ik", segment, sample)
	await _dispose(fixture)


func _wall(tree: SceneTree, subject: String, family: Dictionary) -> void:
	var fixture := await _fixture(tree, subject, "wall")
	if not fixture.errors.is_empty():
		family.errors.append_array(fixture.errors)
		await _dispose(fixture)
		return
	var actor: CharacterCore = fixture.actor
	var sample := _observer(fixture)
	actor.request_motion(Vector3.FORWARD, 1.0, CharacterCore.Gait.WALK)
	await _run_frames(tree, fixture, sample, 180)
	if int(sample.wall_contacts) == 0 or float(sample.distance_m) < 0.5 or actor.get_planar_speed() > 0.1:
		_error(sample, "Actual wall approach, collision and blocked stop were not all observed")
	_add(family, subject, "collision", "wall", sample)
	await _dispose(fixture)


func _equipment_data() -> Dictionary:
	var model := Model.new()
	model.new_game("italia", true, true)
	model.gear_sites = SITES.duplicate()
	if not bool(model.execute("gear_enable").get("ok", false)):
		return {}
	# The existing Phase 2 test's explicit adult fixture, not a campaign grant.
	var data: Dictionary = model.data.duplicate(true)
	data.player.age = 20
	data.player.role = "soldier"
	data.progress.training_complete = true
	data.progress.stage = "trained"
	data.resources.denarii = 400
	data.village.economy.stocks.merchant_denarii = 100
	data.player.position = [16.0, 1.0, 4.0]
	for item: String in ["gladius", "scutum"]:
		if not bool(Gear.apply(data, "gear_buy", {"shop_id": "outfitter", "item_id": item, "quality": 2}, SITES).get("ok", false)):
			return {}
	for uid in [1, 2]:
		if not bool(Gear.apply(data, "gear_equip", {"uid": uid}, SITES).get("ok", false)):
			return {}
	return data if Gear.validate(data).is_empty() else {}


func _equipment(tree: SceneTree, subject: String, family: Dictionary) -> void:
	var fixture := await _fixture(tree, subject, "equipment_component_fixture")
	if not fixture.errors.is_empty():
		family.errors.append_array(fixture.errors)
		await _dispose(fixture)
		return
	var actor: CharacterCore = fixture.actor
	var component := actor.get_node_or_null("EquipmentComponent") as EquipmentComponent
	if component == null:
		family.errors.append(subject + "/equipment_transition: the shipped scene has no EquipmentComponent; no substitute was attached")
		await _dispose(fixture)
		return
	var data := _equipment_data()
	if data.is_empty() or not component.sync_from_world(data):
		family.errors.append(subject + "/equipment_transition: actual catalog equipment could not be materialized")
		await _dispose(fixture)
		return
	for frame in 15:
		await _tick(tree, fixture)
	var sample := _observer(fixture)
	sample["production_animation_hookup_verified"] = false
	sample["explicit_fixture_marker_events"] = []
	sample["equipment_sources"] = {}
	for slot: String in ["main_hand", "shield"]:
		var attachment := component.get_attachment(slot)
		if attachment == null:
			_error(sample, "Actual owned equipment attachment missing: " + slot)
		else:
			var path := String(attachment.get_meta("model_path", ""))
			sample.equipment_sources[slot] = {"path": path, "sha256": FileAccess.get_sha256(path)}
	# The production component explicitly declares that this rig has no certified
	# draw/dress animation. A known block clip exercises its layer API only.
	_error(sample, "No production draw/stow animation-marker owner is bound; the following explicit component fixture is not production equipment-transition acceptance")
	actor.request_motion(Vector3.FORWARD, 1.0, CharacterCore.Gait.WALK)
	if not component.request_socket_switch("main_hand", "hip_right", &"block", 3.0):
		_error(sample, "Existing component rejected its explicit upper-layer fixture")
	for frame in 120:
		var boundary := frame == 0
		if frame == 30:
			var committed := component.commit_socket_switch()
			sample.explicit_fixture_marker_events.append({"frame": frame, "method": "commit_socket_switch", "committed": committed, "origin": "test fixture; no authored marker claimed"})
			if not committed:
				_error(sample, "Explicit component socket commit failed")
			boundary = true
		if frame == 60:
			component.finish_socket_switch()
			boundary = true
		if not await _tick(tree, fixture, sample, boundary):
			_error(sample, "Native runtime was lost during equipment observation")
			break
	if component.get_place("main_hand") != "hip_right":
		_error(sample, "Actual equipment did not reach its requested socket")
	_add(family, subject, "equipment_transition", "explicit_component_fixture_without_production_marker", sample)
	await _dispose(fixture)


func measure(tree: SceneTree, contract: Dictionary, only_subject: String = "") -> Dictionary:
	var result := {}
	for original: Dictionary in contract.get("families", []):
		if original.get("id", "") != FAMILY or original.get("status", "") != "active":
			continue
		var definition: Dictionary = original.duplicate(true)
		if not only_subject.is_empty():
			if only_subject not in definition.resources:
				continue
			definition.resources = [only_subject]
		var family := _family()
		result[FAMILY] = family
		for subject: String in definition.resources:
			await _travel(tree, subject, family)
			await _wall(tree, subject, family)
			await _terrain(tree, subject, family, "slope")
			await _terrain(tree, subject, family, "step")
			await _equipment(tree, subject, family)
			print("MOTION_CHARACTER_CORE_ADAPTER ", subject, " samples=", family.sample_count, " errors=", family.errors.size())
		family.errors.append_array(evidence_errors(definition, family))
	return result
