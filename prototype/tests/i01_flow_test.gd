extends SceneTree
## I-01 through the production Main, UI, overlay, director and world.
## Travel between authored points uses explicit fixture placement (not a timed
## walk); every quest change goes through the real interaction/command path.
## Handbook mapping: T19 (film start -> choice -> exact handoff), T20 (skip at
## an open choice), T21 (Back/suspend/continue at the same beat, no duplicate
## events), I-01 "Film abgebrochen", "Save am Tisch" (world props), "NPC beim
## Brunnen abwesend" (hidden Marcus), child HUD per HB S. 13/44, VID-C.
## Optional: -- --capture-dir=<dir> saves engine frames (needs a display).
## --capture-on-demand rasterizes only at the same authored capture points;
## simulation and fixed-fps process steps remain unchanged. Continuous mode
## stays the default for visual playback and frame-pacing investigation.

const Entry = preload("res://main.tscn")
const Childhood = preload("res://scripts/story/village_childhood.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")
const I01Film = preload("res://scripts/story/i01_film.gd")
const I01Props = preload("res://scripts/world/village/i01_props.gd")
const VoiceLines = preload("res://scripts/audio/voice_lines.gd")
const Life = preload("res://scripts/story/village_life.gd")
const Checkpoint = preload("res://scripts/cinematic/opening_checkpoint.gd")
var game
var checks := 0
var failures: Array[String] = []
var capture_dir := ""
var handoff_fixture := ""
var capture_on_demand := false
var original_render_loop := true
var captures: Array = []
var timing := {}
var runtime_observations: Array[Dictionary] = []
## New Life did not reach the opening film; nothing after it is run.
var start_refused := false
var size := Vector2i(1280, 720)


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("I-01 flow requires isolated settings and saves.")
		quit(2)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--handoff-fixture="):
			handoff_fixture = arg.trim_prefix("--handoff-fixture=")
		elif arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg == "--capture-on-demand":
			capture_on_demand = true
		elif arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			size = Vector2i(int(parts[0]), int(parts[1]))
	if capture_on_demand and (capture_dir.is_empty() or DisplayServer.get_name() == "headless"):
		printerr("I01 capture-on-demand requires a real display and capture directory.")
		quit(2)
		return
	_run.call_deferred()


func check(value: bool, message: String) -> bool:
	checks += 1
	if not value:
		failures.append(message)
		printerr("I01_FLOW_FAIL: " + message)
	return value


func frames(count := 4) -> void:
	for i in count:
		await process_frame


func _childhood() -> Dictionary:
	return game.model.data.village.childhood


func _events() -> Array:
	return _childhood().screenplay.i01_events.duplicate()


func _beat() -> Dictionary:
	return game.opening_sequence.beats[game.opening_index] if game.screen == "opening" else {}


func _place(point: Vector2) -> void:
	game.world.get_node("Player").position = Vector3(point.x, 1.35, point.y)
	game.model.set_player_position(game.world.get_player_position())
	game.world.sync_state(game.model.data)


func _interact() -> void:
	game.ui.action_requested.emit("interact", {})
	await frames(3)


func _press_choice(action_id: String) -> bool:
	var button: Button = game.opening_overlay.find_child("OpeningChoice_" + action_id, true, false)
	if not check(button != null and button.is_visible_in_tree(), "Film choice button is visible: " + action_id):
		return false
	button.pressed.emit()
	await frames(4)
	return true


## Runs the film clock like Main._process would, until a choice or the end.
func _play_film(limit := 400.0) -> float:
	var played := 0.0
	while game.screen == "opening" and played < limit:
		var beat := _beat()
		if game._film_choice_open(beat) or bool(beat.get("final", false)):
			break
		game._opening_process(0.1)
		played += 0.1
	return played


## VID-A structure is read from the authored film, never from fixed indices.
func _vid_a_index(beat_id: String) -> int:
	var beats: Array = game.opening_sequence.beats
	for index in beats.size():
		if str(beats[index].get("id", "")) == beat_id:
			return index
	return -1


func _vid_a_authored_shots() -> Array[String]:
	var shots: Array[String] = []
	for beat: Dictionary in game.opening_sequence.beats:
		if bool(beat.get("await_choice", false)):
			break
		if not shots.has(str(beat.shot_id)):
			shots.append(str(beat.shot_id))
	return shots


## False when New Life did not open I-00. The run stops there and says what
## was on screen and why the cast gate refused, instead of reading film beats
## that do not exist.
func _start() -> bool:
	game._start_new_game()
	await frames()
	var sequence_id := str(game.opening_sequence.get("id", "")) if game.opening_sequence is Dictionary else ""
	if not check(game.screen == "opening" and sequence_id == "i00_aquileia", "New Life begins with I-00"):
		start_refused = true
		var reason := str(game._start_cast_problem())
		printerr("I01_FLOW_START_REFUSED screen=%s sequence=%s cast_gate=%s" % [game.screen, sequence_id if not sequence_id.is_empty() else "none", reason if not reason.is_empty() else "none"])
		return false
	game._opening_skip()
	game._opening_next()
	await frames(6)
	return check(game.screen == "opening" and game.opening_sequence.id == I01Film.VID_A and game.opening_index == 0, "I-00 chains into VID-A")


