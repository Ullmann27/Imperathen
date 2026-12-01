extends SceneTree
## Wasserholen: the village player (VillagePerson + original youth mocap)
## carrying the family jug in the left hand through the existing locomotion
## phases. Measures the carry hand (= jug, which follows the live wrist via
## I01FamilyProps._carry_transform): one-frame jumps when the carry starts or
## ends, swing amplitude and angular rate while walking, the start/stop
## transitions, and whether a finger grip is bound. The test body is the only
## mover; no booking/story code is involved. Not a visual approval, not Fold7.
const Person := preload("res://scripts/visuals/village_person.gd")
const Graph := preload("res://scripts/character_core/locomotion_graph.gd")
var checks := 0
var failures: Array[String] = []
var metrics := {}
var stage: Node3D

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("WATER_CARRY_FAIL isolated-test environment required")
		quit(2)
		return
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("WATER_CARRY_FAIL ", label)
	return ok

func _floor() -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(0, -0.1, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 0.2, 80)
	shape.shape = box
	body.add_child(shape)
	stage.add_child(body)

func _actor(enabled: bool) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.position = Vector3(0, 0.95, 0)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)
	stage.add_child(body)
	var figure := Person.new()
	figure.name = "Figure"
	body.add_child(figure)
	figure.configure("player", "italia", 12)
	figure._check_lod = 100000.0
	figure.configure_meshy_youth(true, "armoured")
	figure.locomotion_phases_enabled = enabled
	return body

func _foot(figure: Node, side: String) -> Vector3:
	var skeleton: Skeleton3D = figure._motion.skeleton
	var bone := skeleton.find_bone("Foot_" + side)
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin

## Advance one tick with the test body as the sole mover.
func _tick(body: CharacterBody3D, figure: Node, target_speed: float, yaw_rate: float) -> void:
	var delta := 1.0 / 60.0
	var planar := Vector3(body.velocity.x, 0, body.velocity.z)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y)
	var rate := 6.0 if target_speed > planar.length() else 9.0
	planar = planar.move_toward(forward * target_speed, rate * delta)
	body.velocity = Vector3(planar.x, -0.3 if body.is_on_floor() else body.velocity.y - 19.6 * delta, planar.z)
	body.move_and_slide()
	figure.rotation.y += yaw_rate * delta
	var real := body.get_real_velocity()
	figure.drive(Vector2(real.x, real.z).length(), yaw_rate)
	await physics_frame
	await process_frame


var measure_only := false

func _hand(figure: Node) -> Transform3D:
	var skeleton: Skeleton3D = figure._motion.skeleton
	var bone := skeleton.find_bone("Hand_L")
	# Relative to the figure: body travel and yaw are not arm motion.
	return figure.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(bone)

func _angle(a: Transform3D, b: Transform3D) -> float:
	return rad_to_deg(a.basis.orthonormalized().get_rotation_quaternion().angle_to(b.basis.orthonormalized().get_rotation_quaternion()))

func _segment(body: CharacterBody3D, figure: Node, frames: int, speed: float, label: String, out: Dictionary) -> void:
	var previous := _hand(figure)
	var max_step := 0.0
	var max_turn := 0.0
	var low := Vector3.INF
	var high := -Vector3.INF
	var angles := []
	var first := previous
	for i in frames:
		await _tick(body, figure, speed, 0.0)
		var hand := _hand(figure)
		max_step = maxf(max_step, hand.origin.distance_to(previous.origin))
		max_turn = maxf(max_turn, _angle(hand, previous))
		low = low.min(hand.origin)
		high = high.max(hand.origin)
		angles.append(_angle(hand, first))
		previous = hand
	out[label + "_max_step_cm"] = snappedf(max_step * 100.0, 0.01)
	out[label + "_max_turn_deg_per_frame"] = snappedf(max_turn, 0.01)
	out[label + "_range_cm"] = [snappedf((high.x - low.x) * 100.0, 0.01), snappedf((high.y - low.y) * 100.0, 0.01), snappedf((high.z - low.z) * 100.0, 0.01)]
	out[label + "_rot_range_deg"] = snappedf(angles.max(), 0.01)

func _toggle(figure: Node, enabled: bool) -> float:
	var before := _hand(figure)
	figure.set_jug_carry(enabled)
	return snappedf(_hand(figure).origin.distance_to(before.origin) * 100.0, 0.01)

func _scenario() -> Dictionary:
	var body := _actor(true)
	var figure: Node = body.get_node("Figure")
	var out := {"youth_mocap": figure._uses_youth_mocap(), "grip_targets": figure._hands._targets.size()}
	var skeleton: Skeleton3D = figure._motion.skeleton
	var fingers := 0
	for bone in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(bone).to_lower()
		if n.contains("finger") or n.contains("thumb") or n.contains("index"):
			fingers += 1
	out["finger_bones"] = fingers
	for i in 40:
		await _tick(body, figure, 0.0, 0.0)
	out["pickup_jump_cm"] = _toggle(figure, true)
	await _segment(body, figure, 40, 0.0, "carry_idle", out)
	await _segment(body, figure, 40, 1.2, "carry_start", out)
	await _segment(body, figure, 120, 1.2, "carry_walk", out)
	await _segment(body, figure, 60, 0.0, "carry_stop", out)
	out["putdown_idle_jump_cm"] = _toggle(figure, false)
	for i in 10:
		await _tick(body, figure, 0.0, 0.0)
	# Walking without the jug as the arm-swing reference.
	await _segment(body, figure, 60, 1.2, "free_start", out)
	await _segment(body, figure, 120, 1.2, "free_walk", out)
	out["pickup_walk_jump_cm"] = _toggle(figure, true)
	await _segment(body, figure, 30, 1.2, "carry_after_walk_pickup", out)
	out["putdown_walk_jump_cm"] = _toggle(figure, false)
	await _segment(body, figure, 30, 1.2, "free_after_walk_putdown", out)
	body.queue_free()
	await process_frame
	return out

func _run() -> void:
	measure_only = OS.get_cmdline_user_args().has("--mode=measure")
	stage = Node3D.new()
	get_root().add_child(stage)
	_floor()
	metrics = await _scenario()
	print("WATER_CARRY_METRICS ", JSON.stringify(metrics))
	if not measure_only:
		_check(bool(metrics.youth_mocap), "original youth mocap installed")
		_check(float(metrics.pickup_jump_cm) < 3.0 and float(metrics.putdown_idle_jump_cm) < 3.0, "carry start/end: no hand jump over 3 cm in one frame")
		_check(float(metrics.pickup_walk_jump_cm) < 3.0 and float(metrics.putdown_walk_jump_cm) < 3.0, "carry toggle while walking: no hand jump over 3 cm in one frame")
		_check(float(metrics.carry_start_max_step_cm) < 3.0 and float(metrics.carry_stop_max_step_cm) < 3.0, "carry start/stop transitions stay below 3 cm per frame")
		_check(float(metrics.carry_idle_max_step_cm) < 6.0 and float(metrics.carry_after_walk_pickup_max_step_cm) < 6.0 and float(metrics.free_after_walk_putdown_max_step_cm) < 6.0, "eased pickup/set-down moves the hand at most 6 cm per frame")
		_check(float(metrics.carry_walk_rot_range_deg) < 25.0, "jug hand rotation while walking stays below 25 deg")
	print("WATER_CARRY_RESULT checks=%d failures=%d" % [checks, failures.size()])
	if not measure_only:
		print("WATER_CARRY_PASS" if failures.is_empty() else "WATER_CARRY_FAILED")
	quit(0 if failures.is_empty() else 1)
