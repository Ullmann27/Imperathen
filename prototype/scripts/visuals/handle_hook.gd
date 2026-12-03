extends RefCounted
## A hand with real finger joints carries a hanging load by its handle.
##
## The four fingers close to a hook and the handle is laid into it where the
## skin of the fingers bears it: between knuckles and fingertips the handle's
## own line is raised out of the curled fingers until its surface is clear of
## the skin, and it rests where that is lowest. That place is measured on the
## figure's own triangles, once per model, and kept in the hand joint's
## space. A hand without finger joints has no hook (fits() is false); nothing
## is closed on its behalf.
##
## What this does not do: a hand whose four fingers are one piece of surface
## closes as a whole, so it cannot follow a handle that is bowed. Such a
## handle bears on the outer fingers and stands clear of the middle ones
## (tests/resident_basket_grip_test.gd measures both).

const FINGERS := ["Index", "Middle", "Ring", "Pinky"]
## Bend of a finger's first, second and third joint toward the palm, within
## what hand_care.gd lets a finger do.
const HOOK_DEG := {1: 25.0, 2: 70.0, 3: 35.0}
const THUMB_DEG := -8.0
## Where the hooked hand points, for a figure that looks along +Z: fingers
## down and a little forward, the palm toward the body. The knuckles then lie
## level, left to right, and so does the handle.
const FINGERS_TO := Vector3(0.0, -0.87, 0.5)
const PALM_TO := Vector3(0.0, -0.5, -0.87)
## Between knuckles and fingertips the handle is tried every few
## millimetres and raised out of the fingers by at most this much.
const STEP_M := 0.006
const RAISE_M := 0.045

## model path and side -> the handle's middle in the hand joint's own space.
static var _crooks := {}
## scene path -> {"line": PackedVector3Array, "radius": float, "middle": Vector3}
static var _handles := {}


static func _word(side: String) -> String:
	return "Left" if side == "L" else "Right"


static func fits(skeleton: Skeleton3D, side: String = "L") -> bool:
	if not is_instance_valid(skeleton) or skeleton.find_bone("Hand_" + side) < 0:
		return false
	var word := _word(side)
	# Some named Meshy residents lack an intermediate or outside finger
	# joint. The exact skin-to-handle solver addresses every one of these.
	for joint: String in ["Middle1", "Middle2", "Middle3", "Thumb1", "Index1", "Pinky1"]:
		if skeleton.find_bone(word + "Hand" + joint) < 0:
			return false
	return true


## The resting hand in the skeleton's space: x along the fingers, y the way
## the palm faces, z across the knuckles.
static func rest_frame(skeleton: Skeleton3D, side: String) -> Basis:
	var word := _word(side)
	var wrist := skeleton.get_bone_global_rest(skeleton.find_bone("Hand_" + side)).origin
	var fingers := (skeleton.get_bone_global_rest(skeleton.find_bone(word + "HandMiddle1")).origin - wrist).normalized()
	var to_thumb := skeleton.get_bone_global_rest(skeleton.find_bone(word + "HandThumb1")).origin - wrist
	to_thumb = (to_thumb - fingers * to_thumb.dot(fingers)).normalized()
	var palm := to_thumb.cross(fingers) if wrist.x < 0.0 else fingers.cross(to_thumb)
	return Basis(fingers, palm, fingers.cross(palm)).orthonormalized()


## The turn, in the skeleton's space, that brings the resting hand to the hook.
static func turn(skeleton: Skeleton3D, side: String) -> Basis:
	var fingers := FINGERS_TO.normalized()
	var palm := (PALM_TO - fingers * PALM_TO.dot(fingers)).normalized()
	return Basis(fingers, palm, fingers.cross(palm)).orthonormalized() * rest_frame(skeleton, side).inverse()


## Closes the four fingers to a hook and lays the thumb over it.
static func close(skeleton: Skeleton3D, side: String) -> void:
	var word := _word(side)
	var palm := rest_frame(skeleton, side).y
	for finger: String in FINGERS + ["Thumb"]:
		for joint: int in HOOK_DEG:
			var bone := skeleton.find_bone("%sHand%s%d" % [word, finger, joint])
			if bone < 0:
				continue
			var rest := skeleton.get_bone_global_rest(bone)
			var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).origin
			var next := skeleton.find_bone("%sHand%s%d" % [word, finger, joint + 1])
			var along := (skeleton.get_bone_global_rest(next).origin - rest.origin) if next >= 0 else (rest.origin - parent)
			var axis := along.normalized().cross(palm)
			if axis.length_squared() < 0.0001:
				continue
			var own := (rest.basis.orthonormalized().inverse() * axis.normalized()).normalized()
			var degrees := THUMB_DEG if finger == "Thumb" else float(HOOK_DEG[joint])
			skeleton.set_bone_pose_rotation(bone, (skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(own, deg_to_rad(degrees))).normalized())


