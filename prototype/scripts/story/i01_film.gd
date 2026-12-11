extends RefCounted
## I-01 in-engine films (Klasse B, HB S. 22–29). Pure functions of the saved
## state: every rebuild after a choice, suspend or reload yields the same beats.
## A film never commits anything by itself; choice beats name the childhood
## action they await (AwaitChoice), and skipping stops at an open choice.
## Exact recordings are resolved by the production dialogue player. The
## subtitle and line id remain authoritative even before voice acceptance.

const I01 = preload("res://scripts/story/i01_three_cups.gd")
const VoiceLines = preload("res://scripts/audio/voice_lines.gd")
const VID_A := "childhood_home"
const VID_B := "i01_vid_b"
const CHAPTER := "Kapitel I · Die drei Becher"
const LOCATION := "Valdora · Familienhaus · Frühjahr 58 v. Chr."
const SPEAKERS := {"julia":["Julia", "Deine Mutter"], "silvanus":["Silvanus", "Dein Vater"], "marcus":["Marcus", "Nachbarsjunge"], "chronik":["Chronik", "Ein Morgen in Valdora"], "player":["Du", "Zwölf Jahre"]}


static func _beat(id: String, shot_id: String, line_id: String, minimum: float, actor_id := "", override := {}) -> Dictionary:
	var line: Dictionary = I01.line(line_id)
	var speaker_id := str(override.get("speaker_id", line.get("speaker_id", "chronik")))
	var text := str(override.get("text", line.get("text", "")))
	var names: Array = SPEAKERS.get(speaker_id, [speaker_id.capitalize(), ""])
	var recorded := VoiceLines.find(text,speaker_id)
	var has_recording: bool = not recorded.is_empty() and str(recorded.get("speaker_id", "")) == VoiceLines.speaker_id(speaker_id)
	var duration := maxf(minimum, 2.0 + text.length() / 17.0)
	var beat := {"id":id, "shot_id":shot_id, "line_id":line_id, "speaker_id":speaker_id,
		"speaker":names[0], "role":names[1], "text":text, "actor_id":actor_id,
		"duration":duration, "chapter":CHAPTER, "location":LOCATION,
		"voice":"recorded" if has_recording else "blocked_no_recording"}
	if override.has("hold"):
		# VID-A v4: recording plus an authored hold instead of the reading
		# formula (main measures the actual stream); without a recording the
		# beat keeps the reading time so the subtitle stays readable.
		beat.hold = float(override.hold)
		beat.duration = maxf(minimum, float(recorded.get("duration_s", 0.0)) + beat.hold) if has_recording else duration
	return beat


## A dramatic pause or silent reaction: a shot without a line. It has no
## line_id (nothing to voice), never holds reading mode and is skipped like
## any other beat.
static func _pause(id: String, shot_id: String, seconds: float, actor_id := "") -> Dictionary:
	return {"id":id, "shot_id":shot_id, "line_id":"", "speaker_id":"", "speaker":"", "role":"", "text":"",
		"actor_id":actor_id, "duration":seconds, "chapter":CHAPTER, "location":LOCATION, "silent":true, "voice":"none"}


static func _choice_beat(id: String, shot_id: String, prompt: String, step_id: String, choices: Array[Dictionary]) -> Dictionary:
	var beat := _beat(id, shot_id, "", 4.0, "", {"speaker_id":"player", "text":prompt})
	beat["await_choice"] = true
	beat["choice_step"] = step_id
	beat["choices"] = choices
	return beat


