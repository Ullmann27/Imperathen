extends SceneTree
## The public menu loads an earned workshop stage, drives the original child
## with ordinary touch inputs, pauses, spends an actual ration and recovers.
const Entry := preload("res://main.tscn")
const Model := preload("res://scripts/domain/world_model.gd")
const S := preload("res://scripts/domain/player_survival.gd")
const Childhood := preload("res://scripts/story/village_childhood.gd")
const Support := preload("res://tests/i03_support.gd")
var failures: Array[String] = []
var count := 0

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	count += 1
	if not condition:
		failures.append(label)
		printerr("SURVIVAL_MAIN_FAILURE ",label)

func _run() -> void:
	var save := "user://imperathen_campaign.json"
	if FileAccess.file_exists(save) or FileAccess.file_exists(save+".bak"):
		quit(2)
		return
	var f := FileAccess.open(save,FileAccess.WRITE)
	f.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i02_correct_v5.json"))
	f.close()
	var fixture := Model.new()
	_check(fixture.load_game(save).ok,"Original mission fixture loads")
	for i in 70:
		var step := Childhood.view(fixture.data)
		if step.get("stage") == "i04_topic":
			break
		if not _advance_to_workshop(fixture,step):
			break
	_check(Childhood.current_step(fixture.data).get("id")=="i04_topic","Earn the original anvil stage")
	fixture.set_player_position(Vector3(0,1.35,-8))
	var balance := S.state(fixture.data)
	balance.water = 38.0
	balance.food = 40.0
	fixture.data.village.unarmed.stamina = 45.0
	_check(fixture.save_game(save).ok,"Store positioned original campaign")
	var game := Entry.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.ui._finish_intro()
	game._on_ui_action("continue",{})
	for i in 8:
		await physics_frame
	if game.screen != "playing":
		_check(false,"Normal Continue must admit the original I-04 scene; screen="+str(game.screen))
		game.queue_free()
		quit(1)
		return
	_check(game.world._figure.active_model_path.begins_with("res://assets/characters/hero_meshy_italia"),"The live capsule belongs to the original player youth")
	_check(game.ui._vitals.water < 50.0 and game.ui._vitals.food < 50.0 and game.ui._vitals.size.y >= 100,"Low water and food appear on the existing HUD")
	game.ui._touch_action("pace")
	game.ui._touch_action("pace")
	_check(game.world.is_running() and game.world.is_sprinting(),"The normal touch selector reaches the third gait after the guided opening")
	game.ui._touch_action("pace")
	_check(not game.world.is_running() and not game.world.is_sprinting(),"Third touch returns to walk")
	var origin: Vector3 = game.world.get_player_position()
	var initial_facing: float = game.world._figure.rotation.y
	game._on_ui_action("movement_pace",{"running":true})
	game._on_ui_action("move_axis",{"x":0.0,"y":-1.0})
	for i in 100:
		await physics_frame
	game._on_ui_action("move_axis",{"x":0.0,"y":0.0})
	game._pause()
	var travelled: float = game.world.get_player_position().distance_to(origin)
	var s := S.state(game.model.data)
	_check(travelled > 1.0 and s.trained_m>.2 and s.trained_m <= travelled+1.5,"Actual capsule movement from normal touch input trains endurance")
	var paused_state := s.duplicate(true)
	for i in 45:
		await physics_frame
	_check(S.state(game.model.data)==paused_state,"Real elapsed physics frames in pause do not deplete resources")
	var button: Button
	for control: Button in game.ui._screen.find_children("*","Button",true,false):
		if control.text == "Versorgung":
			button = control
			break
	_check(is_instance_valid(button),"Pause exposes provisions as a real control")
	if is_instance_valid(button):
		button.pressed.emit()
	_check(game.screen=="provisions","Actual button opens game provisions")
	game._on_go_back_requested()
	_check(game.screen=="paused","Android back returns to pause")
	game._resume()
	# Same capsule, spawn, facing, camera and elapsed ticks as the jog.
	game.world._player.position=origin
	game.world._player.velocity=Vector3.ZERO
	game.world._figure.rotation.y=initial_facing
	game._on_ui_action("movement_pace",{"running":true,"sprinting":true})
	game._on_ui_action("move_axis",{"x":0.0,"y":-1.0})
	for i in 100:
		await physics_frame
	var sprint_distance: float = game.world.get_player_position().distance_to(origin)
	_check(sprint_distance > travelled + .4,"Measured sprint exceeds the jog on the same input and course")
	game._on_ui_action("move_axis",{"x":0.0,"y":0.0})
	game._on_ui_action("movement_pace",{"running":false})
	# Physics fixture placement at the real well, then use the same context
	# action as a touch player. Leaving or pausing before contact spends none.
	game.world._player.global_position = Vector3(-7,1.35,6)
	game.world._player.velocity = Vector3.ZERO
	for i in 12:
		await physics_frame
	var well_before: float = S.state(game.model.data).water
	game.world._interact()
	_check(game._drink_remaining>0, "Original well interaction starts a timed sip")
	for i in 35:
		await physics_frame
	game._pause()
	for i in 2:
		await physics_frame
	_check(S.state(game.model.data).water<=well_before and game._drink_remaining==0,"Interrupted sip grants no water")
	game._resume()
	game.world._interact()
	for i in 157:
		await physics_frame
	_check(S.state(game.model.data).water>well_before+34.0,"Remaining still at the original village well grants one sip")
	var ledger_before: int = game.model.data.world_state.survival.rescues
	S.state(game.model.data).water=0.0
	S.state(game.model.data).damage_fraction=.99
	var initial_health := int(game.model.data.player.health)
	game.model.data.player.health = 1
	game.model.data.village.health_delta += 1-initial_health
	for i in 22:
		await physics_frame
	_check(S.state(game.model.data).rescues == ledger_before+1 and game.world.get_player_position().distance_to(S.HOME)<1.0,"Collapse updates the original live capsule at the family home")
	_check(Childhood.current_step(game.model.data).id=="i04_topic","Heimkehr preserves the actual mission")
	game._pause()
	game._on_ui_action("provisions",{})
	var food_before: int = game.model.data.resources.grain
	var meal: Button
	for control: Button in game.ui._screen.find_children("*","Button",true,false):
		if control.text.begins_with("Getreidebrei essen"):
			meal = control
	if is_instance_valid(meal):
		meal.pressed.emit()
	_check(is_instance_valid(meal) and game.model.data.resources.grain == food_before-1,"Actual family-table button consumes one grain from the existing stock")
	game._on_go_back_requested()
	_check(game._save(false).ok,"A new manual save after recovery validates")
	var loaded := Model.new()
	_check(loaded.load_game(save).ok and absf(loaded.data.player.position[0]-S.HOME.x)<1.0 and S.state(loaded.data).rescues==ledger_before+1,"Fresh load preserves the real capsule's recovered position")
	print("PLAYER_SURVIVAL_MAIN ",count-failures.size(),"/",count," distance_m=",travelled," sprint_m=",sprint_distance," trained_m=",paused_state.trained_m," failures=",failures)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _advance_to_workshop(model, step: Dictionary) -> bool:
	var id := str(step.get("stage",""))
	if id.begins_with("i03_"):
		return Support.play_stage(model).ok
	if not step.has("point") or step.get("actions",[]).is_empty():
		return false
	var at: Vector2 = step.point
	model.set_player_position(Vector3(at.x, 1.35, at.y))
	var npc := str(step.get("target_npc",""))
	if not npc.is_empty() and not bool(Childhood.relationship(model.data,npc).get("met",false)):
		model.execute("village_talk",{"npc_id":npc,"choice":"meet"})
	step = Childhood.view(model.data)
	var action := str(step.actions[0].payload.action_id)
	if id == "i04_work":
		action = "i04_watch"
	return model.execute("village_childhood_action",{"action_id":action}).ok
