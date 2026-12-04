extends SceneTree
## Close-ups of named residents in the real village (new game, opening skipped
## through its own controls), with the playable camera's lighting and scenery.
## ++ <output> [profile,profile] [id,id,...]

const PROFILES := ["low", "balanced", "high", "very_high"]
var output := ""
var profiles: Array = ["balanced", "very_high"]
var ids: Array = ["julia", "silvanus", "sextus", "cassia", "aurelia", "decimus", "nerva", "livia", "priscilla", "fabius"]
const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
var world: World
var report := {"captures": [], "errors": []}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("A graphical viewport, isolated XDG directory and output path are required.")
		quit(2)
		return
	output = args[0]
	if args.size() > 1:
		profiles = Array(args[1].split(",", false)).filter(func(p): return p in PROFILES)
	if args.size() > 2:
		ids = Array(args[2].split(",", false))
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _figure(id: String) -> Node3D:
	var resident := world.get_cinematic_figure(id)
	if resident:
		return resident
	for node: Node in world.find_children(id, "", true, false):
		var figure := node.get_node_or_null("Figure") as Node3D
		if figure:
			return figure
	return null


func _run() -> void:
	# Setup the real game world from a clean model rather than waiting through
	# the interactive opening film and its mandatory choices on a CPU renderer.
	var render_loop := RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = false
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	world = World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_physics_process(false)
	world.set_process(false)
	world.set_presentation_time(4.0)
	for node: Node in world.get_tree().get_nodes_in_group("village_people"):
		if world.is_ancestor_of(node):
			node.set_process(false)
			node.set_physics_process(false)
	var camera: Camera3D = world._camera
	camera.current = true
	camera.near = 0.035
	await physics_frame
	await process_frame
	for profile: String in profiles:
		world.set_quality(profile)
		for id: String in ids:
			var figure := _figure(id)
			if figure == null or not figure.is_visible_in_tree() or not is_instance_valid(figure.body):
				report.errors.append("missing or hidden resident " + id)
				continue
			figure.sample_pose("idle", 0.25)
			var ground: Vector3 = figure.global_position - Vector3.UP * 0.9
			var facing: Vector3 = -figure.global_basis.z
			var rigs: Array[Node] = figure.body.find_children("*", "Skeleton3D", true, false)
			if rigs.is_empty():
				report.errors.append("missing rig " + id)
				continue
			var rig := rigs[0] as Skeleton3D
			var bone := rig.find_bone("Head")
			if bone < 0:
				report.errors.append("missing head bone " + id)
				continue
			var head: Vector3 = rig.global_transform * rig.get_bone_global_pose(bone).origin
			var target := head + Vector3.UP * 0.07
			camera.fov = 34
			# The earlier Julia frame contained only a wall. Choose a clear
			# camera line to the actual face, not a fake success on any PNG.
			var exclude: Array[RID] = []
			if figure.get_parent() is CollisionObject3D:
				exclude.append((figure.get_parent() as CollisionObject3D).get_rid())
			var camera_clear := false
			await physics_frame
			for distance: float in [1.05,0.82,0.60,0.43]:
				for angle: float in [0.0,0.35,-0.35,0.7,-0.7,1.0,-1.0]:
					var proposed := target + facing.normalized().rotated(Vector3.UP,angle) * distance + Vector3.UP*0.03
					var ray := PhysicsRayQueryParameters3D.create(target,proposed,1,exclude)
					if world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
						camera.global_position = proposed
						camera_clear = true
						break
				if camera_clear:
					break
			if not camera_clear:
				report.errors.append("face occluded by world geometry: " + id)
				continue
			camera.look_at(target, Vector3.UP)
			figure.refresh_lod(camera)
			if not is_instance_valid(figure.body):
				report.errors.append("missing body after LOD change " + id)
				continue
			figure.sample_pose("idle", 0.25)
			print("RESIDENT_LIVE_FRAMING ", profile, " ", id, " camera=", camera.global_position, " head=", target)
			RenderingServer.render_loop_enabled = true
			# The pose and camera are fixed. Read the framebuffer after their actual draw.
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			var name := "live-%s-%s-%dx%d.png" % [id, profile, root.size.x, root.size.y]
			var saved := root.get_texture().get_image().save_png(output.path_join(name))
			if saved != OK:
				report.errors.append("could not save " + name)
				continue
			report.captures.append({"id": id, "profile": profile, "file": name, "model": figure.body.scene_file_path,
				"lod": figure.detail, "ground": str(ground)})
			print("RESIDENT_LIVE_CAPTURE ", profile, " ", id, " ", figure.body.scene_file_path)
	var file := FileAccess.open(output.path_join("live-review.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  ") + "\n")
	file.close()
	print("RESIDENT_LIVE_REVIEW ", JSON.stringify(report.errors))
	RenderingServer.render_loop_enabled = render_loop
	world.free()
	quit(0 if report.errors.is_empty() else 1)
