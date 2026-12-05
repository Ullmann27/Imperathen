extends RefCounted
## Hand grip. The fifteen-bone actor gets one local skin-space morph; original
## face/age shapes and the shared source meshes stay intact. A rig that owns
## palm, finger and thumb joints closes each hand on those joints instead.

## Finger bend about the joint's own X axis, in degrees from the modelled rest
## (a loosely curled hand): flat open, hanging loose, closed fist.
## BEND is the sense that closes each hand: its modelled fingers already curl
## toward that side of the joint (hand space Z), measured on the mesh of the
## armoured original youth, whose right hand holds a sword. The civil youth's
## right hand is the mirrored left hand (rebuild_youth_civil_arms.py): a
## mirror at the body's middle keeps a bend about X, so both of his hands
## close in the same sense. `bend()` therefore measures the bound model once;
## BEND is only the fallback for a hand without finger skin.
const BEND := {"L": -1.0, "R": 1.0}
const FLAT_DEGREES := -60.0
const LOOSE_DEGREES := -12.0
const FIST_DEGREES := 46.0
## A handle thicker than this is not enclosed by a fist: the palm lies on one
## of its faces and the fingers reach over the next (measured on the original
## youth: fingers 5.5 cm long, palm surface 2.4 cm in front of the hand joint).
const THICK_SPAN := 0.028
const THICK_CLOSURE := 0.5
## Share of the finger bend that palm and thumb follow.
const FINGER_FLEXION := {"Palm": 0.2, "FingerCurl": 1.0, "Thumb": 0.5}
const HandleHook := preload("res://scripts/visuals/handle_hook.gd")
## The Meshy village boy (05.12.2026) has Meshy's own finger chains
## (Left/RightHand Index, Middle, Ring, Pinky, Thumb 1-3), straight in the
## rest pose. Only while he holds something (engaged) are they closed on it,
## within hand_care.gd's limits; otherwise Meshy's clips keep his fingers.
const MESHY_PREFIX := "res://assets/meshy/characters/story_player_youth_"
const MESHY_FINGERS := ["Index", "Middle", "Ring", "Pinky"]
## Bend toward the palm per finger joint (1 knuckle, 2 middle, 3 outer), in
## degrees from the straight rest: closed around a thin handle, and hanging
## loose. Flat open is the rest.
const MESHY_FIST := {1: 62.0, 2: 80.0, 3: 50.0}
const MESHY_LOOSE := {1: 10.0, 2: 14.0, 3: 8.0}
const MESHY_THUMB_FIST := {1: 18.0, 2: 22.0, 3: 18.0}

static var _cache := {}
static var _bend_cache := {}
var _bend := {}
var _targets: Array[Dictionary] = []
var _skeleton: Skeleton3D
var _joints := {}
var _sides := Vector2(0.18, 0.18)
var _grip_centre := {}
var _palm_centre := {}
var _knuckles := {}
var _civil_youth := false
var _meshy := false
## Set by the holder only while a hand really holds something; a Meshy hand
## closes its fingers only then (see MESHY_PREFIX).
var engaged := false
## Thickness of what the left and right hand hold, in metres.
var spans := Vector2.ZERO
## Least closure per hand (left, right) while something is held in it.
var held := Vector2(-1.0, -1.0)


