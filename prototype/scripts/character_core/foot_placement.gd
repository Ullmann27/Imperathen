extends Node3D
## Animation-driven ground IK and short-lived planted-foot constraints.
## Two native TwoBoneIK3D nodes solve the leg chains; the custom modifiers
## only apply pelvis/bank and foot normal alignment.
const BodyPose = preload("res://scripts/character_core/body_pose_modifier.gd")
const FootAlign = preload("res://scripts/character_core/foot_alignment_modifier.gd")
class Leg extends RefCounted:
	var thigh: int = -1
	var shin: int = -1
	var foot: int = -1
	var ray: RayCast3D
	var target: Marker3D
	var pole: Marker3D
	var solver: TwoBoneIK3D
	var aligner: SkeletonModifier3D
	var ankle_height: float = 0.10
	var sole_offset: float = 0.0
	var max_reach: float = 0.8
	var grounded: bool = false
	var locked: bool = false
	var lock_point: Vector3 = Vector3.ZERO
	var lock_normal: Vector3 = Vector3.UP
	var lock_surface: Node3D
	var local_lock: Vector3 = Vector3.ZERO
	var local_normal: Vector3 = Vector3.UP
	var weight: float = 0.0
	var normal: Vector3 = Vector3.UP
	var solved_ankle: Vector3 = Vector3.INF
	var surface_point: Vector3 = Vector3.INF
	var animated_ankle: Vector3 = Vector3.INF
	var desired_target: Vector3 = Vector3.INF
	var animated_hip: Vector3 = Vector3.INF
	var release_offset: Vector3 = Vector3.ZERO

@export_range(0.05,0.5,0.01) var probe_up: float = 0.32
@export_range(0.1,1.0,0.01) var probe_down: float = 0.48
@export_range(0.01,0.3,0.01) var maximum_pelvis_drop: float = 0.18
# Serialized by existing scenes; retained for compatibility. A continuing
# physical contact is never relocated merely because its probe moves away.
@export_range(0.05,0.5,0.01) var maximum_plant_drift: float = 0.24
@export_range(0.01,0.15,0.005) var swing_threshold: float = 0.055
@export_range(0.01,0.2,0.005) var turn_step_height: float = 0.085
var _body: CharacterBody3D
var _skeleton: Skeleton3D
var _pose: SkeletonModifier3D
var _legs: Array[Leg] = []
var _head_look: LookAtModifier3D
var _head_target: Marker3D
var _head_bone: int = -1
var _look_world: Vector3 = Vector3.INF
var _look_smoothed: Vector3 = Vector3.INF
var _phase: float = 0.0
var _hip: float = 0.0
var _lean: float = 0.0
var _twist: float = 0.0
var _enabled: bool = true
var _last_on_floor: bool = false

