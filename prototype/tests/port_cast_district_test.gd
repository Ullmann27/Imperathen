extends SceneTree
## Test the actual four named actors and both port quarters. With a display
## and --pictures=/... this also saves both arrivals from a common camera.
const District := preload("res://scripts/world/port_district.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Registry := preload("res://scripts/visuals/meshy_character_registry.gd")
const Library := preload("res://scripts/visuals/meshy_motion_library.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const IDS := ["terentia", "philon", "rutilus", "malchio"]
var stage := Node3D.new()
var checks := 0
var failures := 0
var pictures := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pictures="):
			pictures = arg.trim_prefix("--pictures=")
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		printerr("PORT_CAST_FAIL " + message)
		failures += 1


func _run() -> void:
	root.add_child(stage)
	_check(
		not Cast.accepts("terentia", Registry.PATH % ["story_terentia", 0]),
		"Rejected first portrait must never re-enter through a stale overlay"
	)
	for id: String in IDS:
		_actor(id)
	var district := District.new()
	stage.add_child(district)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.current = true
	var light := DirectionalLight3D.new()
	stage.add_child(light)
	light.rotation_degrees = Vector3(-55, 28, 0)
	light.shadow_enabled = true
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("a1bac5")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("ebdfc7")
	sky.environment.ambient_light_energy = .66
	stage.add_child(sky)
	for city: String in ["aquileia", "ostia"]:
		district.build(city)
		var person := district.speaker() as Person
		var expected := "terentia" if city == "aquileia" else "philon"
		_check(
			is_instance_valid(person) and person.resident_id == expected,
			city + " has only its appointed host"
		)
		if not is_instance_valid(person):
			continue
		_check(
			person.body.global_position.is_equal_approx(Vector3(1.25, 0, -1)),
			city + " has the authored interaction point"
		)
		_check(
			district.has_node("RiverBarge" if city == "aquileia" else "TiberLighter"),
			city + " has its distinct moored vessel"
		)
		await physics_frame
		await physics_frame
		var space := stage.get_world_3d().direct_space_state
		for at in [Vector3(0, 0, 4), Vector3(0, 0, 1), Vector3(1.25, 0, 0)]:
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at - Vector3.UP, 1)
			var hit := space.intersect_ray(ray)
			_check(
				not hit.is_empty() and absf(hit.position.y) < .01,
				city + " player can reach counter on level solid ground"
			)
		if not pictures.is_empty():
			if DisplayServer.get_name() == "headless":
				_check(false, "Rendered capture requires a display")
				continue
			camera.fov = 59
			camera.look_at_from_position(Vector3(-2.5, 2.6, 5.2), Vector3(1, 1.1, -2.7))
			for frame in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			_check(
				picture.save_png(pictures.path_join(city + ".png")) == OK,
				city + " native renderer capture"
			)
	district.build("unknown")
	_check(
		district.speaker() == null and district.get_child_count() == 0,
		"Unknown district leaves no previous adult or scenery"
	)
	print("PORT_CAST_DISTRICT checks=%d failures=%d" % [checks, failures])
	stage.free()
	quit(0 if failures == 0 else 1)


func _actor(id: String) -> void:
	var actor := Person.new()
	stage.add_child(actor)
	_check(actor.configure_named_adult(id, 40), id + " original is installed")
	if not is_instance_valid(actor.body):
		actor.free()
		return
	for tier in 4:
		actor._reload(tier)
		var family: String = Registry.OWNER_STORY[id]
		var path := Registry.PATH % [family, tier]
		_check(
			(
				actor.active_model_path == path
				and Cast.accepts(id, path)
				and not Cast.accepts("sextus", path)
			),
			id + " unique LOD" + str(tier)
		)
		var skel := actor.body.find_child("Skeleton3D", true, false) as Skeleton3D
		var skin := actor.body.find_children("*", "MeshInstance3D", true, false).filter(
			func(n: MeshInstance3D) -> bool: return n.skin != null
		)
		_check(
			is_instance_valid(skel) and skel.get_bone_count() >= 28 and skin.size() == 1,
			id + " has its own skinned body"
		)
		_check(
			(
				skel.find_bone("Head") >= 0
				and skel.find_bone("Foot_R") >= 0
				and skel.find_bone("Hand_L") >= 0
			),
			id + " CharacterCore joints"
		)
		_check(
			(
				actor.animator.has_animation("idle")
				and actor.animator.has_animation("march")
				and actor.animator.has_animation("run")
			),
			id + " keeps all 3 of its own source movements"
		)
		if tier != 0:
			continue
		for key in ["march", "run"]:
			var poses: Array[Vector3] = []
			for phase in [.1, .55]:
				actor.animator.play(key)
				actor.animator.seek(actor.animator.get_animation(key).length * phase, true)
				poses.append(skel.get_bone_global_pose(skel.find_bone("Foot_L")).origin)
			_check(poses[0].distance_to(poses[1]) > .12, id + " original moving ankle " + key)
		actor.sample_pose("idle", .2)
		var ok := actor.sample_dialogue_performance(true, "port_report", 1.0, 4.0)
		_check(
			(
				ok
				and actor._dialog_performance.last_weight > .8
				and actor._dialog_performance.last_source == "talk_with_left_hand_raised"
			),
			id + " real named talk on calibrated clips"
		)
		actor.sample_dialogue_performance(false, "port_greet", 2.0, 4.0)
		_check(
			actor._dialog_performance.last_source == "listening_gesture",
			id + " actual listener reacts"
		)
		_check(
			not Library.ensure(actor.animator, skel, family, "left_jab_from_guard"),
			id + " only verified social library clips available"
		)
	actor.free()
