extends SubViewportContainer
## Stationary gallery view of a signed original. The viewport has its own world.
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Registry := preload("res://scripts/visuals/meshy_character_registry.gd")

var model: Node3D
var actor_id := ""
var model_path := ""
var bounds := AABB()
var _view := SubViewport.new()
var _camera := Camera3D.new()


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_view.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.make_current()
	for direction: Vector3 in [Vector3(-0.45, -0.65, -1), Vector3(0.65, -0.10, 0.45)]:
		var light := DirectionalLight3D.new()
		_view.add_child(light)
		light.look_at(direction)
		light.light_energy = 1.15 if direction.z < 0.0 else 0.6
	resized.connect(_frame)


func clear_model() -> void:
	if is_instance_valid(model):
		_view.remove_child(model)
		model.free()
	model = null
	actor_id = ""
	model_path = ""
	bounds = AABB()
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()


func present(id: String) -> bool:
	clear_model()
	var source: String = Registry.OWNER_STORY.get(id, "")
	if source.is_empty() or not Cast.complete(id):
		return false
	var path := Registry.PATH % [source, 0]
	if not Cast.accepts(id,path):
		return false
	var scene := ResourceLoader.load(path,"PackedScene") as PackedScene
	if scene == null:
		return false
	model = scene.instantiate() as Node3D
	if model == null:
		return false
	_view.add_child(model)
	var player := model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if player != null and player.has_animation("idle"):
		player.play("idle")
		player.seek(0.0,true)
		player.pause()
	var measured := false
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh != null and mesh.is_visible_in_tree():
			var box := mesh.global_transform * mesh.get_aabb()
			bounds = bounds.merge(box) if measured else box
			measured = true
	if not measured or bounds.size.y < 0.01 or not bounds.is_finite():
		clear_model()
		return false
	model_path = path
	actor_id = id
	show()
	_frame()
	return true


func _frame() -> void:
	if not is_instance_valid(model) or bounds.size.y < 0.01:
		return
	var center := bounds.get_center()
	_camera.position = center + Vector3.BACK * (bounds.size.length() + 1.0)
	_camera.look_at(center)
	var aspect := maxf(size.x, 1.0) / maxf(size.y, 1.0)
	_camera.size = maxf(bounds.size.y, bounds.size.x / aspect) * 1.10
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
