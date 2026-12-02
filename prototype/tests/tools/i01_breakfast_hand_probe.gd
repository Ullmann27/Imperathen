extends RefCounted
## Headless measurement of actual deformed hand vertices against the authored cup.
const CELL := .021
const GRIP_RADIUS := .018
var _rig: Skeleton3D
var _vertices: Array[Dictionary] = []
var _cup: Dictionary = {}
var _clearance_vertices: Array[Dictionary] = []
var _outside := Vector3.ZERO
var _cup_support := -INF

func _cell(at: Vector3) -> Vector3i:
	return Vector3i(floori(at.x / CELL), floori(at.y / CELL), floori(at.z / CELL))

func bind(rig: Skeleton3D, model: Node3D, cup: Node3D) -> bool:
	_rig = rig
	_vertices.clear()
	_clearance_vertices.clear()
	_cup.clear()
	_cup_support = -INF
	var hand := rig.find_bone("Hand_R")
	var shoulder := rig.find_bone("Arm_R")
	if hand < 0 or shoulder < 0:
		return false
	_outside = rig.to_global(rig.get_bone_global_pose(shoulder).origin) - cup.global_position
	_outside.y = 0.0
	if _outside.length_squared() <= .001:
		return false
	_outside = _outside.normalized()
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if piece.skin == null or piece.mesh == null:
			continue
		var ids: PackedInt32Array = []
		var names: PackedByteArray = []
		var inverse: Array[Transform3D] = []
		for group in piece.skin.get_bind_count():
			var id := piece.skin.get_bind_bone(group)
			if id < 0:
				id = rig.find_bone(piece.skin.get_bind_name(group))
			ids.append(id)
			inverse.append(piece.skin.get_bind_pose(group))
			var ancestor := id
			while ancestor >= 0 and ancestor != hand:
				ancestor = rig.get_bone_parent(ancestor)
			names.append(1 if ancestor == hand else 0)
		for surface in piece.mesh.get_surface_count():
			var arrays := piece.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if vertices.is_empty() or not arrays[Mesh.ARRAY_BONES] is PackedInt32Array or not arrays[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
				continue
			var bonds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var amount := roundi(float(bonds.size()) / float(vertices.size()))
			if amount not in [4,8] or bonds.size() != amount * vertices.size() or weights.size() != bonds.size():
				return false
			var has_hand_weight := PackedByteArray()
			has_hand_weight.resize(vertices.size())
			for n in vertices.size():
				var score := 0.0
				for w in amount:
					var k := n * amount + w
					if bonds[k] < 0 or bonds[k] >= ids.size() or (weights[k] > 0.0 and ids[bonds[k]] < 0):
						return false
					if names[bonds[k]] != 0:
						score += weights[k]
				has_hand_weight[n] = 1 if score > 0.000001 else 0
				if score < .65:
					continue
				var influences: Array[Dictionary] = []
				for w in amount:
					var k := n * amount + w
					if weights[k] > 0.0:
						var b := bonds[k]
						influences.append({"bone":ids[b],"local":inverse[b] * vertices[n],"weight":weights[k]})
				_vertices.append({"binds":influences})
			# For exterior separation include all vertices of triangles with
			# any hand weight, not only the sparse majority-hand samples.
			var marked := has_hand_weight.duplicate()
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var total := indices.size() if not indices.is_empty() else vertices.size()
			if total % 3 != 0:
				return false
			for i in range(0,total,3):
				var a := indices[i] if not indices.is_empty() else i
				var b := indices[i+1] if not indices.is_empty() else i+1
				var c := indices[i+2] if not indices.is_empty() else i+2
				if mini(a,mini(b,c)) < 0 or maxi(a,maxi(b,c)) >= vertices.size():
					return false
				if has_hand_weight[a] or has_hand_weight[b] or has_hand_weight[c]:
					marked[a] = 1
					marked[b] = 1
					marked[c] = 1
			for n in vertices.size():
				if not marked[n]:
					continue
				var bindings: Array[Dictionary] = []
				for w in amount:
					var wi := n*amount+w
					var joint: int = bonds[wi]
					if weights[wi] > 0.0:
						bindings.append({"bone":ids[joint],"local":inverse[joint]*vertices[n],"weight":weights[wi]})
				if bindings.is_empty():
					return false
				_clearance_vertices.append({"binds":bindings})
	for piece: MeshInstance3D in cup.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null:
			continue
		for surface in piece.mesh.get_surface_count():
			var array := piece.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = array[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				var at := piece.to_global(vertex)
				_cup_support = maxf(_cup_support, at.dot(_outside))
				if at.y - cup.global_position.y < .025:
					continue # The underside does not count as a grasp.
				var cell := _cell(at)
				if not _cup.has(cell):
					_cup[cell] = PackedVector3Array()
				_cup[cell].append(at)
	return (_vertices.size() >= 16 and _clearance_vertices.size() >= 16
		and not _cup.is_empty() and is_finite(_cup_support))


## Sufficient separator at a sampled pose, not a penetration-depth query.
## Negative cannot clear the pose; positive is not evidence of a grasp.
func exterior_clearance_m() -> float:
	if not is_finite(_cup_support) or _clearance_vertices.is_empty():
		return -INF
	var pose: Array[Transform3D] = []
	for i in _rig.get_bone_count():
		pose.append(_rig.global_transform * _rig.get_bone_global_pose(i))
	var least := INF
	for vertex: Dictionary in _clearance_vertices:
		var at := Vector3.ZERO
		for binding: Dictionary in vertex.binds:
			at += (pose[binding.bone] * Vector3(binding.local)) * float(binding.weight)
		least = minf(least, at.dot(_outside) - _cup_support)
	return least

func measure() -> Dictionary:
	var pose: Array[Transform3D] = []
	for i in _rig.get_bone_count():
		pose.append(_rig.global_transform * _rig.get_bone_global_pose(i))
	var close_count := 0
	var min_distance := INF
	for vertex: Dictionary in _vertices:
		var at := Vector3.ZERO
		for binding: Dictionary in vertex.binds:
			at += (pose[binding.bone] * Vector3(binding.local)) * float(binding.weight)
		var centre := _cell(at)
		var distance := INF
		for dx in range(-1,2):
			for dy in range(-1,2):
				for dz in range(-1,2):
					var key := centre + Vector3i(dx,dy,dz)
					if not _cup.has(key):
						continue
					for sample: Vector3 in _cup[key]:
						distance = minf(distance, at.distance_to(sample))
		min_distance = minf(min_distance,distance)
		if distance <= GRIP_RADIUS:
			close_count += 1
	return {"near_vertices":close_count, "minimum_sample_distance_m":min_distance, "hand_vertices":_vertices.size()}

# Opt-in rehearsal solve. Preserve both original bone lengths, the seat pose
# and the actual ceramic cup. No wrist translation or cup teleport is written.
func solve_right_reach(cup: Node3D, blend: float, lean_degrees := 0.0) -> bool:
	if not is_instance_valid(_rig):
		return false
	var original: Array[Transform3D] = []
	for bone in _rig.get_bone_count():
		original.append(_rig.get_bone_pose(bone))
	if _try_right_reach(cup, blend, lean_degrees):
		return true
	for bone in original.size():
		if not _rig.get_bone_pose(bone).is_equal_approx(original[bone]):
			_rig.set_bone_pose(bone, original[bone])
	return false

func _try_right_reach(cup: Node3D, blend: float, lean_degrees: float) -> bool:
	if _vertices.is_empty() or blend <= .0:
		return false
	var upper := _rig.find_bone("Arm_R")
	var lower := _rig.find_bone("Forearm_R")
	var hand := _rig.find_bone("Hand_R")
	if mini(upper, mini(lower,hand)) < 0 or _rig.get_bone_parent(lower) != upper or _rig.get_bone_parent(hand) != lower:
		return false
	var spine := _rig.find_bone("Spine")
	if spine >= 0 and lean_degrees > 0.0:
		var spine_pose := _rig.get_bone_global_pose(spine)
		var up := (_rig.global_basis.inverse()*Vector3.UP).normalized()
		var forward := _rig.to_local(cup.global_position) - spine_pose.origin
		forward -= up*forward.dot(up)
		if forward.length_squared() > .001:
			var tilt_axis := up.cross(forward.normalized()).normalized()
			spine_pose.basis = Basis(tilt_axis,deg_to_rad(clampf(lean_degrees,0.0,18.0))*blend)*spine_pose.basis
			_rig.set_bone_global_pose(spine,spine_pose)
	var a := _rig.get_bone_global_pose(upper).origin
	var b := _rig.get_bone_global_pose(lower).origin
	var c := _rig.get_bone_global_pose(hand).origin
	var wide := (a-b).length()
	var long := (b-c).length()
	if minf(wide,long) < .05:
		return false
	var side := _rig.to_global(a) - cup.global_position
	side.y = 0.0
	if side.length_squared() < .001:
		return false
	side = side.normalized()
	var desired := cup.global_position + Vector3.UP * .09 + side * .09
	var contact := Vector3.INF
	var nearest := INF
	for cell: Vector3i in _cup:
		for sample: Vector3 in _cup[cell]:
			var score := sample.distance_squared_to(desired)
			if score < nearest:
				nearest = score
				contact = sample
	if not contact.is_finite():
		return false
	# Guide comes from the actual mesh around the palm, not the wrist origin.
	var initial := _rig.get_bone_global_pose(hand)
	var guide := Vector3.ZERO
	var count := 0
	for point: Dictionary in _vertices:
		var skin_position := Vector3.ZERO
		for binding: Dictionary in point.binds:
			skin_position += (_rig.get_bone_global_pose(binding.bone) * Vector3(binding.local)) * float(binding.weight)
		var offset := skin_position - c
		var length := offset.length()
		if length > .045 and length < .105:
			guide += offset
			count += 1
	if count < 10:
		return false
	guide /= float(count)
	var local_guide := initial.basis.inverse() * guide
	var target_world := contact + side * guide.length()
	var full_target := _rig.to_local(target_world)
	var wish := c.lerp(full_target,clampf(blend,0.0,1.0))
	var direction := wish - a
	if direction.length_squared() < .001:
		return false
	var d := clampf(direction.length(), absf(wide-long)+.015, wide+long-.012)
	var axis := direction.normalized()
	var old_elbow := b - a
	var pole := old_elbow - old_elbow.dot(axis) * axis
	if pole.length_squared() < .0001:
		pole = Vector3.DOWN - Vector3.DOWN.dot(axis) * axis
	if pole.length_squared() < .0001:
		return false
	var along := (wide*wide - long*long + d*d) / (2.0*d)
	var elbow := a + along*axis + pole.normalized() * sqrt(maxf(0.0,wide*wide-along*along))
	var wrist := a + axis*d
	if not _rotate_bone_to(upper, b-a, elbow-a, 1.0, 1.80):
		return false
	var now_lower := _rig.get_bone_global_pose(lower).origin
	var now_hand := _rig.get_bone_global_pose(hand)
	if not _rotate_bone_to(lower, now_hand.origin-now_lower,wrist-now_lower,1.0,1.95):
		return false
	now_hand = _rig.get_bone_global_pose(hand)
	return _rotate_bone_to(hand,now_hand.basis*local_guide,_rig.to_local(contact)-now_hand.origin,blend,1.05)

func _rotate_bone_to(bone: int, from: Vector3, to: Vector3, fraction: float, limit: float) -> bool:
	if from.length_squared() < 0.000001 or to.length_squared() < 0.000001:
		return false
	var q := Quaternion(from.normalized(),to.normalized())
	var angle := q.get_angle()
	if not is_finite(angle) or angle > limit and bone != _rig.find_bone("Hand_R"):
		return false
	var pose := _rig.get_bone_global_pose(bone)
	var strength := minf(1.0,limit/maxf(.0001,angle))*fraction
	pose.basis = Basis(Quaternion.IDENTITY.slerp(q,strength)) * pose.basis
	_rig.set_bone_global_pose(bone,pose)
	return true
