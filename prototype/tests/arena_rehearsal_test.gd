extends SceneTree
## Enter Rome through the installed game's normal menu, walk onto its original
## arena deck and operate the same context button a player receives.
const Entry := preload("res://main.tscn")
const Arena := preload("res://scripts/monuments/arena_rehearsal.gd")
const City := preload("res://scripts/world/city_exploration.gd")
const FAMILIES := {"unit_legacy_gladiator_0":"85dc66b0f0162955d8d17e90f6c8722697e10bca1fa7495eaf27d5f09cb47123", "unit_legacy_mail_soldier_1":"4ba5fc09681e12a3ec891e34288fa3c082c3b786f8943f4200d3696d3dab0a82"}
var failures: PackedStringArray
var checks := 0
var phase_frames := {}
var starts: Array[String] = []
var travel := 0.0
var max_action_angle := 0.0
var max_reaction_angle := 0.0
var capture_dir := ""
var images: Array[Dictionary] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir=") and DisplayServer.get_name() != "headless":
			capture_dir = argument.trim_prefix("--capture-dir=")
			DirAccess.make_dir_recursive_absolute(capture_dir)
			RenderingServer.render_loop_enabled = false
	_run.call_deferred()


func _check(done: bool, label: String) -> bool:
	checks += 1
	if not done:
		failures.append(label)
		printerr("ARENA_REHEARSAL_FAIL ", label)
	return done


