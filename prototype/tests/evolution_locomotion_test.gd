extends SceneTree
## Measured regressions: continuous ankle velocity, real model anatomy and
## moving gait crossfades. A numerical pass is not visual/device acceptance.
const Person := preload("res://scripts/visuals/village_person.gd")
const Motion := preload("res://scripts/visuals/character_motion.gd")
var failures: Array[String] = []
var checks := 0
var records: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _actor(role: String, years: int) -> Person:
	var actor := Person.new()
	root.add_child(actor)
	actor.position.y = 0.9
	# The captured gait drives the arena Marcus rig (Spine, Foot_R). The village
	# friend moves with his own Meshy clips and is measured by the Meshy tests.
	actor.arena_marcus = role == "companion"
	actor.configure(role, "italia", years)
	actor.set_process(false)
	actor.set_physics_process(false)
	actor.set_ambient_gaze(false)
	actor._check_lod = 10000.0
	return actor


func _foot(actor: Person, phase: float, action: String, pace: float) -> Vector3:
	actor._motion.locomotion(action, phase, pace)
	var rig: Skeleton3D = actor._motion.skeleton
	return rig.get_bone_global_pose(rig.find_bone("Foot_R")).origin


func _ankle_velocity(actor: Person, action: String) -> void:
	var pace := 1.45 if action == "march" else 3.8
	var stance := 0.53 if action == "march" else 0.32
	var epsilon := 0.0001
	var maximum_jump := 0.0
	for boundary: float in [stance, 1.0]:
		var first := _foot(actor, boundary - epsilon, action, pace)
		var middle := _foot(actor, boundary, action, pace)
		var last := _foot(actor, boundary + epsilon, action, pace)
		var before := (middle - first) / epsilon
		var after := (last - middle) / epsilon
		maximum_jump = maxf(maximum_jump, absf(before.z - after.z))
	_check(maximum_jump < 0.025, "%s %s ankle does not brake to zero at toe-off or heel strike: %.6f m/cycle" % [actor.role, action, maximum_jump])
	var stride := actor._motion.gait_stride(action, pace)
	var ratio := stride / actor._motion._leg_length
	var expected := 1.9527883091706701 if action == "march" else 3.401133024646112
	_check(absf(ratio - expected) < 0.00001, "Source cycle distance is adapted to the target leg length")
	var maximum_length_error := 0.0
	var torso_variation := 0.0
	var previous := Quaternion.IDENTITY
	var rig: Skeleton3D = actor._motion.skeleton
	for sample in 61:
		actor._motion.locomotion(action, float(sample) / 60.0, pace)
		for bone in rig.get_bone_count():
			var parent := rig.get_bone_parent(bone)
			if parent < 0:
				continue
			var length := rig.get_bone_global_pose(bone).origin.distance_to(rig.get_bone_global_pose(parent).origin)
			maximum_length_error = maxf(maximum_length_error, absf(length - rig.get_bone_rest(bone).origin.length()))
		var rotation := rig.get_bone_pose_rotation(rig.find_bone("Spine"))
		if sample > 0:
			torso_variation += previous.angle_to(rotation)
		previous = rotation
	_check(maximum_length_error < 0.0001, "Captured gait preserves every actual target bone length")
	_check(torso_variation > 0.08, "The sampled human torso is animated throughout the gait")
	records.append({"model": actor.active_model_path, "age": actor.age, "action": action,
		"stride_model_m": stride, "leg_model_m": actor._motion._leg_length,
		"ankle_velocity_seam_m_per_cycle": maximum_jump, "max_segment_error_m": maximum_length_error,
		"torso_rotation_travel_radians": torso_variation})


func _crossfade() -> void:
	for original: bool in [false, true]:
		var actor := _actor("player", 12)
		var reference := _actor("player", 12)
		if original:
			_check(actor.configure_meshy_youth(true, "civil") and reference.configure_meshy_youth(true, "civil"), "Actual civil youth is installed for moving crossfade")
		actor.drive(1.45)
		actor._play("march", 0.67, 0.0)
		actor.drive(3.6)
		reference.drive(3.6)
		actor._play("run", 0.67, 0.20)
		reference._play("run", 0.67, 0.0)
		var rig: Skeleton3D = actor._motion.skeleton
		var reference_rig: Skeleton3D = reference._motion.skeleton
		var joints := ["Spine", "Arm_L", "Arm_R"]
		var before: Array[Quaternion] = []
		var target_before: Array[Quaternion] = []
		for joint: String in joints:
			before.append(rig.get_bone_pose_rotation(rig.find_bone(joint)))
			target_before.append(reference_rig.get_bone_pose_rotation(reference_rig.find_bone(joint)))
		var step := 0.001
		for figure: Person in [actor, reference]:
			figure._motion.advance(step)
			figure.phase += step * figure.speed / figure.locomotion_stride("run")
			figure.animator.seek(figure.phase * figure.animator.current_animation_length, true)
			figure.animator.advance(0.0)
			figure._apply_motion()
		var actual_travel := 0.0
		var target_travel := 0.0
		for index in joints.size():
			actual_travel += before[index].angle_to(rig.get_bone_pose_rotation(rig.find_bone(joints[index])))
			target_travel += target_before[index].angle_to(reference_rig.get_bone_pose_rotation(reference_rig.find_bone(joints[index])))
		_check(target_travel > 0.0001, "Crossfade observes an actually moving destination")
		var ratio := actual_travel / maxf(target_travel, 0.00001)
		_check(ratio > 0.60 and ratio < 1.40, "Transition preserves ongoing arm/torso velocity instead of freezing: %.5f" % ratio)
		records.append({"model": actor.active_model_path, "transition_initial_velocity_ratio": ratio})
		actor.free()
		reference.free()


func _run() -> void:
	_check(not Motion._gait_profile("march").is_empty() and not Motion._gait_profile("run").is_empty(), "Both captured gait profiles are available to runtime")
	for years in [12, 24]:
		var actor := _actor("companion", years)
		_check(Person.MarcusModel.owns(actor.active_model_path), "Companion test uses the real Marcus rig")
		for action: String in ["march", "run"]:
			_ankle_velocity(actor, action)
		actor.drive(1.45)
		actor._process(0.01)
		actor.rotation.y += 0.01
		actor.drive(1.45)
		actor._process(0.01)
		_check(absf(actor._turn_rate - 1.0) < 0.001, "NPC presentation observes completed collision-body yaw without writing it")
		actor.free()
	_crossfade()
	await preload("res://tests/character_head_focus_checks.gd").run(self, _check)
	print("EVOLUTION_LOCOMOTION_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "measurements": records,
		"visual_quality_approved": false, "android_device_test": false}))
	quit(0 if failures.is_empty() else 1)
