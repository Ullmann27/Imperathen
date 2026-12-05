extends SceneTree
## The masters of the training yard and the roles of figures that go through
## their craft by themselves. Every move a role names is in the motion library
## and stays on the spot; the trainer is a named adult with his own figure and
## can show every move of every lesson; without that figure nobody stands in.
##
## Needs the private trainer figure and the private motion packs; a run
## without them fails, because nothing would be measured on a figure.
const Person = preload("res://scripts/visuals/village_person.gd")
const Roles = preload("res://scripts/visuals/role_performer.gd")
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
const Unlocks = preload("res://scripts/domain/move_unlocks.gd")
const Registry = preload("res://scripts/visuals/meshy_character_registry.gd")
const Cast = preload("res://scripts/visuals/adult_cast.gd")
const Target = preload("res://scripts/ui/lesson_target.gd")
const WANTED := ["trainer", "legionary_sword", "legionary_drill", "boxer", "archer", "guard", "officer", "messenger", "camp_hand"]

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _frames(count: int) -> void:
	for index in count:
		await process_frame


func _run() -> void:
	var roles: Dictionary = Roles.roles()
	var catalog: Dictionary = Library.catalog()
	for id: String in WANTED:
		_check(roles.has(id), "The role %s is defined" % id)
	for id: String in roles:
		var entry: Dictionary = roles[id]
		_check(not str(entry.get("title", "")).is_empty() and (entry.get("craft", []) as Array).size() >= 3 and not (entry.get("rest", []) as Array).is_empty() and not (entry.get("address", []) as Array).is_empty(), "%s has a title, a craft, a rest and a way to speak" % id)
		for group: String in ["craft", "rest", "address"]:
			for move: String in entry.get(group, []):
				var clip: Dictionary = catalog.get(move, {})
				_check(not clip.is_empty(), "%s: %s is in the motion library" % [id, move])
				var travel: Array = clip.get("root_travel_m", [0.0, 0.0])
				_check(absf(float(travel[1])) <= 0.35, "%s: %s ends where it began (%.2f m)" % [id, move, float(travel[1])])
	var taught := {}
	for set_id: String in Unlocks.sets():
		for move: String in Unlocks.sets()[set_id].moves:
			taught[move] = true
	for move: String in roles.trainer.craft:
		_check(taught.has(move), "The trainer goes through moves he teaches (%s)" % move)
	# A named adult is his own figure or nobody.
	var stranger := Person.new()
	root.add_child(stranger)
	_check(not stranger.configure_named_adult("nobody", 40) and not is_instance_valid(stranger.body), "An unknown named adult shows no figure")
	_check(Roles.attach(stranger, "no_such_role") == null, "An unknown role is not attached")
	stranger.queue_free()
	_check(str(Registry.OWNER_STORY.get("magister_titus", "")) == "story_titus" and not Registry.OWNER_STORY.has("titus"), "Titus the trainer has his own figure in the cast, apart from the carter Titus of the village")
	var target := Target.new()
	target.set_lesson({"set_id": "archery_basics", "lesson": 3, "attempt": 2, "gear": 1, "skill": 40, "since": 10.0}, 12.5)
	_check(target.mark().is_equal_approx(Unlocks.aim("archery_basics", 3, 2, 1, 40, 2.5)), "The target draws the mark where the rules put it")
	target.free()
	if not Cast.complete("magister_titus") or not Library.has_clip("archery_shot") or not ResourceLoader.exists(Library.PACK_PATH % str(catalog.archery_shot.pack)):
		_check(false, "The private trainer figure and the motion packs are installed (without them no figure is measured, so this run is no pass)")
		_finish()
		return
	var titus := Person.new()
	root.add_child(titus)
	_check(titus.configure_named_adult("magister_titus", 45) and titus.active_model_path.begins_with("res://assets/meshy/characters/story_titus_"), "Titus is shown as his own figure (%s)" % titus.active_model_path)
	_check(Cast.accepts("magister_titus", titus.active_model_path) and not Cast.accepts("severus", titus.active_model_path), "The cast accepts the figure for Titus alone")
	var shown := 0
	for move: String in taught:
		var can: bool = titus.can_play(move)
		if can:
			titus.cue(move)
			can = titus.clip == move and titus.animator.has_animation(move)
		shown += int(can)
		_check(can, "Titus can show %s" % move)
	var performer: Node = Roles.attach(titus, "trainer", 2)
	_check(performer != null, "Titus takes the trainer's role")
	titus.cue("idle")
	var seen := {}
	for step in 4000:
		performer._process(0.1)
		if titus.clip != "idle":
			seen[titus.clip] = true
			titus.cue("idle")
		if seen.size() >= 6:
			break
	var allowed: Array = (roles.trainer.craft as Array) + (roles.trainer.rest as Array)
	var strays := seen.keys().filter(func(move: String) -> bool: return move not in allowed)
	_check(seen.size() >= 6 and strays.is_empty(), "Left alone the trainer goes through his craft (%d moves, strays %s)" % [seen.size(), str(strays)])
	performer.held = true
	titus.cue("idle")
	for step in 200:
		performer._process(0.1)
	_check(titus.clip == "idle", "While he is directed the trainer does nothing by himself")
	_check(performer.show("archery_shot") and titus.clip == "archery_shot" and performer.shown() == "archery_shot", "Asked to, he shows a move at once")
	_check(not performer.show("no_such_move"), "He cannot show a move that does not exist")
	print("TRAINING_YARD_MEASURED moves_shown=%d of %d" % [shown, taught.size()])
	titus.queue_free()
	_finish()


func _finish() -> void:
	print("TRAINING_YARD_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("TRAINING_YARD_PASS" if failures.is_empty() else "TRAINING_YARD_FAIL")
	quit(0 if failures.is_empty() else 1)
