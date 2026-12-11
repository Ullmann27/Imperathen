extends SceneTree
## The actual prologue must retain both Caesar recordings without casting a model.

const Entry := preload("res://main.tscn")
const Story := preload("res://scripts/story/opening_story.gd")
const MixerTeardown := preload("res://tests/audio_mixer_teardown.gd")

var failures: PackedStringArray
var checks := 0


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.ui._finish_intro()
	game.ui.action_requested.emit("new_game", {})
	var bridge_director: Node = game.opening_director
	if bridge_director == null:
		# The gallery-only build blocks the public campaign entry. This
		# isolated test still exercises the underlying production director.
		game.model.new_game("italia", true, true, false, true)
		game.world.setup(game.model.data)
		game._begin_opening(Story.historical_prologue())
		bridge_director = game.opening_director
	_expect(bridge_director.intro_bridge_active() and bridge_director.shot_id == "legions_halt", "Real camp opening preserves the silent bridge")
	_expect(bridge_director.find_child("TitleHaltFrame", true, false) == null, "Bridge cannot replay a generic title cast")
	var state := JSON.stringify(game.model.data)
	var prologue := Story.historical_prologue()
	game._begin_opening(prologue, 2)
	game.opening_manual = true
	var director: Node = game.opening_director
	var stage: Node3D = director.get("_i00_stage")
	_no_historical_cast(stage)
	_line(game, "i00_caesar", "Caesar")
	for fraction: float in [0.0, 0.32, 0.68, 0.79]:
		var expected := "legions_rain" if fraction >= 0.70 else "caesar_orders"
		_seek_forward(game, fraction)
		_expect(director.shot_id == expected, "Caesar's actual order cut " + str(fraction))
		_offscreen(director, stage)
		_line(game, "i00_caesar", "Caesar")
	var caesar_near: Vector3
	director.sample("caesar_orders", 0.35, game.opening_elapsed)
	caesar_near = director.camera.global_position
	director.sample("legions_rain", 0.30, game.opening_elapsed)
	var camera_before: Transform3D = director.camera.global_transform
	var stage_time: float = stage.get("_legion_clock")
	var line_time: float = game.opening_elapsed
	var audio: AudioStreamPlayer = game.opening_voice._player
	game._opening_set_paused(true)
	game._opening_process(1.0)
	_expect(is_instance_valid(audio) and audio.stream_paused and game.opening_elapsed == line_time, "Pause freezes original voice and beat")
	_expect(director.camera.global_transform.is_equal_approx(camera_before) and stage.get("_legion_clock") == stage_time, "Pause freezes the camera and camp clock")
	game._opening_set_paused(false)
	_expect(is_instance_valid(audio) and not audio.stream_paused, "Resume resumes original recording")
	game._opening_next()
	_line(game, "i00_labienus", "Labienus")
	for fraction: float in [0.0, 0.28, 0.71]:
		_seek_forward(game, fraction)
		_expect(director.shot_id == "labienus_orders", "Labienus's actual reply cut " + str(fraction))
		_offscreen(director, stage)
		_line(game, "i00_labienus", "Labienus")
		_expect(director.camera.global_position.distance_to(caesar_near) > 5.0, "Labienus has a distinct left-banner countershot")
	_seek_forward(game, 0.81)
	_expect(director.shot_id == "caesar_orders", "Labienus's response cuts back to the central standard")
	_offscreen(director, stage)
	_line(game, "i00_labienus", "Labienus")
	game._opening_next()
	_line(game, "i00_departure", "Caesar")
	for fraction: float in [0.0, 0.34, 0.49, 0.93]:
		var expected := "legions_depart" if fraction >= 0.42 else "caesar_orders"
		_seek_forward(game, fraction)
		_expect(director.shot_id == expected, "Departure cut " + str(fraction))
		_offscreen(director, stage)
		_line(game, "i00_departure", "Caesar")
	# The old beat index remains a genuine checkpoint, not a reconstruction.
	_expect(game._restore_opening(), "Restore existing production checkpoint")
	director = game.opening_director
	stage = director.get("_i00_stage")
	_line(game, "i00_departure", "Caesar")
	_offscreen(director, stage)
	_expect(JSON.stringify(game.model.data) == state, "Sampling, pausing and restoring the prologue do not mutate saved campaign state")
	# Clicking through immediately must obey the same no-cast invariant
	# before a single process frame has had a chance to tidy up the cut.
	game._begin_opening(prologue, 2)
	director = game.opening_director
	stage = director.get("_i00_stage")
	for row: Array in [["i00_caesar", "Caesar"], ["i00_labienus", "Labienus"], ["i00_departure", "Caesar"]]:
		_line(game, row[0], row[1])
		_offscreen(director, stage)
		game._opening_next()
	game.ui._reduce_motion = true
	game._begin_opening(prologue, 2)
	game.opening_manual = true
	director = game.opening_director
	stage = director.get("_i00_stage")
	_seek_forward(game, 0.80)
	_expect(director.shot_id == "caesar_orders" and director.reduced_motion, "Reduced motion safely keeps the single countershot")
	_line(game, "i00_caesar", "Caesar")
	_offscreen(director, stage)
	game._opening_next()
	_seek_forward(game, 0.80)
	_expect(director.shot_id == "labienus_orders" and director.reduced_motion, "Reduced motion safely keeps Labienus's separate countershot")
	_line(game, "i00_labienus", "Labienus")
	_offscreen(director, stage)
	game._opening_skip()
	_expect(game.opening_sequence.beats[game.opening_index].id == "objective_handoff" and not game.opening_voice.is_active(), "Skip stops the original voice and retains the objective handoff")
	_expect(not stage.is_visible_in_tree(), "Skip hides the authentic wartime camp")
	game._opening_next()
	_expect(game.opening_sequence.id == "childhood_home", "The prologue still hands off to the existing family film")
	game._show_menu()
	game.free()
	await process_frame
	await MixerTeardown.drain(self)
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("I00_OFFSCREEN_CHECKS ", checks - failures.size(), "/", checks)
	print("I00_COMMAND_ACTING_RESULT failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _seek_forward(game: Node, fraction: float) -> void:
	var beat: Dictionary = game.opening_sequence.beats[game.opening_index]
	var duration := maxf(float(beat.duration), game.opening_voice_duration)
	game._opening_process(maxf(0.0, fraction * duration - game.opening_elapsed))


func _line(game: Node, id: String, speaker: String) -> void:
	var beat: Dictionary = game.opening_sequence.beats[game.opening_index]
	var voice: Node = game.opening_voice
	_expect(str(beat.id) == id and str(beat.speaker) == speaker, "Existing beat and speaker: " + id)
	_expect(voice.is_active() and str(voice.current.get("line_id", "")) == "I-00." + id, "Original recorded line: " + id)
	_expect(game.opening_overlay._speaker.text.begins_with(speaker.to_upper()) and game.opening_overlay._text.text == str(beat.text), "Exact caption and speaker retained: " + id)
	_expect(voice.face == null and voice._player is AudioStreamPlayer and bool(voice.current.get("voiced", false)), "Original offscreen voice has a real audio stream and no borrowed face: " + id)


func _offscreen(director: Node, stage: Node3D) -> void:
	_no_historical_cast(stage)
	_expect(director._speaker == null, "No body substitutes for either offscreen historical voice")
	var standard: Node3D = stage._standards[0 if director.shot_id == "labienus_orders" else 1]
	_expect(director.camera.is_position_in_frustum(standard.to_global(Vector3(0, 2.0, 0))), "Camera shows its actual field sign in " + director.shot_id)
	_expect(director.camera.global_transform.is_finite(), "Finite live camera pose")


func _no_historical_cast(stage: Node3D) -> void:
	# No posed/acted body (VillagePerson-style sample_pose) and no generic
	# ranks; the only rigs are the admitted Meshy legion on its own clips.
	var acted := 0
	for node: Node in stage.find_children("*", "Node3D", true, false):
		if node.has_method("sample_pose"):
			acted += 1
	_expect(acted == 0 and not stage.has_node("LegionBlocks") and preload("res://scripts/cinematic/i00_legion.gd").stage_cast_admitted(stage), "No hand-acted or generic troops in I-00; only the admitted Meshy legion")


func _expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
