extends SceneTree
## Render the production LOD0 faces in identical light, with three independent views.
const Person := preload("res://scripts/visuals/village_person.gd")
const VIEWS := [-32.0, 0.0, 32.0]
var out := ""
var port_cast := false
var stage := Node3D.new()
var lens := Camera3D.new()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	out = args[0]
	port_cast = "--port-cast" in args
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(800, 640)
	root.content_scale_size = Vector2i.ZERO
	root.add_child(stage)
	var lighting := WorldEnvironment.new()
	lighting.environment = Environment.new()
	lighting.environment.background_mode = Environment.BG_COLOR
	lighting.environment.background_color = Color("4f5757")
	lighting.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.environment.ambient_light_color = Color.WHITE
	lighting.environment.ambient_light_energy = .65
	stage.add_child(lighting)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 28, 0)
	key.light_energy = .82
	stage.add_child(key)
	stage.add_child(lens)
	lens.current = true
	lens.fov = 28
	var people := ["terentia","philon","rutilus","malchio"] if port_cast else ["julia","player","marcus"]
	for person: String in people:
		var actor := Person.new()
		stage.add_child(actor)
		if person == "julia" or port_cast:
			if not actor.configure_named_adult(person,38):
				quit(1)
				return
		else:
			actor.configure("player" if person=="player" else "companion","italia",12)
			if person=="player":
				actor.configure_meshy_youth(true,"civil")
		actor.set_cinematic_detail(true)
		actor.sample_pose("idle",.35)
		if not is_instance_valid(actor.body):
			quit(1)
			return
		var eye := actor.gaze_anchor()
		var front := -actor.global_basis.z
		for i in VIEWS.size():
			var place := eye + front.rotated(Vector3.UP,deg_to_rad(VIEWS[i]))*.79 + Vector3.UP*.035
			lens.look_at_from_position(place,eye-Vector3.UP*.018)
			for frame in 3: await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if img.is_empty() or img.save_png(out.path_join("%s-%d.png" % [person,i+1])) != OK:
				quit(1)
				return
		actor.free()
	print("FACE_REVIEW images=%d actual_character_rigs=%d" % [VIEWS.size()*people.size(),people.size()])
	stage.free()
	quit()
