extends SceneTree
## Pure transform test for character head/eye direction on Godot 4.7.2.
## No claim of live rig, skin silhouette or physical Fold7 acceptance.

const Gaze := preload("res://scripts/visuals/head_gaze.gd")
var checks := 0
var failures: Array[String] = []


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("HEAD_GAZE_MATH_FAIL " + label)


func _initialize() -> void:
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
	print("HEAD_GAZE_MATH_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("HEAD_GAZE_MATH_PASS")
		quit(0)
	else:
		quit(1)
