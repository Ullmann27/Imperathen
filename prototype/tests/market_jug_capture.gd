extends SceneTree
## Render the same real I-03 save and the same user command on either revision.
## Generate the save with i03_flow_test.gd -- --handoff-fixture=/tmp/before.json.
var detail_view := false
var family := false
var fixture := ""
var output := ""
var frames: Array[Dictionary] = []
var skin_contact: Dictionary = {}
var failures: PackedStringArray


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--father":
			family = true
		if arg == "--detail":
			detail_view = true
		if arg.begins_with("--fixture="):
			fixture = arg.trim_prefix("--fixture=")
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or not FileAccess.file_exists(fixture) or not DirAccess.dir_exists_absolute(output) or not DirAccess.get_files_at(output).is_empty():
		quit(2)
		return
	OS.set_environment("IMPERATHEN_VEGETATION_SAFE", "1")
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	_run.call_deferred()


func _run() -> void:
	var game: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.ui._finish_intro()
	game.set_process(false)
	game.set_physics_process(false)
	var status: Dictionary = game.model.load_game(fixture)
	if not status.ok:
		printerr(status)
		quit(1)
		return
	game.session_started = true
	game.mode = "person"
	game.world.setup(game.model.data)
	game._resume()
	game.world.set_quality("low")
	game.world.set_presentation_time(14)
	game.world.look.set_conditions(14, {})
	var giver: Node3D = game.world._figure
	var receiver_id := "silvanus" if family else "cassia"
	var taker: Node3D = game.world.village_life_world.actors[receiver_id].get_node("Figure")
	for figure: Node3D in [giver, taker]:
		figure._reload(0)
		figure._check_lod = 1000000.0
	for tick: int in 24:
		await process_frame
	var props: Node3D = game.world.i01_props if family else game.world.i03_props
	var jug: Node3D = props._jug
	var view := SubViewport.new()
	view.size = Vector2i(640, 360)
	view.world_3d = game.world.get_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 39.0
	camera.far = 35.0
	var station: Vector3 = taker.get_parent_node_3d().global_position
	camera.global_position = station + Vector3(3.10, 1.56, 1.35)
	camera.look_at(station + Vector3(0.1, 0.96, 0.90))
	if detail_view:
		camera.fov = 33.0
		camera.global_position = station + Vector3(-2.10, 1.35, 0.72)
		camera.look_at(station + Vector3(0, 0.99, 0.42))
	if family:
		var pair := (giver.global_position - taker.global_position).slide(Vector3.UP).normalized()
		var centre := station + pair * 0.41 + Vector3.UP * 0.98
		var side := pair.cross(Vector3.UP)
		camera.fov = 43.0 if detail_view else 40.0
		camera.global_position = centre + side * (1.45 if detail_view else 3.2) + pair * 0.29 + Vector3.UP * 0.48
		camera.look_at(centre + Vector3.UP * 0.02)
	camera.make_current()
	var baseline_handle: int = jug.get_instance_id()
	var has_layer: bool = props.has_method("begin_handoff")
	if has_layer and props.handoff.has_signal("grip_confirmed"):
		props.handoff.grip_confirmed.connect(func() -> void:
			skin_contact = {"giver_handle":_nearest_skin(giver, "Hand_L", jug, props.JUG_GRIP),
				"receiver_support":_nearest_skin(taker, "Hand_R", jug, Vector3(-0.149,0.173,0))}
		)
	var command_result: Dictionary = {}
	var seen := false
	for tick: int in 240:
		await process_frame
		if tick == 16:
			command_result = game._command("village_childhood_action", {"action_id":"father_morning" if family else "i03_service_bring"})
		var phase := str(props.handoff.phase) if has_layer else ""
		if has_layer and not props.handoff.has_signal("grip_confirmed") and phase == "offer" and props.handoff.clock >= 0.55 and skin_contact.is_empty():
			skin_contact = {"giver_handle": _nearest_skin(giver, "Hand_L", jug, props.JUG_GRIP),
				"receiver_support": _nearest_skin(taker, "Hand_R", jug, Vector3(-0.149, 0.173, 0))}
		seen = seen or phase == "hold"
		if tick % 4 or (detail_view and not family and (tick < 128 or tick > 172)):
			continue
		var carried: bool = game.model.data.village.childhood.carried.has("water_jug" if family else "stall_water")
		var file := "%03d.png" % tick
		if DisplayServer.get_name() != "headless":
			view.render_target_update_mode = SubViewport.UPDATE_ONCE
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			if image == null or image.is_empty() or image.save_png(output.path_join(file)) != OK:
				failures.append("Could not read the native framebuffer")
		frames.append({"tick": tick, "file": file, "phase":phase, "visible":jug.is_visible_in_tree(),
			"same_instance": jug.get_instance_id() == baseline_handle, "sender_has_jug":carried})
	if has_layer and (not seen or skin_contact.is_empty()):
		failures.append("Handoff or original hand surfaces were not observed")
	for measure: Dictionary in skin_contact.values():
		if measure.get("samples", 0) < 12 or measure.get("pitcher_triangles", 0) < 1 or float(measure.get("nearest_ceramic_m", INF)) > 0.015:
			failures.append("Visible hand vertices did not approach the actual ceramic surface within 1.5 cm")
	if not command_result.get("ok", false):
		failures.append("Story rejected the transaction: " + str(command_result))
	var report := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"failures": Array(failures), "source_hz":15, "physics_hz":60,
		"fixture_sha256":FileAccess.get_sha256(fixture), "giver":giver.active_model_path, "receiver":taker.active_model_path,
		"pitcher_sha256":FileAccess.get_sha256("res://assets/legio/water_pitcher.glb"), "renderer":RenderingServer.get_current_rendering_method(),
		"camera":str(camera.global_transform), "fov":camera.fov, "skin_distance_m":skin_contact, "receiver_id":receiver_id, "frames":frames}, "\t"))
	report.close()
	print("I01_FATHER_CAPTURE " if family else "I03_NATIVE_CAPTURE ", failures, " skin=", skin_contact)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _nearest_skin(figure: Node3D, name: String, jug: Node3D, patch: Vector3) -> Dictionary:
	var contact := jug.to_global(patch)
	var faces: Array[PackedVector3Array] = []
	for ceramic: MeshInstance3D in jug.find_children("*", "MeshInstance3D", true, false):
		if not ceramic.is_visible_in_tree() or ceramic.mesh == null:
			continue
		var points := ceramic.mesh.get_faces()
		for i: int in range(0, points.size(), 3):
			var a := ceramic.to_global(points[i])
			var b := ceramic.to_global(points[i + 1])
			var c := ceramic.to_global(points[i + 2])
			if _triangle_gap(contact, a, b, c) <= 0.045:
				faces.append(PackedVector3Array([a, b, c]))
	var ceramic_gap := INF
	var skin_gap := INF
	var rig: Skeleton3D = figure._motion.skeleton
	var hand := rig.find_bone(name)
	var minimum := INF
	var count := 0
	for mesh: MeshInstance3D in figure.body.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null or mesh.skin == null or mesh.get_node_or_null(mesh.skeleton) != rig:
			continue
		var palette: Array[Transform3D] = []
		var hands: PackedInt32Array = []
		for i: int in mesh.skin.get_bind_count():
			var joint := rig.find_bone(mesh.skin.get_bind_name(i)) if not mesh.skin.get_bind_name(i).is_empty() else mesh.skin.get_bind_bone(i)
			if joint < 0:
				return {"samples":0}
			palette.append(rig.global_transform * rig.get_bone_global_pose(joint) * mesh.skin.get_bind_pose(i))
			if joint == hand:
				hands.append(i)
		for surface: int in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if not arrays[Mesh.ARRAY_BONES] is PackedInt32Array:
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var slots := joints.size() / vertices.size()
			var skin: Dictionary = {}
			for i: int in vertices.size():
				var hand_weight := 0.0
				for slot: int in slots:
					if joints[i * slots + slot] in hands:
						hand_weight += weights[i * slots + slot]
				if hand_weight < 0.6:
					continue
				var point := Vector3.ZERO
				for slot: int in slots:
					var at := i * slots + slot
					point += (palette[joints[at]] * vertices[i]) * weights[at]
				minimum = minf(minimum, point.distance_to(contact))
				if point.distance_to(contact) <= 0.12:
					skin[i] = point
				if point.distance_to(contact) <= 0.07:
					for tri: PackedVector3Array in faces:
						ceramic_gap = minf(ceramic_gap, _triangle_gap(point, tri[0], tri[1], tri[2]))
				count += 1
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var indexed := not indices.is_empty()
			for tri: int in range(0, indices.size() if indexed else vertices.size(), 3):
				var i0: int = indices[tri] if indexed else tri
				var i1: int = indices[tri + 1] if indexed else tri + 1
				var i2: int = indices[tri + 2] if indexed else tri + 2
				if not skin.has(i0) or not skin.has(i1) or not skin.has(i2):
					continue
				for face: PackedVector3Array in faces:
					skin_gap = minf(skin_gap, _surface_gap(PackedVector3Array([skin[i0], skin[i1], skin[i2]]), face))
					if skin_gap == 0.0:
						break
				if skin_gap == 0.0:
					break
	return {"skin_to_ceramic_m":skin_gap,"samples":count, "nearest_landmark_m":minimum, "pitcher_triangles":faces.size(), "nearest_ceramic_m":ceramic_gap}

