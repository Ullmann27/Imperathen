extends Node3D
## Animation-driven ground IK and short-lived planted-foot constraints.
## Two native TwoBoneIK3D nodes solve the leg chains; the custom modifiers
## only apply pelvis/bank and foot normal alignment.
const BodyPose = preload("res://scripts/character_core/body_pose_modifier.gd")
const FootAlign = preload("res://scripts/character_core/foot_alignment_modifier.gd")
class SoleGroup extends RefCounted:
	var bone: int = -1
	var bind_pose: Transform3D = Transform3D.IDENTITY
	var indices: PackedInt32Array = PackedInt32Array()
	var vertices: PackedVector3Array = PackedVector3Array()
	var weights: PackedFloat32Array = PackedFloat32Array()

class SoleSurface extends RefCounted:
	var mesh: MeshInstance3D
	var sides: PackedInt32Array = PackedInt32Array()
	var vertices: PackedVector3Array = PackedVector3Array()
	var groups: Array[SoleGroup] = []
	var morph_indices: PackedInt32Array = PackedInt32Array()
	var morph_deltas: Array[PackedVector3Array] = []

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
	var sole_points: PackedVector3Array = PackedVector3Array()
	var authored_sole_world_min_y: float = INF
	var authored_sole_lift: float = 0.0
	var authored_ankle_lift: float = 0.0
	var solved_sole_clearance: float = INF
	var release_pending: bool = false
	var recovery_lift: float = 0.0
	var recovery_requested: bool = false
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
var _sole_surfaces: Array[SoleSurface] = []
var _head_look: LookAtModifier3D
var _head_target: Marker3D
var _head_bone: int = -1
var _look_world: Vector3 = Vector3.INF
var _look_smoothed: Vector3 = Vector3.INF
var _phase: float = 0.0
var _hip: float = 0.0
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
	if not _bind_sole_geometry():
		return false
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

# Render visibility inherited by the entire character does not remove its
# physical skin. Honour explicitly hidden mesh branches only below the real
# common ancestor of this mesh and its bound skeleton.
func _sole_mesh_selected(mesh: MeshInstance3D) -> bool:
	if not _live(_body) or not _live(_skeleton) or not _live(mesh):
		return false
	if not _body.is_ancestor_of(mesh) or not _body.is_ancestor_of(_skeleton):
		return false
	var cursor: Node = mesh
	while cursor != _body:
		if cursor == _skeleton or cursor.is_ancestor_of(_skeleton):
			return true
		if cursor is Node3D and not (cursor as Node3D).visible:
			return false
		cursor = cursor.get_parent()
	return true

