extends RefCounted
## Observe final real core poses and skin after its own native modifier tick.
## No rig, animation, physics or contact value is altered by this recorder.
const HUMAN_JOINTS := ["Pelvis","Spine","Head","Arm_L","Forearm_L","Hand_L","Arm_R","Forearm_R","Hand_R","Thigh_L","Shin_L","Foot_L","Thigh_R","Shin_R","Foot_R"]
const LoopMeasurement = preload("res://tests/motion_core_loops.gd")
var metrics := {"max_segment_error_m":0.0,"max_linear_speed_m_s":0.0,"max_angular_speed_deg_s":0.0,
	"max_loop_seam_m":0.0,"max_loop_seam_deg":0.0,"frozen_required_clips":0}
var surface_metrics := {"max_sole_penetration_m":0.0,"max_support_slip_m":0.0,"skin_edge_violations":0}
var finite := true
var count := 0
var errors: Array[String] = []
var contacts := {"L":0,"R":0}
var world_poses: Array = []
var transition_metrics := {"max_transition_position_jump_m":0.0,"max_transition_rotation_jump_deg":0.0}
var transition_evidence: Dictionary = {}
var command_root_travel := {"translation_m":0.0,"rotation_deg":0.0}
var loops := LoopMeasurement.new()
var _first: Array[Transform3D] = []
var _previous: Array[Transform3D] = []
var _earlier_pose: Array[Transform3D] = []
var _earlier_frame: int = -1
var _previous_frame: int = -1
var _anchors := {}
var _moved := 0.0
var _turned := 0.0
var _worst := {}
var _native_ankle_error := 0.0
var _previous_root := Transform3D.IDENTITY


func seed_previous(pose: Array[Transform3D], root_transform: Transform3D, anchors: Dictionary,
		earlier_pose: Array[Transform3D], frames: Vector2i) -> void:
	_previous = pose
	_earlier_pose = earlier_pose
	_earlier_frame = frames.x
	_previous_frame = frames.y
	_previous_root = root_transform
	_anchors = anchors


func last_pose() -> Array[Transform3D]:
	return _previous

func previous_pose() -> Array[Transform3D]:
	return _earlier_pose

func pose_frame_history() -> Vector2i:
	return Vector2i(_earlier_frame,_previous_frame)

static func _encode_transition_pose(pose: Array[Transform3D]) -> Array[Dictionary]:
	var encoded: Array[Dictionary] = []
	for transform: Transform3D in pose:
		var rotation: Quaternion = transform.basis.orthonormalized().get_rotation_quaternion()
		encoded.append({"position":[transform.origin.x,transform.origin.y,transform.origin.z],
			"rotation":[rotation.x,rotation.y,rotation.z,rotation.w]})
	return encoded

