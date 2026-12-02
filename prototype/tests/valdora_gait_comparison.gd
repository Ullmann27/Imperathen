extends SceneTree
## Deterministic A/B in the production Valdora GameWorld, with original actors.
## Feed the same path to the player. Marcus follows through CompanionWorld.
## Optional graphics mode records the same run in the actual Godot viewport.

const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Childhood := preload("res://scripts/story/village_childhood.gd")
const StoryFixture := preload("res://tests/motion_world_measurement.gd")
const SoleObserver := preload("res://tests/valdora_gait_sole_observer.gd")
const Motion := preload("res://scripts/visuals/character_motion.gd")
const DT := 1.0 / 60.0
const FLAT := Vector2(-18.0, -62.0)
const REVERSE := Vector2(8.0, -56.0)
const HILL := Vector2(0.0, -77.7)
const EAST := Vector2.RIGHT
const NORTH := Vector2.UP
const FLAT_SCRIPT := [
	["stand", 36, Vector2.ZERO, false, "Stand"], ["step_off", 30, EAST, false, "Anlauf"],
	["walk", 84, EAST, false, "Gehen"], ["jog", 200, EAST, true, "Joggen"],
	["brake", 162, Vector2.ZERO, false, "Abbremsen"], ["turn_90", 258, Vector2.DOWN, false, "90°-Wende"],
	["settle", 120, Vector2.ZERO, false, "Stand nach der Wende"],
]
const REVERSE_SCRIPT := [
	["turn_180", 282, NORTH, false, "180°-Wende"], ["settle", 144, Vector2.ZERO, false, "Stand nach dem Richtungswechsel"],
]
const HILL_SCRIPT := [
	["stand", 36, Vector2.ZERO, false, "Stand am Hang"], ["hill_walk", 126, NORTH, false, "Am Hang gehen"],
	["hill_jog", 186, NORTH, true, "Am Hang joggen"], ["brake", 162, Vector2.ZERO, false, "Am Hang abbremsen"],
]
## Native review excerpts. Six physics ticks per framebuffer = ten source
## frames per second. The schedules are shared exactly between comparisons.
const REVIEW_FRAMES := {
	"flat/walk": [[18, 8, 6, "marcus"], [18, 8, 6, "boy"]],
	"flat/jog": [[146, 8, 6, "marcus"]],
	"flat/brake": [[101, 9, 6, "marcus"]],
	"flat/turn_90": [[12, 8, 6, "marcus"]],
	"flat_reverse/turn_180": [[8, 8, 6, "boy"]],
	"slope/hill_walk": [[48, 8, 6, "marcus"], [48, 8, 6, "boy"]],
}
const BRAKE_FRAMES := {"flat/brake": [[82, 17, 4, "marcus"]]}
const TURN_FRAMES := {"flat_reverse/turn_180": [[15, 19, 3, "boy"]]}
## Stop review at 30 source frames per second from the brake onset; Marcus
## follows and stops later. Every due tick is rendered three times: side
## review camera, foot-level insert and the production gameplay camera.
const STOP_FRAMES := {
	"flat/brake": [[0, 30, 2, "boy"], [70, 30, 2, "marcus"]],
	"slope/brake": [[0, 30, 2, "boy"], [70, 30, 2, "marcus"]],
}

