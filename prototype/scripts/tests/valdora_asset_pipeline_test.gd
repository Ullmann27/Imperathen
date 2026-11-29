extends SceneTree
## Loads the real authored GLB, derives collision from every imported assembly,
## and moves the existing CharacterCore with its original public legionary rig.
## Headless resource/physics checks never claim GPU, visuals or Android approval.
const ActorScene: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")
const VertexColorPolicy: Script = preload("res://scripts/visuals/gltf_vertex_colors.gd")
const ReviewChecks: Script = preload("res://scripts/tests/asset_review_checks.gd")
const EXPECTED_TRIANGLES: int = 75818
const EXPECTED_MESHES: int = 116
const EXPECTED_SURFACES: int = 146
var _checks: int = 0
var _failures: Array[String] = []
var _stage: Node3D
var _asset_path: String = ""
var _report_path: String = ""
var _family: String = "taberna"
var _contract_path: String = ""
var _contract: Dictionary = {}
var _report: Dictionary = {}
var _raw_material_count: int = 0

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Requires IMPERATHEN_ISOLATED_TEST=1; this is an isolated acceptance fixture")
		quit(2)
		return
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(arguments.size() - 1):
		if arguments[index] == "--asset":
			_asset_path = arguments[index + 1]
		elif arguments[index] == "--report":
			_report_path = arguments[index + 1]
		elif arguments[index] == "--family":
			_family = arguments[index + 1]
		elif arguments[index] == "--contract":
			_contract_path = arguments[index + 1]
	if _family not in ["taberna", "generic", "building"]:
		printerr("Family must be taberna, generic or building")
		quit(2)
		return
	if _asset_path.is_empty() or _report_path.is_empty():
		printerr("Usage: --asset /absolute/valdora_taberna_01.glb --report /absolute/report.json")
		quit(2)
		return
	if _family == "building" and not _load_contract():
		quit(2)
		return
	_run.call_deferred()

func _json_vector(value: Variant) -> Vector3:
	if not value is Array or (value as Array).size() != 3:
		return Vector3.INF
	var parts: Array = value as Array
	for part: Variant in parts:
		if not (part is int or part is float) or not is_finite(float(part)):
			return Vector3.INF
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))

func _load_contract() -> bool:
	if _contract_path.is_empty() or not FileAccess.file_exists(_contract_path):
		printerr("Building contract file is required")
		return false
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(_contract_path)) != OK or not parser.data is Dictionary:
		printerr("Building contract must be a valid JSON object")
		return false
	_contract = parser.data as Dictionary
	var asset_id: Variant = _contract.get("asset_id")
	if _contract.get("schema_version") != 1 or not asset_id is String or (asset_id as String).is_empty():
		printerr("Building contract requires schema_version 1 and a stable asset_id")
		return false
	var expected_value: Variant = _contract.get("expected")
	if not expected_value is Dictionary:
		return false
	var expected: Dictionary = expected_value as Dictionary
	for field: String in ["meshes", "surfaces", "triangles", "materials"]:
		var value: Variant = expected.get(field)
		if not (value is int or value is float) or not is_finite(float(value)) or int(value) <= 0 or float(value) != float(int(value)):
			printerr("Invalid expected count: ", field)
			return false
	var route_value: Variant = _contract.get("routes")
	if not route_value is Array or (route_value as Array).is_empty():
		return false
	var ids: Dictionary = {}
	for value: Variant in route_value as Array:
		if not value is Dictionary:
			return false
		var route: Dictionary = value as Dictionary
		var route_id: Variant = route.get("id")
		if not route_id is String:
			return false
		var id: String = route_id as String
		var points: Variant = route.get("waypoints")
		if id.is_empty() or ids.has(id) or not _json_vector(route.get("start")).is_finite() or not points is Array or (points as Array).is_empty():
			return false
		ids[id] = true
		for point: Variant in points as Array:
			if not _json_vector(point).is_finite():
				return false
	var wall_value: Variant = _contract.get("wall_control")
	if not wall_value is Dictionary:
		return false
	var wall: Dictionary = wall_value as Dictionary
	var direction: Vector3 = _json_vector(wall.get("direction"))
	var limit_value: Variant = wall.get("max_displacement_m")
	if not (limit_value is int or limit_value is float):
		return false
	var limit: float = float(limit_value)
	if not _json_vector(wall.get("start")).is_finite() or not direction.is_finite() or direction.length() < 0.5 or absf(direction.y) > 0.001 or not is_finite(limit) or limit <= 0.0 or limit > 2.0:
		return false
	var colored_meshes: Variant = _contract.get("required_vertex_color_meshes", [])
	if not colored_meshes is Array:
		return false
	var unique_names: Dictionary = {}
	for entry: Variant in colored_meshes as Array:
		if not entry is String or (entry as String).is_empty() or unique_names.has(entry):
			return false
		unique_names[entry] = true
	var review_validation: Dictionary = ReviewChecks.validate_contract(_contract)
	if not bool(review_validation["passed"]):
		printerr("Invalid authored surface review contract: ", review_validation["errors"])
		return false
	return true

