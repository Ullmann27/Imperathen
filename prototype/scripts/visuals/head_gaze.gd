extends RefCounted
## A reversible, final skeletal layer. Imported and procedural animation own
## the base pose. Rest-space axes describe the *mesh*, not Blender bone roll.
## The supported character families face +Z in skeleton rest space.
const HEAD_YAW := deg_to_rad(60.0)
const HEAD_PITCH := deg_to_rad(25.0)
const EYE_YAW := deg_to_rad(14.0)
const EYE_PITCH := deg_to_rad(8.0)
var skeleton: Skeleton3D
var head := -1
var neck := -1
var chest := -1
var _free_time := 0.0
var eyes: Array[int] = []
var _saved: Dictionary = {}
var _written: Dictionary = {}
var _saved_positions: Dictionary = {}
var _written_positions: Dictionary = {}
var _eye_offsets: Dictionary = {}
var _head_angles := Vector2.ZERO
var _eye_angles := Vector2.ZERO
var _initialized := false
var _time := 0.0

func bind(rig: Skeleton3D, preserve_angles: bool = false, mature_offsets: Dictionary = {}) -> void:
	restore()
	skeleton = rig
	head = -1
	neck = -1
	chest = -1
	eyes.clear()
	_eye_offsets.clear()
	_initialized = _initialized and preserve_angles
	if not is_instance_valid(rig):
		_initialized = false
		return
	head = rig.find_bone("Head")
	neck = rig.find_bone("Neck")
	chest = rig.find_bone("Chest")
	if not preserve_angles:
		_free_time = 0.0
	# The authored Marcus pair is independently weighted; the private youth
	# still uses the head-only fallback. Require an actual head hierarchy.
	for names: Array in [["Eye_L", "Eye_R"], ["LeftEye", "RightEye"]]:
		var left := rig.find_bone(names[0])
		var right := rig.find_bone(names[1])
		if left >= 0 and right >= 0 and rig.get_bone_parent(left) == head and rig.get_bone_parent(right) == head:
			eyes.assign([left, right])
			for eye: int in eyes:
				var offset: Vector3 = mature_offsets.get(String(rig.get_bone_name(eye)), Vector3.ZERO)
				_eye_offsets[eye] = rig.get_bone_global_rest(eye).basis.orthonormalized().inverse() * offset
			break

func available() -> bool:
	return is_instance_valid(skeleton) and head >= 0

func restore() -> void:
	# Do not restore over a new externally sampled pose. Restore only our own
	# last write, before the animation/transition pipeline reads the skeleton.
	if is_instance_valid(skeleton) and not _saved.is_empty():
		for index: int in _saved:
			var last: Quaternion = _written[index]
			if absf(skeleton.get_bone_pose_rotation(index).dot(last)) > 0.999999:
				skeleton.set_bone_pose_rotation(index, _saved[index])
		for index: int in _saved_positions:
			var last_position: Vector3 = _written_positions[index]
			if skeleton.get_bone_pose_position(index).is_equal_approx(last_position):
				skeleton.set_bone_pose_position(index, _saved_positions[index])
		skeleton.force_update_all_bone_transforms()
	_saved.clear()
	_written.clear()
	_saved_positions.clear()
	_written_positions.clear()

func suspend() -> void:
	restore()
	_initialized = false

func direction_world(bone: int = -1) -> Vector3:
	if not available():
		return Vector3.ZERO
	var index := head if bone < 0 else bone
	var rest := skeleton.get_bone_global_rest(index).basis.orthonormalized()
	var posed := skeleton.get_bone_global_pose(index).basis.orthonormalized()
	return (skeleton.global_basis * (posed * (rest.inverse() * Vector3.BACK))).normalized()

func eye_center_world(index: int) -> Vector3:
	var offset: Vector3 = _eye_offsets.get(index, Vector3.ZERO)
	return skeleton.to_global(skeleton.get_bone_global_pose(index) * offset)