var world: World
var boy: CharacterBody3D
var marcus: CharacterBody3D
var figures: Dictionary[String, Person]
var camera: Camera3D
var excerpt_view: SubViewport
var heading: Label
var description: Label
var variant: String = "A"
var view_actor: String = "marcus"
var camera_actor: String = "boy"
var panel_title: String
var panel_entry: bool = false
var output: String
var baseline_path: String
var capture: bool = false
var frames_dir: String
var frame_plan: String = "review"
## Extra jog ticks before each brake. The stop then begins at another point of
## the stride, so one lucky phase cannot hide a sliding sole. 0 = reference.
var brake_shift: int = 0
var segment_key: String
var frame_manifest: Array[Dictionary] = []
var close_feet: bool = false
var camera_axis: Vector2 = EAST
var current_trace: Array[Dictionary] = []
var profiles: Dictionary[String, String] = {"boy": "", "marcus": ""}
var observers: Dictionary[String, SoleObserver]
var failures: Array[String] = []
var evidence: Dictionary = {"passes": {}, "source": {}, "comparison": {}}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--variant="):
			variant = arg.trim_prefix("--variant=")
		elif arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--view="):
			view_actor = arg.trim_prefix("--view=")
		elif arg.begins_with("--baseline="):
			baseline_path = arg.trim_prefix("--baseline=")
		elif arg.begins_with("--brake-shift="):
			brake_shift = clampi(int(arg.trim_prefix("--brake-shift=")), 0, 60)
		elif arg.begins_with("--frames-dir="):
			frames_dir = arg.trim_prefix("--frames-dir=")
			capture = true
		elif arg.begins_with("--frame-plan="):
			frame_plan = arg.trim_prefix("--frame-plan=")
		elif arg.begins_with("--marcus-profile="):
			profiles.marcus = arg.trim_prefix("--marcus-profile=")
		elif arg.begins_with("--boy-profile="):
			profiles.boy = arg.trim_prefix("--boy-profile=")
		elif arg == "--capture":
			capture = true
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or variant not in ["A", "B"] or view_actor not in ["marcus", "boy", "both"] or output.is_empty() or (capture and DisplayServer.get_name() == "headless"):
		printerr("Usage: isolated Godot --script res://tests/valdora_gait_comparison.gd -- --variant=A|B --output=/fresh/file.json [--capture] [--view=marcus|boy|both] [--marcus-profile=/file] [--boy-profile=/file]")
		quit(2)
		return
	if FileAccess.file_exists(output):
		printerr("Evidence path already exists")
		quit(2)
		return
	if capture:
		# The same production vegetation route used on Android avoids known
		# llvmpipe geometry artifacts from the desktop instanced wind path.
		OS.set_environment("IMPERATHEN_VEGETATION_SAFE", "1")
	if not frames_dir.is_empty():
		if frame_plan not in ["review", "brake", "turn", "stop"] or not DirAccess.dir_exists_absolute(frames_dir) or not DirAccess.get_files_at(frames_dir).is_empty():
			printerr("Selected native capture requires a fresh empty directory and --frame-plan=review|brake|turn|stop")
			quit(2)
			return
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true
	Engine.physics_ticks_per_second = 60
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	if not ok:
		failures.append(label)
		printerr("FAIL: " + label)
	return ok


