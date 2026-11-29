extends SceneTree
## Actual Compatibility render gate. A dummy/headless renderer is rejected.
## Compile the candidate on real drawn meshes, capture dry/wet frames and verify
## a measurable image change. Software OpenGL is engine evidence, not Adreno QA.
const VertexColorPolicy: Script = preload("res://scripts/visuals/gltf_vertex_colors.gd")
var _asset: String = ""
var _output: String = ""
var _checks: int = 0
var _failures: Array[String] = []
var _stage: Node3D
var _materials: Array[ShaderMaterial] = []
var _colored_materials: Array[ShaderMaterial] = []
var _receipt: Dictionary = {}

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(arguments.size() - 1):
		if arguments[index] == "--asset":
			_asset = arguments[index + 1]
		elif arguments[index] == "--output":
			_output = arguments[index + 1]
	if _asset.is_empty() or _output.is_empty():
		printerr("Requires --asset GLB and --output report directory")
		quit(2)
		return
	_run.call_deferred()

func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(label)
		printerr("VALDORA_RENDER_FAIL ", label)
	return condition

func _frames(count: int) -> void:
	for _index: int in range(count):
		await process_frame
		await RenderingServer.frame_post_draw

func _image_metrics(picture: Image) -> Dictionary:
	picture.convert(Image.FORMAT_RGBA8)
	var bytes: PackedByteArray = picture.get_data()
	var total: float = 0.0
	var squares: float = 0.0
	var samples: int = 0
	for offset: int in range(0, bytes.size() - 3, 64):
		var luminance: float = (float(bytes[offset]) * 0.2126 + float(bytes[offset + 1]) * 0.7152 + float(bytes[offset + 2]) * 0.0722) / 255.0
		total += luminance
		squares += luminance * luminance
		samples += 1
	var mean: float = total / maxf(1.0, float(samples))
	return {"width": picture.get_width(), "height": picture.get_height(), "samples": samples, "mean_luminance": mean, "luminance_variance": maxf(0.0, squares / maxf(1.0, float(samples)) - mean * mean)}

func _difference(first: Image, second: Image) -> float:
	first.convert(Image.FORMAT_RGBA8)
	second.convert(Image.FORMAT_RGBA8)
	var a: PackedByteArray = first.get_data()
	var b: PackedByteArray = second.get_data()
	if a.size() != b.size() or a.is_empty():
		return -1.0
	var total: float = 0.0
	var samples: int = 0
	for offset: int in range(0, a.size() - 3, 64):
		for channel: int in range(3):
			total += absf(float(a[offset + channel]) - float(b[offset + channel])) / 255.0
			samples += 1
	return total / maxf(1.0, float(samples))