func bind(model: Node3D, asset_path: String) -> void:
	_civil_youth = asset_path.begins_with("res://assets/characters/hero_meshy_italia_civil_")
	_targets.clear()
	_joints.clear()
	_grip_centre.clear()
	_palm_centre.clear()
	_knuckles.clear()
	_skeleton = null
	_meshy = false
	for found: Node in model.find_children("*", "Skeleton3D", true, false):
		var skeleton := found as Skeleton3D
		if asset_path.begins_with(MESHY_PREFIX) and _bind_meshy(skeleton):
			break
		if skeleton.find_bone("FingerCurl_L") < 0 or skeleton.find_bone("FingerCurl_R") < 0:
			continue
		_skeleton = skeleton
		for side: String in ["L", "R"]:
			var bend_key := asset_path + ":" + side
			if not _bend_cache.has(bend_key):
				_bend_cache[bend_key] = _measure_bend(model, skeleton, side)
			_bend[side] = _bend_cache[bend_key]
			var joints := {}
			for joint: String in FINGER_FLEXION:
				var bone := skeleton.find_bone("%s_%s" % [joint, side])
				if bone >= 0:
					joints[joint] = {"bone": bone, "rest": skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()}
			_joints[side] = joints
			# Where a closed hand holds a handle: in the crook between palm
			# and bent fingers, just behind the knuckle line. A bearing hand
			# meets its load with the middle of the palm.
			var knuckles := skeleton.get_bone_rest(skeleton.find_bone("FingerCurl_" + side))
			var fingers := knuckles.basis.orthonormalized()
			var along := fingers * Vector3.UP
			var inward := fingers * Vector3(0, 0, bend(side))
			_grip_centre[side] = knuckles.origin + along * 0.030 + inward * 0.028
			_palm_centre[side] = knuckles.origin - along * 0.013 + inward * 0.044
			_knuckles[side] = {"origin": knuckles.origin, "along": along, "inward": inward}
		break
	if is_instance_valid(_skeleton):
		set_sides(_sides.x, _sides.y)
	if not asset_path.begins_with("res://assets/characters/hero_quality_"):
		return
	var level := asset_path.get_file().trim_prefix("hero_quality_").trim_suffix(".glb")
	var path := "res://assets/characters/hero_hand_grip_%s.res" % level
	if not ResourceLoader.exists(path):
		return
	var authored := load(path)
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(instance.name) != "HeroBody" or not instance.mesh is ArrayMesh:
			continue
		var source := instance.mesh as ArrayMesh
		var key := source.get_instance_id()
		var mesh: ArrayMesh
		if _cache.has(key):
			mesh = (_cache[key] as WeakRef).get_ref() as ArrayMesh
		if mesh == null:
			mesh = _with_grip(source, authored)
			_cache[key] = weakref(mesh)
		var weights := PackedFloat32Array()
		for shape in source.get_blend_shape_count():
			weights.append(instance.get_blend_shape_value(shape))
		instance.mesh = mesh
		for shape in weights.size():
			instance.set_blend_shape_value(shape, weights[shape])
		_targets.append({"mesh": instance, "index": mesh.get_blend_shape_count() - 1})
	set_grip(0.18)


func set_grip(amount: float) -> void:
	for target: Dictionary in _targets:
		if is_instance_valid(target.mesh):
			target.mesh.set_blend_shape_value(target.index, clampf(amount, 0.0, 1.0))
	set_sides(amount, amount)


func jointed() -> bool:
	return is_instance_valid(_skeleton) and not _joints.is_empty()


## Finger bend for a closure: -1 flat open, 0 hanging loose, 1 closed.
static func closure_degrees(closure: float) -> float:
	return lerpf(LOOSE_DEGREES, FIST_DEGREES, closure) if closure >= 0.0 else lerpf(LOOSE_DEGREES, FLAT_DEGREES, -closure)


## How far a hand closes on a handle of this thickness.
static func wrap_closure(span: float) -> float:
	return THICK_CLOSURE if span >= THICK_SPAN else 1.0


static func degrees_closure(degrees: float) -> float:
	return inverse_lerp(LOOSE_DEGREES, FIST_DEGREES, degrees) if degrees >= LOOSE_DEGREES else -inverse_lerp(LOOSE_DEGREES, FLAT_DEGREES, degrees)


## Closure of the left and right hand: -1 flat open, 0 hanging loose, 1 closed
## around what it holds. The animation rewrites these joints on every advance;
## call this after it.
func set_sides(left: float, right: float) -> void:
	_sides = Vector2(clampf(maxf(left, held.x), -1.0, 1.0), clampf(maxf(right, held.y), -1.0, 1.0))
	if not jointed():
		return
	if _meshy:
		if engaged:
			_close_meshy()
		return
	for side: String in _joints:
		var closure := _sides.x if side == "L" else _sides.y
		if closure > 0.0:
			closure *= wrap_closure(spans.x if side == "L" else spans.y)
		var degrees := closure_degrees(closure) * bend(side)
		for joint: String in _joints[side]:
			var entry: Dictionary = _joints[side][joint]
			var bend := Quaternion(Vector3.RIGHT, deg_to_rad(degrees * float(FINGER_FLEXION[joint])))
			_skeleton.set_bone_pose_rotation(entry.bone, entry.rest * bend)


