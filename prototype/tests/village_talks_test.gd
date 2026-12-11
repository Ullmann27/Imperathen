extends SceneTree
## Residents talk with each other and the player can join in.
##
## Checks the texts, the rule for who is talking (mutual choice, reach,
## visibility), the lines shown above the speaker in turn, the offer to join
## near the pair, the answers, and in the real village that the interaction
## key joins a conversation of two real residents without changing the saved
## relationships. Headless; the look of the labels is not judged here and it
## is no device evidence.
const Talks = preload("res://scripts/world/village/village_talks.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const World = preload("res://scripts/world/game_world.gd")
const Main = preload("res://scripts/main.gd")
const UI = preload("res://scripts/ui/game_ui.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Isolated test account required.")
		quit(2)
		return
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL: " + description)


func _finish() -> void:
	print("VILLAGE_TALKS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("VILLAGE_TALKS_PASS" if failures.is_empty() else "VILLAGE_TALKS_FAIL")
	quit(0 if failures.is_empty() else 1)


func _run() -> void:
	# The texts.
	var topics: Array = Talks.data().get("topics", [])
	_check(topics.size() >= 8, "At least eight topics are written (%d)" % topics.size())
	var ids := {}
	for entry: Dictionary in topics:
		ids[str(entry.id)] = true
		var lines: Array = entry.get("lines", [])
		var alternating := lines.size() >= 4
		for index in lines.size():
			if int(lines[index][0]) != index % 2 or str(lines[index][1]).strip_edges().is_empty():
				alternating = false
		_check(alternating, "%s: at least four lines, the two speak in turn" % entry.id)
		var replies: Array = entry.get("replies", [])
		var reply_ids := {}
		var sides := {}
		for reply: Dictionary in replies:
			reply_ids[str(reply.id)] = true
			sides[int(reply.who)] = true
		_check(replies.size() == 3 and reply_ids.size() == 3 and sides.size() == 2, "%s: three different answers, and each of the two answers one of them" % entry.id)
		_check(not str(entry.get("prompt", "")).is_empty(), "%s: says how the two take the player in" % entry.id)
	_check(ids.size() == topics.size(), "Every topic has its own id")
	_check(Talks.day_part(7.0) == "morning" and Talks.day_part(13.0) == "day" and Talks.day_part(19.0) == "evening", "The day has three parts")
	var evening := {}
	for meeting in 40:
		evening[Talks.topic_for("a|b", 19.5, meeting)] = true
	_check(evening.has("evening_news") and not evening.has("bread_price") and evening.size() >= 3, "In the evening they take evening topics, and not always the same one (%s)" % str(evening.keys()))

	# Who is talking.
	var first := Node3D.new()
	var second := Node3D.new()
	var third := Node3D.new()
	for node: Node3D in [first, second, third]:
		root.add_child(node)
	first.global_position = Vector3(0, 0, 0)
	second.global_position = Vector3(1.2, 0, 0)
	third.global_position = Vector3(0.6, 0, 1.0)
	var actors := {"gaius": first, "felix": second, "octavia": third}
	var mutual := {"gaius": {"activity": "socialize", "partner": "felix"}, "felix": {"activity": "socialize", "partner": "gaius"}, "octavia": {"activity": "socialize", "partner": "gaius"}}
	_check(Talks.talking_pairs(actors, mutual) == [["felix", "gaius"]], "Two who chose each other talk; a third who only wants to is not part of it")
	_check(Talks.talking_pairs(actors, {"gaius": mutual.gaius, "felix": {"activity": "work", "partner": ""}}).is_empty(), "One-sided company is no conversation")
	second.global_position = Vector3(3.0, 0, 0)
	_check(Talks.talking_pairs(actors, mutual).is_empty(), "Out of reach they do not talk")
	second.global_position = Vector3(1.2, 0, 0)
	second.visible = false
	_check(Talks.talking_pairs(actors, mutual).is_empty(), "A resident who is not shown does not talk")
	second.visible = true

	# What the player reads and when he may join.
	var talks := Talks.new()
	root.add_child(talks)
	var far := talks.update(actors, mutual, Vector3(0.6, 0, 20.0), 100.0, 9.0, true)
	_check(far.is_empty() and first.get_node_or_null("Talk") == null and second.get_node_or_null("Talk") == null, "From afar nothing is shown and nothing is offered")
	var heard := talks.update(actors, mutual, Vector3(0.6, 0, 5.0), 100.2, 9.0, true)
	var topic_id := str(talks.active_pairs().values()[0].topic)
	var lines: Array = Talks.topic(topic_id).lines
	var label_a := second.get_node_or_null("Talk") as Label3D
	_check(heard.is_empty() and label_a != null and label_a.visible and label_a.text == str(lines[0][1]), "Within earshot the first speaker's line stands above him, and joining is not yet offered")
	_check(first.get_node_or_null("Talk") == null or not (first.get_node("Talk") as Label3D).visible, "The listener says nothing meanwhile")
	var offer := talks.update(actors, mutual, Vector3(0.6, 0, 2.0), 100.2 + Talks.LINE_SECONDS, 9.0, true)
	var label_b := first.get_node_or_null("Talk") as Label3D
	_check(label_b != null and label_b.visible and label_b.text == str(lines[1][1]) and not label_a.visible, "Then the other answers and the first is silent")
	_check(offer.get("topic", "") == topic_id and [offer.get("a"), offer.get("b")] == ["felix", "gaius"], "Close to the two the player is offered to join this conversation")
	var prompt := talks.get_node_or_null("JoinPrompt") as Label3D
	_check(prompt != null and prompt.visible and prompt.text == Talks.PROMPT, "The prompt to join stands between them")
	_check(talks.spoken.size() == 2 and str(talks.spoken[0].speaker) == "felix" and str(talks.spoken[1].speaker) == "gaius", "Each line is spoken once, in turn")
	var ended := talks.update(actors, {"gaius": {"activity": "work", "partner": ""}, "felix": mutual.felix}, Vector3(0.6, 0, 2.0), 110.0, 9.0, true)
	_check(ended.is_empty() and not label_a.visible and not label_b.visible and not prompt.visible and talks.active_pairs().is_empty(), "When one turns to his work the conversation ends and nothing stays in the air")
	talks.update(actors, mutual, Vector3(0.6, 0, 2.0), 120.0, 9.0, true)
	var off := talks.update(actors, mutual, Vector3(0.6, 0, 2.0), 121.0, 9.0, false)
	_check(off.is_empty() and talks.active_pairs().is_empty(), "Outside play nothing is said")

	# Joining and the answer.
	var dialog := Talks.join_offer("road_wagons", "Gaius", "Felix")
	_check(str(dialog.title) == "Gaius und Felix" and str(dialog.text).contains("Gaius: »Zwei Wagen") and str(dialog.text).contains("Felix: »Die Straße") and (dialog.replies as Array).size() == 3, "Joining shows what the two said, by name, and three things to answer")
	var said := Talks.answer("road_wagons", "ask", "Gaius", "Felix")
	_check(str(said.speaker) == "Felix" and str(said.text).contains("Furt"), "The one who is asked answers")
	_check(Talks.answer("road_wagons", "nothing", "Gaius", "Felix").is_empty() and Talks.join_offer("no_topic", "A", "B").is_empty(), "An unknown answer or topic gives nothing")
	for node: Node in [first, second, third, talks]:
		node.queue_free()

	# The real village: two real residents, the real interaction key.
	var model := Model.new()
	model.new_game("italia", true, true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	await physics_frame
	await physics_frame
	var residents: Dictionary = world.village_life_world.actors
	# The person the story currently sends the player to keeps her own
	# conversation; the pair is taken from the other residents.
	var wanted: String = world._objective_villager()
	var pair_ids: Array[String] = []
	for id: String in ["cassia", "aurelia", "severus", "silvanus", "julia", "gaius", "felix", "octavia"]:
		if id != wanted and residents.has(id) and model.data.village.behavior.people.has(id) and pair_ids.size() < 2:
			pair_ids.append(id)
	if pair_ids.size() < 2:
		_check(false, "The real village creates two residents besides the one the story asks for (%s)" % str(residents.keys()))
		_finish()
		return
	pair_ids.sort()
	var one := residents[pair_ids[0]] as Node3D
	var other := residents[pair_ids[1]] as Node3D
	one.visible = true
	other.visible = true
	one.position = Vector3(110.0, 0.0, 110.0)
	other.position = Vector3(111.2, 0.0, 110.0)
	for pair: Array in [pair_ids, [pair_ids[1], pair_ids[0]]]:
		model.data.village.behavior.people[pair[0]].activity = "socialize"
		model.data.village.behavior.people[pair[0]].partner = pair[1]
	world._player.position = Vector3(110.6, 0.0, 111.6)
	var social_before := JSON.stringify(model.data.village.social)
	var memory_before := JSON.stringify(model.data.village.behavior.social)
	var money_before := int(model.data.resources.denarii)
	world._state = model.data
	world._mode = "person"
	world._update_village_talks()
	var real_offer: Dictionary = world.talk_offer()
	var resident_a: Node3D = one.get_node("Figure")
	var resident_b: Node3D = other.get_node("Figure")
	world._animation_time += 2.0
	world._update_village_talks()
	resident_a._physics_process(1.0/60)
	resident_b._physics_process(1.0/60)
	_check(resident_a._social_focus.target() == resident_b and resident_b._social_focus.target() == resident_a, "Both original residents attend to each other before the player joins")
	var a_take: String = resident_a._dialog_performance.last_source
	var b_take: String = resident_b._dialog_performance.last_source
	print("VILLAGE_TAKES ", pair_ids[0],"=",a_take," ",pair_ids[1],"=",b_take," held=",resident_a._resident_prop_kind,"/",resident_b._resident_prop_kind)
	_check(not a_take.is_empty() or not b_take.is_empty(), "An available original upper body responds to the social line")

	_check([real_offer.get("a"), real_offer.get("b")] == [pair_ids[0], pair_ids[1]] and not str(real_offer.get("topic", "")).is_empty(), "In the real village the two residents talk and the player beside them may join (%s, %s)" % [str(pair_ids), str(real_offer.keys())])
	var asked: Array = []
	world.action_requested.connect(func(action: String, payload: Dictionary) -> void: asked.append([action, payload]))
	world._interact()
	_check(asked.size() == 1 and asked[0][0] == "village_talk_join" and asked[0][1].get("topic", "") == real_offer.get("topic", "x"), "The interaction key joins their conversation (%s)" % str(asked))
	# What the game shows for it: the real dialog with the three answers.
	var ui := UI.new()
	root.add_child(ui)
	await process_frame
	var session := Main.new()
	session.model = model
	session.ui = ui
	session.world = world
	session.screen = "playing"
	session._on_world_action("village_talk_join", asked[0][1] if asked.size() == 1 else real_offer)
	var shown: Dictionary = ui._dialog_data
	var labels: Array = []
	for choice: Dictionary in shown.get("choices", []):
		labels.append(str(choice.label))
	var written: Dictionary = Talks.topic(str(real_offer.get("topic", "")))
	_check(session.screen == "dialog" and str(shown.get("text", "")).contains(str(written.lines[0][1])) and labels.size() == 4 and labels[3] == "Zuhören und weitergehen", "The game opens their conversation with three answers and the way to only listen (%s)" % str(labels))
	_check(str(shown.get("title", "")) == "%s und %s" % [session._village_talk_name(pair_ids[0]), session._village_talk_name(pair_ids[1])] and not str(shown.get("title", "")).contains(pair_ids[0]), "The two are named as the village knows them (%s)" % str(shown.get("title", "")))
	session._on_ui_action("village_talk_reply", {"reply": "ask"})
	var reply: Dictionary = ui._dialog_data
	var asked_reply: Dictionary = {}
	for entry: Dictionary in written.replies:
		if str(entry.id) == "ask":
			asked_reply = entry
	_check(str(reply.get("text", "")) == str(asked_reply.get("answer", "x")) and str(reply.get("title", "")) == session._village_talk_name(pair_ids[int(asked_reply.get("who", 0))]) and (reply.get("choices", []) as Array).size() == 1, "The one who is asked answers in the game's dialog (%s)" % str(reply.get("title", "")))
	_check(session._village_talk.is_empty(), "After the answer the conversation is over for the player")
	session.free()
	ui.queue_free()
	world._player.position = Vector3(110.6, 0.0, 130.0)
	world._update_village_talks()
	_check(world.talk_offer().is_empty(), "Away from them there is nothing to join")
	_check(JSON.stringify(model.data.village.social) == social_before and JSON.stringify(model.data.village.behavior.social) == memory_before and int(model.data.resources.denarii) == money_before, "Listening and joining change neither trust, memory nor money")
	_finish()