func _run() -> void:
	_receipt = {"asset": _asset, "asset_sha256": FileAccess.get_sha256(_asset), "engine": Engine.get_version_info(), "display_server": DisplayServer.get_name(), "rendering_method": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(), "android_acceptance": "NOT_PERFORMED", "visual_quality_acceptance": "NOT_PERFORMED"}
	if not _check(DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "gl_compatibility", "Actual Compatibility graphics context; dummy is rejected"):
		_finish()
		return
	_stage = Node3D.new()
	root.add_child(_stage)
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if not _check(document.append_from_file(_asset, state) == OK, "Actual GLB imported for drawing"):
		_finish()
		return
	var model: Node3D = document.generate_scene(state) as Node3D
	if not _check(model != null, "Actual imported model instantiates"):
		_finish()
		return
	var color_import: Dictionary = VertexColorPolicy.apply_to_scene(model)
	_receipt["vertex_color_import"] = color_import
	if not _check(bool(color_import.get("passed", false)), "Same production glTF color policy applies before actual drawing"):
		model.free()
		_finish()
		return
	_stage.add_child(model)
	var shader: Shader = load("res://shaders/valdora_prop_mobile.gdshader") as Shader
	if not _check(shader != null, "Actual prop shader resource exists"):
		_finish()
		return
	var uniforms: Array[String] = []
	for entry: Dictionary in shader.get_shader_uniform_list():
		uniforms.append(String(entry.get("name", "")))
	_check(uniforms.has("albedo_tex") and uniforms.has("normal_tex") and uniforms.has("orm_tex") and uniforms.has("wetness") and uniforms.has("use_vertex_color"), "Shader introspection exposes the actual compiled material contract")
	var bounds: AABB = AABB()
	var first: bool = true
	var surfaces: int = 0
	for item: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = item as MeshInstance3D
		if mesh.mesh == null:
			_check(false, "Imported mesh cannot be empty")
			continue
		var next_bounds: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		bounds = next_bounds if first else bounds.merge(next_bounds)
		first = false
		for surface: int in range(mesh.mesh.get_surface_count()):
			var imported: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
			if not _check(imported != null and imported.albedo_texture != null and imported.normal_texture != null and imported.roughness_texture != null, "Actual imported maps are bound to the candidate shader"):
				continue
			var material: ShaderMaterial = ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("albedo_tex", imported.albedo_texture)
			material.set_shader_parameter("normal_tex", imported.normal_texture)
			material.set_shader_parameter("orm_tex", imported.roughness_texture)
			material.set_shader_parameter("tint_color", Vector3(imported.albedo_color.r, imported.albedo_color.g, imported.albedo_color.b))
			material.set_shader_parameter("base_local_y", mesh.mesh.get_aabb().position.y)
			material.set_shader_parameter("wetness", 0.0)
			material.set_shader_parameter("dirt_strength", 0.0)
			material.set_shader_parameter("exposed_to_rain", false)
			material.set_shader_parameter("use_vertex_color", imported.vertex_color_use_as_albedo)
			var raw_colors: Variant = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
			if imported.vertex_color_use_as_albedo and raw_colors is PackedColorArray:
				for color: Color in raw_colors as PackedColorArray:
					if color.r < 0.999 or color.g < 0.999 or color.b < 0.999:
						_colored_materials.append(material)
						break
			mesh.set_surface_override_material(surface, material)
			_materials.append(material)
			surfaces += 1
	if not _check(surfaces > 0 and not first, "Candidate shader is assigned to actual nonempty model surfaces"):
		_finish()
		return
	var environment_node: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.40, 0.41, 0.42)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.92, 0.95, 1.0)
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	_stage.add_child(environment_node)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45.0, -35.0, 0.0)
	light.light_color = Color(1.0, 0.96, 0.90)
	light.light_energy = 1.2
	light.shadow_enabled = true
	_stage.add_child(light)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 500.0
	_stage.add_child(camera)
	var centre: Vector3 = bounds.get_center()
	var distance: float = maxf(1.5, bounds.size.length() * 0.5 / sin(deg_to_rad(20.0)) * 1.08)
	camera.global_position = centre + Vector3(1.25, 0.8, 1.4).normalized() * distance
	camera.look_at(centre, Vector3.UP)
	camera.make_current()
	await _frames(10)
	var dry: Image = root.get_texture().get_image()
	if not _check(dry != null and not dry.is_empty(), "Real viewport returns a nonempty rendered image"):
		_finish()
		return
	var dry_metrics: Dictionary = _image_metrics(dry)
	_check(float(dry_metrics["luminance_variance"]) > 0.001 and int(dry_metrics["width"]) >= 640 and int(dry_metrics["height"]) >= 480, "Rendered geometry has visible contrast and required dimensions")
	var dry_path: String = _output.path_join("compatibility_dry.png")
	_check(dry.save_png(dry_path) == OK, "Dry frame saved")
	var images: Array[Dictionary] = [{"path": dry_path.get_file(), "sha256": FileAccess.get_sha256(dry_path)}]
	if not _colored_materials.is_empty():
		for material: ShaderMaterial in _colored_materials:
			material.set_shader_parameter("use_vertex_color", false)
		await _frames(5)
		var uncolored: Image = root.get_texture().get_image()
		if not _check(uncolored != null and not uncolored.is_empty(), "Vertex-color toggle returns a real image"):
			_finish()
			return
		var uncolored_path: String = _output.path_join("compatibility_vertex_colors_off.png")
		_check(uncolored.save_png(uncolored_path) == OK, "Vertex-color negative-control frame saved")
		var color_difference: float = _difference(dry, uncolored)
		_check(color_difference > 0.00005, "Authored vertex-color opt-in measurably changes actual pixels")
		_receipt["vertex_color_pixel_gate"] = {"colored_surfaces": _colored_materials.size(), "mean_absolute_difference": color_difference, "passed": color_difference > 0.00005}
		images.append({"path": uncolored_path.get_file(), "sha256": FileAccess.get_sha256(uncolored_path)})
		for material: ShaderMaterial in _colored_materials:
			material.set_shader_parameter("use_vertex_color", true)
	else:
		_receipt["vertex_color_pixel_gate"] = {"status": "NOT_APPLICABLE_NO_AUTHORED_NONWHITE_COLORS"}
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("wetness", 1.0)
		material.set_shader_parameter("exposed_to_rain", true)
		material.set_shader_parameter("dirt_strength", 0.55)
	await _frames(5)
	var wet: Image = root.get_texture().get_image()
	if not _check(wet != null and not wet.is_empty(), "Wet material variant returns a real image"):
		_finish()
		return
	var wet_path: String = _output.path_join("compatibility_wet_dirt.png")
	_check(wet.save_png(wet_path) == OK, "Wet/dirt frame saved")
	var difference: float = _difference(dry, wet)
	_check(difference > 0.0005, "Shader uniform changes measurably affect real pixels")
	_receipt["surfaces_assigned_candidate"] = surfaces
	_receipt["dry_image_metrics"] = dry_metrics
	_receipt["wet_image_metrics"] = _image_metrics(wet)
	_receipt["mean_absolute_pixel_difference"] = difference
	images.append({"path": wet_path.get_file(), "sha256": FileAccess.get_sha256(wet_path)})
	_receipt["images"] = images
	_receipt["shader_sha256"] = FileAccess.get_sha256("res://shaders/valdora_prop_mobile.gdshader")
	_finish()

func _finish() -> void:
	_receipt["checks"] = _checks
	_receipt["failures"] = _failures
	_receipt["passed"] = _failures.is_empty()
	_receipt["engine_render"] = "PASS" if _failures.is_empty() else "FAILED"
	var file: FileAccess = FileAccess.open(_output.path_join("render_report.json"), FileAccess.WRITE)
	if file == null:
		printerr("Cannot write render receipt")
		quit(2)
		return
	file.store_string(JSON.stringify(_receipt, "\t") + "\n")
	file.close()
	if is_instance_valid(_stage):
		_stage.free()
	print("VALDORA_COMPATIBILITY_RENDER_RESULT checks=", _checks, " failures=", _failures.size())
	quit(0 if _failures.is_empty() else 1)
