extends Node3D
## A campaign stop uses the original capsule, rig, live controls and shoulder
## camera. The village's actors and physics callback are parked during the visit.
const Journey := preload("res://scripts/domain/port_journeys.gd")
const Pad := preload("res://scripts/ui/touch_pad.gd")
const Look := preload("res://scripts/ui/touch_look.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const DISTRICT := "res://scripts/world/port_district.gd"
const SCHOOL_SCENE := "res://scripts/world/capua_ludus_scene.gd"
const SCHOOL_STORY := "res://scripts/domain/capua_ludus.gd"
const TABLETS := {
	"calavius": {
		"title": "Tafel des Hauses Calavius",
		"words": "Eine Ladung Gerste, vom Fuhrmann besiegelt. Rutilus bleibt in unserem Hof, bis seine vereinbarte Schuld beglichen ist. So steht es im ersten Buch.",
		"audio": "res://assets/audio/capua_tablets/calavius.ogg"
	},
	"vibius": {
		"title": "Tafel des Hauses Vibius",
		"words": "Dasselbe Siegel, dieselbe Ladung. Uns fehlt die Gerste. Zahlt Rutilus nicht, soll Malchios Arbeit den Verlust ersetzen. Der Verwalter verlangt einen Zeugen.",
		"audio": "res://assets/audio/capua_tablets/vibius.ogg"
	},
}
signal returned
var game
var world
var district
var reading := AudioStreamPlayer.new()
var city := ""
var parked := Transform3D.IDENTITY
var saved_yaw := 0.0
var saved_facing := 0.0
var body: CharacterBody3D
var camera: Camera3D
var panel := VBoxContainer.new()
var actions := HFlowContainer.new()
var talk_button: Button
var status := Label.new()
var pad := Pad.new()
var look := Look.new()
var overlay := CanvasLayer.new()
var modal := false
var conversation_time := 0.0
var conversation_span := 0.0
## The bodies' clock: runs on after the line's span, so the speaker's Meshy
## talk does not freeze mid-gesture while the answer is still open.
var conversation_body_time := 0.0
var conversation_cue := ""
var walking_view := Transform3D.IDENTITY
var walking_fov := 0.0
var interlocutor: Node3D
var school_buttons := {}
var school
var simulation := 0.0
var autosave := 0.0


static func installed(id: String) -> bool:
	if not Journey.CITIES.has(id) or not AdultCast.complete(Journey.CITIES[id].actor):
		return false
	if id == "capua":
		return ResourceLoader.exists(SCHOOL_STORY) and ResourceLoader.exists(SCHOOL_SCENE) and AdultCast.complete("malchio")
	return ResourceLoader.exists(DISTRICT)


func open(main, id: String) -> void:
	game = main
	reading.bus = preload("res://scripts/audio/audio_buses.gd").VOICE
	add_child(reading)
	world = game.world
	city = id
	body = world._player
	camera = world._camera
	parked = body.transform
	saved_facing = world._figure.rotation.y
	saved_yaw = world._camera_yaw
	world.set_active(false)
	world.clear_frontier_focus()
	world.hide()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	# Separate collision space vertically from the suspended village on the same viewport.
	position.y = 400.0
	district = load(SCHOOL_SCENE if city == "capua" else DISTRICT).new()
	if city == "capua":
		school = load(SCHOOL_STORY)
	add_child(district)
	district.build(city)
	if school != null:
		district.sync_state(game.model.data)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, -35, 0)
	light.light_color = Color("ffedda")
	light.light_energy = 1.2
	light.shadow_enabled = true
	add_child(light)
	body.reparent(self,false)
	camera.reparent(self,true)
	var spot: Array = Journey.state(game.model.data).spot
	body.position = Vector3(spot[0],.95,spot[1])
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()
	world._figure.drive(0.0)
	world._figure.rotation.y = 0.0
	world._figure.youth_ground_floor_y = INF
	world._camera_yaw = 0.0
	world._camera_obstruction.reset()
	world._camera_initialized = false
	world.set_active(true)
	world._update_camera(0.0)
	camera.make_current()
	_hud()
	_walk()


func _hud() -> void:
	add_child(overlay)
	var ui := Control.new()
	overlay.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(look)
	look.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	look.look_changed.connect(world.apply_camera_look)
	look.zoom_changed.connect(world.apply_camera_zoom)
	ui.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	pad.offset_left = 20
	pad.offset_right = 164
	pad.offset_top = -164
	pad.offset_bottom = -20
	pad.axis_changed.connect(world.set_touch_move)
	var box := PanelContainer.new()
	ui.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.offset_left = 12
	box.offset_right = -12
	box.offset_top = 10
	box.add_child(panel)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status)
	panel.add_child(actions)


