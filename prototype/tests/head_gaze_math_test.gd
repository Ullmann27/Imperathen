extends SceneTree
## Transform and fresh skeletal-layer tests for head gaze on Godot 4.7.2.
## A minimal rig keeps the regression independent of private assets.

const Gaze := preload("res://scripts/visuals/head_gaze.gd")
var checks := 0
var failures: Array[String] = []


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("HEAD_GAZE_MATH_FAIL " + label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ahead := Gaze.angles_for(Vector3.FORWARD, Basis.IDENTITY)
	_check(absf(ahead.x) < 0.001 and absf(ahead.y) < 0.001,
		"Actor forward must be neutral at start, never 90 or 180 degrees sideways")
	for yaw_degrees: float in [-60.0, -25.0, 0.0, 25.0, 60.0]:
		for pitch_degrees: float in [-18.0, 0.0, 18.0]:
			var intended := Vector2(deg_to_rad(yaw_degrees), deg_to_rad(pitch_degrees))
			for actor_yaw: float in [0.0, 51.0, -104.0]:
				var actor_basis := Basis(Vector3.UP, deg_to_rad(actor_yaw))
				var direction := Gaze.direction_for(intended, actor_basis)
				var restored := Gaze.angles_for(direction, actor_basis)
				_check(direction.is_finite() and absf(restored.x - intended.x) < 0.001
					and absf(restored.y - intended.y) < 0.001,
					"Head axis roundtrip for yaw %.1f pitch %.1f actor %.1f" %
					[yaw_degrees, pitch_degrees, actor_yaw])
	var yaw := Vector2(deg_to_rad(55.0), deg_to_rad(12.0))
	for index in 60:
		yaw = Gaze.damp(yaw, Vector2.ZERO, 7.0, 1.0 / 60.0)
		_check(yaw.is_finite(), "Returning head orientation is finite")
	_check(absf(yaw.x) < deg_to_rad(1.0) and absf(yaw.y) < deg_to_rad(1.0),
		"After conversation the head smoothly returns to the actor's forward axis")
	_check_initial_gaze()
	print("HEAD_GAZE_MATH_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("HEAD_GAZE_MATH_PASS")
		quit(0)
	else:
		quit(1)

func _check_initial_gaze() -> void:
	var rig := Skeleton3D.new()
	rig.add_bone("Head")
	rig.set_bone_rest(0, Transform3D(Basis.IDENTITY, Vector3(0, 1.27, 0)))
	rig.reset_bone_poses()
	root.add_child(rig)
	var actor_basis := Basis(Vector3.UP, deg_to_rad(51.0))
	rig.basis = actor_basis * Basis(Vector3.UP, PI)
	var gaze := Gaze.new()
	for action: String in ["march", "talk"]:
		var limit := Vector2(40, 18) if action == "march" else Vector2(60, 25)
		for side: float in [-1.0, 1.0]:
			gaze.bind(rig)
			var direction := Gaze.direction_for(Vector2(deg_to_rad(85 * side), deg_to_rad(45 * side)), actor_basis)
			gaze.apply(1.0 / 60.0, actor_basis, gaze.anchor_world() + direction * 2.0, action, true)
			var actual := Gaze.angles_for(gaze.direction_world(), actor_basis)
			var degrees := Vector2(rad_to_deg(actual.x), rad_to_deg(actual.y))
			_check(degrees.distance_to(limit * side) < 0.02,
				"First %s aim must respect its own yaw and pitch caps (got %s)" % [action, degrees])
			gaze.restore()
	gaze.bind(rig)
	var anchor := gaze.anchor_world()
	gaze.apply(1.0 / 60.0, actor_basis, anchor + actor_basis.x * 0.04, "idle", true)
	var near_angles := Gaze.angles_for(gaze.direction_world(), actor_basis)
	_check(near_angles.length() < deg_to_rad(1.0), "Near-eye target cannot initialize a sideways glance (got %s)" % near_angles)
	gaze.restore()
	_check(rig.get_bone_pose_rotation(0).is_equal_approx(Quaternion.IDENTITY), "Fresh gaze remains fully reversible")
	rig.free()