static func transition_sample(earlier: Array[Transform3D], before: Array[Transform3D],
		after: Array[Transform3D], frames: Array[int], sample_hz: int) -> Dictionary:
	var result: Dictionary = {"valid":false,"errors":[],"physics_frames":frames,"sample_hz":sample_hz,
		"metrics":{"max_transition_position_jump_m":null,"max_transition_rotation_jump_deg":null},
		"raw_adjacent":{"max_position_delta_m":null,"max_rotation_delta_deg":null},"actual_rig_poses":[]}
	if sample_hz != 60 or frames.size()!=3 or frames[0]<0 or frames[1]-frames[0]!=1 or frames[2]-frames[1]!=1:
		result.errors.append("Transition requires three consecutive actual 60-Hz physics frames")
		return result
	if earlier.is_empty() or earlier.size()!=before.size() or before.size()!=after.size():
		result.errors.append("Transition requires two actual pre-command poses on the same skeleton")
		return result
	var position_jump: float = 0.0
	var rotation_jump: float = 0.0
	var raw_position: float = 0.0
	var raw_rotation: float = 0.0
	for bone: int in range(before.size()):
		var a: Transform3D = earlier[bone]
		var b: Transform3D = before[bone]
		var c: Transform3D = after[bone]
		if not a.is_finite() or not b.is_finite() or not c.is_finite() or a.basis.determinant()==0.0 or b.basis.determinant()==0.0 or c.basis.determinant()==0.0:
			result.errors.append("Transition contains an invalid actual native pose")
			return result
		var qa: Quaternion = a.basis.orthonormalized().get_rotation_quaternion()
		var qb: Quaternion = b.basis.orthonormalized().get_rotation_quaternion()
		var qc: Quaternion = c.basis.orthonormalized().get_rotation_quaternion()
		# One actual pre-command velocity predicts one equal-duration tick.
		# Preserve the raw delta; only the additional discontinuity is a jump.
		position_jump = maxf(position_jump,c.origin.distance_to(b.origin+(b.origin-a.origin)))
		rotation_jump = maxf(rotation_jump,rad_to_deg(qc.angle_to(qa.slerp(qb,2.0))))
		raw_position = maxf(raw_position,c.origin.distance_to(b.origin))
		raw_rotation = maxf(raw_rotation,rad_to_deg(qc.angle_to(qb)))
	result.valid = true
	result.metrics = {"max_transition_position_jump_m":position_jump,"max_transition_rotation_jump_deg":rotation_jump}
	result.raw_adjacent = {"max_position_delta_m":raw_position,"max_rotation_delta_deg":raw_rotation}
	result.actual_rig_poses = [_encode_transition_pose(earlier),_encode_transition_pose(before),_encode_transition_pose(after)]
	return result


func contact_anchors() -> Dictionary:
	return _anchors


