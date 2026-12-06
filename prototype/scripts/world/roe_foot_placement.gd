extends RefCounted
## Ground the four distal chains of the original roe on curved forest trails.
## Rotations preserve the segment lengths and the imported orientation of each hoof.
const Ground := preload("res://scripts/world/regional_terrain.gd")
const CHAINS := [
	["frontUpr.L", "frontLwr.L", "frontHorselink.L"],
	["frontUpr.R", "frontLwr.R", "frontHorselink.R"],
	["rearLeg.L_02", "rearLwr.L", "rearFoot.L"],
	["rearLeg.R_02", "rearLwr.R", "rearLeg.R_04"],
]

var rig: Skeleton3D
var legs: Array = []
var roots := PackedInt32Array()
var original := PackedVector4Array()
var last_clip := ""
var last_position := Vector3.ZERO
var brook_source_z := -95.0

func ground_height(p: Vector2) -> float:
	if Ground.AuthoredGround.PLANE.has_point(p):
		return Ground.AuthoredGround.walk_height(p,brook_source_z,false)
	return Ground.surface_height(p)


func bind(actor: Node3D) -> bool:
	var skeletons := actor.find_children("*", "Skeleton3D", true, false)
	var meshes := actor.find_children("*", "MeshInstance3D", true, false)
	if skeletons.size() != 1 or meshes.size() != 1:
		return false
	rig = skeletons[0]
	var mesh: MeshInstance3D = meshes[0]
	if not mesh.skin or not mesh.mesh or mesh.mesh.get_surface_count() != 1:
		return false
	for names: Array in CHAINS:
		var joints := PackedInt32Array()
		for bone: String in names:
			var joint := rig.find_bone(bone)
			if joint < 0:
				return false
			joints.append(joint)
			roots.append(joint)
		legs.append({"chain": joints, "points": {}, "surface": [], "count": 0, "anchor": null})
	var arrays := mesh.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if positions.is_empty():
		return false
	var stride := int(binds.size() / positions.size())
	for i in positions.size():
		var vertex := positions[i]
		if vertex.y > .045:
			continue
		var leg: Dictionary = legs[(0 if vertex.x > 0 else 1) + (0 if vertex.z > 0 else 2)]
		leg.count += 1
		var influences := []
		for k in stride:
			var slot := i * stride + k
			var w := weights[slot]
			if w <= .00001:
				continue
			var bind_index := binds[slot]
			var label := mesh.skin.get_bind_name(bind_index)
			var joint := (
				rig.find_bone(label)
				if not label.is_empty()
				else mesh.skin.get_bind_bone(bind_index)
			)
			if joint < 0:
				return false
			var local := mesh.skin.get_bind_pose(bind_index) * vertex
			var sum: Vector4 = leg.points.get(joint, Vector4.ZERO)
			leg.points[joint] = sum + Vector4(local.x * w, local.y * w, local.z * w, w)
			influences.append([joint, local, w])
		leg.surface.append(influences)
	for leg: Dictionary in legs:
		if leg.count < 20:
			return false
	return true


func restore() -> void:
	for i in original.size():
		var q := original[i]
		rig.set_bone_pose_rotation(roots[i], Quaternion(q.x, q.y, q.z, q.w))
	original.clear()


func _center(leg: Dictionary) -> Vector3:
	var center := Vector3.ZERO
	for joint: int in leg.points:
		var xf := rig.get_bone_global_pose(joint)
		var sum: Vector4 = leg.points[joint]
		center += xf.basis * Vector3(sum.x, sum.y, sum.z) + xf.origin * sum.w
	return center / float(leg.count)


func _rotate(joint: int, rotation: Basis) -> void:
	var local := rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis.inverse() * rotation
	rig.set_bone_pose_rotation(joint, local.orthonormalized().get_rotation_quaternion())


func _solve(chain: PackedInt32Array, error: Vector3) -> void:
	var a := rig.get_bone_global_pose(chain[0])
	var b := rig.get_bone_global_pose(chain[1])
	var c := rig.get_bone_global_pose(chain[2])
	var target := c.origin + error
	var d := a.origin.direction_to(target)
	var upper := a.origin.distance_to(b.origin)
	var lower := b.origin.distance_to(c.origin)
	var length := clampf(
		a.origin.distance_to(target), absf(upper - lower) + .0001, upper + lower - .0001
	)
	var along := (length * length + upper * upper - lower * lower) / (2 * length)
	var bend := (b.origin - a.origin).slide(d).normalized()
	var knee := a.origin + d * along + bend * sqrt(maxf(0, upper * upper - along * along))
	var first := Quaternion(a.origin.direction_to(b.origin), a.origin.direction_to(knee))
	_rotate(chain[0], Basis(first) * a.basis)
	b = rig.get_bone_global_pose(chain[1])
	var distal := rig.get_bone_global_pose(chain[2])
	var second := Quaternion(b.origin.direction_to(distal.origin), b.origin.direction_to(target))
	_rotate(chain[1], Basis(second) * b.basis)
	_rotate(chain[2], c.basis)


func _floor_gap(leg: Dictionary, up: Vector3) -> float:
	var transforms := {}
	for joint: int in leg.points:
		transforms[joint] = rig.global_transform * rig.get_bone_global_pose(joint)
	var middle := rig.to_global(_center(leg))
	var floor_point := Vector3(
		middle.x, ground_height(Vector2(middle.x, middle.z)), middle.z
	)
	var gap := INF
	for influences: Array in leg.surface:
		var point := Vector3.ZERO
		for influence: Array in influences:
			point += (
				((transforms[influence[0]] as Transform3D) * (influence[1] as Vector3))
				* float(influence[2])
			)
		gap = minf(gap, (point - floor_point).dot(up) / up.y)
	return gap


func plant(actor: Node3D, clip: String, soles: Array, desired: PackedFloat32Array) -> void:
	if last_clip != clip or last_position.distance_squared_to(actor.global_position) > 1.0:
		for leg: Dictionary in legs:
			leg.anchor = null
	last_clip = clip
	last_position = actor.global_position
	for bone in roots:
		var q := rig.get_bone_pose_rotation(bone)
		original.append(Vector4(q.x, q.y, q.z, q.w))
	for h in legs.size():
		var leg: Dictionary = legs[h]
		var at := rig.to_global(_center(leg))
		var sole := actor.to_global(Vector3(soles[h]))
		var gap := sole.y - ground_height(Vector2(sole.x, sole.z))
		var clearance := desired[h]
		if clearance > .1 and gap > .075:
			leg.anchor = null
			continue
		var actual_gap := _floor_gap(leg, actor.global_basis.y)
		if leg.anchor == null and clearance < .025:
			leg.anchor = Vector2(at.x, at.z)
		var pin := Vector2(at.x, at.z)
		if leg.anchor != null:
			pin = leg.anchor
		var influence := 1.0 - smoothstep(.03, .095, minf(clearance, actual_gap))
		var destination := at.lerp(Vector3(pin.x, at.y, pin.y), influence)
		for _pass in 3:
			var current := rig.to_global(_center(leg))
			var target := Vector3(destination.x, current.y + clearance - actual_gap, destination.z)
			var delta := rig.to_local(target) - _center(leg)
			if delta.length_squared() < .00000025:
				break
			_solve(leg.chain, delta)
			actual_gap = _floor_gap(leg, actor.global_basis.y)
		if clearance > .095 and actual_gap > .025:
			leg.anchor = null
