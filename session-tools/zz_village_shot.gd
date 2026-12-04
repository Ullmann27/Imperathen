extends SceneTree
## Real village through the production Main; free play reached by skipping the
## films. Shots: --shots=name@px,pz@cx,cy,cz@tx,ty,tz;...  (player place, camera,
## target; camera "play" keeps the ordinary play camera).
const Entry = preload("res://main.tscn")
var game
var out := ""
var shots: Array = []

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--shots="):
			for part: String in arg.trim_prefix("--shots=").split(";", false):
				shots.append(part.split("@"))
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func frames(count := 4) -> void:
	for i in count:
		await process_frame

func _v3(text: String) -> Vector3:
	var p := text.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Entry.instantiate()
	root.add_child(game)
	await frames(8)
	game._start_new_game()
	await frames(6)
	for _index in 60:
		if game.screen != "opening":
			break
		game._opening_skip()
		await frames(2)
		var beat: Dictionary = game.opening_sequence.beats[game.opening_index] if game.screen == "opening" else {}
		if not beat.is_empty() and game._film_choice_open(beat):
			var button: Button = game.opening_overlay.find_child("OpeningChoice_" + str(beat.choices[0].action_id), true, false)
			if button != null:
				button.pressed.emit()
				await frames(4)
				game._opening_skip()
		if game.screen == "opening":
			game._opening_next()
		await frames(4)
	print("VILLAGE_SHOT screen=", game.screen)
	var free := Camera3D.new()
	free.fov = 50.0
	root.add_child(free)
	for shot: Array in shots:
		var place := str(shot[1]).split(",")
		game.world.get_node("Player").position = Vector3(float(place[0]), 1.35, float(place[1]))
		game.model.set_player_position(game.world.get_player_position())
		game.world.sync_state(game.model.data)
		if str(shot[2]) == "play":
			(game.world.get_node("WorldCamera") as Camera3D).current = true
		else:
			free.global_position = _v3(str(shot[2]))
			free.look_at(_v3(str(shot[3])))
			free.current = true
		await frames(40)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(str(shot[0]) + ".png"))
		print("VILLAGE_SHOT saved ", shot[0])
	quit(0)
