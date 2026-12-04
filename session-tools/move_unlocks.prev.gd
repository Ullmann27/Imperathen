extends RefCounted
## What a character has learned to do. Fighting, shooting, climbing and
## swimming moves are not there from the start: a set of moves opens when its
## training is completed, and a set may need an earlier one. Pure functions over
## the save data; nothing here plays a clip or books a reward.
const SETS_PATH := "res://assets/meshy/motions/move_sets.json"

static var _sets: Dictionary = {}


static func sets() -> Dictionary:
	if _sets.is_empty() and FileAccess.file_exists(SETS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETS_PATH))
		if parsed is Dictionary:
			_sets = (parsed as Dictionary).get("training", {})
	return _sets


static func completed(data: Dictionary) -> Array:
	return ((data.get("training", {}) as Dictionary).get("completed", []) as Array).duplicate()


## Sets whose earlier sets are done and which are not yet done themselves.
static func open_sets(data: Dictionary) -> Array:
	var done := completed(data)
	var open: Array = []
	for id: String in sets():
		if id in done:
			continue
		var ready := true
		for need: String in sets()[id].get("needs", []):
			ready = ready and need in done
		if ready:
			open.append(id)
	open.sort()
	return open


## Every move the character may use now.
static func moves(data: Dictionary) -> Array:
	var known: Array = []
	for id: String in completed(data):
		for move: String in (sets().get(id, {}) as Dictionary).get("moves", []):
			if move not in known:
				known.append(move)
	return known


static func knows(data: Dictionary, move: String) -> bool:
	return move in moves(data)


## Books a finished training. False (and nothing changed) when the set does not
## exist, is already done, or an earlier set is still missing.
static func complete(data: Dictionary, id: String) -> bool:
	if id not in open_sets(data):
		return false
	var training: Dictionary = data.get("training", {})
	var done: Array = training.get("completed", [])
	done.append(id)
	training["completed"] = done
	data["training"] = training
	return true
