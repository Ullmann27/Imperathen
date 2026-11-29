extends Node3D
## Isolated review input: delegates all actor motion and camera obstruction.

const CHARACTER: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")
const CameraSolver = preload("res://scripts/world/camera_obstruction.gd")
const POINTS: Dictionary[StringName, Vector3] = {
	&"Halle": Vector3(0, 0.08, 0.3), &"Tresen": Vector3(-3.15, 0.08, 0.3),
	&"Kueche": Vector3(-3.25, 0.08, -3.4), &"Zimmer A": Vector3(1.1, 0.08, -2.3),
	&"Zimmer B": Vector3(4.55, 0.08, -2.35), &"Hintereingang": Vector3(-3.675, 0, -5.4)
}
var _world: Node3D
var _actor: CharacterCore
var _agent: NavigationAgent3D
var _camera: Camera3D
var _solver: CameraSolver = CameraSolver.new()
var _status: Label
var _touch: Dictionary[int, bool] = {}
var _route_active: bool = false
var _target: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _camera_rise: float = 0.65
var _camera_available: bool = false
var _previous_camera: Vector3 = Vector3.INF
var _label_time: float = 0.0


func _ready() -> void:
	var packed: PackedScene = load("res://assets/taberna_world.tscn") as PackedScene
	if packed == null:
		push_error("Build assets/taberna_world.tscn with run_taberna_review.py first")
		set_process(false)
		set_physics_process(false)
		return
	_world = packed.instantiate() as Node3D
	add_child(_world)
	_camera = Camera3D.new()
	_camera.name = "ReviewCamera"
	_camera.near = 0.05
	_camera.current = true
	add_child(_camera)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -25, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.30, 0.33, 0.36)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.78, 0.80, 0.82)
	environment.ambient_light_energy = 0.65
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	_build_ui()
	reset_review()


func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ReviewUI"
	add_child(layer)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	layer.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	var instructions: Label = Label.new()
	instructions.text = "TABERNA 01 · Begehbare Prüfszene\nWASD / Pfeile: gehen · Umschalt: laufen · R: zurücksetzen\nKamera: rechte Maustaste ziehen / Bildschirm ziehen · Zielknöpfe: Raum aufsuchen"
	instructions.add_theme_font_size_override("font_size", 18)
	column.add_child(instructions)
	var destinations: HFlowContainer = HFlowContainer.new()
	column.add_child(destinations)
	for point: StringName in POINTS:
		var button: Button = Button.new()
		button.text = String(point)
		button.custom_minimum_size = Vector2(108, 52)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: go_to_review_point(point))
		destinations.add_child(button)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 18)
	column.add_child(_status)
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var directions: HBoxContainer = HBoxContainer.new()
	column.add_child(directions)
	var labels: Dictionary[int, String] = {KEY_A: "Links", KEY_W: "Vor", KEY_S: "Zurück", KEY_D: "Rechts"}
	for key: int in labels:
		var button: Button = Button.new()
		button.text = labels[key]
		button.custom_minimum_size = Vector2(100, 60)
		button.focus_mode = Control.FOCUS_NONE
		button.button_down.connect(func() -> void: _touch[key] = true)
		button.button_up.connect(func() -> void: _touch.erase(key))
		directions.add_child(button)
	var reset: Button = Button.new()
	reset.text = "Zurücksetzen"
	reset.custom_minimum_size = Vector2(140, 60)
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(reset_review)
	directions.add_child(reset)


func reset_review() -> void:
	if not is_instance_valid(_world):
		return
	if is_instance_valid(_actor):
		_actor.free()
	_actor = CHARACTER.instantiate() as CharacterCore
	_actor.position = Vector3(0, 0.35, 5.4)
	_world.add_child(_actor)
	_agent = _actor.get_node("NavigationAgent3D") as NavigationAgent3D
	_agent.target_desired_distance = 0.10
	_agent.path_max_distance = 0.40
	_route_active = false
	_touch.clear()
	_solver.reset()
	_previous_camera = Vector3.INF
	_camera_available = false


func go_to_review_point(point: StringName) -> bool:
	if not POINTS.has(point) or not is_instance_valid(_actor) or not _actor.is_character_ready():
		return false
	_target = POINTS[point]
	_agent.target_position = _target
	_route_active = true
	return true


func get_review_state() -> Dictionary:
	return {"ready": is_instance_valid(_actor) and _actor.is_character_ready(),
		"camera_available": _camera_available, "navigating": _route_active,
		"position": _actor.global_position if is_instance_valid(_actor) else Vector3.ZERO}


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode == KEY_R:
			reset_review()
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_yaw -= motion.relative.x * 0.006
		_camera_rise = clampf(_camera_rise + motion.relative.y * 0.006, 0.2, 1.2)
	if event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		_yaw -= drag.relative.x * 0.006
		_camera_rise = clampf(_camera_rise + drag.relative.y * 0.006, 0.2, 1.2)


func _pressed(key: int, alternative: int) -> bool:
	return bool(_touch.get(key, false)) or Input.is_physical_key_pressed(key) or Input.is_physical_key_pressed(alternative)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_actor) or not _actor.is_character_ready():
		return
	var axes: Vector2 = Vector2(float(_pressed(KEY_D, KEY_RIGHT)) - float(_pressed(KEY_A, KEY_LEFT)),
		float(_pressed(KEY_S, KEY_DOWN)) - float(_pressed(KEY_W, KEY_UP)))
	var direction: Vector3 = Vector3(axes.x, 0, axes.y).rotated(Vector3.UP, _yaw)
	var amount: float = minf(axes.length(), 1.0)
	if not axes.is_zero_approx():
		_route_active = false
	elif _route_active:
		var next: Vector3 = _agent.get_next_path_position()
		var remaining: float = Vector2(_target.x - _actor.global_position.x, _target.z - _actor.global_position.z).length()
		if remaining <= 0.10 or _agent.is_navigation_finished():
			_route_active = false
		else:
			direction = next - _actor.global_position
			direction.y = 0.0
			amount = clampf(minf(remaining, direction.length()) / 0.35, 0.15, 1.0)
	if amount > 0.0:
		_actor.request_motion(direction, amount, CharacterCore.Gait.RUN if Input.is_physical_key_pressed(KEY_SHIFT) else CharacterCore.Gait.WALK)
	else:
		_actor.stop_motion()


func _process(delta: float) -> void:
	if not is_instance_valid(_actor) or not _actor.is_character_ready():
		return
	var anchor: Vector3 = _actor.global_position + Vector3.UP * 1.25
	var wanted: Vector3 = anchor + Vector3(0, _camera_rise, 3).rotated(Vector3.UP, _yaw)
	var excluded: Array[RID] = [_actor.get_rid()]
	var placed: Vector3 = _solver.place(_world.get_world_3d().direct_space_state, anchor, wanted,
		_previous_camera, 1.0 - exp(-12.0 * delta), excluded, 0.65)
	_camera_available = placed.is_finite()
	_camera.cull_mask = 0xFFFFF if _camera_available else 0
	if _camera_available:
		_previous_camera = placed
		_camera.global_position = placed
		_camera.look_at(anchor, Vector3.UP)
	_label_time += delta
	if _label_time >= 0.1:
		_label_time = 0.0
		_status.text = "%s · %.2f m/s · Boden: %s" % ["Raumweg aktiv" if _route_active else "Freie Bewegung",
			_actor.get_planar_speed(), "ja" if _actor.is_on_floor() else "nein"]
