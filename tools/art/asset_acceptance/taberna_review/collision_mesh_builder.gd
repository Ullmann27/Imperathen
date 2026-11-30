extends RefCounted
## Offline-only conservative proxy generation. Every source assembly is retained
## exactly or enclosed by explicitly selected bounds; unknown names fail closed.


func _box(points: PackedVector3Array, basis: Basis, padding: float) -> Dictionary:
	var inverse: Basis = basis.transposed()
	var minimum: Vector3 = inverse * points[0]
	var maximum: Vector3 = minimum
	for point: Vector3 in points:
		var local: Vector3 = inverse * point
		minimum = minimum.min(local)
		maximum = maximum.max(local)
	minimum -= Vector3.ONE * padding
	maximum += Vector3.ONE * padding
	var size: Vector3 = maximum - minimum
	if not size.is_finite() or minf(size.x, minf(size.y, size.z)) <= 0.0:
		return {"error": "Non-finite or degenerate bounds"}
	var enclosed: bool = true
	for point: Vector3 in points:
		var local: Vector3 = inverse * point
		if local.x < minimum.x or local.y < minimum.y or local.z < minimum.z:
			enclosed = false
		if local.x > maximum.x or local.y > maximum.y or local.z > maximum.z:
			enclosed = false
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var center: Vector3 = basis * ((minimum + maximum) * 0.5)
	var faces: PackedVector3Array = PackedVector3Array()
	for vertex: Vector3 in mesh.get_faces():
		faces.append(basis * vertex + center)
	return {"faces": faces, "enclosed": enclosed, "source_triangles": points.size() / 3,
		"triangles": faces.size() / 3, "bounds_size": [size.x, size.y, size.z]}


func build(entries: Array[Dictionary], profile: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var names: Array[String] = []
	for entry: Dictionary in entries:
		names.append(String(entry.name))
	names.sort()
	var expected: Array[String] = []
	for value: Variant in profile.get("expected_nodes", []):
		if not value is String:
			return {"errors": ["expected_nodes must contain strings"]}
		expected.append(String(value))
	expected.sort()
	if names != expected or names.size() != 116 or int(profile.get("schema_version", 0)) != 1:
		return {"errors": ["Source assembly inventory differs from collision profile"]}
	var padding: float = float(profile.get("padding_m", -1.0))
	var budget: int = int(profile.get("maximum_triangles", 0))
	if not is_finite(padding) or padding < 0.0 or padding > 0.005 or budget < 12:
		return {"errors": ["Invalid padding or collision budget"]}
	var replacements: Dictionary = profile.get("replacements", {}) as Dictionary
	for key: Variant in replacements:
		if String(key) not in names:
			errors.append("Unknown replacement: " + String(key))
	var combined: PackedVector3Array = PackedVector3Array()
	var parts: Array[Dictionary] = []
	var source_triangles: int = 0
	for entry: Dictionary in entries:
		var name: String = String(entry.name)
		var faces: PackedVector3Array = entry.faces as PackedVector3Array
		source_triangles += faces.size() / 3
		if faces.is_empty() or faces.size() % 3 != 0:
			errors.append("Invalid source triangles: " + name)
			continue
		var finite: bool = true
		for point: Vector3 in faces:
			finite = finite and point.is_finite()
		if not finite:
			errors.append("Non-finite source geometry: " + name)
			continue
		if not replacements.has(name):
			combined.append_array(faces)
			parts.append({"name": name, "kind": "exact", "source_triangles": faces.size() / 3,
				"triangles": faces.size() / 3, "source_triangles_enclosed": true})
			continue
		var settings: Dictionary = replacements[name] as Dictionary
		var kind: String = String(settings.get("kind", ""))
		var groups: Array[Dictionary] = []
		if kind == "bounds":
			groups.append(_box(faces, Basis.IDENTITY, padding))
		elif kind == "roof_pitch_bounds":
			var slope: float = float(settings.get("slope", 0.0))
			if not is_finite(slope) or slope <= 0.0 or slope >= 1.0:
				errors.append("Invalid roof slope: " + name)
				continue
			for side: float in [-1.0, 1.0]:
				var selected: PackedVector3Array = PackedVector3Array()
				for index: int in range(0, faces.size(), 3):
					var center_z: float = (faces[index].z + faces[index + 1].z + faces[index + 2].z) / 3.0
					if (center_z >= 0.0) == (side > 0.0):
						selected.append_array(faces.slice(index, index + 3))
				if selected.is_empty():
					errors.append("Missing roof pitch: " + name)
					continue
				groups.append(_box(selected, Basis(Vector3.RIGHT, side * atan(slope)), padding))
		else:
			errors.append("Unknown collision strategy: " + kind)
			continue
		var count: int = 0
		var covered: int = 0
		var enclosed: bool = true
		for group: Dictionary in groups:
			if group.has("error"):
				errors.append(name + ": " + String(group.error))
				continue
			combined.append_array(group.faces as PackedVector3Array)
			count += int(group.triangles)
			covered += int(group.source_triangles)
			enclosed = enclosed and bool(group.enclosed)
		if not enclosed or covered != faces.size() / 3:
			errors.append("Proxy does not enclose all source triangles: " + name)
		parts.append({"name": name, "kind": kind, "source_triangles": faces.size() / 3,
			"triangles": count, "source_triangles_enclosed": enclosed and covered == faces.size() / 3})
	if combined.size() / 3 > budget:
		errors.append("Collision triangle budget exceeded")
	return {"errors": errors, "faces": combined, "parts": parts, "source_triangles": source_triangles,
		"collision_triangles": combined.size() / 3, "padding_m": padding, "maximum_triangles": budget}