func bind(body: CharacterBody3D, skeleton: Skeleton3D, pelvis: int, spine: int, head: int,
		leg_names: Array[StringName]) -> bool:
	if leg_names.size() != 6 or not is_instance_valid(body) or not is_instance_valid(skeleton):
		return false
	# Each leg needs its own independent chain. Two solvers writing the
	# same bones make contact receipts ambiguous even on an otherwise valid rig.
	var unique_bones: Dictionary[StringName, bool] = {}
	for bone_name: StringName in leg_names:
		if unique_bones.has(bone_name):
			return false
		unique_bones[bone_name] = true
	# Check the adapter scene before creating native modifiers or dereferencing rays.
	var left_ray: RayCast3D = get_node_or_null("LeftRay") as RayCast3D
	var right_ray: RayCast3D = get_node_or_null("RightRay") as RayCast3D
	var left_target: Marker3D = get_node_or_null("LeftTarget") as Marker3D
	var right_target: Marker3D = get_node_or_null("RightTarget") as Marker3D
	var left_pole: Marker3D = get_node_or_null("LeftPole") as Marker3D
	var right_pole: Marker3D = get_node_or_null("RightPole") as Marker3D
	var head_target: Marker3D = get_node_or_null("HeadTarget") as Marker3D
	if left_ray == null or right_ray == null or left_target == null or right_target == null or left_pole == null or right_pole == null or head_target == null:
		return false
	if mini(pelvis,mini(spine,head)) < 0 or maxi(pelvis,maxi(spine,head)) >= skeleton.get_bone_count():
		return false
	_body = body
	_skeleton = skeleton
	_head_bone = head
	var left: Leg = _make_leg(leg_names[0],leg_names[1],leg_names[2],left_ray,left_target,left_pole)
	var right: Leg = _make_leg(leg_names[3],leg_names[4],leg_names[5],right_ray,right_target,right_pole)
	if left == null or right == null:
		return false
	_legs = [left,right]
	_bind_sole_offsets()
	_pose = BodyPose.new()
	_pose.name = "BodyPoseModifier"
	_pose.set("pelvis_bone",pelvis)
	_pose.set("spine_bone",spine)
	skeleton.add_child(_pose)
	for leg: Leg in _legs:
		leg.solver = TwoBoneIK3D.new()
		leg.solver.name = "LeftLegIK" if leg == left else "RightLegIK"
		leg.solver.influence = 0.0
		skeleton.add_child(leg.solver)
		leg.solver.setting_count = 1
		leg.solver.set_root_bone(0,leg.thigh)
		leg.solver.set_middle_bone(0,leg.shin)
		leg.solver.set_end_bone(0,leg.foot)
		leg.solver.set_use_virtual_end(0,false)
		leg.solver.set_extend_end_bone(0,false)
		leg.solver.set_target_node(0,leg.solver.get_path_to(leg.target))
		leg.solver.set_pole_node(0,leg.solver.get_path_to(leg.pole))
		# Choose pole twist from the actual imported knee bone axes.
		var rest: Basis = skeleton.global_basis*skeleton.get_bone_global_rest(leg.shin).basis
		var forward: Vector3 = -body.global_basis.z.normalized()
		leg.solver.set_pole_direction(0,SkeletonModifier3D.SECONDARY_DIRECTION_CUSTOM)
		leg.solver.set_pole_direction_vector(0,(rest.inverse()*forward).normalized())
	for leg: Leg in _legs:
		leg.aligner = FootAlign.new()
		leg.aligner.name = "LeftFootNormal" if leg == left else "RightFootNormal"
		leg.aligner.influence = 0.0
		leg.aligner.set("foot_bone",leg.foot)
		var rest: Basis = skeleton.global_basis*skeleton.get_bone_global_rest(leg.foot).basis
		leg.aligner.set("rest_up_local",(rest.inverse()*Vector3.UP).normalized())
		skeleton.add_child(leg.aligner)
	_head_target = head_target
	_head_look = LookAtModifier3D.new()
	_head_look.name = "HeadLook"
	_head_look.bone = head
	_head_look.duration = 0.18
	_head_look.use_angle_limitation = true
	_head_look.symmetry_limitation = true
	_head_look.primary_limit_angle = deg_to_rad(55.0)
	_head_look.secondary_limit_angle = deg_to_rad(30.0)
	_head_look.primary_damp_threshold = 0.75
	_head_look.secondary_damp_threshold = 0.75
	_head_look.influence = 0.0
	skeleton.add_child(_head_look)
	_head_look.target_node = _head_look.get_path_to(_head_target)
	var head_rest: Basis = skeleton.global_basis*skeleton.get_bone_global_rest(head).basis
	var facing: Vector3 = (head_rest.inverse()*-body.global_basis.z).normalized()
	var up: Vector3 = (head_rest.inverse()*Vector3.UP).normalized()
	_head_look.forward_axis = _axis_for(facing) as SkeletonModifier3D.BoneAxis
	var primary: int = floori(float(_axis_for(up))*0.5)
	if primary == floori(float(_head_look.forward_axis)*0.5):
		primary = (primary+1)%3
	_head_look.primary_rotation_axis = primary as Vector3.Axis
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	skeleton.skeleton_updated.connect(_capture_solved)
	return true