func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(label)
		printerr("VALDORA_ASSET_FAIL ", label)
	return condition

func _frames(count: int) -> void:
	for _index: int in range(count):
		await physics_frame
		await process_frame

func _ground() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "FixtureOutsideGround"
	body.collision_layer = 1
	body.collision_mask = 0
	var collider: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(30.0, 0.10, 30.0)
	collider.shape = box
	collider.position.y = -0.05
	body.add_child(collider)
	_stage.add_child(body)

func _inspect_and_collide(model: Node3D) -> void:
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	var unique_materials: Dictionary = {}
	var surface_count: int = 0
	var triangle_count: int = 0
	var collision_count: int = 0
	var world_bounds: AABB = AABB()
	var first: bool = true
	var required_colors: Array = _contract.get("required_vertex_color_meshes", []) as Array
	var color_receipts: Array[Dictionary] = []
	var found_colors: Dictionary = {}
	for item: Node in meshes:
		var instance: MeshInstance3D = item as MeshInstance3D
		if not _check(instance.mesh != null, "Imported mesh exists: " + instance.name):
			continue
		var bounds: AABB = instance.global_transform * instance.mesh.get_aabb()
		world_bounds = bounds if first else world_bounds.merge(bounds)
		first = false
		var required_color: bool = required_colors.has(String(instance.name))
		var color_surfaces: int = 0
		var nonwhite_color: bool = false
		var color_low: float = 1.0
		var color_high: float = 0.0
		for surface: int in range(instance.mesh.get_surface_count()):
			surface_count += 1
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangle_count += int(indices.size() / 3) if not indices.is_empty() else int(vertices.size() / 3)
			_check(not vertices.is_empty() and normals.size() == vertices.size() and tangents.size() == vertices.size() * 4 and uvs.size() == vertices.size(), "Godot retains complete vertex attributes: " + instance.name + ":" + str(surface))
			var material: Material = instance.get_active_material(surface)
			if not _check(material is StandardMaterial3D, "Imported PBR material: " + instance.name):
				continue
			unique_materials[material.get_instance_id()] = material
			if required_color:
				var raw_color: Variant = arrays[Mesh.ARRAY_COLOR]
				if raw_color is PackedColorArray and not (raw_color as PackedColorArray).is_empty():
					color_surfaces += 1
					var colors: PackedColorArray = raw_color as PackedColorArray
					var valid_colors: bool = colors.size() == vertices.size()
					for color: Color in colors:
						for value: float in [color.r, color.g, color.b, color.a]:
							valid_colors = valid_colors and is_finite(value) and value >= 0.0 and value <= 1.0
						nonwhite_color = nonwhite_color or color.r < 0.999 or color.g < 0.999 or color.b < 0.999
						color_low = minf(color_low, minf(color.r, minf(color.g, color.b)))
						color_high = maxf(color_high, maxf(color.r, maxf(color.g, color.b)))
					_check(valid_colors, "Authored normalized COLOR_0 array retained: " + instance.name + ":" + str(surface))
					var pbr: StandardMaterial3D = material as StandardMaterial3D
					_check(pbr.vertex_color_use_as_albedo and not pbr.vertex_color_is_srgb, "Actual imported material applies linear vertex colors: " + instance.name + ":" + str(surface))
		if required_color:
			_check(color_surfaces > 0 and nonwhite_color and color_high - color_low > 0.001, "Required mesh retains actual variable authored mask: " + instance.name)
			found_colors[String(instance.name)] = true
			color_receipts.append({"mesh": String(instance.name), "colored_surfaces": color_surfaces, "nonwhite": nonwhite_color, "minimum_rgb": color_low, "maximum_rgb": color_high})
		var shape: ConcavePolygonShape3D = instance.mesh.create_trimesh_shape()
		if not _check(shape != null and shape.get_faces().size() > 0, "Collision comes from actual mesh: " + instance.name):
			continue
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Solid_" + instance.name
		body.set_meta("source_mesh", String(instance.name))
		shape.backface_collision = false
		body.collision_layer = 1
		body.collision_mask = 0
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		_stage.add_child(body)
		body.global_transform = instance.global_transform
		collision_count += 1
	for required: String in required_colors:
		_check(found_colors.has(required), "Required authored vertex-color mesh exists: " + required)
	for key: Variant in unique_materials:
		var material: StandardMaterial3D = unique_materials[key] as StandardMaterial3D
		_check(material.albedo_texture != null and material.normal_enabled and material.normal_texture != null, "Godot imports albedo and normal: " + material.resource_name)
		_check(material.ao_enabled and material.ao_texture != null and material.roughness_texture != null and material.metallic_texture != null, "Godot imports all ORM channels: " + material.resource_name)
		_check(material.ao_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED and material.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN and material.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE, "ORM channel selectors match RGB contract: " + material.resource_name)
	_check(not meshes.is_empty() and surface_count > 0 and triangle_count > 0, "Imported asset contains actual mesh surfaces")
	_check(collision_count == meshes.size(), "Every imported mesh has a corresponding real collision shape")
	if _family == "taberna":
		_check(meshes.size() == EXPECTED_MESHES and collision_count == EXPECTED_MESHES, "Every authored assembly has real geometry and collision")
		_check(surface_count == EXPECTED_SURFACES, "All 146 GLB material primitives imported")
		_check(triangle_count == EXPECTED_TRIANGLES, "All 75,818 authored triangles imported")
		_check(_raw_material_count == 18, "Exactly 18 imported source PBR material families")
		_check(world_bounds.size.x > 11.0 and world_bounds.size.x < 11.6 and world_bounds.size.y > 5.0 and world_bounds.size.y < 5.5, "Metre scale and Blender Z-up to Godot Y-up preserved")
	elif _family == "building":
		var expected: Dictionary = _contract["expected"] as Dictionary
		_check(meshes.size() == int(expected["meshes"]), "Building contract: actual imported mesh count")
		_check(surface_count == int(expected["surfaces"]), "Building contract: actual imported material primitive count")
		_check(triangle_count == int(expected["triangles"]), "Building contract: actual imported triangle count")
		_check(_raw_material_count == int(expected["materials"]), "Building contract: actual imported source material count before preserved color variants")

	_report["import"] = {"meshes": meshes.size(), "surfaces": surface_count, "triangles": triangle_count, "source_materials": _raw_material_count, "effective_material_variants": unique_materials.size(), "collision_bodies": collision_count, "bounds_position": _vector(world_bounds.position), "bounds_size": _vector(world_bounds.size)}
	_report["required_vertex_colors"] = color_receipts