## Binds the Meshy finger chains of the village boy. The bend of each joint
## turns its finger toward the palm (handle_hook.gd's convention); the crook
## of the closed fingers, the palm and the knuckle line are read from his own
## rest skeleton, in each hand joint's space, as for the civil youth.
func _bind_meshy(skeleton: Skeleton3D) -> bool:
	if not HandleHook.fits(skeleton, "L") or not HandleHook.fits(skeleton, "R"):
		return false
	_skeleton = skeleton
	_meshy = true
	for side: String in ["L", "R"]:
		var word := "Left" if side == "L" else "Right"
		var hand := skeleton.get_bone_global_rest(skeleton.find_bone("Hand_" + side))
		var to_hand := hand.affine_inverse()
		var palm := HandleHook.rest_frame(skeleton, side).y
		var joints := {}
		var crooks := Vector3.ZERO
		var crook_count := 0
		var knuckles := Vector3.ZERO
		for finger: String in MESHY_FINGERS + ["Thumb"]:
			var chain: Array[Dictionary] = []
			for index: int in [1, 2, 3]:
				var bone := skeleton.find_bone("%sHand%s%d" % [word, finger, index])
				if bone < 0:
					continue
				var rest := skeleton.get_bone_global_rest(bone)
				var next := skeleton.find_bone("%sHand%s%d" % [word, finger, index + 1])
				var along := (skeleton.get_bone_global_rest(next).origin - rest.origin) if next >= 0 \
					else (rest.origin - skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).origin)
				var axis := along.normalized().cross(palm)
				if axis.length_squared() < 0.0001:
					continue
				var entry := {"bone": bone, "rest": skeleton.get_bone_rest(bone).basis.get_rotation_quaternion(),
					"axis": (rest.basis.orthonormalized().inverse() * axis.normalized()).normalized(), "joint": index, "thumb": finger == "Thumb"}
				joints["%s%d" % [finger, index]] = entry
				chain.append(entry)
			if finger == "Thumb" or chain.size() < 3:
				continue
			knuckles += to_hand * skeleton.get_bone_global_rest(int(chain[0].bone)).origin
			# The closed finger's three joints lie on a circle; the handle it
			# encloses lies at that circle's middle.
			var posed := _closed_chain(skeleton, chain)
			var middle := _circle_middle(posed[0], posed[1], posed[2])
			if middle.is_finite():
				crooks += to_hand * middle
				crook_count += 1
		_joints[side] = joints
		_bend[side] = 1.0
		var origin := knuckles / float(MESHY_FINGERS.size())
		var inward := (to_hand.basis * palm).normalized()
		var along := origin.normalized()
		_knuckles[side] = {"origin": origin, "along": along, "inward": inward}
		_grip_centre[side] = crooks / float(crook_count) if crook_count > 0 else origin + along * 0.030 + inward * 0.028
		_palm_centre[side] = origin * 0.55 + inward * 0.022
	return true


## Skeleton-space places of a finger's three joints with the finger closed.
func _closed_chain(skeleton: Skeleton3D, chain: Array[Dictionary]) -> Array[Vector3]:
	var first := int(chain[0].bone)
	var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(first))
	var points: Array[Vector3] = []
	for entry: Dictionary in chain:
		var local := skeleton.get_bone_rest(int(entry.bone))
		var turn := Quaternion(Vector3(entry.axis), deg_to_rad(float(MESHY_FIST[int(entry.joint)])))
		parent = parent * Transform3D(Basis((Quaternion(entry.rest) * turn).normalized()), local.origin)
		points.append(parent.origin)
	return points