func _axis_for(direction: Vector3) -> int:
	var best: int = 0
	var score: float = -INF
	var axes: Array[Vector3] = [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]
	for index: int in range(axes.size()):
		var dot: float = axes[index].dot(direction)
		if dot > score:
			score = dot
			best = index
	return best

func _make_leg(thigh: StringName, shin: StringName, foot: StringName,
		ray: RayCast3D,target: Marker3D,pole: Marker3D) -> Leg:
	var leg: Leg = Leg.new()
	leg.thigh = _skeleton.find_bone(String(thigh))
	leg.shin = _skeleton.find_bone(String(shin))
	leg.foot = _skeleton.find_bone(String(foot))
	if mini(leg.thigh,mini(leg.shin,leg.foot)) < 0:
		return null
	if _skeleton.get_bone_parent(leg.shin) != leg.thigh or _skeleton.get_bone_parent(leg.foot) != leg.shin:
		return null
	var thigh_position: Vector3 = _skeleton.to_global(_skeleton.get_bone_global_rest(leg.thigh).origin)
	var shin_position: Vector3 = _skeleton.to_global(_skeleton.get_bone_global_rest(leg.shin).origin)
	var ankle_position: Vector3 = _skeleton.to_global(_skeleton.get_bone_global_rest(leg.foot).origin)
	leg.max_reach = thigh_position.distance_to(shin_position)+shin_position.distance_to(ankle_position)
	leg.ankle_height = maxf(0.025,ankle_position.y-_body.global_position.y)
	leg.ray = ray
	leg.target = target
	leg.pole = pole
	ray.add_exception(_body)
	ray.enabled = false
	ray.target_position = Vector3.DOWN*(probe_up+probe_down+leg.ankle_height)
	target.global_position = ankle_position
	pole.global_position = shin_position-_body.global_basis.z.normalized()*0.5
	return leg

# The model-wide ground offset places its lowest sole on the floor. A
# simplified LOD can have different left/right sole thicknesses. Measure the
# actual imported bind-pose skin once, without editing its vertices or bones.
# Keep this geometric offset separate from the authored ankle swing reference.
func _bind_sole_offsets() -> void:
	var lowest: Array[float] = [INF,INF]
	for node: Node in _body.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh == null or mesh.skin == null or not mesh.is_visible_in_tree() or mesh.get_node_or_null(mesh.skeleton) != _skeleton:
			continue
		var bones: PackedInt32Array = PackedInt32Array()
		var transforms: Array[Transform3D] = []
		var valid: bool = true
		for bind_index: int in range(mesh.skin.get_bind_count()):
			var bind_name: String = String(mesh.skin.get_bind_name(bind_index))
			var bone: int = _skeleton.find_bone(bind_name) if not bind_name.is_empty() else mesh.skin.get_bind_bone(bind_index)
			if bone < 0 or bone >= _skeleton.get_bone_count():
				valid = false
				break
			bones.append(bone)
			transforms.append(_skeleton.get_bone_global_rest(bone)*mesh.skin.get_bind_pose(bind_index))
		if not valid:
			continue
		for surface: int in range(mesh.mesh.get_surface_count()):
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or joints.size()!=weights.size() or joints.size()%vertices.size()!=0:
				continue
			var influences: int = joints.size()/vertices.size()
			if influences not in [4,8]:
				continue
			for vertex: int in range(vertices.size()):
				var amounts: Vector2 = Vector2.ZERO
				var position: Vector3 = Vector3.ZERO
				var weight_sum: float = 0.0
				for slot: int in range(influences):
					var index: int = vertex*influences+slot
					var joint: int = joints[index]
					var weight: float = weights[index]
					if joint<0 or joint>=bones.size() or not is_finite(weight) or weight<0.0:
						continue
					weight_sum += weight
					position += (transforms[joint]*vertices[vertex])*weight
					if bones[joint]==_legs[0].foot: amounts.x += weight
					if bones[joint]==_legs[1].foot: amounts.y += weight
				if absf(weight_sum-1.0)>.002 or not position.is_finite():
					continue
				var world_y: float = _skeleton.to_global(position).y
				for side: int in [0,1]:
					if amounts[side]>=.5: lowest[side] = minf(lowest[side],world_y)
	for side: int in [0,1]:
		if is_finite(lowest[side]):
			_legs[side].sole_offset = lowest[side]-_body.global_position.y

