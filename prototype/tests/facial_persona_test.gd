extends SceneTree
## Own faces of the boy, Julia and Silvanus (FacialMotion.PERSONAS, owner
## exception of 10.12.2026): resting expression, blinking of their own in film
## poses and dialogue lines, closed lids in sleep, and the boy's capped JawOpen.
## Every other figure keeps the shared face. Blend-shape values on a real
## ArrayMesh; the look itself is judged on renders (tests/zz_probe_faces.gd).
const Face = preload("res://scripts/visuals/facial_motion.gd")
const Driver = preload("res://scripts/audio/face_driver.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FACIAL_PERSONA_FAIL ", label)


func _make_face() -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for shape: String in Face.SHAPES:
		mesh.add_blend_shape(shape)
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var shapes: Array[Array] = []
	for i in Face.SHAPES.size():
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(0, 1, 0.01 * (i + 1))])
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, shapes)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance


func _value(instance: MeshInstance3D, shape: String) -> float:
	return instance.get_blend_shape_value(instance.find_blend_shape_by_name(shape))


func _face(asset_id: String) -> Array:
	var model := Node3D.new()
	root.add_child(model)
	var mesh := _make_face()
	model.add_child(mesh)
	var face := Face.new()
	face.bind(model, "figure-" + asset_id)
	face.set_persona(asset_id)
	return [face, mesh]


## Seconds in which the lids are at least half closed, sampled every 10 ms.
func _blink_starts(face: Object, mesh: MeshInstance3D, seconds: float, sampler: Callable) -> Array[float]:
	var starts: Array[float] = []
	var closed := false
	var t := 0.0
	while t < seconds:
		sampler.call(face, t)
		var now := _value(mesh, "Blink_L") >= 0.5
		if now and not closed:
			starts.append(snappedf(t, 0.01))
		closed = now
		t += 0.01
	return starts