## VID-A v4 „Der Becher-Einstieg“ (docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md,
## Abschnitt 2): Julia works at the table, Silvanus sets hinges at the open
## door with his back to the room, the boy wakes. A joke nobody laughs at, a
## hammer blow answered by a coin in a cup, a hush, Marcus' call from the well
## and Julia's question. No choice beat: at about 39 s the film hands over
## without a button and the boy chooses by walking (Julia, shelf, door).
## Cues are sampled on the beat clock; a jump or skip applies the end state of
## all earlier cues (main.gd), so the world never depends on having seen them.
static func vid_a(data: Dictionary) -> Dictionary:
	var path := str(data.get("village", {}).get("childhood", {}).get("screenplay", {}).get("i01_path", ""))
	if not path.is_empty():
		# The choice is stored: the morning continues in play, never as film.
		return {"id":VID_A, "version":4, "origin_id":"italia", "source_mission_id":"I-01", "film_id":"I-01.VID-A",
			"title":"Ein Morgen zu Hause", "location":"", "chapter":"", "beats":[], "auto_handoff":true,
			"handoff_label":"Selbst spielen"}
	var room := _pause("i01_a_room", "i01_room_door", 6.0, "julia")
	# E1 holds the house still: Silvanus stands large in this frame, and no
	# Meshy clip hammers at chest height (heavy_hammer_swing smashes at the
	# floor, judged on his render 11.12.2026). His hammer is heard from the
	# cut to the boy on, the first blows wake him.
	room.cues = [{"at":0.0, "kind":"hammer", "mode":"off"}, {"at":0.0, "kind":"knife", "on":true},
		{"at":0.2, "kind":"sfx", "id":"march_far"}, {"at":1.6, "kind":"sfx", "id":"cart_far"}]
	var wake := _pause("i01_a_wake", "i01_bed", 3.0, "julia")
	# The boy lies on his pallet and wakes with Meshy's wake_up_and_look_up
	# (I01Wake, sampled by main.gd on this clock); no clip cue on top of it.
	wake.cues = [{"at":0.0, "kind":"hammer", "mode":"regular"}, {"at":1.2, "kind":"gaze", "who":"player", "to":"silvanus"}]
	var joke := _beat("i01_a_joke", "i01_door_ots", "I01_A_JOKE", 7.0, "silvanus", {"hold":0.46})
	joke.cuts = [{"at":0.0, "shot_id":"i01_door_ots", "actor_id":"silvanus"},
		{"at":0.70, "shot_id":"i01_react_julia", "actor_id":"silvanus"}]
	# Julia does not laugh: from the joke on her face is worried (a film cue,
	# she has no line here; scripts/story/line_moods.gd).
	joke.cues = [{"at":0.0, "kind":"hammer", "mode":"pause"}, {"at":0.0, "kind":"gaze", "who":"player", "to":"silvanus"},
		{"at":0.0, "kind":"mood", "who":"julia", "mood":"worried"}]
	var wait := _pause("i01_a_wait", "i01_julia_door", 4.5, "julia")
	# E5: he turns half to the room and to Julia, waits, gets no answer and
	# turns back to the post (Meshy turn clips, I01DoorTurn on this clock).
	wait.cues = [{"at":0.0, "kind":"hammer", "mode":"pause"}, {"at":1.3, "kind":"gaze", "who":"silvanus", "to":"julia"},
		{"at":2.9, "kind":"mood", "who":"silvanus", "mood":"disappointed"}, {"at":3.5, "kind":"gaze", "who":"silvanus", "to":"work"}]
	var clink := _pause("i01_a_clink", "i01_shelf_cups", 2.5, "julia")
	# The hard blow falls off screen, on the cut to the cups: while he is in
	# the frame he holds no hammer. The coin answers it.
	clink.cues = [{"at":0.0, "kind":"hammer", "mode":"pause"}, {"at":0.0, "kind":"sfx", "id":"hammer_hard"},
		{"at":0.55, "kind":"sfx", "id":"coin_cup", "place":"shelf"}]
	var hush := _pause("i01_a_hush", "i01_julia_door", 3.5, "julia")
	hush.cues = [{"at":0.0, "kind":"knife", "on":false}, {"at":0.0, "kind":"hammer", "mode":"pause"},
		{"at":0.35, "kind":"gaze", "who":"julia", "to":"silvanus"}]
	var call := _beat("i01_a_call", "i01_julia_door", "I01_A_MARCUS_CALL", 2.5, "julia", {"hold":0.5})
	# The slow hammer resumes on the cut to the boy (bed): here Silvanus
	# stands in the frame with empty hands.
	call.cues = [{"at":0.0, "kind":"gaze", "who":"julia", "to":"silvanus"}, {"at":0.0, "kind":"sfx", "id":"crank"},
		{"at":0.45, "kind":"sfx", "id":"splash"}, {"at":1.6, "kind":"gaze", "who":"julia", "to":"work"},
		{"at":2.0, "kind":"knife", "on":true}]
	var bed := _beat("i01_a_bed", "i01_bed", "I01_A_BED", 8.0, "julia", {"hold":1.0})
	bed.cuts = [{"at":0.0, "shot_id":"i01_bed", "actor_id":"julia"},
		{"at":0.50, "shot_id":"i01_react_boy", "actor_id":"julia"},
		{"at":0.78, "shot_id":"i01_choice", "actor_id":"julia"}]
	# „… stehen noch oben im Regal“: one glance to the shelf and back.
	bed.cues = [{"at":0.0, "kind":"hammer", "mode":"slow"}, {"at":0.0, "kind":"knife", "on":false},
		{"at":0.0, "kind":"gaze", "who":"julia", "to":"player"}, {"at":4.25, "kind":"gaze", "who":"julia", "to":"shelf"},
		{"at":5.05, "kind":"gaze", "who":"julia", "to":"player"}, {"at":0.0, "kind":"gaze", "who":"player", "to":"julia"}]
	var beats: Array[Dictionary] = [room, wake, joke, wait, clink, hush, call, bed]
	for beat: Dictionary in beats:
		# No chapter or place line inside the film; the HUD names the house
		# after the handoff.
		beat.chapter = ""
		beat.location = ""
	return {"id":VID_A, "version":4, "origin_id":"italia", "source_mission_id":"I-01",
		"film_id":"I-01.VID-A", "title":"Ein Morgen zu Hause", "location":"", "chapter":"",
		"beats":beats, "auto_handoff":true, "objective_title":"Die drei Becher · Familienhaus",
		"objective_text":"Julia wartet am Tisch. Geh zu ihr, zum Becherbrett oder zur Tür.",
		"handoff_label":"Selbst spielen"}