func _run() -> void:
	var game = Entry.instantiate()
	root.add_child(game)
	for frame in 4:
		await process_frame
	game.ui._finish_intro()
	await process_frame
	var button := game.ui.find_child("ImperialCityExploration", true, false) as Button
	if _check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "Installed Imperial Rome menu route"):
		button.pressed.emit()
		for frame in 4:
			await process_frame
		var city = game.city_exploration as City
		if _check(is_instance_valid(city) and city.city_available and city.arena_rehearsal != null and city.campaign == null, "Real, dated amphitheatre in an isolated visit"):
			await _visit(city)
		game._leave_city_exploration()
		await process_frame
	game.free()
	await process_frame
	if not capture_dir.is_empty():
		var file := FileAccess.open(capture_dir.path_join("frames.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"physics_hz": 60, "frames": images, "phases": phase_frames}, "  "))
		file.close()
	print("ARENA_REHEARSAL_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "frames":phase_frames, "walked_m":travel,"native_starts":starts,"action_arm_rad":max_action_angle,"reaction_spine_rad":max_reaction_angle}))
	quit(0 if failures.is_empty() else 1)


func _visit(city: City) -> void:
	var arena := city.arena_rehearsal
	for source: String in FAMILIES:
		_check(FileAccess.get_sha256("res://assets/meshy/characters/%s.glb" % source) == FAMILIES[source], "Pinned original " + source)
	_check(not arena.reachable(city.player) and arena.get_child_count() == 0, "Outside the gate no performance actors are allocated")
	var origin := city.player.global_position
	var watch_spot := arena.global_position + Vector3(-4.5, 0, 0)
	city._running = true
	for tick in 2200:
		var direction := watch_spot - city.player.global_position
		direction.y = 0
		if direction.length() < 0.25:
			break
		var local := direction.normalized().rotated(Vector3.UP, -city._yaw)
		city._touch_move = Vector2(local.x, local.z)
		await physics_frame
	city._touch_move = Vector2.ZERO
	for tick in 25:
		await physics_frame
	travel = origin.distance_to(city.player.global_position)
	if not _check(travel > 45 and arena.reachable(city.player) and city.player.is_on_floor(), "Actual player walks through the processional gate to the arena floor (%.2f m)" % travel):
		print("ARENA_POSITION ", origin, " ", city.player.global_position, " ", watch_spot)
		return
	city._refresh_market_buttons()
	if not _check(city._trade_button.text == "Arenaprobe starten" and not city._trade_button.disabled, "Reachable arena exposes its real context button"):
		return
	var rules := city.training.state().duplicate(true)
	city._trade_button.pressed.emit()
	if not _check(arena.phase == &"ready" and is_instance_valid(arena.lead) and is_instance_valid(arena.partner), "Both original actor cores entered readiness"):
		return
	var lead := arena.lead
	var partner := arena.partner
	for actor: CharacterCore in [lead, partner]:
		actor.get_animation_tree().animation_started.connect(func(clip: StringName): starts.append(str(actor.get_meta("meshy_core_family")) + "/" + clip))
	var start_positions := [lead.global_position, partner.global_position]
	var first_arm := lead.get_bone_world_transform(&"Forearm_R").basis.get_rotation_quaternion()
	var first_spine := partner.get_bone_world_transform(&"Spine").basis.get_rotation_quaternion()
	var max_root_drift := 0.0
	for tick in 440:
		var phase := str(arena.phase)
		if not phase_frames.has(phase):
			phase_frames[phase] = tick
		max_root_drift = maxf(max_root_drift, Vector2(lead.global_position.x-start_positions[0].x, lead.global_position.z-start_positions[0].z).length())
		max_root_drift = maxf(max_root_drift, Vector2(partner.global_position.x-start_positions[1].x, partner.global_position.z-start_positions[1].z).length())
		if phase == "action":
			max_action_angle = maxf(max_action_angle, first_arm.angle_to(lead.get_bone_world_transform(&"Forearm_R").basis.get_rotation_quaternion()))
		if phase == "reaction":
			max_reaction_angle = maxf(max_reaction_angle, first_spine.angle_to(partner.get_bone_world_transform(&"Spine").basis.get_rotation_quaternion()))
		if not capture_dir.is_empty() and (tick % 5 == 0 or phase == "idle"):
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var name := "%04d.png" % tick
			_check(image != null and image.save_png(capture_dir.path_join(name)) == OK, "Native arena framebuffer " + name)
			images.append({"file": name, "tick": tick, "phase": phase})
			RenderingServer.render_loop_enabled = false
		if phase == "idle":
			break
		await physics_frame
	_check(phase_frames.keys() == ["ready", "action", "reaction", "return", "idle"], "All four phases return to idle in order")
	_check("unit_legacy_gladiator/attack" in starts and "unit_legacy_mail_soldier/hit" in starts, "Both imported animated clips actually started in their own trees")
	_check(max_action_angle > 0.10 and max_reaction_angle > 0.10, "Both original skinned rigs change pose during action and reaction")
	_check(max_root_drift <= 0.002, "No root displacement during the performance")
	for target: StringName in [&"ready", &"action", &"reaction", &"return"]:
		city._trade_button.pressed.emit()
		for tick in 400:
			if arena.phase == target:
				break
			await physics_frame
		if not _check(arena.phase == target, "Reached cancellable phase " + target):
			return
		city._trade_button.pressed.emit()
		await process_frame
		_check(arena.phase == &"idle" and arena.lead == null and arena.partner == null and arena.get_child_count() == 0, "Context cancellation removes both actors in " + target)
	city._trade_button.pressed.emit()
	city.set_paused(true)
	await process_frame
	_check(arena.phase == &"idle" and arena.get_child_count() == 0, "Pausing cancels the performance")
	city.set_paused(false)
	city._trade_button.pressed.emit()
	var retreat := Vector3.LEFT.rotated(Vector3.UP, -city._yaw)
	city._touch_move = Vector2(retreat.x, retreat.z)
	for tick in 260:
		await physics_frame
		if not arena.reachable(city.player):
			break
	city._touch_move = Vector2.ZERO
	await physics_frame
	await process_frame
	_check(not arena.reachable(city.player) and arena.get_child_count() == 0, "Leaving on foot cancels the performance")
	_check(city.training.state().practice_hits == rules.practice_hits and city.training.state().stamina == rules.stamina, "Arena cues preserve practice results and stamina")
