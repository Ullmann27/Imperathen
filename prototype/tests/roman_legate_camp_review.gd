extends SceneTree
## Explicit visual inspection of the exact static owner source in the real I-00
## Aquileia camp. Not imported, mounted on a rig, or assigned to a story ID.
const Camp := preload("res://scripts/cinematic/i00_stage.gd")
const Scenery := preload("res://scripts/cinematic/i00_camp_scenery.gd")
const SOURCE_SHA256 := "37941a85d642fefa241104333ec1b15d904ed2069a4a3348ca21d6b39fe60a15"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_absolute_path() or not args[1].is_absolute_path() or DisplayServer.get_name() == "headless":
		_fail("Give the exact private GLB and output directory as two absolute paths. A graphical Godot session is required.")
		return
	if not FileAccess.file_exists(args[0]) or FileAccess.get_sha256(args[0]) != SOURCE_SHA256:
		_fail("Owner source missing or unexpected SHA-256")
		return
	var document := GLTFDocument.new()
	var data := GLTFState.new()
	if document.append_from_file(args[0], data) != OK or not data.skins.is_empty() or not data.animations.is_empty():
		_fail("The exact source must be readable and static")
		return
	var model := document.generate_scene(data, 30) as Node3D
	if not is_instance_valid(model):
		_fail("No Godot scene generated from source")
		return
	DirAccess.make_dir_recursive_absolute(args[1])
	var camp := Camp.new()
	root.add_child(camp)
	camp.ensure_built()
	camp.set_presentation_paused(true)
	var marker := Node3D.new()
	marker.name = "StaticOwnerLegateReview"
	camp.add_child(marker)
	marker.position = Vector3(-1.70, 0.0, -3.70)
	var at := marker.global_position
	at.y = Scenery.grounded_elevation(Vector2(at.x, at.z))
	marker.global_position = at
	marker.add_child(model)
	var bounds := AABB()
	var count := 0
	for child: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box := marker.global_transform.affine_inverse() * child.global_transform * child.get_aabb()
		bounds = box if count == 0 else bounds.merge(box)
		count += 1
	if count != 1 or not is_equal_approx(bounds.size.y, 1.902796):
		_fail("Unexpected rest geometry")
		return
	var scale_factor := 1.78 / bounds.size.y
	model.scale = Vector3.ONE * scale_factor
	model.position.y = -bounds.position.y * scale_factor
	var day := WorldEnvironment.new()
	day.environment = Environment.new()
	day.environment.background_mode = Environment.BG_COLOR
	day.environment.background_color = Color("8ca5bc")
	day.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	day.environment.ambient_light_color = Color("f4ede0")
	day.environment.ambient_light_energy = 0.65
	root.add_child(day)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38.0, -25.0, 0.0)
	light.light_energy = 0.86
	root.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(camera)
	camera.make_current()
	for shot: Dictionary in [
		{"name": "Aquileia-Lager", "yaw": 21.0, "height": 0.95, "size": 2.67},
		{"name": "Aquileia-Profil", "yaw": 87.0, "height": 0.94, "size": 2.06},
		{"name": "Aquileia-Hand-und-Gesicht", "yaw": 24.0, "height": 1.18, "size": 1.25},
	]:
		var yaw := deg_to_rad(float(shot.yaw))
		var aim := at + Vector3(0, float(shot.height), 0)
		camera.position = aim + 3.6 * Vector3(sin(yaw), 0.13, cos(yaw))
		camera.size = float(shot.size)
		camera.look_at(aim)
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		if picture == null or picture.is_empty() or picture.save_png(args[1].path_join(shot.name + ".png")) != OK:
			_fail("Could not capture " + shot.name)
			return
	print("ROMAN_LEGATE_CAMP_REVIEW_OK sha256=", SOURCE_SHA256, " meshes=", count, " skins=0 clips=0 photos=3 anchored=", at)
	quit()

func _fail(reason: String) -> void:
	printerr("ROMAN_LEGATE_CAMP_REVIEW_FAIL ", reason)
	quit(1)
