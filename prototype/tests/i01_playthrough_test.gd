extends SceneTree
## Scripted I-01 playthrough with the real game loop (fixed 60 Hz): films run
## on Main's own clock at accelerated test speed, the boy walks by the regular move_axis input through
## the house door to the well and back, and every action uses the regular
## interact/dialogue controls. It reports simulated seconds per phase. This is
## a reproducible engine measurement of one scripted route, not a human
## playtest: reading pauses, exploration and decision time are not included.
## Manual run (the full simulation can take several minutes):
## godot --headless --path prototype --fixed-fps 60 --script res://tests/i01_playthrough_test.gd

const Entry = preload("res://main.tscn")
const Childhood = preload("res://scripts/story/village_childhood.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")
const I01Film = preload("res://scripts/story/i01_film.gd")
const MissionCinematics = preload("res://scripts/story/mission_cinematics.gd")
const Life = preload("res://scripts/story/village_life.gd")
const Person = preload("res://scripts/visuals/village_person.gd")
const STEP := 1.0 / 60.0
const FILM_TEST_SPEED := 8.0
const WATER_CAPTURE_STEP := 5
var game
var checks := 0
var failures: Array[String] = []
var phases: Array[Dictionary] = []
var walked := 0.0
var capture_dir := ""
var continue_to_marcus := false
var hurry_with_basket := false
var observations: Array[Dictionary] = []
var asset_hashes := {}
var water_ticks := 0
var water_frames := 0
var capture_started_ms := 0


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("The playthrough requires isolated settings and saves.")
		quit(2)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--bis-marcus":
			continue_to_marcus = true
		elif arg == "--hastiger-korb":
			continue_to_marcus = true
			hurry_with_basket = true
		elif arg.begins_with("--capture-dir=") and DisplayServer.get_name() != "headless":
			capture_dir = arg.trim_prefix("--capture-dir=")
			DirAccess.make_dir_recursive_absolute(capture_dir)
			RenderingServer.render_loop_enabled = false
	capture_started_ms = Time.get_ticks_msec()
	_capture_progress("initialized")
	_run.call_deferred()


