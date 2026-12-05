extends SceneTree
## Lessons: a set is taught at its place, the pupil has a fixed number of
## attempts, every attempt scores rings by where the wandering aim stands on
## the world clock, and the sum decides whether the set is learned and whether
## the next, heavier weapon is handed out. The world model takes all of it as
## commands and keeps it through save and load.
const Unlocks = preload("res://scripts/domain/move_unlocks.gd")
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const POST := Vector3(0.0, 1.0, -6.0)
const BUTTS := Vector3(6.0, 1.0, -5.0)
const ELSEWHERE := Vector3(20.0, 1.0, 20.0)

var checks := 0
var failures: Array[String] = []
var model: Model


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _do(command: String, args: Dictionary = {}) -> Dictionary:
	return model.execute(command, args)


## Waits for the moment of the running attempt at which the aim stands best
## (or worst) within the time the arm holds, and lets go there.
func _let_go(best: bool) -> Dictionary:
	var lesson: Dictionary = Unlocks.view(model.data).active
	var chosen := Unlocks.READY_SECONDS
	var chosen_rings := -1
	var time := Unlocks.READY_SECONDS
	while time <= 5.0:
		var scored := Unlocks.rings(Unlocks.aim(str(lesson.set_id), int(lesson.lesson), int(lesson.attempt), int(lesson.gear), int(lesson.skill), time))
		if chosen_rings < 0 or (scored > chosen_rings if best else scored < chosen_rings):
			chosen = time
			chosen_rings = scored
		time += 0.02
	var start := float(model.data.world_seconds)
	while float(model.data.world_seconds) - float(lesson.since) < chosen - 0.000001:
		model.advance(minf(0.05, chosen - (float(model.data.world_seconds) - float(lesson.since))))
		if float(model.data.world_seconds) - start > 30.0:
			break
	var result := _do("training_attempt")
	result["expected"] = chosen_rings
	return result


func _lesson(id: String, tier: int, best: bool) -> Dictionary:
	var begun := _do("training_begin", {"set_id": id, "gear": tier})
	if not begun.get("ok", false):
		return begun
	var last := {}
	for turn in Unlocks.attempts(id):
		last = _let_go(best)
		if not last.get("ok", false):
			return last
	return last