func _button(title: String, cb: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 48
	button.pressed.connect(cb)
	actions.add_child(button)
	return button


func _reset_actions() -> void:
	for node in actions.get_children():
		actions.remove_child(node)
		node.queue_free()


func _walk() -> void:
	_release_dialogue()
	modal = false
	pad.show()
	look.show()
	_reset_actions()
	var local: Dictionary = Journey.CITIES[city]
	status.text = "%s · %s" % [local.name,local.quarter]
	var greeting := "Rutilus nach Valdora fragen" if city == "capua" else "Mit %s sprechen" % local.speaker
	talk_button = _button(greeting, _speak)
	school_buttons.clear()
	if school != null:
		for id: String in school.CONTACTS:
			var option: Dictionary = school.site_action(game.model.data, id)
			school_buttons[id] = _button(str(option.get("label",id)), _school_visit.bind(id))
	_button("Rückfahrt zum Weidenhof",_leave)
	district.speaker().set_conversation_focus(false)
	district.speaker().clear_gaze_target()
	_update_reach()


func _update_reach() -> void:
	talk_button.disabled = not _near_contact()
	for id: String in school_buttons:
		var position_2d := Vector2(body.position.x, body.position.z)
		school_buttons[id].visible = position_2d.distance_to(school.CONTACTS[id]) <= 2.6


func _near_contact() -> bool:
	return Vector2(body.position.x,body.position.z).distance_to(Journey.SPEAKER)<=2.6


func _speak() -> void:
	if not _near_contact(): return
	modal = true
	world.set_touch_move(Vector2.ZERO)
	body.velocity=Vector3.ZERO
	world._figure.drive(0.0)
	pad.hide()
	look.hide()
	var actor: Node3D = district.speaker()
	
	_reset_actions()
	var local: Dictionary = Journey.CITIES[city]
	var answer: String = Journey.state(game.model.data).answers.get(city,"")
	status.text = "%s · %s\n%s" % [local.speaker,local.role,Journey.first_words(game.model.data,city) if answer=="" else local.choices[answer].reply]
	_begin_dialogue(actor, "port_"+city, status.text)
	if answer=="":
		for key: String in local.choices:
			_button(local.choices[key].label,_answer.bind(key))
	_button("Weitergehen",_walk)


func _answer(key: String) -> void:
	if not modal: return
	remember()
	var result: Dictionary = game.model.execute_port("port_answer",{"choice":key},game.SAVE_PATH)
	if not result.ok:
		status.text = str(result.message)
		return
	_speak()


func _begin_dialogue(actor: Node3D, cue: String, line: String) -> void:
	_release_dialogue()
	if not is_instance_valid(actor):
		return
	interlocutor = actor
	interlocutor.set_conversation_focus(true)
	interlocutor.set_gaze_target(world._figure, true)
	world._figure.set_gaze_target(interlocutor, true)
	_frame_speaker()
	conversation_cue = cue
	conversation_time = 0
	conversation_body_time = 0
	conversation_span = clampf(line.length() / 13.0, 2.8, 18.0)


## Frame the real contact from the visitor's side of the conversation axis.
## The borrowed camera resumes its exact walking pose after a reply or cancel.
func _frame_speaker() -> void:
	var eyes: Vector3 = interlocutor.gaze_anchor()
	var towards_player: Vector3 = world._figure.gaze_anchor() - eyes
	towards_player.y = 0.0
	if towards_player.length_squared() < .0025:
		towards_player = camera.global_position - eyes
		towards_player.y = 0.0
	if towards_player.length_squared() < .0025:
		return
	towards_player = towards_player.normalized()
	var side := towards_player.cross(Vector3.UP)
	var aim := eyes - Vector3.UP * .21
	var space := get_world_3d().direct_space_state
	var best := Vector3.ZERO
	var room := 0.0
	for shoulder: float in [1.0,-1.0]:
		var point := eyes + towards_player * 1.36 + side * .85 * shoulder + Vector3.UP * .09
		var ray := PhysicsRayQueryParameters3D.create(aim, point, 1, [body.get_rid()])
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			point = (hit.position as Vector3).move_toward(aim, .14)
		var distance := point.distance_to(aim)
		if distance > room + .05:
			room = distance
			best = point
	if room < .65:
		return
	walking_view = camera.global_transform
	walking_fov = camera.fov
	camera.global_position = best
	camera.look_at(aim, Vector3.UP)
	camera.fov = 58.0


func _release_dialogue() -> void:
	reading.stop()
	if walking_fov > 0:
		camera.global_transform = walking_view
		camera.fov = walking_fov
		walking_fov = 0.0
	if is_instance_valid(interlocutor):
		interlocutor.set_conversation_focus(false)
		interlocutor.reset_motion()
		interlocutor.clear_gaze_target()
		world._figure.reset_motion()
		world._figure.clear_gaze_target()
	interlocutor = null


func _school_visit(id: String) -> void:
	remember()
	var offer: Dictionary = school.site_action(game.model.data, id)
	if not offer.get("enabled",false):
		return
	modal = true
	world.set_touch_move(Vector2.ZERO)
	body.velocity = Vector3.ZERO
	pad.hide()
	look.hide()
	_reset_actions()
	status.text = "%s\n%s" % [offer.title, offer.text]
	var stage := str(school.view(game.model.data).get("stage", "arrival"))
	var cue := "capua_rutilus_hearth" if id == "rutilus" and stage == "arrival" else "capua_" + id
	_begin_dialogue(district.speaker_by_id(id), cue, offer.text)
	if id == "ledgers" and stage in ["malchio", "ledger", "decision"]:
		for house: String in TABLETS:
			_button(TABLETS[house].title, _read_tablet.bind(house))
	for choice: Dictionary in offer.choices:
		var button := _button(choice.label, _school_answer.bind(choice.id))
		button.disabled = not choice.get("enabled", true)
	_button("Weitergehen", _walk)


func _read_tablet(house: String) -> void:
	if city != "capua" or not modal or not TABLETS.has(house):
		return
	remember()
	if not school.site_action(game.model.data, "ledgers").get("enabled", false):
		return
	var tablet: Dictionary = TABLETS[house]
	_release_dialogue()
	_reset_actions()
	status.text = "%s\n»%s«" % [tablet.title, tablet.words]
	if ResourceLoader.exists(tablet.audio, "AudioStream"):
		reading.stream = load(tablet.audio) as AudioStream
		reading.play()
		_button("Noch einmal anhören", reading.play)
	_button("Zurück zu den Wachstafeln", _school_visit.bind("ledgers"))
	_button("Weitergehen", _walk)


func _school_answer(action: String) -> void:
	if not modal or school == null:
		return
	remember()
	var result: Dictionary = game.model.execute_ludus(action, game.SAVE_PATH)
	if result.ok:
		district.sync_state(game.model.data)
		_walk()
	status.text = str(result.message)


func remember() -> void:
	if not is_instance_valid(body): return
	var point := Vector2(body.position.x,body.position.z)
	if point.is_finite() and absf(point.x)<=45 and absf(point.y)<=45:
		game.model.data.world_state.port_journeys.spot = [point.x,point.y]


func _physics_process(delta: float) -> void:
	if city.is_empty():
		return
	if modal:
		if is_instance_valid(interlocutor):
			conversation_time = minf(conversation_time + delta, conversation_span)
			conversation_body_time += delta
			interlocutor.sample_dialogue_performance(true, conversation_cue, conversation_time, conversation_span, conversation_body_time)
			world._figure.sample_dialogue_performance(false, conversation_cue, conversation_time, conversation_span, conversation_body_time)
		return
	world._move_player(delta)
	if body.position.y < -1.0 or absf(body.position.x)>44 or absf(body.position.z)>44:
		body.position = Vector3(Journey.SPAWN.x, .95, Journey.SPAWN.y)
		body.velocity = Vector3.ZERO
	world._animate_figure()
	world._update_camera(delta)
	_update_reach()
	remember()
	simulation += delta
	autosave += delta
	if simulation >= .25:
		game.model.advance(simulation,world.take_survival_travel(),world.take_survival_sprint())
		simulation = 0
	if autosave >= 40 and not city.is_empty():
		game.model.save_game(game.SAVE_PATH)
		autosave = 0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if modal: _walk()
		else: pause_visit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E and not modal:
		_speak()
		get_viewport().set_input_as_handled()


func pause_visit() -> void:
	if city.is_empty(): return
	if modal:
		_walk()
	modal = true
	pad.hide()
	look.hide()
	world.set_touch_move(Vector2.ZERO)
	_reset_actions()
	status.text = "%s · Reise angehalten" % Journey.CITIES[city].name
	_button("Weiterspielen",_walk)
	_button("Rückfahrt zum Weidenhof",_leave)
	remember()
	game.model.save_game(game.SAVE_PATH)


func _leave() -> void:
	var result: Dictionary = game.model.execute_port("port_return",{},game.SAVE_PATH)
	if not result.ok:
		status.text=str(result.message)
		return
	returned.emit()


func restore() -> void:
	_release_dialogue()
	city=""
	body.reparent(world,false)
	camera.reparent(world,true)
	body.transform=parked
	body.velocity=Vector3.ZERO
	body.reset_physics_interpolation()
	world._figure.rotation.y=saved_facing
	world._figure.youth_ground_floor_y=INF
	world._camera_yaw=saved_yaw
	world._camera_obstruction.reset()
	world._camera_initialized=false
	world.process_mode=Node.PROCESS_MODE_INHERIT
	world.show()
	world.set_active(false)
	world.prepare_cinematic_camera()
