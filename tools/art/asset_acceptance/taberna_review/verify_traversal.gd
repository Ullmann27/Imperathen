extends SceneTree
## No test-side translation after spawn: all travel uses CharacterCore motion.

const CHARACTER: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")
const CameraSolver = preload("res://scripts/world/camera_obstruction.gd")
const REFERENCE_LAYER: int = 1 << 19
var _world: Node3D
var _camera: Camera3D
var _cases: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame
		await process_frame


func _point(value: Array) -> Vector3:
	return Vector3(float(value[0]), float(value[1]), float(value[2]))


func _array(point: Vector3) -> Array[float]:
	return [point.x, point.y, point.z]


func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _sample(actor: CharacterCore, solver: CameraSolver, metrics: Dictionary) -> void:
	metrics.samples += 1
	if not actor.is_character_ready() or not actor.global_position.is_finite() or not actor.velocity.is_finite():
		metrics.invalid_samples += 1
		return
	metrics.min_feet_y = minf(float(metrics.min_feet_y), actor.global_position.y)
	metrics.max_feet_y = maxf(float(metrics.max_feet_y), actor.global_position.y)
	metrics.peak_speed = maxf(float(metrics.peak_speed), actor.get_planar_speed())
	var capsule_node: CollisionShape3D = actor.get_node("CollisionShape3D") as CollisionShape3D
	var original: CapsuleShape3D = capsule_node.shape as CapsuleShape3D
	var inner: CapsuleShape3D = CapsuleShape3D.new()
	inner.radius = original.radius - 0.002
	inner.height = original.height - 0.004
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = inner
	query.transform = capsule_node.global_transform
	query.margin = 0.0
	query.collision_mask = 1 | REFERENCE_LAYER
	query.collide_with_areas = false
	query.exclude = [actor.get_rid()]
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		metrics.body_overlaps += 1
		var contacts: PackedVector3Array = space.collide_shape(query, 16)
		for index: int in range(0, contacts.size() - 1, 2):
			metrics.max_overlap_depth = maxf(float(metrics.max_overlap_depth), contacts[index].distance_to(contacts[index + 1]))
		if (metrics.overlap_positions as Array).size() < 16:
			metrics.overlap_positions.append(_array(actor.global_position))
	for bone: StringName in [&"Foot_L", &"Foot_R", &"Head"]:
		var pose: Transform3D = actor.get_bone_world_transform(bone)
		if not pose.origin.is_finite() or not pose.basis.is_finite():
			metrics.invalid_samples += 1
	var anchor: Vector3 = actor.global_position + Vector3.UP * 1.25
	var wanted: Vector3 = anchor + actor.global_basis.z * 3.0 + Vector3.UP * 0.65
	var excluded: Array[RID] = [actor.get_rid()]
	var previous: Vector3 = _camera.global_position if bool(metrics.camera_started) else Vector3.INF
	var placed: Vector3 = solver.place(space, anchor, wanted, previous, 1.0 - exp(-12.0 / 60.0), excluded, 0.65)
	if not placed.is_finite():
		metrics.camera_unavailable += 1
		return
	metrics.camera_started = true
	_camera.global_position = placed
	if placed.distance_squared_to(anchor) > 0.000001:
		_camera.look_at(anchor, Vector3.UP)
	metrics.camera_min_planar_distance = minf(float(metrics.camera_min_planar_distance), _distance(placed, anchor))
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.24
	query.shape = sphere
	query.margin = 0.015
	query.transform = Transform3D(Basis.IDENTITY, placed)
	if not space.intersect_shape(query, 1).is_empty():
		metrics.camera_overlaps += 1