func _run() -> void:
	var sets: Dictionary = Unlocks.sets()
	_check(sets.size() >= 10, "Training sets are installed (%d)" % sets.size())
	for id: String in sets:
		for need: String in sets[id].get("needs", []):
			_check(sets.has(need), "%s needs an existing set (%s)" % [id, need])
		_check(not (sets[id].get("moves", []) as Array).is_empty() and not str(sets[id].get("title", "")).is_empty(), "%s has a title and moves" % id)
		_check(Unlocks.PLACE_NAMES.has(str(sets[id].get("place", ""))) and Unlocks.DISCIPLINES.has(str(sets[id].get("discipline", ""))), "%s names a known place and discipline" % id)
		_check(Unlocks.attempts(id) >= 3 and Unlocks.attempts(id) <= 8, "%s has a limited number of attempts (%d)" % [id, Unlocks.attempts(id)])
		_check(int(sets[id].get("min_gear", 0)) < maxi(1, (Unlocks.GEAR.get(str(sets[id].discipline), []) as Array).size()), "%s asks for a weapon that exists" % id)
		for move: String in sets[id].get("moves", []):
			_check(Library.catalog().has(move), "%s: move %s is in the motion catalog" % [id, move])
	_check(Unlocks.rings(Vector2.ZERO) == 10 and Unlocks.rings(Vector2(0.55, 0.0)) == 5 and Unlocks.rings(Vector2(0.8, 0.8)) == 0, "Rings count from 10 in the centre to 0 off the target")
	var light := 0.0
	var heavy := 0.0
	var practised := 0.0
	for step in 200:
		light += Unlocks.aim("archery_basics", 0, 0, 0, 0, 0.8 + step * 0.02).length()
		heavy += Unlocks.aim("archery_basics", 0, 0, 2, 0, 0.8 + step * 0.02).length()
		practised += Unlocks.aim("archery_basics", 0, 0, 0, 400, 0.8 + step * 0.02).length()
	_check(heavy > light * 1.4 and practised < light * 0.6, "The war bow wanders more than the practice bow, a practised arm less (%.2f, %.2f, %.2f)" % [light / 200.0, heavy / 200.0, practised / 200.0])
	_check(int(Unlocks.GEAR.bow[2].power) > int(Unlocks.GEAR.bow[0].power) and float(Unlocks.GEAR.bow[2].hold) < float(Unlocks.GEAR.bow[0].hold), "The heavier bow is stronger and tires the arm sooner")
	model = Model.new()
	model.new_game("italia", true, true)
	_check(model._validate_state(model.data).is_empty() and not model.data.village.has("training"), "A new game is valid and holds no training yet")
	_check(Unlocks.moves(model.data).is_empty() and "fist_basics" in Unlocks.open_sets(model.data) and "fist_hooks" not in Unlocks.open_sets(model.data), "A new character knows no move; hooks open only after the basics")
	model.set_player_position(ELSEWHERE)
	_check(not _do("training_begin", {"set_id": "fist_basics", "gear": 0}).ok and not model.data.village.has("training"), "Away from the post no lesson begins")
	model.set_player_position(POST)
	_check(not _do("training_begin", {"set_id": "fist_hooks", "gear": 0}).ok, "A set whose earlier set is missing is not taught")
	_check(not _do("training_begin", {"set_id": "no_such_set", "gear": 0}).ok and not _do("training_begin", {"set_id": 3, "gear": 0}).ok and not _do("training_begin", {"set_id": "fist_basics"}).ok
		and not _do("training_begin", {"set_id": "fist_basics", "gear": 7}).ok and not _do("training_attempt", {"points": 10}).ok, "Unknown or malformed lesson commands are refused")
	_check(not _do("training_attempt").ok and not _do("training_stop").ok, "Without a lesson there is nothing to attempt or stop")
	_check(not _do("training_begin", {"set_id": "sword_basics", "gear": 1}).ok, "A weapon that was not handed out cannot be used")
	var begun := _do("training_begin", {"set_id": "fist_basics", "gear": 0})
	_check(begun.ok and str(begun.get("move", "")) == "left_jab_from_guard", "The lesson begins with the first move of the set")
	_check(not _do("training_begin", {"set_id": "kicks", "gear": 0}).ok, "A second lesson cannot begin inside a running one")
	_check(not _do("training_attempt").ok and Unlocks.active(model.data).attempt == 0, "An attempt let go at once is not ready and costs nothing")
	var first := _let_go(true)
	_check(first.ok and int(first.points) == int(first.expected) and int(first.points) >= 8 and str(first.get("next_move", "")) == "right_jab_from_guard", "Let go at the right moment the attempt lands near the centre (%s rings) and the next move follows" % str(first.get("points")))
	_check(Unlocks.skill(model.data, "fist") == int(first.points) and not Unlocks.knows(model.data, "left_jab_from_guard"), "The attempt counts as experience; nothing is learned yet")
	var path := "user://training_lesson_test.json"
	_check(model.save_game(path).ok, "A running lesson can be saved")
	var restored := Model.new()
	_check(restored.load_game(path).ok and Unlocks.active(restored.data).attempt == 1 and typeof(restored.data.village.training.active.marks[0]) == TYPE_INT, "Loading keeps the running lesson with whole numbers")
	_check(_do("training_stop").ok and Unlocks.active(model.data).is_empty() and Unlocks.best(model.data, "fist_basics") < 0, "A stopped lesson leaves no result")
	var poor := _lesson("fist_basics", 0, false)
	_check(poor.ok and bool(poor.finished) and str(poor.grade) == "" and not bool(poor.learned) and not Unlocks.knows(model.data, "left_jab_from_guard"), "A lesson of poor attempts is not passed (%s of %s)" % [str(poor.get("total")), str(poor.get("max"))])
	var good := _lesson("fist_basics", 0, true)
	_check(good.ok and bool(good.finished) and str(good.grade) in ["good", "master"] and bool(good.learned) and Unlocks.knows(model.data, "left_jab_from_guard"), "A lesson of well timed attempts teaches the set (%s of %s)" % [str(good.get("total")), str(good.get("max"))])
	_check(Unlocks.completed(model.data) == ["fist_basics"] and Unlocks.best(model.data, "fist_basics") == int(good.total), "The set is booked once with its best result")
	var again := _lesson("fist_basics", 0, false)
	_check(again.ok and not bool(again.learned) and Unlocks.completed(model.data) == ["fist_basics"] and Unlocks.best(model.data, "fist_basics") == int(good.total), "A later poor lesson neither unlearns nor lowers the best result")
	_check(bool(_lesson("fist_hooks", 0, true).get("learned", false)) and Unlocks.knows(model.data, "right_uppercut_from_guard"), "The uppercut comes with the hooks lesson")
	_check(not _do("training_begin", {"set_id": "archery_basics", "gear": 0}).ok, "The bow is not taught at the post")
	_check(not _do("training_begin", {"set_id": "sword_advanced", "gear": 0}).ok, "The advanced sword needs the basics")
	var sword := _lesson("sword_basics", 0, true)
	_check(bool(sword.get("learned", false)) and str(sword.get("handed", "")) == "Schweres Übungsschwert" and Unlocks.gear(model.data, "sword") == 1, "A good sword lesson hands out the heavy practice sword")
	_check(not _do("training_begin", {"set_id": "sword_advanced", "gear": 0}).ok, "The advanced sword lesson demands the heavy sword")
	begun = _do("training_begin", {"set_id": "sword_advanced", "gear": 1})
	_check(begun.ok and _do("training_stop").ok, "With the heavy sword the advanced lesson begins")
	model.set_player_position(BUTTS)
	var bow := _lesson("archery_basics", 0, true)
	_check(bool(bow.get("learned", false)) and Unlocks.knows(model.data, "archery_shot") and str(bow.get("handed", "")) == "Jagdbogen", "Six good shots teach the bow and earn the hunting bow (%s of %s)" % [str(bow.get("total")), str(bow.get("max"))])
	begun = _do("training_begin", {"set_id": "archery_moving", "gear": 1})
	_check(begun.ok, "The next bow lesson is shot with the hunting bow")
	model.set_player_position(ELSEWHERE)
	model.advance(1.0)
	var left := _do("training_attempt")
	_check(left.ok and bool(left.get("stopped", false)) and Unlocks.active(model.data).is_empty(), "Walking away ends the lesson")
	model.set_player_position(BUTTS)
	_check(not _do("training_begin", {"set_id": "swimming", "gear": 0}).ok and "noch keinen" in str(_do("training_begin", {"set_id": "swimming", "gear": 0}).message), "A set whose place is not built says so")
	_check(model._validate_state(model.data).is_empty(), "The state with training is valid")
	_check(model.save_game(path).ok and restored.load_game(path).ok and Unlocks.moves(restored.data) == Unlocks.moves(model.data) and Unlocks.gear(restored.data, "bow") == 1, "Learned moves and weapons survive saving and loading")
	var chronicle := ""
	for event: Dictionary in model.data.chronicle:
		chronicle += str(event.text)
	_check("Gelernt" in chronicle and "Jagdbogen" in chronicle, "Finished lessons stand in the chronicle")
	var broken: Dictionary = model.data.duplicate(true)
	broken.village.training.completed = ["fist_hooks"]
	_check(not model._validate_state(broken).is_empty(), "A set without its earlier set is not a valid save")
	broken = model.data.duplicate(true)
	broken.village.training.best["kicks"] = 99
	_check(not model._validate_state(broken).is_empty(), "An impossible result is not a valid save")
	broken = model.data.duplicate(true)
	broken.village.training.completed.append("kicks")
	_check(not model._validate_state(broken).is_empty(), "A learned set without a passed lesson is not a valid save")
	broken = model.data.duplicate(true)
	broken.village.training.gear["bow"] = 2
	_check(not model._validate_state(broken).is_empty(), "A weapon that was not earned is not a valid save")
	broken = model.data.duplicate(true)
	broken.village.training["granted"] = ["archery_shot"]
	_check(not model._validate_state(broken).is_empty(), "Unknown training fields are not a valid save")
	broken = model.data.duplicate(true)
	broken.village.training.active = {"set_id": "kicks", "gear": 0, "attempt": 2, "marks": [10], "since": 0.0}
	_check(not model._validate_state(broken).is_empty(), "A running lesson with missing marks is not a valid save")
	var view: Dictionary = Unlocks.view(model.data)
	var by_id := {}
	for row: Dictionary in view.sets:
		by_id[row.id] = row
	_check(str(by_id.fist_basics.state) == "learned" and str(by_id.kicks.state) == "open" and str(by_id.sword_advanced.state) == "open" and str(by_id.archery_moving.state) == "open"
		and str(by_id.climbing.state) == "locked" and not bool(by_id.swimming.place_built), "The training list shows learned, open and locked sets")
	_check(bool(view.weapons.bow[1].owned) and not bool(view.weapons.bow[2].owned) and int(view.skill.bow) > 0, "The list shows the weapons handed out and the experience")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("MOVE_UNLOCKS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("MOVE_UNLOCKS_PASS" if failures.is_empty() else "MOVE_UNLOCKS_FAIL")
	quit(0 if failures.is_empty() else 1)
