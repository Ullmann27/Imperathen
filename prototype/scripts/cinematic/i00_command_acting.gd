extends RefCounted
## Additive I-00 performance on an already sampled CharacterCore pose.
## Timings describe the existing dramatized lines, not historical quotations.
## Only upper-body rotations are touched. Audio, feet, root and cast stay owned
## by their existing systems, including when a camera cut frames the listener.


static func sample(caesar: Node3D, beat_id: String, speaker: String, seconds: float) -> void:
	if not is_instance_valid(caesar) or not is_finite(seconds):
		return
	var rig: Skeleton3D = caesar._motion.skeleton
	if rig == null:
		return
	match beat_id:
		"i00_caesar":
			if speaker != "caesar":
				return
			# "Berichte": a measured open right-hand accent, then let it drop.
			var request := _accent(seconds, 0.18, 0.95, 1.16, 2.45)
			var correction := _accent(seconds, 3.40, 4.12, 4.30, 5.20)
			_rotate(rig, "Arm_R", Vector3.RIGHT, -12.0 * request)
			_rotate(rig, "Forearm_R", Vector3.RIGHT, -32.0 * request - 9.0 * correction)
			_rotate(rig, "Head", Vector3.RIGHT, 5.0 * request - 4.0 * correction)
		"i00_labienus":
			if speaker != "labienus":
				return
			# Caesar takes in the reply without speaking over the reverse shot.
			var listen := _accent(seconds, 4.70, 5.73, 6.30, 7.45)
			_rotate(rig, "Head", Vector3.RIGHT, 7.5 * listen)
			_rotate(rig, "Head", Vector3.UP, -5.0 * listen)
		"i00_departure":
			if speaker != "caesar":
				return
			# A wider left-hand release toward the men, not the earlier request.
			var departure := _accent(seconds, 0.12, 0.97, 1.22, 2.65)
			_rotate(rig, "Arm_L", Vector3.BACK, 23.0 * departure)
			_rotate(rig, "Forearm_L", Vector3.RIGHT, -27.0 * departure)
			_rotate(rig, "Head", Vector3.UP, 7.0 * departure)


static func _accent(t: float, start: float, peak: float, release: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(release, end, t))


static func _rotate(rig: Skeleton3D, name: String, axis: Vector3, degrees: float) -> void:
	if is_zero_approx(degrees):
		return
	var index := rig.find_bone(name)
	if index < 0:
		return
	var pose := rig.get_bone_global_pose(index)
	# Rotate around rig-space axes regardless of the native bind bone's roll.
	# Keeping the joint origin preserves the imported arm and forearm lengths.
	pose.basis = Basis(axis, deg_to_rad(degrees)) * pose.basis
	rig.set_bone_global_pose(index, pose)