## The cue state at the start of beat `index` (after all earlier cues): hammer,
## knife, the standing gazes and the faces' feelings. Used for jumps, skips
## and reloads.
static func cue_state(sequence: Dictionary, index: int) -> Dictionary:
	var state := {"hammer":"", "knife":null, "gaze":{}, "mood":{}}
	var beats: Array = sequence.get("beats", [])
	for i in mini(index, beats.size()):
		for cue: Dictionary in beats[i].get("cues", []):
			match str(cue.get("kind", "")):
				"hammer": state.hammer = str(cue.mode)
				"knife": state.knife = bool(cue.on)
				"gaze": state.gaze[str(cue.who)] = str(cue.to)
				"mood": state.mood[str(cue.who)] = str(cue.mood)
	return state


## VID-B: table talk after the meal. Julia reacts to the stored facts; the
## topic choice is the only commit and waits for the player.
static func vid_b(data: Dictionary) -> Dictionary:
	var choices: Array[Dictionary] = []
	var step := {"id":"i01_topic"}
	for option: Dictionary in I01.options(data, step):
		choices.append({"label":str(option.label), "action_id":str(option.id)})
	var reply: Dictionary = I01.topic_line(data)
	var reply_speaker := str(reply.get("speaker_id", "silvanus"))
	var screenplay: Dictionary = data.get("village", {}).get("childhood", {}).get("screenplay", {})
	var topic := str(screenplay.get("i01_topic", ""))
	var reply_id := "I01_B_TOPIC_" + topic.to_upper()
	if topic == "contact" and not screenplay.get("i01_contacts", []).is_empty():
		reply_id += "_" + str(screenplay.i01_contacts[0]).to_upper()
	var reaction_id := I01.julia_reaction_id(data)
	# Shot plan: wide, insert (pause), close with a reaction cut, silent
	# reaction, close with a cut to the two-shot, choice over the shoulder,
	# answer in the close, a last look from Julia before the handoff.
	var telling := _beat("i01_b_sextus", "i01_close_speaker", "I01_B_SEXTUS", 12.0, "silvanus")
	telling["cuts"] = [{"at":0.0, "shot_id":"i01_close_speaker", "actor_id":"silvanus"},
		{"at":0.46, "shot_id":"i01_react_boy", "actor_id":"silvanus"},
		{"at":0.70, "shot_id":"i01_close_speaker", "actor_id":"silvanus"}]
	var mother := _beat("i01_b_julia", "i01_close_speaker", reaction_id, 6.0, "julia")
	mother["cuts"] = [{"at":0.0, "shot_id":"i01_close_speaker", "actor_id":"julia"},
		{"at":0.62, "shot_id":"i01_two_shot", "actor_id":"julia"}]
	var answer := _beat("i01_b_reply", "i01_close_speaker", reply_id if not topic.is_empty() else "I01_B_TOPIC_PENDING", 6.0, reply_speaker,
		{"speaker_id":reply_speaker, "text":str(reply.get("text", "…"))})
	answer["cuts"] = [{"at":0.0, "shot_id":"i01_close_speaker", "actor_id":reply_speaker},
		{"at":0.72, "shot_id":"i01_react_boy", "actor_id":reply_speaker}]
	var arrival := _beat("i01_b_table", "i01_table_wide", "I01_B_TABLE", 5.0, "silvanus")
	if str(screenplay.get("i01_water","")) == "poured":
		arrival.duration = maxf(float(arrival.duration),7.2)
		arrival["cuts"] = [{"at":0.0,"shot_id":"i01_table_wide","actor_id":"silvanus"},
			{"at":.10,"shot_id":"i01_cups_insert","actor_id":"silvanus"},
			{"at":.87,"shot_id":"i01_table_wide","actor_id":"silvanus"}]
	var beats: Array[Dictionary] = [
		arrival,
		_pause("i01_b_cups", "i01_cups_insert", 2.8, "silvanus"),
		telling,
		_pause("i01_b_listen", "i01_react_julia", 2.4, "silvanus"),
		mother,
		_choice_beat("i01_b_choice", "i01_topic_choice", "Worüber sprichst du am Tisch?", "i01_topic", choices),
		answer,
		_pause("i01_b_after", "i01_two_shot", 2.6, reply_speaker)]
	return {"id":VID_B, "version":2, "origin_id":"italia", "source_mission_id":"I-01",
		"film_id":"I-01.VID-B", "title":"Am Frühstückstisch", "location":LOCATION, "chapter":CHAPTER,
		"beats":beats, "objective_title":"Die drei Becher · vor dem Haus",
		"objective_text":"Julia geht nach dem Frühstück vor das Haus. Sprich dort mit ihr über den Tag.",
		"handoff_label":"Weiter"}


