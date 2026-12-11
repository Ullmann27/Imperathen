extends SceneTree
## Verifies the production prologue plays only an exact recording, and that
## menu, film pause and continuing from a checkpoint own its lifetime.

const Entry = preload("res://main.tscn")
const VoiceLines = preload("res://scripts/audio/voice_lines.gd")
const MixerTeardown := preload("res://tests/audio_mixer_teardown.gd")
var failures: Array[String] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _run() -> void:
	var game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	game.ui._finish_intro()
	game.ui.action_requested.emit("new_game", {})
	var voice = game.opening_voice
	# New Life now has a silent authored title-to-world bridge before beat 0.
	# Verify the silence, then drive the same film clock into the spoken line.
	if game.opening_bridge_elapsed >= 0.0:
		check(not voice.is_active(), "The historical title bridge remains silent")
		game._opening_process(game.opening_director.INTRO_BRIDGE_SECONDS)
	check(voice.is_active() and voice.current.get("line_id") == "I-00.i00_detail", "I-00 starts the correct recording")
	game._opening_set_paused(true)
	check(is_instance_valid(voice._player) and voice._player.stream_paused and not voice.is_processing(), "Pause stops the stream and phoneme clock")
	game._opening_set_paused(false)
	check(is_instance_valid(voice._player) and not voice._player.stream_paused and voice.is_processing(), "Resume restarts the same stream")
	for index in range(game.opening_sequence.beats.size()):
		var beat: Dictionary = game.opening_sequence.beats[index]
		if bool(beat.get("final", false)):
			break
		if index > 0:
			game._opening_next()
		var recording: Dictionary = voice.current
		check(voice.is_active() and recording.get("line_id", "") == "I-00." + str(beat.id), "Exact prologue recording for " + str(beat.id))
		check(recording.get("text", "") == game.opening_overlay._text.text and recording.get("lip_sync_valid", false), "Subtitle and timed visemes for " + str(beat.id))
		if is_instance_valid(voice._player) and voice._player.stream != null:
			check(absf(voice._player.stream.get_length() - float(VoiceLines.find_line_id("I-00." + str(beat.id)).get("duration_s", 0.0))) < 0.08, "Decoded stream length matches final recording for " + str(beat.id))
		var visible_copy: String = game.opening_overlay._chapter.text + " " + game.opening_overlay._speaker.text + " " + game.opening_overlay._text.text
		for editorial: String in ["I-00", "Produktion", "erst das Detail", "Männer ordnen"]:
			check(not visible_copy.contains(editorial), "Player-facing prologue exposes " + editorial)
	game._opening_skip()
	check(not voice.is_active() and voice._player == null, "Skipping to handoff removes the previous line")
	game._show_menu()
	check(not voice.is_active(), "Returning to menu leaves no voice playing")
	game.free()
	await process_frame
	await MixerTeardown.drain(self)
	for error in failures:
		printerr(error)
	print("OPENING_VOICE_PASS" if failures.is_empty() else "OPENING_VOICE_FAILED")
	quit(0 if failures.is_empty() else 1)