func _walk(label: String, start: Vector3, target: Vector3, navigation: bool, wall: bool) -> void:
	var actor: CharacterCore = CHARACTER.instantiate() as CharacterCore
	actor.position = Vector3(start.x, 0.35, start.z)
	var rejections: Array[String] = []
	actor.command_rejected.connect(func(reason: String) -> void: rejections.append(reason))
	_world.add_child(actor)
	await _frames(45)
	var initial_grounded: bool = actor.is_on_floor()
	var solver: CameraSolver = CameraSolver.new()
	var metrics: Dictionary = {
		"samples": 0, "invalid_samples": 0, "body_overlaps": 0, "camera_overlaps": 0,
		"camera_unavailable": 0, "camera_started": false, "camera_min_planar_distance": 999.0,
		"min_feet_y": actor.global_position.y, "max_feet_y": actor.global_position.y,
		"peak_speed": 0.0, "max_overlap_depth": 0.0, "overlap_positions": [], "trace": []
	}
	var agent: NavigationAgent3D = actor.get_node("NavigationAgent3D") as NavigationAgent3D
	agent.target_desired_distance = 0.10
	agent.path_max_distance = 0.40
	var path: PackedVector3Array = PackedVector3Array()
	if navigation:
		agent.target_position = target
		agent.get_next_path_position()
		await _frames(2)
		agent.get_next_path_position()
		path = agent.get_current_navigation_path()
	var endpoint_error: float = _distance(path[path.size() - 1], target) if not path.is_empty() else 999.0
	var interior: bool = true
	if navigation and label.begins_with("dining_"):
		for point: Vector3 in path:
			if absf(point.x) > 5.02 or absf(point.z) > 4.03:
				interior = false
	var reached: bool = false
	var limit: int = 180 if wall else (2400 if navigation else 360)
	for frame: int in range(limit):
		var remaining: float = _distance(actor.global_position, target)
		if remaining <= 0.10 and not wall:
			reached = true
			break
		var next: Vector3 = agent.get_next_path_position() if navigation else target
		var direction: Vector3 = next - actor.global_position
		direction.y = 0.0
		var amount: float = 1.0 if wall else clampf(minf(remaining, direction.length()) / 0.35, 0.15, 1.0)
		actor.request_motion(direction, amount, CharacterCore.Gait.WALK)
		await _frames(1)
		_sample(actor, solver, metrics)
		if frame % 12 == 0:
			metrics.trace.append({"frame": frame, "position": _array(actor.global_position), "speed": actor.get_planar_speed()})
	actor.stop_motion()
	await _frames(45)
	_sample(actor, solver, metrics)
	var final_distance: float = _distance(actor.global_position, target)
	var passed: bool = (actor.is_character_ready() and initial_grounded and actor.is_on_floor()
		and rejections.is_empty() and int(metrics.invalid_samples) == 0 and int(metrics.body_overlaps) == 0
		and int(metrics.camera_overlaps) == 0 and int(metrics.camera_unavailable) == 0
		and float(metrics.peak_speed) <= 1.50)
	passed = passed and (final_distance > 0.4 and actor.get_planar_speed() < 0.03 if wall else reached and final_distance <= 0.20)
	if navigation:
		passed = passed and endpoint_error <= 0.15 and interior
	var result: Dictionary = {
		"name": label, "passed": passed, "navigation": navigation, "wall_control": wall,
		"start": _array(start), "target": _array(target), "final": _array(actor.global_position),
		"final_distance": final_distance, "grounded_start": initial_grounded, "grounded_end": actor.is_on_floor(),
		"reached": reached, "rejections": rejections, "path_points": path.size(),
		"path_endpoint_error": endpoint_error if navigation else 0.0, "interior_route": interior, "metrics": metrics
	}
	_cases.append(result)
	print("TABERNA_CASE ", label, " ", "PASS" if passed else "FAIL", " distance=", final_distance,
		" overlaps=", metrics.body_overlaps, " camera=", metrics.camera_overlaps)
	actor.free()
	await _frames(2)


