extends SceneTree
## Uses the menu entry, the game's touch controls, imported character skin,
## real fixed-step physics and the player's actual third-person viewport.
const Observer := preload("res://tests/valdora_gait_sole_observer.gd")
const Arena := preload("res://scripts/world/marcus_arena.gd")
const MODEL := "res://assets/characters/marcus_quality_0.glb"
const DT := 1.0 / 60.0
var failures: Array[String] = []
var output: String
var capture: String
var prior_floor := false
var arena: Arena
var game
var observer := Observer.new()
var checks := 0
var rows: Array[Dictionary] = []
var seen: Array[String] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--observe-prior-floor":
			prior_floor = true
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		if arg.begins_with("--frames="):
			capture = arg.trim_prefix("--frames=")
	if not capture.is_empty() and (DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(capture) or not DirAccess.get_files_at(capture).is_empty()):
		quit(2)
		return
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("FAIL: ", label)


func _touch(at: Vector2, finger: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = finger
	event.pressed = down
	root.push_input(event, true)


func _tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	_touch(at, 2, true)
	_touch(at, 2, false)


func _thumb(down: bool) -> void:
	var rect := arena._pad.get_global_rect()
	_touch(rect.get_center() + Vector2.UP * rect.size.y * 0.44, 1, down)


func _drag(old: Vector2, next: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = next
	event.relative = next - old
	event.index = 4
	root.push_input(event, true)


func _enter_arena() -> bool:
	for id: String in ["MenuExtras", "MarcusArena"]:
		var button := game.ui.find_child(id, true, false) as Button
		var available := is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled
		_check(available, "Visible and enabled menu entry: " + id)
		if not available:
			return false
		button.pressed.emit()
		await process_frame
	arena = game._marcus_arena
	var entered: bool = is_instance_valid(arena) and game.screen == "marcus_arena" and is_instance_valid(arena.camera)
	_check(entered, "Normal menu action entered standalone arena")
	return entered


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ui.action_requested.emit("intro_finished", {})
	await process_frame
	var before: Dictionary = game.model.data.duplicate(true)
	if not await _enter_arena():
		quit(1)
		return
	if prior_floor:
		arena.figure.fit_marcus_arena_floor = false
	for frame in 15:
		await physics_frame
	_check(arena.figure.active_model_path == MODEL and arena.figure.identity == "marcus" and arena.figure.age == 12, "Controlled actor is Marcus' named original, age twelve")
	_check(arena.figure.get_parent() == arena.player and root.get_camera_3d() == arena.camera, "Input owner and rendered player camera belong to the arena")
	_check(arena.get_tree().get_nodes_in_group("village_people").size() == 1, "Exactly one person in active arena tree")
	_check(arena.figure._service_nodes.is_empty() and not arena.figure._has_sword and not arena.figure._has_shield, "Civilian Marcus has no weapon or service gear")
	_check(observer.bind(arena.figure.body), "Original weighted Marcus skin and feet bound")
	var ray := PhysicsRayQueryParameters3D.create(arena.player.position + Vector3.UP, arena.player.position + Vector3.DOWN, 1, [arena.player.get_rid()])
	var hit := arena.get_world_3d().direct_space_state.intersect_ray(ray)
	var floor_id := ""
	if not hit.is_empty():
		var body: StaticBody3D = hit.collider
		floor_id = str(body.shape_owner_get_owner(body.shape_find_owner(hit.shape)).name)
	_check(floor_id == "C_Arena" and arena.player.is_on_floor(), "Real exported C_Arena collision supports the actor")
	if not observer.ready:
		quit(1)
		return
	observer.begin()
	var start := arena.player.position
	var control_centre := arena._controls.size * 0.5
	var yaw_start := arena._yaw
	var planted := Vector3.INF
	var max_action_travel := 0.0
	var max_hand_arc := 0.0
	var recover_at := Vector3.INF
	var recover_hand_arc := 0.0
	var max_swing_clearance := 0.0
	var max_braking_gap := 0.0
	var hand_at := Vector3.INF
	var skeleton: Skeleton3D = arena.figure.body.find_children("*", "Skeleton3D", true, false)[0]
	var wrist := skeleton.find_bone("Hand_R")
	for frame in 340:
		if frame == 25:
			_tap(arena._pace)
			_thumb(true)
		if frame == 108:
			_tap(arena._beat)
			_thumb(false)
		# Orbit using the independent camera finger while the body brakes.
		if frame == 109:
			_touch(control_centre, 4, true)
		if frame >= 110 and frame < 142:
			var step := Vector2(-9.0, 0)
			_drag(control_centre + step * float(frame - 110), control_centre + step * float(frame - 109))
		if frame == 142:
			_touch(control_centre, 4, false)
		await physics_frame
		observer.observe(arena.player, arena.figure, arena.figure.rotation.y)
		var entry: Dictionary = observer.trace.duplicate(true)
		entry["tick"] = frame
		entry["action_phase"] = arena.phase
		for side: String in ["L","R"]:
			var foot: Dictionary = entry.feet[side]
			if foot.get("supported", false) and arena.phase == "brake":
				max_braking_gap = maxf(max_braking_gap, float(foot.sole_gap_m))
			elif not foot.get("supported", false) and arena.figure.clip == "run":
				max_swing_clearance = maxf(max_swing_clearance, float(foot.sole_gap_m))
		rows.append(entry)
		if seen.is_empty() or seen[-1] != arena.phase:
			seen.append(arena.phase)
		if arena.phase in ["ready", "action", "recover"]:
			if not planted.is_finite():
				planted = arena.player.position
			max_action_travel = maxf(max_action_travel, arena.player.position.distance_to(planted))
		if arena.phase in ["action", "recover"]:
			var wrist_now := skeleton.get_bone_global_pose(wrist).origin
			if not hand_at.is_finite():
				hand_at = wrist_now
			max_hand_arc = maxf(max_hand_arc, wrist_now.distance_to(hand_at))
			if arena.phase == "recover" and arena.figure.clip == "train":
				if not recover_at.is_finite():
					recover_at = wrist_now
				recover_hand_arc = maxf(recover_hand_arc, wrist_now.distance_to(recover_at))
		if not capture.is_empty() and frame % 2 == 0:
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			if picture.save_jpg(capture.path_join("%04d.jpg" % (frame / 2)), 0.90) != OK:
				_check(false, "Native viewport frame write")
				quit(1)
				return
	if not capture.is_empty():
		RenderingServer.render_loop_enabled = false
	var route := observer.result()
	_check(seen == ["idle","brake","ready","action","recover","idle"], "Run, brake, prepare, native beat, recover and idle")
	_check(route.clips.has("run") and route.clips.has("block") and route.clips.has("train"), "Different actual animation clips observed")
	_check(route.peak_speed_m_s >= 3.5 and arena.player.position.distance_to(start) >= 3.0, "Original touch stick and pace control reached running speed")
	_check(absf(arena._yaw - yaw_start) > 0.8, "Third-person camera responds to independent native look finger")
	_check(max_action_travel < 0.01 and route.final_speed_m_s < 0.01, "Planted root throughout action and return")
	_check(max_hand_arc > 0.08 and route.stance_samples > 50 and route.finite, "Measured skin support and right wrist travel on the original rig")
	var final_feet: Dictionary = rows[-1].feet
	_check(max_braking_gap < 0.01 and route.max_penetration_m < 0.01 and max_swing_clearance > 0.04, "Real standing sole on floor during brake, running swing still clears")
	_check(final_feet.L.supported and final_feet.R.supported and absf(final_feet.L.sole_gap_m) < 0.005 and absf(final_feet.R.sole_gap_m) < 0.005, "Both real soles settle at final idle")
	_check(recover_hand_arc > 0.05, "Actual right wrist moves during native recovery, independent of phase title")
	var normal_rows := rows.size()
	# Exercise the authored boundary by walking there using the same pad.
	_thumb(true)
	var edge_ratio := 0.0
	for tick in 780:
		await physics_frame
		var point := arena.player.position
		edge_ratio = Vector2(point.x / 41.5, point.z / 25.5).length()
		if edge_ratio > 0.90:
			break
	_tap(arena._beat)
	_thumb(false)
	var stopped := false
	for tick in 240:
		await physics_frame
		if arena.phase == "ready":
			stopped = true
		if stopped and arena.phase == "idle":
			break
	_check(edge_ratio > 0.90 and stopped and arena.phase == "idle" and arena.player.is_on_floor(), "Run and contactless action near actual arena edge")
	_tap(arena._beat)
	await physics_frame
	var frozen: String = arena.phase
	_tap(arena._pause)
	for tick in 12:
		await physics_frame
	_check(arena.paused and arena.phase == frozen, "Pause freezes requested action")
	_tap(arena._pause)
	for tick in 240:
		await physics_frame
		if arena.phase == "idle":
			break
	_check(not arena.paused and arena.phase == "idle", "Action from standing resumes correctly")
	# Repeated genuine guard requests consume the isolated combat authority.
	var attempts := 0
	while float(arena.practice.data.village.unarmed.stamina) >= arena.Combat.GUARD_COST and attempts < 14:
		_tap(arena._guard)
		await physics_frame
		for tick in 65:
			await physics_frame
			if arena.phase == "idle":
				break
		attempts += 1
	if not capture.is_empty():
		RenderingServer.render_loop_enabled = true
	var low: float = arena.practice.data.village.unarmed.stamina
	var label := arena._status.text
	_tap(arena._beat)
	for tick in 8:
		await physics_frame
		if not capture.is_empty() and tick % 2 == 0:
			await _tired_frame(tick / 2)
	var denied := arena.phase == "idle" and arena.figure.clip == "idle" and float(arena.practice.data.village.unarmed.guard_remaining) == 0.0
	var breath_deg := 0.0
	if is_instance_valid(arena.figure._posed_rig):
		var bone := skeleton.find_bone("Spine")
		breath_deg = rad_to_deg(arena.figure._base_spine.angle_to(skeleton.get_bone_pose_rotation(bone)))
	_check(attempts >= 9 and low < arena.Combat.GUARD_COST and "Holt Luft" in label and denied, "Actual repeated native guard exhausts its private budget and refuses the next action")
	_check(breath_deg >= 1.5, "Tired original spine bends and breathes while soles stay planted")
	for tick in 75:
		await physics_frame
		if not capture.is_empty() and tick % 2 == 0:
			await _tired_frame(4 + tick / 2)
	if not capture.is_empty():
		RenderingServer.render_loop_enabled = false
	_check(float(arena.practice.data.village.unarmed.stamina) >= arena.Combat.GUARD_COST and arena.practice.data.village.unarmed.practice_hits == 0 and arena.practice.data.village.unarmed.resolved_hits == 0 and not arena.Combat.service_gear(arena.practice.data), "Authoritative recovery restores availability, no hits or adult entitlement")
	var receipt := {"test":"native_arena_touch", "original_floor_solver":not prior_floor, "model":MODEL, "source_sha256":FileAccess.get_sha256(MODEL),
		"resource_uid":ResourceUID.id_to_text(ResourceLoader.get_resource_uid(MODEL)), "rig":observer.contract(),
		"floor":floor_id, "camera":str(arena.camera.name), "samples":normal_rows, "phases":seen, "motion":route,
		"tired":{"guard_attempts":attempts, "stamina":low, "denied":denied, "spine_lean_deg":breath_deg},
		"brake_max_support_gap_m":max_braking_gap,"run_swing_max_clearance_m":max_swing_clearance,
		"final_sole_gap_m":[final_feet.L.sole_gap_m,final_feet.R.sole_gap_m],"recovery_wrist_excursion_m":recover_hand_arc,
		"phase_root_travel_m":max_action_travel, "wrist_excursion_m":max_hand_arc, "edge_radius_fraction":edge_ratio,
		"trace":rows, "foot_speeds":_foot_speeds(), "movie_frame_rate":30 if not capture.is_empty() else 0}
	var old: WeakRef = weakref(arena.player)
	_tap(arena._controls.get_node("Leave"))
	await process_frame
	await process_frame
	_check(game.screen == "menu" and not is_instance_valid(old.get_ref()), "Leaving destroys the controlled body")
	if not await _enter_arena():
		quit(1)
		return
	_check(is_instance_valid(arena) and arena.phase == "idle" and arena.player.position.distance_to(Arena.SPAWN) < 0.20, "Re-entry creates an independent unplayed visit")
	_tap(arena._controls.get_node("Leave"))
	_check(before == game.model.data and not FileAccess.file_exists(game.SAVE_PATH) and not FileAccess.file_exists("user://imperathen_city_exploration.json"), "No campaign writes, position saves, equipment or damage")
	receipt["failures"] = failures
	receipt["checks"] = checks
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(receipt, "\t") + "\n")
		else:
			_check(false, "Receipt output")
	print("MARCUS_ARENA_NATIVE ", checks-failures.size(), "/", checks, " phases=",seen," clips=",route.clips," hand=",max_hand_arc," edge=",edge_ratio)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _foot_speeds() -> Dictionary:
	var groups := {}
	var previous := {}
	for row: Dictionary in rows:
		var step: String = str(row.action_phase) if row.action_phase != "idle" else str(row.clip)
		for side: String in ["L","R"]:
			var foot: Dictionary = row.feet[side]
			if foot.has("stance_world") and previous.has(side) and previous[side].step == step and int(foot.stance_frames) == int(previous[side].frames) + 1 and int(foot.stance_vertex) == int(previous[side].vertex):
				var point := Vector2(foot.stance_world[0], foot.stance_world[2])
				var speed := point.distance_to(previous[side].at) / DT
				if not groups.has(step):
					groups[step] = []
				groups[step].append(speed)
			previous.erase(side)
			if foot.has("stance_world"):
				previous[side] = {"at":Vector2(foot.stance_world[0],foot.stance_world[2]), "step":step,"frames":foot.stance_frames,"vertex":foot.stance_vertex}
	var result := {}
	for step: String in groups:
		var speeds: Array = groups[step]
		speeds.sort()
		result[step] = {"continuous_sole_samples":speeds.size(), "median_m_s":speeds[speeds.size()/2],
			"p95_m_s":speeds[ceili(0.95 * speeds.size())-1], "max_m_s":speeds.back()}
	return result


func _tired_frame(frame: int) -> void:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if picture.save_jpg(capture.path_join("tired-%04d.jpg" % frame), 0.90) != OK:
		_check(false, "Native fatigue viewport frame write")