static func _circle_middle(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var normal := ab.cross(ac)
	var area := normal.length_squared()
	if area < 1e-12:
		return Vector3.INF
	return a + (normal.cross(ab) * ac.length_squared() + ac.cross(normal) * ab.length_squared()) / (2.0 * area)


func _close_meshy() -> void:
	for side: String in _joints:
		var closure := _sides.x if side == "L" else _sides.y
		# A hand left loose holds nothing: Meshy's clip keeps its fingers.
		if absf(closure) < 0.5:
			continue
		if closure > 0.0:
			closure *= wrap_closure(spans.x if side == "L" else spans.y)
		for entry: Dictionary in (_joints[side] as Dictionary).values():
			var joint := int(entry.joint)
			var fist := float((MESHY_THUMB_FIST if entry.thumb else MESHY_FIST)[joint])
			var loose := 0.0 if entry.thumb else float(MESHY_LOOSE[joint])
			var degrees := lerpf(loose, fist, closure) if closure >= 0.0 else lerpf(loose, 0.0, -closure)
			_skeleton.set_bone_pose_rotation(int(entry.bone), (Quaternion(entry.rest) * Quaternion(Vector3(entry.axis), deg_to_rad(degrees))).normalized())


## The sense that closes this hand of the bound model.
func bend(side: String) -> float:
	return float(_bend.get(side, BEND[side]))


## Side of the hand joint (hand space Z) the modelled fingers lie on.
static func _measure_bend(model: Node3D, skeleton: Skeleton3D, side: String) -> float:
	var to_hand := skeleton.get_bone_global_rest(skeleton.find_bone("Hand_" + side)).affine_inverse()
	var sum := 0.0
	var count := 0
	for found: Node in model.find_children("*", "MeshInstance3D", true, false):
		var instance := found as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		if mesh == null or instance.skin == null:
			continue
		var bound := -1
		for index in instance.skin.get_bind_count():
			if instance.skin.get_bind_name(index) == "FingerCurl_" + side:
				bound = index
		if bound < 0:
			continue
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null or vertices.is_empty():
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / vertices.size()
			for vertex in vertices.size():
				for slot in per:
					if bones[vertex * per + slot] == bound and weights[vertex * per + slot] > 0.6:
						sum += (to_hand * vertices[vertex]).z
						count += 1
	if count == 0 or absf(sum / count) < 0.004:
		return float(BEND[side])
	return signf(sum)


func sides() -> Vector2:
	return _sides


## Centre of what the hand holds, in its hand joint's own space: the middle
## of the palm for a bearing hand, the crook of the fingers for a closed one.
## A thick handle lies with one face on the palm and the next under the bent
## fingers.
func contact_centre(side: String, bearing: float = 0.0, span: float = 0.0) -> Vector3:
	if not _grip_centre.has(side):
		return Vector3.ZERO
	var closed: Vector3 = _grip_centre[side]
	if _civil_youth and side == "R" and span >= THICK_SPAN and bearing < 0.01:
		# The civil right hand was mirrored from his left. Its real pads
		# wrap the wooden crank at this offset from the thin-grip crook.
		return closed + Vector3(0.0, -0.015, 0.044)
	if span >= THICK_SPAN:
		var knuckles: Dictionary = _knuckles[side]
		closed = knuckles.origin + knuckles.along * (0.008 - span * 0.5) + knuckles.inward * (0.024 + span * 0.5)
	return closed.lerp(_palm_centre[side], clampf(bearing, 0.0, 1.0))


func _key(point: Vector3) -> Vector3i:
	return Vector3i(roundi(point.x * 100000.0), roundi(point.y * 100000.0), roundi(point.z * 100000.0))


func _with_grip(source: ArrayMesh, authored: Resource) -> ArrayMesh:
	var positions: PackedVector3Array = authored.get_meta("positions")
	var deltas: PackedVector3Array = authored.get_meta("deltas")
	var rotations: PackedColorArray = authored.get_meta("rotations")
	var lookup := {}
	for index in positions.size():
		lookup[_key(positions[index])] = index
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for shape in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(shape))
	mesh.add_blend_shape("HandGrip")
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var posed := vertices.duplicate()
		var posed_normals := normals.duplicate()
		var posed_tangents := tangents.duplicate()
		for index in vertices.size():
			var key := _key(vertices[index])
			if not lookup.has(key):
				continue
			var target: int = lookup[key]
			posed[index] += deltas[target]
			var encoded := rotations[target]
			var rotation := Basis(Quaternion(encoded.r, encoded.g, encoded.b, encoded.a))
			if not normals.is_empty():
				posed_normals[index] = (rotation * normals[index]).normalized()
			if not tangents.is_empty():
				var tangent := rotation * Vector3(tangents[index * 4], tangents[index * 4 + 1], tangents[index * 4 + 2])
				tangent = tangent.normalized()
				posed_tangents[index * 4] = tangent.x
				posed_tangents[index * 4 + 1] = tangent.y
				posed_tangents[index * 4 + 2] = tangent.z
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		if source.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
			for index in vertices.size():
				posed[index] -= vertices[index]
				if not normals.is_empty():
					posed_normals[index] -= normals[index]
			for index in tangents.size():
				posed_tangents[index] -= tangents[index]
		shape[Mesh.ARRAY_VERTEX] = posed
		if not normals.is_empty():
			shape[Mesh.ARRAY_NORMAL] = posed_normals
		if not tangents.is_empty():
			shape[Mesh.ARRAY_TANGENT] = posed_tangents
		var blends := source.surface_get_blend_shape_arrays(surface)
		blends.append(shape)
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, blends)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
		mesh.surface_set_name(surface, source.surface_get_name(surface))
	return mesh