# Internal adapter contract consumed by CharacterCore. A node reference
# can survive remove_child(), so instance validity alone is insufficient.
func _live(node: Variant) -> bool:
	return is_instance_valid(node) and node.is_inside_tree()

func _is_bound() -> bool:
	if not _live(_body) or not _live(_skeleton) or not _live(_pose) or not _live(_head_look) or not _live(_head_target) or _legs.size() != 2:
		return false
	for leg: Leg in _legs:
		if not _live(leg.ray) or not _live(leg.target) or not _live(leg.pole) or not _live(leg.solver) or not _live(leg.aligner):
			return false
	return true

# Terminal shutdown for a broken adapter, not the reversible LOD switch.
# Surviving native nodes and automatic queries must not keep running.
func _disable_bound_runtime() -> void:
	_enabled = false
	_last_on_floor = false
	_hip = 0.0
	_lean = 0.0
	_twist = 0.0
	for leg: Leg in _legs:
		leg.grounded = false
		leg.locked = false
		leg.lock_surface = null
		leg.surface_point = Vector3.INF
		leg.weight = 0.0
		if is_instance_valid(leg.ray):
			leg.ray.enabled = false
		if is_instance_valid(leg.solver):
			leg.solver.influence = 0.0
		if is_instance_valid(leg.aligner):
			leg.aligner.influence = 0.0
	if is_instance_valid(_pose):
		_pose.influence = 0.0
	if is_instance_valid(_head_look):
		_head_look.influence = 0.0

func set_enabled(value: bool) -> void:
	if not _is_bound():
		_disable_bound_runtime()
		return
	_enabled = value
	for leg: Leg in _legs:
		# Disable the engine's automatic ray update as well as manual casts.
		leg.ray.enabled = value and _last_on_floor
		if not value:
			leg.grounded = false
			leg.locked = false
			leg.lock_surface = null
			leg.surface_point = Vector3.INF
			leg.weight = 0.0
			leg.solver.influence = 0.0
			leg.aligner.influence = 0.0
	if not value:
		_hip = 0.0

func set_look_target(world_point: Vector3) -> void:
	_look_world = world_point if world_point.is_finite() else Vector3.INF

func clear_look_target() -> void:
	_look_world = Vector3.INF

## Bounded additive spine lean/twist from LocomotionGraph's observed
## start/brake/turn-in-place phase. Pose only; never moves the body.
func set_body_lean(lean_rad: float, twist_rad: float) -> void:
	_lean = clampf(lean_rad,-deg_to_rad(7.0),deg_to_rad(5.0)) if is_finite(lean_rad) else 0.0
	_twist = clampf(twist_rad,-deg_to_rad(8.0),deg_to_rad(8.0)) if is_finite(twist_rad) else 0.0

func get_body_lean() -> Vector2:
	return Vector2(_lean,_twist)

