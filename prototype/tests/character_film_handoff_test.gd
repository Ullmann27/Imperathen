extends SceneTree
## The real Main shows a live I-01 reaction and then returns control. Capture
## all exported frames from the active viewport in an isolated native profile.
const Scene := preload("res://main.tscn")
const I01 := preload("res://scripts/story/i01_three_cups.gd")
var checks := 0
var failures := 0
var game
var out := ""

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _image(label: String) -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless": return
	for frame in 4:
		await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_png(out.path_join(label+".png"))==OK,"Actual viewport "+label)

func _run() -> void:
	root.size=Vector2i(960,540)
	root.content_scale_size=Vector2i.ZERO
	if not out.is_empty(): RenderingServer.render_loop_enabled=false
	game = Scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.world.set_physics_process(false)
	game.world.set_quality("low")
	game.ui._finish_intro()
	game._start_new_game()
	for frame in 4: await process_frame
	if game.screen != "opening":
		check(false, "Start via the production menu requires the original Valdora cast")
		quit(1)
		return
	if game.opening_bridge_elapsed >= 0: game._end_intro_bridge()
	var footage = game.opening_overlay._footage
	var media_available := ResourceLoader.exists("res://assets/cinematic/valdora_films/botschaft.ogv")
	if media_available:
		check(footage.screen.is_playing() and footage.screen.visible,"Actual dispatch insert is decoded on its narrator cue")
		game._opening_set_paused(true)
		check(footage.screen.paused,"Film pauses with the subtitle and real voice")
		game._opening_set_paused(false)
	game.opening_index = 4
	game._opening_present()
	game._opening_process(maxf(float(game.opening_sequence.beats[4].duration),game.opening_voice_duration)*.435)
	check(not footage.screen.visible,"Historical cast remains in the engine on Caesar's departure")
	game._opening_skip()
	game._opening_next()
	for frame in 4: await process_frame
	check(game.opening_sequence.id=="childhood_home","Prologue chains into the family scene")
	while not game.opening_sequence.beats[game.opening_index].get("await_choice",false):
		game._opening_next()
	game._opening_choose("i01_help")
	for frame in 4: await process_frame
	check(game.opening_sequence.beats[game.opening_index].id=="i01_a_react","Julia reacts to the choice made in the live scene")
	var where: Vector3 = game.world.get_player_position()
	check(Vector2(where.x,where.z).distance_to(I01.POINTS.home_bed)<.30,"Original child actually stands in the family house")
	var span: float = maxf(float(game.opening_sequence.beats[game.opening_index].duration),game.opening_voice_duration)
	game.opening_manual = true
	var first_face: Node3D = game.world.get_cinematic_figure("julia")
	var eyes: Vector2 = game.opening_director.camera.unproject_position(first_face.gaze_anchor())
	check(eyes.y<root.size.y*.48,"Julia’s mouth and eyes clear the subtitle panel")
	# Offline screenshots may take longer than their film time. Sample the
	# production recording's bound viseme track at this exact exported frame.
	var voice = game.opening_voice
	var face = voice.face
	var max_jaw := 0.0
	check(is_instance_valid(face) and voice.current.get("mouth_output_bound",false), "Actual recording binds the speaking mouth")
	if not out.is_empty():
		voice.set_paused(true)
	var visible_hands := 0
	var wrist_range := Vector2(INF,-INF)
	var speaker_take := false
	var listener_take := false
	var reaction: Node3D = game.world.get_cinematic_figure("player")
	var frames_in_line := ceili(span*15)
	for frame in frames_in_line:
		game._opening_process(1.0/15)
		if not out.is_empty() and is_instance_valid(face):
			face.sample(game.opening_elapsed)
			face._apply()
			max_jaw = maxf(max_jaw, float(face.params.get("jaw_open", 0)))
		if first_face._dialog_performance.last_weight > .6 and game.opening_director.shot_id=="i01_close_speaker":
			var rig: Skeleton3D = first_face._motion.skeleton
			var clear_of_text: float = game.opening_overlay._panel.get_global_rect().position.y - 6
			var camera: Camera3D = game.opening_director.camera
			var visible := false
			for label: String in ["Hand_L","Hand_R"]:
				var bone := rig.find_bone(label)
				if bone >= 0:
					var point := rig.to_global(rig.get_bone_global_pose(bone).origin)
					var pixel := camera.unproject_position(point)
					wrist_range = Vector2(minf(wrist_range.x,pixel.y), maxf(wrist_range.y,pixel.y))
					visible = visible or (camera.is_position_in_frustum(point) and pixel.y > 0 and pixel.y < clear_of_text)
			if visible: visible_hands += 1
		# Julia's own talk is talk_with_hands_open: the layer phrases with the next Meshy talk clip.
		speaker_take = speaker_take or (first_face._dialog_performance.last_source == "talk_with_right_hand_open" and first_face._dialog_performance.last_weight > .8)
		listener_take = listener_take or (reaction._dialog_performance.last_source == "agree_gesture" and reaction._dialog_performance.last_weight > .8 and game.opening_director.shot_id == "i01_react_boy")
		if not out.is_empty(): await _image("Line-%04d"%frame)
	print("GESTURE_FRAMING visible_hand_frames=",visible_hands, " wrist_y=", wrist_range, " panel_y=", game.opening_overlay._panel.position.y)
	check(visible_hands >= 14, "At least one full second of the hand phrase clears the actual subtitle panel")
	check(speaker_take, "Julia uses a retargeted two-handed phrase while speaking")
	check(listener_take, "The child answers physically during his own reaction close-up")
	if not out.is_empty():
		check(max_jaw > .15 and voice.current.get("line_id","") == "I01_A_REACT_HELP", "The recorded voice drives mouth shapes throughout capture")
		voice.set_paused(false)
	print("VOICE_PROOF ",voice.current," seconds=",span, " jaw_max=",max_jaw)
	var actor: Node3D = game.world.get_cinematic_figure("player")
	var skin: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
	var meshes := actor.find_children("*","MeshInstance3D",true,false)
	var geometry: Array[int] = []
	for mesh: MeshInstance3D in meshes:
		if mesh.is_visible_in_tree() and mesh.mesh: geometry.append(mesh.mesh.get_instance_id())
	# Since 05.12.2026 the Meshy village boy plays the childhood; without his
	# private files the wool-tunic boy stands in (youth_outfit.gd).
	var player_rig := "res://assets/meshy/characters/story_player_youth_0.glb" if preload("res://scripts/visuals/youth_outfit.gd").installed("meshy") else "res://assets/characters/hero_meshy_italia_civil_0.glb"
	check(actor.active_model_path==player_rig and skin.get_bone_count()>20 and not geometry.is_empty(),"Live family shot uses the admitted player rig of the childhood")
	check(not game.opening_overlay._footage.screen.visible,"Character reaction is rendered by the game")
	var film: Camera3D = game.opening_director.camera
	var last := film.global_transform
	var fov := film.fov
	await _image("01-Familienfilm")
	game._opening_next()
	check(game.opening_sequence.beats[game.opening_index].get("final",false) and last.is_equal_approx(film.global_transform),"Last frame survives the handoff card")
	game._opening_next()
	var lens: Camera3D = game.world._camera
	check(game.screen=="playing" and lens.current and game.world._story_return != null,"The ordinary live camera returns control immediately")
	check(last.is_equal_approx(lens.global_transform) and is_equal_approx(fov,lens.fov),"First controllable frame retains the exact film lens and field of view")
	await _image("02-Steuerung")
	var position_before: Vector3 = game.world.get_player_position()
	game.world.set_touch_move(Vector2(0,-1))
	var furthest_step := 0.0
	var nearest_parent := INF
	var father: Node3D = game.world.get_cinematic_figure("silvanus")
	for tick in 90:
		var old := lens.global_position
		game.world._physics_process(1.0/60)
		furthest_step = maxf(furthest_step,lens.global_position.distance_to(old))
		if tick < 51:
			for parent: Node3D in [first_face, father]:
				if is_instance_valid(parent):
					var top: Vector3 = parent.gaze_anchor()
					var closest := Geometry3D.get_closest_point_to_segment(lens.global_position, top, top-Vector3.UP*.56)
					nearest_parent = minf(nearest_parent, lens.global_position.distance_to(closest))
		if tick%4==0: await _image("Film-%03d"%tick)
	game.world.set_touch_move(Vector2.ZERO)
	await _image("03-Spiel")
	check(game.world._camera.current,"Normal game camera owns the final frame")
	check(actor==game.world.get_cinematic_figure("player") and skin==actor.find_children("*","Skeleton3D",true,false)[0],"Same player and Skeleton3D survive the transition")
	var now: Array[int] = []
	for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if mesh.is_visible_in_tree() and mesh.mesh: now.append(mesh.mesh.get_instance_id())
	check(geometry==now,"Original visible character meshes survive the handoff")
	var distance: float = position_before.distance_to(game.world.get_player_position())
	check(distance>.08,"Stick moves the real player during the return")
	check(nearest_parent >= .46, "The returning lens clears both original parents by at least 46 cm")
	check(furthest_step < .21, "The cast-aware return does not skip a visible camera step at 60 Hz")
	print("HANDOFF_PARENT_CLEARANCE m=", nearest_parent)
	print("CHARACTER_FILM_HANDOFF checks=%d failures=%d movement=%.3fm max_lens_step=%.3fm" % [checks,failures,distance,furthest_step])
	game.free()
	RenderingServer.render_loop_enabled=true
	quit(1 if failures else 0)
