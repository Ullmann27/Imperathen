extends SceneTree
## Real static-ground rays through CharacterMotion; no private assets required.
## Run with the normal fail-closed Godot log check as engine errors can exit 0.
const Motion := preload("res://scripts/visuals/character_motion.gd")
const STEP := 1.0 / 60.0
const BONES := ["Pelvis", "Spine", "Head", "Arm_L", "Forearm_L", "Hand_L", "Arm_R",
	"Forearm_R", "Hand_R", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R"]
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("TERRAIN_FOOT_NORMAL_FAIL: " + label)


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var actor := Node3D.new()
	var rig := Skeleton3D.new()
	actor.add_child(rig)
	world.add_child(actor)
	for name: String in BONES:
		var id := rig.add_bone(name)
		var rest := Vector3.ZERO
		if name == "Head":
			rest.y = 1.50
		elif name.begins_with("Foot_"):
			rest.x = -0.12 if name.ends_with("_L") else 0.12
		rig.set_bone_rest(id, Transform3D(Basis.IDENTITY, rest))
	rig.reset_bone_poses()
	var collider := StaticBody3D.new()
	var shape := WorldBoundaryShape3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collider.add_child(collision)
	world.add_child(collider)
	var motion := Motion.new()
	motion.bind(actor, true)
	motion.terrain_enabled = true
	_check(motion.available, "Actual terrain contact route bound to both feet")
	await physics_frame
	await physics_frame
	_check(is_zero_approx(motion.probe_terrain(0.0, STEP)), "Both rays acquire flat ground")

	# Replay prior smoothed normals with a tiny residual in one component.
	# The live ray is flat; the SIMD-safe limiting interpolation must not
	# try to normalize the microscopic cross product as an angle axis.
	for residue: float in [1.0e-22, 1.1e-22, 1.4e-22, 2.0e-22, 4.0e-22, 1.0e-21]:
		var almost_flat := Vector3(0, 1, residue)
		motion._terrain_normals = {"L": almost_flat, "R": almost_flat}
		_check(is_zero_approx(motion.probe_terrain(0.0, STEP)), "Flat ground height remains exact")
		_check((motion._terrain_normals.L as Vector3).is_normalized()
			and (motion._terrain_normals.R as Vector3).is_normalized(), "Both blended near-flat normals stay unit length")
		var expected_ratio := exp(-Motion.TERRAIN_RESPONSE * STEP)
		_check(absf(float((motion._terrain_normals.L as Vector3).z) / residue - expected_ratio) < 0.0001
			and absf(float((motion._terrain_normals.R as Vector3).z) / residue - expected_ratio) < 0.0001,
			"Both feet smoothly lose a vanishing tilt, not just return a unit fallback")

	# A substantially tilted real collider still follows the prior spherical
	# response, and returns both actual ray heights after changing the plane.
	var slope := Vector3(0, cos(deg_to_rad(20.0)), sin(deg_to_rad(20.0))).normalized()
	shape.plane = Plane(slope, 0.1)
	await physics_frame
	await physics_frame
	motion.reset_terrain()
	shape.plane = Plane(Vector3.UP, 0.1)
	await physics_frame
	await physics_frame
	motion.probe_terrain(0.0, STEP)
	shape.plane = Plane(slope, 0.1)
	await physics_frame
	await physics_frame
	var offset := motion.probe_terrain(0.0, STEP)
	_check(float(motion.terrain_report.raw_L) > 0.105 and float(motion.terrain_report.raw_R) > 0.105,
		"Both real physics rays hit the newly tilted plane")
	_check(offset > 0.1 and offset < 0.107,
		"Lowest support offset retains the prior smoothing and height bounds")
	var expected := Vector3.UP.slerp(slope, 1.0 - exp(-Motion.TERRAIN_RESPONSE * STEP)).normalized()
	_check((motion._terrain_normals.L as Vector3).distance_to(expected) < 0.00001
		and (motion._terrain_normals.R as Vector3).distance_to(expected) < 0.00001,
		"Meaningful incline retains the existing spherical response")
	world.free()
	print("TERRAIN_FOOT_NORMAL_RESULT checks=%d failures=%d" % [checks, failures])
	if failures == 0:
		print("TERRAIN_FOOT_NORMAL_PASS")
	quit(0 if failures == 0 else 1)
