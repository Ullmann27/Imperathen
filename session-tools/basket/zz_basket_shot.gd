extends SceneTree
const Person := preload("res://scripts/visuals/village_person.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := OS.get_environment("SHOT_DIR")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	root.add_child(sun)
	var actor := Person.new()
	root.add_child(actor)
	actor.configure_resident("italia", 35, "civilian_man", 3, null, "vil:gaius" if AdultCast.complete("gaius") else "test-resident")
	actor.set_resident_prop("basket")
	actor.drive(0.0)
	var camera := Camera3D.new()
	camera.fov = 30.0
	root.add_child(camera)
	camera.current = true
	for frame in 20:
		await process_frame
	for lod in [0, 1]:
		if lod == 1:
			actor._reload(1)
			for frame in 10:
				await process_frame
		var skeleton: Skeleton3D = actor._motion.skeleton
		var hand: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("LeftHandMiddle1")).origin)
		var front: Vector3 = skeleton.global_basis.z.normalized()
		var side: Vector3 = skeleton.global_basis.x.normalized()
		var views := {"front": front * 0.55 + Vector3.UP * 0.08, "outside": side * 0.55 + Vector3.UP * 0.05, "inside": -side * 0.5 + front * 0.2 + Vector3.UP * 0.05, "back": -front * 0.55 + Vector3.UP * 0.12, "body": front * 2.6 + side * 0.8 + Vector3.UP * 0.2}
		for view: String in views:
			camera.fov = 30.0 if view != "body" else 38.0
			var target := hand if view != "body" else hand + Vector3.UP * 0.1 - side * 0.2
			camera.look_at_from_position(target + views[view], target, Vector3.UP)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("%s/basket_lod%d_%s.png" % [out, lod, view])
	quit(0)