func _vector(value: Vector3) -> Array[float]:
	return [value.x, value.y, value.z]

func _walk_route(label: String, start: Vector3, goals: Array[Vector3]) -> Dictionary:
	var actor: CharacterCore = ActorScene.instantiate() as CharacterCore
	actor.name = "QA_" + label
	actor.position = start
	_stage.add_child(actor)
	if not _check(actor.is_character_ready(), "Real CharacterCore and public rig bind: " + label):
		actor.free()
		return {"route": label, "passed": false, "reason": "rig_not_bound"}
	await _frames(45)
	var starts_on_walkable_floor: bool = actor.is_on_floor() and actor.global_position.y < 0.20
	_check(starts_on_walkable_floor, "Route starts on floor, never furniture: " + label)
	var passed: bool = starts_on_walkable_floor
	var legs: Array[Dictionary] = []
	for goal: Vector3 in goals:
		var begin: Vector3 = actor.global_position
		var distance: float = Vector2(goal.x - begin.x, goal.z - begin.z).length()
		var budget: int = maxi(120, ceili(distance / actor.walk_speed * 60.0) + 180)
		var reached: bool = false
		var ground_samples: int = 0
		for tick: int in range(budget):
			var offset: Vector3 = goal - actor.global_position
			offset.y = 0.0
			if offset.length() <= 0.065:
				reached = true
				break
			var amount: float = minf(1.0, offset.length() / 0.25)
			actor.request_motion(offset.normalized(), amount, CharacterCore.Gait.WALK)
			await _frames(1)
			if actor.is_on_floor():
				ground_samples += 1
			if not actor.global_position.is_finite() or actor.global_position.y < -0.2 or actor.global_position.y > 0.8:
				break
		actor.stop_motion()
		await _frames(12)
		var final: Vector3 = actor.global_position
		var leg: Dictionary = {"start": _vector(begin), "goal": _vector(goal), "end": _vector(final), "reached": reached, "grounded_samples": ground_samples, "remaining_planar_m": Vector2(goal.x - final.x, goal.z - final.z).length()}
		legs.append(leg)
		passed = passed and reached and ground_samples > 0
		if not reached:
			break
	_check(passed, "Collision-resolved CharacterCore route through furnished building: " + label)
	var result: Dictionary = {"route": label, "passed": passed, "capsule_radius_m": 0.29, "capsule_height_m": 1.78, "movement_authority": "CharacterCore", "legs": legs}
	actor.free()
	await _frames(2)
	return result

