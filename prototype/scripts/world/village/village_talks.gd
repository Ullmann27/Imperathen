extends Node3D
## Residents who chose each other's company talk, and the player may join in.
##
## Two residents count as talking under the rule the social memory uses: both
## decided to socialise with the other and stand within reach. Near them the
## player reads what they say, line by line above the speaker, and can step in
## and answer. Presentation only: it reads the saved behaviour intent and never
## credits social memory, trust, goods or quest progress. Texts live in
## res://assets/village/talks/village_talks.json (text only, no recordings).

const PATH := "res://assets/village/talks/village_talks.json"
const PAIR_RANGE := 1.6
## The player reads a conversation from here ...
const HEAR_RANGE := 7.0
## ... and may join it from here (to the point between the two).
const JOIN_RANGE := 3.0
const LINE_SECONDS := 3.8
## Above the 2.05 m nameplate, like the short calls of the residents.
const HEIGHT := 2.32
const PROMPT := "E · Mitreden"
static var _data: Dictionary = {}
var _pairs: Dictionary = {}
var _performers: Dictionary = {}
var _prompt: Label3D
var spoken: Array[Dictionary] = []


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary and parsed.get("format") == "imperathen-village-talks":
			_data = parsed
	return _data


static func topic(id: String) -> Dictionary:
	for entry: Dictionary in data().get("topics", []):
		if str(entry.id) == id:
			return entry
	return {}


static func pair_key(first: String, second: String) -> String:
	return first + "|" + second if first < second else second + "|" + first


static func day_part(hour: float) -> String:
	return "morning" if hour < 11.0 else "evening" if hour >= 17.0 else "day"


static func stable_seed(text: String) -> int:
	var result := 2166136261
	for byte in text.to_utf8_buffer():
		result = ((result ^ int(byte)) * 16777619) & 0x7fffffff
	return result


## The topic two residents take up at this hour; the same pair returns to a
## different one each time they meet.
static func topic_for(key: String, hour: float, meeting: int) -> String:
	var part := day_part(hour)
	var fitting: Array = []
	for entry: Dictionary in data().get("topics", []):
		var when: Array = entry.get("when", ["any"])
		if "any" in when or part in when:
			fitting.append(str(entry.id))
	if fitting.is_empty():
		return ""
	return fitting[stable_seed(key + ":" + str(meeting)) % fitting.size()]


## Residents who talk with each other right now: mutual choice and reach.
static func talking_pairs(actors: Dictionary, intents: Dictionary) -> Array:
	var result: Array = []
	var ids: Array = intents.keys()
	ids.sort()
	for id: String in ids:
		var intent: Dictionary = intents[id]
		var other := str(intent.get("partner", ""))
		if id >= other or str(intent.get("activity", "")) != "socialize" or not intents.has(other):
			continue
		var back: Dictionary = intents[other]
		if str(back.get("activity", "")) != "socialize" or str(back.get("partner", "")) != id:
			continue
		var first: Node3D = actors.get(id)
		var second: Node3D = actors.get(other)
		if not is_instance_valid(first) or not is_instance_valid(second) or not first.visible or not second.visible:
			continue
		var gap := first.global_position - second.global_position
		if Vector2(gap.x, gap.z).length() > PAIR_RANGE or absf(gap.y) > 1.2:
			continue
		result.append([id, other])
	return result


## What the player is offered on joining: what was said and what to answer.
static func join_offer(topic_id: String, first_name: String, second_name: String) -> Dictionary:
	var entry := topic(topic_id)
	if entry.is_empty():
		return {}
	var names := [first_name, second_name]
	var heard: Array = []
	for line: Array in entry.lines:
		heard.append("%s: »%s«" % [names[int(line[0])], str(line[1])])
	var replies: Array = []
	for reply: Dictionary in entry.replies:
		replies.append({"id": str(reply.id), "label": str(reply.label)})
	return {"title": "%s und %s" % names, "text": "\n".join(heard) + "\n\n" + str(entry.prompt), "replies": replies}


## The answer one of the two gives to what the player said.
static func answer(topic_id: String, reply_id: String, first_name: String, second_name: String) -> Dictionary:
	for reply: Dictionary in topic(topic_id).get("replies", []):
		if str(reply.id) == reply_id:
			var who := int(reply.who)
			return {"speaker": [first_name, second_name][who], "who": who, "text": str(reply.answer)}
	return {}


