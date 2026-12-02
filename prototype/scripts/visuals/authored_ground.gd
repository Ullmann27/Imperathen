extends RefCounted
## Ground offset of an exported rig, measured from its own skinned soles.
##
## build_frontier_people.py fits the hero body onto the unchanged company
## skeleton (fit_to_company) so the tested soldier gait, shielding and melee
## contacts keep their bone geometry. The fitted hero foot is shorter below
## the ankle than the company rig, which leaves every military frontier export
## standing on soles 3.41 cm (LOD 0) / 3.23 cm (LOD 2) above the model origin,
## in the bind pose and in every imported clip. Lowering the whole model by
## that authored lift keeps bones, clips and gameplay contacts unchanged.

const FOOT_BINDS := ["Foot_L", "Foot_R", "Toe_L", "Toe_R"]
const FOOT_WEIGHT := .5

static var _lift_by_path := {}
static var _sandal_patches_by_path: Dictionary[String, Dictionary] = {}


## Lowest bind-pose height of the foot-skinned vertices in model space.
## Returns 0.0 when the model has no skinned foot (nothing to correct).
static func sole_lift(path: String, model: Node3D) -> float:
	if _lift_by_path.has(path):
		return float(_lift_by_path[path])
	var lowest := INF
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var shape := node as MeshInstance3D
		if shape.mesh == null or shape.skin == null:
			continue
		var foot_binds := PackedInt32Array()
		for index in shape.skin.get_bind_count():
			if String(shape.skin.get_bind_name(index)) in FOOT_BINDS:
				foot_binds.append(index)
		if foot_binds.is_empty():
			continue
		# Mesh space to model space through the imported node hierarchy.
		var to_model := Transform3D.IDENTITY
		var parent: Node = shape
		while parent != null and parent != model:
			if parent is Node3D:
				to_model = (parent as Node3D).transform * to_model
			parent = parent.get_parent()
		for surface in shape.mesh.get_surface_count():
			var arrays := shape.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or bones.size() != weights.size() or bones.size() != vertices.size() * 4:
				continue
			for v in vertices.size():
				var amount := 0.0
				for slot in 4:
					if bones[v * 4 + slot] in foot_binds:
						amount += weights[v * 4 + slot]
				if amount >= FOOT_WEIGHT:
					lowest = minf(lowest, (to_model * vertices[v]).y)
	var lift := lowest if is_finite(lowest) else 0.0
	_lift_by_path[path] = lift
	return lift


## The actual rigidly skinned soles of a frontier civilian. Model-space
## offsets from each rest ankle, not Marcus's measurements. Neither a worn
## texture nor a skin with partially skinned toes implies a rigid sandal.
static func civilian_sandal_patches(path: String, model: Node3D, rig: Skeleton3D) -> Dictionary:
	if _sandal_patches_by_path.has(path):
		return _sandal_patches_by_path[path]
	var patches: Dictionary = _sample_sandal_patches(model, rig)
	if not patches.is_empty():
		_sandal_patches_by_path[path] = patches
	return patches


static func _sample_sandal_patches(model: Node3D, rig: Skeleton3D) -> Dictionary:
	if model == null or rig == null:
		return {}
	var left: int = rig.find_bone("Foot_L")
	var right: int = rig.find_bone("Foot_R")
	if left < 0 or right < 0:
		return {}
	var feet: Array[Array] = [[], []]
	for mesh: MeshInstance3D in model.find_children("HeroSandal*", "MeshInstance3D", true, false):
		if not mesh.visible or mesh.mesh == null or mesh.skin == null or mesh.get_node_or_null(mesh.skeleton) != rig:
			continue
		var sides: PackedInt32Array = []
		var local: Array[Transform3D] = []
		for i: int in mesh.skin.get_bind_count():
			var name: StringName = mesh.skin.get_bind_name(i)
			var bone: int = rig.find_bone(name) if not name.is_empty() else mesh.skin.get_bind_bone(i)
			var side: int = 0 if bone == left else (1 if bone == right else -1)
			sides.append(side)
			local.append(Transform3D(rig.get_bone_global_rest(bone).basis, Vector3.ZERO) * mesh.skin.get_bind_pose(i) if side != -1 else Transform3D.IDENTITY)
		for surface: int in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			if not arrays[Mesh.ARRAY_BONES] is PackedInt32Array or not arrays[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array:
				return {}
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if joints.size() != weights.size() or joints.size() != vertices.size() * 4:
				return {}
			for vertex: int in vertices.size():
				for influence: int in 4:
					var at: int = vertex * 4 + influence
					var joint: int = joints[at]
					if joint < 0 or joint >= sides.size() or sides[joint] < 0 or weights[at] < 0.999:
						continue
					var point: Vector3 = local[joint] * vertices[vertex]
					if not point.is_finite():
						return {}
					feet[sides[joint]].append(point)
					break
	var out: Dictionary = {}
	for side: int in 2:
		var peak_data: Dictionary = _sole_outline(PackedVector3Array(feet[side]))
		if peak_data.is_empty():
			return {}
		out["L" if side == 0 else "R"] = peak_data
	return out


static func _sole_outline(points: PackedVector3Array) -> Dictionary:
	if points.size() < 12:
		return {}
	var bottom: float = INF
	for p: Vector3 in points:
		bottom = minf(bottom, p.y)
	if bottom > -0.015 or bottom < -0.16:
		return {}
	# Bound a supporting patch, including both edges, the heel and toe. The
	# slightly raised straps aren't ground-contact geometry.
	var outline: PackedVector3Array = []
	var low: Vector3 = Vector3.INF
	var high: Vector3 = -Vector3.INF
	for p: Vector3 in points:
		if p.y <= bottom + 0.016:
			outline.append(p)
			low = low.min(p)
			high = high.max(p)
	var extent: Vector3 = high - low
	if outline.size() < 8 or extent.x < 0.035 or extent.x > 0.20 or extent.z < 0.12 or extent.z > 0.34:
		return {}
	var toe: Vector3 = Vector3.ZERO
	var count: int = 0
	for p: Vector3 in outline:
		if p.z >= high.z - 0.012:
			toe += p
			count += 1
	return {"points": outline, "toe": toe / float(count), "depth": -bottom} if count > 0 else {}
