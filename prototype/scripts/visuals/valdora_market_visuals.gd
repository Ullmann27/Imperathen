extends RefCounted
## Decorative market-only asset projection. Existing collisions and quests remain authoritative.
const PATHS := {
	"amphora_storage": "res://assets/authoring/valdora_r01_market/amphora_storage_lod1.glb",
	"crate_market": "res://assets/authoring/valdora_r01_market/crate_market_lod1.glb",
}

static func fitted_transform(source: AABB, target: AABB, exact_envelope: bool) -> Transform3D:
	var stretch := target.size / source.size
	if not exact_envelope:
		var ratio := minf(stretch.x, minf(stretch.y, stretch.z))
		stretch = Vector3.ONE * ratio
	var basis := Basis.from_scale(stretch)
	var from_floor := source.position + Vector3(source.size.x * 0.5, 0.0, source.size.z * 0.5)
	var to_floor := target.position + Vector3(target.size.x * 0.5, 0.0, target.size.z * 0.5)
	return Transform3D(basis, to_floor - basis * from_floor)

static func _valid_bounds(box: AABB) -> bool:
	return box.position.is_finite() and box.size.is_finite() and box.size.x > 0.0001 and box.size.y > 0.0001 and box.size.z > 0.0001

static func _inspect(node: Node, parent_pose: Transform3D, state: Dictionary) -> bool:
	# Only static, unscripted GLB geometry. Reject imported lights, bodies,
	# cameras, animation players, skeletons and other executable behaviour.
	if node.get_class() not in ["Node3D", "MeshInstance3D"] or node.get_script() != null:
		return false
	var visual := node as Node3D
	if not visual.visible or not visual.transform.is_finite():
		return false
	var pose := parent_pose * visual.transform
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null or mesh_node.skin != null or mesh_node.get_blend_shape_count() != 0:
			return false
		if mesh_node.mesh.get_surface_count() == 0:
			return false
		for surface in mesh_node.mesh.get_surface_count():
			var material := mesh_node.get_active_material(surface) as BaseMaterial3D
			if material == null or material.albedo_texture == null or not material.normal_enabled or material.normal_texture == null:
				return false
		var box: AABB = pose * mesh_node.mesh.get_aabb()
		if not _valid_bounds(box):
			return false
		state.bounds = (state.bounds as AABB).merge(box) if int(state.count) > 0 else box
		state.count = int(state.count) + 1
	for child in node.get_children():
		if not _inspect(child, pose, state):
			return false
	return true

static func make(asset_id: String, fallback: MeshInstance3D) -> Node3D:
	var path: String = PATHS.get(asset_id, "")
	if path.is_empty() or fallback == null or fallback.mesh == null or not ResourceLoader.exists(path, "PackedScene"):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var raw := packed.instantiate()
	if raw == null:
		return null
	var state := {"bounds": AABB(), "count": 0}
	var target: AABB = fallback.transform * fallback.mesh.get_aabb()
	if not _inspect(raw, Transform3D.IDENTITY, state) or int(state.count) == 0 or not _valid_bounds(target):
		raw.free()
		return null
	var holder := Node3D.new()
	holder.name = "R01_" + asset_id
	holder.transform = fitted_transform(state.bounds, target, asset_id == "crate_market")
	holder.set_meta("source_asset", asset_id)
	holder.set_meta("presentation_only", true)
	holder.add_child(raw)
	return holder

static func apply_quality(fallback: MeshInstance3D, detail: Node3D, profile: String) -> void:
	if not is_instance_valid(fallback) or not is_instance_valid(detail):
		return
	var detailed := profile in ["balanced", "high", "very_high"]
	fallback.visible = not detailed
	detail.visible = detailed
