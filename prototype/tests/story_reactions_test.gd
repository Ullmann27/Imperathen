extends SceneTree
## How a person takes a betrayal depends on what stood between the two before:
## a close friend is struck dumb, turns away and looks into a corner before
## the next feeling comes; someone who was only waiting for a reason flares up
## at once. The rules are pure; a figure then plays the beats with moves of
## the motion library.
##
## The figure part needs the private trainer figure and the motion packs; a
## run without them fails, because no figure would be measured. Headless
## measurement, no picture and no device evidence.
const Reactions = preload("res://scripts/domain/story_reactions.gd")
const Relations = preload("res://scripts/domain/actor_relations.gd")
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
const Person = preload("res://scripts/visuals/village_person.gd")
const Actor = preload("res://scripts/visuals/story_actor.gd")
const Cast = preload("res://scripts/visuals/adult_cast.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _graph(feelings: Dictionary) -> Dictionary:
	var graph: Dictionary = Relations.new_graph()
	if not feelings.is_empty():
		Relations.apply(graph, "hero", "friend", "test_history", 1, "history", feelings)
	return graph


func _feelings(result: Dictionary) -> Array:
	return (result.beats as Array).map(func(beat: Dictionary) -> String: return str(beat.feeling))


func _run() -> void:
	var catalog: Dictionary = Library.catalog()
	for move: String in Reactions.moves():
		_check(catalog.has(move), "The move %s is in the motion library" % move)
	# A friend of years, trusted and bound by loyalty.
	var close := _graph({"trust": 80.0, "loyalty": 60.0, "respect": 40.0})
	var before := JSON.stringify(close)
	var stunned: Dictionary = Reactions.betrayal(close, "hero", "friend", 1.0, 8.0)
	_check(str(stunned.temper) == "stunned", "A trusted friend's deceit stuns (%s)" % str(stunned.temper))
	var first: Dictionary = stunned.beats[0]
	_check(str(first.voice) == "silent" and str(first.move).is_empty() and str(first.face) == "keep" and str(first.feeling) == "numb", "First nothing: no word, no move, no turn")
	_check(float(first.seconds) >= 2.5 and float(first.seconds) <= 6.0, "The numbness lasts a few seconds (%.1f s)" % float(first.seconds))
	_check(str(stunned.beats[1].face) == "away" and str(stunned.beats[2].face) == "corner", "Then turning away and looking into a corner")
	_check((stunned.beats as Array).slice(0, 3).all(func(beat: Dictionary) -> bool: return str(beat.voice) == "silent"), "Not a word through all of that")
	_check(str(stunned.beats[-1].feeling) == "grief" and str(stunned.beats[-1].voice) == "low", "Only then the next feeling: grief, quietly, where loyalty binds")
	_check(float(stunned.speechless_seconds) >= 7.0, "A stunned person stays without words for long (%.1f s)" % float(stunned.speechless_seconds))
	_check(JSON.stringify(close) == before, "Reading a reaction changes no feeling")
	_check(JSON.stringify(Reactions.betrayal(close, "hero", "friend", 1.0, 8.0)) == JSON.stringify(stunned), "The same history gives the same reaction")
	var unbound: Dictionary = Reactions.betrayal(_graph({"trust": 85.0, "respect": 30.0}), "hero", "friend", 1.0, 8.0)
	_check(str(unbound.temper) == "stunned" and str(unbound.beats[-1].feeling) == "cold_anger", "Without loyalty or debt the next feeling is a cold anger")
	# Deeper trust, longer silence; a young friendship weighs less.
	var deep := float(Reactions.betrayal(_graph({"trust": 100.0, "loyalty": 100.0, "respect": 100.0}), "hero", "friend", 1.0, 8.0).beats[0].seconds)
	var fair := float(Reactions.betrayal(_graph({"trust": 60.0, "loyalty": 20.0}), "hero", "friend", 1.0, 8.0).beats[0].seconds)
	_check(deep > fair, "Deeper trust, longer numbness (%.1f s against %.1f s)" % [deep, fair])
	var young: Dictionary = Reactions.betrayal(close, "hero", "friend", 1.0, 0.5)
	_check(float(Reactions.bond(close, "hero", "friend", 0.5).warmth) < float(Reactions.bond(close, "hero", "friend", 8.0).warmth), "A friendship of months weighs less than one of years")
	_check(str(young.temper) in ["stunned", "shaken"], "A young friendship is hit, but less (%s)" % str(young.temper))
	var slight := float(Reactions.betrayal(close, "hero", "friend", 0.2, 8.0).beats[0].seconds)
	_check(slight < float(first.seconds), "A small lie numbs for a shorter time (%.1f s)" % slight)
	# Someone who was only waiting for a reason.
	var strained := _graph({"trust": -20.0, "grievance": 80.0})
	var outburst: Dictionary = Reactions.betrayal(strained, "hero", "friend", 1.0, 8.0)
	_check(str(outburst.temper) == "outburst", "With an old grievance the answer is an outburst (%s)" % str(outburst.temper))
	_check(float(outburst.speechless_seconds) <= 0.3, "It comes at once (%.2f s)" % float(outburst.speechless_seconds))
	var loud := (outburst.beats as Array).filter(func(beat: Dictionary) -> bool: return str(beat.voice) == "loud")
	_check(loud.size() >= 2 and loud.any(func(beat: Dictionary) -> bool: return str(beat.move) == "shouting_angrily"), "Loud, and shouting at the one who lied")
	_check(loud.all(func(beat: Dictionary) -> bool: return str(beat.face) == "speaker"), "Turned to them, not away")
	var cool: Dictionary = Reactions.betrayal(_graph({"trust": -10.0, "grievance": 10.0}), "hero", "friend", 0.4, 8.0)
	_check(str(cool.temper) == "outburst" and not _feelings(cool).has("rage"), "Little heat: angry, not raging")
	_check(str(Reactions.temper(_graph({"trust": 90.0, "loyalty": 50.0, "grievance": 70.0}), "hero", "friend")) == "outburst", "Even a friend flares up when an old grievance was waiting")
	# In between and strangers.
	var shaken: Dictionary = Reactions.betrayal(_graph({"trust": 35.0}), "hero", "friend", 1.0, 8.0)
	_check(str(shaken.temper) == "shaken" and float(shaken.beats[0].seconds) < float(first.seconds) and str(shaken.beats[-1].move) == "talk_with_hands_open", "A middling bond: a short pause, then the question why")
	var distant: Dictionary = Reactions.betrayal(_graph({}), "hero", "friend")
	_check(str(distant.temper) == "distant" and str(distant.beats[0].move) == "shrug", "A stranger's lie gets a shrug")
	for result: Dictionary in [stunned, unbound, outburst, cool, shaken, distant]:
		var clock := 0.0
		var ordered := true
		for beat: Dictionary in result.beats:
			ordered = ordered and is_equal_approx(float(beat.at), clock) and str(beat.face) in Reactions.FACES and str(beat.voice) in Reactions.VOICES
			clock += float(beat.seconds)
		_check(ordered and is_equal_approx(float(result.seconds), clock), "%s: the beats follow one another without a gap" % str(result.temper))
	# Table and fire.
	var table: Dictionary = Reactions.table_scene(["sit_down", "drink", "speak", "refuse", "rise", "to_hearth", "eat"])
	_check((table.beats as Array).size() == 6 and table.unknown == ["eat"], "A table scene keeps what the library can show and names what it cannot (%s)" % str(table.unknown))
	_check(str(table.beats[1].move) == "sit_and_drink" and str(table.beats[5].face) == "hearth" and str(table.beats[5].voice) == "low", "Drinking at table; talking half turned to the fire")
	# A figure plays it.
	if not Cast.complete("magister_titus") or not ResourceLoader.exists(Library.PACK_PATH % str(catalog.shouting_angrily.pack)):
		_check(false, "The private trainer figure and the motion packs are installed (without them no figure is measured, so this run is no pass)")
		_finish()
		return
	var holder := Node3D.new()
	root.add_child(holder)
	var titus := Person.new()
	holder.add_child(titus)
	_check(titus.configure_named_adult("magister_titus", 45), "Titus stands in as the one who is told")
	var speaker := Node3D.new()
	root.add_child(speaker)
	speaker.global_position = Vector3(0.0, 0.0, 3.0)
	var actor: Node = Actor.attach(titus)
	_check(actor != null and Actor.attach(titus) == actor, "A figure takes one story part")
	var marks := {"speaker": speaker, "hearth": Vector3(-4.0, 0.0, 0.0)}
	var seen: Array = []
	actor.beat_started.connect(func(_index: int, beat: Dictionary) -> void: seen.append(str(beat.feeling)))
	var ended := [false]
	actor.finished.connect(func() -> void: ended[0] = true)
	actor.perform(stunned.beats, marks)
	_check(actor.playing() and actor.speechless() and titus.clip == "idle", "Stunned: he stands, plays no move and cannot speak")
	var start_heading: float = actor.body.global_rotation.y
	for step in int(float(first.seconds) / 0.05) - 2:
		actor._process(0.05)
	_check(actor.index == 0 and is_equal_approx(actor.body.global_rotation.y, start_heading), "For those seconds he does not move from the spot or turn")
	while actor.index < 2 and actor.playing():
		actor._process(0.05)
	var away := wrapf(actor.body.global_rotation.y - atan2(-speaker.global_position.x, -speaker.global_position.z), -PI, PI)
	_check(absf(away) < 0.15, "Then he has turned his back on the speaker (%.2f rad off)" % away)
	while actor.index < 3 and actor.playing():
		actor._process(0.05)
	var corner := absf(wrapf(actor.body.global_rotation.y - atan2(-speaker.global_position.x, -speaker.global_position.z), -PI, PI))
	_check(corner > 0.5 and corner < 0.9 and actor.feeling() == "grief", "He has looked into a corner, away and to the side (%.2f rad), before grief comes" % corner)
	_check(titus.clip == "talk_with_right_hand_open" and not actor.speechless(), "Now he speaks again, quietly (%s)" % titus.clip)
	for step in 400:
		if not actor.playing():
			break
		actor._process(0.05)
	_check(ended[0] and not actor.playing() and seen == _feelings(stunned), "The part ends after its last beat (%s)" % str(seen))
	actor.body.global_rotation.y = 2.0
	actor.perform(outburst.beats, marks)
	for step in 40:
		actor._process(0.05)
	_check(titus.clip in ["angry_ground_stomp", "shouting_angrily"] and not actor.speechless(), "Outburst: within two seconds he is shouting (%s)" % titus.clip)
	var facing := absf(wrapf(actor.body.global_rotation.y - atan2(speaker.global_position.x, speaker.global_position.z), -PI, PI))
	_check(facing < 0.15, "And has turned on the speaker (%.2f rad off)" % facing)
	actor.stop()
	actor.perform(table.beats, marks)
	_check(titus.clip == "stand_to_sit_transition_male", "At table he sits down first (%s)" % titus.clip)
	for step in 4000:
		if actor.index >= 5 or not actor.playing():
			break
		actor._process(0.05)
	for step in 30:
		actor._process(0.05)
	var to_fire := absf(wrapf(actor.body.global_rotation.y - atan2(-4.0, 0.0), -PI, PI))
	_check(actor.index == 5 and titus.clip == "talk_with_left_hand_on_hip" and to_fire < 0.2, "At the end he talks on, turned to the fire (%s, %.2f rad off)" % [titus.clip, to_fire])
	actor.stop()
	holder.queue_free()
	speaker.queue_free()
	_finish()


func _finish() -> void:
	print("STORY_REACTIONS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("STORY_REACTIONS_PASS" if failures.is_empty() else "STORY_REACTIONS_FAIL")
	quit(0 if failures.is_empty() else 1)