func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = size
	game = Entry.instantiate()
	root.add_child(game)
	await frames()
	game.set_process(false)
	game.set_physics_process(false)
	game.ui._touch_enabled = true
	game.ui._finish_intro()
	original_render_loop = RenderingServer.render_loop_enabled
	if capture_on_demand:
		RenderingServer.render_loop_enabled = false
	print("I01_PHASE voice_catalog")
	_check_i01_voice_catalog()
	print("I01_PHASE vid_a_normal")
	await _test_vid_a_normal()
	if start_refused:
		print("I01_FLOW_STOPPED New Life did not open I-00; the later phases need the opening film and are not run.")
	else:
		print("I01_PHASE hud_and_props")
	if not start_refused and await _test_hud_and_props():
		print("I01_PHASE vid_b_interrupted")
		await _test_vid_b_interrupted()
		print("I01_PHASE marcus_and_vid_c")
		await _test_marcus_and_vid_c()
		print("I01_PHASE vid_a_skip_and_resume")
		await _test_vid_a_skip_and_resume()
		print("I01_PHASE film_aborted_equivalence")
		await _test_film_aborted_equivalence()
	RenderingServer.render_loop_enabled = original_render_loop
	print("I01_FLOW_RUNTIME " + JSON.stringify(runtime_observations))
	if not capture_dir.is_empty():
		var file := FileAccess.open(capture_dir.path_join("i01-flow-report.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"checks":checks, "failures":failures, "captures":captures, "timing_film_seconds":timing, "runtime":runtime_observations, "start_refused":start_refused,
			"size":[size.x, size.y], "renderer":RenderingServer.get_current_rendering_method(),
			"capture_mode":"on_demand" if capture_on_demand else "continuous",
			"note":"Engine frames from the production Main; travel between authored points is fixture placement, not a timed walk."}, "\t"))
		file.close()
	game.queue_free()
	await frames()
	print(("I01_FLOW_PASS" if failures.is_empty() else "I01_FLOW_FAILED") + " checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _prop_at_hand(prop: Node3D, hand: String, offset: Vector3) -> bool:
	var rig: Skeleton3D = game.world._figure._motion.skeleton
	if not is_instance_valid(prop) or not prop.visible or not is_instance_valid(rig):
		return false
	var bone := rig.find_bone(hand)
	if bone < 0:
		return false
	var reference := rig.get_bone_global_rest(bone).basis.inverse() * offset
	var expected := rig.to_global(rig.get_bone_global_pose(bone) * reference)
	return prop.global_position.distance_to(expected) < 0.002


## A carried cup stands upright on the stack axis through the live right
## hand's grip centre for the cup's diameter (derived from the rig).
func _cup_in_grip(cup: Node3D, props, owner: String) -> bool:
	var actor = game.world._figure
	if not is_instance_valid(cup) or not cup.visible or not actor.hand_joints():
		return false
	var rig: Skeleton3D = actor._motion.skeleton
	var basis := rig.global_basis.orthonormalized()
	var level: float = -props.HAND_CUP_GRIP_HEIGHT - props.HAND_CUP_NEST * float(props.HAND_CUP_STACK.player - props.HAND_CUP_STACK[owner])
	var bowl := Vector3(.033 * props.CUP_SCALE.x if owner == "player" else 0.0, 0.0, 0.0)
	var expected: Vector3 = actor.hand_crook("R", props.HAND_CUP_SPAN) + basis * (Vector3.UP * level - bowl)
	return cup.global_position.distance_to(expected) < 0.002 and cup.global_basis.y.normalized().dot(Vector3.UP) > .985


## Palm outside the cups, cups apart: no right-hand joint lies inside any
## carried cup's wall, and every nested cup's base sits in the cup below it,
## centred on its rim and clear of its wall.
func _check_cup_stack(props) -> void:
	var actor = game.world._figure
	var rig: Skeleton3D = actor._motion.skeleton
	var order: Array[String] = []
	for owner: String in ["julia", "silvanus", "player"]:
		if props.cup_location(owner) == "hand":
			order.append(owner)
	var inside: Array[String] = []
	for owner: String in order:
		var cup: Node3D = props.cup_node(owner)
		var rim: Vector3 = props._cup_mouth_local(owner) * Vector3(1, 0, 1)
		for bone in rig.get_bone_count():
			var name := rig.get_bone_name(bone)
			if not name.begins_with("RightHand") and name != "Hand_R":
				continue
			var at: Vector3 = cup.global_transform.affine_inverse() * rig.to_global(rig.get_bone_global_pose(bone).origin) - rim
			# Outer wall of the scaled cup at this height (6.8 cm base, 9.5 cm
			# rim), less 5 mm for the joint's own flesh.
			var wall := lerpf(.0338, .0473, clampf(at.y / .088, 0.0, 1.0)) - .005
			if at.y > 0.0 and at.y < .088 and Vector2(at.x, at.z).length() < wall:
				inside.append("%s in %s" % [name, owner])
	check(order.size() == 3 and inside.is_empty(), "No right-hand joint is inside a carried cup %s" % [inside])
	for index in range(1, order.size()):
		var below: Node3D = props.cup_node(order[index - 1])
		var above: Node3D = props.cup_node(order[index])
		var axis_below: Vector3 = props._cup_mouth_local(order[index - 1]) * Vector3(1, 0, 1)
		var base: Vector3 = below.global_transform.affine_inverse() * (above.global_transform * (props._cup_mouth_local(order[index]) * Vector3(1, 0, 1))) - axis_below
		check(base.y >= .045 and Vector2(base.x, base.z).length() < .004,
			"%s nests in %s with its base %.3f m up, centred" % [order[index], order[index - 1], base.y])


## The visible grip is the measured GLB handle, not the jug's mesh origin.
## Derive the expected palm target from the live skeleton independently of
## the jug transform. This tests the contact anchor, not individual fingers.
## Measured on the pose that is drawn: after the skeleton's update, when the
## hand modifiers of a Meshy figure (hand_care.gd) have run and the props
## have followed the hand (i01_props.gd _move_held_props on skeleton_updated).
func _check_jug_grip(jug: Node3D, label: String) -> void:
	var rig: Skeleton3D = game.world._figure._motion.skeleton
	if not check(is_instance_valid(jug) and jug.is_visible_in_tree() and is_instance_valid(rig), label + ": visible pitcher and actual rig"):
		return
	print("I01_JUG_GRIP_BETWEEN_FRAMES ", label, " error_m=", _jug_grip_error(jug, rig))
	await rig.skeleton_updated
	if not check(is_instance_valid(jug) and jug.is_visible_in_tree() and is_instance_valid(rig), label + ": visible pitcher and actual rig when drawn"):
		return
	var hand := rig.find_bone("Hand_L")
	if not check(hand >= 0, label + ": actual left wrist exists"):
		return
	var wrist := rig.to_global(rig.get_bone_global_pose(hand).origin)
	var expected_basis := rig.global_basis.orthonormalized()
	if rig.get_bone_global_rest(hand).origin.x < 0.0:
		expected_basis *= Basis(Vector3.UP, PI)
	var palm := wrist + expected_basis * Vector3(0, 0, 0.035)
	# A hand with finger joints holds the handle in the crook of its closed
	# fingers; only a jointless hand keeps the former point before the wrist.
	var figure = game.world._figure
	if figure._hands.jointed():
		palm = figure.hand_crook("L")
	var error_m := jug.to_global(Vector3(0.168, 0.28, 0)).distance_to(palm)
	print("I01_JUG_GRIP_DRAWN ", label, " error_m=", error_m)
	check(error_m < 0.002, label + ": measured GLB handle within 2 mm of the hand's grip point (" + str(error_m) + ")")
	check(jug.global_basis.y.normalized().dot(Vector3.UP) > 0.98, label + ": pitcher stays upright during carry")


func _jug_grip_error(jug: Node3D, rig: Skeleton3D) -> float:
	var hand := rig.find_bone("Hand_L")
	if hand < 0:
		return INF
	var wrist := rig.to_global(rig.get_bone_global_pose(hand).origin)
	var expected_basis := rig.global_basis.orthonormalized()
	if rig.get_bone_global_rest(hand).origin.x < 0.0:
		expected_basis *= Basis(Vector3.UP, PI)
	var palm := wrist + expected_basis * Vector3(0, 0, 0.035)
	# A hand with finger joints holds the handle in the crook of its closed
	# fingers; only a jointless hand keeps the former point before the wrist.
	var figure = game.world._figure
	if figure._hands.jointed():
		palm = figure.hand_crook("L")
	return jug.to_global(Vector3(0.168, 0.28, 0)).distance_to(palm)


## Cover every authored branch, not just the one dialogue path the player
## selects during the integration playthrough.
func _check_i01_voice_catalog() -> void:
	var mission: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(I01.SOURCE))
	for id: String in mission.slice.lines:
		var authored: Dictionary = mission.slice.lines[id]
		_check_exact_voice(str(authored.text), str(authored.speaker_id), id)
	for step: Dictionary in mission.steps:
		if not str(step.get("text", "")).is_empty():
			_check_exact_voice(str(step.text), str(step.npc), str(step.id))
		if not str(step.get("result", "")).is_empty():
			_check_exact_voice(str(step.result), "narrator", str(step.id) + ".result")


func _check_exact_voice(text: String, speaker: String, id: String) -> void:
	var line := VoiceLines.find(text)
	if not check(not line.is_empty() and str(line.get("text", "")) == text and str(line.get("speaker_id", "")) == VoiceLines.speaker_id(speaker), "Exact authored I-01 recording and speaker: " + id):
		return
	var audio := VoiceLines.stream_for(line)
	var track := VoiceLines.viseme_track(line)
	check(audio != null and audio.get_length() > 0.0, "Imported I-01 audio stream is playable: " + id)
	check(str(track.get("line_id", "")) == str(line.line_id) and str(track.get("text_key", "")) == VoiceLines.text_key(text) and not track.get("segments", []).is_empty(), "Aligned I-01 mouth track belongs to this recording: " + id)


