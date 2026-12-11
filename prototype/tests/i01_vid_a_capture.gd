extends SceneTree
## Engine capture of I-01 VID-A (v4, Becher-Einstieg) in the real main loop:
## new life, I-00 skipped to its handoff, then the family film on Main's own
## clock. Saves stills at authored film times and after the automatic handoff
## and prints the beat timeline, the room sound history and the handoff time.
## A review tool for the rendered picture, not a pass/fail test.
## xvfb-run godot --path prototype --rendering-driver opengl3 --fixed-fps 60 \
##   -s res://tests/i01_vid_a_capture.gd -- --capture-dir=/tmp/vid_a [--size=1280x720]

const Entry = preload("res://main.tscn")
const STEP := 1.0 / 60.0
const SPEED := 4.0
## Film seconds (t = 0 at the first family shot), one still each.
const MARKS := [1.0, 4.5, 7.6, 10.5, 15.2, 18.5, 20.95, 22.6, 25.5, 28.6, 31.5, 36.0, 38.8]
var game
var out := ""
var size := Vector2i(1280, 720)


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			out = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
	_run.call_deferred()


func _still(label: String) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	await process_frame
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(out.path_join(label + ".png"))
	RenderingServer.render_loop_enabled = false


func _find_button(node: Node, caption: String) -> Button:
	if node is Button and (node as Button).text.strip_edges().begins_with(caption) and (node as Button).is_visible_in_tree():
		return node
	for child: Node in node.get_children():
		var found := _find_button(child, caption)
		if found != null:
			return found
	return null


func _run() -> void:
	if not out.is_empty():
		DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_size = Vector2i.ZERO
	root.size = size
	game = Entry.instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game.ui._finish_intro()
	var new_life := _find_button(game.ui, "Neues Leben")
	if new_life == null:
		print("VIDA_CAPTURE_BLOCKED no new life button")
		quit(1)
		return
	new_life.pressed.emit()
	for i in 4:
		await process_frame
	if game.screen != "opening":
		print("VIDA_CAPTURE_BLOCKED screen=" + str(game.screen) + " " + str(game.call("_start_cast_problem") if game.has_method("_start_cast_problem") else ""))
		quit(1)
		return
	RenderingServer.render_loop_enabled = false
	# I-00 to its own final beat, then its regular advance chains the family film.
	game._opening_skip()
	for i in 4:
		await process_frame
	game.opening_overlay._request_advance()
	for i in 8:
		await process_frame
	if str(game.opening_sequence.get("id", "")) != "childhood_home":
		print("VIDA_CAPTURE_BLOCKED family film not started: " + str(game.opening_sequence.get("id", "")) + " screen=" + str(game.screen))
		quit(1)
		return
	print("VIDA_SEQUENCE version=%s beats=%d auto_handoff=%s" % [game.opening_sequence.get("version"), game.opening_sequence.beats.size(), game.opening_sequence.get("auto_handoff", false)])
	var film_t := 0.0
	var mark := 0
	var beat_index := -1
	Engine.time_scale = SPEED
	while game.screen == "opening" and film_t < 80.0:
		if game.opening_index != beat_index:
			beat_index = game.opening_index
			var beat: Dictionary = game.opening_sequence.beats[beat_index]
			print("VIDA_BEAT %d %s t=%.2f shot=%s voice=%.2f hammer=%s" % [beat_index, beat.id, film_t, beat.shot_id, game.opening_voice_duration, game.world.room_sound.hammer_mode])
		if mark < MARKS.size() and film_t >= float(MARKS[mark]):
			Engine.time_scale = 1.0
			var beat: Dictionary = game.opening_sequence.beats[game.opening_index]
			await _still("%02d_t%04.1f_%s_%s" % [mark, film_t, beat.id, game.opening_director.shot_id])
			print("VIDA_STILL t=%.2f beat=%s shot=%s cam=%s fov=%.1f" % [film_t, beat.id, game.opening_director.shot_id, game.opening_director.camera.global_position, game.opening_director.camera.fov])
			mark += 1
			Engine.time_scale = SPEED
		await process_frame
		if game.screen == "opening" and not game.opening_paused:
			film_t += STEP * SPEED
	Engine.time_scale = 1.0
	print("VIDA_HANDOFF t=%.2f screen=%s" % [film_t, game.screen])
	await _still("90_handoff")
	for i in 60:
		await process_frame
	await _still("91_play_1s")
	var silvanus: Node3D = game.world.get_cinematic_figure("silvanus")
	if is_instance_valid(silvanus):
		print("VIDA_SILVANUS at=%s yaw=%.2f" % [silvanus.global_position, silvanus.global_rotation.y])
	print("VIDA_ROOM %s history=%s" % [game.world.room_sound.snapshot(), game.world.room_sound.history])
	quit(0)