func _run() -> void:
	evidence["variant"] = variant
	evidence["control_sha256"] = {
		"world": FileAccess.get_sha256("res://scripts/world/game_world.gd"),
		"follow": FileAccess.get_sha256("res://scripts/story/companion_follow.gd"),
		"roles": FileAccess.get_sha256("res://scripts/world/companion_world.gd"),
		"poses": FileAccess.get_sha256("res://scripts/visuals/village_person.gd"),
		"motion": FileAccess.get_sha256("res://scripts/visuals/character_motion.gd"),
		"youth_sole_contact": FileAccess.get_sha256("res://scripts/visuals/youth_sole_contact.gd"),
		"comparison_retarget": FileAccess.get_sha256("res://scripts/visuals/gait_comparison.gd") if FileAccess.file_exists("res://scripts/visuals/gait_comparison.gd") else "",
	}
	evidence["conditions"] = {"sample_hz": 60, "brake_shift_ticks": brake_shift, "view": view_actor, "graphical": capture, "android_device_test": false,
		"engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(),
		"presentation": "Leicht/low production shadows, static Android-safe plants, 14:00 clear production light" if capture else "balanced physics observation, headless",
		"rig_policy": "Original LOD0; B changes the gait only; no root motion; unchanged collision and follow controller",
		"fixture_policy": "Real new game, then validated story commands to I-06 market_trade. Explicit restored test positions on the existing Valdora terrain before each route, no teleports or forced animation samples during measured input.",
		"coverage_policy": "Per side, visible heel/forefoot skin is CPU weighted from the posed skeleton and measured against layer-1 ray normal. Drift is the maximum of the same low sole vertex in a contiguous supported patch accepted by the runtime. Missing contacts are reported separately, never counted as zero drift.",
		"camera_policy": "The same fixed world-space side angle and subject-relative distance in A/B; actual renderer, no forced clip playback."}
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	world = World.new()
	root.add_child(world)
	world.set_physics_process(false)
	world.set_quality("low" if capture else "balanced")
	world.setup(model.data)
	world.set_active(true)
	if capture:
		_set_review_light()
	boy = world.get_node("Player") as CharacterBody3D
	marcus = world.get_node("Marcus") as CharacterBody3D
	figures = {"boy": boy.get_node("Figure") as Person, "marcus": marcus.get_node("Figure") as Person}
	world.village_life_world.set_physics_process(false)
	_setup_camera()
	var correct_entry: bool = figures.boy.role == "player" and figures.marcus.role == "companion" and figures.marcus.identity == "marcus" and not Childhood.current_step(model.data).is_empty()
	evidence["entry"] = {"mission": Childhood.current_step(model.data).get("id", ""), "age": model.data.player.age,
		"player_position": _vec(boy.global_position), "player_role": figures.boy.role, "marcus_role": figures.marcus.role}
	if not _check(correct_entry, "Expected the distinct playable boy and Marcus in an actual new Valdora campaign") or not _bind_roles():
		_finish()
		return
	_label("Valdora · tatsächlicher Einstieg", true)
	await _ticks(24, Vector2.ZERO, false)
	var fixture: Dictionary = {"errors": []}
	if not _check(StoryFixture.new()._reach_companion_stage(model, "market_trade", fixture), "Real mission commands did not reach market_trade: " + str(fixture.errors)):
		_finish()
		return
	var saved: Dictionary = model.data.duplicate(true)
	if await _place_and_bind(model, saved, FLAT, EAST):
		await _play_run("flat", FLAT_SCRIPT)
	# Fixture starts the two original capsules on neighbouring paths instead
	# of trying to make the player pass through the following companion.
	if await _place_and_bind(model, saved, REVERSE, Vector2.DOWN, Vector2(-1.05, 0.0)):
		await _play_run("flat_reverse", REVERSE_SCRIPT)
	if await _place_and_bind(model, saved, HILL, NORTH):
		await _play_run("slope", HILL_SCRIPT)
	_validate_coverage()
	if variant == "B" and not baseline_path.is_empty():
		_compare_baseline()
	_finish()


func _setup_camera() -> void:
	var target_view: Viewport = root
	if not frames_dir.is_empty():
		excerpt_view = SubViewport.new()
		excerpt_view.size = Vector2i(960, 540) if frame_plan == "stop" else Vector2i(480, 270)
		excerpt_view.world_3d = world.get_world_3d()
		excerpt_view.msaa_3d = root.msaa_3d
		excerpt_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		root.add_child(excerpt_view)
		target_view = excerpt_view
	camera = Camera3D.new()
	camera.fov = 37.0
	if not frames_dir.is_empty():
		camera.far = 42.0
	target_view.add_child(camera)
	camera.make_current()
	if not capture:
		return
	var ui := CanvasLayer.new()
	target_view.add_child(ui)
	var plate := PanelContainer.new()
	plate.position = Vector2(8.0, 7.0) if not frames_dir.is_empty() else Vector2(23.0, 20.0)
	var paint := StyleBoxFlat.new()
	paint.bg_color = Color("1c2727ee")
	paint.border_color = Color("aa945f")
	paint.border_width_left = 4
	paint.content_margin_left = 12.0
	paint.content_margin_right = 14.0
	paint.content_margin_top = 7.0
	paint.content_margin_bottom = 7.0
	plate.add_theme_stylebox_override("panel", paint)
	ui.add_child(plate)
	var lines := VBoxContainer.new()
	plate.add_child(lines)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 14 if not frames_dir.is_empty() else 26)
	lines.add_child(heading)
	description = Label.new()
	description.add_theme_font_size_override("font_size", 10 if not frames_dir.is_empty() else 17)
	description.modulate = Color("e4d3ad")
	lines.add_child(description)