func _run() -> void:
	# A figure without its own face is unchanged: no rest smile, no posed blink.
	var plain: Array = _face("story_marcus")
	var plain_face: Object = plain[0]
	var plain_mesh: MeshInstance3D = plain[1]
	_check(not plain_face.has_persona() and is_equal_approx(plain_face.jaw_cap(), 1.0), "Other figures keep the shared face and an uncapped jaw")
	plain_face.pose("idle", 0.3, 0)
	for i in 300:
		plain_face.tick_posed(0.02, 0)
	_check(is_zero_approx(_value(plain_mesh, "Smile")) and is_zero_approx(_value(plain_mesh, "Blink_L")) and is_zero_approx(_value(plain_mesh, "BrowDown")), "A posed shared face stays neutral (no new blink, smile or brow)")

	# Resting expressions differ by figure.
	var boy: Array = _face("story_player_youth")
	var julia: Array = _face("story_julia")
	var silvanus: Array = _face("story_silvanus")
	for entry: Array in [boy, julia, silvanus]:
		(entry[0] as Object).pose("idle", 0.0, 0)
	_check(_value(silvanus[1], "Smile") > _value(boy[1], "Smile") and _value(boy[1], "Smile") > _value(julia[1], "Smile"), "At rest Silvanus smiles most, Julia not at all")
	_check(_value(julia[1], "BrowDown") > 0.1 and is_zero_approx(_value(silvanus[1], "BrowDown")), "Julia holds her brow, Silvanus' brow is open")
	_check(_value(julia[1], "Blink_L") > 0.0 and _value(julia[1], "Blink_L") < 0.15, "Julia's lids rest a little low, not closed")

	# Film poses blink on each figure's own clock; same clock, same face.
	var posed := func(face: Object, _t: float) -> void: face.tick_posed(0.01, 0)
	var boy_blinks := _blink_starts(boy[0], boy[1], 20.0, posed)
	var julia_blinks := _blink_starts(julia[0], julia[1], 20.0, posed)
	var silvanus_blinks := _blink_starts(silvanus[0], silvanus[1], 20.0, posed)
	_check(boy_blinks.size() >= 4 and julia_blinks.size() >= 3 and silvanus_blinks.size() >= 4, "Posed faces blink every few seconds: %s %s %s" % [boy_blinks.size(), julia_blinks.size(), silvanus_blinks.size()])
	_check(boy_blinks != julia_blinks and boy_blinks != silvanus_blinks and julia_blinks != silvanus_blinks, "The three blink at different times")
	var gaps_differ := false
	for i in range(1, boy_blinks.size() - 1):
		gaps_differ = gaps_differ or absf((boy_blinks[i] - boy_blinks[i - 1]) - (boy_blinks[i + 1] - boy_blinks[i])) > 0.2
	_check(gaps_differ, "The boy's blinks are not evenly spaced: %s" % [boy_blinks])
	var again: Array = _face("story_player_youth")
	_check(_blink_starts(again[0], again[1], 20.0, posed) == boy_blinks, "The same clock gives the same blinks (pause, cut, second run)")
	var shortest := 99.0
	for i in range(1, silvanus_blinks.size()):
		shortest = minf(shortest, silvanus_blinks[i] - silvanus_blinks[i - 1])
	_check(shortest >= 0.24, "Blinks never merge into a flutter: %.2f s" % shortest)

	# A blink is short: the lids are half closed for 30-150 ms each time.
	var blinker: Array = _face("story_player_youth")
	var run := 0
	var longest := 0
	var shortest_run := 999
	var uneven := 0.0
	for i in 2000:
		(blinker[0] as Object).tick_posed(0.01, 0)
		uneven = maxf(uneven, absf(_value(blinker[1], "Blink_L") - _value(blinker[1], "Blink_R")))
		if _value(blinker[1], "Blink_L") >= 0.5:
			run += 1
		elif run > 0:
			longest = maxi(longest, run)
			shortest_run = mini(shortest_run, run)
			run = 0
	_check(shortest_run >= 3 and longest <= 15, "One blink keeps the lids half closed 30-150 ms: %d-%d ms" % [shortest_run * 10, longest * 10])
	# Both lids close together: no frame may show one eye shut and the other
	# open (a still from Julia's bed line read as a wink at 0.60/0.32, 10.12.).
	var speaker: Array = _face("story_julia")
	for i in 3000:
		(speaker[0] as Object).sample_dialogue_expression(i * 0.004, true, false, 0.0, 0.0, "line_a")
		uneven = maxf(uneven, absf(_value(speaker[1], "Blink_L") - _value(speaker[1], "Blink_R")))
	_check(uneven <= 0.12, "Both eyes blink together, never a wink: largest left/right difference %.2f" % uneven)

	# Dialogue lines: own rhythm per figure, per side and per line.
	var talk := func(face: Object, at: float) -> void: face.sample_dialogue_expression(at, true, false, 0.0, 0.0, "line_a")
	var listen := func(face: Object, at: float) -> void: face.sample_dialogue_expression(at, false, false, 0.0, 0.0, "line_a")
	var other_line := func(face: Object, at: float) -> void: face.sample_dialogue_expression(at, true, false, 0.0, 0.0, "line_b")
	var talking := _blink_starts(silvanus[0], silvanus[1], 12.0, talk)
	_check(talking.size() >= 3, "A speaking face blinks during its line: %s" % [talking])
	_check(talking != _blink_starts(silvanus[0], silvanus[1], 12.0, listen) and talking != _blink_starts(silvanus[0], silvanus[1], 12.0, other_line), "Speaker, listener and another line blink differently")
	(julia[0] as Object).sample_dialogue_expression(1.0, false, true, 1.0, 0.0, "I01_A_JOKE")
	(silvanus[0] as Object).sample_dialogue_expression(1.0, true, true, 1.0, 0.0, "I01_A_JOKE")
	_check(_value(julia[1], "Smile") < 0.1 and _value(silvanus[1], "Smile") > 0.35, "At the joke Silvanus smiles broadly, Julia does not laugh")
	_check(_value(julia[1], "BrowDown") > 0.15, "Julia listens with a held brow")
	# The shared dialogue face is unchanged: its fixed 3.83 s blink, no smile.
	var plain_line: Array = _face("resident_without_persona")
	(plain_line[0] as Object).sample_dialogue_expression(3.83 - 1.28 + 0.06, true, false, 0.0)
	_check(_value(plain_line[1], "Blink_L") > 0.9 and is_zero_approx(_value(plain_line[1], "Smile")), "Other speakers keep the shared dialogue blink and no smile")

	# Sleep and waking: closed lids in sleep, open as the head lifts.
	var sleeper: Array = _face("story_player_youth")
	for i in 50:
		(sleeper[0] as Object).pose("sleep_normally", i / 50.0, 0)
		(sleeper[0] as Object).tick_posed(0.1, 0)
		if not is_equal_approx(_value(sleeper[1], "Blink_L"), 1.0) or not is_equal_approx(_value(sleeper[1], "Blink_R"), 1.0):
			_check(false, "The sleeping boy's eyes stay closed (step %d)" % i)
			break
	(sleeper[0] as Object).pose("wake_up_and_look_up", 0.0, 0)
	var closed_at_start := _value(sleeper[1], "Blink_L")
	(sleeper[0] as Object).pose("wake_up_and_look_up", 0.1, 0)
	var opening := _value(sleeper[1], "Blink_L")
	(sleeper[0] as Object).pose("wake_up_and_look_up", 0.3, 0)
	_check(is_equal_approx(closed_at_start, 1.0) and opening > 0.0 and opening < 1.0, "Waking starts with closed lids that open: %.2f -> %.2f" % [closed_at_start, opening])
	_check(_value(sleeper[1], "Blink_L") < 1.0, "Awake the lids are open apart from blinks")

	# The boy's own JawOpen is capped smoothly; voices drive it below the cap.
	var cap := float(Face.PERSONAS.story_player_youth.jaw_cap)
	_check(cap > 0.2 and cap < 0.5, "The boy's jaw cap keeps his added lip shape from stretching: %.2f" % cap)
	var last := -1.0
	var monotonic := true
	for i in 41:
		var value := Face.soft_jaw(i * 0.05, cap)
		monotonic = monotonic and value > last and value < cap + 1e-6
		last = value
	_check(monotonic and absf(Face.soft_jaw(0.05, cap) - 0.05) < 0.01, "Capped jaw rises with the voice, almost linear while small, never above the cap")
	_check(is_equal_approx(float(Face.PERSONAS.story_julia.jaw_cap), 1.0) and is_equal_approx(float(Face.PERSONAS.story_silvanus.jaw_cap), 1.0), "Julia's and Silvanus' 6-degree Meshy jaw keeps its full range")
	var voice := Driver.new()
	voice.jaw_morph_cap = cap
	voice.jaw_morph_gain = 13.0 / 6.0
	voice.params.jaw_open = 0.9
	_check(voice._shape_weight("JawOpen") <= cap + 1e-6 and voice._shape_weight("JawOpen") > cap * 0.8, "A loud syllable opens the boy's mouth close to, not past, his cap")
	voice.params.jaw_open = 0.03
	_check(voice._shape_weight("JawOpen") > 0.05 and voice._shape_weight("JawOpen") < 0.07, "A soft syllable still opens it a little")
	voice.free()
	_check_moods()

	print("FACIAL_PERSONA checks=%d failures=%d" % [checks, failures])
	print("FACIAL_PERSONA_PASS" if failures == 0 else "FACIAL_PERSONA_FAILED")
	quit(1 if failures else 0)


