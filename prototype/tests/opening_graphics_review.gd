extends SceneTree
## Real Main -> New Game -> Opening rendering. No AI images or offline render substitutes.

var output := ""
var record_motion := false
var skip_stills := false
var motion_fps := 18
var motion_seconds_per_shot := 0.0
var motion_profile := "very_high"
var game
var failures: Array[String] = []
var report := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or args.is_empty():
		printerr("A graphical viewport, isolated user settings and output directory are required.")
		quit(2)
		return
	output = args[0]
	record_motion = "--motion" in args
	skip_stills = "--skip-stills" in args
	var fps_index := args.find("--motion-fps")
	if fps_index >= 0 and fps_index + 1 < args.size():
		motion_fps = clampi(args[fps_index + 1].to_int(), 12, 30)
	var length_index := args.find("--motion-seconds-per-shot")
	if length_index >= 0 and length_index + 1 < args.size():
		motion_seconds_per_shot = maxf(0.0, args[length_index + 1].to_float())
	var profile_index := args.find("--motion-profile")
	if profile_index >= 0 and profile_index + 1 < args.size() and args[profile_index + 1] in ["low", "balanced", "high", "very_high"]:
		motion_profile = args[profile_index + 1]
	DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui._finish_intro()
	game.ui.origin_id = "italia"
	game._start_new_game()
	await process_frame
	if game.screen != "opening":
		failures.append("The production New Game path did not enter the opening")
		_write_report()
		game.free()
		quit(1)
		return
	game._opening_set_paused(true)
	game.set_process(false)
	game.world.set_physics_process(false)
	game.opening_director.set_process(false)
	game.ui._toast_panel.hide()
	var original_state: String = JSON.stringify(game.model.data)
	var original_player: Vector3 = game.world.get_player_position()
	report = {"engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"android_device_test": false, "hardware_fps_claim": false, "visual_quality_approved": false,
		"status": "captured_unreviewed", "initial_sequence": str(game.opening_sequence.id),
		"source": "Production Main scene -> New Game -> opening, sampled deterministically",
		"captures": [], "state_before_sha256": original_state.sha256_text()}
	game.ui.set_quality(motion_profile if skip_stills else "very_high")
	if game.world.has_method("set_presentation_time"):
		game.world.set_presentation_time(4.0)
	var capture_sizes: Array = [] if skip_stills else [Vector2i(1280, 720), Vector2i(1024, 1024)]
	if skip_stills and FileAccess.file_exists(output.path_join("stills-pass.json")):
		report["retained_stills_receipt"] = "stills-pass.json"
	for size: Vector2i in capture_sizes:
		root.size = size
		for frame in 5:
			await process_frame
		for index in game.opening_sequence.beats.size():
			if size.x == 1024 and index != 2:
				continue
			if size.x == 1280 and index in [1, 3]:
				continue
			_present(index, 0.08 if index == 4 else 0.55)
			await _capture("%dx%d-%02d-%s" % [size.x, size.y, index + 1, game.opening_sequence.beats[index].get("shot_id", "objective")], index)
	if record_motion:
		game.ui.set_quality(motion_profile)
		root.size = Vector2i(1280, 720)
		for frame in 5:
			await process_frame
		game.opening_director.finish()
		await _record_motion()
	if JSON.stringify(game.model.data) != original_state or game.world.get_player_position() != original_player:
		failures.append("Rendering the opening changed gameplay state or player position")
	report["state_after_sha256"] = JSON.stringify(game.model.data).sha256_text()
	report["player_unchanged"] = game.world.get_player_position() == original_player
	game._opening_skip()
	await process_frame
	if game.screen != "opening" or game.opening_index != game.opening_sequence.beats.size() - 1:
		failures.append("Skip from the opening did not preserve the final objective card")
	game._opening_next()
	await process_frame
	if game.screen != "opening" or str(game.opening_sequence.get("id", "")) != "childhood_home":
		failures.append("Continue from I-00 did not enter the real childhood-home film")
	if not is_instance_valid(game.opening_director) or not game.opening_director.camera.current or game.world.get_node("WorldCamera").current:
		failures.append("The history-to-childhood handoff lost the active film camera")
	report["handoff"] = {"from_sequence": str(report.initial_sequence),
		"to_sequence": str(game.opening_sequence.get("id", "")), "screen": game.screen,
		"opening_camera_current": is_instance_valid(game.opening_director) and game.opening_director.camera.current,
		"gameplay_camera_current": game.world.get_node("WorldCamera").current}
	if game.screen == "opening" and str(game.opening_sequence.get("id", "")) == "childhood_home":
		_present(0, 0.1)
		await _capture("history-to-childhood-home", 0)
	_write_report()
	game.free()
	quit(0 if failures.is_empty() else 1)


func _present(index: int, normalized_time: float) -> void:
	game.opening_index = index
	game._opening_set_paused(false)
	game._opening_present()
	# Main is disabled above; the real director and stage are explicitly
	# sampled while unpaused. A paused stage must never be used as motion proof.
	game.opening_director.set_process(false)
	# Existing rigs keep their authored anatomy and exported idle animation.
	for actor: Node in get_nodes_in_group("village_people"):
		if game.world.is_ancestor_of(actor):
			actor.refresh_lod(game.opening_director.camera)
			actor.sample_pose("idle", 0.25)
	_sample_beat(index, normalized_time)