func _test_vid_a_normal() -> void:
	# T19 for VID-A v4 (docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md):
	# silent opening, eight authored beats with cues, no film choice, automatic
	# handoff by 40 s, then the choice is made by walking.
	if not await _start():
		return
	var marker: MeshInstance3D = game.world.get_node_or_null("Player/PlayerOverviewMarker")
	check(marker != null and not marker.is_visible_in_tree(), "The overview marker cannot appear beneath the player in the breakfast cinematic")
	var opening_beat := _beat()
	check(bool(opening_beat.get("silent", false)) and str(opening_beat.shot_id) == "i01_room_door" and str(opening_beat.line_id).is_empty() and float(opening_beat.duration) >= 4.0 and float(opening_beat.duration) <= 7.0 and not game.opening_voice.is_active(), "VID-A E1: silent wide shot of the open door, 4–7 s, before the first line")
	var ids: Array = game.opening_sequence.beats.map(func(b): return str(b.id))
	check(ids == ["i01_a_room", "i01_a_wake", "i01_a_joke", "i01_a_wait", "i01_a_clink", "i01_a_hush", "i01_a_call", "i01_a_bed", "objective_handoff"], "VID-A v4 order is read from the authored beats: " + str(ids))
	check(int(game.opening_sequence.version) == 4 and bool(game.opening_sequence.auto_handoff) and game.opening_sequence.beats.all(func(b): return not bool(b.get("await_choice", false))), "VID-A v4 has no film choice and hands over by itself")
	check(game.opening_sequence.beats.all(func(b): return bool(b.get("final", false)) or (str(b.get("chapter", "")).is_empty() and str(b.get("location", "")).is_empty())), "No chapter or place line inside the film")
	var film_beats: Array = game.opening_sequence.beats.duplicate(true)
	var silvanus: Node3D = game.world.get_cinematic_figure("silvanus")
	var door: Vector2 = I01.POINTS.silvanus_door
	check(is_instance_valid(silvanus) and Vector2(silvanus.global_position.x, silvanus.global_position.z).distance_to(door) < 0.35, "Silvanus works at the door during VID-A, not at the table")
	var before := JSON.stringify(game.model.data)
	var shots: Array[String] = []
	var played := 0.0
	var joke_voice := false
	var joke_hammer := ""
	var call_voice := false
	var longest_silent := 0.0
	var film_seconds := 0.0
	var beat_seen := -1
	var room: Node = game.world.room_sound
	room.history.clear()
	var loop_starts_in_film := int(room.loop_starts)
	check(bool(room.snapshot().loops_running), "Eaves and hearth run during VID-A")
	while game.screen == "opening" and played < 120.0:
		var beat := _beat()
		if bool(beat.get("final", false)):
			break
		if str(beat.get("id", "")) == "i01_a_joke" and not joke_voice:
			joke_voice = game.opening_voice.is_active() and str(game.opening_voice.current.get("line_id", "")) == "I01_A_JOKE"
			joke_hammer = str(room.hammer_mode)
		if str(beat.get("id", "")) == "i01_a_call" and not call_voice:
			call_voice = game.opening_voice.is_active() and str(game.opening_voice.current.get("line_id", "")) == "I01_A_MARCUS_CALL"
		if bool(beat.get("silent", false)):
			longest_silent = maxf(longest_silent, float(beat.duration))
		if game.opening_index != beat_seen:
			# Authored film time: each beat's length on Main's clock.
			beat_seen = game.opening_index
			film_seconds += game._beat_seconds(beat)
		if not shots.has(str(game.opening_director.shot_id)):
			shots.append(str(game.opening_director.shot_id))
			await capture("vid-a-%d-%s" % [game.opening_index, beat.id])
		game._opening_process(0.1)
		played += 0.1
	timing["vid_a_to_handoff"] = snappedf(film_seconds, 0.01)
	check(game.screen == "playing" and film_seconds <= 40.0, "VID-A hands over to play by itself within 40 s of film time: %.2f s" % film_seconds)
	check(joke_voice and joke_hammer == "pause", "Silvanus' recorded joke plays while the hammer rests")
	check(call_voice, "Marcus' call from the well is his own recording")
	check(longest_silent <= 7.0, "No silent shot holds longer than 7 s")
	check(room.history.has("coin_cup") and room.history.has("hammer_hard") and room.history.has("splash") and room.hammer_mode == "slow", "The coin answers the hammer; after the call the hammer goes on slowly: " + str(room.history))
	check(shots.slice(0, 3) == ["i01_room_door", "i01_bed", "i01_door_ots"] and shots.has("i01_react_julia") and shots.has("i01_julia_door") and shots.has("i01_shelf_cups") and shots.has("i01_react_boy") and shots.has("i01_choice"), "VID-A shows door, boy, father, mother, cups and the boy's view in authored order: " + str(shots))
	var bed_line: Dictionary = film_beats[film_beats.find_custom(func(b): return str(b.id) == "i01_a_bed")]
	var joke_line: Dictionary = film_beats[film_beats.find_custom(func(b): return str(b.id) == "i01_a_joke")]
	var saved_motion: bool = game.ui._reduce_motion
	game.ui._reduce_motion = false
	check(str(game._beat_cut(bed_line, 0.1).shot_id) == "i01_bed" and str(game._beat_cut(bed_line, 0.6).shot_id) == "i01_react_boy" and str(game._beat_cut(bed_line, 0.9).shot_id) == "i01_choice", "VID-A question cuts to the boy and ends on the start view of play")
	check(str(game._beat_cut(joke_line, 0.5).shot_id) == "i01_door_ots" and str(game._beat_cut(joke_line, 0.8).shot_id) == "i01_react_julia", "VID-A joke cuts from the father at the door to Julia, who does not laugh")
	game.ui._reduce_motion = true
	check(str(game._beat_cut(bed_line, 0.6).shot_id) == "i01_bed" and str(game._beat_cut(joke_line, 0.8).shot_id) == "i01_door_ots", "Reduced motion keeps one authored shot per VID-A line")
	game.ui._reduce_motion = saved_motion
	check(JSON.stringify(game.model.data) == before, "Playing VID-A mutates nothing")
	await frames(6)
	check(game.screen == "playing" and game.world.get_node("WorldCamera").current and game.world.get("_active"), "T19: control returns with the ordinary camera, without a button")
	check(bool(room.snapshot().loops_running) and int(room.loop_starts) == loop_starts_in_film, "Film -> play hands the room over: eaves and hearth keep running, no stop/restart (starts %d -> %d)" % [loop_starts_in_film, room.loop_starts])
	var at: Vector3 = game.world.get_player_position()
	check(Vector2(at.x, at.z).distance_to(I01.POINTS.home_bed) < 0.3, "Control starts at the boy's actual bed")
	await capture("vid-a-handoff")
	# The choice is made by walking: nothing happens at the bed.
	check(Childhood.view(game.model.data).stage == "i01_choice" and _events().is_empty(), "After the film the morning is still open")
	var offers: Array = Childhood.interactables(game.model.data).map(func(item): return str(item.action_id))
	check(offers.has("i01_talk") and offers.has("i01_help") and offers.has("i01_yard"), "Julia, the shelf and the door offer the three ways: " + str(offers))
	_place(I01.POINTS.home_shelf)
	await _interact()
	check(_events() == ["I-01.choice.help"] and _childhood().screenplay.i01_path == "help", "Walking to the shelf commits help as exactly one event")
	check(game.opening_voice.is_active() and str(game.opening_voice.current.get("line_id", "")) == "I01_A_REACT_HELP", "Julia answers in the room with her recorded reaction")
	check(game.screen == "playing" and Childhood.view(game.model.data).stage == "i01_take_cups", "Help leads to the shelf objective without a film")