## The handle of a carried thing, read from its own surface: the part above
## `from_height` (in the thing's own metres) around its middle, as points on
## the handle's centre line, its radius and the middle of the line.
static func handle(prop: Node3D, key: String, from_height: float, half_width: float) -> Dictionary:
	if _handles.has(key):
		return _handles[key]
	var bins := {}
	var inverse := prop.global_transform.affine_inverse()
	for instance: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		if instance.mesh == null:
			continue
		for surface in instance.mesh.get_surface_count():
			var vertices: PackedVector3Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				var point := inverse * (instance.global_transform * vertex)
				if point.y < from_height or absf(point.x) > half_width:
					continue
				var bin := int(round(point.x / 0.01))
				var seen: Array = bins.get(bin, [point.y, point.y, point.z, point.z])
				bins[bin] = [minf(seen[0], point.y), maxf(seen[1], point.y), minf(seen[2], point.z), maxf(seen[3], point.z)]
	var line := PackedVector3Array()
	var radius := 0.0
	var keys := bins.keys()
	keys.sort()
	for bin: int in keys:
		var seen: Array = bins[bin]
		line.append(Vector3(bin * 0.01, (seen[0] + seen[1]) * 0.5, (seen[2] + seen[3]) * 0.5))
		radius = maxf(radius, maxf(seen[1] - seen[0], seen[3] - seen[2]) * 0.5)
	var middle := line[line.size() / 2] if not line.is_empty() else Vector3.ZERO
	_handles[key] = {"line": line, "radius": radius, "middle": middle}
	return _handles[key]


## Triangles of one hand in the skeleton's space, in the pose it has now:
## every triangle whose corners all move with the hand or its fingers.
static func hand_triangles(body: Node, skeleton: Skeleton3D, side: String) -> PackedVector3Array:
	var word := _word(side)
	var triangles := PackedVector3Array()
	for instance: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := instance.mesh as ArrayMesh
		if mesh == null or instance.skin == null:
			continue
		var bind := {}
		for index in instance.skin.get_bind_count():
			var name := instance.skin.get_bind_name(index)
			var bone := skeleton.find_bone(name) if not name.is_empty() else instance.skin.get_bind_bone(index)
			var bone_name := skeleton.get_bone_name(bone) if bone >= 0 else ""
			bind[index] = [skeleton.get_bone_global_pose(bone) * instance.skin.get_bind_pose(index) if bone >= 0 else Transform3D(), bone_name.begins_with(word + "Hand") or bone_name in ["Hand_" + side, "Palm_" + side, "Thumb_" + side, "FingerCurl_" + side]]
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var per := bones.size() / maxi(vertices.size(), 1)
			var posed := {}
			var count := indices.size() if not indices.is_empty() else vertices.size()
			for corner in range(0, count - 2, 3):
				var points: Array[Vector3] = []
				for offset in 3:
					var vertex := indices[corner + offset] if not indices.is_empty() else corner + offset
					if not posed.has(vertex):
						var share := 0.0
						var point := Vector3.ZERO
						for slot in per:
							var weight := weights[vertex * per + slot]
							if weight <= 0.0:
								continue
							var entry: Array = bind[bones[vertex * per + slot]]
							point += ((entry[0] as Transform3D) * vertices[vertex]) * weight
							if entry[1]:
								share += weight
						posed[vertex] = point if share >= 0.5 else null
					if posed[vertex] == null:
						break
					points.append(posed[vertex])
				if points.size() == 3:
					triangles.append_array(points)
	return triangles


