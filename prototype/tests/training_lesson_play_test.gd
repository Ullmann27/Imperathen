extends SceneTree
## One archery lesson played through the real game: walk to the archery stand,
## press the interaction, choose the lesson in the menu, let go six times when
## the mark stands in the middle, be handed the hunting bow and find all of it
## in the saved game. The trainer shows each move, the pupil tries it.
##
## Commands go the way the game sends them (world interaction, menu button,
## main). The place is set, not walked to; nothing is pressed by a hand. Needs
## the private figures and motion packs for the figure checks; a run without
## them fails there. Headless, no picture and no device evidence.
const Entry = preload("res://main.tscn")
const Unlocks = preload("res://scripts/domain/move_unlocks.gd")
const Cast = preload("res://scripts/visuals/adult_cast.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const SET := "archery_basics"

var game
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("The lesson play test requires isolated settings and saves.")
		quit(2)
		return
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _frames(count: int = 3) -> void:
	for index in count:
		await process_frame


func _place(at: Vector3) -> void:
	game.model.interrupt_combat()
	game.world._player.position = at
	game.world._player.velocity = Vector3.ZERO
	game.world.set_touch_move(Vector2.ZERO)
	game.model.set_player_position(at)
	game.world.sync_state(game.model.data)


## Waits until the mark stands best (or worst) and returns the rings to expect.
func _wait_for_mark(best: bool) -> int:
	var lesson: Dictionary = Unlocks.view(game.model.data).active
	var chosen := Unlocks.READY_SECONDS
	var chosen_rings := -1
	var time := Unlocks.READY_SECONDS
	while time <= 5.0:
		var scored: int = Unlocks.rings(Unlocks.aim(str(lesson.set_id), int(lesson.lesson), int(lesson.attempt), int(lesson.gear), int(lesson.skill), time))
		if chosen_rings < 0 or (scored > chosen_rings if best else scored < chosen_rings):
			chosen = time
			chosen_rings = scored
		time += 0.02
	var guard := 0
	while float(game.model.data.world_seconds) - float(lesson.since) < chosen - 0.000001 and guard < 2000:
		game.model.advance(minf(0.05, chosen - (float(game.model.data.world_seconds) - float(lesson.since))))
		guard += 1
	return chosen_rings


func _run() -> void:
	game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.world.set_physics_process(false)
	game.ui._finish_intro()
	game.ui.action_requested.emit("new_game", {})
	game._opening_skip()
	game._opening_next()
	game._opening_skip()
	# I-01 VID-A v4 hands over by itself; the boy then takes the yard way.
	game._command("village_childhood_action", {"action_id":"i01_yard"})
	_check(game.screen == "playing" and int(game.model.data.player.age) == 12, "The new life reaches the village as the boy")
	await _frames()
	var training: Dictionary = game.model.data.village.get("training", {})
	_check(not Unlocks.knows(game.model.data, "archery_shot") and Unlocks.gear(game.model.data, "bow") == 0, "He starts as a beginner: no shot learned, the practice bow only (%s)" % str(training.get("gear", {})))
	# Away from the stand nothing is offered.
	_place(game.world.archery_stand() + Vector3(12.0, 0.92, 9.0))
	_check(not game.world._at_archery_stand(), "Twelve metres off he is not at the archery stand")
	_place(game.world.archery_stand() + Vector3(0.6, 0.92, 0.4))
	_check(game.world._at_archery_stand() and Unlocks.at_place(game.model.data, SET), "At the stand the world and the rules agree that he is there")
	var yard: Node = game.world.get_node_or_null("TrainingGround/Yard")
	_check(yard != null and yard.visible and yard.get_node_or_null("Trainer") != null, "The yard with butt, rack and trainer stands in the village")
	var trainer: Node3D = game.world.trainer_figure()
	var cast_ready: bool = Cast.complete("magister_titus")
	_check(cast_ready, "The private trainer figure is installed (without it no figure is measured, so this run is no pass)")
	if cast_ready:
		_check(is_instance_valid(trainer) and str(trainer.active_model_path).contains("story_titus_"), "Titus stands there as his own figure")
	# The interaction opens the lesson menu.
	game.world._interact()
	await _frames()
	var menu: Node = game.ui.find_child("LessonMenu", true, false)
	_check(menu != null and menu.visible, "The interaction at the stand opens the lesson menu")
	var button: Button = game.ui.find_child("Lesson_" + SET, true, false) as Button
	_check(button != null and not button.disabled, "The first archery lesson can be chosen (%s)" % (button.text.replace("\n", " | ") if button != null else "missing"))
	var later: Button = game.ui.find_child("Lesson_archery_moving", true, false) as Button
	_check(later != null and later.disabled and (later.text.contains("Jagdbogen") or later.text.contains("Erst lernen")), "Shooting on the move is closed and says what it wants first (%s)" % (later.text.replace("\n", " | ") if later != null else "missing"))
	var elsewhere: Button = game.ui.find_child("Lesson_sword_basics", true, false) as Button
	_check(elsewhere != null and elsewhere.disabled, "A sword lesson cannot be started from the archery stand")
	if button == null or button.disabled:
		_finish()
		return
	button.pressed.emit()
	await _frames()
	var active: Dictionary = Unlocks.view(game.model.data).active
	_check(str(active.get("set_id", "")) == SET and int(active.get("attempt", -1)) == 0, "Pressing it begins the lesson in the saved state")
	var panel: Control = game.ui.find_child("LessonPanel", true, false) as Control
	_check(panel != null and panel.visible and panel.find_child("Target", true, false) != null, "The target with the wandering mark is on screen")
	if cast_ready:
		game.world._update_training_yard(0.1)
		_check(str(trainer.clip) == str(active.get("move", "")) or trainer.animator.has_animation(str(active.get("move", ""))), "Titus shows the first move (%s)" % str(trainer.clip))
	# Six shots, each let go when the mark stands in the middle.
	var total := 0
	var shots: int = Unlocks.attempts(SET)
	var saves_before := FileAccess.get_modified_time(game.SAVE_PATH) if FileAccess.file_exists(game.SAVE_PATH) else 0
	for shot in shots:
		var before: Dictionary = Unlocks.view(game.model.data).active
		var expected := _wait_for_mark(true)
		var marks_before: int = (before.get("marks", []) as Array).size()
		game.world._interact()
		await _frames(2)
		var view: Dictionary = Unlocks.view(game.model.data)
		var marks: Array = (view.active.get("marks", []) as Array) if not (view.active as Dictionary).is_empty() else []
		if shot < shots - 1:
			_check(marks.size() == marks_before + 1 and int(marks[-1]) == expected, "Shot %d scores the rings the mark stood on (%s, expected %d)" % [shot + 1, str(marks), expected])
		total += expected
		_check(str(game.world._figure.clip) == str(before.move) or not game.world._figure.can_play(str(before.move)), "The boy tries the move himself (%s)" % str(game.world._figure.clip))
	var done: Dictionary = Unlocks.view(game.model.data)
	_check((done.active as Dictionary).is_empty(), "After the last shot the lesson is over")
	_check(Unlocks.best(game.model.data, SET) == total and total >= int(ceil(Unlocks.max_points(SET) * Unlocks.GOOD_SHARE)), "The result is kept: %d of %d rings" % [total, Unlocks.max_points(SET)])
	_check(Unlocks.knows(game.model.data, "archery_shot") and Unlocks.completed(game.model.data).has(SET), "He has learned the shot")
	_check(Unlocks.gear(game.model.data, "bow") >= 1, "A good result hands him the hunting bow (tier %d)" % Unlocks.gear(game.model.data, "bow"))
	_check(FileAccess.file_exists(game.SAVE_PATH), "The finished lesson is saved")
	if FileAccess.file_exists(game.SAVE_PATH):
		# Read back the way the game loads it.
		var reader := Model.new()
		var loaded: Dictionary = reader.load_game(game.SAVE_PATH)
		_check(bool(loaded.get("ok", false)) and Unlocks.completed(reader.data).has(SET) and Unlocks.knows(reader.data, "archery_shot") and Unlocks.gear(reader.data, "bow") >= 1 and Unlocks.best(reader.data, SET) == total, "The saved game, loaded again, holds the lesson, its result and the bow (%s)" % str(loaded.get("message", "")))
	# With the hunting bow the next lesson opens; the mark is harder to hold.
	game.world._interact()
	await _frames()
	later = game.ui.find_child("Lesson_archery_moving", true, false) as Button
	_check(later != null and not later.disabled, "Now shooting on the move can be chosen")
	var calm := 0.0
	var wild := 0.0
	var time := Unlocks.READY_SECONDS
	while time < 4.0:
		calm = maxf(calm, Unlocks.aim(SET, 1, 0, 0, 0, time).length())
		wild = maxf(wild, Unlocks.aim(SET, 1, 0, 1, 0, time).length())
		time += 0.05
	_check(wild > calm, "The stronger bow sways more in the same hands (%.2f against %.2f target radii)" % [wild, calm])
	_finish()


func _finish() -> void:
	print("TRAINING_LESSON_PLAY_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("TRAINING_LESSON_PLAY_PASS" if failures.is_empty() else "TRAINING_LESSON_PLAY_FAIL")
	quit(0 if failures.is_empty() else 1)