func _bind_roles() -> bool:
	var valid: bool = true
	for id: String in ["boy", "marcus"]:
		var figure: Person = figures[id]
		figure._reload(0)
		figure._check_lod = 1000000.0
		figure.set_process(false)
		var exact: bool = figure.active_model_path == ("res://assets/characters/hero_meshy_italia_civil_0.glb" if id == "boy" else "res://assets/characters/marcus_quality_0.glb")
		if not _check(exact and figure.animator != null and figure.animator.has_animation("march"), "Exact imported original for " + id + " was not bound: " + figure.active_model_path):
			valid = false
			continue
		var observer := SoleObserver.new()
		if not _check(observer.bind(figure.body), "Both original skinned soles must be sampled for " + id):
			valid = false
			continue
		observers[id] = observer
		var record: Dictionary = observer.contract()
		record["model"] = figure.active_model_path
		record["sha256"] = FileAccess.get_sha256(figure.active_model_path)
		record["motion_A"] = "embedded ACCAD" if id == "boy" else "productive shared ACCAD upper body and stride, procedural legs"
		if id == "boy":
			valid = _check(figure._uses_youth_mocap(), "The civilian boy must have the original embedded ACCAD") and valid
		else:
			record["shared_accad_sha256"] = FileAccess.get_sha256(Motion.SHARED_GAITS)
			valid = _check(figure._motion.civilian and not Motion._gait_profile("march").is_empty() and not Motion._gait_profile("run").is_empty(),
				"Marcus A must be the production mixed ACCAD and procedural presentation") and valid
		var before: Dictionary = evidence.source.get(id, {})
		valid = _check(before.is_empty() or before == record, "Model, bind pose and measured sole IDs remain the same for " + id) and valid
		evidence.source[id] = record
		if variant == "B":
			var path: String = profiles[id]
			if not _check(FileAccess.file_exists(path) and figure.has_method("set_gait_comparison") and bool(figure.call("set_gait_comparison", path)), "No valid B profile was applied to the unchanged " + id + " rig"):
				valid = false
			else:
				evidence.comparison[id] = {"track_sha256": FileAccess.get_sha256(path), "applied": true}
	return valid


func _place_and_bind(model: Model, saved: Dictionary, point: Vector2, forward: Vector2, ally_offset: Vector2 = Vector2.ZERO) -> bool:
	await physics_frame
	var ally: Vector2 = point - forward * 1.8 + ally_offset
	var floor_y: float = _floor_at(point)
	var ally_floor_y: float = _floor_at(ally)
	if not _check(is_finite(floor_y) and is_finite(ally_floor_y), "The production terrain must support both restored starting positions"):
		return false
	model.data = saved.duplicate(true)
	model.set_player_position(Vector3(point.x, floor_y + 0.93, point.y))
	# Existing restore contract uses the companion centre, not his feet.
	model.data.village.behavior.people.marcus.position = [ally.x, ally_floor_y + 0.90, ally.y]
	model.data.village.behavior.people.marcus.observed = true
	world.setup(model.data)
	world.set_active(true)
	if capture:
		_set_review_light()
		camera.make_current()
	var yaw: float = atan2(-forward.x, -forward.y)
	world._camera_yaw = 0.0
	figures.boy.rotation.y = yaw
	marcus.rotation.y = yaw
	var bound: bool = _bind_roles()
	return _check(Childhood.companion_specs(model.data).has("marcus"), "Marcus must follow through the real early-campaign CompanionWorld route") and bound


func _floor_at(at: Vector2) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(at.x, 30.0, at.y), Vector3(at.x, -12.0, at.y), 1)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() else INF


