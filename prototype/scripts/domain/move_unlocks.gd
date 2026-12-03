extends RefCounted
## What a character has learned to do. Fighting, shooting, climbing and
## swimming moves are not there from the start. A set of moves is taught in a
## lesson at its place: the trainer shows each move, the pupil has a fixed
## number of attempts, and every attempt scores 0 to 10 rings by how close to
## the centre it lands. The lesson's sum decides: passed sets are learned, a
## good result hands out the next weapon of the discipline, which is stronger
## and harder to hold steady.
##
## Pure rules over the save data (`village.training`). The aim wanders by a
## fixed rule of the world clock, so the world model, not the picture, decides
## where an attempt lands; the picture shows the same rule.
const SETS_PATH := "res://assets/meshy/motions/move_sets.json"
const COMMAND_FIELDS := {"training_begin": ["set_id", "gear"], "training_attempt": [], "training_stop": []}
const VERSION := 1
## Where a set is taught: [x, z] in the village. A place that is not listed
## here is not built yet, and its sets cannot be practised.
const PLACES := {"palus": [0.0, -7.0], "archery_butt": [6.0, -4.5]}
const PLACE_NAMES := {"palus": "Übungspfahl", "archery_butt": "Bogenstand", "field": "Übungsfeld", "river": "Fluss"}
const PLACE_RADIUS := 3.0
const DISCIPLINES := {"fist": "Faustkampf", "sword": "Schwert", "bow": "Bogen", "body": "Körper"}
## Weapons of a discipline, lightest first. `sway` widens the wandering of the
## aim, `hold` is how many seconds the arm keeps it before tiring, `power` is
## what the weapon does when it lands. The heavy wooden sword of twice the
## weight follows Vegetius, Epitoma rei militaris 1,11.
const GEAR := {
	"bow": [
		{"name": "Übungsbogen", "sway": 1.0, "hold": 6.0, "power": 1},
		{"name": "Jagdbogen", "sway": 1.4, "hold": 4.5, "power": 2},
		{"name": "Kriegsbogen", "sway": 1.9, "hold": 3.2, "power": 3}],
	"sword": [
		{"name": "Holzschwert", "sway": 1.0, "hold": 6.0, "power": 1},
		{"name": "Schweres Übungsschwert", "sway": 1.4, "hold": 4.5, "power": 2},
		{"name": "Gladius", "sway": 1.8, "hold": 3.5, "power": 3}],
}
const BARE := {"name": "", "sway": 1.0, "hold": 6.0, "power": 1}
const RINGS := 10
## Seconds an attempt needs before it can be let go (drawing, winding up).
const READY_SECONDS := 0.8
## Share of the possible rings for a lesson to count, and for the two marks above.
const PASS_SHARE := 0.5
const GOOD_SHARE := 0.7
const MASTER_SHARE := 0.9
const GRADE_NAMES := {"": "nicht bestanden", "pass": "bestanden", "good": "gut", "master": "meisterlich"}
## How far the aim wanders for a beginner with the lightest weapon, in target
## radii, and the experience that halves it.
const BASE_SWAY := 0.8
const SKILL_HALF := 240.0
const CALM_FLOOR := 0.45
const SKILL_MAX := 100000
const LESSONS_MAX := 1000000

static var _sets: Dictionary = {}


static func sets() -> Dictionary:
	if _sets.is_empty() and FileAccess.file_exists(SETS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETS_PATH))
		if parsed is Dictionary:
			_sets = (parsed as Dictionary).get("training", {})
	return _sets


static func _entry(id: String) -> Dictionary:
	return sets().get(id, {})


static func _training(data: Dictionary) -> Dictionary:
	var village: Variant = data.get("village")
	if village is Dictionary and (village as Dictionary).get("training") is Dictionary:
		return (village as Dictionary).training
	return {}


static func _training_for_writing(data: Dictionary) -> Dictionary:
	if not data.village.get("training") is Dictionary:
		data.village["training"] = {"version": VERSION, "completed": [], "best": {}, "lessons": 0, "skill": {}, "gear": {}, "active": {}}
	return data.village.training


static func completed(data: Dictionary) -> Array:
	return (_training(data).get("completed", []) as Array).duplicate()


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
		for move: String in _entry(id).get("moves", []):
			if move not in known:
				known.append(move)
	return known


static func knows(data: Dictionary, move: String) -> bool:
	return move in moves(data)


