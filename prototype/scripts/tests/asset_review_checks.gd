extends RefCounted
## Bounded technical review checks. A declared open exterior shell has an
## authored outward direction; arbitrary closed objects do not share that rule.
## Godot triangle front faces use clockwise winding (ArrayMesh documentation).
const MAX_CLIPPED_CHANNEL_FRACTION: float = 0.01
const MAX_NEAR_WHITE_FRACTION: float = 0.001

static func point(value: Variant) -> Vector3:
	if not value is Array or (value as Array).size() != 3:
		return Vector3.INF
	var parts: Array = value as Array
	for part: Variant in parts:
		if not (part is int or part is float) or not is_finite(float(part)):
			return Vector3.INF
	var result: Vector3 = Vector3(float(parts[0]), float(parts[1]), float(parts[2]))
	return result if result.is_finite() else Vector3.INF

static func _direction(value: Variant) -> Vector3:
	var result: Vector3 = point(value)
	if not result.is_finite():
		return Vector3.ZERO
	# Scale first so finite float32 components cannot overflow length_squared().
	var extent: float = maxf(absf(result.x), maxf(absf(result.y), absf(result.z)))
	if extent <= 0.001:
		return Vector3.ZERO
	var unit: Vector3 = (result / extent).normalized()
	return unit if unit.is_finite() else Vector3.ZERO

static func validate_contract(contract: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var oriented: Variant = contract.get("oriented_exterior_meshes", [])
	var winding: Variant = contract.get("winding_consistency_meshes", [])
	if not oriented is Array or not winding is Array:
		return {"passed": false, "errors": ["Review mesh declarations must be arrays"]}
	var names: Dictionary = {}
	for item: Variant in oriented as Array:
		if not item is Dictionary:
			errors.append("Exterior declaration must be an object")
			continue
		var entry: Dictionary = item as Dictionary
		var name: Variant = entry.get("mesh")
		var cosine: Variant = entry.get("minimum_absolute_dot")
		var minimum: Variant = entry.get("minimum_triangles")
		if not name is String or (name as String).is_empty() or names.has(name):
			errors.append("Exterior mesh names must be nonempty and unique")
		else:
			names[name] = true
		if _direction(entry.get("direction")).is_zero_approx():
			errors.append("Exterior direction must be a finite nonzero vector")
		if not (cosine is int or cosine is float) or not is_finite(float(cosine)) or float(cosine) <= 0.0 or float(cosine) > 1.0:
			errors.append("Exterior angular threshold must be in (0, 1]")
		if not (minimum is int or minimum is float) or not is_finite(float(minimum)) or int(minimum) <= 0 or float(minimum) != float(int(minimum)):
			errors.append("Exterior minimum triangle count must be a positive integer")
	names.clear()
	for name: Variant in winding as Array:
		if not name is String or (name as String).is_empty() or names.has(name):
			errors.append("Winding mesh names must be nonempty and unique")
		else:
			names[name] = true
	if contract.has("interior_review"):
		var camera: Variant = contract["interior_review"]
		if not camera is Dictionary or not point(camera.get("position")).is_finite() or not point(camera.get("target")).is_finite():
			errors.append("Interior review requires finite position and target")
		elif point(camera["position"]).distance_squared_to(point(camera["target"])) < 0.0001:
			errors.append("Interior camera position and target must differ")
	var probe_ids: Dictionary = {}
	for kind: String in ["roof_underside_probes", "roof_opening_probes"]:
		var probes: Variant = contract.get(kind, [])
		if not probes is Array:
			errors.append("Roof probe declarations must be arrays")
			continue
		for item: Variant in probes as Array:
			if not item is Dictionary:
				errors.append("Roof probe must be an object")
				continue
			var probe: Dictionary = item as Dictionary
			var id: Variant = probe.get("id")
			if not id is String or (id as String).is_empty() or probe_ids.has(id):
				errors.append("Roof probe ids must be nonempty and unique")
			else:
				probe_ids[id] = true
			var start: Vector3 = point(probe.get("from"))
			var finish: Vector3 = point(probe.get("to"))
			if not start.is_finite() or not finish.is_finite() or start.distance_squared_to(finish) < 0.0001 or finish.y <= start.y:
				errors.append("Roof probes require finite distinct upward endpoints")
			if kind == "roof_underside_probes":
				var allowed: Variant = probe.get("allowed_meshes")
				if not allowed is Array or (allowed as Array).is_empty():
					errors.append("Underside probe requires actual allowed mesh names")
					continue
				var unique: Dictionary = {}
				for name: Variant in allowed as Array:
					if not name is String or (name as String).is_empty() or unique.has(name):
						errors.append("Underside mesh names must be nonempty and unique")
					else:
						unique[name] = true
	return {"passed": errors.is_empty(), "errors": errors}

static func inspect_roof_space(space: PhysicsDirectSpaceState3D, contract: Dictionary) -> Dictionary:
	var validation: Dictionary = validate_contract(contract)
	if not bool(validation["passed"]):
		return validation
	if space == null:
		return {"passed": false, "errors": ["Actual physics space is unavailable"]}
	var errors: Array[String] = []
	var results: Array[Dictionary] = []
	for kind: String in ["roof_underside_probes", "roof_opening_probes"]:
		for probe: Dictionary in contract.get(kind, []):
			var start: Vector3 = point(probe["from"])
			var finish: Vector3 = point(probe["to"])
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start, finish, 1)
			query.hit_back_faces = false
			query.collide_with_areas = false
			var hit: Dictionary = space.intersect_ray(query)
			var mesh_name: String = ""
			var normal: Vector3 = hit.get("normal", Vector3.ZERO)
			if not hit.is_empty():
				var collider: Object = hit.get("collider") as Object
				if is_instance_valid(collider):
					mesh_name = String(collider.get_meta("source_mesh", ""))
			var passed: bool = hit.is_empty()
			if kind == "roof_underside_probes":
				passed = not hit.is_empty() and (probe["allowed_meshes"] as Array).has(mesh_name) and normal.is_finite() and normal.y < -0.2
			if not passed:
				errors.append("Actual roof ray rejected: " + String(probe["id"]))
			results.append({"id": probe["id"], "kind": kind, "passed": passed,
				"from": probe["from"], "to": probe["to"], "hit": not hit.is_empty(),
				"mesh": mesh_name, "normal": [normal.x, normal.y, normal.z],
				"hit_back_faces": query.hit_back_faces})
	return {"passed": errors.is_empty(), "errors": errors, "probes": results,
		"scope": "Authored rays through actual one-sided imported collision; not complete roof coverage"}