func _set_review_light() -> void:
	# Visual-only clock: no changes to WorldModel or night-event authority.
	world.set_presentation_time(14.0)
	world.look.set_conditions(14.0, {})


func _play_run(label: String, sequence: Array) -> void:
	var initial: String = JSON.stringify(world._state).sha256_text()
	var log: Dictionary = {"start": {"boy": _vec(boy.global_position), "marcus": _vec(marcus.global_position)}, "segments": {}}
	for entry: Array in sequence:
		for sample: SoleObserver in observers.values():
			sample.begin()
		current_trace = []
		segment_key = label + "/" + str(entry[0])
		close_feet = str(entry[0]) in ["walk", "hill_walk"]
		var input: Vector2 = entry[2]
		if input.length_squared() > 0.1:
			camera_axis = input
		_label(str(entry[4]), false)
		await _ticks(int(entry[1]) + (brake_shift if str(entry[0]) in ["jog", "hill_jog"] else 0), entry[2], bool(entry[3]), true)
		log.segments[entry[0]] = {"axis": [entry[2].x, entry[2].y], "run_button": entry[3],
			"boy": observers.boy.result(), "marcus": observers.marcus.result(), "trace": current_trace}
	log["final"] = {"boy": _vec(boy.global_position), "marcus": _vec(marcus.global_position)}
	log["state_unchanged"] = JSON.stringify(world._state).sha256_text() == initial
	if variant == "B":
		var samples: Dictionary = {}
		for id: String in ["boy", "marcus"]:
			if figures[id].has_method("get_gait_comparison_receipt"):
				samples[id] = figures[id].call("get_gait_comparison_receipt")
			else:
				samples[id] = {}
			_check(int(samples[id].get("march", 0)) > 0 and (label == "flat_reverse" or int(samples[id].get("run", 0)) > 0),
				"B must actually sample the required Quaternius gaits in " + label + "/" + id)
		log["comparison_samples"] = samples
	evidence.passes[label] = log


func _ticks(count: int, axis: Vector2, running: bool, measure: bool = false) -> void:
	for tick: int in count:
		await physics_frame
		world.set_touch_move(axis)
		world.set_running(running)
		world._move_player(DT)
		world._animate_figure()
		world._update_story_companions(DT)
		figures.boy._process(DT)
		figures.marcus._process(DT)
		if measure:
			observers.boy.observe(boy, figures.boy, figures.boy.global_rotation.y)
			observers.marcus.observe(marcus, figures.marcus, marcus.global_rotation.y)
			current_trace.append({"tick": tick, "boy": observers.boy.trace, "marcus": observers.marcus.trace})
		if capture:
			if frame_plan == "stop" and not frames_dir.is_empty():
				# The gameplay camera eases towards the player; keep it running.
				world._update_camera(DT)
			if frames_dir.is_empty():
				if view_actor == "both" and measure and tick == count / 2:
					camera_actor = "marcus" if camera_actor == "boy" else "boy"
					_paint_label()
				_update_camera()
			elif measure:
				await _capture_due_frames(tick)


