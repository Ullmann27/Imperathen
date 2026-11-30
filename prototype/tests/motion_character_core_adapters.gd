extends RefCounted
## Measure the shipped CharacterCore scenes through their existing public API.
## Native poses are read only at skeleton_updated. Missing equipment ownership
## remains an error; a deliberately supplied test marker is not a shipped one.

const SkinMeasurement = preload("res://tests/motion_skin_measurement.gd")
const CoreObserver = preload("res://tests/motion_core_observer.gd")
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
	"res://scenes/character_core/imperathen_character.tscn",
	"res://scripts/character_core/phase1_review.gd",
	"res://scripts/character_core/locomotion_graph.gd",
	"res://scripts/character_core/foot_placement.gd",
	"res://scripts/character_core/foot_alignment_modifier.gd",
	"res://scripts/character_core/body_pose_modifier.gd",
	"res://scripts/character_core/equipment_component.gd",
	"res://scripts/character_core/armor_piece_resource.gd",
	"res://tests/motion_skin_measurement.gd",
	"res://tests/motion_core_observer.gd"]
const DT := 1.0 / 60.0
## Recorder completeness, not relaxed product acceptance: a single contact
## probe cannot stand in for a stance. Require 0.1 s on each actual sole and
## report native locking separately from independently observed surface contact.
const MIN_CONTACT_FRAMES := 6
const SCENARIO_FRAMES := {
	"world_displacement": {"walk_run_stop": 360},
	"walk_run_stop": {"walk_run_stop": 360},
	"collision": {"wall": 180},
	"terrain_ik": {"slope": 120, "step": 240},
	"equipment_transition": {"explicit_component_fixture_without_production_marker": 120}}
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
		var segment := String(sample.get("segment", ""))
		var key := subject + "/" + scenario + "/" + segment
		if subject not in definition.resources or scenario not in definition.review_scope:
			errors.append("Unregistered subject/scenario in adapter output")
		var count := int(sample.get("sample_count", 0))
		var expected: int = SCENARIO_FRAMES.get(scenario, {}).get(segment, 0)
		if expected == 0 or count != expected:
			errors.append("The complete prescribed scenario was not sampled: " + key)
		if count < 2 or sample.get("sample_hz", 0) != 60 or sample.get("finite", false) != true:
			errors.append("Missing, shortened or invalid 60 Hz samples: " + subject + "/" + scenario)
		var trace: Array = sample.get("trace", [])
		if trace.size() != count:
			errors.append("Sample count differs from actual recorded frames: " + subject + "/" + scenario)
		if not is_equal_approx(float(sample.get("duration_s", -1.0)), float(count) * DT):
			errors.append("Observed scenario duration differs from its recorded 60 Hz frames: " + key)
		var support_slip := float(sample.get("metrics", {}).get("max_support_slip_m", -1.0))
		var geometric_slip := float(sample.get("diagnostics", {}).get("geometric_max_support_slip_m", -1.0))
		if not is_finite(support_slip) or not is_finite(geometric_slip) or support_slip < 0.0 or geometric_slip < 0.0 or not is_equal_approx(support_slip, geometric_slip):
			errors.append("Support-slip metric differs from independently measured geometric support: " + key)
		errors.append_array(_trace_contact_errors(trace, sample.get("diagnostics", {}), key))
		total += count
		if coverage.has(key):
			errors.append("Duplicate scenario segment: " + key)
		coverage[key] = true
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
			for segment: String in SCENARIO_FRAMES.get(scenario, {}):
				if not coverage.has(subject + "/" + scenario + "/" + segment):
					errors.append("No actual subject/scenario samples: " + subject + "/" + scenario + "/" + segment)
	return errors