static func attempts(id: String) -> int:
	return int(_entry(id).get("attempts", (_entry(id).get("moves", []) as Array).size()))


static func max_points(id: String) -> int:
	return attempts(id) * RINGS


static func best(data: Dictionary, id: String) -> int:
	return int((_training(data).get("best", {}) as Dictionary).get(id, -1))


static func skill(data: Dictionary, discipline: String) -> int:
	return int((_training(data).get("skill", {}) as Dictionary).get(discipline, 0))


## The heaviest weapon of a discipline the character has been handed.
static func gear(data: Dictionary, discipline: String) -> int:
	return int((_training(data).get("gear", {}) as Dictionary).get(discipline, 0))


static func gear_entry(discipline: String, tier: int) -> Dictionary:
	var list: Array = GEAR.get(discipline, [])
	return list[tier] if tier >= 0 and tier < list.size() else BARE


static func grade(id: String, points: int) -> String:
	var share := float(points) / maxf(1.0, float(max_points(id)))
	return "master" if share >= MASTER_SHARE else ("good" if share >= GOOD_SHARE else ("pass" if share >= PASS_SHARE else ""))


static func active(data: Dictionary) -> Dictionary:
	return (_training(data).get("active", {}) as Dictionary).duplicate(true)


## The move the trainer shows for an attempt of a set.
static func move_of(id: String, attempt: int) -> String:
	var list: Array = _entry(id).get("moves", [])
	return "" if list.is_empty() else str(list[attempt % list.size()])


static func place_built(id: String) -> bool:
	return PLACES.has(str(_entry(id).get("place", "")))


## Whether the character stands at the place where this set is taught.
static func at_place(data: Dictionary, id: String) -> bool:
	if not place_built(id):
		return false
	var position: Variant = (data.get("player", {}) as Dictionary).get("position")
	if not (position is Array) or (position as Array).size() != 3:
		return false
	var place: Array = PLACES[str(sets()[id].place)]
	return Vector2(float(position[0]) - float(place[0]), float(position[2]) - float(place[1])).length() <= PLACE_RADIUS


## Where the aim stands `seconds` into an attempt, in target radii from the
## centre. `lesson` is the count of lessons taken before this one, so no two
## lessons wander alike.
static func aim(id: String, lesson: int, attempt: int, tier: int, experience: int, seconds: float) -> Vector2:
	var weapon := gear_entry(str(_entry(id).get("discipline", "")), tier)
	var seed_value := absi(("%s|%d|%d" % [id, lesson, attempt]).hash())
	var first := float(seed_value % 997) / 997.0
	var second := float((seed_value / 997) % 991) / 991.0
	var third := float((seed_value / 988027) % 983) / 983.0
	var calm := maxf(CALM_FLOOR, 1.0 / (1.0 + float(experience) / SKILL_HALF))
	var tired := 1.0 + maxf(0.0, seconds - float(weapon.hold)) * 0.35
	var reach := BASE_SWAY * float(weapon.sway) * calm * tired
	var pace := 0.75 + 0.25 * float(weapon.sway)
	return Vector2(reach * sin(TAU * (0.37 * pace * seconds + first)) * (0.65 + 0.35 * sin(TAU * (0.11 * seconds + third))),
		reach * sin(TAU * (0.53 * pace * seconds + second)))


## Rings for a point that far from the centre: 10 in the middle, 0 off the target.
static func rings(point: Vector2) -> int:
	return clampi(RINGS - int(floor(point.length() * float(RINGS))), 0, RINGS)


static func validate_arguments(command: String, args: Dictionary) -> String:
	if not COMMAND_FIELDS.has(command):
		return "Unbekannter Übungsbefehl."
	if command != "training_begin":
		return ""
	if typeof(args.get("set_id")) != TYPE_STRING or not sets().has(args.set_id):
		return "Diese Übung gibt es nicht."
	if not _whole(args.get("gear"), 0, 2):
		return "Diese Übungswaffe gibt es nicht."
	return ""


