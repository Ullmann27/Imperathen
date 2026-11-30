extends SceneTree
## Isolated engine gate. Physics bodies below are temporary test fixtures.
## Does not attach assets to the campaign or approve navigation/device quality.

var _request: Dictionary = {}
var _report: Dictionary = {}
var _errors: Array[String] = []
var _materials: Dictionary = {}
var _textures: Dictionary = {}
var _meshes: Array[MeshInstance3D] = []
var _scene: Node3D
var _surface_count: int = 0
var _triangle_count: int = 0
var _camera_count: int = 0
var _light_count: int = 0
var _collision_count: int = 0
var _report_path: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() != 2:
		printerr("Usage: -- request.json report.json")
		quit(2)
		return
	_report_path = arguments[1]
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(arguments[0]))
	if not decoded is Dictionary:
		_errors.append("Invalid request JSON")
		_finish()
		return
	_request = decoded as Dictionary
	_report = {
		"schema_version": 1,
		"engine": Engine.get_version_info(),
		"display_server": DisplayServer.get_name(),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"scene": str(_request.get("scene", "")),
		"shader_gpu_acceptance": "NOT_PERFORMED",
		"visual_acceptance": "NOT_PERFORMED",
		"navigation_acceptance": "NOT_PERFORMED",
		"device_acceptance": "NOT_PERFORMED",
		"collision_scope": "Temporary concave triangle shapes from imported meshes; no production collision claim"
	}
	var packed: PackedScene = load(str(_request.get("scene", ""))) as PackedScene
	if packed == null:
		_errors.append("Editor-imported PackedScene could not be loaded")
		_finish()
		return
	_scene = packed.instantiate() as Node3D
	if _scene == null:
		_errors.append("Imported root is not Node3D")
		_finish()
		return
	root.add_child(_scene)
	_visit(_scene)
	_check(_camera_count == 0, "Production scene contains cameras: %d" % _camera_count)
	_check(_light_count == 0, "Production scene contains lights: %d" % _light_count)
	_check(_meshes.size() == int(_request.get("expected_meshes", -1)), "Mesh count differs from static GLB inspection")
	_check(_surface_count == int(_request.get("expected_surfaces", -1)), "Surface count differs from static GLB inspection")
	_check(_triangle_count == int(_request.get("expected_triangles", -1)), "Triangle count differs from static GLB inspection")
	_check(_materials.size() == int(_request.get("expected_materials", -1)), "Material count differs from static GLB inspection")
	_report["mesh_instances"] = _meshes.size()
	_report["surfaces"] = _surface_count
	_report["triangles"] = _triangle_count
	_report["camera_nodes"] = _camera_count
	_report["light_nodes"] = _light_count
	_report["materials"] = _materials.values()
	_report["textures"] = _textures.values()
	_check_shader_resource()
	var probes: Array = _request.get("capsule_probes", []) as Array
	if not probes.is_empty():
		_create_test_collision()
		await physics_frame
		await physics_frame
		var results: Array[Dictionary] = []
		for entry: Variant in probes:
			if entry is Dictionary:
				results.append(_probe_capsule(entry as Dictionary))
			else:
				_errors.append("Capsule probe must be a dictionary")
		_report["capsule_probes"] = results
		_report["temporary_collision_bodies"] = _collision_count
	_finish()


func _visit(node: Node) -> void:
	if node is Camera3D:
		_camera_count += 1
	if node is Light3D:
		_light_count += 1
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		_meshes.append(instance)
		_inspect_mesh(instance)
	for child: Node in node.get_children():
		_visit(child)