func check(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failures.append(message)
		printerr("I01_PLAYTHROUGH_FAIL: " + message)
	return value


func _capture_progress(label: String) -> void:
	if not capture_dir.is_empty():
		print("I01_CAPTURE_PROGRESS %s elapsed_ms=%d water_tick=%d water_frames=%d" % [
			label, Time.get_ticks_msec() - capture_started_ms, water_ticks, water_frames])


func _capture(label: String) -> void:
	if capture_dir.is_empty():
		return
	# Keep QA movement at 60 Hz without drawing every intermediate frame.
	_capture_progress("still_wait " + label)
	RenderingServer.render_loop_enabled = true
	await process_frame
	_capture_progress("still_draw " + label)
	RenderingServer.force_draw()
	_capture_progress("still_readback " + label)
	var image := root.get_texture().get_image()
	_capture_progress("still_encode " + label)
	check(image != null and not image.is_empty() and image.save_png(capture_dir.path_join(label + ".png")) == OK, "Engine-Aufnahme: " + label)
	RenderingServer.render_loop_enabled = false
	_capture_progress("still_done " + label)


func _phase(name: String, seconds: float, kind: String) -> void:
	var phase := _state_observation()
	phase.merge({"phase":name, "seconds":snappedf(seconds, 0.01), "kind":kind})
	phases.append(phase)
	_capture_progress("phase %s screen=%s stage=%s" % [name, phase.screen, phase.stage])


func _state_observation() -> Dictionary:
	var opening: bool = game.screen == "opening"
	var beat: Dictionary = game.opening_sequence.beats[game.opening_index] if opening else {}
	var at: Vector3 = game.world.get_player_position()
	return {"screen":game.screen, "sequence_id":str(game.opening_sequence.get("id", "")) if opening else "",
		"beat_id":str(beat.get("id", "")), "stage":Childhood.view(game.model.data).stage,
		"water":str(game.model.data.village.childhood.screenplay.i01_water), "player_position":[at.x, at.y, at.z]}


func _actor_observation(id: String) -> Dictionary:
	var figure: Node3D = game.world.get_cinematic_figure(id)
	if not is_instance_valid(figure):
		return {"present":false}
	var path: String = figure.active_model_path
	if not asset_hashes.has(path):
		asset_hashes[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	var body: Node3D = figure.body
	var rig: Skeleton3D = figure._motion.skeleton
	var meshes := 0
	var skinned := 0
	if is_instance_valid(body):
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh != null and mesh.is_visible_in_tree():
				meshes += 1
				if mesh.skin != null:
					skinned += 1
	return {"present":true, "visible":figure.is_visible_in_tree(), "model_path":path,
		"raw_sha256":str(asset_hashes[path]), "body_scene_path":body.scene_file_path if is_instance_valid(body) else "",
		"detail":figure.detail, "visible_meshes":meshes, "visible_skinned_meshes":skinned,
		"bones":rig.get_bone_count() if is_instance_valid(rig) else 0}


func _observe_runtime(label: String, require_family := false, require_marcus := false) -> void:
	var observed := _state_observation()
	observed["label"] = label
	observed["actors"] = {}
	for id: String in ["player", "julia", "silvanus", "marcus", "aurelia"]:
		observed.actors[id] = _actor_observation(id)
	observations.append(observed)
	if require_family:
		for id: String in ["player", "julia", "silvanus"]:
			var actor: Dictionary = observed.actors[id]
			# Only the owner's approved Meshy originals may play the parents;
			# the former frontier bodies are not accepted in their place.
			# Since 05.12.2026 the Meshy village boy plays the childhood; without
			# his private files the wool-tunic boy stands in (youth_outfit.gd).
			var player_prefix := "res://assets/meshy/characters/story_player_youth_" if Person.youth_outfit_installed("meshy") else "res://assets/characters/hero_meshy_italia_civil_"
			var prefix := player_prefix if id == "player" else "res://assets/meshy/characters/story_" + id + "_"
			var path := str(actor.get("model_path", ""))
			var original_family := path.begins_with(prefix)
			check(actor.get("present",false) and original_family and str(actor.get("body_scene_path", "")) == path
				and str(actor.get("raw_sha256","")).length() == 64 and int(actor.get("bones",0)) > 0
				and int(actor.get("visible_skinned_meshes",0)) > 0,
				label + ": original imported figure and live skinned rig for " + id)
	if require_marcus:
		# The village friend is his own figure (story_marcus); the arena Marcus
		# never stands in for him (Heinz, 03.12.2026).
		var actor: Dictionary = observed.actors.marcus
		var marcus_path := str(actor.get("model_path",""))
		check(actor.get("present",false) and marcus_path.begins_with("res://assets/meshy/characters/story_marcus_")
			and not Person.MarcusModel.owns(marcus_path)
			and str(actor.get("body_scene_path", "")) == str(actor.get("model_path", ""))
			and str(actor.get("raw_sha256","")).length() == 64 and int(actor.get("bones",0)) > 0
			and int(actor.get("visible_skinned_meshes",0)) > 0,
			label + ": actual imported Marcus identity and live skinned rig")


## Plays the current film on Main's clock until a choice or the handoff.
func _watch(name: String, limit := 240.0) -> void:
	var elapsed := 0.0
	Engine.time_scale = FILM_TEST_SPEED
	while game.screen == "opening" and elapsed < limit:
		var beat: Dictionary = game.opening_sequence.beats[game.opening_index]
		if game._film_choice_open(beat) or bool(beat.get("final", false)):
			break
		await process_frame
		elapsed += STEP * FILM_TEST_SPEED
	Engine.time_scale = 1.0
	_phase(name, elapsed, "film")


func _choose(action_id: String) -> void:
	var button: Button = game.opening_overlay.find_child("OpeningChoice_" + action_id, true, false)
	check(button != null, "Film choice available: " + action_id)
	if button != null:
		button.pressed.emit()
	for i in 4:
		await process_frame


func _confirm_handoff() -> void:
	var source: String = str(game.opening_sequence.get("id", ""))
	check(game.screen == "opening" and bool(game.opening_sequence.beats[game.opening_index].get("final",false)), "The actual final beat is reached before handoff: " + source)
	_observe_runtime("before_handoff_" + source)
	game.opening_overlay._request_advance()
	for i in 6:
		await process_frame
	var i01_handoff: bool = source in [I01Film.VID_A, I01Film.VID_B, MissionCinematics.PREFIX + "father_morning"]
	if i01_handoff:
		check(game.screen == "playing", "The real I-01 final beat returns gameplay: " + source)
	_observe_runtime("after_handoff_" + source, i01_handoff)


## Walks through waypoints with the regular camera-relative movement input.
## When the body stops against furniture, a wall edge or a person, it steers
## around like a player would (alternating 70° sidesteps), within a time cap.
func _walk(name: String, waypoints: Array, limit := 90.0) -> void:
	var elapsed := 0.0
	var player: CharacterBody3D = game.world.get_node("Player")
	var detours := 0
	for target: Vector2 in waypoints:
		var last := Vector2(player.global_position.x, player.global_position.z)
		var stuck := 0.0
		var sidestep := 0.0
		var side := 1.0
		while elapsed < limit:
			var at := Vector2(player.global_position.x, player.global_position.z)
			var to := target - at
			if to.length() < 0.35:
				break
			var world_dir := Vector3(to.x, 0.0, to.y).normalized()
			if sidestep > 0.0:
				world_dir = world_dir.rotated(Vector3.UP, side * deg_to_rad(70.0))
				sidestep -= STEP
			var axis := world_dir.rotated(Vector3.UP, -float(game.world.get("_camera_yaw")))
			game.ui.action_requested.emit("move_axis", {"x":axis.x, "y":axis.z})
			await physics_frame
			elapsed += STEP
			var now := Vector2(player.global_position.x, player.global_position.z)
			walked += now.distance_to(last)
			stuck = stuck + STEP if now.distance_to(last) < 0.003 else 0.0
			last = now
			if stuck > 0.4 and sidestep <= 0.0:
				detours += 1
				sidestep = 0.7
				side = -side
				stuck = 0.0
		if elapsed >= limit:
			check(false, "%s: did not reach %s within %.0f s (at %s)" % [name, target, limit, Vector2(player.global_position.x, player.global_position.z)])
			break
	game.ui.action_requested.emit("move_axis", {"x":0.0, "y":0.0})
	for i in 30:
		await physics_frame
	elapsed += 30 * STEP
	_phase(name, elapsed, "walk")
	phases[phases.size() - 1]["detours"] = detours


func _interact(label: String) -> void:
	game.ui.action_requested.emit("interact", {})
	for i in 6:
		await process_frame
	_phase(label, 6 * STEP, "action")


func _capture_water_frame() -> void:
	if capture_dir.is_empty():
		return
	# Rasterize this existing gameplay tick; no extra process/physics step
	# or second water timeline is introduced for a frame.
	var report_tick := water_ticks % 60 == 0
	if report_tick:
		_capture_progress("water_draw")
	RenderingServer.render_loop_enabled = true
	RenderingServer.force_draw()
	if report_tick:
		_capture_progress("water_readback")
	var image := root.get_texture().get_image()
	if report_tick:
		_capture_progress("water_encode")
	var destination := capture_dir.path_join("water/frame-%05d.png" % water_frames)
	if check(image != null and not image.is_empty() and image.save_png(destination) == OK, "Real water frame at gameplay tick %d" % water_ticks):
		water_frames += 1
	RenderingServer.render_loop_enabled = false
	if report_tick:
		_capture_progress("water_done")


func _perform_well_interaction() -> bool:
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir.path_join("water"))
	game.ui.action_requested.emit("interact", {})
	_phase("Wasser schöpfen", 0.0, "action")
	var props = game.world.i01_props
	if not check(props.jug_animating() and game.model.data.village.childhood.screenplay.i01_water == "empty_jug",
		"The real interaction starts with an empty jug and an active well presentation"):
		return false
	while props.jug_animating() and water_ticks < 2100:
		if water_ticks % WATER_CAPTURE_STEP == 0:
			_capture_water_frame()
		await process_frame
		water_ticks += 1
	var completed: bool = not props.jug_animating() and str(props.get_meta("well_approach_failure", "")).is_empty()
	check(completed, "Die vollständige Brunneninteraktion erreicht alle Bedienplätze innerhalb des Bewegungsbudgets")
	var booked: bool = game.model.data.village.childhood.screenplay.i01_water == "jug" and game.model.data.village.childhood.screenplay.i01_events.count("I-01.water.well") == 1
	check(booked, "Only actual completion grants the full jug and exactly one well-water event")
	_phase("Brunnen bedienen und Krug aufnehmen", float(water_ticks) * STEP, "interaction")
	_observe_runtime("well_action_finished", true)
	return completed and booked


func _dialogue_choice(caption: String) -> void:
	for i in 4:
		await process_frame
	var button := _find_button(game.ui, caption)
	check(button != null, "Dialogue choice visible: " + caption)
	if button != null:
		button.pressed.emit()
	for i in 6:
		await process_frame


func _run() -> void:
	_capture_progress("start_main_scene")
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1280, 720)
	game = Entry.instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	if not is_instance_valid(game.get("ui")):
		check(false, "Das Hauptmenü wurde nicht initialisiert: Hauptszene und Ressourcenimport prüfen.")
		_capture_progress("main_scene_unavailable")
		quit(1)
		return
	game.ui._finish_intro()
	var new_life := _find_button(game.ui, "Neues Leben")
	if not check(new_life != null, "Neues Leben ist im Hauptmenü erreichbar"):
		quit(1)
		return
	_capture_progress("request_new_life")
	new_life.pressed.emit()
	for i in 4:
		await process_frame
	if not check(game.screen == "opening" and game.opening_sequence.get("id", "") == "i00_aquileia",
		"I-00 öffnet mit echtem Filmablauf (screen=%s)" % game.screen):
		if game.screen == "cast_notice":
			printerr("I01_PLAYTHROUGH_BLOCKED: " + game._start_cast_problem())
		# A blocked start never initialized model.data.village.childhood.
		# The full result receipt belongs only to a started route.
		_capture_progress("campaign_start_unavailable")
		print("I01_PLAYTHROUGH_FAILED checks=%d failures=%d" % [checks, failures.size()])
		quit(1)
		return
	await _capture("01-prolog")
	await _watch("I-00 Prolog")
	await _confirm_handoff()
	# VID-A v4 hands over by itself; the morning choice is made by walking
	# (Julia, cup shelf or door), not by a film button.
	await _watch("VID-A bis zur Übergabe")
	check(game.screen == "playing", "VID-A returns control at the bed without a film choice")
	_observe_runtime("after_handoff_" + I01Film.VID_A, true)
	check(Childhood.view(game.model.data).stage == "i01_choice", "The morning choice waits in play")
	await _capture("02-morgenwahl")
	check(int(game.model.data.player.age) == 12 and int(game.model.data.resources.denarii) == 0, "Regulärer Start als Zwölfjähriger ohne eigenes Geld")
	await _capture("03-familienhaus")
	# Measured level route: the door ramp leads out toward the provision store,
	# so the way to the well goes around its south side (probe of real colliders).
	var door_in := Vector2(-13.0, 12.2)
	var door_out := Vector2(-13.0, 15.7)
	var store_corner := Vector2(-13.0, 17.4)
	var store_east := Vector2(-8.1, 17.4)
	var to_well := [door_in, door_out, store_corner, store_east, Vector2(-8.1, 7.6)]
	var from_well := [store_east, store_corner, door_out, door_in, I01.POINTS.player_table]
	await _walk("Bett -> Regal", [Vector2(-12.6, 11.55), Vector2(-14.5, 11.7)])
	await _interact("Zum Becherbrett: helfen")
	check(Childhood.view(game.model.data).stage == "i01_take_cups", "Going to the cup shelf chooses to help")
	await _interact("Becher nehmen")
	await _walk("Regal -> Tisch", [I01.POINTS.player_table])
	for i in 3:
		await _interact("Becher abstellen")
	check(game.model.data.village.childhood.screenplay.i01_table_by == "player", "Three cups set on the table by walking and interacting")
	await _walk("Tisch -> Krug", [Vector2(-12.0, 11.55), I01.POINTS.home_jug])
	await _interact("Den leeren Familienkrug aufnehmen")
	check(game.model.data.village.childhood.screenplay.i01_water == "empty_jug", "Empty jug is actually collected before leaving")
	await _walk("Krug -> Brunnen", to_well)
	await _capture("04-brunnen")
	if not await _perform_well_interaction():
		await _finish()
		return
	await _capture("04b-gefuellter-krug")
	await _walk("Brunnen -> Tisch", from_well)
	await _interact("Becher füllen")
	check(game.screen == "opening" and game.opening_sequence.id == "i01_vid_b", "Breakfast opens VID-B")
	await _watch("VID-B bis zur Themenwahl")
	await _capture("05-tischgespraech")
	await _choose("i01_topic_workshop")
	await _watch("VID-B Antwort und Übergabe")
	await _confirm_handoff()
	# Julia clears the table: her errand and the jug are both at the table.
	# Silvanus leaves for his door work on his own; Julia is addressed across
	# the table once he has passed (otherwise he is the nearest person).
	var waited := 0.0
	while waited < 10.0:
		var father_body: Vector3 = game.world.village_life_world.actor_position("silvanus")
		var me: Vector3 = game.world.get_player_position()
		if Vector2(father_body.x - me.x, father_body.z - me.z).length() > 3.4:
			break
		await physics_frame
		waited += STEP
	_phase("Silvanus geht hinaus (warten)", waited, "walk")
	await _interact("Julia ansprechen")
	await _dialogue_choice("Mit Mutter den Morgen besprechen")
	game._resume()
	for i in 6:
		await process_frame
	await _interact("Krug nehmen")
	# Silvanus walks from the table to his door work on his own; follow the
	# body the world actually shows instead of a stored point.
	await _walk("Tisch -> Silvanus", [door_in, door_out])
	for attempt in 3:
		var body: Vector3 = game.world.village_life_world.actor_position("silvanus")
		var here: Vector3 = game.world.get_player_position()
		if Vector2(body.x - here.x, body.z - here.z).length() < 1.6:
			break
		var approach := Vector2(body.x, body.z) + (Vector2(here.x, here.z) - Vector2(body.x, body.z)).normalized() * 1.1
		await _walk("Silvanus folgen", [approach], 30.0)
	await _interact("Silvanus ansprechen")
	await _dialogue_choice("Vater den Krug bringen")
	for tick in 430:
		if game.screen == "opening":
			break
		await process_frame
	check(game.screen == "opening", "Erst nach dem Handkontakt mit Silvanus beginnt VID-C")
	await _watch("VID-C Übergang zu I-02")
	await _confirm_handoff()
	check(Childhood.view(game.model.data).stage == "i02_basket", "I-01 is complete and I-02 begins")
	await _reload_at_basket()
	if continue_to_marcus and failures.is_empty():
		await _walk_to_marcus()
	if continue_to_marcus:
		check(game.screen == "opening" and game.opening_sequence.get("id", "") == "i03_vid_a", "The requested complete route really reaches Marcus")
	await _finish()