func _test_hud_and_props() -> bool:
	game.ui.show_game(game._ui_state())
	await frames(4)
	var objective: Array = game.ui._objective(game._ui_state())
	check(not str(objective[0]).contains("I-01") and str(objective[0]).contains("Familienhaus"), "HUD objective shows occasion and place, not the mission ID: " + str(objective[0]))
	for action in ["attack", "guard", "dodge", "techniques"]:
		check(_action_button(action) == null, "No combat control on the child's I-01 HUD: " + action)
	check(_action_button("interact") != null and _action_button("pace") != null, "Interaction and walking pace remain on the HUD")
	check(not str(game.ui._hud_labels.squad.text).contains("Truppe") and not str(game.ui._hud_labels.squad.text).contains("Moral"), "No troop or morale for the child")
	for metric in ["wood", "grain", "denarii"]:
		check(not game.ui._hud_labels[metric].visible, "Village stock does not occupy the first-mission HUD: " + metric)
	var compass: Control = game.ui._screen.find_child("VillageCompass", true, false)
	game.ui.update_navigation(game.world.navigation_view())
	check(compass != null and not compass.visible, "Inside the family home with an in-house goal the compass steps aside")
	game.ui.update_navigation({"player":Vector2(-7.0, 7.0), "target":I01.POINTS.home_shelf, "has_target":true, "heading":0.0})
	check(compass.visible, "The objective map returns as soon as the boy is outside")
	await capture("hud-i01-start")
	game.ui._show_journal()
	await frames(3)
	var journal_text := _all_text(game.ui._screen)
	check(not journal_text.contains("Truppe") and journal_text.contains("Familie") and journal_text.contains("Du trägst"), "Journal shows family and carried things instead of troop/morale")
	game._resume()
	await frames(3)
	# WP2: real props follow the saved state.
	var props = game.world.i01_props
	for owner in I01.CUPS:
		check(props.cup_location(owner) == "shelf", "Cup starts on the real shelf: " + owner)
	_place(I01.POINTS.home_shelf + Vector2(0.75, -0.1))
	await _interact()
	check(I01.cups(game.model.data).values() == ["hand", "hand", "hand"], "Interaction at the shelf takes the three cups")
	for owner in I01.CUPS:
		check(props.cup_location(owner) == "hand", "Cup follows the boy's hand: " + owner)
	var carried_cup: Node3D = props.cup_node("silvanus")
	var actor = game.world._figure
	var previous_body: Node3D = actor.body
	actor._reload((actor.detail + 1) % 4)
	await frames(3)
	check(not is_instance_valid(previous_body), "The carried-cup test really replaced the character body")
	check(is_instance_valid(carried_cup) and props.cup_node("silvanus") == carried_cup
		and carried_cup.get_parent() == props and props.cup_location("silvanus") == "hand",
		"Carried cup survives model replacement as the same visible node")
	check(_cup_in_grip(carried_cup, props, "silvanus"),
		"The same cup follows the new model's right-hand grip within 2 mm, upright")
	_check_cup_stack(props)
	await capture("cups-in-hand")
	check(game.ui._hud_labels.compact_life.text.contains("Drei Becher"), "Carried cups appear contextually on the objective card")
	_place(I01.POINTS.player_table)
	await _interact()
	check(I01.cups(game.model.data).julia == "table" and props.cup_location("julia") == "table", "First cup stands at Julia's place")
	# Save am Tisch: one cup on the table, two in hand, through Main.
	var events := _events()
	check(game._save(false).ok, "Save at the table through Main")
	check(bool(game.world.room_sound.snapshot().loops_running), "The I-01 room sounds in play before the menu")
	game._show_menu()
	check(not bool(game.world.room_sound.snapshot().loops_running), "The menu really silences eaves and hearth")
	game._continue_game()
	await frames(6)
	check(game.screen == "playing" and I01.cups(game.model.data) == {"julia":"table", "silvanus":"hand", "player":"hand"} and _events() == events, "Continue restores cups in hand and on the table without new events")
	check(game.world.i01_props.cup_location("julia") == "table" and game.world.i01_props.cup_location("silvanus") == "hand", "World props match the restored state")
	_place(I01.POINTS.player_table)
	await _interact()
	await _interact()
	check(_childhood().screenplay.i01_table_by == "player", "All three cups set by the player")
	await capture("table-set")
	_place(I01.POINTS.home_jug)
	await _interact()
	await _check_bench_pickup(props)
	check(_childhood().screenplay.i01_water == "empty_jug" and props.jug_in_hand() and not props.full_jug_carried(), "Real pickup gives the empty jug")
	await frames(40)
	await _check_jug_grip(props.jug_node(), "Empty family pitcher")
	await capture("empty-jug")
	if not await _test_well_transaction_guards(props):
		# Preserve the actual failed state in the report; a broken water
		# transaction cannot provide the breakfast required by later phases.
		return false
	_place(I01.POINTS.well + Vector2(1.5, 0.3))
	await _interact()
	check(_childhood().screenplay.i01_water == "empty_jug" and not _events().has("I-01.water.well"), "Starting the real well action does not book water before completion")
	check(props.jug_animating(), "Well action starts a visible pickup, not just a fixed hand prop")
	var carried_jug: Node3D = props.jug_node()
	actor._reload((actor.detail + 1) % 4)
	# The fixed fixture positions the capsule above the floor. Inspect the
	# next stable hand pose after it lands and the replacement enters the rig.
	check(await _wait_water_phase(props,"raise_bucket"), "Physical approach reaches the windlass lift")
	check(props.get_meta("well_visual_bound",false), "Real imported bucket and rope are bound")
	await capture("well-rope-lift")
	check(await _wait_water_phase(props,"pour_into_jug"), "The actual bucket transfer reaches pouring")
	await capture("well-bucket-pour")
	check(await _wait_water_phase(props,""),"Well lift and filling have completed")
	check(str(props.get_meta("well_approach_failure","" )).is_empty(), "The water action completed without a blocked approach")
	check(_childhood().screenplay.i01_water == "jug" and _events().count("I-01.water.well") == 1, "Only the completed well action books one water success")
	if props.has_signal("jug_action_finished"):
		props.emit_signal("jug_action_finished", "i01_well", true)
	check(_events().count("I-01.water.well") == 1 and not props.jug_animating(), "A repeated completion cannot book or restart the well action")
	_observe_water_state("well_completed")
	check(is_instance_valid(carried_jug) and props.jug_node() == carried_jug
		and carried_jug.get_parent() == props and props.full_jug_carried(),
		"The filled jug survives a second model replacement and remains in two-hand carry")
	await _check_jug_grip(carried_jug, "Full family pitcher after model replacement")
	var vid_b_room: Node = game.world.room_sound
	var vid_b_running := bool(vid_b_room.snapshot().loops_running)
	var vid_b_starts := int(vid_b_room.loop_starts)
	_place(I01.POINTS.player_table)
	await _interact()
	check(_childhood().screenplay.i01_water == "poured" and game.screen == "opening" and game.opening_sequence.id == I01Film.VID_B, "Return with water directly opens the continuation film")
	check(vid_b_running and bool(vid_b_room.snapshot().loops_running) and int(vid_b_room.loop_starts) == vid_b_starts, "Play -> VID-B hands the room to the film: eaves and hearth keep running, no stop/restart (starts %d -> %d)" % [vid_b_starts, vid_b_room.loop_starts])
	check(not props.jug_in_hand() and props.jug_animating(),"Film owns the actual sequential pour")
	_sample_pour_ticks(props, 1.55)
	check(props._water.julia.visible and not props._water.silvanus.visible and not props._water.player.visible,"Only first cup is filling")
	check(props._water_motion.stream.any(func(item: MeshInstance3D)->bool: return item.visible),"The water stream is actual visible geometry")
	var first_focus: Vector3 = props.cinematic_pour_focus()
	check(first_focus.is_finite(), "First pour has a live world-space camera focus")
	_check_live_pour_focus(props, "julia")
	_check_pour_grip(props, "julia")
	_check_player_bare("Film first pour")
	await capture("film-first-cup-pour")
	_sample_pour_ticks(props, 1.75)
	check(props._water.julia.visible and props._water.silvanus.visible and not props._water.player.visible,"Second cup starts after first, not before")
	_check_live_pour_focus(props, "silvanus")
	_check_pour_grip(props, "silvanus")
	check(props.cinematic_pour_focus().distance_to(first_focus) > 0.2, "Insert follows the physical receiver instead of a fixed tabletop point")
	await capture("film-second-cup-pour")
	_sample_pour_ticks(props, 1.75)
	check(props._water.player.visible,"Third cup is now filling")
	_check_live_pour_focus(props, "player")
	_check_pour_grip(props, "player")
	await capture("film-third-cup-pour")
	_sample_pour_ticks(props, 1.60)
	check(not props.jug_animating() and carried_jug.global_position.distance_to(props.world_point(props.JUG_TABLE)) < .025,"The same jug settles at the real table")
	check(not props.cinematic_pour_focus().is_finite(), "Finished pour releases the dynamic camera focus")
	for owner: String in I01.CUPS:
		check(props._water[owner].visible,"Filled water remains visible in "+owner)
	return true


func _observe_water_state(label: String) -> void:
	var props = game.world.i01_props
	runtime_observations.append({"label":label, "screen":game.screen,
		"sequence_id":str(game.opening_sequence.get("id", "")) if game.screen == "opening" else "",
		"stage":Childhood.view(game.model.data).stage, "water":str(_childhood().screenplay.i01_water),
		"events":_events(), "animating":props.jug_animating(), "action_clock":props._jug_clock,
		"approach_failure":str(props.get_meta("well_approach_failure", ""))})


func _test_well_transaction_guards(props: Node3D) -> bool:
	var failures_before := failures.size()
	var events_before := _events()
	_place(I01.POINTS.well + Vector2(1.5, 0.3))
	await _interact()
	check(props.jug_animating(), "The transaction guard runs during an actual well presentation")
	check(_childhood().screenplay.i01_water == "empty_jug" and _events() == events_before, "Pending well action leaves mission water and events unchanged")
	_observe_water_state("well_started_pending")
	var second: Dictionary = game._command("village_childhood_action", {"action_id":"i01_well"})
	var breakfast: Dictionary = game._command("village_childhood_action", {"action_id":"i01_meal"})
	check(not second.ok and not breakfast.ok and _events() == events_before, "A second well command or breakfast cannot overtake the unfinished action")
	var clock: float = props._jug_clock
	game._pause()
	await frames(30)
	check(game.screen == "paused" and is_equal_approx(props._jug_clock, clock) and props.jug_animating(), "Pause holds the same pending water action without advancing its clock")
	var paused: Dictionary = game._command("village_childhood_action", {"action_id":"i01_well"})
	check(not paused.ok and _childhood().screenplay.i01_water == "empty_jug", "Paused commands cannot book pending water")
	game._resume()
	await frames(2)
	check(props.jug_animating() and _events() == events_before, "Resume preserves the pending action without a success event")
	props.cancel_water_presentation()
	check(not props.water_interaction_active() and _childhood().screenplay.i01_water == "empty_jug" and _events() == events_before, "Production cancellation releases control and leaves the jug empty")
	if props.has_signal("jug_action_finished"):
		props.emit_signal("jug_action_finished", "i01_well", true)
	check(_childhood().screenplay.i01_water == "empty_jug" and _events() == events_before, "A stale completion after cancellation cannot book water")
	_observe_water_state("well_cancelled")
	# A new interaction starts afresh. Saving during it records the existing
	# domain state; Continue cancels the unsaved presentation through setup.
	await _interact()
	check(props.jug_animating(), "The empty jug can retry the real interaction after cancellation")
	check(game._save(false).ok, "The pending well action can be saved through Main")
	game._show_menu()
	game._continue_game()
	await frames(6)
	check(game.screen == "playing" and not props.jug_animating() and _childhood().screenplay.i01_water == "empty_jug" and _events() == events_before, "Continue restores an empty jug and cancels pending choreography without water success")
	if props.has_signal("jug_action_finished"):
		props.emit_signal("jug_action_finished", "i01_well", true)
	check(_childhood().screenplay.i01_water == "empty_jug" and _events() == events_before, "An obsolete completion after Continue cannot alter the restored mission")
	_observe_water_state("well_continue_pending_save")
	return failures.size() == failures_before


func _wait_water_phase(props: Node3D, phase: String) -> bool:
	# Follow the production state instead of the old hardcoded 6.6 s movie.
	# The budget includes real collision-driven movement between stations.
	for frame in 2100:
		if not props.jug_animating():
			return phase.is_empty()
		if not phase.is_empty() and str(props.get_meta("well_phase","")) == phase:
			return true
		await frames(1)
	return false