## Called each frame with the visible residents, their behaviour intents, the
## player's place and the hour. Returns the pair the player may join, or {}.
func update(actors: Dictionary, intents: Dictionary, player: Vector3, now: float, hour: float, enabled: bool) -> Dictionary:
	var current := {}
	if enabled and player.is_finite():
		for pair: Array in talking_pairs(actors, intents):
			current[pair_key(pair[0], pair[1])] = pair
	for key: String in _pairs.keys():
		if not current.has(key):
			_hide(actors, _pairs[key])
			_pairs.erase(key)
	var offer := {}
	var nearest := JOIN_RANGE
	for key: String in current:
		var pair: Array = current[key]
		var first: Node3D = actors[pair[0]]
		var second: Node3D = actors[pair[1]]
		var middle := (first.global_position + second.global_position) * 0.5
		var distance := Vector2(player.x - middle.x, player.z - middle.z).length()
		if not _pairs.has(key):
			var meeting := int(now / 60.0)
			_pairs[key] = {"a": pair[0], "b": pair[1], "since": now, "topic": topic_for(key, hour, meeting), "line": -1}
		var talk: Dictionary = _pairs[key]
		var lines: Array = topic(str(talk.topic)).get("lines", [])
		if lines.is_empty() or distance > HEAR_RANGE:
			_hide(actors, talk)
			talk.line = -1
			continue
		var index := int((now - float(talk.since)) / LINE_SECONDS) % lines.size()
		var line: Array = lines[index]
		var speaker: String = talk.a if int(line[0]) == 0 else talk.b
		var listener: String = talk.b if int(line[0]) == 0 else talk.a
		var line_time := fposmod(now - float(talk.since), LINE_SECONDS)
		# The bodies keep the conversation's clock: their Meshy talk and stance
		# run on through the lines instead of starting over with each one.
		var talk_time := now - float(talk.since)
		_act(speaker, actors[speaker], actors[listener], true, talk.topic, line_time, talk_time)
		_act(listener, actors[listener], actors[speaker], false, talk.topic, line_time, talk_time)
		if index != int(talk.line):
			talk.line = index
			_say(actors[speaker], str(line[1]))
			_silence(actors[listener])
			spoken.append({"pair": key, "speaker": speaker, "topic": talk.topic, "text": str(line[1]), "at": now})
			if spoken.size() > 24:
				spoken.pop_front()
		if distance <= nearest:
			nearest = distance
			offer = {"a": talk.a, "b": talk.b, "topic": talk.topic, "middle": middle}
	_show_prompt(offer)
	return offer


func active_pairs() -> Dictionary:
	return _pairs.duplicate(true)


func _act(id: String, participant: Node3D, other: Node3D, speaking: bool, cue: String, seconds: float, body_seconds: float) -> void:
	var actor := participant.get_node_or_null("Figure")
	var partner := other.get_node_or_null("Figure")
	if not is_instance_valid(partner) or not is_instance_valid(actor) or not actor.has_method("sample_dialogue_performance"):
		return
	if not actor.shown() or not partner.shown():
		return
	if not _performers.has(id):
		_performers[id] = [weakref(actor), weakref(partner)]
		actor.set_gaze_target(partner, false)
	actor.sample_dialogue_performance(speaking, cue, seconds, LINE_SECONDS, body_seconds)


func _say(actor: Node3D, text: String) -> void:
	var label := actor.get_node_or_null("Talk") as Label3D
	if label == null:
		label = Label3D.new()
		label.name = "Talk"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = .0021
		label.font_size = 30
		label.outline_size = 9
		label.modulate = Color("f4ead2")
		label.outline_modulate = Color(0.12, 0.09, 0.06, 0.85)
		label.width = 520.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.position = Vector3(0, HEIGHT, 0)
		label.visibility_range_end = HEAR_RANGE + 2.0
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(label)
	label.text = text
	label.visible = true


func _silence(actor: Node3D) -> void:
	var label := actor.get_node_or_null("Talk") as Label3D if is_instance_valid(actor) else null
	if label != null:
		label.visible = false


func _hide(actors: Dictionary, talk: Dictionary) -> void:
	for id: String in [str(talk.get("a", "")), str(talk.get("b", ""))]:
		var body: Node3D = actors.get(id)
		_silence(body)
		if not _performers.has(id):
			continue
		var record: Array = _performers[id]
		var actor: Node3D = record[0].get_ref()
		if is_instance_valid(actor) and actor._social_focus.partner == record[1].get_ref():
			actor.clear_gaze_target()
			if actor._posed and actor.clip in ["idle", "talk"]:
				actor.drive(actor.speed)
		_performers.erase(id)


func _show_prompt(offer: Dictionary) -> void:
	if offer.is_empty():
		if is_instance_valid(_prompt):
			_prompt.visible = false
		return
	if not is_instance_valid(_prompt):
		_prompt = Label3D.new()
		_prompt.name = "JoinPrompt"
		_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_prompt.pixel_size = .0024
		_prompt.font_size = 26
		_prompt.outline_size = 8
		_prompt.modulate = Color(0.97, 0.84, 0.58)
		_prompt.outline_modulate = Color(0.12, 0.09, 0.06, 0.85)
		_prompt.text = PROMPT
		_prompt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_prompt)
	_prompt.global_position = (offer.middle as Vector3) + Vector3(0, 1.25, 0)
	_prompt.visible = true