static func _trace_contact_errors(trace: Array, diagnostics: Dictionary, key: String) -> Array[String]:
	var errors: Array[String] = []
	for index in trace.size():
		var frame: Dictionary = trace[index]
		if typeof(frame.get("physics_frame")) != TYPE_INT or int(frame.physics_frame) < 0 or (index > 0 and int(frame.physics_frame) - int(trace[index - 1].get("physics_frame", -1)) != 1):
			errors.append("Trace does not contain consecutive actual physics frames: " + key)
			break
	for side: String in ["L", "R"]:
		var prefix := "left" if side == "L" else "right"
		var contact_frames := 0
		var locked_frames := 0
		var longest := 0
		var longest_locked := 0
		var geometric_frames := 0
		var longest_geometric := 0
		var streak := 0
		var locked_streak := 0
		var geometric_streak := 0
		for index in trace.size():
			var frame: Dictionary = trace[index]
			if frame.get("frame", -1) != index or typeof(frame.get(prefix + "_near_ground")) != TYPE_BOOL or typeof(frame.get(prefix + "_locked_contact")) != TYPE_BOOL or typeof(frame.get(prefix + "_geometric_support")) != TYPE_BOOL:
				errors.append("Missing or malformed independent contact trace: " + key)
				break
			var contact: bool = frame[prefix + "_near_ground"]
			var locked: bool = frame[prefix + "_locked_contact"]
			var geometric: bool = frame[prefix + "_geometric_support"]
			if locked and not contact:
				errors.append("A native lock has no actual sole contact in the trace: " + key)
			if geometric and not contact:
				errors.append("Geometric support is absent from the enclosing near-ground band: " + key)
			contact_frames += int(contact)
			locked_frames += int(locked)
			geometric_frames += int(geometric)
			streak = streak + 1 if contact else 0
			locked_streak = locked_streak + 1 if locked else 0
			geometric_streak = geometric_streak + 1 if geometric else 0
			longest = maxi(longest, streak)
			longest_locked = maxi(longest_locked, locked_streak)
			longest_geometric = maxi(longest_geometric, geometric_streak)
		if longest < MIN_CONTACT_FRAMES or longest_locked < MIN_CONTACT_FRAMES or longest_geometric < MIN_CONTACT_FRAMES:
			errors.append("Actual and locked contact-duration coverage is incomplete: " + key + "/" + side)
		for field: String in ["contact_frames", "locked_contact_frames", "longest_contact_frames", "longest_locked_contact_frames", "geometric_contact_frames", "longest_geometric_contact_frames"]:
			var actual: int = {"contact_frames": contact_frames, "locked_contact_frames": locked_frames,
				"longest_contact_frames": longest, "longest_locked_contact_frames": longest_locked,
				"geometric_contact_frames": geometric_frames, "longest_geometric_contact_frames": longest_geometric}[field]
			if diagnostics.get(field, {}).get(side, -1) != actual:
				errors.append("Contact-duration summary differs from the independent frame trace: " + key + "/" + field + "/" + side)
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
		"equipment_component_present": actor.get_node_or_null("EquipmentComponent") != null,
		"equipment_scene_scope": "phase2a_derived_equipment_scene" if subject == "scenes/character_core/equipment_character.tscn" else "phase1_locomotion_base_or_review"}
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
	return {"root": actor.global_position, "pose": pose, "props": props,
		"physics_frame": Engine.get_physics_frames()}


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
	if fixture.has("snapshot"):
		fixture["earlier_snapshot"] = fixture.snapshot
	fixture["snapshot"] = snapshot
	return true