func _capture_due_frames(tick: int) -> void:
	var schedule: Dictionary = {"brake": BRAKE_FRAMES, "review": REVIEW_FRAMES, "turn": TURN_FRAMES, "stop": STOP_FRAMES}[frame_plan]
	var windows: Array = schedule.get(segment_key, [])
	for window: Array in windows:
		var offset: int = tick - int(window[0])
		var stride: int = window[2]
		if offset < 0 or offset % stride != 0 or offset >= int(window[1]) * stride:
			continue
		camera_actor = str(window[3])
		_paint_label()
		for view: String in (["side", "feet", "game"] if frame_plan == "stop" else ["side"]):
			var lens: Camera3D = camera
			if view == "game":
				lens = world._camera
			else:
				var wide: bool = close_feet
				if view == "feet":
					close_feet = true
				_update_camera()
				close_feet = wide
				camera.force_update_transform()
			# This viewport shares the real world and its posed bodies, but not the
			# production viewport's framebuffer. Do not copy any actors.
			RenderingServer.viewport_attach_camera(excerpt_view.get_viewport_rid(), lens.get_camera_rid())
			RenderingServer.camera_set_transform(lens.get_camera_rid(), lens.global_transform)
			await process_frame
			excerpt_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var image: Image = excerpt_view.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			var name: String = "%s_%s_%04d.png" % [segment_key.replace("/", "_"), camera_actor if view == "side" else camera_actor + "_" + view, tick]
			if not _check(image != null and not image.is_empty() and image.save_png(frames_dir.path_join(name)) == OK, "Native framebuffer did not capture " + name):
				continue
			frame_manifest.append({"segment": segment_key, "actor": camera_actor, "view": view, "tick": tick,
				"source_hz": 60.0 / float(stride), "file": name, "pixels": [image.get_width(), image.get_height()],
				"camera": _vec(lens.global_position), "viewport_camera_is_review_camera": view != "game" and excerpt_view.get_camera_3d() == camera,
				"gameplay_camera": view == "game",
				"shoes_in_frame": _project_shoes(camera_actor, image.get_size(), lens)})


func _project_shoes(id: String, image_bounds: Vector2i, lens: Camera3D) -> bool:
	var feet: Dictionary = observers[id].trace.get("feet", {})
	var inset := Rect2(Vector2(8, 8), Vector2(image_bounds) - Vector2(16, 16))
	for side: String in ["L", "R"]:
		var point: Array = feet.get(side, {}).get("lowest_sole", [])
		if point.size() != 3:
			return false
		var pos := Vector3(point[0], point[1], point[2])
		# The gameplay camera projects for its own viewport; scale to the excerpt.
		var scale := Vector2(image_bounds) / lens.get_viewport().get_visible_rect().size if lens != camera else Vector2.ONE
		if lens.is_position_behind(pos) or not inset.has_point(lens.unproject_position(pos) * scale):
			return false
	return true


func _update_camera() -> void:
	if not camera.current:
		camera.make_current()
	var actor: CharacterBody3D = marcus if camera_actor == "marcus" else boy
	var subject: Vector3 = actor.global_position
	if actor == boy:
		subject.y -= 0.9
	var turn_close: bool = not frames_dir.is_empty() and frame_plan == "turn"
	var target: Vector3 = subject + Vector3.UP * (0.64 if turn_close else (0.32 if close_feet else 0.78))
	var side: Vector2 = Vector2(-camera_axis.y, camera_axis.x)
	# Inclination and distance never depend on which animation wins. Use the
	# exact same side profile and the same foot-level inserts in both renders.
	var offset: Vector2 = (side * 1.65 + camera_axis * 0.23) if close_feet else (side * 3.05 + camera_axis * 1.35)
	if turn_close:
		offset = side * 2.55 + camera_axis * 0.90
	camera.fov = 42.0 if turn_close else (34.0 if close_feet else 38.0)
	camera.global_position = target + Vector3(offset.x, 0.47 if turn_close else (0.31 if close_feet else 0.69), offset.y)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(target, camera.global_position, 1, [boy.get_rid(), marcus.get_rid()])
	var blocked: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	if not blocked.is_empty():
		camera.global_position = target.lerp(blocked.position, 0.92)
	if camera.global_position.distance_squared_to(target) > 0.0001:
		camera.look_at(target, Vector3.UP)


func _label(text: String, entry: bool) -> void:
	if not capture:
		return
	panel_title = text
	panel_entry = entry
	camera_actor = ("boy" if entry else "marcus") if view_actor == "both" else view_actor
	_paint_label()


func _paint_label() -> void:
	heading.text = variant + "  /  " + ("Marcus · Begleiter" if camera_actor == "marcus" else "Dorfjunge · Spieler") + "  /  " + panel_title
	if panel_entry:
		description.text = "Neue Partie · echte Valdora-Szene · unterschiedliche Spielrollen"
	elif variant == "B":
		description.text = "Quaternius · Originalrig · bestehende Bewegung und Kollision"
	else:
		description.text = ("ACCAD + prozedurale Beine" if camera_actor == "marcus" else "ACCAD · Originalrig") + " · bestehende Bewegung und Kollision"