## A line's feeling (owner request 11.12.2026, scripts/story/line_moods.gd):
## every spoken I-01, I-03 and I-04 line has one, it reaches the five shapes as authored, it
## stays after the line until the next one, and each gesture it names is a
## Meshy library clip.
func _check_moods() -> void:
	var moods := preload("res://scripts/story/line_moods.gd")
	var gestures := preload("res://scripts/visuals/conversation_performance.gd")
	var motions := preload("res://scripts/visuals/meshy_motion_library.gd")
	# The fewest spoken lines each mission may have: I-01 keeps its 18 from the
	# film check; I-03 and I-04 hold the count they have today.
	var least := {"I-01": 18, "I-03": 22, "I-04": 16}
	for mission_id: String in least:
		var mission: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/missions/band1/%s.json" % mission_id))
		var lines: Array[String] = []
		_collect_line_ids(mission, lines, mission_id.replace("-", "") + "_")
		var missing: Array[String] = []
		for id: String in lines:
			if not moods.LINES.has(id.to_lower()):
				missing.append(id)
		_check(lines.size() >= int(least[mission_id]) and missing.is_empty(), "Every spoken %s line names its feeling: missing %s of %d" % [mission_id, missing, lines.size()])
	var unknown: Array[String] = []
	for id: String in moods.LINES:
		for mood: String in moods.LINES[id]:
			if not (mood in moods.MOODS) or not Face.MOOD_FACES.has(mood):
				unknown.append("%s:%s" % [id, mood])
	_check(unknown.is_empty(), "Every feeling is a known face: %s" % [unknown])
	_check(moods.of("I01_B_JULIA_DECLINED", true) == "disappointed" and moods.of("i01_b_julia_absent", true) == "sad"
		and moods.of("i01_b_julia_full", true) == "happy" and moods.of("unknown_line", true) == "neutral",
		"Julia's answer at the table follows the morning: pleased, disappointed or sad")
	var clips: Array[String] = []
	for side: String in gestures.MOOD_GESTURES:
		for mood: String in gestures.MOOD_GESTURES[side]:
			var key := str(gestures.MOOD_GESTURES[side][mood])
			if not key.is_empty() and not motions.has_clip(key):
				clips.append(key)
	_check(clips.is_empty(), "Every feeling's gesture is a Meshy library clip: missing %s" % [clips])
	for asset_id: String in ["story_julia", "story_silvanus", "story_player_youth"]:
		var pair := _face(asset_id)
		var face: Object = pair[0]
		var mesh: MeshInstance3D = pair[1]
		var values := {}
		for mood: String in ["neutral", "happy", "disappointed", "sad", "angry"]:
			face.sample_dialogue_expression(1.0, true, false, 0.0, 0.0, "mood_" + mood, mood)
			values[mood] = [_value(mesh, "Smile"), _value(mesh, "BrowDown"), minf(_value(mesh, "Blink_L"), _value(mesh, "Blink_R"))]
		_check(values.happy[0] > values.neutral[0] + .3 and values.happy[1] <= values.neutral[1], asset_id + " smiles when happy")
		_check(values.angry[0] == 0.0 and values.angry[1] >= .8, asset_id + " lowers the brow and loses the smile when angry")
		_check(values.sad[0] == 0.0 and values.sad[2] >= .38 and values.disappointed[0] == 0.0 and values.disappointed[2] >= .28,
			asset_id + " has heavy lids and no smile when sad or disappointed")
		face.sample_dialogue_expression(.1, true, false, 0.0, 0.0, "mood_rise", "angry")
		_check(_value(mesh, "BrowDown") < .5, asset_id + " lets a feeling rise instead of snapping at the first frame")
		# After the line the feeling stays on the posed face until the next line.
		face.set_mood("sad")
		face.tick_posed(1.0, 0)
		face.pose("idle", 0.0, 0)
		var lids := minf(_value(mesh, "Blink_L"), _value(mesh, "Blink_R"))
		_check(face.current_mood() == "sad" and _value(mesh, "Smile") == 0.0 and lids >= .38, asset_id + " keeps a sad face through the silent reaction")
		face.set_mood("neutral")
		face.pose("idle", 0.0, 0)
		_check(is_equal_approx(_value(mesh, "Smile"), float(Face.PERSONAS[asset_id].smile)) and is_equal_approx(_value(mesh, "BrowDown"), float(Face.PERSONAS[asset_id].brow)),
			asset_id + " returns to its own rest when the feeling is cleared")
		mesh.get_parent().queue_free()


func _collect_line_ids(node: Variant, into: Array[String], prefix := "I01_") -> void:
	if node is Dictionary:
		for key: String in node:
			if key.begins_with(prefix) and node[key] is Dictionary and node[key].has("text"):
				# The chronicle narrates; it has no face.
				if str(node[key].get("speaker_id", "")) != "chronik":
					into.append(key)
			else:
				_collect_line_ids(node[key], into, prefix)
	elif node is Array:
		for item: Variant in node:
			_collect_line_ids(item, into, prefix)
