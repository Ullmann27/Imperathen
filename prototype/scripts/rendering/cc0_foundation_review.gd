extends Node3D
## Genuine imported material review, independent of gameplay state.
const Materials = preload("res://scripts/rendering/cc0_material_library.gd")
const LandSurface = preload("res://scripts/world/land/land_surface.gd")
var specimens: Array[MeshInstance3D] = []


func _ready() -> void:
	_build_lighting()
	var floor_mesh: PlaneMesh = PlaneMesh.new()
	floor_mesh.size = Vector2(24.0, 20.0)
	floor_mesh.subdivide_width = 32
	floor_mesh.subdivide_depth = 32
	var floor_material: Material = LandSurface.make_terrain() if LandSurface.material_source() == "cc0" else Materials.make_material("forest_floor", floor_mesh.size)
	# Regional terrain COLOR holds blend weights, not albedo. A primitive's
	# implicit white COLOR would falsely request full scrub and bare rock.
	var arrays: Array = floor_mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedColorArray = PackedColorArray()
	weights.resize(vertices.size())
	weights.fill(Color(0.0, 0.0, 0.0, 1.0))
	arrays[Mesh.ARRAY_COLOR] = weights
	var ground: ArrayMesh = ArrayMesh.new()
	ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_add_specimen(ground, floor_material, Vector3.ZERO, "ForestFloor")
	_build_rocks()
	_build_wood()
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.position = Vector3(8.6, 7.5, 11.5)
	camera.look_at(Vector3(-0.8, 0.0, -0.2), Vector3.UP)
	camera.fov = 43.0
	camera.far = 80.0
	camera.current = true
	_build_labels()
	_capture_if_requested()


func _build_lighting() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.13, 0.16, 0.19)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.71, 0.77, 0.86)
	environment.ambient_light_energy = 0.45
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30.0, 145.0, 0.0)
	fill.light_color = Color(0.72, 0.82, 1.0)
	fill.light_energy = 0.20
	add_child(fill)


func _add_specimen(mesh: Mesh, material: Material, location: Vector3, node_name: String) -> MeshInstance3D:
	var specimen: MeshInstance3D = MeshInstance3D.new()
	specimen.name = node_name
	specimen.mesh = mesh
	specimen.material_override = material
	specimen.position = location
	add_child(specimen)
	specimens.append(specimen)
	return specimen


func _build_rocks() -> void:
	var positions: Array[Vector3] = [Vector3(-4.5, 0.64, -1.4), Vector3(-2.8, 0.43, -2.4), Vector3(-5.5, 0.31, 0.9), Vector3(3.8, 0.48, -3.8)]
	var scales: Array[Vector3] = [Vector3(1.4, 0.8, 1.05), Vector3(1.0, 0.55, 0.8), Vector3(0.65, 0.4, 0.72), Vector3(1.2, 0.6, 1.0)]
	for index: int in positions.size():
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 40
		sphere.rings = 24
		var rock: MeshInstance3D = _add_specimen(sphere, Materials.make_material("rock_01", Vector2(5.0, 2.5)), positions[index], "Rock_%d" % index)
		rock.scale = scales[index]
		rock.rotation.y = float(index) * 0.61


func _build_wood() -> void:
	var material: StandardMaterial3D = Materials.make_material("fine_grained_wood", Vector2(2.5, 0.30))
	for index: int in 9:
		var plank: BoxMesh = BoxMesh.new()
		plank.size = Vector3(2.5, 0.12, 0.29)
		var piece: MeshInstance3D = _add_specimen(plank, material, Vector3(1.4, 0.075, float(index) * 0.33 - 0.9), "Plank_%d" % index)
		piece.rotation.y = sin(float(index) * 1.1) * 0.015
	for index: int in 2:
		var post: CylinderMesh = CylinderMesh.new()
		post.top_radius = 0.10
		post.bottom_radius = 0.13
		post.height = 1.4
		post.radial_segments = 24
		_add_specimen(post, Materials.make_material("fine_grained_wood", Vector2(0.72, 1.4)), Vector3(2.8, 0.7, float(index) * 2.4 - 0.7), "Post_%d" % index)


func _build_labels() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var labels: Array[String] = ["IMPERATHEN  /  MATERIALSTUDIE", "Poly Haven CC0 · Waldboden, Stein und Holz · echte Godot-Compatibility-Ausgabe", "Technische Prüfszene · 1K-PBR-Ableitungen · keine Android-Leistungsmessung"]
	var positions: Array[Vector2] = [Vector2(36, 26), Vector2(36, 65), Vector2(36, 840)]
	for index: int in labels.size():
		var label: Label = Label.new()
		label.position = positions[index]
		label.text = labels[index]
		label.add_theme_font_size_override("font_size", 28 if index == 0 else 17)
		layer.add_child(label)


func _capture_if_requested() -> void:
	var capture_path: String = ""
	var baseline_path: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			capture_path = argument.trim_prefix("--capture=")
		if argument.begins_with("--baseline="):
			baseline_path = argument.trim_prefix("--baseline=")
	if capture_path.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		push_error("Visible renderer required")
		get_tree().quit(2)
		return
	for frame: int in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var status: Error = get_viewport().get_texture().get_image().save_png(capture_path)
	if status != OK:
		get_tree().quit(3)
		return
	if not baseline_path.is_empty():
		for specimen: MeshInstance3D in specimens:
			var material: StandardMaterial3D = StandardMaterial3D.new()
			material.albedo_color = Color(0.32, 0.28, 0.22)
			material.roughness = 0.8
			specimen.material_override = material
		for frame: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		status = get_viewport().get_texture().get_image().save_png(baseline_path)
	print("CC0_CAPTURE ", capture_path, " status=", status)
	get_tree().quit(0 if status == OK else 4)
