extends SceneTree
## Public Main workflow, with no cast overrides and disposable saves/settings.
const Model := preload("res://scripts/domain/world_model.gd")
const MainScene := preload("res://main.tscn")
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
		printerr("START_USABILITY_FAIL ",label)

func _frames() -> void:
	for frame: int in 3:
		await process_frame

func _button(caption: String) -> Button:
	for node: Button in game.ui._screen.find_children("*","Button",true,false):
		if node.text == caption and node.is_visible_in_tree() and not node.disabled:
			return node
	return null

func _press(caption: String) -> bool:
	var node := _button(caption)
	_check(node != null,"visible action " + caption)
	if node:
		node.pressed.emit()
	return node != null

func _run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i.ZERO
	game = MainScene.instantiate()
	root.add_child(game)
	await _frames()
	game.ui.handle_back()
	await _frames()
	_check(game.screen=="menu" and _button("Neues Leben") != null and _button("Fortsetzen") == null,"no-save menu leads to a new life")
	_check(game.ui._screen.find_child("OriginPicker",true,false) == null,"no picker offers four unavailable origins")
	_check(_button("Figuren") == null and _button("Weltwerkstatt") == null and _button("Formationsübersicht") == null,"independent tools are not in the primary navigation")
	if _press("Extras"):
		await _frames()
		_check(_button("Figuren") != null and _button("Weltwerkstatt") != null and _button("Formationsübersicht") != null,"all preview/tool routes stay reachable on Extras")
		if _press("Figuren"):
			await _frames()
			_check(game.ui._view_state=="gallery","the real gallery still opens")
			game._on_go_back_requested()
			await _frames()
			_check(game.ui._view_state=="menu_extras","system Back leaves the gallery to Extras")
		game._on_go_back_requested()
		await _frames()
		_check(game.ui._view_state=="menu","system Back leaves Extras to the real main menu")
	var legacy := Model.new()
	legacy.new_game("italia",true,false)
	_check(bool(legacy.save_game(game.SAVE_PATH).get("ok",false)),"original format legacy fixture saved")
	var main_before := FileAccess.get_sha256(game.SAVE_PATH)
	var backup_before := FileAccess.get_sha256(game.SAVE_PATH+".bak")
	var live_id: String = game.model.data.world_id
	game._show_menu()
	await _frames()
	_check(game.model.data.world_id == live_id,"the menu probes a copy, not the live campaign")
	if not game._village_cast_ready():
		_check(_button("Fortsetzen")==null and _button("Neues Leben")!=null,"an unavailable old campaign is not the primary action")
		if _press("Spielstand ansehen"):
			await _frames()
			_check(game.screen=="saved_life" and game.model.data.world_id==legacy.data.world_id and not game.session_started,"actual old state opens without starting a session")
			_check(_button("Chronik lesen")!=null and _button("Weltatlas öffnen")!=null and _button("Neues Leben beginnen")!=null,"read-only archive explains the available ways forward")
			if _press("Neues Leben beginnen"):
				await _frames()
				if game._start_cast_problem().is_empty():
					_check(game.screen=="new_life_confirm" and _button("Abbrechen")!=null,"an admitted player must confirm, with a clear cancel")
					game._on_go_back_requested()
					await _frames()
				else:
					_check(game.screen=="saved_life","a blocked new life never replaces the archived one")
			game._on_go_back_requested()
			await _frames()
			_check(game.screen=="menu","archive has a system back path")
	_check(FileAccess.get_sha256(game.SAVE_PATH)==main_before and FileAccess.get_sha256(game.SAVE_PATH+".bak")==backup_before,"opening and leaving menus never modifies primary or backup")
	print("MAIN_START_USABILITY ",JSON.stringify({"checks":checks,"failures":failures}))
	game.free()
	quit(0 if failures.is_empty() else 1)
