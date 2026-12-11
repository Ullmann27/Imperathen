extends SceneTree
## Continue an earned I-04 save through production Main and the real station
## interaction path. Stage setup uses the original mission fixture.
const Entry := preload("res://main.tscn")
const Model := preload("res://scripts/domain/world_model.gd")
const Survival := preload("res://scripts/domain/player_survival.gd")
const Childhood := preload("res://scripts/story/village_childhood.gd")
const Support := preload("res://tests/i03_support.gd")
const SAVE := "user://imperathen_campaign.json"
const SPOTS := {"plot_east":Vector3(12.5, 1.35, -14.1), "thresh":Vector3(12.5, 1.35, -11.3), "winnow":Vector3(15.6, 1.35, -11.3), "mill":Vector3(15.6, 1.35, -7.7), "oven":Vector3(12.2, 1.35, -7.7)}
var checks := 0
var failures := 0
var game: Node
var photos := ""

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or FileAccess.file_exists(SAVE):
		quit(2)
		return
	photos = OS.get_environment("IMPERATHEN_FARM_CAPTURE_PATH")
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _run() -> void:
	var file := FileAccess.open(SAVE,FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i02_correct_v5.json"))
	file.close()
	var model := Model.new()
	_check(model.load_game(SAVE).ok,"Load original starting fixture")
	for i in 70:
		var step := Childhood.view(model.data)
		if step.get("stage") == "i04_topic" or not _advance_mission(model,step):
			break
	_check(Childhood.current_step(model.data).get("id") == "i04_topic", "Existing I01–03 route is completed without farm shortcuts")
	model.set_player_position(SPOTS.plot_east)
	Survival.state(model.data).food = 45.0
	_check(model.save_game(SAVE).ok,"Valid earned start at the real wheat field")
	game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.ui._finish_intro()
	game.ui.action_requested.emit("continue",{})
	for i in 35:
		await physics_frame
	_check(game.screen == "playing","Normal Continue admits the proven original village")
	if game.screen != "playing":
		_finish()
		return
	var quest: Array = game.model.data.village.childhood.completed.duplicate()
	var named := game.world.get_node_or_null("FrontierVillage/ValdoraFarm") as Node3D
	_check(is_instance_valid(named) and named.visible,"Physical farm exists on the original Valdora scene")
	if not is_instance_valid(named):
		_finish()
		return
	var last := game.world.get_player_position() as Vector3
	_check(Vector2(last.x,last.z).distance_to(Vector2(12.5,-14.1)) < .5 and game.world._player.is_on_floor(),"Actual player stands on farm ground")
	await _use("plot_east","Boden lockern")
	await _use("plot_east","Weizen säen")
	game.model.advance(18.0)
	await _use("plot_east","Beet jäten")
	game.model.advance(31.0)
	await _picture("01-Weizen-erntereif","plot_east")
	await _use("plot_east","Ähren ernten")
	_check(game.model.data.world_state.farm.sheaves == 2,"Real interaction at plot produces two sheaves")
	await _walk("thresh")
	await _picture("02-Tenne","thresh")
	await _use("thresh","Ähren ausdreschen")
	await _walk("winnow")
	await _picture("03-Worfelkorb-und-Sieb","winnow")
	await _use("winnow","Worfeln und sieben")
	await _walk("mill")
	await _picture("04-Handdrehmuehle","mill")
	await _use("mill","Körner mahlen")
	await _walk("oven")
	await _use("oven","Mehl und Wasser kneten")
	await _use("oven","Unter der Tonhaube backen")
	game.model.advance(14.0)
	await _picture("05-Verzehrfertiges-Brot","oven")
	await _use("oven","Frisches Brot mitnehmen")
	_check(game.model.data.world_state.farm.bread == 2,"Physical end station gives two bread portions")
	game._pause()
	game.ui.action_requested.emit("provisions",{})
	var food: float = Survival.state(game.model.data).food
	var pressed := false
	for button: Button in game.ui._screen.find_children("*","Button",true,false):
		if button.text.begins_with("Eigenes Weizenbrot essen"):
			button.pressed.emit()
			pressed = true
			break
	_check(pressed and game.model.data.world_state.farm.bread == 1 and is_equal_approx(Survival.state(game.model.data).food,food+25.0),"Existing provisions screen consumes the actual harvested bread once")
	var saved := Model.new()
	_check(saved.load_game(SAVE).ok and saved.data.world_state.farm.bread == 1 and saved.data.village.childhood.completed == quest,"Autosaved stations and bread persist with original campaign IDs")
	_finish()

func _advance_mission(model: Model, step: Dictionary) -> bool:
	var id := str(step.get("stage",""))
	if id.begins_with("i03_"):
		return bool(Support.play_stage(model).ok)
	if not step.has("point") or step.get("actions",[]).is_empty():
		return false
	var at: Vector2 = step.point
	model.set_player_position(Vector3(at.x, 1.35, at.y))
	var npc := str(step.get("target_npc",""))
	if not npc.is_empty() and not bool(Childhood.relationship(model.data,npc).get("met",false)):
		model.execute("village_talk",{"npc_id":npc,"choice":"meet"})
	step = Childhood.view(model.data)
	return bool(model.execute("village_childhood_action",{"action_id":str(step.actions[0].payload.action_id)}).ok)

func _use(id: String, expected: String) -> void:
	game._refresh()
	var hint: String = game.world.navigation_view().context
	_check(hint.contains(expected),id + " contextual guidance: " + hint)
	game.ui.action_requested.emit("interact",{})
	for tick in 3:
		await physics_frame

func _walk(id: String) -> void:
	var world := game.world as Node3D
	var body := world.get_node("Player") as CharacterBody3D
	var target: Vector3 = SPOTS[id]
	var start := body.global_position
	# Actual capsule, real floor and colliders. Path obeys move_and_slide in
	# the production world and is not placed at the destination.
	for i in 300:
		var offset := target - body.global_position
		offset.y = 0.0
		if offset.length() <= .52:
			break
		var yaw: float = world.get("_camera_yaw")
		var forward := Vector3(-sin(yaw),0,-cos(yaw))
		var right := Vector3(cos(yaw),0,-sin(yaw))
		var axis := Vector2(right.dot(offset.normalized()),-forward.dot(offset.normalized()))
		game.ui.action_requested.emit("move_axis",{"x":axis.x,"y":axis.y})
		await physics_frame
	game.ui.action_requested.emit("move_axis",{"x":0.0,"y":0.0})
	for tick in 10:
		await physics_frame
	var reached := body.global_position
	print("FARM_ROUTE ",id," moved=",start.distance_to(reached)," endpoint=",reached)
	_check(Vector2(reached.x-target.x,reached.z-target.z).length() < 1.10 and body.is_on_floor(),id + " reachable with the real input, grounded player and collision")

func _picture(name: String, id: String) -> void:
	if photos.is_empty() or DisplayServer.get_name() == "headless":
		return
	var at: Vector3 = SPOTS[id]
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.8 if id == "plot_east" else 2.8
	root.add_child(camera)
	camera.position = at + Vector3(3.0,2.1,3.8)
	camera.look_at(Vector3(at.x,.48,at.z + (.52 if id == "mill" else -.52)))
	camera.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(photos)
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(photos.path_join(name + ".png")) == OK,"Native figure and station captured " + name)
	camera.queue_free()
	await process_frame
	game.world.get_node("WorldCamera").make_current()

func _finish() -> void:
	print("VALDORA_FARM_MAIN_RESULT checks=",checks," failures=",failures)
	game.queue_free()
	quit(0 if failures == 0 else 1)