func _triangle_gap(point: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var normal := (b - a).cross(c - a)
	var scale := normal.length_squared()
	if scale > 1e-14:
		var projected := point - normal * ((point - a).dot(normal) / scale)
		if (b - a).cross(projected - a).dot(normal) >= 0.0 and (c - b).cross(projected - b).dot(normal) >= 0.0 and (a - c).cross(projected - c).dot(normal) >= 0.0:
			return point.distance_to(projected)
	return minf(point.distance_to(Geometry3D.get_closest_point_to_segment(point, a, b)),
		minf(point.distance_to(Geometry3D.get_closest_point_to_segment(point, b, c)), point.distance_to(Geometry3D.get_closest_point_to_segment(point, c, a))))

func _surface_gap(one: PackedVector3Array, two: PackedVector3Array) -> float:
	var gap := INF
	for edge: int in 3:
		var next := (edge + 1) % 3
		if Geometry3D.segment_intersects_triangle(one[edge],one[next],two[0],two[1],two[2]) != null or Geometry3D.segment_intersects_triangle(two[edge],two[next],one[0],one[1],one[2]) != null:
			return 0.0
		gap = minf(gap, _triangle_gap(one[edge], two[0], two[1], two[2]))
		gap = minf(gap, _triangle_gap(two[edge], one[0], one[1], one[2]))
		for other: int in 3:
			var pair := Geometry3D.get_closest_points_between_segments(one[edge], one[next], two[other], two[(other + 1) % 3])
			gap = minf(gap, pair[0].distance_to(pair[1]))
	return gap
