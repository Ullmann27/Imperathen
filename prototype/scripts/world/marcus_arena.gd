extends Node3D
## Independent dated training visit. The player drives the named Marcus rig.
## Its authored contactless beat has no damage, equipment or campaign authority.
signal leave_requested

const City := preload("res://scripts/world/city_exploration.gd")
const Monument := preload("res://scripts/monuments/colosseum.gd")
const Marcus := preload("res://scripts/visuals/marcus_model.gd")
const Person := preload("res://scripts/visuals/marcus_arena_figure.gd")
const Sandbox := preload("res://scripts/domain/world_model.gd")
const Combat := preload("res://scripts/domain/combat_actions.gd")
const Roles := preload("res://scripts/visuals/combat_motion_roles.gd")
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const CameraSolver := preload("res://scripts/world/camera_obstruction.gd")
const Atmosphere := preload("res://scripts/rendering/viva_roma_atmosphere.gd")
const Pad := preload("res://scripts/ui/touch_pad.gd")
const Look := preload("res://scripts/ui/touch_look.gd")
const Action := preload("res://scripts/ui/touch_action.gd")
const SafeArea := preload("res://scripts/ui/safe_area.gd")
const SPAWN := Vector3(3.0, 0.06, 8.0)
# The maximum right-wrist orientation on Marcus' embedded train track occurs
# at source time 0.52 s of 0.88 s. After this key the hand returns to rest.
const TRAIN_RETURN_KEY := 0.52
const CAPTIONS := {"idle":"Stand", "brake":"Abbremsen", "ready":"Bereitschaft", "action":"Übungsbewegung", "recover":"Abfangen"}
var profile := "balanced"
var paused := false
var phase := "idle"
var player: CharacterBody3D
var figure: Person
var camera: Camera3D
var monument: Monument
var _camera_solver := CameraSolver.new()
var _camera_previous := Vector3.INF
var _yaw := 0.0
var _pitch := -0.10
var _distance := 3.40
var _running := false
var practice := Sandbox.new()
var _with_beat := false
var _displayed_stamina := -1
var _displayed_gait := ""
var _controls := Control.new()
var _pad := Pad.new()
var _look := Look.new()
var _pace: Button
var _beat: Button
var _guard: Button
var _pause: Button
var _status := Label.new()


static func originals_installed() -> bool:
	if not Marcus.installed():
		return false
	for part: String in ["arena", "collision", "structure", "modules", "far"]:
		if not ResourceLoader.exists(Monument.DIR + "colosseum_" + part + ".glb", "PackedScene"):
			return false
	return FileAccess.file_exists(Monument.DIR + "colosseum_layout.json")


func _ready() -> void:
	name = "MarcusArena"
	_build_controls()
	if not originals_installed():
		_unavailable()
		return
	monument = Monument.new()
	monument.name = "FlavianAmphitheatre"
	monument.profile = profile
	monument.world_jdn = Calendar.to_jdn(100, 6, 1)
	add_child(monument)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -24, 0)
	sun.shadow_enabled = profile != "low"
	Atmosphere.configure_sun(sun, profile)
	add_child(sun)
	player = CharacterBody3D.new()
	player.name = "ControlledMarcus"
	player.collision_layer = 2
	player.collision_mask = 1
	player.floor_snap_length = 0.24
	player.safe_margin = 0.002
	player.position = SPAWN
	add_child(player)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.72
	capsule.radius = 0.28
	shape.shape = capsule
	shape.position.y = 0.90
	player.add_child(shape)
	figure = Person.new()
	figure.name = "Figure"
	figure.profile = profile
	figure.detail = 0
	player.add_child(figure)
	figure.arena_marcus = true
	figure.configure("companion", "italia", 12)
	if not Marcus.owns(figure.active_model_path) or figure.animator == null or not figure.animator.has_animation("train") or not figure.animator.has_animation("block"):
		figure.hide()
		_unavailable()
		return
	figure.set_equipment(false, false)
	figure.fit_marcus_arena_floor = true
	practice.new_game("italia", true, true, true)
	camera = Camera3D.new()
	camera.name = "ThirdPersonCam"
	camera.current = true
	camera.fov = 58.0
	camera.near = 0.08
	camera.far = 1200.0
	camera.environment = Atmosphere.environment(profile)
	add_child(camera)
	_update_camera(1.0)
	_update_status()


func _unavailable() -> void:
	_status.text = "Arenatraining nicht verfügbar. Originalfigur oder Arenamodell fehlt."
	_beat.disabled = true
	_guard.disabled = true
	_pace.disabled = true
	_pause.disabled = true
	_pad.hide()
	set_physics_process(false)


func _build_controls() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	hud.add_child(_controls)
	_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls.add_child(_look)
	_look.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_look.look_changed.connect(func(motion: Vector2):
		if not paused:
			_yaw = wrapf(_yaw - motion.x * 0.004, -PI, PI)
			_pitch = clampf(_pitch - motion.y * 0.003, -0.75, 0.45))
	_look.zoom_changed.connect(func(factor: float):
		if not paused:
			_distance = clampf(_distance * factor, 1.6, 7.0))
	_controls.add_child(_pad)
	_controls.add_child(_status)
	_status.add_theme_font_size_override("font_size", 19)
	_status.add_theme_constant_override("outline_size", 6)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pace = _button("Rennen", _toggle_pace)
	_beat = _button("Übung", request_beat)
	_guard = _button("Deckung", func(): request_beat(false))
	_pause = _button("Pause", func(): set_paused(not paused))
	var leave := _button("Menü", func(): leave_requested.emit())
	leave.name = "Leave"
	get_viewport().size_changed.connect(_layout)
	_layout()


