extends "res://tests/i01_flow_test.gd"
## Sample the family in the playable opening. --capture-dir saves matching camera frames.
const Person := preload("res://scripts/visuals/village_person.gd")
var observations: Array[Dictionary] = []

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
	check(error < 25.0, label + " mother faces " + listener_id)
	check(mother._social_focus.target() == listener, label + " tracks the actual conversation partner")
	observations.append({"moment":label, "listener":listener_id, "error_deg":snappedf(error,0.01), "obstructed":blocked, "model":mother.active_model_path})
	if not capture_dir.is_empty() and label in ["i01_a_choice_cut","i01_a_react"]:
		# Draw the exact measured pose without advancing the film or its actors.
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var overlay_visible: bool = game.opening_overlay.visible
		game.opening_overlay.hide()
		RenderingServer.force_draw(false)
		var image := root.get_texture().get_image()
		check(image != null and not image.is_empty() and image.save_png(capture_dir.path_join(label + ".png")) == OK, "saved native frame " + label)
		game.opening_overlay.visible = overlay_visible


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
	if not capture_dir.is_empty():
		game.world.set_quality("low")
	var before := JSON.stringify(game.model.data)
	var mother: Person = game.world.get_cinematic_figure("julia")
	var start_position := mother.global_position
	for id: String in ["i01_a_room","i01_a_table","i01_a_joke","i01_a_bed","i01_a_choice"]:
		while _beat().get("id","") != id and not game._film_choice_open(_beat()):
			game._opening_next()
		var listener := "silvanus" if id == "i01_a_joke" else "player"
		for moment: String in ["start","cut"]:
			for tick in 16:
				game._opening_process(1.0/60.0)
				await process_frame
			if moment == "cut" and not game._film_choice_open(_beat()):
				game._opening_process(maxf(0.0, float(_beat().duration) * 0.65 - game.opening_elapsed))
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