func _sample_pour_ticks(props, seconds: float) -> void:
	var figure: Node3D = game.world.get_cinematic_figure("player")
	var rig: Skeleton3D = figure._motion.skeleton
	var right := rig.find_bone("Hand_R")
	var jug: Node3D = props.jug_node()
	var last := figure.global_position
	var furthest_step := 0.0
	var grip_errors := Vector2.ZERO
	var flowing := 0
	var transit := Vector2.ZERO
	var withdrawal := 0.0
	var remaining := seconds
	while remaining > .00001:
		var step := minf(1.0/60.0,remaining)
		game._opening_process(step)
		furthest_step = maxf(furthest_step,last.distance_to(figure.global_position))
		last = figure.global_position
		var bearing := rig.to_global(rig.get_bone_global_pose(right)*figure._hands.contact_centre("R",1.0))
		var hand := Vector2(figure.hand_crook("L").distance_to(jug.to_global(props.JUG_GRIP)),
			bearing.distance_to(jug.to_global(props.JUG_SUPPORT)))
		if game.opening_elapsed < props.POUR_DURATION-.36:
			transit = transit.max(hand)
		elif game.opening_elapsed >= props.POUR_DURATION-.035 and game.opening_elapsed < props.POUR_DURATION:
			withdrawal = minf(hand.x,hand.y)
		if props._water_motion.stream.any(func(item: MeshInstance3D)->bool: return item.visible):
			grip_errors = grip_errors.max(hand)
			flowing += 1
		remaining -= step
	print("I01_POUR_TICKS root_step_mm=%.2f flowing_ticks=%d flow_hand_mm=%s transit_hand_mm=%s withdrawal_mm=%.1f" % [
		furthest_step*1000.0,flowing,grip_errors*1000.0,transit*1000.0,withdrawal*1000.0])
	check(transit.x < .002 and transit.y < .002,"Both hands keep the full jug through the approach, between cups and during setdown")
	if not props.jug_animating():
		check(withdrawal > .07,"Both open hands visibly leave the resting jug after setdown")
	check(furthest_step < .026,"The original player capsule advances by less than 2.6 cm per 60 Hz frame")
	check(grip_errors.x < .002 and grip_errors.y < .002,"Both real hand anchors stay on the original pitcher throughout the stream")


## During the film's pour the jug must hang in the closed left hand of the
## pourer exactly as in the carry: the same measured handle point, 2 mm.
## A jug that tilts on its own with the hand somewhere else is no pour.
func _check_pour_grip(props, owner: String) -> void:
	var jug: Node3D = props.jug_node()
	var figure = game.world._figure
	var rig: Skeleton3D = figure._motion.skeleton
	if not check(is_instance_valid(jug) and is_instance_valid(rig), "Pour into %s: pitcher and pourer's rig exist" % owner):
		return
	var hand := rig.find_bone("Hand_L")
	var wrist := rig.to_global(rig.get_bone_global_pose(hand).origin)
	var palm: Vector3 = figure.hand_crook("L") if figure._hands.jointed() else wrist
	var handle := jug.to_global(Vector3(0.168, 0.28, 0))
	var error_m := handle.distance_to(palm)
	print("I01_POUR_GRIP owner=%s error_m=%.4f pourer=%s handle=%s palm=%s" % [owner, error_m, figure.global_position, handle, palm])
	check(error_m < 0.002, "Pour into %s: the handle lies in the pourer's closed hand (%.4f m)" % [owner, error_m])
	var clearance := jug.to_global(props.JUG_POUR_LIP)-props._cup_mouth(owner) as Vector3
	print("I01_POUR_LIP owner=%s clearance_mm=%.2f lateral_mm=%.2f" % [owner,clearance.y*1000.0,clearance.slide(Vector3.UP).length()*1000.0])
	check(clearance.y > .012 and clearance.y <= .03 and clearance.slide(Vector3.UP).length() < .003,
		"The real tipped rim clears the actual cup by at most 3 cm: "+owner)


func _check_live_pour_focus(props, owner: String) -> void:
	var cup: Node3D = props.cup_node(owner)
	# The authored GLB mouth, carried through the cup mesh's own (scaled) pose.
	var cup_mesh: MeshInstance3D
	for mesh: MeshInstance3D in cup.find_children("*", "MeshInstance3D", true, false):
		if mesh.name != "Water" and mesh.mesh != null:
			cup_mesh = mesh
			break
	var mouth_owner: Node3D = cup_mesh if cup_mesh != null else cup
	var expected := mouth_owner.to_global(Vector3(.033 if owner == "player" else 0.0, .147, 0)).lerp(
		props.jug_node().to_global(props.JUG_POUR_LIP), 0.5)
	var focus: Vector3 = props.cinematic_pour_focus()
	check(focus.is_equal_approx(expected), "Camera focus matches real water endpoints: " + owner)
	var camera: Camera3D = game.opening_director.camera
	var direction := (focus - camera.global_position).normalized()
	check((-camera.global_basis.z).normalized().dot(direction) > 0.98, "Camera looks at the live pour: " + owner)


## D-052 film dialogue: several shot sizes, reaction shots inside a line,
## silent pauses, the interior light rig and stable voice ids. Runs on the
## first beat of VID-B and restores the film clock afterwards.
func _check_vid_b_direction() -> void:
	var beats: Array = game.opening_sequence.beats
	var shots := {}
	var pauses := 0
	var reactions := 0
	for beat: Dictionary in beats:
		shots[str(beat.shot_id)] = true
		for cut: Dictionary in beat.get("cuts", []):
			shots[str(cut.shot_id)] = true
			if str(cut.shot_id).begins_with("i01_react"):
				reactions += 1
		if bool(beat.get("silent", false)):
			pauses += 1
			check(str(beat.text).is_empty() and str(beat.line_id).is_empty() and float(beat.duration) >= 2.0 and float(beat.duration) <= 4.0, "A pause carries no line and lasts 2–4 s: " + str(beat.id))
		elif not bool(beat.get("await_choice", false)) and not bool(beat.get("final", false)):
			check(not str(beat.get("line_id", "")).is_empty() and not str(beat.get("speaker_id", "")).is_empty(), "Spoken beat keeps line_id and speaker_id: " + str(beat.id))
	for wanted: String in ["i01_table_wide", "i01_two_shot", "i01_close_speaker", "i01_cups_insert", "i01_react_boy", "i01_react_julia", "i01_topic_choice"]:
		check(shots.has(wanted), "VID-B uses shot size " + wanted)
	check(pauses >= 3 and reactions >= 2, "VID-B has dramatic pauses (%d) and reaction cuts (%d)" % [pauses, reactions])
	var ids: Array = beats.map(func(b): return str(b.get("line_id", "")))
	check(ids.has("I01_B_TABLE") and ids.has("I01_B_SEXTUS"), "Line ids of the table talk are unchanged for the voice session")
	var director: Node3D = game.opening_director
	# Distinct compositions: every shot size has its own lens and distance.
	var table: Vector3 = game.world.to_global(preload("res://scripts/world/village/i01_props.gd").anchor("i01_table"))
	var fovs := {}
	for shot: String in ["i01_table_wide", "i01_two_shot", "i01_close_speaker", "i01_cups_insert", "i01_react_boy"]:
		director.mission_actor_id = "silvanus"
		var frame: Dictionary = director.sample(shot, 0.5)
		fovs[shot] = float(frame.fov)
		check((frame.position as Vector3).distance_to(table) < 6.0, "Shot stays inside the family home: " + shot)
	check(fovs.i01_table_wide > fovs.i01_two_shot and fovs.i01_two_shot > fovs.i01_close_speaker and fovs.i01_close_speaker > fovs.i01_cups_insert, "Lenses narrow from wide to insert: " + str(fovs))
	# A reaction cut inside Silvanus' line keeps the line and changes the frame.
	var telling: Dictionary = beats[ids.find("I01_B_SEXTUS")]
	check(str(game._beat_cut(telling, 0.1).shot_id) == "i01_close_speaker" and str(game._beat_cut(telling, 0.55).shot_id) == "i01_react_boy" and str(game._beat_cut(telling, 0.9).shot_id) == "i01_close_speaker", "The boy's reaction is cut into Silvanus' line")
	var cut: Dictionary = game._beat_cut(telling, 0.58)
	check(float(cut.local) > 0.0 and float(cut.local) < 1.0 and is_equal_approx(float(cut.span), 0.24), "The reaction cut has its own clock inside the line")
	# Light: window key with shadow, warm hearth, weak camera fill, darker ambient.
	var rig := director.get_node_or_null("I01FilmLights") as Node3D
	if check(rig != null and rig.visible, "Interior film light rig is active at the table"):
		var key := rig.get_node("WindowKey") as SpotLight3D
		var hearth := rig.get_node("HearthWarm") as OmniLight3D
		var fill := rig.get_node("CameraFill") as OmniLight3D
		check(key.shadow_enabled and key.light_energy > hearth.light_energy and hearth.light_energy > fill.light_energy and fill.light_energy > 0.0, "Key, warm second source and fill keep a clear ratio")
		check(hearth.light_color.r > hearth.light_color.b * 2.0 and key.light_color.b > hearth.light_color.b, "Hearth is warm, window light is daylight")
		check(game.world.find_children("*", "WorldEnvironment", true, false)[0].environment.ambient_light_energy < float(director._lighting.ambient_energy) * 0.6, "Ambient fill is lowered for the interior scene")
	# Restore the running beat exactly.
	director.mission_actor_id = str(_beat().get("actor_id", ""))
	director.sample(str(_beat().shot_id), 0.0)
	# Drive the actual production Main through one continuous spoken beat,
	# including both reaction cuts. Restore the original beat afterwards.
	var original_index: int = game.opening_index
	game.opening_index = ids.find("I01_B_SEXTUS")
	game._opening_present()
	var father: Node3D = game.world.get_cinematic_figure("silvanus")
	var total: float = maxf(float(_beat().duration), game.opening_voice_duration)
	var current_face: Node = game.opening_voice.face
	var line_id := str(game.opening_voice.current.get("line_id",""))
	game._opening_process(total * 0.45)
	var before_cut: float = game.opening_elapsed
	var first_phase: float = father.get("phase")
	game._opening_process(total * 0.02)
	check(director.shot_id == "i01_react_boy" and director._speaker == father, "Production reaction cut retains the original speaking figure")
	# Meshy's own talk clip at its recorded speed (1.0x), on the absolute beat
	# clock: no 1.7 s window that compressed the gesture (device test 05.12.).
	check(is_equal_approx(float(father.get("phase")), father.dialogue_phase("talk", float(game.opening_elapsed))) and is_equal_approx(first_phase, father.dialogue_phase("talk", before_cut)), "Body animation phase follows absolute beat seconds on both sides of the cut")
	check(game.opening_voice.face == current_face and str(game.opening_voice.current.get("line_id","")) == line_id, "Camera cut does not rebind the voice or viseme track")
	game._opening_process(total * 0.25)
	check(director.shot_id == "i01_close_speaker" and director._speaker == father and is_equal_approx(float(father.get("phase")), father.dialogue_phase("talk", float(game.opening_elapsed))), "Returning to the speaker retains continuous beat timing")
	game.opening_index = original_index
	game._opening_present()