func _inspect_mesh(instance: MeshInstance3D) -> void:
	var mesh: Mesh = instance.mesh
	if mesh == null:
		_errors.append("Missing mesh: " + String(instance.name))
		return
	_check(instance.global_transform.is_finite(), "Non-finite transform: " + String(instance.name))
	for surface: int in range(mesh.get_surface_count()):
		_surface_count += 1
		var label: String = "%s surface %d" % [instance.name, surface]
		_check(mesh.surface_get_primitive_type(surface) == Mesh.PRIMITIVE_TRIANGLES, label + ": non-triangle surface")
		var arrays: Array = mesh.surface_get_arrays(surface)
		if arrays.size() != Mesh.ARRAY_MAX:
			_errors.append(label + ": invalid array layout")
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		_check(not vertices.is_empty(), label + ": no vertices")
		_check(normals.size() == vertices.size(), label + ": normal count mismatch")
		_check(tangents.size() == vertices.size() * 4, label + ": tangent count mismatch")
		_check(uvs.size() == vertices.size(), label + ": UV count mismatch")
		var index_count: int = indices.size() if not indices.is_empty() else vertices.size()
		_check(index_count % 3 == 0, label + ": incomplete triangle")
		_triangle_count += index_count / 3
		var bad_vectors: int = 0
		for point: Vector3 in vertices:
			bad_vectors += int(not point.is_finite())
		for normal: Vector3 in normals:
			bad_vectors += int(not normal.is_finite() or normal.length_squared() < 0.25)
		for tangent: float in tangents:
			bad_vectors += int(not is_finite(tangent))
		for uv: Vector2 in uvs:
			bad_vectors += int(not uv.is_finite())
		_check(bad_vectors == 0, label + ": invalid vertex attributes")
		var material: BaseMaterial3D = instance.get_active_material(surface) as BaseMaterial3D
		if material == null:
			_errors.append(label + ": missing StandardMaterial3D/ORMMaterial3D")
		else:
			_inspect_material(material)


func _inspect_material(material: BaseMaterial3D) -> void:
	var id: int = material.get_instance_id()
	if _materials.has(id):
		return
	var label: String = material.resource_name
	var entry: Dictionary = {"name": label, "class": material.get_class(), "cull_mode": material.cull_mode}
	_check(material.normal_enabled, label + ": normal map disabled")
	_check(material.ao_enabled, label + ": AO disabled")
	_inspect_texture(material.albedo_texture, label, "albedo")
	_inspect_texture(material.normal_texture, label, "normal")
	if material is ORMMaterial3D:
		var orm: ORMMaterial3D = material as ORMMaterial3D
		_inspect_texture(orm.orm_texture, label, "orm")
		entry["orm_channels"] = ["R=AO", "G=roughness", "B=metallic"]
	else:
		_inspect_texture(material.ao_texture, label, "ao")
		_inspect_texture(material.roughness_texture, label, "roughness")
		_inspect_texture(material.metallic_texture, label, "metallic")
		_check(material.ao_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED, label + ": AO is not R")
		_check(material.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN, label + ": roughness is not G")
		_check(material.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE, label + ": metallic is not B")
		entry["orm_channels"] = [material.ao_texture_channel, material.roughness_texture_channel, material.metallic_texture_channel]
	_materials[id] = entry


func _inspect_texture(texture: Texture2D, material_name: String, slot: String) -> void:
	if texture == null:
		_errors.append(material_name + ": missing " + slot + " texture")
		return
	var id: int = texture.get_instance_id()
	if _textures.has(id):
		return
	var decoded: Image = texture.get_image()
	if decoded == null or decoded.is_empty():
		_errors.append(material_name + ": undecodable " + slot + " texture")
		return
	_check(decoded.get_width() > 0 and decoded.get_height() > 0, material_name + ": empty texture dimensions")
	_textures[id] = {"material": material_name, "first_slot": slot, "width": decoded.get_width(),
		"height": decoded.get_height(), "format": decoded.get_format(), "mipmaps": decoded.has_mipmaps()}


func _check_shader_resource() -> void:
	var path: String = str(_request.get("shader", ""))
	if path.is_empty():
		return
	var shader: Shader = load(path) as Shader
	_check(shader != null, "Prop shader resource could not be loaded")
	if shader == null:
		return
	var names: Array[String] = []
	for uniform: Dictionary in shader.get_shader_uniform_list():
		names.append(str(uniform.get("name", "")))
	_report["shader_uniforms"] = names
	_report["shader_resource_loaded"] = true
	for required: String in ["albedo_tex", "normal_tex", "orm_tex"]:
		_check(names.has(required), "Prop shader lacks parsed uniform: " + required)
	_report["shader_syntax_acceptance"] = "passed" if names.has("albedo_tex") and names.has("normal_tex") and names.has("orm_tex") else "failed"
	# A dummy headless driver cannot certify GPU compilation or rendering.
	_report["shader_gpu_acceptance"] = "NOT_PERFORMED_HEADLESS"


