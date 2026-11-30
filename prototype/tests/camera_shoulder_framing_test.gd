extends SceneTree
## Native collision and projection regression for shoulder-camera composition.
## The body points are measured fixture coordinates, not a rendered character
## or a claim that the full village, animation or Android device was accepted.

const Obstruction = preload("res://scripts/world/camera_obstruction.gd")
const VIEWPORTS: Array[Vector2i] = [Vector2i(1280,720),Vector2i(2184,1968),Vector2i(1080,2520)]
const ANCHOR := Vector3(0.0,1.4,0.0)
const HEAD := Vector3(0.0,1.43,0.0)
const TORSO := Vector3(0.0,0.95,0.0)
const AUTHORED_TARGET := ANCHOR+Vector3(0.36,0.05,-3.6)
var checks := 0
var failures: Array[String] = []
var viewport: SubViewport
var world: Node3D
var camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = VIEWPORTS[0]
	root.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	camera = Camera3D.new()
	world.add_child(camera)
	camera.fov = 54.0
	camera.near = 0.12
	camera.cull_mask = 0x5A3
	camera.make_current()
	await physics_frame
	_test_free_and_degenerate_targets()
	await _test_rear_wall(0.65,1.40,75.0)
	await _test_rear_wall(0.34,4.0,105.0)
	viewport.free()
	for failure: String in failures:
		printerr("FAIL: "+failure)
	print("CAMERA_SHOULDER_FRAMING_RESULT checks=%d failures=%d" % [checks,failures.size()])
	print("CAMERA_SHOULDER_FRAMING_PASS" if failures.is_empty() else "CAMERA_SHOULDER_FRAMING_FAIL")
	quit(0 if failures.is_empty() else 1)


func _wanted() -> Vector3:
	return ANCHOR+Vector3(0.36,sin(0.18)*3.05+0.22,cos(0.18)*3.05)


func _test_free_and_degenerate_targets() -> void:
	var wanted := _wanted()
	_check(Obstruction.shoulder_target(ANCHOR,wanted,wanted,AUTHORED_TARGET) == AUTHORED_TARGET,
		"Free desired placement retains the exact authored target")
	_check(Obstruction.shoulder_target(ANCHOR,ANCHOR,wanted,AUTHORED_TARGET).is_finite(),
		"A zero-length requested boom yields a finite target")
	_check(Obstruction.shoulder_target(ANCHOR,wanted,ANCHOR,AUTHORED_TARGET).is_finite(),
		"A zero-length actual boom yields a finite target")
	for invalid_slot: int in range(3):
		var args: Array[Vector3] = [ANCHOR,wanted,wanted+Vector3.RIGHT,AUTHORED_TARGET]
		args[invalid_slot] = Vector3.INF
		_check(Obstruction.shoulder_target(args[0],args[1],args[2],args[3]) == AUTHORED_TARGET,
			"Invalid placement input %d preserves the finite authored target" % invalid_slot)


func _test_rear_wall(z: float, width: float, expected_angle: float) -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width,4.0,0.12)
	collision.shape = shape
	wall.add_child(collision)
	wall.position = Vector3(0.0,2.0,z)
	world.add_child(wall)
	await physics_frame
	await physics_frame
	var solver := Obstruction.new()
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var wanted := _wanted()
	var actual: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,0.0,[],1.05)
	_check(actual.is_finite(),"Rear wall produces a finite shoulder placement")
	if not actual.is_finite():
		wall.free()
		return
	var requested_boom := Vector3(wanted.x-ANCHOR.x,0.0,wanted.z-ANCHOR.z)
	var actual_boom := Vector3(actual.x-ANCHOR.x,0.0,actual.z-ANCHOR.z)
	var turn := rad_to_deg(requested_boom.signed_angle_to(actual_boom,Vector3.UP))
	_check(absf(turn-expected_angle) < 0.1,"Fixture actually selects the %.0f-degree shoulder" % expected_angle)
	_check(actual_boom.length() >= 1.05,"The solver preserves the existing minimum shoulder clearance")
	_check(_volume_free(space,actual),"The selected camera volume remains clear")
	var ray := PhysicsRayQueryParameters3D.create(ANCHOR,actual,1)
	ray.hit_from_inside = true
	_check(space.intersect_ray(ray).is_empty(),"The camera retains an unobstructed route to the person")
	var corrected := Obstruction.shoulder_target(ANCHOR,wanted,actual,AUTHORED_TARGET)
	_check(corrected.is_finite(),"The actual production helper returns a finite composition target")
	for size: Vector2i in VIEWPORTS:
		viewport.size = size
		camera.global_position = actual
		camera.look_at(AUTHORED_TARGET)
		_check(not _in_frame(HEAD) and not _in_frame(TORSO),
			"Negative control: old target loses head and torso at %.0f degrees in %s" % [expected_angle,str(size)])
		camera.look_at(corrected)
		_check(_in_frame(HEAD),"Corrected head is visible at %.0f degrees in %s" % [expected_angle,str(size)])
		_check(_in_frame(TORSO),"Corrected torso is visible at %.0f degrees in %s" % [expected_angle,str(size)])
		_check(camera.global_position.is_equal_approx(actual),"Composition does not move the verified camera")
		_check(camera.cull_mask == 0x5A3 and viewport.get_camera_3d() == camera,
			"Composition preserves visibility mask and camera ownership")
	wall.free()
	await physics_frame
	var restored: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,1.0,[],1.05)
	_check(restored.is_equal_approx(wanted),"Removing the wall restores the desired physical camera position")
	_check(Obstruction.shoulder_target(ANCHOR,wanted,restored,AUTHORED_TARGET) == AUTHORED_TARGET,
		"Removing the wall restores the exact authored look target")


func _volume_free(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = 0.24
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.margin = 0.015
	query.transform = Transform3D(Basis.IDENTITY,at)
	query.collision_mask = 1
	query.collide_with_areas = false
	return space.intersect_shape(query,1).is_empty()


func _in_frame(point: Vector3) -> bool:
	if camera.is_position_behind(point):
		return false
	var normalized := camera.unproject_position(point)/Vector2(viewport.size)
	return normalized.is_finite() and Rect2(Vector2(0.04,0.04),Vector2(0.92,0.92)).has_point(normalized)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
