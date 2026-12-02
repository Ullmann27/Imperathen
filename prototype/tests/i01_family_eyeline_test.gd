extends "res://tests/i01_flow_test.gd"
## Sample the family in the playable opening. --capture-dir saves matching camera frames.
const Person := preload("res://scripts/visuals/village_person.gd")
var observations: Array[Dictionary] = []
var alternate := false
var turn_frame := 0

func _observe(label: String, listener_id: String) -> void:
	var mother: Person = game.world.get_cinematic_figure("julia")
	var listener: Person = game.world.get_cinematic_figure(listener_id)
	if not check(mother != null and listener != null and mother._gaze.available() and listener._gaze.available(), label + " has both live rigs"):
		return
	var to_partner := listener.gaze_anchor() - mother.gaze_anchor()
	var error := rad_to_deg(mother._gaze.direction_world().angle_to(to_partner))
	var ray := PhysicsRayQueryParameters3D.create(mother.gaze_anchor(), listener.gaze_anchor(), 1)
	ray.exclude = [mother.get_parent().get_rid(), listener.get_parent().get_rid()]
	ray.hit_from_inside = true
	var blocked := not mother.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	check(not blocked, label + " has an unobstructed eye line")
	if label in ["i01_a_room_start", "i01_a_room_cut", "i01_a_choice_cut", "i01_a_react"]:
		var camera: Camera3D = game.opening_director.camera
		check(camera.current and camera.is_position_in_frustum(mother.gaze_anchor()), label + " shows Julia's face through the game camera")
		ray.from = camera.global_position
		ray.to = mother.gaze_anchor()
		check(mother.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), label + " no scenery crosses the camera-to-face ray")
		if label.begins_with("i01_a_room"):
			var eyes := camera.unproject_position(mother.gaze_anchor())
			for id: String in ["silvanus", "player"]:
				var other: Person = game.world.get_cinematic_figure(id)
				var separation := camera.unproject_position(other.gaze_anchor()).distance_to(eyes)
				check(separation > root.size.y * 0.07, label + " separates Julia's face from " + id + " in the wide shot")
	check(error < 25.0, label + " mother faces " + listener_id)
	check(mother._social_focus.target() == listener, label + " tracks the actual conversation partner")
	observations.append({"moment":label, "listener":listener_id, "error_deg":snappedf(error,0.01), "obstructed":blocked, "model":mother.active_model_path})
	if not capture_dir.is_empty() and label in ["i01_a_room_cut", "i01_a_choice_cut","i01_a_react"]:
		_save_camera_frame(label)


func _save_camera_frame(label: String) -> void:
	# Drawing without advancing the scene preserves the pose and the actual film camera.
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var overlay_visible: bool = game.opening_overlay.visible
	game.opening_overlay.hide()
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	check(image != null and not image.is_empty() and image.save_png(capture_dir.path_join(label + ".png")) == OK, "saved native frame " + label)
	game.opening_overlay.visible = overlay_visible


func _capture_silent_turn() -> void:
	if capture_dir.is_empty() or not "--turn-frames" in OS.get_cmdline_user_args():
		return
	if turn_frame % 4 == 0:
		_save_camera_frame("turn_%03d" % [turn_frame / 4])
	turn_frame += 1


func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = size
	if capture_on_demand:
		RenderingServer.render_loop_enabled = false
	game = Entry.instantiate()
	root.add_child(game)
	await frames()
	game.set_process(false)
	game.set_physics_process(false)
	game.ui._finish_intro()
	await _start()
	alternate = "--alternate" in OS.get_cmdline_user_args()
	if alternate:
		# Interior clearance on the other side of the family table.
		var at := Vector2(-14.85, 11.55)
		_place(at)
	if not capture_dir.is_empty():
		game.world.set_quality("low")
	var before := JSON.stringify(game.model.data)
	var mother: Person = game.world.get_cinematic_figure("julia")
	var start_position := mother.global_position
	var table_yaw := mother.global_rotation.y
	var partial_yaw := table_yaw
	check(not game.opening_voice.is_active(), "room establishes before the first spoken line")
	for id: String in ["i01_a_room","i01_a_table","i01_a_joke","i01_a_bed","i01_a_choice"]:
		while _beat().get("id","") != id and not game._film_choice_open(_beat()):
			game._opening_next()
		if id == "i01_a_table":
			check(game.opening_voice.is_active(), "the original first recording plays")
			await _observe("first_word", "player")
		var listener := "silvanus" if id == "i01_a_joke" else "player"
		for moment: String in ["start","cut"]:
			for tick in 16:
				if id == "i01_a_room":
					_capture_silent_turn()
				game._opening_process(1.0/60.0)
				await process_frame
			if moment == "cut" and not game._film_choice_open(_beat()):
				if id == "i01_a_room":
					while game.opening_elapsed < 1.65:
						_capture_silent_turn()
						game._opening_process(1.0 / 60.0)
						await process_frame
				else:
					game._opening_process(maxf(0.0, float(_beat().duration) * 0.65 - game.opening_elapsed))
			if id == "i01_a_room":
				var turn := absf(angle_difference(table_yaw, mother.global_rotation.y))
				if moment == "start":
					partial_yaw = mother.global_rotation.y
					check(turn > deg_to_rad(1.0), "Julia begins a visible turn before speaking")
				else:
					var direction: Vector3 = game.world.get_cinematic_figure("player").global_position - mother.global_position
					var intended := atan2(-direction.x, -direction.z)
					check(absf(angle_difference(mother.global_rotation.y, intended)) < deg_to_rad(1.0), "Julia finishes the turn toward the live boy before her line")
					check(absf(angle_difference(table_yaw, partial_yaw)) < turn - deg_to_rad(0.5), "the opening turn has intermediate poses")
					observations.append({"turn_deg":rad_to_deg(turn), "partial_deg":rad_to_deg(absf(angle_difference(table_yaw, partial_yaw))), "boy_position":str(game.world._player.global_position)})
			await _observe(id + "_" + moment, listener)
			check(mother.global_position.distance_to(start_position) < 0.001, id + " holds her place at the table")
	check(JSON.stringify(game.model.data) == before,"conversation preserves the mission save")
	await _press_choice("i01_help")
	await frames(9)
	await _observe("i01_a_react","player")
	game._opening_skip()
	game._opening_next()
	await frames(12)
	check(game.screen == "playing" and not mother._posed,"film releases the actual mother to gameplay")
	var toward_table := Vector3(I01.POINTS.silvanus_table.x, mother.global_position.y, I01.POINTS.silvanus_table.y) - mother.global_position
	check(mother._gaze.direction_world().dot(toward_table.normalized()) > 0.6,"Julia faces the family table on return to play")
	_place(I01.POINTS.player_table)
	game._show_village_npc("julia")
	await frames(48)
	check(game.screen == "village_dialog", "real conversation opens at the table")
	await _observe("live_dialogue", "player")
	game._resume()
	await frames(2)
	check(not mother._conversation_focused and mother._social_focus.partner != game.world._figure,"closing the conversation releases its focus")
	RenderingServer.render_loop_enabled = true
	game.queue_free()
	await frames()
	print("I01_FAMILY_EYELINE ",JSON.stringify({"checks":checks,"failures":failures,"observations":observations}))
	quit(0 if failures.is_empty() else 1)