static func _inspect_mesh(instance: MeshInstance3D, exterior: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var tested: int = 0
	var wrong: int = 0
	var opposed_normals: int = 0
	var degenerates: int = 0
	var triangles: int = 0
	var negative_area: float = 0.0
	var positive_area: float = 0.0
	var vertices_seen: Dictionary = {}
	var edges: Dictionary = {}
	var direction: Vector3 = _direction(exterior.get("direction"))
	var threshold: float = float(exterior.get("minimum_absolute_dot", 1.0))
	var transform: Transform3D = instance.global_transform
	if not instance.mesh is ArrayMesh or not transform.basis.is_finite() or transform.basis.determinant() <= 0.0:
		return {"mesh": String(instance.name), "passed": false, "errors": ["Missing mesh or unsupported mirrored/degenerate transform"]}
	var mesh: ArrayMesh = instance.mesh as ArrayMesh
	var normal_basis: Basis = transform.basis.inverse().transposed()
	for surface: int in range(mesh.get_surface_count()):
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			errors.append("Review requires actual triangle surfaces")
			continue
		var arrays: Array = instance.mesh.surface_get_arrays(surface)
		if not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array or not arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			errors.append("Missing vertex or normal attributes")
			continue
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if positions.size() != normals.size():
			errors.append("Normal attribute count differs from vertex count")
			continue
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var count: int = positions.size() if indices.is_empty() else indices.size()
		if count % 3 != 0:
			errors.append("Triangle index count is not divisible by three")
			continue
		for offset: int in range(0, count, 3):
			var index: Array[int] = []
			for corner: int in range(3):
				index.append(offset + corner if indices.is_empty() else indices[offset + corner])
			if index.any(func(value: int) -> bool: return value < 0 or value >= positions.size()):
				errors.append("Triangle index outside vertex array")
				continue
			var a: Vector3 = positions[index[0]]
			var b: Vector3 = positions[index[1]]
			var c: Vector3 = positions[index[2]]
			if not a.is_finite() or not b.is_finite() or not c.is_finite():
				errors.append("Nonfinite triangle position")
				continue
			# Clockwise front face: reverse the usual CCW cross-product order.
			var front: Vector3 = (c - a).cross(b - a)
			triangles += 1
			if front.length_squared() < 1e-20:
				degenerates += 1
				continue
			var shading: Vector3 = normals[index[0]] + normals[index[1]] + normals[index[2]]
			if not shading.is_finite() or shading.is_zero_approx() or front.dot(shading) <= 0.0:
				opposed_normals += 1
			var front_world: Vector3 = (normal_basis * front).normalized()
			var projection: float = front_world.dot(direction)
			if not exterior.is_empty() and absf(projection) >= threshold:
				tested += 1
				var area: float = (transform.basis * (c - a)).cross(transform.basis * (b - a)).length() * 0.5
				if projection < 0.0:
					wrong += 1
					negative_area += area * -projection
				else:
					positive_area += area * projection
			var ids: Array[int] = []
			for point: Vector3 in [a, b, c]:
				if not vertices_seen.has(point):
					vertices_seen[point] = vertices_seen.size()
				ids.append(int(vertices_seen[point]))
			for edge: int in range(3):
				var start: int = ids[edge]
				var end: int = ids[(edge + 1) % 3]
				var key: Vector2i = Vector2i(mini(start, end), maxi(start, end))
				var record: Vector2i = edges.get(key, Vector2i.ZERO)
				record.x += 1
				record.y += 1 if start < end else -1
				edges[key] = record
	var conflicts: int = 0
	var shared: int = 0
	var nonmanifold: int = 0
	for key: Variant in edges:
		var edge: Vector2i = edges[key]
		if edge.x == 2:
			shared += 1
			if absi(edge.y) == 2:
				conflicts += 1
		elif edge.x > 2:
			nonmanifold += 1
	if degenerates > 0 or opposed_normals > 0 or conflicts > 0:
		errors.append("Invalid triangle/normal/shared-edge orientation")
	if triangles == 0:
		errors.append("No actual triangles inspected")
	if not exterior.is_empty() and (tested < int(exterior["minimum_triangles"]) or wrong > 0):
		errors.append("Declared exterior shell has insufficient samples or inward-facing exposed triangles")
	return {"mesh": String(instance.name), "passed": errors.is_empty(), "errors": errors,
		"triangles": triangles, "exterior_triangles": tested, "inward_exterior_triangles": wrong,
		"outward_projected_area_m2": positive_area, "inward_projected_area_m2": negative_area,
		"opposed_shading_normals": opposed_normals, "degenerate_triangles": degenerates,
		"shared_edges": shared, "same_direction_shared_edges": conflicts,
		"nonmanifold_edges_reported_not_classified": nonmanifold,
		"vertex_identity": "exact_imported_positions_no_geometry_mutation"}

static func inspect_scene(scene: Node3D, contract: Dictionary) -> Dictionary:
	var validation: Dictionary = validate_contract(contract)
	if not bool(validation["passed"]):
		return validation
	var requests: Dictionary = {}
	for name: String in contract.get("winding_consistency_meshes", []):
		requests[name] = {}
	for entry: Dictionary in contract.get("oriented_exterior_meshes", []):
		requests[String(entry["mesh"])] = entry
	var results: Array[Dictionary] = []
	var errors: Array[String] = []
	if not is_instance_valid(scene):
		return {"passed": false, "errors": ["Invalid scene"]}
	var meshes: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		meshes.append(scene)
	for name: String in requests:
		var matches: Array[MeshInstance3D] = []
		for item: Node in meshes:
			if String(item.name) == name:
				matches.append(item as MeshInstance3D)
		if matches.size() != 1:
			errors.append("Declared review mesh must exist exactly once: " + name)
			continue
		var result: Dictionary = _inspect_mesh(matches[0], requests[name] as Dictionary)
		results.append(result)
		if not bool(result["passed"]):
			errors.append("Surface orientation rejected: " + name)
	return {"passed": errors.is_empty(), "errors": errors, "meshes": results,
		"scope": "Declared mesh winding and authored exterior direction; not complete geometric or visual acceptance"}

static func clipping_metrics(picture: Image) -> Dictionary:
	if picture == null or picture.is_empty():
		return {"passed": false, "error": "Empty review image"}
	var copy: Image = picture.duplicate() as Image
	copy.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = copy.get_data()
	var pixels: int = copy.get_width() * copy.get_height()
	var clipped: int = 0
	var near_white: int = 0
	for offset: int in range(0, data.size(), 4):
		if maxi(data[offset], maxi(data[offset + 1], data[offset + 2])) >= 254:
			clipped += 1
		if mini(data[offset], mini(data[offset + 1], data[offset + 2])) >= 250:
			near_white += 1
	var clipped_fraction: float = float(clipped) / float(pixels)
	var white_fraction: float = float(near_white) / float(pixels)
	return {"passed": clipped_fraction <= MAX_CLIPPED_CHANNEL_FRACTION and white_fraction <= MAX_NEAR_WHITE_FRACTION,
		"pixels": pixels, "any_channel_ge_254": clipped, "all_channels_ge_250": near_white,
		"clipped_channel_fraction": clipped_fraction, "near_white_fraction": white_fraction,
		"maximum_clipped_channel_fraction": MAX_CLIPPED_CHANNEL_FRACTION,
		"maximum_near_white_fraction": MAX_NEAR_WHITE_FRACTION,
		"scope": "Neutral technical stage only; small specular highlights are allowed, broad clipped surfaces are rejected"}