func anchor_world() -> Vector3:
	if not available():
		return Vector3.INF
	if eyes.size() == 2:
		return (eye_center_world(eyes[0]) + eye_center_world(eyes[1])) * 0.5
	var rest := skeleton.get_bone_global_rest(head)
	var posed := skeleton.get_bone_global_pose(head)
	# Estimate the eye line from the head joint, scaled to the authored rig.
	# No independent eyes are invented on a fused Meshy face.
	var size := clampf(absf(rest.origin.y) / 1.27, 0.7, 1.4)
	var offset := rest.basis.orthonormalized().inverse() * Vector3(0, 0.115 * size, 0.065 * size)
	return skeleton.to_global(posed * offset)

static func angles_for(direction: Vector3, actor_basis: Basis) -> Vector2:
	var local := actor_basis.orthonormalized().inverse() * direction.normalized()
	return Vector2(atan2(-local.x, -local.z), atan2(local.y, Vector2(local.x, local.z).length()))

static func direction_for(angles: Vector2, actor_basis: Basis) -> Vector3:
	return actor_basis.orthonormalized() * Vector3(-sin(angles.x) * cos(angles.y), sin(angles.y), -cos(angles.x) * cos(angles.y))

static func damp(current: Vector2, goal: Vector2, rate: float, delta: float) -> Vector2:
	var weight := 1.0 - exp(-rate * maxf(delta, 0.0))
	return Vector2(lerp_angle(current.x, goal.x, weight), lerpf(current.y, goal.y, weight))

func _aim(index: int, world_direction: Vector3, weight: float = 1.0) -> void:
	var current := skeleton.get_bone_global_pose(index).basis.orthonormalized()
	var rest := skeleton.get_bone_global_rest(index).basis.orthonormalized()
	var current_forward := (current * (rest.inverse() * Vector3.BACK)).normalized()
	var desired := (skeleton.global_basis.inverse() * world_direction).normalized()
	if current_forward.is_zero_approx() or desired.is_zero_approx():
		return
	# Minimal swing retains the animation's twist/roll. Translation, scale,
	# root, spine, limbs, weapon sockets and foot contact are never authored here.
	var correction := Quaternion(current_forward, desired)
	var target := Basis(Quaternion.IDENTITY.slerp(correction, weight)) * current
	var parent := skeleton.get_bone_parent(index)
	if parent >= 0:
		target = skeleton.get_bone_global_pose(parent).basis.orthonormalized().inverse() * target
	var rotation := target.get_rotation_quaternion().normalized()
	var base_rotation := skeleton.get_bone_pose_rotation(index)
	_saved[index] = base_rotation
	_written[index] = rotation
	if _eye_offsets.has(index):
		var offset: Vector3 = _eye_offsets[index]
		if not offset.is_zero_approx():
			var base_position := skeleton.get_bone_pose_position(index)
			# Rotate about the actual age-morphed globe centre; the lid and
			# skull remain untouched. Remove this translation before sampling.
			var corrected := base_position + Basis(base_rotation) * offset - Basis(rotation) * offset
			_saved_positions[index] = base_position
			_written_positions[index] = corrected
			skeleton.set_bone_pose_position(index, corrected)
	skeleton.set_bone_pose_rotation(index, rotation)
	skeleton.force_update_all_bone_transforms()

## Additive chest movement preserves the sampled rotation and never writes
## root, pelvis, legs or pose translations.
func _chest_motion(yaw: float, pitch: float) -> void:
	if chest < 0:
		return
	var parent := skeleton.get_bone_parent(chest)
	var basis := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var old := skeleton.get_bone_pose_rotation(chest)
	var rotation := (Quaternion(basis.inverse() * Vector3.UP, yaw) * Quaternion(basis.inverse() * Vector3.RIGHT, pitch) * old).normalized()
	_saved[chest] = old
	_written[chest] = rotation
	skeleton.set_bone_pose_rotation(chest, rotation)
	skeleton.force_update_all_bone_transforms()


