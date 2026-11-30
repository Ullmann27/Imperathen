extends SceneTree
## Actual OpeningDirector and native physics with bounded scenery fixtures.
## Frustum/occlusion checks do not claim imported-character or device acceptance.

const Director = preload("res://scripts/cinematic/opening_director.gd")

class SpeakingFigure extends Node3D:
	var pinned := false
	var samples := 0
	var eyes := Vector3(0.0, 0.54, 0.0)
	func gaze_anchor() -> Vector3:
		return to_global(eyes)
	func set_cinematic_detail(value: bool) -> void:
		pinned = value
	func sample_pose(_action: String, _phase: float) -> void:
		samples += 1
	func reset_motion() -> void:
		pass

class FilmWorld extends Node3D:
	var companion: Node3D
	var figure: SpeakingFigure
	func get_cinematic_anchor(key: String) -> Vector3:
		return companion.global_position if key == "companion" else global_position
	func get_cinematic_figure(id: String) -> Node3D:
		return figure if id == "marcus" and figure.is_visible_in_tree() else null

var checks := 0
var failures: Array[String] = []
var world: FilmWorld
var director: Node3D
var gameplay: Camera3D
var obstacles: Array[StaticBody3D] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("OPENING_WELL_CAMERA_FAIL: " + label)


func _run() -> void:
	world = FilmWorld.new()
	root.add_child(world)
	gameplay = Camera3D.new()
	gameplay.name = "WorldCamera"
	world.add_child(gameplay)
	gameplay.position = Vector3(2.0, 3.0, 10.0)
	gameplay.make_current()
	world.companion = Node3D.new()
	world.companion.name = "Marcus"
	world.add_child(world.companion)
	world.companion.position = Vector3(-3.0, 0.0, 4.0)
	world.figure = SpeakingFigure.new()
	world.figure.name = "Figure"
	world.figure.position.y = 0.9
	world.companion.add_child(world.figure)
	director = Director.new()
	world.add_child(director)
	_check(director.setup(world), "Production director accepts the fixture world")
	var original_actor := world.companion.transform
	var original_figure := world.figure.transform
	var original_camera := gameplay.transform
	await physics_frame
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1180, 1312)]:
		root.size = viewport_size
		director.play("well", 8.0)
		_check(world.figure.pinned, "Visible well speaker is detail-locked: " + str(viewport_size))
		for phase: float in [0.0, 0.5, 1.0]:
			director.sample("well", phase)
			_check_framing("Open well " + str(viewport_size) + " / " + str(phase))
		director.finish()
		_check(not world.figure.pinned, "Finish releases the well detail lock")
	root.size = Vector2i(1280, 720)
	# A narrow actual physics obstacle blocks the old authored view. The camera
	# must choose a verified angle; moving or hiding Marcus is not a solution.
	director.play("well", 8.0, true)
	var eye := world.figure.gaze_anchor()
	var original_lens: Vector3 = director.camera.global_position
	var obstruction := eye.lerp(original_lens, 0.48)
	_wall(obstruction, Vector3(0.65, 2.4, 0.65))
	await physics_frame
	_check(not _line_clear(eye, original_lens), "Negative control: original well view is obstructed")
	director.sample("well", 0.5)
	_check_framing("Blocked well view")
	_check(_line_clear(eye, director.camera.global_position), "Selected well view has an unobstructed eye line")
	_check(_lens_clear(director.camera.global_position), "Selected well lens clears actual scenery")
	_clear_walls()
	await physics_frame
	director.sample("well", 0.5)
	var free_lens: Vector3 = director.camera.global_position
	_wall(free_lens, Vector3(0.45, 0.45, 0.45))
	await physics_frame
	_check(not _lens_clear(free_lens), "Negative control: authored lens overlaps scenery")
	director.sample("well", 0.5)
	_check(_lens_clear(director.camera.global_position), "Well shot rejects an overlapping authored lens")
	_check(_line_clear(eye, director.camera.global_position), "Lens recovery retains the subject eye line")
	_check_framing("Overlapping well lens")
	var held_transform: Transform3D = director.camera.global_transform
	director.sample("well", 0.0)
	_check(director.camera.global_transform.is_equal_approx(held_transform), "Reduced motion retains the same verified well composition")
	director.finish()
	_clear_walls()
	await physics_frame
	world.companion.hide()
	var previous_samples := world.figure.samples
	director.play("well", 8.0)
	_check(not world.figure.pinned and not world.figure.is_visible_in_tree(), "Absent Marcus is neither detail-locked nor made visible")
	_check(world.figure.samples == previous_samples, "Hidden Marcus is not posed as an active speaker")
	director.finish()
	world.companion.show()
	_check(world.companion.transform == original_actor and world.figure.transform == original_figure, "Camera correction preserves actor position, rotation and scale")
	_check(gameplay.transform == original_camera and gameplay.current, "Finish restores original gameplay camera ownership and transform")
	world.free()
	print("OPENING_WELL_CAMERA_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("OPENING_WELL_CAMERA_PASS" if failures.is_empty() else "OPENING_WELL_CAMERA_FAILED")
	quit(0 if failures.is_empty() else 1)


func _check_framing(label: String) -> void:
	var camera: Camera3D = director.camera
	_check(camera.global_position.is_finite(), label + ": finite camera")
	for at: Vector3 in [world.figure.gaze_anchor(), world.figure.global_position]:
		_check(camera.is_position_in_frustum(at), label + ": visible head and torso sample")


func _wall(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	world.add_child(body)
	body.global_position = at
	obstacles.append(body)


func _clear_walls() -> void:
	for obstacle: StaticBody3D in obstacles:
		obstacle.free()
	obstacles.clear()


func _line_clear(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.hit_from_inside = true
	return world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _lens_clear(at: Vector3) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.margin = 0.015
	query.collision_mask = 1
	query.collide_with_areas = false
	query.transform = Transform3D(Basis.IDENTITY, at)
	return world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