## `seconds` is the world clock. The result of an attempt names its rings; the
## last attempt also carries the lesson's sum, its mark and what was won.
static func execute(data: Dictionary, command: String, args: Dictionary, seconds: float) -> Dictionary:
	var error := validate_arguments(command, args)
	if not error.is_empty():
		return {"ok": false, "message": error}
	match command:
		"training_begin": return _begin(data, str(args.set_id), int(args.gear), seconds)
		"training_attempt": return _attempt(data, seconds)
	var lesson := active(data)
	if lesson.is_empty():
		return {"ok": false, "message": "Du bist in keiner Lehrstunde."}
	_training_for_writing(data).active = {}
	return {"ok": true, "message": "Lehrstunde abgebrochen: %s." % str(_entry(str(lesson.set_id)).title), "stopped": true}


static func _begin(data: Dictionary, id: String, tier: int, seconds: float) -> Dictionary:
	var entry := _entry(id)
	var place_name := str(PLACE_NAMES.get(str(entry.place), entry.place))
	var discipline := str(entry.discipline)
	if not active(data).is_empty():
		return {"ok": false, "message": "Du bist schon in einer Lehrstunde."}
	if id not in completed(data) and id not in open_sets(data):
		var missing: Array = []
		for need: String in entry.get("needs", []):
			if need not in completed(data):
				missing.append(str(sets()[need].title))
		return {"ok": false, "message": "Dafür fehlt dir noch: %s." % ", ".join(missing)}
	if not place_built(id):
		return {"ok": false, "message": "Dafür gibt es im Dorf noch keinen Übungsort (%s)." % place_name}
	if not at_place(data, id):
		return {"ok": false, "message": "Das übst du hier nicht. Geh zum Übungsort: %s." % place_name}
	if tier >= (GEAR.get(discipline, [BARE]) as Array).size() or tier > gear(data, discipline):
		return {"ok": false, "message": "Diese Waffe hat dir der Ausbilder noch nicht gegeben."}
	if tier < int(entry.get("min_gear", 0)):
		return {"ok": false, "message": "Diese Lehrstunde verlangt: %s." % str(gear_entry(discipline, int(entry.min_gear)).name)}
	var training := _training_for_writing(data)
	training.active = {"set_id": id, "gear": tier, "attempt": 0, "marks": [], "since": seconds}
	return {"ok": true, "message": "%s · der Ausbilder zeigt dir die Bewegung. %d Versuche." % [str(entry.title), attempts(id)],
		"set_id": id, "move": move_of(id, 0), "begun": true}


static func _attempt(data: Dictionary, seconds: float) -> Dictionary:
	var lesson := active(data)
	if lesson.is_empty():
		return {"ok": false, "message": "Du bist in keiner Lehrstunde."}
	var id := str(lesson.set_id)
	var entry := _entry(id)
	var training := _training_for_writing(data)
	if not at_place(data, id):
		training.active = {}
		return {"ok": true, "message": "Du hast den Übungsort verlassen. Die Lehrstunde ist abgebrochen.", "stopped": true}
	var held := seconds - float(lesson.since)
	if held < READY_SECONDS:
		return {"ok": false, "message": "Noch nicht bereit."}
	var discipline := str(entry.discipline)
	var attempt := int(lesson.attempt)
	var point := aim(id, int(training.lessons), attempt, int(lesson.gear), skill(data, discipline), held)
	var scored := rings(point)
	var marks: Array = (lesson.marks as Array).duplicate()
	marks.append(scored)
	(training.skill as Dictionary)[discipline] = mini(SKILL_MAX, skill(data, discipline) + scored)
	var result := {"ok": true, "set_id": id, "move": move_of(id, attempt), "points": scored, "point": [point.x, point.y], "attempt": attempt + 1,
		"attempts": attempts(id), "finished": false}
	if attempt + 1 < attempts(id):
		training.active = {"set_id": id, "gear": int(lesson.gear), "attempt": attempt + 1, "marks": marks, "since": seconds}
		result["next_move"] = move_of(id, attempt + 1)
		result["message"] = "%s · %d Ringe. Versuch %d von %d." % [_verdict(scored), scored, attempt + 2, attempts(id)]
		return result
	var total := 0
	for mark: int in marks:
		total += mark
	var mark_name := grade(id, total)
	training.active = {}
	training.lessons = mini(LESSONS_MAX, int(training.lessons) + 1)
	(training.best as Dictionary)[id] = maxi(best(data, id), total)
	var learned := not mark_name.is_empty() and id not in (training.completed as Array)
	if learned:
		(training.completed as Array).append(id)
	var handed := ""
	var award := int(entry.get("awards_gear", 0))
	if mark_name in ["good", "master"] and award > gear(data, discipline) and int(lesson.gear) >= award - 1:
		(training.gear as Dictionary)[discipline] = award
		handed = str(gear_entry(discipline, award).name)
	result.merge({"finished": true, "total": total, "max": max_points(id), "grade": mark_name, "learned": learned, "handed": handed}, true)
	var text := "%s: %d von %d Ringen – %s." % [str(entry.title), total, max_points(id), str(GRADE_NAMES[mark_name])]
	if learned:
		text += " Gelernt."
	if not handed.is_empty():
		text += " Der Ausbilder gibt dir: %s – stärker, aber schwerer ruhig zu halten." % handed
	if mark_name.is_empty():
		text += " Für das Bestehen brauchst du %d." % int(ceil(float(max_points(id)) * PASS_SHARE))
	result["message"] = text
	return result