func _sample_beat(index: int, fraction: float) -> void:
	var beat: Dictionary = game.opening_sequence.beats[index]
	var full_seconds := maxf(float(beat.get("duration", 6.0)), game.opening_voice_duration)
	var cut: Dictionary = game._beat_cut(beat, fraction)
	var seconds := fraction * full_seconds
	if str(cut.shot_id) != game.opening_director.shot_id:
		game.opening_director.mission_actor_id = str(cut.actor_id)
		game.opening_director.play(str(cut.shot_id), maxf(0.1, full_seconds * float(cut.span)), false, seconds, float(cut.local))
		game.opening_director.set_process(false)
	game.opening_overlay.set_progress(fraction)
	game.opening_director.sample(str(cut.shot_id), 1.0 if bool(beat.get("final", false)) else float(cut.local), seconds)


func _capture(label: String, index: int) -> void:
	for frame in 4:
		await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	if shot == null or shot.is_empty() or shot.save_png(output.path_join(label + ".png")) != OK:
		failures.append("The real viewport produced no usable image: " + label)
	var pose: Dictionary = game.opening_director.snapshot()
	var actors: Array[Dictionary] = []
	for actor: Node in get_nodes_in_group("village_people"):
		if game.world.is_ancestor_of(actor):
			actors.append({"role": actor.role, "age": actor.age, "asset": actor.active_model_path, "lod": actor.detail, "clip": actor.clip})
	report.captures.append({"file": label + ".png", "pixels": [root.size.x, root.size.y],
		"beat_index": index, "shot_id": pose.shot_id, "position": str(pose.position),
		"camera_transform": str(pose.transform), "fov": pose.fov,
		"quality": str(game.ui._quality), "scale_3d": root.scaling_3d_scale, "actors": actors})
	print("OPENING_CAPTURE ", label)


func _record_motion() -> void:
	DirAccess.make_dir_recursive_absolute(output.path_join("motion"))
	var frame_index := 0
	var lengths: Array[float] = []
	var historical_frames := 0
	var bone_changes := 0
	var wind_changes := 0
	var prior_bone := Transform3D.IDENTITY
	var prior_wind := -1.0
	for index in game.opening_sequence.beats.size():
		var beat: Dictionary = game.opening_sequence.beats[index]
		var is_final := bool(beat.get("final", false))
		_present(index, 0.0)
		var full_seconds := 8.0 if is_final else maxf(float(beat.get("duration", 6.0)), game.opening_voice_duration)
		var seconds := minf(full_seconds, motion_seconds_per_shot) if motion_seconds_per_shot > 0.0 else full_seconds
		var start_second := (full_seconds - seconds) * 0.5
		lengths.append(seconds)
		var count := ceili(seconds * motion_fps)
		for frame in count:
			var t := (start_second + float(frame) / motion_fps) / full_seconds
			for actor: Node in get_nodes_in_group("village_people"):
				if game.world.is_ancestor_of(actor):
					actor.sample_pose("idle", fposmod(float(frame) / motion_fps * 0.45, 1.0))
			_sample_beat(index, t)
			var stage := game.opening_director._i00_stage as Node3D
			if is_instance_valid(stage) and stage.is_visible_in_tree():
				if game.opening_director.paused or bool(stage.get("_presentation_paused")):
					failures.append("Historical motion was sampled while its real presentation was paused")
				var figure := stage._formation[0] as Node3D
				var rig: Skeleton3D = figure._motion.skeleton
				var head := rig.find_bone("Head") if rig != null else -1
				if head < 0:
					failures.append("Historical motion has no original measurable head bone")
				else:
					var bone := rig.get_bone_global_pose(head)
					var wind := float(stage._standards[0].textile.get_shader_parameter("wind_seconds"))
					if historical_frames > 0:
						bone_changes += 0 if bone.is_equal_approx(prior_bone) else 1
						wind_changes += 0 if is_equal_approx(wind, prior_wind) else 1
					prior_bone = bone
					prior_wind = wind
					historical_frames += 1
			if game.world.has_method("set_presentation_time"):
				game.world.set_presentation_time(float(frame_index) / motion_fps)
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			if shot == null or shot.is_empty() or shot.save_png(output.path_join("motion/frame-%05d.png" % frame_index)) != OK:
				failures.append("Missing motion frame " + str(frame_index))
			frame_index += 1
		print("OPENING_MOTION_SHOT ", index, " ", count, " frames")
	if historical_frames < 2 or bone_changes <= 0 or wind_changes <= 0:
		failures.append("The historical recording did not advance its original rig and cloth")
	report["motion"] = {"frames": frame_index, "playback_fps": motion_fps,
		"seconds": float(frame_index) / motion_fps, "beat_durations": lengths, "quality": motion_profile,
		"excerpt": motion_seconds_per_shot > 0.0, "seconds_per_shot": motion_seconds_per_shot,
		"sampling": "Centered excerpts with authored camera speed" if motion_seconds_per_shot > 0.0 else "Complete authored timeline",
		"captured_from_actual_renderer": true, "real_time_benchmark": false,
		"historical_frames": historical_frames, "bone_change_frames": bone_changes,
		"wind_change_frames": wind_changes, "stage_clock": "unpaused_explicit_film_time",
		"objective_card_hold_seconds": 8.0 if motion_seconds_per_shot <= 0.0 else minf(8.0, motion_seconds_per_shot),
		"audio": "not captured; existing ambience is not part of this visual review"}


func _write_report() -> void:
	report["errors"] = failures
	var file := FileAccess.open(output.path_join("runtime-review.json"), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(report, "  ") + "\n")
		file.close()
	else:
		failures.append("Could not write the runtime review receipt")
	print("OPENING_GRAPHICS_REVIEW ", JSON.stringify(failures))
