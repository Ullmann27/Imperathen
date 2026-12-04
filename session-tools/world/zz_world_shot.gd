extends SceneTree
const Entry = preload("res://main.tscn")
const VillageLife = preload("res://scripts/story/village_life.gd")
var game: Variant
var dir := OS.get_environment("SHOT_DIR")
func _initialize() -> void:
	_run.call_deferred()
func frames(count := 4) -> void:
	for i in count:
		await process_frame
func _place(point: Vector2) -> void:
	game.world.get_node("Player").position = Vector3(point.x, 1.35, point.y)
	game.model.set_player_position(game.world.get_player_position())
	game.world.sync_state(game.model.data)
func _shot(name: String) -> void:
	await frames(40)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("SHOT ", name)
func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Entry.instantiate()
	root.add_child(game)
	await frames(3)
	game.ui._finish_intro()
	game.ui.action_requested.emit("new_game", {})
	game._opening_skip()
	game._opening_next()
	game._opening_skip()
	game.opening_overlay.choice_requested.emit("i01_yard")
	game._opening_skip()
	game._opening_next()
	await frames(10)
	var cassia: Vector2 = VillageLife.actor_position(game.model.data, "cassia")
	_place(cassia + Vector2(0.4, 2.2))
	await _shot("01_cassia_stand")
	game._show_village_npc("cassia")
	await _shot("02_cassia_dialog")
	game._resume()
	_place(Vector2(2.0, 9.0) + Vector2(1.5, 2.0))
	await _shot("03_platz_decimus")
	_place(Vector2(20.0, 17.0) + Vector2(1.2, 1.8))
	await _shot("04_aelia_platz_leer")
	print("SHOT_DONE")
	quit(0)
