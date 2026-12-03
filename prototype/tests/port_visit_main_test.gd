extends SceneTree
## Real Continue, original capsule and camera, touch pad, port decision and return.
const Entry := preload("res://main.tscn")
const Model := preload("res://scripts/domain/world_model.gd")
const Ports := preload("res://scripts/domain/port_journeys.gd")
const SAVE := "user://imperathen_campaign.json"
var game
var checks := 0
var failures := 0
var images := ""

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or FileAccess.file_exists(SAVE):
		quit(2)
		return
	images = OS.get_environment("IMPERATHEN_PORT_CAPTURE_PATH")
	if not images.is_empty():
		RenderingServer.render_loop_enabled = false
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func button(under: Node, title: String) -> Button:
	for node: Button in under.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.text == title:
			return node
	return null

func press(under: Node, title: String) -> bool:
	var control := button(under, title)
	check(is_instance_valid(control) and not control.disabled, "Reachable action: "+title)
	if not is_instance_valid(control) or control.disabled:
		return false
	control.pressed.emit()
	return true

func photograph(label: String) -> void:
	if images.is_empty() or DisplayServer.get_name()=="headless":
		return
	DirAccess.make_dir_recursive_absolute(images)
	for i in 3: await process_frame
	RenderingServer.force_draw(false)
	check(root.get_texture().get_image().save_png(images.path_join(label+".png"))==OK, "Live camera: "+label)

func run() -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i08_report_v5.json"))
	file.close()
	var model := Model.new()
	check(model.load_game(SAVE).ok, "Load genuine earned childhood campaign")
	var counter := Vector2(241,117.25)
	var floor_y := preload("res://scripts/world/regional_terrain.gd").surface_height(counter)
	model.set_player_position(Vector3(counter.x, floor_y + 1.15, counter.y))
	check(model.save_game(SAVE).ok, "Park at Weidenhof")
	root.size = Vector2i(960, 540)
	root.content_scale_size = Vector2i.ZERO
	game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	game.ui._finish_intro()
	game.ui.action_requested.emit("continue", {})
	await process_frame
	check(game.screen=="playing", "Normal Continue returns to the original world: "+game.screen)
	for id: String in ["ostia", "capua", "aquileia"]:
		if game.screen!="playing": break
		for tick in 90:
			await physics_frame
			if game.world._player.is_on_floor(): break
		check(game.world._player.is_on_floor(), "Weidenhof return stands on its real terrain")
		game.world._interact()
		check(game.screen=="port_routes", "Campaign counter opens routes")
		if game.screen!="port_routes": break
		var original: Node = game.world._figure
		var lens: Camera3D = game.world._camera
		var parked: Vector3 = game.world.get_player_position()
		if not press(game.ui, Ports.CITIES[id].route): break
		await physics_frame
		var visit = game.harbor
		check(game.screen=="port_visit" and is_instance_valid(visit), "Route starts: "+id)
		if not is_instance_valid(visit): break
		check(original==game.world._figure and lens==root.get_camera_3d(), "Exact original rig and lens: "+id)
		check(visit.district.speaker().resident_id==Ports.CITIES[id].actor, "Right individually cast contact")
		check(visit.talk_button.disabled, "Cannot talk across the district")
		var initial: Vector3 = visit.body.position
		var finger := InputEventScreenTouch.new()
		finger.index = 0
		finger.pressed = true
		finger.position = visit.pad.get_global_rect().get_center() + Vector2(0, -50)
		visit.pad._input(finger)
		for tick in 210:
			await physics_frame
			if not visit.talk_button.disabled: break
		finger.pressed = false
		visit.pad._input(finger)
		var travelled: float = initial.distance_to(visit.body.position)
		print("PORT_TOUCH ",id," metres=",travelled," grounded=",visit.body.is_on_floor())
		check(travelled>2.3 and visit.body.is_on_floor() and not visit.talk_button.disabled, "Real touch motion on district floor")
		await photograph(id+"-hof")
		var greeting: String = "Rutilus nach Valdora fragen" if id == "capua" else "Mit %s sprechen" % Ports.CITIES[id].speaker
		var pre_talk: Transform3D = lens.global_transform
		var pre_talk_fov := lens.fov
		if not press(visit, greeting): break
		for i in 3: await physics_frame
		var eye: Vector3 = visit.district.speaker().gaze_anchor()
		var screen_point := lens.unproject_position(eye) / Vector2(root.get_visible_rect().size)
		check(lens.is_position_in_frustum(eye) and screen_point.y > .22 and screen_point.y < .65, "The named speaker's face clears the choice panel: "+id+" "+str(screen_point))
		check(lens.global_position.distance_to(eye) < 2.15 and lens.global_position.distance_to(eye) > .55, "Read the original face in conversation: "+id)
		press(visit, "Weitergehen")
		check(lens.global_transform.is_equal_approx(pre_talk) and is_equal_approx(lens.fov,pre_talk_fov), "Dismissing the line restores the player's chosen lens: "+id)
		if not press(visit, greeting): break
		var choice: String = {"aquileia":"weigh","ostia":"share","capua":"letter"}[id]
		if not press(visit, Ports.CITIES[id].choices[choice].label): break
		check(Ports.state(game.model.data).answers[id]==choice and visit.status.text.contains(Ports.CITIES[id].choices[choice].reply),"Reply and persistent decision: "+id)
		# A frame at the exact button press precedes the actor's first gesture.
		# Let the normal speaker/listener performance reach its authored beat.
		for tick in 57:
			await physics_frame
		await photograph(id+"-gespraech")
		game._save(false)
		var restored := Model.new()
		check(restored.load_game(SAVE).ok and Ports.state(restored.data).city==id and absf(float(restored.data.player.position[0])-parked.x)<.03,"Android checkpoint keeps both coordinate systems")
		if id == "ostia":
			var saved_spot := Vector2(visit.body.position.x, visit.body.position.z)
			var outfit: String = original.active_model_path
			game.free()
			await process_frame
			game = Entry.instantiate()
			root.add_child(game)
			await process_frame
			game.ui._finish_intro()
			game.ui.action_requested.emit("continue", {})
			await physics_frame
			visit = game.harbor
			check(game.screen == "port_visit" and is_instance_valid(visit), "Continue resumes the saved district")
			if not is_instance_valid(visit): break
			var loaded_spot := Vector2(visit.body.position.x, visit.body.position.z)
			check(saved_spot.distance_to(loaded_spot) < .04 and Ports.state(game.model.data).answers[id] == choice, "Restore district spot and exact dialogue decision")
			original = game.world._figure
			lens = game.world._camera
			check(original.active_model_path == outfit and lens == root.get_camera_3d(), "Reopened campaign retains outfit and game camera")
		else:
			press(visit, "Weitergehen")
		press(visit, "Rückfahrt zum Weidenhof")
		check(game.screen=="playing" and game.world._figure==original and game.world._camera==lens and parked.distance_to(game.world.get_player_position())<.03, "Same person returns to the exact counter")
		await process_frame
	check(Ports.reports(game.model.data).size()==3,"All three stories are recorded at home")
	print("PORT_VISIT_MAIN checks=%d failures=%d" % [checks, failures])
	game.free()
	quit(1 if failures else 0)