## VID-C lines for the I-01/I-02 border (after father_morning). Variants follow
## stored help and encounters; an offer is mentioned only after a real contact.
static func vid_c_beats(data: Dictionary, chapter: String, location: String) -> Array[Dictionary]:
	var beats: Array[Dictionary] = []
	if str(data.get("village", {}).get("childhood", {}).get("screenplay", {}).get("i01", "")) != "complete":
		return beats
	var helped := bool(data.village.childhood.relationships.julia.get("helped", false))
	var parents := _beat("i01_c_parents", "mission_dialogue", "I01_C_HELPED" if helped else "I01_C_FAREWELL", 5.0, "silvanus")
	parents.chapter = chapter
	parents.location = location
	beats.append(parents)
	var contacts: Array = data.village.childhood.screenplay.get("i01_contacts", [])
	for id: String in ["marcus", "cassia"]:
		if contacts.has(id):
			var offer := _beat("i01_c_" + id, "mission_dialogue", "I01_C_" + id.to_upper(), 4.5, "silvanus")
			offer.chapter = chapter
			offer.location = location
			beats.append(offer)
			break
	return beats


static func restore(data: Dictionary, sequence_id: String) -> Dictionary:
	if sequence_id == VID_B and str(data.get("village", {}).get("childhood", {}).get("screenplay", {}).get("i01_meal", "")) == "done":
		return vid_b(data)
	return {}
