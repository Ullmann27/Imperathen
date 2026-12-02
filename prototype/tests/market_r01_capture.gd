extends SceneTree
## Actual market goods with a fixture tabletop, camera and light.
## Desktop Compatibility rendering only, not full village or Fold7 acceptance.

const Dressing := preload("res://scripts/world/village/settlement_dressing.gd")
const Art := preload("res://scripts/world/village_art.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_environment("IMPERATHEN_MARKET_CAPTURE_DIR")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		printerr("MARKET_R01_CAPTURE_BLOCKED: interactive renderer and output directory required")
		quit(2)
		return
	root.size = Vector2i(1280, 720)
	var holder := Node3D.new()
	root.add_child(holder)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("67614f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e6e1d3")
	environment.ambient_light_energy = 0.63
	var scene_light := WorldEnvironment.new()
	scene_light.environment = environment
	holder.add_child(scene_light)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -32, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	holder.add_child(sun)
	var dressing := Dressing.new()
	holder.add_child(dressing)
	var colors := {"wood":"74614a", "clay":"a56343", "light_clay":"c18b5e",
		"linen":"c8b88d", "straw":"a79558", "leaf":"6c7945", "red_cloth":"8e5140"}
	for material_name: String in colors:
		dressing._materials[material_name] = Art.material(Color(colors[material_name]))
	dressing._jar_mesh = dressing._vessel_mesh([Vector2(.15,0),Vector2(.25,.12),Vector2(.31,.36),
		Vector2(.24,.57),Vector2(.12,.65),Vector2(.115,.76),Vector2(.14,.77),Vector2(.14,.81),
		Vector2(.095,.81),Vector2(.095,.72),Vector2(.08,.66)])
	dressing._make_market_goods()
	var market := dressing.get_node("MarketDeliveries") as Node3D
	dressing.position = -market.position
	Art.box(holder, Vector3(3.1, .085, .88), Vector3(0, .8975, .15), Art.material(Color("927151")))
	for x: float in [-1.4, 1.4]:
		for z: float in [-.19, .48]:
			Art.box(holder, Vector3(.105, .86, .105), Vector3(x, .43, z), Art.material(Color("6e5038")))
	Art.box(holder, Vector3(12, .12, 12), Vector3(0, -.06, 0), Art.material(Color("9e8d70")))
	for group: Node3D in dressing._groups:
		Art.batch_static(group, dressing._interactive)
	var camera := Camera3D.new()
	holder.add_child(camera)
	camera.position = Vector3(2.4, 2.0, 4.65)
	camera.look_at(Vector3(0, .59, -.2))
	camera.fov = 43.0
	camera.current = true
	for profile: String in ["low", "high"]:
		dressing.set_quality(profile)
		if profile == "high":
			for entry: Dictionary in dressing._market_variants:
				if not is_instance_valid(entry.detail):
					printerr("MARKET_R01_CAPTURE_BLOCKED: pinned original GLBs are not loaded")
					quit(1)
					return
		for frame: int in 3:
			await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		if shot == null or shot.is_empty() or shot.save_png(out.path_join("valdora_market_" + profile + ".png")) != OK:
			printerr("MARKET_R01_CAPTURE_BLOCKED: frame could not be saved")
			quit(1)
			return
	print("MARKET_R01_CAPTURE_PASS low high")
	quit()