func sample(actor: CharacterCore, skin: RefCounted) -> void:
	var rig := actor.get_character_skeleton()
	if rig == null:
		finite = false
		errors.append("Live core skeleton was lost")
		return
	var current: Array[Transform3D] = []
	var world: Array[Transform3D] = []
	for bone in rig.get_bone_count():
		var pose := rig.get_bone_global_pose(bone)
		current.append(pose)
		world.append(rig.global_transform*pose)
		if not pose.is_finite() or pose.basis.determinant() == 0.0:
			finite = false
			continue
		var rotation := pose.basis.orthonormalized().get_rotation_quaternion()
		if not rotation.is_finite():
			finite = false
			continue
		var parent := rig.get_bone_parent(bone)
		if parent >= 0 and rig.get_bone_name(bone) in HUMAN_JOINTS and current[parent].is_finite():
			var actual := pose.origin.distance_to(current[parent].origin)
			metrics.max_segment_error_m = maxf(metrics.max_segment_error_m,absf(actual-rig.get_bone_rest(bone).origin.length()))
		if count > 0 and _first[bone].is_finite():
			_moved = maxf(_moved,pose.origin.distance_to(_first[bone].origin))
			_turned = maxf(_turned,rad_to_deg(rotation.angle_to(_first[bone].basis.orthonormalized().get_rotation_quaternion())))
		if bone < _previous.size() and _previous[bone].is_finite():
			var linear := pose.origin.distance_to(_previous[bone].origin)*60.0
			var angular := rad_to_deg(rotation.angle_to(_previous[bone].basis.orthonormalized().get_rotation_quaternion()))*60.0
			if linear > float(metrics.max_linear_speed_m_s):
				_worst["linear"] = {"bone":rig.get_bone_name(bone),"frame":count}
			if angular > float(metrics.max_angular_speed_deg_s):
				_worst["angular"] = {"bone":rig.get_bone_name(bone),"frame":count}
			metrics.max_linear_speed_m_s = maxf(metrics.max_linear_speed_m_s,linear)
			metrics.max_angular_speed_deg_s = maxf(metrics.max_angular_speed_deg_s,angular)
	if count == 0:
		transition_evidence = transition_sample(_earlier_pose,_previous,current,
			[_earlier_frame,_previous_frame,Engine.get_physics_frames()],Engine.physics_ticks_per_second)
		transition_metrics = transition_evidence.metrics
		if not bool(transition_evidence.valid):
			finite = false
			errors.append_array(transition_evidence.errors)
		_first = current
		command_root_travel.translation_m = actor.global_position.distance_to(_previous_root.origin)
		command_root_travel.rotation_deg = rad_to_deg(actor.global_basis.orthonormalized().get_rotation_quaternion().angle_to(
			_previous_root.basis.orthonormalized().get_rotation_quaternion()))
	_earlier_pose = _previous
	_earlier_frame = _previous_frame
	_previous = current
	_previous_frame = Engine.get_physics_frames()
	world_poses.append(world)
	loops.sample(actor,current)
	for side: int in [0,1]:
		var receipt := actor.get_foot_contact(side)
		var foot := rig.find_bone("Foot_L" if side==0 else "Foot_R")
		if foot < 0 or receipt.is_empty():
			finite = false
			continue
		var solved: Vector3 = receipt.solved_ankle
		_native_ankle_error = maxf(_native_ankle_error,solved.distance_to(world[foot].origin))
	var observed: Dictionary = skin.sample()
	finite = finite and bool(observed.finite)
	if observed.max_sole_penetration_m != null:
		surface_metrics.max_sole_penetration_m = maxf(surface_metrics.max_sole_penetration_m,float(observed.max_sole_penetration_m))
	surface_metrics.skin_edge_violations += int(observed.skin_edge_violations)
	var anchors := {}
	for key: int in observed.contact_points:
		var side := "R" if key%2 == 1 else "L"
		var receipt := actor.get_foot_contact(1 if side == "R" else 0)
		if receipt.is_empty():
			finite = false
			continue
		# Use the production lock receipt, not an invented gait phase.
		if not bool(receipt.grounded) or not bool(receipt.locked):
			continue
		var point: Vector3 = observed.contact_points[key]
		var anchor: Vector3 = _anchors.get(key,point)
		anchors[key] = anchor
		contacts[side] += 1
		surface_metrics.max_support_slip_m = maxf(surface_metrics.max_support_slip_m,Vector2(point.x-anchor.x,point.z-anchor.z).length())
	_anchors = anchors
	count += 1


func result(name: String, must_move: bool = true) -> Dictionary:
	if must_move and _moved < .003 and _turned < 1.0:
		metrics.frozen_required_clips = 1
	for side: String in ["L","R"]:
		if int(contacts[side]) == 0:
			errors.append("No real locked sole samples for foot " + side)
	if _native_ankle_error > .00002:
		errors.append("Observed pose differs from the existing native modifier receipt")
	var loop_result := loops.result()
	metrics.merge(loop_result.metrics,true)
	errors.append_array(loop_result.errors)
	return {"name":name,"sample_hz":60,"sample_count":count,"duration_s":float(maxi(0,count-1))/60.0,
		"finite":finite,"metrics":metrics,"surface_metrics":surface_metrics,"worst":_worst,
		"contact_samples":contacts,"errors":errors,"loop_expected":true,
		"runtime_loop_scope":"Native graph loop wraps inside this command interval; the combined core pose has no claimed single shared period",
		"runtime_loop_measurement":loop_result,"transition_metrics":transition_metrics,"command_root_travel":command_root_travel,
		"transition_evidence":transition_evidence,
		"transition_method":"Additional first-post-command discontinuity against one-tick continuation of two actual consecutive 60-Hz pre-command rig poses; raw adjacent delta, all three poses and physical root travel retained",
		"native_pose_signal":"Skeleton3D.skeleton_updated","native_receipt_error_m":_native_ankle_error,
		"playback":"Live CharacterCore physics, existing AnimationTree and native modifiers; no direct AnimationPlayer sampling"}
