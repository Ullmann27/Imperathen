extends SceneTree
## Sample Capua's actual actor and his original near rigs. Matched close-ups
## keep the camera, fitted body, pose and light fixed while the mouth changes.
const School := preload("res://scripts/world/capua_ludus_scene.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
var checks := 0
var failures := 0
var pictures := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pictures="):
			pictures = arg.trim_prefix("--pictures=")
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("RUTILUS_SMILE_FAIL " + message)


func _run() -> void:
	var school := School.new()
	root.add_child(school)
	school.build("capua")
	school.set_process(false)
	var actor := school.speaker_by_id("rutilus") as Person
	check(actor != null, "Named actor present in school")
	if actor == null:
		quit(1)
		return
	actor.set_process(false)
	actor.set_cinematic_detail(false)
	for tier in [0, 1, 2, 3]:
		actor._reload(tier)
		var mesh := (
			actor.body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		)
		var smile := mesh.find_blend_shape_by_name("Smile")
		check((smile >= 0) == (tier < 2), "Only near original meshes carry the fitted expression")
		check(
			(
				mesh.find_blend_shape_by_name("Blink_L") == -1
				and mesh.find_blend_shape_by_name("eyes_closed") == -1
			),
			"Rejected eyelid stays out"
		)
		check(
			not actor._face._targets.is_empty() if tier < 2 else actor._face._targets.is_empty(),
			"Real expression binding at correct LOD"
		)
		if smile < 0:
			continue
		for sample in [[.05, false], [.74, true], [1.80, false]]:
			var ok := actor.sample_dialogue_performance(
				true, "capua_rutilus_hearth", sample[0], 8.0
			)
			var weight := mesh.get_blend_shape_value(smile)
			check(
				ok and (weight > .95 if sample[1] else weight < .10),
				"Start, peak and natural release of the warm recollection"
			)
		actor.sample_dialogue_performance(true, "capua_rutilus", .74, 8.0)
		check(
			mesh.get_blend_shape_value(smile) < .10, "Another school line has no recollection smile"
		)
		actor.sample_dialogue_performance(false, "capua_rutilus_hearth", .74, 8.0)
		check(
			mesh.get_blend_shape_value(smile) < .10,
			"Listening does not trigger the speaker's smile"
		)
		actor.sample_dialogue_performance(true, "capua_rutilus_hearth", .74, 8.0)
		actor.reset_motion()
		check(
			is_zero_approx(mesh.get_blend_shape_value(smile)),
			"Interrupting dialogue releases both mouth corners"
		)
	if not pictures.is_empty():
		await _capture(school, actor)
	print("RUTILUS_SMILE_RESULT checks=%d failures=%d" % [checks, failures])
	school.free()
	quit(0 if failures == 0 else 1)


func _capture(school: Node3D, actor: Person) -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "Rendering requires an actual display")
		return
	root.size = Vector2i(800, 640)
	root.content_scale_size = Vector2i.ZERO
	actor.set_cinematic_detail(true)
	actor._reload(0)
	actor.sample_dialogue_performance(true, "capua_rutilus_hearth", .74, 8.0)
	var face := actor.body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var slot := face.find_blend_shape_by_name("Smile")
	if slot < 0:
		check(false, "No fitted production expression")
		return
	var shown := face.get_blend_shape_value(slot)
	var key := DirectionalLight3D.new()
	school.add_child(key)
	key.rotation_degrees = Vector3(-42, 25, 0)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("646e68")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = .64
	school.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 26
	school.add_child(cam)
	cam.current = true
	var eye := actor.gaze_anchor()
	for angle in [0, 35]:
		var forward := (-actor.global_basis.z).rotated(Vector3.UP, deg_to_rad(angle))
		cam.look_at_from_position(eye + forward * .84 + Vector3.UP * .025, eye - Vector3.UP * .07)
		for enabled in [false, true]:
			face.set_blend_shape_value(slot, shown if enabled else 0)
			for frame in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var pic := root.get_texture().get_image()
			check(
				(
					pic.save_png(
						pictures.path_join("%s-%d.png" % ["smile" if enabled else "neutral", angle])
					)
					== OK
				),
				"Matched portrait saved"
			)