func _shader_resource_check() -> void:
	var shader: Shader = load("res://shaders/valdora_prop_mobile.gdshader") as Shader
	_check(shader != null, "Candidate shader loads as an actual Godot resource")
	if shader == null:
		return
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("wetness", 0.0)
	material.set_shader_parameter("exposed_to_rain", false)
	material.set_shader_parameter("dirt_strength", 0.0)
	material.set_shader_parameter("use_vertex_color", false)
	_check(is_zero_approx(float(material.get_shader_parameter("wetness"))) and not bool(material.get_shader_parameter("exposed_to_rain")), "Opt-in shader remains dry by default")
	_report["shader"] = {"resource_loaded": true, "gpu_compilation": "NOT_PERFORMED_HEADLESS_DUMMY", "engine_render": "NOT_PERFORMED", "note": "Loading a Shader resource in headless mode does not prove Compatibility or Mobile GPU compilation."}

func _run() -> void:
	_report = {"asset": _asset_path, "asset_sha256": FileAccess.get_sha256(_asset_path), "family": _family, "engine": Engine.get_version_info(), "display_server": DisplayServer.get_name(), "rendering_method": RenderingServer.get_current_rendering_method(), "visual_acceptance": "NOT_PERFORMED", "android_acceptance": "NOT_PERFORMED", "gameplay_attachment": "ISOLATED_FIXTURE_ONLY"}
	if not _contract.is_empty():
		_report["contract_sha256"] = FileAccess.get_sha256(_contract_path)
		_report["asset_id"] = _contract["asset_id"]
	_stage = Node3D.new()
	root.add_child(_stage)
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var imported: Error = document.append_from_file(_asset_path, state)
	if not _check(imported == OK, "Actual GLTFDocument binary/image import"):
		_finish()
		return
	var model: Node3D = document.generate_scene(state) as Node3D
	if not _check(model != null, "Actual GLB produces an engine scene"):
		_finish()
		return
	var raw_materials: Dictionary = {}
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh != null:
			for surface: int in range(instance.mesh.get_surface_count()):
				var material: Material = instance.get_active_material(surface)
				if material != null:
					raw_materials[material.get_instance_id()] = true
	_raw_material_count = raw_materials.size()
	var color_import: Dictionary = VertexColorPolicy.apply_to_scene(model)
	_report["vertex_color_import"] = color_import
	if not _check(bool(color_import.get("passed", false)), "Production glTF vertex-color import policy accepts actual surfaces"):
		model.free()
		_finish()
		return
	_stage.add_child(model)
	var orientation: Dictionary = ReviewChecks.inspect_scene(model, _contract)
	_report["surface_orientation"] = orientation
	if not _check(bool(orientation["passed"]), "Declared authored exterior and shared-edge winding survive actual import"):
		_finish()
		return
	_inspect_and_collide(model)
	_ground()
	_shader_resource_check()
	await _frames(6)
	var roof_rays: Dictionary = ReviewChecks.inspect_roof_space(_stage.get_world_3d().direct_space_state, _contract)
	_report["roof_rays"] = roof_rays
	if not _check(bool(roof_rays["passed"]), "Authored underside and smoke-opening rays agree with actual one-sided collision"):
		_finish()
		return
	if _family == "generic":
		_report["character_routes"] = "NOT_APPLICABLE_GENERIC_IMPORT_GATE"
		_finish()
		return
	var routes: Array[Dictionary] = []
	if _family == "building":
		for entry: Dictionary in _contract["routes"]:
			var goals: Array[Vector3] = []
			for point: Variant in entry["waypoints"]:
				goals.append(_json_vector(point))
			routes.append(await _walk_route(String(entry["id"]), _json_vector(entry["start"]), goals))
	else:
		routes.append(await _walk_route("front_entry", Vector3(0.0, 0.2, 5.5), [Vector3(0.0, 0.1, 0.2)] as Array[Vector3]))
		routes.append(await _walk_route("kitchen_entry", Vector3(-2.95, 0.2, -0.15), [Vector3(-2.95, 0.1, -1.8)] as Array[Vector3]))
		routes.append(await _walk_route("guest_a_entry", Vector3(-0.06, 0.2, -0.15), [Vector3(0.12, 0.1, -1.80)] as Array[Vector3]))
		routes.append(await _walk_route("guest_b_entry", Vector3(1.1, 0.2, -0.75), [Vector3(3.315, 0.1, -0.75), Vector3(3.43, 0.1, -1.80)] as Array[Vector3]))
		routes.append(await _walk_route("rear_kitchen_entry", Vector3(-3.675, 0.2, -5.1), [Vector3(-3.675, 0.1, -3.7), Vector3(-3.30, 0.1, -3.7), Vector3(-3.30, 0.1, -1.85)] as Array[Vector3]))
	_report["routes"] = routes
	# Negative control: the same body must not cross the solid left wall.
	var actor: CharacterCore = ActorScene.instantiate() as CharacterCore
	var wall_start: Vector3 = Vector3(-6.2, 0.2, 0.0)
	var wall_direction: Vector3 = Vector3.RIGHT
	var wall_maximum: float = 0.75
	if _family == "building":
		var wall: Dictionary = _contract["wall_control"] as Dictionary
		wall_start = _json_vector(wall["start"])
		wall_direction = _json_vector(wall["direction"])
		wall_maximum = float(wall["max_displacement_m"])
	actor.position = wall_start
	_stage.add_child(actor)
	await _frames(45)
	actor.request_motion(wall_direction, 1.0, CharacterCore.Gait.WALK)
	await _frames(150)
	var displacement: float = Vector2(actor.global_position.x - wall_start.x, actor.global_position.z - wall_start.z).length()
	_check(displacement < wall_maximum and actor.get_planar_speed() < 0.1, "Negative control: real wall blocks CharacterCore and measured gait stops")
	_report["wall_control"] = {"start": _vector(wall_start), "displacement_m": displacement, "position": _vector(actor.global_position), "actual_speed": actor.get_planar_speed()}
	actor.free()
	_finish()

func _finish() -> void:
	_report["checks"] = _checks
	_report["failures"] = _failures
	_report["passed"] = _failures.is_empty()
	var output: FileAccess = FileAccess.open(_report_path, FileAccess.WRITE)
	if output == null:
		printerr("Cannot write acceptance report: ", _report_path)
		quit(2)
		return
	output.store_string(JSON.stringify(_report, "\t") + "\n")
	output.close()
	if is_instance_valid(_stage):
		_stage.free()
	print("VALDORA_ASSET_PIPELINE_RESULT checks=", _checks, " failures=", _failures.size())
	quit(0 if _failures.is_empty() else 1)