static func _verdict(scored: int) -> String:
	return "Mitte" if scored >= 10 else ("Guter Treffer" if scored >= 7 else ("Getroffen" if scored >= 4 else ("Am Rand" if scored >= 1 else "Daneben")))


## Empty when the stored training is sound (or absent: an older save).
static func validate(data: Dictionary) -> String:
	var village: Variant = data.get("village")
	if not (village is Dictionary) or not (village as Dictionary).has("training"):
		return ""
	var training: Variant = (village as Dictionary).training
	if not _keys(training, ["version", "completed", "best", "lessons", "skill", "gear", "active"]):
		return "Der Übungsstand ist unvollständig oder unbekannt."
	if not _whole(training.version, VERSION, VERSION) or not (training.completed is Array) or not (training.best is Dictionary) or not _whole(training.lessons, 0, LESSONS_MAX) \
			or not (training.skill is Dictionary) or not (training.gear is Dictionary) or not (training.active is Dictionary):
		return "Der Übungsstand hat eine unbekannte Fassung."
	for id: Variant in training.best:
		if typeof(id) != TYPE_STRING or not sets().has(id) or not _whole(training.best[id], 0, max_points(id)):
			return "Der Übungsstand enthält ein ungültiges Ergebnis."
	var done: Array = []
	for id: Variant in training.completed:
		if typeof(id) != TYPE_STRING or not sets().has(id) or id in done:
			return "Der Übungsstand nennt eine unbekannte oder doppelte Übung."
		for need: String in sets()[id].get("needs", []):
			if need not in done:
				return "Eine Übung ist ohne ihre Voraussetzung eingetragen."
		if not training.best.has(id) or grade(id, int(training.best[id])).is_empty():
			return "Eine Übung ist ohne bestandene Lehrstunde eingetragen."
		done.append(id)
	for discipline: Variant in training.skill:
		if typeof(discipline) != TYPE_STRING or not DISCIPLINES.has(discipline) or not _whole(training.skill[discipline], 0, SKILL_MAX):
			return "Der Übungsstand enthält eine ungültige Erfahrung."
	for discipline: Variant in training.gear:
		if typeof(discipline) != TYPE_STRING or not GEAR.has(discipline) or not _whole(training.gear[discipline], 1, (GEAR[discipline] as Array).size() - 1) \
				or not _handed(training, str(discipline), int(training.gear[discipline])):
			return "Der Übungsstand nennt eine Waffe, die nicht verdient wurde."
	var lesson: Dictionary = training.active
	if lesson.is_empty():
		return ""
	if not _keys(lesson, ["set_id", "gear", "attempt", "marks", "since"]) or typeof(lesson.set_id) != TYPE_STRING or not sets().has(lesson.set_id) or not (lesson.marks is Array):
		return "Die laufende Lehrstunde ist unvollständig oder unbekannt."
	var id := str(lesson.set_id)
	var discipline := str(_entry(id).discipline)
	if not _whole(lesson.attempt, 0, attempts(id) - 1) or (lesson.marks as Array).size() != int(lesson.attempt) \
			or not _whole(lesson.gear, int(_entry(id).get("min_gear", 0)), int((training.gear as Dictionary).get(discipline, 0))) \
			or typeof(lesson.since) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(lesson.since)) or float(lesson.since) < 0.0 or float(lesson.since) > float(data.get("world_seconds", 0.0)) \
			or (id not in done and id not in open_sets(data)):
		return "Die laufende Lehrstunde ist ungültig."
	for mark: Variant in lesson.marks:
		if not _whole(mark, 0, RINGS):
			return "Die laufende Lehrstunde enthält einen ungültigen Treffer."
	return ""


