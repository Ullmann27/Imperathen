extends SceneTree

const OUTPUT := "/home/agent/imperathen-framebuffer-probe-20261201"

func _initialize() -> void:
	root.size = Vector2i(640, 360)
	var world := Node3D.new()
	root.add_child(world)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.055, 0.075, 0.12)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.82, 1.0)
	environment.ambient_light_energy = 0.7
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45.0, -30.0, 0.0)
	light.light_energy = 1.8
	world.add_child(light)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(4.0, 3.0)
	_add_mesh(world, floor_mesh, Vector3.ZERO, Color(0.24, 0.31, 0.36))
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.9, 0.9)
	_add_mesh(world, box, Vector3(-0.65, 0.45, 0.0), Color(0.95, 0.25, 0.12))
	var sphere := SphereMesh.new()
	sphere.radius = 0.48
	sphere.height = 0.96
	_add_mesh(world, sphere, Vector3(0.65, 0.48, 0.0), Color(0.08, 0.60, 0.95))
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(2.6, 2.3, 4.2)
	camera.look_at(Vector3(0.0, 0.35, 0.0), Vector3.UP)
	camera.current = true
	var overlay := CanvasLayer.new()
	root.add_child(overlay)
	var label := Label.new()
	label.position = Vector2(18.0, 14.0)
	label.text = "IMPERATHEN  |  FRAMEBUFFER PROBE\nGodot 4.7.2 / actual local render"
	label.add_theme_font_size_override("font_size", 18)
	overlay.add_child(label)
	_capture.call_deferred()

func _add_mesh(parent: Node3D, mesh: Mesh, position: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	instance.material_override = material
	parent.add_child(instance)

func _capture() -> void:
	for index in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	if rendered == null or rendered.is_empty():
		push_error("FRAMEBUFFER_PROBE_EMPTY")
		quit(2)
		return
	var result := rendered.save_png(OUTPUT + "/framebuffer.png")
	if result != OK:
		push_error("FRAMEBUFFER_PROBE_SAVE_FAILED: " + str(result))
		quit(3)
		return
	var renderer := {}
	for method: String in ["get_video_adapter_name", "get_video_adapter_vendor", "get_video_adapter_api_version"]:
		if RenderingServer.has_method(method):
			renderer[method] = str(RenderingServer.call(method))
	var receipt := {"status": "rendered", "width": rendered.get_width(), "height": rendered.get_height(),
		"renderer": renderer, "engine": Engine.get_version_info(), "display": OS.get_environment("DISPLAY"),
		"scope": "framebuffer capability only; no product acceptance"}
	var file := FileAccess.open(OUTPUT + "/renderer.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "  ") + "\n")
	file.close()
	print("FRAMEBUFFER_PROBE_PASS " + JSON.stringify(receipt))
	quit(0)
