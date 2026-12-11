extends VBoxContainer
## Private, static review of two exact source GLBs. Never supplies campaign cast.

signal source_unavailable

const PIN_PATH := "res://assets/meshy/parent_figure_workbench.json"
const IDS := ["Julia", "Silvanus"]
const ORBIT_STEP := PI / 6.0

var model: Node3D
var model_id := ""
var _angle := 0.1
var _bounds := AABB()
var _frame := SubViewportContainer.new()
var _view := SubViewport.new()
var _camera := Camera3D.new()


static func _pins() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PIN_PATH))
	return data if data is Dictionary else {}


static func available() -> bool:
	var pins := _pins()
	var sources: Dictionary = pins.get("sources", {})
	for id: String in IDS:
		var pin: Dictionary = sources.get(id, {})
		if pin.is_empty():
			return false
		var path := "user://" + str(pins.user_subdir) + "/" + id + ".glb"
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null or file.get_length() != int(pin.bytes) or FileAccess.get_sha256(path) != str(pin.sha256):
			return false
	return true


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var note := Label.new()
	note.text = "Eltern-Werkstatt · Statische Originalmodelle in A-Pose, keine Spielfiguren"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	var selectors := HBoxContainer.new()
	add_child(selectors)
	for id: String in IDS:
		var button := _button(id, _select.bind(id))
		selectors.add_child(button)
	_frame.stretch = true
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_frame.add_child(_view)
	_camera.name = "WorkbenchOrbitCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_camera.make_current()
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("323130")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_energy = .66
	_view.add_child(world)
	for direction: Vector3 in [Vector3(-29,-25,0), Vector3(-16,140,0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = direction
		light.light_energy = .67 if direction.y < 0 else .30
		_view.add_child(light)
	_frame.resized.connect(_aim)
	var camera_controls := HBoxContainer.new()
	add_child(camera_controls)
	camera_controls.add_child(_button("Nach links drehen", _orbit.bind(-ORBIT_STEP)))
	camera_controls.add_child(_button("Nach rechts drehen", _orbit.bind(ORBIT_STEP)))


func present(id: String) -> bool:
	if not id in IDS:
		return false
	if model_id == id and is_instance_valid(model):
		return true
	var pins := _pins()
	var sources: Dictionary = pins.get("sources", {})
	var pin: Dictionary = sources.get(id, {})
	if pin.is_empty():
		return false
	var file := FileAccess.open("user://" + str(pins.user_subdir) + "/" + id + ".glb", FileAccess.READ)
	if file == null or file.get_length() != int(pin.bytes):
		return false
	var payload := file.get_buffer(int(pin.bytes))
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(payload)
	if hash.finish().hex_encode() != str(pin.sha256):
		return false
	if is_instance_valid(model):
		model.free()
		model = null
		model_id = ""
	var source := GLTFDocument.new()
	var state := GLTFState.new()
	if source.append_from_buffer(payload, "", state) != OK:
		return false
	var next := source.generate_scene(state, 30, false, false) as Node3D
	if next == null:
		return false
	var meshes := next.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1 or not next.find_children("*", "Skeleton3D", true, false).is_empty() or not next.find_children("*", "AnimationPlayer", true, false).is_empty():
		next.free()
		return false
	_view.add_child(next)
	var mesh := meshes[0] as MeshInstance3D
	var bounds := mesh.global_transform * mesh.get_aabb()
	if not bounds.is_finite() or bounds.size.y < .01:
		next.free()
		return false
	model = next
	model_id = id
	_bounds = bounds
	_angle = .10
	_aim()
	return true


func _select(id: String) -> void:
	if not present(id):
		source_unavailable.emit()


func _button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	return button


func _orbit(angle: float) -> void:
	_angle = wrapf(_angle + angle, -PI, PI)
	_aim()


func _aim() -> void:
	if not is_instance_valid(model):
		return
	var center := _bounds.get_center()
	_camera.position = center + Vector3(sin(_angle) * 4.0, .13, cos(_angle) * 4.0)
	_camera.look_at(center)
	var aspect := maxf(_frame.size.x, 1.0) / maxf(_frame.size.y, 1.0)
	var width := Vector2(_bounds.size.x, _bounds.size.z).length()
	_camera.size = maxf(_bounds.size.y, width / aspect) * 1.14
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