# Preserve the complete imported skin weights and active morphs for every
# foot-dominant vertex. A pitched shoe can touch while its ankle rises;
# ankle height alone cannot establish physical liftoff.
func _bind_sole_geometry() -> bool:
	_sole_surfaces.clear()
	for node: Node in _body.find_children("*","MeshInstance3D",true,false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh == null or mesh.skin == null or not _sole_mesh_selected(mesh) or mesh.get_node_or_null(mesh.skeleton) != _skeleton:
			continue
		var bones: PackedInt32Array = PackedInt32Array()
		var binds: Array[Transform3D] = []
		for bind_index: int in range(mesh.skin.get_bind_count()):
			var bind_name: String = String(mesh.skin.get_bind_name(bind_index))
			var bone: int = _skeleton.find_bone(bind_name) if not bind_name.is_empty() else mesh.skin.get_bind_bone(bind_index)
			if bone < 0 or bone >= _skeleton.get_bone_count():
				return false
			bones.append(bone)
			binds.append(mesh.skin.get_bind_pose(bind_index))
		for surface_index: int in range(mesh.mesh.get_surface_count()):
			var arrays: Array = mesh.mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or joints.size()!=weights.size() or joints.size()%vertices.size()!=0:
				return false
			var influences: int = joints.size()/vertices.size()
			if influences not in [4,8]:
				return false
			var surface: SoleSurface = SoleSurface.new()
			surface.mesh = mesh
			var selected: PackedInt32Array = PackedInt32Array()
			var groups: Array[SoleGroup] = []
			for bind_index: int in range(bones.size()):
				var group: SoleGroup = SoleGroup.new()
				group.bone = bones[bind_index]
				group.bind_pose = binds[bind_index]
				groups.append(group)
			for vertex: int in range(vertices.size()):
				var amounts: Vector2 = Vector2.ZERO
				var weight_sum: float = 0.0
				for slot: int in range(influences):
					var index: int = vertex*influences+slot
					var joint: int = joints[index]
					var weight: float = weights[index]
					if joint<0 or joint>=bones.size() or not is_finite(weight) or weight<0.0:
						return false
					weight_sum += weight
					if bones[joint]==_legs[0].foot: amounts.x += weight
					if bones[joint]==_legs[1].foot: amounts.y += weight
				if absf(weight_sum-1.0)>.002:
					return false
				var side: int = 0 if amounts.x>=.5 else (1 if amounts.y>=.5 else -1)
				if side<0:
					continue
				var selected_index: int = selected.size()
				selected.append(vertex)
				surface.sides.append(side)
				surface.vertices.append(vertices[vertex])
				for slot: int in range(influences):
					var index: int = vertex*influences+slot
					var weight: float = weights[index]
					if weight==0.0:
						continue
					var group: SoleGroup = groups[joints[index]]
					group.indices.append(selected_index)
					group.vertices.append(vertices[vertex])
					group.weights.append(weight)
			if selected.is_empty():
				continue
			for group: SoleGroup in groups:
				if not group.indices.is_empty():
					surface.groups.append(group)
			if mesh.mesh is ArrayMesh:
				var array_mesh: ArrayMesh = mesh.mesh as ArrayMesh
				var morphs: Array = array_mesh.surface_get_blend_shape_arrays(surface_index)
				var relative: bool = array_mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE
				for morph_index: int in range(morphs.size()):
					var targets: PackedVector3Array = morphs[morph_index][Mesh.ARRAY_VERTEX]
					if targets.size()!=vertices.size():
						return false
					var deltas: PackedVector3Array = PackedVector3Array()
					var changed: bool = false
					for vertex: int in selected:
						var delta: Vector3 = targets[vertex] if relative else targets[vertex]-vertices[vertex]
						deltas.append(delta)
						changed = changed or delta.length_squared()>0.0
					if changed:
						surface.morph_indices.append(morph_index)
						surface.morph_deltas.append(deltas)
			_sole_surfaces.append(surface)
	if not _sample_sole_geometry(true):
		return false
	for leg: Leg in _legs:
		leg.sole_offset = _minimum_sole_projection(leg,_body.global_position,Vector3.UP)
	return true

# Packed transforms evaluate only the cached sole subset, not every body
# vertex. All influencing bones and live morph weights remain represented.
func _posed_sole_points(rest_pose: bool = false) -> Array[PackedVector3Array]:
	var poses: Array[Transform3D] = []
	for bone: int in range(_skeleton.get_bone_count()):
		var pose: Transform3D = _skeleton.get_bone_global_rest(bone) if rest_pose else _skeleton.get_bone_global_pose(bone)
		poses.append(_skeleton.global_transform*pose)
	var result: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array()]
	for surface: SoleSurface in _sole_surfaces:
		if not _sole_mesh_selected(surface.mesh):
			continue
		var vertices: PackedVector3Array = surface.vertices
		var morphed: bool = false
		if not rest_pose:
			for morph: int in range(surface.morph_indices.size()):
				var value: float = surface.mesh.get_blend_shape_value(surface.morph_indices[morph])
				if value==0.0:
					continue
				if not morphed:
					vertices = vertices.duplicate()
					morphed = true
				var deltas: PackedVector3Array = surface.morph_deltas[morph]
				for index: int in range(vertices.size()):
					vertices[index] += deltas[index]*value
		var posed: PackedVector3Array = PackedVector3Array()
		posed.resize(vertices.size())
		for group: SoleGroup in surface.groups:
			var inputs: PackedVector3Array = group.vertices
			if morphed:
				inputs = PackedVector3Array()
				inputs.resize(group.indices.size())
				for slot: int in range(group.indices.size()):
					inputs[slot] = vertices[group.indices[slot]]
			var transformed: PackedVector3Array = (poses[group.bone]*group.bind_pose)*inputs
			for slot: int in range(group.indices.size()):
				posed[group.indices[slot]] += transformed[slot]*group.weights[slot]
		for index: int in range(posed.size()):
			if not posed[index].is_finite():
				return []
			result[surface.sides[index]].append(posed[index])
	if result[0].is_empty() or result[1].is_empty():
		return []
	return result