func update_pose(delta: float, on_floor: bool, speed: float, yaw_rate: float) -> void:
	if not _is_bound():
		_disable_bound_runtime()
		return
	_last_on_floor = on_floor
	_skeleton.force_update_all_bone_transforms()
	var forward: Vector3 = -_body.global_basis.z.normalized()
	var moving_turn: bool = speed < 0.12 and absf(yaw_rate) > 0.22
	if moving_turn:
		_phase = fposmod(_phase+delta*(1.0+minf(absf(yaw_rate),3.0)*0.45),1.0)
	else:
		_phase = 0.0
	var drop: float = 0.0
	var alpha: float = 1.0-exp(-18.0*delta)
	for index: int in range(_legs.size()):
		var leg: Leg = _legs[index]
		var was_locked: bool = leg.locked
		var ankle: Vector3 = _skeleton.to_global(_skeleton.get_bone_global_pose(leg.foot).origin)
		leg.aligner.set("animated_world_basis",_skeleton.global_basis.orthonormalized()*_skeleton.get_bone_global_pose(leg.foot).basis)
		leg.aligner.set("has_animated_basis",true)
		var knee: Vector3 = _skeleton.to_global(_skeleton.get_bone_global_pose(leg.shin).origin)
		leg.pole.global_position = knee+forward*0.5
		var swing: float = maxf(0.0,ankle.y-(_body.global_position.y+leg.ankle_height))
		var stepping: bool = false
		if moving_turn:
			var cycle: float = fposmod(_phase+float(index)*0.5,1.0)
			stepping = cycle > 0.58
			if stepping:
				swing = maxf(swing,turn_step_height*sin(PI*(cycle-0.58)/0.42))
		var valid: bool = false
		# A disabled or airborne character has no planted foot. Do not query
		# physics for a contact that the adapter cannot consume this tick.
		var query_ground: bool = _enabled and on_floor
		if leg.ray.enabled != query_ground:
			leg.ray.enabled = query_ground
		if query_ground:
			leg.ray.global_transform = Transform3D(Basis.IDENTITY,ankle+Vector3.UP*probe_up)
			leg.ray.force_raycast_update()
			valid = leg.ray.is_colliding()
		var point: Vector3 = ankle
		var normal: Vector3 = Vector3.UP
		if valid:
			point = leg.ray.get_collision_point()
			normal = leg.ray.get_collision_normal().normalized()
			valid = point.is_finite() and normal.is_finite() and normal.dot(Vector3.UP) >= cos(deg_to_rad(48.0))
		leg.grounded = valid
		leg.surface_point = point if valid else Vector3.INF
		leg.animated_ankle = ankle
		var target_weight: float = 0.0
		var target: Vector3 = ankle
		if valid:
			# A blended ankle can move forward while its sole still touches.
			# Preserve that support until an actual authored/turn lift clears
			# the existing physical collision margin; direction is no liftoff.
			var planted: bool = not stepping and swing <= minf(swing_threshold,_body.safe_margin)
			if leg.locked and is_instance_valid(leg.lock_surface):
				leg.lock_point = leg.lock_surface.to_global(leg.local_lock)
				leg.lock_normal = (leg.lock_surface.global_basis*leg.local_normal).normalized()
			if planted:
				var collider: Node3D = leg.ray.get_collider() as Node3D
				if not leg.locked or collider != leg.lock_surface or absf(point.y-leg.lock_point.y)>0.12:
					leg.lock_point = point
					leg.lock_normal = normal
					leg.lock_surface = collider
					if is_instance_valid(leg.lock_surface):
						leg.local_lock = leg.lock_surface.to_local(point)
						leg.local_normal = (leg.lock_surface.global_basis.inverse()*normal).normalized()
					leg.locked = true
				point = leg.lock_point
				normal = leg.lock_normal
			else:
				leg.locked = false
				leg.lock_surface = null
			target = point+normal*(leg.ankle_height-leg.sole_offset)+Vector3.UP*(0.0 if planted else swing)
			target_weight = 1.0
			if planted:
				drop = minf(drop,target.y-ankle.y)
		else:
			leg.locked = false
			leg.lock_surface = null
		if valid and not leg.locked:
			if was_locked and leg.solved_ankle.is_finite():
				leg.release_offset = leg.solved_ankle-target
				leg.release_offset.y = 0.0
			leg.release_offset *= exp(-18.0*delta)
			target += leg.release_offset
		else:
			leg.release_offset = Vector3.ZERO
		leg.animated_hip = _skeleton.to_global(_skeleton.get_bone_global_pose(leg.thigh).origin)
		leg.desired_target = target
		if valid and leg.locked:
			# Solve vertical reach before clamping either ankle. On a slope
			# the lower foot otherwise gets clamped to the higher one.
			var separation: Vector3 = target-leg.animated_hip
			var reach_limit: float = maxf(0.05,leg.max_reach-0.005)
			var lateral_sq: float = separation.x*separation.x+separation.z*separation.z
			var vertical_reach: float = sqrt(maxf(0.0,reach_limit*reach_limit-lateral_sq))
			drop = minf(drop,separation.y+vertical_reach)
		leg.normal = leg.normal.lerp(normal,alpha).normalized()
		leg.weight = 1.0 if valid else lerpf(leg.weight,target_weight,alpha)
	var required_drop: float = clampf(drop,-maximum_pelvis_drop,0.0) if _enabled and on_floor else 0.0
	_hip = minf(required_drop,lerpf(_hip,required_drop,1.0-exp(-12.0*delta)))
	# Both native leg chains receive the SAME already computed pelvis offset.
	# Clamp against the hip that the BodyPoseModifier will actually produce.
	for leg: Leg in _legs:
		var hip_world: Vector3 = leg.animated_hip+Vector3.UP*_hip
		var reach_limit: float = maxf(0.05,leg.max_reach-0.005)
		var desired: Vector3 = leg.desired_target
		var target: Vector3 = hip_world+(desired-hip_world).limit_length(reach_limit)
		leg.target.global_position = target
		leg.solver.influence = leg.weight
		leg.aligner.set("surface_normal",leg.normal)
		leg.aligner.set("align_to_surface",leg.locked)
		leg.aligner.influence = leg.weight
	_pose.set("pelvis_offset_m",_hip)
	_pose.set("bank_angle_rad",clampf(-yaw_rate*speed*0.035,-deg_to_rad(12.0),deg_to_rad(12.0)))
	_pose.set("forward_world",forward)
	_pose.set("lean_angle_rad",_lean if on_floor else 0.0)
	_pose.set("twist_angle_rad",_twist if on_floor else 0.0)
	var head: Vector3 = _skeleton.to_global(_skeleton.get_bone_global_pose(_head_bone).origin)
	var desired_look: Vector3 = _look_world if _look_world.is_finite() else head+forward*4.0
	if not _look_smoothed.is_finite():
		_look_smoothed = desired_look
	_look_smoothed = _look_smoothed.lerp(desired_look,1.0-exp(-7.0*delta))
	_head_target.global_position = _look_smoothed
	_head_look.influence = 0.65 if _enabled else 0.0
	_skeleton.advance(delta)

func _capture_solved() -> void:
	if not _is_bound():
		return
	for leg: Leg in _legs:
		leg.solved_ankle = _skeleton.to_global(_skeleton.get_bone_global_pose(leg.foot).origin)

func get_contact(side: int) -> Dictionary:
	if not _is_bound() or side < 0 or side >= _legs.size():
		return {}
	var leg: Leg = _legs[side]
	return {"grounded":leg.grounded,"locked":leg.locked,"weight":leg.weight,
		"normal":leg.normal,"target":leg.target.global_position,"solved_ankle":leg.solved_ankle,
		"ankle_height":leg.ankle_height,"max_reach":leg.max_reach,
		"sole_offset":leg.sole_offset,
		"surface_point":leg.surface_point,"animated_ankle":leg.animated_ankle,
		"desired_target":leg.desired_target}

func get_pelvis_offset() -> float:
	return _hip
