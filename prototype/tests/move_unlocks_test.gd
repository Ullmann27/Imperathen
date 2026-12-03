extends SceneTree
## Learned moves: a set opens only through its training and only after the
## sets it needs; every move named exists in the installed motion catalog.
const Unlocks = preload("res://scripts/domain/move_unlocks.gd")
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _run() -> void:
	var sets: Dictionary = Unlocks.sets()
	_check(sets.size() >= 10, "Training sets are installed (%d)" % sets.size())
	for id: String in sets:
		for need: String in sets[id].get("needs", []):
			_check(sets.has(need), "%s needs an existing set (%s)" % [id, need])
		_check(not (sets[id].get("moves", []) as Array).is_empty() and not str(sets[id].get("title", "")).is_empty(), "%s has a title and moves" % id)
		for move: String in sets[id].get("moves", []):
			_check(Library.catalog().has(move), "%s: move %s is in the motion catalog" % [id, move])
	var data := {}
	_check(Unlocks.moves(data).is_empty(), "A new character knows no fighting move")
	_check(not Unlocks.knows(data, "right_uppercut_from_guard"), "The uppercut is not there from the start")
	_check("fist_basics" in Unlocks.open_sets(data) and "fist_hooks" not in Unlocks.open_sets(data), "Hooks open only after the basics")
	_check(not Unlocks.complete(data, "fist_hooks") and Unlocks.completed(data).is_empty(), "A set whose earlier set is missing cannot be completed")
	_check(Unlocks.complete(data, "fist_basics") and Unlocks.knows(data, "left_jab_from_guard"), "Completing the basics teaches the jab")
	_check(not Unlocks.complete(data, "fist_basics") and Unlocks.completed(data).size() == 1, "A set is booked once")
	_check(Unlocks.complete(data, "fist_hooks") and Unlocks.knows(data, "right_uppercut_from_guard"), "The uppercut comes with the hooks training")
	_check(not Unlocks.knows(data, "archery_shot") and Unlocks.complete(data, "archery_basics") and Unlocks.knows(data, "archery_shot"), "The bow is learned at the butts")
	var saved: Variant = JSON.parse_string(JSON.stringify(data))
	_check(saved is Dictionary and Unlocks.moves(saved as Dictionary) == Unlocks.moves(data), "Learned moves survive saving and loading")
	print("MOVE_UNLOCKS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("MOVE_UNLOCKS_PASS" if failures.is_empty() else "MOVE_UNLOCKS_FAIL")
	quit(0 if failures.is_empty() else 1)
