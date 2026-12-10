extends SceneTree
## The combat cast's own Meshy reactions take turns per blow and fall, and a
## fall never lands in a wall (village_person.gd COMBAT_REACTIONS).

const Person := preload("res://scripts/visuals/village_person.gd")
var checks := 0
var failures: Array[String] = []
var stage: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	for origin: String in ["italia", "germania"]:
		await _check_figure(origin)
	for failure: String in failures:
		printerr("FAIL: " + failure)
	print("COMBAT_REACTIONS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("COMBAT_REACTIONS_PASS" if failures.is_empty() else "COMBAT_REACTIONS_FAIL")
	quit(0 if failures.is_empty() else 1)


func _figure(origin: String, at: Vector3):
	var person := Person.new()
	person.name = "Fighter_" + origin
	stage.add_child(person)
	person.position = at
	person.set_process(false)
	person.configure("enemy", origin, 32)
	return person


func _check_figure(origin: String) -> void:
	var person = _figure(origin, Vector3.ZERO)
	var id: String = origin + " " + str(person.active_model_path).get_file()
	_check(person.active_model_path.begins_with(Person.COMBAT_CAST_FILES), origin + " enemy wears a combat cast figure (" + person.active_model_path + ")")
	if not person.active_model_path.begins_with(Person.COMBAT_CAST_FILES):
		return
	# Blows: both in-place clips of the figure's own file, in turn.
	var hits: Array[String] = []
	for blow in 4:
		person.cue("hit")
		hits.append(person._file_clip)
		person.cancel_action()
	_check(hits.has("hit") and hits.has("hit_reaction_b"), id + " takes both own hit clips in turn: " + str(hits))
	_check(not hits.has("hit_reaction"), id + " never takes the sideways-drifting hit_reaction")
	for index in hits.size() - 1:
		_check(hits[index] != hits[index + 1], id + " never repeats a hit clip on the next blow: " + str(hits))
	for name: String in Person.COMBAT_REACTIONS.hit:
		_check(person.fall_drift(name).length() < .05, id + " hit clip stays in place: " + name + " " + str(person.fall_drift(name)))
	# A blow lasts its own clip once; the end of it does not chain the next one.
	person.cue("hit")
	var first: String = person._file_clip
	person.set_process(true)
	for frame in 40:
		person._process(1.0 / 30.0)
	_check(person._file_clip == first or person.clip != "hit", id + " a blow plays one reaction, not two in a row")
	person.set_process(false)
	person.cancel_action()
	# Falls in open ground: all three own falls in turn, each landing lying.
	var falls: Array[String] = []
	for fall in 2:
		person.cue("death")
		falls.append(person._file_clip)
		person.cancel_action()
	falls.sort()
	_check(falls.has("death") and falls.has("dying_backwards"), id + " open ground takes every own fall in turn: " + str(falls))
	for name: String in Person.COMBAT_REACTIONS.death:
		_check(person.fall_drift(name).length() > .5 and person.fall_drift(name).length() < 1.0, id + " fall clip lands as measured: " + name + " " + str(person.fall_drift(name)))
	# No reaction may make the body jump on its first frame (knock_down's
	# root starts 1.4 m off its rest place and stays out).
	for action: String in Person.COMBAT_REACTIONS:
		for name: String in Person.COMBAT_REACTIONS[action]:
			_check(person.root_offset(name, 0.0).length() < Person.REACTION_START_LIMIT, id + " " + name + " starts at the body: " + str(person.root_offset(name, 0.0)))
	_check(person.root_offset("knock_down", 0.0).length() > 1.0, id + " knock_down still starts away from the body, so it stays out")
	# A wall right behind the figure: no backward fall may be chosen.
	var back: Vector3 = person.fall_drift("dying_backwards").normalized()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 2.5, .2)
	shape.shape = box
	wall.add_child(shape)
	stage.add_child(wall)
	wall.global_transform = Transform3D(Basis.looking_at(back, Vector3.UP), person.global_position + back * .7 + Vector3.UP * 1.25)
	await physics_frame
	await physics_frame
	_check(not person._fall_has_room("dying_backwards"), id + " the wall 0.7 m behind blocks the backward fall")
	_check(person._fall_has_room("death"), id + " the forward fall keeps its room in front")
	var walled: Array[String] = []
	for fall in 4:
		person.cue("death")
		walled.append(person._file_clip)
		person.cancel_action()
	_check(walled.count("death") == walled.size(), id + " with a wall behind every fall goes forward: " + str(walled))
	wall.queue_free()
	person.queue_free()
	await process_frame