## Film shots show the Player node's figure and nothing else of it: no ground
## ring, marker or helper mesh hangs visibly under the Player.
func _check_player_bare(label: String) -> void:
	var player: Node3D = game.world.get_node("Player")
	var figure: Node = game.world._figure
	var extra: Array[String] = []
	for item: Node in player.find_children("*", "GeometryInstance3D", true, false):
		var geometry := item as GeometryInstance3D
		if geometry.is_visible_in_tree() and not (figure != null and (geometry == figure or figure.is_ancestor_of(geometry))):
			extra.append(str(player.get_path_to(geometry)))
	check(extra.is_empty(), "%s: no visible mesh under the Player besides the figure %s" % [label, extra])


func _test_vid_b_interrupted() -> void:
	# T20 at VID-B: skip lands on the topic choice without choosing.
	var before := JSON.stringify(game.model.data.village.childhood)
	_check_player_bare("VID-B table shot")
	await capture("vid-b-0-table")
	_check_vid_b_direction()
	var choice_index: int = game.opening_sequence.beats.map(func(b): return str(b.id)).find("i01_b_choice")
	game.opening_overlay._request_skip()
	await frames(3)
	check(str(_beat().get("id", "")) == "i01_b_choice" and game._film_choice_open(_beat()), "T20: skip stops at the open table-talk choice")
	check(JSON.stringify(game.model.data.village.childhood) == before, "T20: skip makes no choice")
	# The choice can remain open. On the original actor rigs, keep the
	# father's eyes clear of the lower card; the near head of the boy must
	# stay behind the choice camera instead of filling the foreground.
	var director: Node3D = game.opening_director
	var father: Node3D = game.world.get_cinematic_figure("silvanus")
	var boy: Node3D = game.world.get_cinematic_figure("player")
	if check(is_instance_valid(father) and is_instance_valid(boy), "Topic shot uses its two staged actors"):
		for fraction: float in [0.0, 0.5, 1.0]:
			director.sample("i01_topic_choice", fraction)
			var lens: Camera3D = director.camera
			var eyes: Vector3 = father.gaze_anchor()
			var on_screen := lens.unproject_position(eyes) / Vector2(root.size)
			check(lens.is_position_in_frustum(eyes) and Rect2(.20, .12, .60, .53).has_point(on_screen),
				"Topic shot retains Silvanus above the choices at %.1f" % fraction)
			var boy_eyes: Vector3 = boy.gaze_anchor()
			check(lens.to_local(boy_eyes).z > .10,
				"Topic shot leaves the near head behind the camera plane at %.1f" % fraction)
		director.sample("i01_topic_choice", 0.0)
	await capture("vid-b-choice")
	# T21: Android Back pauses; suspension checkpoints; Continue resumes here.
	root.go_back_requested.emit()
	check(game.opening_paused, "T21: Back pauses the film at the choice")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var checkpoint: Dictionary = Checkpoint.read(str(game.model.data.world_id))
	check(checkpoint.get("sequence_id", "") == I01Film.VID_B and int(checkpoint.get("index", -1)) == choice_index, "T21: suspend checkpoints the choice beat")
	game._show_menu()
	game._continue_game()
	await frames(6)
	check(game.screen == "opening" and game.opening_sequence.id == I01Film.VID_B and game.opening_index == choice_index and JSON.stringify(game.model.data.village.childhood) == before, "T21: Continue returns to the same beat without duplicate events")
	var labels: Array = game.opening_sequence.beats[choice_index].choices.map(func(c): return c.label)
	check(labels == ["Nach der Werkstatt fragen", "Nach der Feldarbeit fragen"], "No contact topic without an actual encounter: " + str(labels))
	await _press_choice("i01_topic_workshop")
	check(_childhood().screenplay.i01 == "complete" and _events().count("I-01.topic.workshop") == 1, "Topic committed once")
	check(str(_beat().get("id", "")) == "i01_b_reply" and str(_beat().text).contains("Angeln"), "Silvanus answers the chosen topic")
	await capture("vid-b-reply")
	_play_film()
	# Seamless return: the last shot ends on the play camera with the film
	# light faded out; afterwards light and ambient are exactly as before.
	check(bool(_beat().get("final", false)) and game.opening_director.camera.global_transform.is_equal_approx(game.world.get_node("WorldCamera").global_transform)
		and is_equal_approx(game.opening_director.camera.fov, game.world.get_node("WorldCamera").fov), "VID-B ends exactly on the play camera")
	var ambient_before := float(game.opening_director._lighting.get("ambient_energy", -1.0))
	var film_rig := game.opening_director.get_node_or_null("I01FilmLights") as Node3D
	check(film_rig == null or not film_rig.visible, "Film light is off when the play camera takes over")
	game.opening_overlay._request_advance()
	await frames(6)
	check(is_equal_approx(game.world.find_children("*", "WorldEnvironment", true, false)[0].environment.ambient_light_energy, ambient_before), "Ambient light is restored after the film")
	check(game.screen == "playing" and Childhood.view(game.model.data).stage == "mother_morning", "After VID-B the established family step follows")
	check(game.world.i01_props.cup_location("player") == "table", "Visible cup stays at its place after the film")


func _wait_father_contact() -> void:
	for tick in 430:
		if game.screen == "opening":
			return
		await frames(1)
	check(false, "Vaterübergabe erreicht vor dem Film beide Hände; Phase " + game.world.i01_props.handoff.phase)