func _validate_coverage() -> void:
	for terrain: String in ["flat", "flat_reverse", "slope"]:
		if not _check(evidence.passes.has(terrain), "Missing actual route: " + terrain):
			continue
		var run: Dictionary = evidence.passes[terrain]
		_check(run.state_unchanged, "Review must not mutate quest or save data")
		for id: String in ["boy", "marcus"]:
			var floor_motion: int = 0
			var contact: int = 0
			var grade: float = 0.0
			for segment: String in run.segments:
				var row: Dictionary = run.segments[segment]
				var stat: Dictionary = row[id]
				_check(stat.finite, "Finite actual bone transforms in " + terrain + "/" + id)
				# Measured on the posed skin against the ground under that foot.
				_check(int(stat.below_floor_025m_samples) == 0, "No sole deeper than 2.5 cm in its ground: %s/%s/%s has %d samples, %.1f cm at most" % [
					terrain, segment, id, int(stat.below_floor_025m_samples), float(stat.max_penetration_m) * 100.0])
				if segment == "brake":
					# A loaded sole keeps its contact point while the actor stops.
					_check(float(stat.sole_drift_max_m) <= 0.06 and float(stat.max_floor_gap_m) <= 0.05, "Loaded sole stays at its contact while braking: %s/%s/%s drifts %.1f cm, hovers %.1f cm" % [
						terrain, segment, id, float(stat.sole_drift_max_m) * 100.0, float(stat.max_floor_gap_m) * 100.0])
				floor_motion += int(stat.foot_floor_samples)
				contact += int(stat.stance_samples)
				grade = maxf(grade, float(stat.max_floor_grade_deg))
			_check(floor_motion >= 80 and contact >= 10, "Enough measured ground and real planted sole vertices: " + terrain + "/" + id)
			if terrain == "slope":
				_check(grade >= 4.0, "A real slope must be observed under this actor: " + id)
	var flat: Dictionary = evidence.passes.get("flat", {}).get("segments", {})
	var reverse: Dictionary = evidence.passes.get("flat_reverse", {}).get("segments", {})
	if not flat.is_empty():
		for id: String in ["boy", "marcus"]:
			_check(flat.walk[id].peak_speed_m_s > 0.8 and flat.jog[id].peak_speed_m_s > 2.5, "Actual walk and faster gait observed: " + id)
			_check(flat.settle[id].final_speed_m_s < 0.08, "Actor stops at completion: " + id)
			_check(flat.turn_90[id].max_heading_change_deg >= 70, "Actual 90 heading observed: " + id)
	if not reverse.is_empty():
		for id: String in ["boy", "marcus"]:
			_check(reverse.turn_180[id].max_heading_change_deg >= 150, "Actual 180 heading observed: " + id)


