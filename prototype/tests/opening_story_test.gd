extends SceneTree
## Authored story must agree with the real command costs, origins and saved choices.

const Opening = preload("res://scripts/story/opening_story.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const Origins = preload("res://scripts/strategy/origins.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_test_historical_prologue()
	_test_origins_and_non_mutating_dialogues()
	_test_dialogue_costs_and_rejected_help()
	_test_confirmed_age_transition_and_saved_memory()
	_test_independent_presentation_data()
	print("OPENING_STORY_RESULT checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		printerr("FAIL: " + failure)
	print("OPENING_STORY_PASS" if failures.is_empty() else "OPENING_STORY_FAIL")
	quit(0 if failures.is_empty() else 1)


func _test_historical_prologue() -> void:
	var model = Model.new()
	model.new_game("italia", true, true)
	var before := JSON.stringify(model.data)
	var sequence: Dictionary = Opening.historical_prologue()
	_check(sequence.id == "i00_aquileia" and sequence.chain_to == "childhood_home", "I-00 is a chained historical cold open before the family scene")
	_check(sequence.location.contains("Aquileia") and sequence.location.contains("58 v. Chr."), "I-00 carries the authored place and date")
	_check(sequence.beats.size() == 5 and sequence.beats[2].speaker == "Caesar" and sequence.beats[3].speaker == "Labienus", "I-00 keeps the authored historical cast and five-shot production structure")
	var valid := true
	for beat: Dictionary in sequence.beats:
		valid = valid and beat.shot_id in Opening.SHOT_IDS and str(beat.text).length() > 0 and float(beat.duration) > 0.0
	_check(valid, "Every historical cold-open beat uses a registered camera shot")
	# Camera-only cuts preserve the historical recordings and the existing line timing.
	var cuts_valid := true
	for index in [2, 3, 4]:
		var cuts: Array = sequence.beats[index].get("cuts", [])
		cuts_valid = cuts_valid and cuts.size() >= 2 and is_zero_approx(float(cuts[0].at))
		var last := -1.0
		for cut: Dictionary in cuts:
			cuts_valid = cuts_valid and cut.shot_id in Opening.SHOT_IDS and float(cut.at) > last and float(cut.at) < 1.0
			last = float(cut.at)
	_check(cuts_valid and sequence.beats[2].cuts[1].shot_id == "legions_rain" and sequence.beats[3].cuts[1].shot_id == "caesar_orders" and sequence.beats[4].cuts[1].shot_id == "legions_depart", "I-00 keeps both of Caesar's lines offscreen over the actual legion")
	_check(not sequence.beats[0].has("cuts") and not sequence.beats[1].has("cuts"), "Detail and wide rain shots stay single continuous moves")
	_check(str(sequence.beats[2].text).contains("was du gesehen hast") and str(sequence.beats[3].text).contains("Wenn du Zweifel hast") and str(sequence.beats[4].text).contains("Brot, Wege und Befehle"), "The Caesar and Labienus production dialogue remains source-derived")
	var serialized := JSON.stringify(sequence)
	_check(not serialized.contains("persistenten Weltzustand") and not serialized.contains("abstrakten Menü") and not serialized.contains("HISTORICAL CORE"), "The cinematic never exposes implementation or production jargon to the player")
	_check(sequence.get("source_mission_id", "") == "I-00" and str(sequence.get("historical_source", "")).contains("Bellum Gallicum I.10"), "I-00 retains an explicit source anchor without presenting dramatized dialogue as quotation")
	var childhood: Dictionary = Opening.childhood()
	# VID-A v4 shows no chapter or place line inside the film (Regie Abschnitt 2);
	# the I-00 card above carries the 58 BCE date, the HUD names the house.
	var lines := str(childhood.location) + str(childhood.chapter)
	for beat: Dictionary in childhood.beats:
		lines += str(beat.location) + str(beat.chapter)
	_check(lines.is_empty() and not JSON.stringify(childhood).contains("100 n. Chr."), "The family opening runs without a chapter or place line and never shows a wrong date")
	_check(JSON.stringify(model.data) == before, "Reading I-00 and the family opening cannot mutate the saved campaign")



func _test_origins_and_non_mutating_dialogues() -> void:
	for origin_id: String in Origins.PEOPLES:
		var model = Model.new()
		model.new_game(origin_id)
		var before := JSON.stringify(model.data)
		var sequence: Dictionary = Opening.sequence(origin_id)
		var dialog: Dictionary = Opening.companion_dialog(model.data)
		var friend: String = Origins.PEOPLES[origin_id].companion
		_check(sequence.origin_id == origin_id and sequence.beats.size() == 5, "Every existing origin has a complete five-shot opening: " + origin_id)
		_check(str(sequence.beats[2].speaker) == friend and str(dialog.title).contains(friend), "The opening and dialogue use the actual companion: " + origin_id)
		var valid_beats := true
		var ids := {}
		var duration := 0.0
		for beat: Dictionary in sequence.beats:
			valid_beats = valid_beats and beat.has_all(["id", "shot_id", "speaker", "role", "text", "duration", "chapter", "location"])
			valid_beats = valid_beats and beat.shot_id in Opening.SHOT_IDS and not ids.has(beat.id)
			valid_beats = valid_beats and str(beat.text).length() > 0 and str(beat.text).length() <= 200
			valid_beats = valid_beats and float(beat.duration) >= 2.0 + str(beat.text).length() / 17.0
			ids[beat.id] = true
			duration += float(beat.duration)
		_check(valid_beats and duration >= 35.0 and duration <= 50.0, "Shots are identifiable, readable and bounded in duration: " + origin_id)
		_check(Opening.adulthood(model.data).is_empty() and JSON.stringify(model.data) == before, "Looking at any opening cannot age a child or mutate its state: " + origin_id)
		if origin_id != "italia":
			var presented := JSON.stringify([sequence, dialog])
			_check(not presented.contains("Marcus") and not presented.contains("Livia") and not presented.contains("Rom"), "Regional dialogue does not borrow Roman characters or a Roman destiny: " + origin_id)
	_check(Opening.sequence("missing_origin").origin_id == "italia", "Unknown presentation origin uses the same safe default as WorldModel")


func _test_dialogue_costs_and_rejected_help() -> void:
	var model = Model.new()
	model.set_player_position(Vector3(-3.0, 1.0, 4.0))
	var before := JSON.stringify(model.data)
	var dialog: Dictionary = Opening.companion_dialog(model.data)
	_check(not bool(dialog.choices[0].enabled) and not str(dialog.choices[0].reason).is_empty(), "Help explains the four-wood requirement before input")
	_check(bool(dialog.choices[1].enabled) and dialog.choices[2].action == "resume", "Decline and returning later remain available without resources")
	var rejected: Dictionary = model.execute("choose_companion", {"choice": "help"})
	_check(not rejected.ok and JSON.stringify(model.data) == before, "Unavailable help cannot spend resources or make a permanent choice")
	model.set_player_position(Vector3(-8.0, 1.0, 2.0))
	_check(model.execute("gather", {"node_id": "timber_0"}).ok, "The spoken requirement can be met at the actual nearby wood source")
	dialog = Opening.companion_dialog(model.data)
	_check(bool(dialog.choices[0].enabled) and model.data.resources.wood == Opening.HELP_WOOD, "One real gathering action enables help for its advertised cost")
	model.set_player_position(Vector3(-3.0, 1.0, 4.0))
	var accepted: Dictionary = model.execute("choose_companion", {"choice": "help"})
	_check(accepted.ok and model.data.resources.wood == 0 and model.data.companion.trust == 20, "The actual help outcome agrees with the dialogue, without extra rewards")
	dialog = Opening.companion_dialog(model.data)
	_check(dialog.choices.size() == 1 and dialog.choices[0].action == "resume" and dialog.text == Opening.companion_reply(model.data), "Reopening an answered conversation recalls the result without reoffering payment")


func _test_confirmed_age_transition_and_saved_memory() -> void:
	for choice: String in ["help", "decline"]:
		var model = Model.new()
		model.set_player_position(Vector3(-8.0, 1.0, 2.0))
		for index in (3 if choice == "help" else 2):
			_check(model.execute("gather", {"node_id": "timber_0"}).ok, "Gather enough real material for the " + choice + " path")
		model.set_player_position(Vector3(-3.0, 1.0, 4.0))
		_check(model.execute("choose_companion", {"choice": choice}).ok, "The " + choice + " conversation is a real completed choice")
		_check(model.execute("build", {"x": 8.0, "z": 4.0}).ok, "The narrated eastern building area permits the first shelter")
		model.set_player_position(Vector3(8.0, 1.0, 4.0))
		model.advance(Model.HUT_SECONDS)
		_check(model.data.buildings[0].completed and Opening.adulthood(model.data).is_empty(), "Finishing a shelter alone does not trigger the age montage")
		model.set_player_position(Vector3(0.0, 1.0, -7.0))
		_check(model.execute("train").ok, "The adult montage is unlocked through the existing validated training command")
		var sequence: Dictionary = Opening.adulthood(model.data)
		_check(sequence.get("beats", []).size() == 3 and model.data.player.age == 18 and model.data.companion.age == 18, "Both people are adults before the three-beat montage is presented")
		_check(str(sequence.beats[0].role).contains("Sechs Jahre") and str(sequence.beats[0].role).contains("18 Jahre"), "The montage labels the time jump explicitly")
		var expected := "geteilt" if choice == "help" else "eigenes Dach"
		_check(str(sequence.beats[1].text).contains(expected), "The adult recollection follows the actual earlier choice: " + choice)
		var before := JSON.stringify(model.data)
		Opening.adulthood(model.data)
		_check(JSON.stringify(model.data) == before, "Replaying the montage cannot age anyone twice or modify rewards")
		var path := "user://opening_story_%s_%s.json" % [choice, Time.get_ticks_usec()]
		_check(model.save_game(path).ok, "Save the confirmed " + choice + " path")
		var restored = Model.new()
		var loaded: Dictionary = restored.load_game(path)
		_check(loaded.ok and Opening.adulthood(restored.data) == sequence, "Saved companion memory produces the same adult sequence after reload")
		for suffix: String in ["", ".bak", ".tmp", ".bak.tmp"]:
			var absolute := ProjectSettings.globalize_path(path + suffix)
			if FileAccess.file_exists(absolute):
				DirAccess.remove_absolute(absolute)


func _test_independent_presentation_data() -> void:
	var first: Dictionary = Opening.sequence("italia")
	first.beats[0].text = "Changed by a consumer"
	first.beats.clear()
	var second: Dictionary = Opening.sequence("italia")
	_check(second.beats.size() == 5 and second.beats[0].text != "Changed by a consumer", "A UI consumer cannot corrupt subsequent opening sequences")
	var model = Model.new()
	var dialog: Dictionary = Opening.companion_dialog(model.data)
	dialog.choices[0].enabled = true
	_check(not Opening.companion_dialog(model.data).choices[0].enabled, "A stale UI cannot persist an enabled help choice into the story catalogue")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