func _finish() -> void:
	_capture_progress("finish")
	var output: FileAccess
	if not capture_dir.is_empty():
		output = FileAccess.open(capture_dir.path_join("i01-playthrough-result.json"), FileAccess.WRITE)
		check(output != null, "The graphical run can write its native result receipt")
	var totals := {"film":0.0, "walk":0.0, "action":0.0, "interaction":0.0}
	for phase: Dictionary in phases:
		totals[phase.kind] += float(phase.seconds)
	var report := {"route":"help path, workshop topic, scripted waypoints", "phases":phases,
		"totals_seconds":totals, "walked_metres":snappedf(walked, 0.1),
		"excluded":"reading pauses beyond authored beat durations, decision time, exploration, dialogue reading",
		"events":game.model.data.village.childhood.screenplay.i01_events, "observations":observations,
		"final":_state_observation(), "requested_marcus":continue_to_marcus,
		"checks":checks, "failures":failures, "water_capture":{"enabled":not capture_dir.is_empty(),
			"display":DisplayServer.get_name(), "source_hz":60, "every_ticks":WATER_CAPTURE_STEP,
			"fps":60.0 / WATER_CAPTURE_STEP if water_frames > 0 else 0.0, "frames":water_frames,
			"gameplay_ticks":water_ticks, "seconds":float(water_ticks) * STEP,
			"pattern":"water/frame-%05d.png" if water_frames > 0 else ""}}
	if output != null:
		output.store_string(JSON.stringify(report, "\t") + "\n")
		if output.get_error() != OK:
			check(false, "The native result receipt must be written completely")
			report["checks"] = checks
		output.close()
	print("I01_PLAYTHROUGH_RESULT " + JSON.stringify(report))
	game.queue_free()
	for i in 3:
		await process_frame
	print(("I01_PLAYTHROUGH_PASS" if failures.is_empty() else "I01_PLAYTHROUGH_FAILED") + " checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _reload_at_basket(expected := "i02_basket") -> void:
	var before: Dictionary = game.model.data.duplicate(true)
	var before_position: Vector3 = game.world.get_player_position()
	game.ui.action_requested.emit("save", {})
	check(FileAccess.file_exists(game.SAVE_PATH), "Spielstand über Spiel-UI geschrieben")
	game.queue_free()
	for i in 4:
		await process_frame
	game = Entry.instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game.set_process(false)
	game.ui._finish_intro()
	var resume := _find_button(game.ui, "Fortsetzen")
	if not check(resume != null and not resume.disabled, "Fortsetzen ist nach neuem Aufbau der Hauptszene aktiv"):
		return
	resume.pressed.emit()
	for i in 6:
		await process_frame
	var after: Dictionary = game.model.data
	check(Childhood.view(after).stage == expected and game.screen == "playing", "Fortsetzen erreicht denselben Auftrag")
	check(after.world_id == before.world_id, "Fortsetzen behält die Welt-ID")
	check(after.village.childhood.screenplay.i01_events == before.village.childhood.screenplay.i01_events, "I‑01-Erinnerungen überstehen Laden ohne Duplikate")
	check(game.world.get_player_position().distance_to(before_position) < 0.25, "Fortsetzen setzt die Figur am gespeicherten Ort ab")
	_observe_runtime("continued_at_basket", true)
	await _capture("06-auf-der-schwelle")


func _walk_to_marcus() -> void:
	game.set_process(true)
	var before_time := float(game.model.data.world_seconds)
	await _walk("Familienhaus → Aurelia", [Vector2(-16, 20.2), Vector2(6.7, 20.2), Vector2(7.8, 19.6)], 34.0)
	await _interact("Aurelia ansprechen")
	check(game.screen == "village_dialog" and game.village_npc == "aurelia", "Aurelia persönlich erreicht")
	var aurelia := _actor_observation("aurelia")
	check(aurelia.get("visible", false) and str(aurelia.get("model_path", "")).begins_with("res://assets/meshy/characters/story_aurelia_") and int(aurelia.get("visible_skinned_meshes", 0)) > 0, "Aurelia steht als eigene sichtbare, skinnierte Figur vor dem Jungen")
	var dialog: Dictionary = game._npc_dialog("aurelia")
	var choices: Array = dialog.choices.map(func(choice: Dictionary): return str(choice.payload.get("action_id", "")))
	check(choices == ["basket_check", "basket_rush"] and not str(dialog.text).contains("Vertrauen:"), "Aurelia spricht über Julias Korb und bietet die beiden Entscheidungen an")
	await _capture("06b-aurelia-und-korb")
	if hurry_with_basket:
		await _dialogue_choice("Ohne Prüfung abgeben")
		if game.screen == "village_dialog":
			await _dialogue_choice("Gespräch beenden")
		if game.screen == "opening":
			await _watch("Aurelias Antwort auf den falschen Korb")
			await _confirm_handoff()
		if not check(Childhood.view(game.model.data).stage == "i02_correct" and game.world.i02_props.basket_in_hand(), "Aurelia schickt den Jungen mit seinem Korb zu Julia"):
			return
		await _reload_at_basket("i02_correct")
		check(game.world.i02_props.basket_in_hand(), "Der falsche Korb bleibt nach erneutem Start in der Hand")
		game.set_process(true)
		var mother: Vector3 = game.world.village_life_world.actor_position("julia")
		var yard := Vector2(mother.x, mother.z)
		await _walk("Aurelia → Julia im Hof", [Vector2(6.7,20.2),Vector2(-13.0,20.2),Vector2(-13.0,17.4),yard + Vector2(0.9,0.65)], 40.0)
		await _interact("Julia wegen des falschen Korbs ansprechen")
		check(game.screen == "village_dialog" and game.village_npc == "julia", "Julia persönlich zum Korb erreicht")
		await _dialogue_choice("Fehler korrigieren")
	else:
		await _dialogue_choice("Korb gemeinsam prüfen")
	if game.screen == "village_dialog":
		await _dialogue_choice("Weiter")
	if game.screen == "opening":
		await _watch("Übergang zum Marktweg")
		await _confirm_handoff()
	if not check(Childhood.view(game.model.data).stage == "i03_marcus" and game.screen == "playing", "Geprüfter Korb eröffnet den Marktweg"):
		return
	if hurry_with_basket:
		await _walk("Hof → Marktweg", [Vector2(-13.0,17.4),Vector2(-8.1,17.4),Vector2(3.0,17.4)], 36.0)
	await _walk("Marktweg → Marcus", [Vector2(3, 10), Vector2(2, 4), Vector2(-2.0, 4)], 27.0)
	await _interact("Marcus begrüßen")
	check(game.screen == "opening" and game.opening_sequence.id == "i03_vid_a", "Persönlich bei Marcus, Film öffnet sich")
	check(float(game.model.data.world_seconds) > before_time + 10.0, "Weltzeit schreitet während der Erkundung voran")
	_observe_runtime("marcus_reached", true, true)
	await _capture("07-marcus")


func _find_button(node: Node, caption: String) -> Button:
	if node is Button and (node as Button).text.strip_edges().begins_with(caption) and (node as Button).is_visible_in_tree():
		return node
	for child: Node in node.get_children():
		var found := _find_button(child, caption)
		if found != null:
			return found
	return null