func apply(delta: float, actor_basis: Basis, point: Vector3, action: String, enabled: bool, natural_scan: bool = false, upper_body: bool = false) -> void:
	restore()
	if not available() or not enabled or action not in ["idle", "march", "run", "talk"] or not is_finite(delta) or delta < 0.0:
		_initialized = false
		_free_time = 0.0
		return
	delta = minf(delta, 0.10)
	_time += delta
	if not _initialized:
		# Freshly bound original rigs can have a rest-facing axis opposite to
		# the actor's travel direction. Damping that initial +/-180-degree yaw
		# through the first seconds makes the face visibly sweep sideways.
		# A new, unfocused presentation begins looking along actor forward;
		# live conversation targets are still solved normally below.
		_head_angles = Vector2.ZERO if not point.is_finite() else Vector2(
			clampf(angles_for(point - anchor_world(), actor_basis).x, -HEAD_YAW, HEAD_YAW),
			clampf(angles_for(point - anchor_world(), actor_basis).y, -HEAD_PITCH, HEAD_PITCH))
		_eye_angles = _head_angles
		_initialized = true
	var goal := Vector2(deg_to_rad(1.2) * sin(_time * 0.83), deg_to_rad(0.7) * sin(_time * 1.11))
	var anchor := anchor_world()
	var focused := point.is_finite() and anchor.is_finite() and point.distance_squared_to(anchor) > 0.01
	if focused:
		_free_time = 0.0
		goal = angles_for(point - anchor, actor_basis)
	elif natural_scan and action in ["idle", "talk"]:
		_free_time += delta
		# Brief glances with dwell and smooth return, not a constant rotating head.
		# Preserve immediate neutral after a conversation or combat.
		var scan_time := maxf(0.0,_free_time-1.7)
		var slot := floori(scan_time/3.8)
		var local := fposmod(scan_time,3.8)
		var envelope := smoothstep(0.2,0.9,local)*(1.0-smoothstep(2.0,3.0,local))
		var headings := [17.0,-13.0,24.0,-19.0,10.0,-24.0]
		var limit := 0.55 if action == "march" else 1.0
		goal.x += deg_to_rad(float(headings[slot%headings.size()]))*envelope*limit
		goal.y += deg_to_rad(-3.0 if slot%2 == 0 else 4.0)*envelope*limit
	else:
		_free_time = 0.0
	var yaw_limit := HEAD_YAW if action != "march" else deg_to_rad(40.0)
	var pitch_limit := HEAD_PITCH if action != "march" else deg_to_rad(18.0)
	var head_goal := Vector2(clampf(goal.x, -yaw_limit, yaw_limit), clampf(goal.y, -pitch_limit, pitch_limit))
	_head_angles = damp(_head_angles, head_goal, 5.5 if point.is_finite() else 7.0, delta)
	_eye_angles = damp(_eye_angles, goal, 20.0, delta)
	if upper_body and chest >= 0:
		var chest_yaw := clampf(_head_angles.x*0.10,deg_to_rad(-3.0),deg_to_rad(3.0))
		var breath := deg_to_rad(0.45)*sin(_time*1.85)
		_chest_motion(chest_yaw,breath)
	var desired := direction_for(_head_angles, actor_basis)
	# The youth Neck is a weighted sibling rather than a parent of Head.
	# Use a small shared correction on either topology, then solve Head in
	# the resulting parent space. No reparenting or bind-matrix changes.
	if neck >= 0:
		_aim(neck, desired, 0.18)
	_aim(head, desired)
	if eyes.size() == 2:
		var eye_goal := _head_angles + Vector2(
			clampf(angle_difference(_head_angles.x, _eye_angles.x), -EYE_YAW, EYE_YAW),
			clampf(_eye_angles.y - _head_angles.y, -EYE_PITCH, EYE_PITCH))
		for eye: int in eyes:
			var adjusted := eye_goal
			if point.is_finite():
				var centre := eye_center_world(eye)
				var eye_direction := point - centre
				var midpoint_direction := point - anchor_world()
				if eye_direction.length_squared() > 0.01 and midpoint_direction.length_squared() > 0.01:
					var per_eye := angles_for(eye_direction, actor_basis)
					var midpoint := angles_for(midpoint_direction, actor_basis)
					adjusted.x += clampf(angle_difference(midpoint.x, per_eye.x), -deg_to_rad(4.0), deg_to_rad(4.0))
					adjusted.y += clampf(per_eye.y - midpoint.y, -deg_to_rad(2.0), deg_to_rad(2.0))
			adjusted.x = _head_angles.x + clampf(angle_difference(_head_angles.x, adjusted.x), -EYE_YAW, EYE_YAW)
			adjusted.y = _head_angles.y + clampf(adjusted.y - _head_angles.y, -EYE_PITCH, EYE_PITCH)
			_aim(eye, direction_for(adjusted, actor_basis))
