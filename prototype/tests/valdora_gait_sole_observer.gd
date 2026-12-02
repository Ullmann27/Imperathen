extends RefCounted
## Test-only observation of the original skinned soles on the loaded world's
## actual collider. No poses, locomotion data, capsule or materials are edited.

const PATCH_POINTS := 12
const CONTACT_BAND_M := 0.025
var _rig: Skeleton3D
var _feet: Array[Array] = [[], []]
var _foot_bones: PackedInt32Array
var _anchors: Array[Dictionary] = [{}, {}]
var _current_result: Dictionary
var _last_position: Vector3 = Vector3.INF
var _last_yaw: float = NAN
var _initial_yaw: float = NAN
var _start_position: Vector3 = Vector3.INF
var ready: bool = false
var trace: Dictionary = {}


func bind(body: Node3D) -> bool:
	if body == null:
		return false
	var rigs: Array[Node] = body.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		return false
	_rig = rigs[0] as Skeleton3D
	_foot_bones = PackedInt32Array([_rig.find_bone("Foot_L"), _rig.find_bone("Foot_R")])
	if _foot_bones.has(-1):
		return false
	var pools: Array[Array] = [[], []]
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null or mesh.get_node_or_null(mesh.skeleton) != _rig or not mesh.visible:
			continue
		var bones: PackedInt32Array = []
		var binds: Array[Transform3D] = []
		var sides: PackedInt32Array = []
		for i: int in mesh.skin.get_bind_count():
			var bind_name: StringName = mesh.skin.get_bind_name(i)
			var bone: int = _rig.find_bone(bind_name) if not bind_name.is_empty() else mesh.skin.get_bind_bone(i)
			if bone < 0 or bone >= _rig.get_bone_count():
				return false
			var name: String = _rig.get_bone_name(bone)
			sides.append(0 if name in ["Foot_L", "Toe_L"] else (1 if name in ["Foot_R", "Toe_R"] else -1))
			bones.append(bone)
			binds.append(mesh.skin.get_bind_pose(i))
		for surface: int in mesh.mesh.get_surface_count():
			var data: Array = mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			if vertices.is_empty() or not data[Mesh.ARRAY_BONES] is PackedInt32Array or not data[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
				continue
			var joints: PackedInt32Array = data[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			var influences: int = roundi(float(joints.size()) / float(vertices.size()))
			if influences not in [4, 8] or joints.size() != vertices.size() * influences or joints.size() != weights.size():
				return false
			for vertex: int in vertices.size():
				var amount: Vector2 = Vector2.ZERO
				for slot: int in influences:
					var k: int = vertex * influences + slot
					if joints[k] < 0 or joints[k] >= sides.size():
						return false
					var side: int = sides[joints[k]]
					if side >= 0:
						amount[side] += weights[k]
				var foot: int = 0 if amount.x >= 0.6 else (1 if amount.y >= 0.6 else -1)
				if foot < 0:
					continue
				var ids: PackedInt32Array = []
				var local: PackedVector3Array = []
				var influences_kept: PackedFloat32Array = []
				var rest: Vector3 = Vector3.ZERO
				for slot: int in influences:
					var k: int = vertex * influences + slot
					if weights[k] <= 0.0:
						continue
					var j: int = joints[k]
					var at: Vector3 = binds[j] * vertices[vertex]
					ids.append(bones[j])
					local.append(at)
					influences_kept.append(weights[k])
					rest += (_rig.get_bone_global_rest(bones[j]) * at) * weights[k]
				pools[foot].append({"rest": rest, "bones": ids, "local": local, "weights": influences_kept})
	for side: int in 2:
		if pools[side].size() < PATCH_POINTS:
			return false
		pools[side].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector3(a.rest).y < Vector3(b.rest).y)
		var z: Array[float] = []
		for point: Dictionary in pools[side]:
			z.append(Vector3(point.rest).z)
		var centre: float = (float(z.min()) + float(z.max())) / 2.0
		var regions: PackedInt32Array = [0, 0]
		for point: Dictionary in pools[side]:
			var group: int = 0 if Vector3(point.rest).z < centre else 1
			if regions[group] < PATCH_POINTS:
				_feet[side].append(point)
				regions[group] += 1
			if regions[0] == PATCH_POINTS and regions[1] == PATCH_POINTS:
				break
	ready = true
	return true


func contract() -> Dictionary:
	var words: PackedStringArray = []
	for bone: int in _rig.get_bone_count():
		words.append(str(_rig.get_bone_name(bone)) + "/" + str(_rig.get_bone_parent(bone)) + "/" + str(_rig.get_bone_rest(bone)))
	return {"joints": _rig.get_bone_count(), "rest_sha256": "\n".join(words).sha256_text(), "sampled_sole_vertices": [_feet[0].size(), _feet[1].size()]}


func begin() -> void:
	_anchors = [{}, {}]
	_last_position = Vector3.INF
	_last_yaw = NAN
	_initial_yaw = NAN
	_start_position = Vector3.INF
	_current_result = {"samples": 0, "foot_floor_samples": 0, "grounded_samples": 0, "below_floor_025m_samples": 0,
		"stance_samples": 0, "skeletal_support_samples": 0, "longest_stance_frames": 0,
		"sole_drift_max_m": 0.0, "ankle_drift_max_m": 0.0, "max_floor_gap_m": 0.0,
		"max_penetration_m": 0.0, "max_floor_grade_deg": 0.0, "max_root_step_m": 0.0,
		"peak_speed_m_s": 0.0, "final_speed_m_s": 0.0, "travel_m": 0.0, "net_travel_m": 0.0,
		"max_heading_change_deg": 0.0, "cumulative_turn_deg": 0.0, "clips": {}, "finite": true}


func result() -> Dictionary:
	return _current_result.duplicate(true)


func observe(actor: CharacterBody3D, figure: Node3D, yaw: float) -> void:
	var row: Dictionary = _current_result
	var at: Vector3 = actor.global_position
	var speed: float = figure.speed
	row.samples += 1
	row.finite = row.finite and at.is_finite() and is_finite(yaw) and is_finite(speed)
	row.clips[figure.clip] = int(row.clips.get(figure.clip, 0)) + 1
	row.final_speed_m_s = speed
	row.peak_speed_m_s = maxf(row.peak_speed_m_s, speed)
	trace = {"root": [at.x, at.y, at.z], "facing_deg": rad_to_deg(yaw), "clip": figure.clip,
		"phase": figure.phase, "speed_m_s": speed, "grounded": actor.is_on_floor(), "feet": {}}
	# Smoothed versus raw per-foot ground height of the production probe: the
	# difference is the sampling lag a landing foot inherits on a grade.
	var probe: Dictionary = figure.terrain_probe_report()
	if not probe.is_empty():
		trace["terrain"] = probe
	if not _start_position.is_finite():
		_start_position = at
		_initial_yaw = yaw
	if _last_position.is_finite():
		row.max_root_step_m = maxf(row.max_root_step_m, at.distance_to(_last_position))
		row.travel_m += _planar(at, _last_position)
		row.cumulative_turn_deg += rad_to_deg(absf(angle_difference(_last_yaw, yaw)))
	row.net_travel_m = _planar(at, _start_position)
	row.max_heading_change_deg = maxf(row.max_heading_change_deg, rad_to_deg(absf(angle_difference(_initial_yaw, yaw))))
	_last_position = at
	_last_yaw = yaw
	if actor.is_on_floor():
		row.grounded_samples += 1
	_rig.force_update_all_bone_transforms()
	var bones: Array[Transform3D] = []
	for index: int in _rig.get_bone_count():
		var pose: Transform3D = _rig.global_transform * _rig.get_bone_global_pose(index)
		bones.append(pose)
		row.finite = row.finite and pose.is_finite()
	if not row.finite:
		return
	for side: int in 2:
		_observe_sole(actor, figure, side, bones)


func _observe_sole(actor: CharacterBody3D, figure: Node3D, side: int, bones: Array[Transform3D]) -> void:
	var row: Dictionary = _current_result
	var ankle: Vector3 = bones[_foot_bones[side]].origin
	var label: String = "L" if side == 0 else "R"
	var foot: Dictionary = {"ankle": [ankle.x, ankle.y, ankle.z], "has_floor": false, "supported": figure.world_foot_supported(label)}
	trace.feet[label] = foot
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ankle + Vector3.UP * 0.18, ankle + Vector3.DOWN * 0.45, 1, [actor.get_rid()])
	var support: Dictionary = actor.get_world_3d().direct_space_state.intersect_ray(query)
	if support.is_empty() or Vector3(support.normal).dot(Vector3.UP) < cos(actor.floor_max_angle):
		_anchors[side].clear()
		return
	row.foot_floor_samples += 1
	var normal: Vector3 = support.normal
	var grade: float = rad_to_deg(normal.angle_to(Vector3.UP))
	row.max_floor_grade_deg = maxf(row.max_floor_grade_deg, grade)
	var floor: Vector3 = support.position
	var points: PackedVector3Array = []
	var gaps: PackedFloat32Array = []
	var minimum: float = INF
	var lowest: int = -1
	for point: Dictionary in _feet[side]:
		var at: Vector3 = Vector3.ZERO
		for slot: int in point.bones.size():
			at += ((bones[point.bones[slot]] as Transform3D) * Vector3(point.local[slot])) * float(point.weights[slot])
		var gap: float = (at - floor).dot(normal)
		if gap < minimum:
			minimum = gap
			lowest = points.size()
		points.append(at)
		gaps.append(gap)
	row.max_penetration_m = maxf(row.max_penetration_m, -minimum)
	foot["has_floor"] = true
	foot["grade_deg"] = grade
	foot["sole_gap_m"] = minimum
	var low: Vector3 = points[lowest] if lowest >= 0 else ankle
	foot["lowest_sole"] = [low.x, low.y, low.z]
	if minimum < -0.025:
		row.below_floor_025m_samples += 1
	var supported: bool = foot.supported
	if supported:
		row.skeletal_support_samples += 1
		row.max_floor_gap_m = maxf(row.max_floor_gap_m, minimum)
	if not supported or absf(minimum) > CONTACT_BAND_M or lowest < 0:
		_anchors[side].clear()
		return
	row.stance_samples += 1
	var anchor: Dictionary = _anchors[side]
	if anchor.is_empty() or absf(gaps[int(anchor.vertex)]) > CONTACT_BAND_M or anchor.clip != figure.clip:
		_anchors[side] = {"vertex": lowest, "point": points[lowest], "ankle": ankle, "frames": 1, "clip": figure.clip}
		return
	anchor.frames += 1
	row.longest_stance_frames = maxi(row.longest_stance_frames, anchor.frames)
	foot["stance_frames"] = anchor.frames
	var tracked: Vector3 = points[int(anchor.vertex)]
	foot["stance_vertex"] = int(anchor.vertex)
	foot["stance_world"] = [tracked.x, tracked.y, tracked.z]
	if int(anchor.frames) >= 3:
		var drift: float = _planar(points[int(anchor.vertex)], anchor.point)
		foot["stance_drift_m"] = drift
		row.sole_drift_max_m = maxf(row.sole_drift_max_m, drift)
		row.ankle_drift_max_m = maxf(row.ankle_drift_max_m, _planar(ankle, anchor.ankle))


func _planar(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
