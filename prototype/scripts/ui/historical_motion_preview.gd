extends SubViewportContainer
## Menu-only review of the exact I-00 Caesar placeholder. No mission/world nodes.

const Person := preload("res://scripts/visuals/village_person.gd")
const Motion18 := preload("res://scripts/visuals/motion18_profile.gd")
const People := preload("res://scripts/domain/political_persons.gd")
const OFFICER := "res://assets/characters/frontier_officer_0.glb"
const TAKE := "Caesar_ProudWalk"

var actor: Node3D
var auto_animate := true
var authored := true
var applied_bones := 0
var _bound := false
var _seconds := 0.0
var _layer := Motion18.new()
var _viewport := SubViewport.new()


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.name = "HistoricalMotionViewport"
	_viewport.own_world_3d = true
	_viewport.size = Vector2i(640, 480)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	var stage := Node3D.new()
	_viewport.add_child(stage)
	_build_set(stage)
	if not ResourceLoader.exists(OFFICER, "PackedScene"):
		return
	actor = Person.new()
	actor.name = "Caesar_I00_Officer"
	actor.set_meta("historical_identity", People.CAESAR)
	actor.set_meta("historical_visual_status", "placeholder_pending_reference_review")
	actor.detail = 0
	actor.position.y = 0.90
	actor.set_cinematic_detail(true)
	stage.add_child(actor)
	actor.configure_resident("italia", 42, "officer", 0, null)
	actor.set_process(false)
	actor.set_physics_process(false)
	if actor.active_model_path != OFFICER:
		actor.hide()
		return
	_bound = _layer.bind(actor._motion.skeleton, TAKE, People.CAESAR)
	sample_at(0.0)


func is_bound() -> bool:
	return _bound


func sample_at(seconds: float, use_authored: bool = true) -> void:
	if not _bound:
		return
	_layer.restore()
	var phase := fposmod(seconds, _layer.duration()) / _layer.duration()
	actor.sample_pose("march", phase)
	# Native stride, equipment and feet stay unchanged. Only the eight
	# selected authored upper-body tracks personalize the gallery walk.
	applied_bones = _layer.apply(seconds, 0.85) if use_authored else 0


func _process(delta: float) -> void:
	if auto_animate and is_visible_in_tree() and _bound:
		_seconds = fposmod(_seconds + delta, _layer.duration())
		sample_at(_seconds, authored)


func _build_set(stage: Node3D) -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#283738")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dce8f5")
	environment.ambient_light_energy = 0.62
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, 152.0, 0.0)
	sun.light_energy = 1.17
	sun.light_color = Color("#ffecd6")
	sun.shadow_enabled = true
	stage.add_child(sun)
	var floor_visual := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(70, 70)
	floor_visual.mesh = floor_mesh
	floor_visual.position.y = -0.02
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#555b57")
	floor_material.roughness = 0.93
	floor_visual.material_override = floor_material
	stage.add_child(floor_visual)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.32
	camera.position = Vector3(2.2, 1.76, -4.2)
	stage.add_child(camera)
	camera.look_at(Vector3(0, 0.96, 0))
	camera.current = true
