extends SceneTree
## Isolated test of Main's ordinary live HUD against a native childhood world.
## This fixture does not test or override public casting/admission rules.
const Scene := preload("res://main.tscn")
const I01 := preload("res://scripts/story/i01_three_cups.gd")
const Film := preload("res://scripts/story/i01_film.gd")
var game
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FIRST_STEPS_FAIL ",label)

func _frames() -> void:
	for frame: int in 3:
		await process_frame

func _coach() -> Label:
	return game.ui._screen.find_child("FirstStepsHint",true,false) as Label

func _has_button(caption: String) -> bool:
	for button: Button in game.ui._screen.find_children("*","Button",true,false):
		if button.text == caption and button.is_visible_in_tree() and not button.disabled:
			return true
	return false

func _run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i.ZERO
	game = Scene.instantiate()
	root.add_child(game)
	await _frames()
	game.set_process(false)
	game.set_physics_process(false)
	game.world.set_physics_process(false)
	game.ui._touch_enabled = true
	game.model.new_game("italia",true,true,false,true)
	var julia: Vector2 = I01.POINTS.julia_table
	game.model.set_player_position(Vector3(julia.x,1.3,julia.y))
	var choice: Dictionary = game.model.execute("village_childhood_action",{"action_id":"i01_help"})
	_check(choice.get("ok",false),"prepare the real I-01 Help choice before the control handoff")
	game.world.setup(game.model.data)
	game.world.set_quality("low")
	game.world.show()
	game.session_started = true
	game.screen = "paused"
	game._resume()
	await _frames()
	var coach := _coach()
	_check(coach != null and coach.visible and "Gehen" in coach.text,"I-01 shows the first steering hint")
	_check(not _has_button("Stadt") and not _has_button("Dorf") and not _has_button("Gefolge") and not _has_button("Vorhaben"),"child toolbar excludes adult routes")
	_check(_has_button("Karte"),"go to a meaningful local map")
	game.ui._director._process(30.0)
	_check(game.ui._director.presence_target("mission_detail") == 1.0,"objective remains readable after the ordinary timeout")
	game._pause()
	await _frames()
	_check(_coach() == null and not _has_button("Weltkugel") and not _has_button("Dorfleben und Wiederaufbau"),"child pause has no coaching or adult dead end")
	game._resume()
	await _frames()
	_check(_coach() != null and _coach().visible,"resume preserves incomplete help")
	game.ui.action_requested.emit("mode_map",{})
	await _frames()
	_check(game.mode=="map" and not _has_button("Atlas"),"guided map cannot send the child into the globe")
	game._on_go_back_requested()
	await _frames()
	_check(game.screen=="playing" and game.mode=="person" and game.ui._touch_pad.visible,"system Back returns from the map to the active stick")
	game.ui.action_requested.emit("mode_city",{})
	_check(game.mode=="person","an old City shortcut cannot strand the child")
	# Actual controller steering on the public GameWorld collision, no fake
	# navigation distance is sent to the HUD.
	game.world._player.position = Vector3(12,.93,6)
	game.world._camera_yaw = 0.0
	game._process(0.0)
	game.ui.action_requested.emit("interact",{})
	game._process(0.0)
	_check(game.ui._coach_walk == 0.0 and not game.ui._coach_action,"teleport and off-target interact do not complete any hint")
	game.ui.action_requested.emit("move_axis",{"x":1.0,"y":0.0})
	for frame: int in 115:
		await physics_frame
		game.world._move_player(1.0/60.0)
		game._process(0.0)
	game.ui.action_requested.emit("move_axis",{"x":0.0,"y":0.0})
	_check("Umsehen" in _coach().text and game.ui._coach_walk >= 1.5,"real movement completes 1.5 metres before asking to look")
	game.ui.action_requested.emit("camera_look",{"x":140.0,"y":0.0})
	game._process(0.0)
	_check(absf(game.ui._coach_turn)>=deg_to_rad(45) and "3/4" in _coach().text,"real button drag changes actual yaw and asks for the first action")
	var shelf: Vector2 = I01.POINTS.home_shelf
	game.world._player.position = Vector3(shelf.x,1.3,shelf.y)
	game.model.set_player_position(game.world.get_player_position())
	game.ui.action_requested.emit("interact",{})
	game._refresh()
	_check(game.model.data.village.childhood.screenplay.i01_events.has("I-01.cups.taken") and "4/4" in _coach().text,"context input accepts the three cups in actual Main before claiming success")
	var mission: Control = game.ui._screen.find_child("ObjectiveCard",true,false)
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	mission.gui_input.emit(tap)
	var config := ConfigFile.new()
	_check(not _coach().visible and config.load(game.ui.SETTINGS_PATH)==OK and config.get_value("interface","first_steps_done",false),"goal tap completes once and records the existing device setting")
	var second_ui: CanvasLayer = load("res://scripts/ui/game_ui.gd").new()
	root.add_child(second_ui)
	second_ui.show_game(game._ui_state())
	await _frames()
	var restored: Label = second_ui._screen.find_child("FirstStepsHint",true,false)
	_check(restored != null and not restored.visible,"a fresh UI instance does not repeat completed help")
	second_ui.free()
	_check(str(Film.vid_a(game.model.data).get("handoff_label","")) == "Selbst spielen","the family film button names its actual transition")
	print("FIRST_STEPS_COACH ",JSON.stringify({"checks":checks,"failures":failures}))
	game.free()
	quit(0 if failures.is_empty() else 1)