func _observer(fixture: Dictionary) -> Dictionary:
	return {"count": 0, "finite": true, "metrics": _metrics(), "errors": [], "worst": {},
		"earlier": fixture.get("earlier_snapshot", {}), "previous": fixture.snapshot,
		"transition_evidence": [], "anchors": {}, "contact_samples": {"L": 0, "R": 0},
		"locked_anchors": {}, "locked_contact_samples": {"L": 0, "R": 0},
		"unlocked_contact_samples": {"L": 0, "R": 0}, "locked_max_support_slip_m": 0.0,
		"contact_frames": {"L": 0, "R": 0}, "locked_contact_frames": {"L": 0, "R": 0},
		"longest_contact_frames": {"L": 0, "R": 0}, "longest_locked_contact_frames": {"L": 0, "R": 0},
		"contact_streak": {"L": 0, "R": 0}, "locked_contact_streak": {"L": 0, "R": 0},
		"frame_contacts": {"L": false, "R": false}, "frame_locked_contacts": {"L": false, "R": false},
		"geometric_anchors": {}, "geometric_contact_samples": {"L": 0, "R": 0},
		"geometric_contact_frames": {"L": 0, "R": 0}, "longest_geometric_contact_frames": {"L": 0, "R": 0},
		"geometric_contact_streak": {"L": 0, "R": 0}, "frame_geometric_contacts": {"L": false, "R": false},
		"geometric_max_support_slip_m": 0.0, "geometric_contact_tolerance_m": float(fixture.actor.safe_margin),
		"near_ground_max_drift_m": 0.0, "near_ground_worst": {},
		"native_contact_samples": {"L": 0, "R": 0}, "trace": [], "command_boundaries": [],
		"wall_contacts": 0, "distance_m": 0.0, "max_planar_speed_m_s": 0.0,
		"max_native_receipt_error_m": 0.0, "max_ground_normal_tilt_deg": 0.0,
		"max_solved_target_error_m": 0.0, "minimum_sole_clearance_m": INF,
		"minimum_sole_clearance_context": {},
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


func _transition(sample: Dictionary, earlier: Array[Transform3D], before: Array[Transform3D],
		after: Array[Transform3D], frames: Array[int], context: Dictionary) -> void:
	var evidence := CoreObserver.transition_sample(earlier, before, after, frames, Engine.physics_ticks_per_second)
	sample.transition_evidence.append({"context": context.duplicate(true), "measurement": evidence})
	if not bool(evidence.valid):
		sample.finite = false
		for message: String in evidence.errors:
			_error(sample, message)
		return
	for metric: String in evidence.metrics:
		_maximum(sample, metric, float(evidence.metrics[metric]), context)


static func _vector_record(point: Vector3) -> Variant:
	return [point.x, point.y, point.z] if point.is_finite() else null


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
	var locked_anchors := {}
	var geometric_anchors := {}
	var frame_contacts := {"L": false, "R": false}
	var frame_locked := {"L": false, "R": false}
	var frame_geometric := {"L": false, "R": false}
	for surface: Dictionary in skin.surfaces:
		var feet: PackedInt32Array = surface.feet
		var posed: PackedVector3Array = surface.last_posed
		var surface_rig: Skeleton3D = surface.rig
		for vertex in feet.size():
			if feet[vertex] == 0:
				continue
			var side := feet[vertex] - 1
			var receipt: Dictionary = receipts[side]
			var native_locked := not receipt.is_empty() and bool(receipt.grounded) and bool(receipt.locked)
			var name := "L" if side == 0 else "R"
			var point: Vector3 = surface_rig.global_transform * posed[vertex]
			# Query the actual support beneath each skinned foot vertex. A fixed
			# y=0 plane would silently mismeasure the shipped slope and stair.
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.25, point + Vector3.DOWN * 0.6, actor.collision_mask, [actor.get_rid()])
			var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty():
				continue
			var normal: Vector3 = hit.normal
			var clearance := (point - Vector3(hit.position)).dot(normal)
			if clearance < float(sample.minimum_sole_clearance_m):
				sample.minimum_sole_clearance_m = clearance
				var support_body := hit.get("collider") as Node
				sample.minimum_sole_clearance_context = {
					"frame": int(sample.count), "physics_frame": Engine.get_physics_frames(),
					"side": name, "surface": surface.surface, "vertex": vertex,
					"clearance_m": clearance, "world_point": _vector_record(point),
					"surface_point": _vector_record(hit.position), "surface_normal": _vector_record(normal),
					"surface_node": String(support_body.get_path()) if support_body != null else "unavailable",
					"ray_from": _vector_record(point + Vector3.UP * 0.25),
					"ray_to": _vector_record(point + Vector3.DOWN * 0.6),
					"body_position": _vector_record(actor.global_position), "body_velocity": _vector_record(actor.velocity),
					"native_grounded": bool(receipt.get("grounded", false)), "native_locked": bool(receipt.get("locked", false)),
					"native_animated_ankle": _vector_record(receipt.get("animated_ankle", Vector3.INF)),
					"native_target": _vector_record(receipt.get("target", Vector3.INF)),
					"native_solved_ankle": _vector_record(receipt.get("solved_ankle", Vector3.INF)),
					"native_surface_point": _vector_record(receipt.get("surface_point", Vector3.INF))}
			# Preserve the existing 2 cm near-ground band as diagnostics. A
			# swinging foot can enter this band without actually being supported.
			if clearance > 0.02:
				continue
			var key := (int(surface.ordinal) << 32) | (vertex << 1) | side
			var anchor: Dictionary = sample.anchors.get(key, {"point": point, "normal": normal, "collider": hit.rid})
			if anchor.collider != hit.rid:
				anchor = {"point": point, "normal": normal, "collider": hit.rid}
			anchors[key] = anchor
			var displacement: Vector3 = point - Vector3(anchor.point)
			var tangent := displacement - Vector3(anchor.normal) * displacement.dot(anchor.normal)
			if tangent.length() > float(sample.near_ground_max_drift_m):
				sample.near_ground_max_drift_m = tangent.length()
				sample.near_ground_worst = {"frame": sample.count, "side": side, "surface": surface.surface, "vertex": vertex}
			# Physical near-ground observations are independent of the solver's
			# claim. The actual geometric support subset below drives the gate.
			sample.contact_samples[name] += 1
			frame_contacts[name] = true
			# Distinguish proximity from geometric support. The positive epsilon
			# is the existing body collision safe_margin, never a new slip limit.
			# This is geometry, not a measurement of contact forces.
			if clearance <= actor.safe_margin:
				sample.geometric_contact_samples[name] += 1
				frame_geometric[name] = true
				var support_anchor: Dictionary = sample.geometric_anchors.get(key, {"point": point, "normal": normal, "collider": hit.rid, "frame": int(sample.count)})
				if support_anchor.collider != hit.rid:
					support_anchor = {"point": point, "normal": normal, "collider": hit.rid, "frame": int(sample.count)}
				geometric_anchors[key] = support_anchor
				var support_offset: Vector3 = point - Vector3(support_anchor.point)
				var support_tangent := support_offset - Vector3(support_anchor.normal) * support_offset.dot(support_anchor.normal)
				sample.geometric_max_support_slip_m = maxf(float(sample.geometric_max_support_slip_m), support_tangent.length())
				var slip := support_tangent.length()
				if not is_finite(slip) or slip > float(sample.metrics.max_support_slip_m):
					var anchored: Vector3 = support_anchor.point
					_maximum(sample, "max_support_slip_m", slip,
						{"frame": sample.count, "anchor_frame": support_anchor.frame,
						"side": side, "surface": surface.surface, "vertex": vertex,
						"contact_scope": "independent geometric support", "tolerance_m": actor.safe_margin,
						"clearance_m": clearance, "native_locked": native_locked,
						"world_point": [point.x, point.y, point.z],
						"world_anchor": [anchored.x, anchored.y, anchored.z],
						"surface_normal": [normal.x, normal.y, normal.z]})
			if native_locked:
				sample.locked_contact_samples[name] += 1
				frame_locked[name] = true
				var locked_anchor: Dictionary = sample.locked_anchors.get(key, {"point": point, "normal": normal, "collider": hit.rid})
				if locked_anchor.collider != hit.rid:
					locked_anchor = {"point": point, "normal": normal, "collider": hit.rid}
				locked_anchors[key] = locked_anchor
				var locked_offset: Vector3 = point - Vector3(locked_anchor.point)
				var locked_tangent := locked_offset - Vector3(locked_anchor.normal) * locked_offset.dot(locked_anchor.normal)
				sample.locked_max_support_slip_m = maxf(float(sample.locked_max_support_slip_m), locked_tangent.length())
			else:
				sample.unlocked_contact_samples[name] += 1
	sample.anchors = anchors
	sample.locked_anchors = locked_anchors
	sample.geometric_anchors = geometric_anchors
	sample.frame_contacts = frame_contacts
	sample.frame_locked_contacts = frame_locked
	sample.frame_geometric_contacts = frame_geometric
	for side: String in ["L", "R"]:
		sample.contact_frames[side] += int(frame_contacts[side])
		sample.locked_contact_frames[side] += int(frame_locked[side])
		sample.geometric_contact_frames[side] += int(frame_geometric[side])
		sample.contact_streak[side] = int(sample.contact_streak[side]) + 1 if frame_contacts[side] else 0
		sample.locked_contact_streak[side] = int(sample.locked_contact_streak[side]) + 1 if frame_locked[side] else 0
		sample.geometric_contact_streak[side] = int(sample.geometric_contact_streak[side]) + 1 if frame_geometric[side] else 0
		sample.longest_contact_frames[side] = maxi(int(sample.longest_contact_frames[side]), int(sample.contact_streak[side]))
		sample.longest_locked_contact_frames[side] = maxi(int(sample.longest_locked_contact_frames[side]), int(sample.locked_contact_streak[side]))
		sample.longest_geometric_contact_frames[side] = maxi(int(sample.longest_geometric_contact_frames[side]), int(sample.geometric_contact_streak[side]))