func _test_marcus_and_vid_c() -> void:
	# Marcus before I-03: greeting only, no hut dialogue, no companion decision.
	var marcus: Vector3 = game.world._companion.global_position
	_place(Vector2(marcus.x + 1.0, marcus.z))
	game._show_companion()
	await frames(3)
	var text := _all_text(game.ui._screen)
	check(game.screen == "dialog" and text.contains("Marcus") and not text.contains("Holz") and not game.model.data.companion.met, "Marcus greets before I-03 without the old hut dialogue or a companion flag")
	game._resume()
	await frames(2)
	# VID-C at the I-01/I-02 border.
	var mother: Vector2 = Life.actor_position(game.model.data, "julia")
	_place(mother + Vector2(0.6, 0.6))
	check(game._command("village_childhood_action", {"action_id":"mother_morning"}).ok, "Julia's errand after breakfast")
	_place(I01.POINTS.player_table)
	check(game._command("village_childhood_action", {"action_id":"fill_water"}).ok, "Jug taken from the breakfast table")
	var props = game.world.i01_props
	var jug: Node3D = props.jug_node()
	await frames(40)
	await _check_jug_grip(jug, "Later delivery to Silvanus")
	await capture("father-delivery-jug")
	var father: Vector2 = Life.actor_position(game.model.data, "silvanus")
	_place(father + Vector2(0.6, 0.6))
	if not handoff_fixture.is_empty():
		check(game.model.save_game(handoff_fixture).ok, "Reproducible pre-contact family save")
	var receiver: Node3D = game.world.village_life_world.actors.silvanus.get_node("Figure")
	var identity := jug.get_instance_id()
	var action := {"action_id":"father_morning"}
	var awaiting: Dictionary = game._command("village_childhood_action", action)
	check(awaiting.get("pending",false) and _childhood().carried.has("water_jug") and not _childhood().completed.has("father_morning"), "Sohn behält den Familienkrug bis beide Figuren greifen")
	check(not game._command("village_childhood_action",action).ok, "Kein zweiter paralleler Familienauftrag")
	game.world.set_active(false)
	check(not props.handoff.active() and props.jug_in_hand() and not _childhood().completed.has("father_morning"), "Pause vor Kontakt gibt den Krug dem Jungen zurück")
	game.world.set_active(true)
	check(game._command("village_childhood_action",action).get("pending",false), "Handlung kann nach Abbruch erneut beginnen")
	await _wait_father_contact()
	check(not _childhood().carried.has("water_jug") and _childhood().completed.count("father_morning") == 1, "Ein einziger fachlicher Besitzwechsel an Silvanus")
	check(props.handoff.receiver == receiver and receiver._motion.available and str(receiver.active_model_path) != "" and jug.get_instance_id() == identity, "Der Originalvater und der ursprüngliche Krug bleiben erhalten")
	check(maxf(props.handoff.contact.x,props.handoff.contact.y) <= props.handoff.CONTACT_M, "Beide ursprünglichen Handknochen erreichen die Keramik")
	print("I01_FATHER_CONTACT ",str(receiver.active_model_path)," ",props.handoff.contact," ",props.handoff.phase)
	check(game.screen == "opening" and str(game.opening_sequence.id) == "mission_transition_father_morning", "VID-C plays at the I-01/I-02 border")
	var ids: Array = game.opening_sequence.beats.map(func(b): return str(b.id))
	check(ids.has("i01_c_parents") and not ids.has("i01_c_marcus"), "VID-C has the parents' variant and no contact offer without a contact: " + str(ids))
	check(str(game.opening_sequence.beats[ids.find("i01_c_parents")].text).contains("Becher deckt"), "VID-C reminds of the actual help")
	await capture("vid-c")
	game._opening_skip()
	game._opening_next()
	await frames(4)
	check(game.screen == "playing", "VID-C hands back to play")
	await frames(40)
	check(not props.jug_in_hand() and jug.is_visible_in_tree() and props.handoff.phase in ["received","hold"], "Originalkrug bleibt nach VID-C sichtbar beim Vater")
	game.world.setup(game.model.data)
	check(props.handoff.phase == "hold" and not props.jug_in_hand() and jug.is_visible_in_tree() and _childhood().completed.count("father_morning") == 1, "Wiederaufbau nach Kontakt stellt die eindeutige Vaterhaltung her")
	# HUD after I-01: combat controls return in ordinary village life.
	game.ui.show_game(game._ui_state())
	await frames(3)
	check(_action_button("attack") != null, "After I-01 the existing practice controls are reachable again")


func _test_vid_a_skip_and_resume() -> void:
	# T20/T21 on VID-A in a fresh life; also absent Marcus and contact choice.
	if not await _start():
		return
	var before := JSON.stringify(_childhood().screenplay)
	# T21 inside the film: Continue resumes the same beat of the same version,
	# with the room sound of an unbroken viewing (cue end state).
	for i in 3:
		game._opening_next()
	await frames(2)
	var wait_index := _vid_a_index("i01_a_wait")
	check(game.opening_index == wait_index and game.world.room_sound.hammer_mode == "pause", "A jump into the waiting shot carries the paused hammer")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	game._show_menu()
	game._continue_game()
	await frames(6)
	check(game.screen == "opening" and game.opening_sequence.id == I01Film.VID_A and game.opening_index == wait_index and _childhood().screenplay.i01_events.is_empty(), "T21: Continue resumes VID-A at the same beat with an empty ledger")
	var stale := Checkpoint.write(str(game.model.data.world_id), I01Film.VID_A, wait_index, false, Checkpoint.PATH, 3)
	game._show_menu()
	game._continue_game()
	await frames(6)
	check(stale == OK and game.screen == "opening" and game.opening_index == 0, "A checkpoint of an older VID-A version restarts the film at its first shot")
	var skip_room: Node = game.world.room_sound
	var skip_running := bool(skip_room.snapshot().loops_running)
	var skip_starts := int(skip_room.loop_starts)
	game.opening_overlay._request_skip()
	await frames(3)
	check(game.screen == "playing", "T20: skipping VID-A hands over to play (screen=%s)" % game.screen)
	check(skip_running and bool(skip_room.snapshot().loops_running) and int(skip_room.loop_starts) == skip_starts, "Skip -> play hands the room over: eaves and hearth keep running, no stop/restart (starts %d -> %d)" % [skip_starts, skip_room.loop_starts])
	# Continue reloads the save through JSON (30 becomes 30.0): compare values, not text.
	var after := JSON.stringify(_childhood().screenplay)
	check(JSON.parse_string(after) == JSON.parse_string(before) and _childhood().screenplay.i01_path == "", "T20: skipping VID-A chooses nothing (before=%s after=%s)" % [before, after])
	check(game.world.room_sound.hammer_mode == "slow" and not game.world.room_sound.knife_active, "Skipping lands on the film's end state: slow hammer, knife at rest")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	game._show_menu()
	var load_room: Node = game.world.room_sound
	var menu_silent := not bool(load_room.snapshot().loops_running)
	var menu_starts := int(load_room.loop_starts)
	game._continue_game()
	await frames(6)
	check(menu_silent and bool(game.world.room_sound.snapshot().loops_running) and int(game.world.room_sound.loop_starts) == menu_starts + 1, "Load: the menu is silent, Continue into play starts eaves and hearth exactly once (starts %d -> %d)" % [menu_starts, game.world.room_sound.loop_starts])
	check(game.screen == "playing" and _childhood().screenplay.i01_events.is_empty() and Childhood.view(game.model.data).stage == "i01_choice", "Continue after the handoff resumes play with the open morning, never the film again")
	_place(I01.POINTS.home_door)
	await _interact()
	check(I01.cups(game.model.data).values() == ["table", "table", "table"] and _childhood().screenplay.i01_table_by == "julia", "Yard (walking to the door): Julia sets the table herself")
	check(game.screen == "playing", "Yard path stays in play")
	# NPC beim Brunnen abwesend: hidden Marcus offers no contact or substitute.
	game.world._companion.visible = false
	var marcus: Vector3 = game.world._companion.global_position
	_place(Vector2(marcus.x + 0.8, marcus.z))
	game._show_companion()
	await frames(2)
	check(game.screen == "playing" and _childhood().screenplay.i01_contacts.is_empty(), "Hidden Marcus: no dialogue, no contact, no substitute")
	game.world._companion.visible = true
	game._show_companion()
	await frames(3)
	var contact := _find_button(game.ui._screen, "Kurz zuhören")
	check(contact != null, "Present Marcus offers a concrete encounter during I-01")
	if contact != null:
		contact.pressed.emit()
		await frames(4)
	check(_childhood().screenplay.i01_contacts == ["marcus"] and not game.model.data.companion.met, "Encounter recorded as an event, not as a companion flag")
	await capture("yard-marcus")
	_place(I01.POINTS.player_table)
	await _interact()
	check(game.screen == "opening" and game.opening_sequence.id == I01Film.VID_B, "Breakfast happens without help")
	var julia_beats: Array = game.opening_sequence.beats.filter(func(b): return str(b.id) == "i01_b_julia")
	check(julia_beats.size() == 1 and str(julia_beats[0].text).contains("draußen"), "Julia reacts to the absence")
	game._opening_skip()
	await frames(2)
	var labels: Array = _beat().choices.map(func(c): return c.label)
	check(labels.has("Von Marcus erzählen"), "Table talk offers the actual encounter: " + str(labels))
	await _press_choice("i01_topic_contact")
	check(str(_beat().text).contains("Marcus"), "Julia answers about the actual encounter")
	game._opening_skip()
	game._opening_next()
	await frames(4)
	# Delayed hooks of the encounter: VID-C offer line and the I-03 memory.
	for step in ["mother_morning", "fill_water", "father_morning"]:
		var target: Vector2 = Childhood.view(game.model.data).point
		_place(target + Vector2(0.5, 0.5) if step != "fill_water" else I01.POINTS.player_table)
		check(game._command("village_childhood_action", {"action_id":step}).ok, "Family step after the yard morning: " + step)
		if step == "fill_water":
			await frames(32)
	await _wait_father_contact()
	var ids: Array = game.opening_sequence.beats.map(func(b): return str(b.id)) if game.screen == "opening" else []
	check(ids.has("i01_c_marcus") and ids.has("i01_c_parents"), "VID-C names the place Marcus mentioned, only after the real encounter: " + str(ids))
	check(ids.has("i01_c_parents") and str(game.opening_sequence.beats[ids.find("i01_c_parents")].text).begins_with("»Geh nur"), "VID-C bids a friendly farewell when the boy did not help")
	game._opening_skip()
	game._opening_next()
	await frames(4)
	var aurelia: Vector2 = Life.actor_position(game.model.data, "aurelia")
	_place(aurelia + Vector2(0.6, 0.0))
	if not Life.relationship(game.model.data, "aurelia").get("met", false):
		game.model.execute("village_talk", {"npc_id":"aurelia", "choice":"meet"})
	check(game._command("village_childhood_action", {"action_id":"basket_check"}).ok, "I-02 basket checked")
	await frames(3)
	if game.screen == "opening":
		game._opening_skip()
		game._opening_next()
		await frames(4)
	check(Childhood.view(game.model.data).stage == "i03_marcus", "I-03 follows")
	var at: Vector3 = game.world._companion.global_position
	_place(Vector2(at.x + 0.8, at.z))
	game._show_companion()
	await frames(3)
	# Reaching Marcus starts I-03 VID-A; the morning at the well is recalled
	# there because the encounter is in the I-01 ledger.
	var recalled: Array = game.opening_sequence.get("beats", []).filter(func(b): return str(b.get("line_id", "")) == "I03_A_HOOK_WELL") if game.screen == "opening" else []
	check(recalled.size() == 1 and str(recalled[0].text).contains("Heute Morgen am Brunnen"), "I-03 recalls the shared morning at the well (memory, not a loyalty value)")
	if game.screen == "opening":
		game._opening_skip()
		await _press_choice("i03_together")
		game._opening_skip()
		game._opening_next()
	await frames(4)
	check(game.screen == "playing" and Childhood.view(game.model.data).stage == "i03_coin", "The chosen route hands back to play on the way to the stall")