## A weapon tier is earned by a good lesson of a set that hands it out.
static func _handed(training: Dictionary, discipline: String, tier: int) -> bool:
	for step in range(1, tier + 1):
		var earned := false
		for id: String in sets():
			var entry := _entry(id)
			if str(entry.discipline) == discipline and int(entry.get("awards_gear", 0)) == step and training.best.has(id) \
					and grade(id, int(training.best[id])) in ["good", "master"]:
				earned = true
		if not earned:
			return false
	return true


## Whole numbers come back from a save file as floats.
static func restore_integers(data: Dictionary) -> void:
	var training := _training(data)
	if training.is_empty() or validate(data) != "":
		return
	training.version = int(training.version)
	training.lessons = int(training.lessons)
	for table: String in ["best", "skill", "gear"]:
		for key: String in training[table]:
			training[table][key] = int(training[table][key])
	if not (training.active as Dictionary).is_empty():
		training.active.gear = int(training.active.gear)
		training.active.attempt = int(training.active.attempt)
		for index in (training.active.marks as Array).size():
			training.active.marks[index] = int(training.active.marks[index])


## Everything the training list and the lesson display show.
static func view(data: Dictionary) -> Dictionary:
	var done := completed(data)
	var open := open_sets(data)
	var rows: Array = []
	for id: String in sets():
		var entry := _entry(id)
		var discipline := str(entry.discipline)
		var missing: Array = []
		for need: String in entry.get("needs", []):
			if need not in done:
				missing.append(str(sets()[need].title))
		var top := best(data, id)
		rows.append({"id": id, "title": str(entry.title), "discipline": discipline, "discipline_name": str(DISCIPLINES[discipline]),
			"place": str(PLACE_NAMES.get(str(entry.place), entry.place)), "place_built": place_built(id), "here": at_place(data, id),
			"state": "learned" if id in done else ("open" if id in open else "locked"), "missing": missing,
			"attempts": attempts(id), "max": max_points(id), "pass": int(ceil(float(max_points(id)) * PASS_SHARE)), "best": top,
			"grade": "" if top < 0 else grade(id, top), "grade_name": "" if top < 0 else str(GRADE_NAMES[grade(id, top)]),
			"moves": (entry.moves as Array).duplicate(), "min_gear": int(entry.get("min_gear", 0)),
			"gear": gear(data, discipline),
			"gear_ready": gear(data, discipline) >= int(entry.get("min_gear", 0)),
			"gear_name": str(gear_entry(discipline, gear(data, discipline)).name), "needs_gear_name": str(gear_entry(discipline, int(entry.get("min_gear", 0))).name)})
	var weapons := {}
	for discipline: String in GEAR:
		var list: Array = []
		for tier in (GEAR[discipline] as Array).size():
			var weapon: Dictionary = GEAR[discipline][tier]
			list.append({"tier": tier, "name": str(weapon.name), "power": int(weapon.power), "owned": tier <= gear(data, discipline)})
		weapons[discipline] = list
	var experience := {}
	for discipline: String in DISCIPLINES:
		experience[discipline] = skill(data, discipline)
	var lesson := active(data)
	if not lesson.is_empty():
		var id := str(lesson.set_id)
		var total := 0
		for mark: int in lesson.marks:
			total += mark
		lesson.merge({"title": str(_entry(id).title), "discipline": str(_entry(id).discipline), "attempts": attempts(id), "move": move_of(id, int(lesson.attempt)),
			"points": total, "max": max_points(id), "lesson": int(_training(data).lessons), "skill": skill(data, str(_entry(id).discipline)),
			"gear_name": str(gear_entry(str(_entry(id).discipline), int(lesson.gear)).name), "ready_seconds": READY_SECONDS})
	return {"sets": rows, "weapons": weapons, "skill": experience, "active": lesson, "moves": moves(data), "lessons": int(_training(data).get("lessons", 0))}


static func _keys(value: Variant, keys: Array) -> bool:
	return value is Dictionary and (value as Dictionary).size() == keys.size() and (value as Dictionary).has_all(keys)


static func _whole(value: Variant, minimum: int, maximum: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and floorf(float(value)) == float(value) and float(value) >= float(minimum) and float(value) <= float(maximum)