## Nearest point of a triangle to a point (Ericson, Real-Time Collision Detection 5.1.5).
static func nearest_on_triangle(point: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := point - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := point - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := point - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var denominator := 1.0 / (va + vb + vc)
	return a + ab * (vb * denominator) + ac * (vc * denominator)


## Least distance from any of the points to the triangles.
static func clearance(points: PackedVector3Array, triangles: PackedVector3Array) -> float:
	var least := INF
	for point: Vector3 in points:
		for corner in range(0, triangles.size(), 3):
			least = minf(least, point.distance_squared_to(nearest_on_triangle(point, triangles[corner], triangles[corner + 1], triangles[corner + 2])))
	return sqrt(least)


## Where the handle's middle comes to rest in the hook, in the skeleton's
## space. `line`: the handle's centre line about its middle, in the skeleton's
## metres and directions; `radius`: its thickness there. Between the knuckles
## and the fingertips the handle is raised out of the curled fingers until
## its surface is clear of the skin; it rests where that is lowest.
static func crook(skeleton: Skeleton3D, body: Node, side: String, key: String, line: PackedVector3Array, radius: float) -> Vector3:
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("Hand_" + side))
	var cache := "%s|%s" % [key, side]
	if _crooks.has(cache):
		return hand * (_crooks[cache] as Vector3)
	var word := _word(side)
	# The middle finger's joints and tip: the hook seen from the side.
	var chain: Array[Vector3] = []
	for joint in [1, 2, 3]:
		chain.append(skeleton.get_bone_global_pose(skeleton.find_bone("%sHandMiddle%d" % [word, joint])).origin)
	var last := skeleton.find_bone(word + "HandMiddle3")
	var rest := skeleton.get_bone_global_rest(last)
	chain.append(skeleton.get_bone_global_pose(last) * (rest.affine_inverse() * (rest.origin * 2.0 - skeleton.get_bone_global_rest(skeleton.get_bone_parent(last)).origin)))
	var index := skeleton.get_bone_global_pose(skeleton.find_bone(word + "HandIndex1")).origin
	var pinky := skeleton.get_bone_global_pose(skeleton.find_bone(word + "HandPinky1")).origin
	var across := (pinky - index).normalized()
	var back := chain[3] - chain[0]
	back -= across * back.dot(across)
	back.y = 0.0
	var depth := back.length()
	var middle_x := (index.x + pinky.x) * 0.5
	var near := PackedVector3Array()
	var all := hand_triangles(body, skeleton, side)
	for corner in range(0, all.size(), 3):
		var centre := (all[corner] + all[corner + 1] + all[corner + 2]) / 3.0
		if absf(centre.y - chain[1].y) < RAISE_M + 0.03:
			near.append_array([all[corner], all[corner + 1], all[corner + 2]])
	var at := Vector3.INF
	if depth > radius * 2.0 and not near.is_empty():
		back /= depth
		var steps := maxi(int((depth - radius * 2.0) / STEP_M), 1)
		for step in steps + 1:
			var along := radius + (depth - radius * 2.0) * float(step) / float(steps)
			# The finger's own height under this place: the lower of its joints there.
			var floor_y := INF
			for link in 3:
				var from := (chain[link] - chain[0]).dot(back)
				var to := (chain[link + 1] - chain[0]).dot(back)
				if along >= minf(from, to) - 0.0001 and along <= maxf(from, to) + 0.0001:
					floor_y = minf(floor_y, lerpf(chain[link].y, chain[link + 1].y, clampf((along - from) / (to - from) if absf(to - from) > 0.0001 else 0.0, 0.0, 1.0)))
			if not is_finite(floor_y):
				continue
			var base := Vector3(middle_x, floor_y, chain[0].z) + back * along
			# From inside the finger the handle first meets the skin above it, then comes clear of it.
			var raised := 0.0
			var met := false
			while raised <= RAISE_M:
				if _clear(line, near, base + Vector3.UP * raised) <= radius:
					met = true
				elif met:
					break
				raised += 0.003
			if raised > RAISE_M:
				continue
			# Settle with the whole handle, to a fifth of a millimetre.
			var low := maxf(raised - 0.003, 0.0)
			var high := raised
			while _clear(line, near, base + Vector3.UP * high) <= radius and high <= RAISE_M:
				low = high
				high += 0.002
			if high > RAISE_M:
				continue
			while high - low > 0.0002:
				var half := (low + high) * 0.5
				if _clear(line, near, base + Vector3.UP * half) > radius:
					high = half
				else:
					low = half
			if not at.is_finite() or base.y + high < at.y:
				at = base + Vector3.UP * high
	if not at.is_finite():
		# No hook the handle goes into: it stays at the fingers' middle joints, and the check says so.
		at = chain[1]
	_crooks[cache] = hand.affine_inverse() * at
	return at


static func _clear(line: PackedVector3Array, triangles: PackedVector3Array, at: Vector3) -> float:
	var moved := PackedVector3Array()
	moved.resize(line.size())
	for point in line.size():
		moved[point] = at + line[point]
	return clearance(moved, triangles)