func _compare_baseline() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(baseline_path))
	if not _check(parsed is Dictionary and parsed.get("variant") == "A" and parsed.get("failures", [true]).is_empty(),
		"An independent valid A receipt must precede B evaluation"):
		return
	var baseline: Dictionary = parsed
	if not _check(_same_sources(baseline.get("source", {})), "A and B use identical meshes, skeleton rest and sole topology") or not _check(baseline.get("control_sha256", {}) == evidence.control_sha256, "A and B use the same production control sources"):
		return
	var result: Dictionary = {"baseline_sha256": FileAccess.get_sha256(baseline_path), "segments": {}, "quality_flags": []}
	for terrain: String in evidence.passes:
		var run: Dictionary = evidence.passes[terrain]
		var prior: Dictionary = baseline.passes.get(terrain, {}).get("segments", {})
		for phase: String in run.segments:
			var a: Dictionary = prior.get(phase, {})
			var b: Dictionary = run.segments[phase]
			if not _check(not a.is_empty() and _axis(a.axis) == _axis(b.axis) and a.run_button == b.run_button and a.trace.size() == b.trace.size(),
				"Identical A/B control program for " + terrain + "/" + phase):
				continue
			for id: String in ["boy", "marcus"]:
				var key: String = "%s/%s/%s" % [terrain, phase, id]
				var max_root_delta: float = 0.0
				for i: int in a.trace.size():
					var before: Array = a.trace[i][id].root
					var after: Array = b.trace[i][id].root
					max_root_delta = maxf(max_root_delta, Vector3(before[0], before[1], before[2]).distance_to(Vector3(after[0], after[1], after[2])))
				_check(max_root_delta <= 0.005, "No movement-authority regression in " + key)
				var report: Dictionary = {"max_root_delta_m": max_root_delta, "a_stance_samples": a[id].stance_samples,
					"b_stance_samples": b[id].stance_samples, "a_drift_p95_m": _drift_p95(a.trace, id), "b_drift_p95_m": _drift_p95(b.trace, id),
					"a_penetration_m": a[id].max_penetration_m, "b_penetration_m": b[id].max_penetration_m}
				result.segments[key] = report
				if report.a_drift_p95_m != null and report.b_drift_p95_m == null:
					result.quality_flags.append(key + " lost comparable sole contact")
				elif report.a_drift_p95_m != null and report.b_drift_p95_m != null and float(report.b_drift_p95_m) > float(report.a_drift_p95_m) + 0.005:
					result.quality_flags.append(key + " increased 95th-percentile sole drift")
				if float(report.b_penetration_m) > float(report.a_penetration_m) + 0.01:
					result.quality_flags.append(key + " increased sampled sole penetration")
	result["owner_visual_approval"] = false
	evidence["a_b_comparison"] = result


func _axis(parts: Array) -> Vector2:
	return Vector2(float(parts[0]), float(parts[1])) if parts.size() == 2 else Vector2.INF


func _same_sources(prior: Dictionary) -> bool:
	for id: String in ["boy", "marcus"]:
		var a: Dictionary = prior.get(id, {})
		var b: Dictionary = evidence.source.get(id, {})
		if a.is_empty() or b.is_empty():
			return false
		for key: String in ["model", "sha256", "rest_sha256", "shared_accad_sha256"]:
			if str(a.get(key, "")) != str(b.get(key, "")):
				return false
		# JSON round-trips numbers as floats. Compare canonical integer counts.
		if int(a.get("joints", 0)) != int(b.get("joints", 0)) or _axis(a.get("sampled_sole_vertices", [])) != _axis(b.get("sampled_sole_vertices", [])):
			return false
	return true


func _drift_p95(trace: Array, id: String) -> Variant:
	var values: Array[float] = []
	for entry: Dictionary in trace:
		for foot: Dictionary in entry[id].feet.values():
			if foot.has("stance_drift_m"):
				values.append(float(foot.stance_drift_m))
	if values.is_empty():
		return null
	values.sort()
	return values[int(floor(0.95 * float(values.size() - 1)))]


func _finish() -> void:
	evidence["failures"] = failures
	evidence["framebuffer_size"] = [root.size.x, root.size.y]
	if not frames_dir.is_empty():
		evidence["native_excerpts"] = {"plan": frame_plan, "frames": frame_manifest}
		_check(not frame_manifest.is_empty(), "No native framebuffer excerpts were captured")
		if frame_plan == "turn":
			_check(frame_manifest.any(func(frame: Dictionary) -> bool: return bool(frame.shoes_in_frame)), "At least one turn framebuffer contains both projected shoes")
	var report := FileAccess.open(output, FileAccess.WRITE)
	if report == null:
		failures.append("Could not write receipt")
	else:
		report.store_string(JSON.stringify(evidence, "  ") + "\n")
		report.close()
	print("VALDORA_GAIT_RESULT variant=", variant, " failed=", failures.size(), " report=", output)
	quit(0 if failures.is_empty() else 1)


func _vec(point: Vector3) -> Array[float]:
	return [point.x, point.y, point.z]