func _create_test_collision() -> void:
	for instance: MeshInstance3D in _meshes:
		if instance.mesh == null:
			continue
		var shape: ConcavePolygonShape3D = instance.mesh.create_trimesh_shape()
		if shape == null:
			_errors.append("Cannot create temporary collision for " + String(instance.name))
			continue
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "AcceptanceCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		instance.add_child(body)
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		_collision_count += 1


func _vector(value: Variant) -> Vector3:
	if not value is Array:
		return Vector3(INF, INF, INF)
	var components: Array = value as Array
	if components.size() != 3:
		return Vector3(INF, INF, INF)
	for component: Variant in components:
		if not (component is float or component is int) or not is_finite(float(component)):
			return Vector3(INF, INF, INF)
	return Vector3(float(components[0]), float(components[1]), float(components[2]))


func _probe_capsule(probe: Dictionary) -> Dictionary:
	var label: String = str(probe.get("name", "unnamed"))
	var start: Vector3 = _vector(probe.get("from"))
	var end: Vector3 = _vector(probe.get("to"))
	var radius: float = float(probe.get("radius", 0.29))
	var height: float = float(probe.get("height", 1.78))
	if not start.is_finite() or not end.is_finite() or not is_finite(radius) or not is_finite(height) or radius <= 0.0 or height < 2.0 * radius:
		_errors.append(label + ": invalid capsule probe")
		return {"name": label, "passed": false, "error": "invalid capsule probe"}
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, start)
	query.margin = 0.001
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var space: PhysicsDirectSpaceState3D = _scene.get_world_3d().direct_space_state
	# cast_motion explicitly ignores an overlap at the start: check both ends.
	var at_start: Array[Dictionary] = space.intersect_shape(query, 32)
	query.motion = end - start
	var fractions: PackedFloat32Array = space.cast_motion(query)
	query.motion = Vector3.ZERO
	query.transform.origin = end
	var at_end: Array[Dictionary] = space.intersect_shape(query, 32)
	var clear: bool = at_start.is_empty() and at_end.is_empty() and fractions.size() == 2 and fractions[0] >= 0.99999
	var expected: bool = bool(probe.get("expected_clear", true))
	var passed: bool = clear == expected
	_check(passed, label + (": passage blocked" if expected else ": solid-wall control missed"))
	var contacts: Array[String] = []
	for contact: Dictionary in at_start + at_end:
		var collider: Node = contact.get("collider") as Node
		if is_instance_valid(collider):
			contacts.append(String(collider.get_parent().name))
	return {"name": label, "clear": clear, "expected_clear": expected, "passed": passed,
		"from": [start.x, start.y, start.z], "to": [end.x, end.y, end.z],
		"radius": radius, "height": height, "safe_fraction": fractions[0] if fractions.size() == 2 else -1.0,
		"initial_overlaps": at_start.size(), "final_overlaps": at_end.size(), "overlap_meshes": contacts}


func _check(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message)


func _finish() -> void:
	_report["status"] = "passed" if _errors.is_empty() else "failed"
	_report["errors"] = _errors
	var output: FileAccess = FileAccess.open(_report_path, FileAccess.WRITE)
	if output == null:
		printerr("Cannot write engine report")
		quit(2)
		return
	output.store_string(JSON.stringify(_report, "\t") + "\n")
	output.close()
	if is_instance_valid(_scene):
		_scene.free()
	print("ASSET_ENGINE_%s meshes=%d surfaces=%d triangles=%d errors=%d" % [
		"PASS" if _errors.is_empty() else "FAIL", _meshes.size(), _surface_count, _triangle_count, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
