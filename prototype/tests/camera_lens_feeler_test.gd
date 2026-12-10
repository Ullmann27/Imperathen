extends SceneTree
## Native physics regression for the lens feelers of the person camera.
## An open door leaf beside the lens left the boom sweep clear but covered
## up to half of the rendered frame. The fixture leaf has the measured
## family-house size; this is no rendered or on-device acceptance.

const Obstruction = preload("res://scripts/world/camera_obstruction.gd")
const ANCHOR := Vector3(0.0,1.4,0.0)
const LOOK := ANCHOR+Vector3(0.36,0.05,-3.6)
const LEAF := Vector3(0.085,2.08,1.12)
const MINIMUM := 1.05
var checks := 0
var failures: Array[String] = []
var world: Node3D
var viewport: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(1280,720)
	root.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	await physics_frame
	var wide := _half_fov(1280.0/720.0)
	var portrait := _half_fov(1080.0/2520.0)
	var wanted := _wanted()
	var space := world.get_world_3d().direct_space_state
	var solver := Obstruction.new()
	var free: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,1.0,[],MINIMUM,LOOK,wide)
	_check(free.distance_to(wanted) < 0.01,"An open view keeps the requested shoulder pose")
	_check(solver.lens_blocked_side(space,wanted,LOOK,wide) == 0,"No feeler reports geometry in an empty world")

	var left_leaf := await _leaf(wanted+Vector3(-0.45,0.0,-0.44))
	space = world.get_world_3d().direct_space_state
	_check(solver.lens_blocked_side(space,wanted,LOOK,wide) == -1,"The leaf left of the lens is felt on the left image edge")
	solver.reset()
	var legacy: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,1.0,[],MINIMUM)
	_check(legacy.distance_to(wanted) < 0.01,"Callers without a look point keep the former placement")
	solver.reset()
	var moved: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,1.0,[],MINIMUM,LOOK,wide)
	_check(moved.distance_to(wanted) > 0.1,"The lens leaves the covered position")
	_check(moved.x > wanted.x+0.1,"The lens moves away from the covered left edge")
	_check(solver.lens_blocked_side(space,moved,LOOK,wide) == 0,"Every feeler is clear at the corrected lens")
	_check(_volume_clear(space,moved),"The corrected lens volume touches no geometry")
	_check(Vector2(moved.x-ANCHOR.x,moved.z-ANCHOR.z).length() >= MINIMUM,"The corrected lens keeps the person spacing")
	_check(solver.lens_blocked_side(space,wanted,LOOK,portrait) == 0,
		"A portrait frame does not react to a leaf outside its narrower image")
	solver.reset()
	var previous := wanted
	var last_step := INF
	for frame in 90:
		var next: Vector3 = solver.place(space,ANCHOR,wanted,previous,1.0-exp(-12.0/60.0),[],MINIMUM,LOOK,wide)
		last_step = next.distance_to(previous)
		previous = next
	_check(last_step < 0.001,"The smoothed lens settles without oscillating against the feelers")
	_check(solver.lens_blocked_side(space,previous,LOOK,wide) == 0,"The settled smoothed lens is clear")

	left_leaf.free()
	var right_leaf := await _leaf(wanted+Vector3(0.45,0.0,-0.44))
	space = world.get_world_3d().direct_space_state
	solver.reset()
	var mirrored: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,1.0,[],MINIMUM,LOOK,wide)
	_check(solver.lens_blocked_side(space,wanted,LOOK,wide) == 1,"The mirrored leaf is felt on the right image edge")
	_check(mirrored.x < wanted.x-0.1,"The lens moves away from the covered right edge")
	_check(solver.lens_blocked_side(space,mirrored,LOOK,wide) == 0,"The mirrored correction is clear")

	var second_left := await _leaf(wanted+Vector3(-0.45,0.0,-0.44))
	space = world.get_world_3d().direct_space_state
	solver.reset()
	_check(solver.lens_blocked_side(space,wanted,LOOK,wide) == 2,"Leaves on both edges are felt together")
	var pushed: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,1.0,[],MINIMUM,LOOK,wide)
	_check(pushed.distance_to(ANCHOR) < wanted.distance_to(ANCHOR)-0.1,"A lens framed on both sides moves in along the boom")
	_check(solver.lens_blocked_side(space,pushed,LOOK,wide) == 0,"The pushed lens is clear")
	_check(_volume_clear(space,pushed),"The pushed lens volume touches no geometry")
	solver.reset()
	var planar := Vector2(wanted.x-ANCHOR.x,wanted.z-ANCHOR.z).length()
	var kept: Vector3 = solver.place(space,ANCHOR,wanted,Vector3.INF,1.0,[],planar-0.01,LOOK,wide)
	_check(kept.distance_to(wanted) < 0.01,"Without a qualifying alternative the verified placement stays unchanged")
	right_leaf.free()
	second_left.free()
	viewport.free()
	for failure: String in failures:
		printerr("FAIL: "+failure)
	print("CAMERA_LENS_FEELER_RESULT checks=%d failures=%d" % [checks,failures.size()])
	print("CAMERA_LENS_FEELER_PASS" if failures.is_empty() else "CAMERA_LENS_FEELER_FAIL")
	quit(0 if failures.is_empty() else 1)


func _wanted() -> Vector3:
	return ANCHOR+Vector3(0.36,sin(0.18)*3.05+0.22,cos(0.18)*3.05)


func _half_fov(aspect: float) -> float:
	return atan(tan(deg_to_rad(54.0)*0.5)*aspect)


func _leaf(center: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = LEAF
	collision.shape = shape
	body.add_child(collision)
	body.position = center
	world.add_child(body)
	await physics_frame
	await physics_frame
	return body


func _volume_clear(space: PhysicsDirectSpaceState3D, point: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = Obstruction.RADIUS
	query.shape = sphere
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY,point)
	return space.intersect_shape(query,1).is_empty()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
