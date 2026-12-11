extends SceneTree
## Uncut review clip with sound of the I-01 film -> play hand-over: from the
## waiting shot before the coin, through the automatic hand-over, to the
## boy's first own steps, then into the menu (which must be silent).
## Recorded with Godot's Movie Maker: the engine's own audio mix, one audio
## block per frame, nothing cut. Prints frame markers and, around the
## hand-over, the loop position of eaves and hearth every frame, so a stop or
## restart of the room sound shows as a jump. A review tool, not pass/fail.
##
## Software rendering (llvmpipe) is slow, so the picture is drawn at half 3D
## resolution and on every second frame (15 picture updates per second); the
## sound is mixed for every frame. Before the waiting shot nothing is drawn.
## xvfb-run godot --path prototype --rendering-driver opengl3 --fixed-fps 30 \
##   --write-movie /tmp/clip.avi -s res://tests/i01_handover_clip.gd

const Entry = preload("res://main.tscn")
## Frames logged before and after the hand-over, walking and menu frames.
const AROUND := 45
const WALK_FRAMES := 60
const SETTLE_FRAMES := 30
const MENU_FRAMES := 45
const SCALE_3D := 0.5
var game
## Process frames since start; one movie frame each.
var frame := 0
var drawing := false


func _initialize() -> void:
	process_frame.connect(_tick)
	_run.call_deferred()


func _tick() -> void:
	frame += 1
	root.scaling_3d_scale = SCALE_3D
	RenderingServer.render_loop_enabled = drawing and frame % 2 == 0


func _find_button(node: Node, caption: String) -> Button:
	if node is Button and (node as Button).text.strip_edges().begins_with(caption) and (node as Button).is_visible_in_tree():
		return node
	for child: Node in node.get_children():
		var found := _find_button(child, caption)
		if found != null:
			return found
	return null


func _mark(label: String) -> void:
	print("CLIP_MARK %s frame=%d" % [label, frame])


func _loop_line(tag: String) -> String:
	var room: Node = game.world.room_sound
	return "CLIP_LOOP %s frame=%d screen=%s eaves=%.4f hearth=%.4f starts=%d running=%s" % [tag, frame, game.screen,
		room.loop_position("eaves"), room.loop_position("hearth"), room.loop_starts, room.snapshot().loops_running]


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	game = Entry.instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game.ui._finish_intro()
	var new_life := _find_button(game.ui, "Neues Leben")
	if new_life == null:
		print("CLIP_BLOCKED no new life button")
		quit(1)
		return
	new_life.pressed.emit()
	for i in 4:
		await process_frame
	game._opening_skip()
	for i in 4:
		await process_frame
	game.opening_overlay._request_advance()
	for i in 8:
		await process_frame
	if str(game.opening_sequence.get("id", "")) != "childhood_home":
		print("CLIP_BLOCKED family film not started: " + str(game.opening_sequence.get("id", "")))
		quit(1)
		return
	# Into the waiting shot: the hammer rests, then the coin answers it.
	for i in 3:
		game._opening_next()
	drawing = true
	await process_frame
	_mark("wait_shot")
	var room: Node = game.world.room_sound
	var coin_seen := false
	var guard := 0
	var recent: Array[String] = []
	while game.screen == "opening" and guard < 60 * 30:
		guard += 1
		if not coin_seen and room.history.has("coin_cup"):
			coin_seen = true
			_mark("coin")
		recent.append(_loop_line("film"))
		if recent.size() > AROUND:
			recent.pop_front()
		await process_frame
	for line: String in recent:
		print(line)
	_mark("handoff")
	print(_loop_line("handoff"))
	for i in AROUND:
		await process_frame
		print(_loop_line("play"))
	_mark("first_step")
	game.ui.action_requested.emit("move_axis", {"x": 0.35, "y": -1.0})
	for i in WALK_FRAMES:
		await process_frame
	game.ui.action_requested.emit("move_axis", {"x": 0.0, "y": 0.0})
	_mark("walk_end")
	for i in SETTLE_FRAMES:
		await process_frame
	print(_loop_line("before_menu"))
	game._show_menu()
	_mark("menu")
	for i in MENU_FRAMES:
		await process_frame
	print(_loop_line("menu"))
	_mark("end")
	print("CLIP_ROOM %s" % [room.snapshot()])
	drawing = false
	quit(0)