func _sample_sole_geometry(rest_pose: bool = false) -> bool:
	var points: Array[PackedVector3Array] = _posed_sole_points(rest_pose)
	if points.size()!=2:
		return false
	for side: int in [0,1]:
		var leg: Leg = _legs[side]
		leg.sole_points = points[side]
		leg.authored_sole_world_min_y = _minimum_sole_projection(leg,Vector3.ZERO,Vector3.UP)
		leg.authored_sole_lift = maxf(0.0,leg.authored_sole_world_min_y-_body.global_position.y-leg.sole_offset)
	return true

func _minimum_sole_projection(leg: Leg, origin: Vector3, normal: Vector3) -> float:
	var minimum: float = INF
	for point: Vector3 in leg.sole_points:
		minimum = minf(minimum,(point-origin).dot(normal))
	return minimum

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

func update_pose(delta: float, on_floor: bool, speed: float, yaw_rate: float, allow_flight: bool = false) -> void:
	if not _is_bound():
		_disable_bound_runtime()
		return
	_last_on_floor = on_floor
	_skeleton.force_update_all_bone_transforms()
	if _enabled and on_floor and not _sample_sole_geometry():
		_disable_bound_runtime()
		return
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
		leg.authored_ankle_lift = maxf(0.0,ankle.y-(_body.global_position.y+leg.ankle_height))
		var other: Leg = _legs[1-index]
		leg.recovery_requested = false
		if _enabled and on_floor and leg.locked and _live(leg.lock_surface):
			var support: Vector3 = leg.lock_surface.to_global(leg.local_lock)
			var support_normal: Vector3 = (leg.lock_surface.global_basis*leg.local_normal).normalized()
			var support_ankle: Vector3 = support+support_normal*(leg.ankle_height-leg.sole_offset)
			var authored_hip: Vector3 = _skeleton.to_global(_skeleton.get_bone_global_pose(leg.thigh).origin)
			var other_supports: bool = other.locked and other.grounded and is_finite(other.solved_sole_clearance) and other.solved_sole_clearance<=_body.safe_margin
			# A stale rear support may exceed the real chain reach while a
			# different source gait is blending in. Lift it at its old world
			# anchor before releasing it; never teleport a loaded support.
			leg.recovery_requested = (other_supports or allow_flight) and (ankle-support_ankle).dot(forward)>_body.safe_margin and authored_hip.distance_to(support_ankle)>leg.max_reach
		leg.recovery_lift = lerpf(leg.recovery_lift,turn_step_height if leg.recovery_requested else 0.0,alpha) if _enabled and on_floor else 0.0
		var swing: float = maxf(maxf(leg.authored_sole_lift,leg.authored_ankle_lift),leg.recovery_lift)
		var stepping: bool = false
		if moving_turn:
			var cycle: float = fposmod(_phase+float(index)*0.5,1.0)
			stepping = cycle > 0.58
			if stepping:
				swing = maxf(swing,turn_step_height*sin(PI*(cycle-0.58)/0.42))
		var swing_intent: bool = stepping or swing>minf(swing_threshold,_body.safe_margin)
		# Begin a real vertical lift at the surviving world support. The
		# horizontal release waits for the previous final native skin, not
		# an ankle proxy or a rewritten contact flag, to clear the surface.
		var still_supports: bool = leg.locked and (not is_finite(leg.solved_sole_clearance) or leg.solved_sole_clearance<=_body.safe_margin)
		var planted: bool = not swing_intent or still_supports
		leg.release_pending = swing_intent and still_supports
		# A standing foot probes its own surviving support, not the moving
		# animated ankle. Otherwise a slope or stair changes the probe height
		# and relocates a still-loaded contact to another part of the terrain.
		if leg.locked and _live(leg.lock_surface):
			leg.lock_point = leg.lock_surface.to_global(leg.local_lock)
			leg.lock_normal = (leg.lock_surface.global_basis*leg.local_normal).normalized()
		else:
			leg.locked = false
		var probe_ankle: Vector3 = leg.lock_point+leg.lock_normal*(leg.ankle_height-leg.sole_offset) if leg.locked and planted else ankle
		var valid: bool = false
		# A disabled or airborne character has no planted foot. Do not query
		# physics for a contact that the adapter cannot consume this tick.
		var query_ground: bool = _enabled and on_floor
		if leg.ray.enabled != query_ground:
			leg.ray.enabled = query_ground
		if query_ground:
			leg.ray.global_transform = Transform3D(Basis.IDENTITY,probe_ankle+Vector3.UP*probe_up)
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
			var sole_extent: float = leg.ankle_height-leg.sole_offset if planted else -_minimum_sole_projection(leg,ankle,normal)
			target = point+normal*sole_extent+Vector3.UP*(swing if swing_intent else 0.0)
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
		if valid:
			# Both planted and free targets drive the same native solver at
			# full weight. Keep every guided target geometrically reachable
			# before either ankle is clamped against the shared pelvis.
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
	var soles: Array[PackedVector3Array] = []
	if _enabled and _last_on_floor:
		soles = _posed_sole_points()
	for side: int in [0,1]:
		var leg: Leg = _legs[side]
		leg.solved_ankle = _skeleton.to_global(_skeleton.get_bone_global_pose(leg.foot).origin)
		leg.solved_sole_clearance = INF
		if leg.grounded and soles.size()==2:
			var point: Vector3 = leg.lock_point if leg.locked else leg.surface_point
			var normal: Vector3 = leg.lock_normal if leg.locked else leg.normal
			for vertex: Vector3 in soles[side]:
				leg.solved_sole_clearance = minf(leg.solved_sole_clearance,(vertex-point).dot(normal))

func get_contact(side: int) -> Dictionary:
	if not _is_bound() or side < 0 or side >= _legs.size():
		return {}
	var leg: Leg = _legs[side]
	return {"grounded":leg.grounded,"locked":leg.locked,"weight":leg.weight,
		"normal":leg.normal,"target":leg.target.global_position,"solved_ankle":leg.solved_ankle,
		"ankle_height":leg.ankle_height,"max_reach":leg.max_reach,
		"sole_offset":leg.sole_offset,"authored_sole_world_min_y":leg.authored_sole_world_min_y,
		"authored_sole_lift":leg.authored_sole_lift,"sole_vertex_count":leg.sole_points.size(),
		"solved_sole_clearance_m":leg.solved_sole_clearance,"authored_ankle_lift_m":leg.authored_ankle_lift,
		"release_pending":leg.release_pending,"recovery_lift_m":leg.recovery_lift,"recovery_requested":leg.recovery_requested,
		"surface_point":leg.surface_point,"animated_ankle":leg.animated_ankle,
		"desired_target":leg.desired_target}

func get_pelvis_offset() -> float:
	return _hip
