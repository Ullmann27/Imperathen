extends "res://tests/i01_flow_test.gd"
## Sample the family in the playable opening (VID-A v4, Becher-Einstieg:
## docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md). --capture-dir saves
## matching camera frames.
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
	if label in ["i01_a_bed_turned"]:
		var camera: Camera3D = game.opening_director.camera
		check(camera.current and camera.is_position_in_frustum(mother.gaze_anchor()), label + " shows Julia's face through the game camera")
		ray.from = camera.global_position
		ray.to = mother.gaze_anchor()
		check(mother.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), label + " no scenery crosses the camera-to-face ray")
	check(error < 25.0, label + " mother faces " + listener_id)
	check(mother._social_focus.target() == listener, label + " tracks the actual conversation partner")
	observations.append({"moment":label, "listener":listener_id, "error_deg":snappedf(error,0.01), "obstructed":blocked, "model":mother.active_model_path})
	if not capture_dir.is_empty() and label in ["i01_a_bed_turned"]:
		_save_camera_frame(label)


## The working family of VID-A v4: Julia's eyes on the bread and on nobody,
## Silvanus with his back to the room at the hinge post; door shots show both.
func _observe_work(label: String, both_in_frame: bool) -> void:
	var mother: Person = game.world.get_cinematic_figure("julia")
	var father: Person = game.world.get_cinematic_figure("silvanus")
	if not check(mother != null and father != null and mother._gaze.available(), label + " has the live rigs"):
		return
	var bread: Vector3 = game.opening_director._anchor("i01_bread")
	var error := rad_to_deg(mother._gaze.direction_world().angle_to(bread - mother.gaze_anchor()))
	check(error < 30.0, label + " Julia's eyes stay on the bread (%.1f°)" % error)
	check(mother._social_focus.target() == null, label + " Julia answers nobody with her eyes")
	var to_post: Vector3 = game.world.to_global(I01.DOOR_POST) - father.global_position
	var facing: Vector3 = -(father.get_parent() as Node3D).global_basis.z
	var away := rad_to_deg(Vector2(facing.x, facing.z).angle_to(Vector2(to_post.x, to_post.z)))
	check(absf(away) < 30.0, label + " Silvanus faces the hinge post, his back to the room (%.1f°)" % away)
	var camera: Camera3D = game.opening_director.camera
	if both_in_frame:
		check(camera.current and camera.is_position_in_frustum(mother.gaze_anchor()) and camera.is_position_in_frustum(father.gaze_anchor()), label + " holds Julia and Silvanus in one frame")
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, mother.gaze_anchor(), 1)
		ray.hit_from_inside = true
		check(mother.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), label + " no scenery crosses the camera-to-Julia ray")
		# Figures are not on the collision layer: Silvanus himself must not
		# stand in the line to Julia's face (the 2.6 m establishing shot did).
		var head: Vector3 = father.gaze_anchor()
		var feet := Vector3(head.x, father.global_position.y, head.z)
		var near := Geometry3D.get_closest_points_between_segments(camera.global_position, mother.gaze_anchor(), feet, head + Vector3.UP * 0.15)
		var clearance: float = (near[0] as Vector3).distance_to(near[1])
		check(clearance > 0.28, label + " Silvanus does not hide Julia (%.2f m beside the line to her face)" % clearance)
	observations.append({"moment":label, "bread_error_deg":snappedf(error, 0.01), "father_off_post_deg":snappedf(away, 0.01), "camera":str(camera.global_position)})
	if not capture_dir.is_empty():
		_save_camera_frame(label)


func _goto(beat_id: String) -> void:
	while game.screen == "opening" and str(_beat().get("id", "")) != beat_id:
		game._opening_next()
	await process_frame


func _advance(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and game.screen == "opening":
		game._opening_process(1.0 / 60.0)
		left -= 1.0 / 60.0
		await process_frame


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
	var father: Person = game.world.get_cinematic_figure("silvanus")
	var boy: Person = game.world.get_cinematic_figure("player")
	check(not game.opening_voice.is_active(), "room establishes before the first spoken line")
	await _advance(0.6)
	var start_position := mother.global_position
	var table_yaw := mother.global_rotation.y
	await _observe_work("i01_a_room", true)
	await _goto("i01_a_joke")
	await _advance(1.0)
	check(game.opening_voice.is_active() and str(game.opening_voice.current.get("line_id", "")) == "I01_A_JOKE", "Silvanus' joke plays from the door")
	check(boy._social_focus.target() == father, "the boy looks to his father at the door")
	check(mother._social_focus.target() == null and absf(angle_difference(table_yaw, mother.global_rotation.y)) < deg_to_rad(1.0), "Julia does not look up at the joke and keeps working at the table")
	await _goto("i01_a_wait")
	await _advance(1.0)
	await _observe_work("i01_a_wait", true)
	await _goto("i01_a_hush")
	await _advance(1.2)
	check(mother._social_focus.target() == father, "at the coin Julia's eyes go to the door, to Silvanus")
	var to_father := father.gaze_anchor() - mother.gaze_anchor()
	var hush_error := rad_to_deg(mother._gaze.direction_world().angle_to(to_father))
	check(hush_error < 30.0, "Julia's gaze reaches the door (%.1f°)" % hush_error)
	var camera: Camera3D = game.opening_director.camera
	check(camera.is_position_in_frustum(mother.gaze_anchor()) and camera.is_position_in_frustum(father.gaze_anchor()), "the hush shows mother and father in one frame")
	observations.append({"moment":"i01_a_hush", "error_deg":snappedf(hush_error, 0.01)})
	if not capture_dir.is_empty():
		_save_camera_frame("i01_a_hush")
	await _goto("i01_a_bed")
	await _advance(1.5)
	await _observe("i01_a_bed_turned", "player")
	check(mother.global_position.distance_to(start_position) < 0.001, "Julia holds her place at the table through the film")
	await _advance(4.6 - game.opening_elapsed)
	var mark: Variant = mother._social_focus.target()
	check(mark is Node3D and str((mark as Node3D).name) == "GazeMark_shelf", "at „Regal“ Julia glances to the cup shelf (t=%.2f, target=%s)" % [game.opening_elapsed, str(mark.name) if mark is Node else str(mark)])
	await _advance(1.0)
	check(mother._social_focus.target() == boy, "and back to the boy")
	check(JSON.stringify(game.model.data) == before, "the film preserves the mission save")
	await _advance(30.0)
	await frames(12)
	check(game.screen == "playing" and not mother._posed, "film releases the actual mother to gameplay")
	var toward_table := Vector3(I01.POINTS.silvanus_table.x, mother.global_position.y, I01.POINTS.silvanus_table.y) - mother.global_position
	check(mother._gaze.direction_world().dot(toward_table.normalized()) > 0.6, "Julia faces the family table on return to play")
	_place(I01.POINTS.player_table)
	game._show_village_npc("julia")
	await frames(48)
	check(game.screen == "village_dialog", "real conversation opens at the table")
	check(not game.opening_voice.is_active(), "Julia does not voice her film question a second time")
	await _observe("live_dialogue", "player")
	game._resume()
	await frames(2)
	check(not mother._conversation_focused and mother._social_focus.partner != game.world._figure,"closing the conversation releases its focus")
	RenderingServer.render_loop_enabled = true
	game.queue_free()
	await frames()
	print("I01_FAMILY_EYELINE ",JSON.stringify({"checks":checks,"failures":failures,"observations":observations}))
	quit(0 if failures.is_empty() else 1)