func _toggle_pace() -> void:
	_running = not _running
	_pace.text = "Gehen" if _running else "Rennen"


func _button(caption: String, callback: Callable) -> Button:
	var button := Action.new()
	button.text = caption
	button.add_theme_font_size_override("font_size", 18)
	button.size = Vector2(102, 52)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	_controls.add_child(button)
	return button


func _layout() -> void:
	var safe := SafeArea.for_viewport(get_viewport())
	_controls.position = safe.position + Vector2(10, 10)
	_controls.size = safe.size - Vector2(20, 20)
	var size := _controls.size
	_status.position = Vector2(0, 0)
	_pad.size = Vector2(148, 148)
	_pad.position = Vector2(0, size.y - 150)
	_pace.position = Vector2(size.x - 212, size.y - 56)
	_guard.position = Vector2(size.x - 102, size.y - 114)
	_beat.position = Vector2(size.x - 102, size.y - 56)
	_pause.position = Vector2(size.x - 212, 0)
	_controls.get_node("Leave").position = Vector2(size.x - 102, 0)


func request_beat(with_beat: bool = true) -> void:
	if not paused and phase == "idle" and is_instance_valid(figure) and figure.is_visible_in_tree() and player.is_on_floor():
		_with_beat = with_beat
		_phase("brake")


func _physics_process(delta: float) -> void:
	if paused or not is_instance_valid(camera):
		return
	var axis: Vector2 = _pad.axis
	axis.x += float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	axis.y += float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	var direction := Vector3(axis.x, 0, axis.y).limit_length(1.0).rotated(Vector3.UP, _yaw)
	var previous_yaw := figure.rotation.y
	City.advance_planar_motion(player, figure, direction, _running or Input.is_physical_key_pressed(KEY_SHIFT), phase != "idle", delta)
	player.velocity.y = -0.3 if player.is_on_floor() else player.velocity.y - 19.6 * delta
	var before := player.position
	player.move_and_slide()
	var travel := Vector2(player.position.x - before.x, player.position.z - before.z)
	figure.drive(travel.length() / delta, angle_difference(previous_yaw, figure.rotation.y) / delta)
	Combat.advance(practice.data, delta)
	_advance_beat()
	figure.winded = float(practice.data.village.unarmed.stamina) < Combat.GUARD_COST
	if (phase == "idle" and figure.clip != _displayed_gait) or floori(float(practice.data.village.unarmed.stamina)) != _displayed_stamina:
		_update_status()
	if player.position.y < -8.0:
		player.position = SPAWN
		player.velocity = Vector3.ZERO
		figure.reset_motion()
		_phase("idle")
		_camera_solver.reset()
		_camera_previous = Vector3.INF
	_update_camera(delta)


func _advance_beat() -> void:
	match phase:
		"brake":
			if player.is_on_floor() and Vector2(player.velocity.x, player.velocity.z).length() < 0.01:
				var accepted := Combat.execute(practice.data, "village_unarmed_guard", {})
				if not accepted.ok:
					_phase("idle")
					return
				figure.cue("block")
				_phase("ready")
		"ready":
			if float(practice.data.village.unarmed.guard_remaining) <= Combat.EPSILON:
				if _with_beat:
					figure.cue("train")
					_phase("action")
				else:
					figure.cancel_action()
					_phase("idle")
		"action":
			if figure.clip == "train" and figure.animator.current_animation_position >= TRAIN_RETURN_KEY:
				_phase("recover")
		"recover":
			if figure.clip != "train":
				_phase("idle")


func _phase(next: String) -> void:
	phase = next
	_beat.disabled = phase != "idle"
	_guard.disabled = phase != "idle"
	_update_status()


func _update_status() -> void:
	_displayed_gait = figure.clip if is_instance_valid(figure) else ""
	var label := str(CAPTIONS.get(phase, ""))
	if phase == "idle":
		label = str({"march":"Gehen", "run":"Laufen"}.get(_displayed_gait, label))
	var combat: Dictionary = practice.data.village.unarmed
	_displayed_stamina = floori(float(combat.stamina))
	if phase == "idle" and Roles.player_phase(combat, {}, Combat.GUARD_COST) == "winded":
		label = str(Roles.PHASE_LABELS.winded)
	_status.text = "Marcus · Arenatraining\n%s · Ausdauer %d/100" % ["Pausiert" if paused else label, _displayed_stamina]


func set_paused(value: bool) -> void:
	if paused == value or not is_instance_valid(camera):
		return
	paused = value
	_pad.reset()
	_look.reset()
	figure.set_process(not paused)
	_pad.visible = not paused
	_look.visible = not paused
	_guard.visible = not paused
	_beat.visible = not paused
	_pace.visible = not paused
	_pause.text = "Weiter" if paused else "Pause"
	_update_status()


func _update_camera(delta: float) -> void:
	var anchor := player.position + Vector3(0, 1.0, 0)
	var wanted := anchor + Vector3(0, 0, _distance).rotated(Vector3.RIGHT, _pitch).rotated(Vector3.UP, _yaw)
	var placed := _camera_solver.place(get_world_3d().direct_space_state, anchor, wanted, _camera_previous, 1.0 - exp(-12.0 * delta), [player.get_rid()])
	if placed.is_finite() and placed.distance_squared_to(anchor) > 0.001:
		camera.position = placed
		_camera_previous = placed
		camera.look_at(anchor)


func _unhandled_input(event: InputEvent) -> void:
	if not paused and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		request_beat()
		get_viewport().set_input_as_handled()