func _run() -> void:
	var saved: PackedScene = load("res://assets/taberna_world.tscn") as PackedScene
	if saved == null:
		push_error("Saved TabernaWorld is missing")
		quit(1)
		return
	_world = saved.instantiate() as Node3D
	root.add_child(_world)
	# Validation-only reference layer never participates in CharacterCore motion
	# or camera placement. It independently detects missed visual geometry.
	var reference: ConcavePolygonShape3D = load("res://assets/taberna_reference_collision.res") as ConcavePolygonShape3D
	if reference == null or reference.get_faces().size() != 75818 * 3:
		push_error("Independent full-detail reference collision is missing")
		_world.free()
		quit(1)
		return
	var reference_body: StaticBody3D = StaticBody3D.new()
	reference_body.name = "ValidationReference"
	reference_body.collision_layer = REFERENCE_LAYER
	reference_body.collision_mask = 0
	_world.add_child(reference_body)
	var reference_shape: CollisionShape3D = CollisionShape3D.new()
	reference_shape.shape = reference
	reference_body.add_child(reference_shape)
	_camera = Camera3D.new()
	_world.add_child(_camera)
	_camera.current = true
	await _frames(3)
	var profile: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://probes.json")) as Dictionary
	for value: Variant in profile.probes:
		var probe: Dictionary = value as Dictionary
		if not bool(probe.expected_clear):
			continue
		var a: Vector3 = _point(probe["from"] as Array)
		var b: Vector3 = _point(probe["to"] as Array)
		await _walk(String(probe.name) + "_forward", a, b, false, false)
		await _walk(String(probe.name) + "_reverse", b, a, false, false)
	await _walk("front_wall", Vector3(1.45, 0, 4.95), Vector3(1.45, 0, 3.65), false, true)
	await _walk("right_wall", Vector3(5.9, 0, 0), Vector3(4.45, 0, 0), false, true)
	await _walk("left_wall", Vector3(-5.9, 0, 0), Vector3(-4.45, 0, 0), false, true)
	var routes: Array[Dictionary] = [
		{"name": "front_dining", "a": Vector3(0, 0, 5.4), "b": Vector3(0, 0, 1.5)},
		{"name": "dining_counter", "a": Vector3(0, 0, 1.5), "b": Vector3(-3.15, 0, 0.3)},
		{"name": "dining_kitchen", "a": Vector3(0, 0, 0.3), "b": Vector3(-3.25, 0, -3.4)},
		{"name": "dining_guest_a", "a": Vector3(0, 0, 0.3), "b": Vector3(1.1, 0, -2.3)},
		{"name": "dining_guest_b", "a": Vector3(0, 0, 0.3), "b": Vector3(4.55, 0, -2.35)},
		{"name": "kitchen_rear", "a": Vector3(-3.25, 0, -3.4), "b": Vector3(-3.675, 0, -5.4)}
	]
	for route: Dictionary in routes:
		await _walk(String(route.name) + "_forward", route.a as Vector3, route.b as Vector3, true, false)
		await _walk(String(route.name) + "_reverse", route.b as Vector3, route.a as Vector3, true, false)
	var failures: int = 0
	var samples: int = 0
	for result: Dictionary in _cases:
		failures += 0 if bool(result.passed) else 1
		samples += int(result.metrics.samples)
	var report: Dictionary = {"status": "passed" if failures == 0 and _cases.size() == 45 else "failed",
		"engine": Engine.get_version_info(), "cases": _cases, "case_count": _cases.size(),
		"failed_cases": failures, "physical_samples": samples, "capsule_inner_skin_m": 0.002,
		"independent_reference_triangles": 75818, "reference_layer_mask": REFERENCE_LAYER,
		"scope": "Original CharacterCore movement and actual CameraObstruction placements in saved collision/navigation",
		"not_verified": ["GPU pixels", "mobile performance", "campaign integration", "APK"]}
	var file: FileAccess = FileAccess.open("res://traversal_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	_world.free()
	print("TABERNA_TRAVERSAL ", report.status, " cases=", _cases.size(), " failures=", failures, " samples=", samples)
	quit(0 if report.status == "passed" else 1)