func _test_film_aborted_equivalence() -> void:
	# "Film abgebrochen": watching VID-B fully or skipping it leads to the same state.
	var results: Array[String] = []
	for watch in [true, false]:
		if not await _start():
			return
		game._opening_skip()
		await frames(4)
		_place(I01.POINTS.julia_table + Vector2(0.9, 0.3))
		await _interact()
		check(_childhood().screenplay.i01_path == "talk", "Walking up to Julia chooses to talk (watch=%s)" % watch)
		_place(I01.POINTS.player_table)
		await _interact()
		if not check(game.screen == "opening" and game.opening_sequence.id == I01Film.VID_B, "VID-B opens (watch=%s)" % watch):
			return
		if watch:
			timing["vid_b_to_choice"] = snappedf(_play_film(), 0.1)
		else:
			game._opening_skip()
			await frames(2)
		await _press_choice("i01_topic_fields")
		if watch:
			timing["vid_b_after_choice"] = snappedf(_play_film(), 0.1)
		else:
			game._opening_skip()
		game._opening_next()
		await frames(4)
		check(game.screen == "playing", "VID-B returns to play (watch=%s)" % watch)
		var child: Dictionary = game.model.data.village.childhood.duplicate(true)
		results.append(JSON.stringify([child.screenplay, child.relationships, child.completed, child.carried]))
	check(results.size() == 2 and results[0] == results[1], "Film abgebrochen: skipping VID-B gives exactly the watched result")
	check(game.model.data.village.childhood.relationships.julia.declined, "Talk path without water stores Julia's open request")


func _action_button(action: String) -> Button:
	for button: Button in game.ui._touch_actions:
		if is_instance_valid(button) and str(button.get_meta("touch_action", "")) == action and button.is_visible_in_tree():
			return button
	return null


func _find_button(node: Node, caption: String) -> Button:
	if node is Button and (node as Button).text.begins_with(caption) and (node as Button).is_visible_in_tree():
		return node
	for child: Node in node.get_children():
		var found := _find_button(child, caption)
		if found != null:
			return found
	return null


func _all_text(node: Node) -> String:
	var text := ""
	if node is Label:
		text += (node as Label).text + "\n"
	elif node is Button:
		text += (node as Button).text + "\n"
	for child: Node in node.get_children():
		text += _all_text(child)
	return text


## The bench pickup: the boy walks to his place, plays Meshy's checkout
## gesture, his left crook meets the handle's carry grip of the jug standing on
## its flat stone, and the jug stays on or above the stone and the bench while
## it is over them. The carry arm only follows the real jug.
func _check_bench_pickup(props) -> void:
	var actor = game.world._figure
	var jug: Node3D = props.jug_node()
	var floor_y: float = I01Props.world_point(Vector3.ZERO).y
	var bench_front: float = I01Props.world_point(Vector3(1.68, 0, 0)).x
	check(props.jug_animating() and not props.jug_in_hand(), "Pickup starts with the jug still at the bench, not in the hand")
	var stone := props.get_node_or_null("JugStone") as MeshInstance3D
	var stone_top: float = floor_y + I01Props.JUG_BENCH.y
	var stone_at := Vector2(I01Props.world_point(I01Props.JUG_BENCH).x, I01Props.world_point(I01Props.JUG_BENCH).z)
	check(stone != null and stone.is_visible_in_tree() and absf(stone.global_position.y + (stone.mesh as CylinderMesh).height * .5 - stone_top) < .002,
		"A flat stone stands at the foot of the bench with its top at the jug's base")
	check(absf(jug.global_position.y - stone_top) < .005 and Vector2(jug.global_position.x, jug.global_position.z).distance_to(stone_at) < .02,
		"The empty jug waits on the flat stone at the foot of the bench")
	check(absf(stone_top + I01Props.JUG_GRIP.y - (floor_y + I01Props.TAKE_CROOK_Y)) < .005,
		"On the stone the handle's carry grip is at the boy's crook height of the unchanged clip")
	var played := false
	var sank := 0.0
	var into_bench := 0.0
	var into_stone := 0.0
	var carried_empty := false
	var shots := ["jug-take-reach", "jug-take-contact", "jug-take-rise"]
	for i in 900:
		if not props.jug_animating():
			break
		played = played or actor.clip == I01Props.TAKE_CLIP
		# Rendered evidence: hand at the handle, the catch, the jug lifted.
		var shot := ""
		if shots.has("jug-take-reach") and str(props.get("_take_phase")) == "reach" and float(props.get("_take_clock")) > 1.6:
			shot = "jug-take-reach"
		elif shots.has("jug-take-contact") and float(props.get_meta("take_contact_m", -1.0)) >= 0.0:
			shot = "jug-take-contact"
		elif shots.has("jug-take-rise") and jug.global_position.y > floor_y + .25:
			shot = "jug-take-rise"
		if not shot.is_empty():
			shots.erase(shot)
			await capture(shot)
		carried_empty = carried_empty or (bool(actor.get("_carrying_jug")) and not props.jug_in_hand())
		var at := jug.global_position
		sank = maxf(sank, floor_y - at.y)
		if Vector2(at.x, at.z).distance_to(stone_at) < I01Props.JUG_STONE_RADIUS + .15:
			into_stone = maxf(into_stone, stone_top - at.y)
		if at.y < floor_y + .515:
			into_bench = maxf(into_bench, at.x + .16 - bench_front)
		await process_frame
	check(not props.jug_animating() and props.jug_in_hand(), "Pickup finishes with the jug in the hand")
	check(played, "The boy picks the jug up with Meshy's collect-object clip, not a coded arm pose")
	check(str(props.get_meta("take_approach_failure", "x")) == "", "The boy reaches his place at the bench")
	var contact := float(props.get_meta("take_contact_m", 9.0))
	check(contact >= 0.0 and contact < .04, "Left finger crook meets the handle's carry grip at contact (%.3f m)" % contact)
	check(sank < .01, "The jug never sinks into the floor (%.3f m)" % sank)
	check(into_stone < .01, "The jug never sinks into its stone (%.3f m)" % into_stone)
	check(into_bench < .01, "The jug never enters the bench (%.3f m)" % into_bench)
	check(not carried_empty, "No carry arm while the hand is still empty")


func capture(id: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	# The original three warm-up frames and post-draw barrier are retained.
	# Only the unobserved frames between captures omit rasterization.
	if capture_on_demand:
		RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if capture_on_demand:
		RenderingServer.render_loop_enabled = false
	if image == null or image.is_empty():
		check(false, "Real rendered image for " + id)
		return
	check(image.get_width() == size.x and image.get_height() == size.y, "Full-size rendered image for " + id)
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var name := "%dx%d-%s" % [size.x, size.y, id]
	check(image.save_png(capture_dir.path_join(name + ".png")) == OK, "Saved " + name)
	captures.append({"id":id, "file":name + ".png", "width":image.get_width(), "height":image.get_height(), "label":"engine render (gl_compatibility, software rasterizer)"})
	print("I01_CAPTURE ", id, " ", image.get_width(), "x", image.get_height())
