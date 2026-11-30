extends SceneTree
## Compare the final support solve to the actual imported source every frame.
## The original arms/torso/foot roll must remain authored and kicks must lift.
const Person := preload("res://scripts/visuals/village_person.gd")
const SkinMeasurement := preload("res://tests/motion_skin_measurement.gd")
const ACTIONS := ["jab_left", "jab_right", "hook_left", "hook_right", "uppercut_left", "uppercut_right", "front_kick", "side_kick"]
const UPPER := ["Pelvis", "Spine", "Chest", "Neck", "Head", "Clavicle_L", "Clavicle_R", "Arm_L", "Arm_R", "Forearm_L", "Forearm_R", "Hand_L", "Hand_R"]
var failures: Array[String] = []
var records: Array[Dictionary] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _poses(rig: Skeleton3D) -> Array[Transform3D]:
	rig.force_update_all_bone_transforms()
	var result: Array[Transform3D] = []
	for bone in rig.get_bone_count():
		result.append(rig.get_bone_global_pose(bone))
	return result


func _run_clip(actor: Person, action: String, level: int, skin: RefCounted) -> void:
	actor.cancel_action()
	actor.sample_pose("idle", 0.0)
	actor.sample_combat(action, 0.0)
	# Isolate support from the separately tested entry crossfade; all following
	# samples still use the real public sample_combat route and source clip.
	actor._motion.advance(0.20)
	var rig: Skeleton3D = actor._motion.skeleton
	var count := ceili(actor.animator.get_animation(action).length * 60.0)
	var max_slip := 0.0
	var max_segment_error := 0.0
	var max_upper_change := 0.0
	var max_apex_error := 0.0
	var max_pelvis_drop := 0.0
	var max_pelvis_shift := 0.0
	var max_solver_error := 0.0
	var maximum_lift := 0.0
	var raw_skin_violations := 0
	var solved_skin_violations := 0
	var sole_penetration := 0.0
	var anchors: Dictionary = actor._authored_combat_anchors.duplicate()
	for frame in count + 1:
		var phase := float(frame) / float(count)
		actor.sample_combat(action, phase)
		var solved := _poses(rig)
		var solved_upper := {}
		for joint: String in UPPER:
			var index := rig.find_bone(joint)
			if index >= 0:
				solved_upper[joint] = rig.get_bone_pose_rotation(index)
		var evidence: Dictionary = actor._motion.authored_support_report
		max_pelvis_drop = maxf(max_pelvis_drop, float(evidence.pelvis_lowering_m))
		max_pelvis_shift = maxf(max_pelvis_shift, float(evidence.pelvis_support_shift_m))
		max_solver_error = maxf(max_solver_error, float(evidence.max_target_error_m))
		for bone in rig.get_bone_count():
			var parent := rig.get_bone_parent(bone)
			if parent >= 0:
				max_segment_error = maxf(max_segment_error, absf(solved[bone].origin.distance_to(solved[parent].origin) - rig.get_bone_rest(bone).origin.length()))
		for side: String in ["L", "R"]:
			var foot := rig.global_transform * solved[rig.find_bone("Foot_" + side)].origin
			var anchor: Vector3 = anchors[side]
			if float(evidence.support_weights[side]) >= 0.99999:
				max_slip = maxf(max_slip, Vector2(foot.x - anchor.x, foot.z - anchor.z).length())
		var sample_skin := level == 0 and frame in [0, floori(count / 4.0), floori(count / 2.0), floori(count * 3.0 / 4.0), count]
		if sample_skin:
			var observed: Dictionary = skin.sample()
			solved_skin_violations = maxi(solved_skin_violations, int(observed.skin_edge_violations))
			sole_penetration = maxf(sole_penetration, float(observed.max_sole_penetration_m))
		# Directly resample the immutable source on the same real rig.
		actor.animator.seek(phase * actor.animator.current_animation_length, true)
		actor.animator.advance(0.0)
		var raw := _poses(rig)
		for joint: String in solved_upper:
			var first: Quaternion = solved_upper[joint]
			var second := rig.get_bone_pose_rotation(rig.find_bone(joint))
			var component_error := maxf(maxf(absf(first.x - second.x), absf(first.y - second.y)), maxf(absf(first.z - second.z), absf(first.w - second.w)))
			max_upper_change = maxf(max_upper_change, component_error)
		if sample_skin:
			var observed: Dictionary = skin.sample()
			raw_skin_violations = maxi(raw_skin_violations, int(observed.skin_edge_violations))
		if action.ends_with("kick"):
			var index := rig.find_bone("Foot_R")
			var foot := rig.global_transform * raw[index].origin
			var lift := foot.y - Vector3(anchors.R).y
			maximum_lift = maxf(maximum_lift, lift)
			if lift >= 0.20:
				var pelvis := rig.find_bone("Pelvis")
				var posed_leg := solved[index].origin - solved[pelvis].origin
				var source_leg := raw[index].origin - raw[pelvis].origin
				max_apex_error = maxf(max_apex_error, posed_leg.distance_to(source_leg))
		# Restore the solved output before the next runtime sample or LOD swap.
		actor._sample_combat_pose(action, phase)
	var label := "%s LOD%d %s" % [actor.youth_outfit, level, action]
	_check(max_slip <= 0.015, label + " retains the unchanged 15 mm planted support gate")
	_check(max_segment_error < 0.0001 and max_solver_error < 0.001, label + " solves actual leg lengths without stretching")
	_check(max_upper_change < 0.000001, label + " leaves every captured upper-body local rotation unchanged")
	if action.ends_with("kick"):
		_check(maximum_lift > 0.30 and max_apex_error < 0.001, label + " retains the original raised striking foot trajectory relative to the supported pelvis")
	if level == 0:
		_check(solved_skin_violations <= raw_skin_violations, label + " does not add severe skin-edge deformation")
	var before := _poses(rig)
	if level == 0:
		# Each LOD has its own offline skin-ground calibration. Compare the
		# actual rendered sole height, not unlike ankle-to-sole offsets.
		actor.youth_ground_floor_y = 0.0
		actor._ground_youth()
		var before_sole: float = actor._youth_soles.measure_lowest()
		actor._reload(1)
		actor._ground_youth()
		var after := _poses(actor._motion.skeleton)
		for side: String in ["L", "R"]:
			var index := actor._motion.skeleton.find_bone("Foot_" + side)
			var drift := Vector2(before[index].origin.x - after[index].origin.x, before[index].origin.z - after[index].origin.z).length()
			_check(drift < 0.001, label + " retains horizontal support at compatible LOD change " + side)
		_check(absf(actor._youth_soles.measure_lowest() - before_sole) < 0.001, label + " keeps the actual skinned sole grounded across LOD")
		actor._reload(level)
		actor.youth_ground_floor_y = INF
	actor.cancel_action()
	_check(actor._authored_combat_anchors.is_empty(), label + " clears anchors on interruption")
	records.append({"outfit": actor.youth_outfit, "lod": level, "action": action, "support_slip_m": max_slip,
		"segment_error_m": max_segment_error, "upper_rotation_component_change": max_upper_change,
		"raised_foot_source_error_m": max_apex_error, "maximum_kick_lift_m": maximum_lift,
		"max_pelvis_lowering_m": max_pelvis_drop, "max_pelvis_support_shift_m": max_pelvis_shift, "max_solver_error_m": max_solver_error,
		"raw_skin_edge_violations": raw_skin_violations, "solved_skin_edge_violations": solved_skin_violations,
		"observed_skin_penetration_m": sole_penetration})


func _run() -> void:
	for outfit: String in ["civil", "armoured"]:
		var actor := Person.new()
		root.add_child(actor)
		actor.position.y = 0.9
		actor.configure("player", "italia", 12)
		actor.set_process(false)
		actor.set_physics_process(false)
		actor._check_lod = 10000.0
		_check(actor.configure_meshy_youth(true, outfit), "Actual original outfit installed: " + outfit)
		for level in 4:
			actor._reload(level)
			var skin := SkinMeasurement.new()
			skin.bind(actor.body)
			for action: String in ACTIONS:
				_run_clip(actor, action, level, skin)
				# LOD continuity checks replace the mesh instance; bind its skin.
				skin.bind(actor.body)
		actor.free()
	var result := {"checks": checks, "failures": failures, "measurements": records,
		"visual_quality_approved": false, "android_device_test": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify(result, "  ") + "\n")
	print("YOUTH_AUTHORED_SUPPORT_RESULT ", JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