func _observe(fixture: Dictionary, sample: Dictionary, snapshot: Dictionary, command_boundary: bool) -> void:
	var actor: CharacterCore = fixture.actor
	var earlier: Dictionary = sample.earlier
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
		var frames: Array[int] = [int(earlier.get("physics_frame", -1)), int(previous.get("physics_frame", -1)), int(snapshot.physics_frame)]
		var earlier_pose: Array[Transform3D] = []
		earlier_pose.assign(earlier.get("pose", []))
		_transition(sample, earlier_pose, previous.pose, snapshot.pose, frames, context)
		for slot: String in snapshot.props:
			var earlier_prop: Array[Transform3D] = []
			var previous_prop: Array[Transform3D] = []
			var current_prop: Array[Transform3D] = [snapshot.props[slot]]
			if earlier.get("props", {}).has(slot):
				earlier_prop.append(earlier.props[slot])
			if previous.props.has(slot):
				previous_prop.append(previous.props[slot])
			_transition(sample, earlier_prop, previous_prop, current_prop, frames, {"frame": sample.count, "equipment_slot": slot})
		sample.command_boundaries.append({"frame": sample.count, "root_step_m": root_step.length(), "state": actor.get_motion_state()})
	_contacts(fixture, sample)
	sample.trace.append({"frame": sample.count, "physics_frame": snapshot.physics_frame, "root": [actor.global_position.x, actor.global_position.y, actor.global_position.z],
		"speed_m_s": actor.get_planar_speed(), "state": actor.get_motion_state(), "grounded": actor.is_on_floor(),
		"left_locked": bool(actor.get_foot_contact(0).get("locked", false)), "right_locked": bool(actor.get_foot_contact(1).get("locked", false)),
		"left_near_ground": sample.frame_contacts.L, "right_near_ground": sample.frame_contacts.R,
		"left_locked_contact": sample.frame_locked_contacts.L, "right_locked_contact": sample.frame_locked_contacts.R,
		"left_geometric_support": sample.frame_geometric_contacts.L, "right_geometric_support": sample.frame_geometric_contacts.R})
	sample.earlier = previous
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
			_error(sample, "No independently observed sole-surface samples for foot " + side)
		if int(sample.longest_contact_frames[side]) < MIN_CONTACT_FRAMES or int(sample.longest_locked_contact_frames[side]) < MIN_CONTACT_FRAMES or int(sample.longest_geometric_contact_frames[side]) < MIN_CONTACT_FRAMES:
			_error(sample, "Actual and locked contact-duration coverage is incomplete for foot " + side)
	if float(sample.max_native_receipt_error_m) > 0.00002:
		_error(sample, "Sampled pose differs from the native modifier receipt")
	var diagnostics: Dictionary = sample.duplicate()
	for key: String in ["earlier", "previous", "anchors", "locked_anchors", "geometric_anchors", "contact_streak", "locked_contact_streak", "geometric_contact_streak", "frame_contacts", "frame_locked_contacts", "frame_geometric_contacts", "trace", "metrics", "errors", "finite", "count", "worst"]:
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
		await _run_frames(tree, fixture, sample, 60, false)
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
		family.errors.append(subject + "/equipment_transition: registered family requires this observation, but the Phase 1 base/review has no EquipmentComponent; owner/scope mapping remains unresolved and no substitute was attached")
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
