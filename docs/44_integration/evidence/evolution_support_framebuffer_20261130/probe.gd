extends SceneTree

const OUTPUT := "/home/agent/imperathen-framebuffer-probe"

func _initialize() -> void:
    _render.call_deferred()

func _material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.55
    return material

func _adapter(method: String) -> String:
    return str(RenderingServer.call(method)) if RenderingServer.has_method(method) else "unavailable"

func _render() -> void:
    root.size = Vector2i(512, 320)
    var world := Node3D.new()
    root.add_child(world)
    var backdrop := WorldEnvironment.new()
    backdrop.environment = Environment.new()
    backdrop.environment.background_mode = Environment.BG_COLOR
    backdrop.environment.background_color = Color(0.04, 0.07, 0.12)
    backdrop.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    backdrop.environment.ambient_light_color = Color(0.6, 0.7, 0.85)
    backdrop.environment.ambient_light_energy = 0.55
    world.add_child(backdrop)
    var light := DirectionalLight3D.new()
    light.light_energy = 1.7
    light.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
    light.shadow_enabled = true
    world.add_child(light)
    var floor_mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(6.5, 5.5)
    floor_mesh.mesh = plane
    floor_mesh.material_override = _material(Color(0.16, 0.22, 0.30))
    world.add_child(floor_mesh)
    var cube := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(1.15, 1.35, 1.15)
    cube.mesh = box
    cube.material_override = _material(Color(0.8, 0.16, 0.11))
    cube.position = Vector3(-0.9, 0.675, 0.0)
    cube.rotation_degrees.y = 25.0
    world.add_child(cube)
    var sphere := MeshInstance3D.new()
    var sphere_mesh := SphereMesh.new()
    sphere_mesh.radius = 0.65
    sphere_mesh.height = 1.3
    sphere.mesh = sphere_mesh
    sphere.material_override = _material(Color(0.92, 0.65, 0.13))
    sphere.position = Vector3(0.95, 0.65, 0.0)
    world.add_child(sphere)
    var camera := Camera3D.new()
    camera.position = Vector3(3.4, 2.8, 5.5)
    camera.fov = 49.0
    world.add_child(camera)
    camera.look_at(Vector3(0.0, 0.6, 0.0))
    camera.current = true
    var overlay := Label.new()
    overlay.text = "IMPERATHEN | FRAMEBUFFER CAPABILITY PROBE"
    overlay.position = Vector2(12.0, 12.0)
    overlay.add_theme_font_size_override("font_size", 13)
    root.add_child(overlay)
    for tick: int in range(6):
        await process_frame
    await RenderingServer.frame_post_draw
    var captured: Image = root.get_texture().get_image()
    if captured == null or captured.is_empty():
        push_error("Framebuffer produced no image")
        quit(1)
        return
    var sampled_colors: Dictionary = {}
    for y: int in range(0, captured.get_height(), 4):
        for x: int in range(0, captured.get_width(), 4):
            sampled_colors[captured.get_pixel(x, y).to_html()] = true
    var save_error: Error = captured.save_png(OUTPUT + "/framebuffer.png")
    var report: Dictionary = {
        "scope": "local framebuffer capability; controlled geometry only",
        "product_gate_passed": false,
        "android_device_test": false,
        "engine": Engine.get_version_info(),
        "renderer_name": _adapter("get_video_adapter_name"),
        "renderer_vendor": _adapter("get_video_adapter_vendor"),
        "renderer_api_version": _adapter("get_video_adapter_api_version"),
        "rendering_method": ProjectSettings.get_setting("rendering/renderer/rendering_method"),
        "width": captured.get_width(),
        "height": captured.get_height(),
        "sampled_distinct_colors": sampled_colors.size(),
        "image_save_error": save_error,
        "passed": save_error == OK and sampled_colors.size() > 32
    }
    var output := FileAccess.open(OUTPUT + "/renderer.json", FileAccess.WRITE)
    if output == null:
        push_error("Cannot write renderer evidence")
        quit(1)
        return
    output.store_string(JSON.stringify(report, "  ") + "\n")
    output.close()
    print("IMPERATHEN_FRAMEBUFFER_CAPABILITY ", JSON.stringify(report))
    quit(0 if bool(report["passed"]) else 1)
