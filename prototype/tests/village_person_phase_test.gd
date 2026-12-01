extends SceneTree
## Village player (VillagePerson + original youth mocap) maps the shared
## LocomotionGraph.next_phase() onto its existing clips: Anlauf crossfade,
## Bremsen/Auslauf settle, and planted soles with the existing CharacterMotion
## turn steps while turning on the spot. The test body is the only mover
## (one move_and_slide owner); the figure must never move it.
## Measures stance-foot slide during turn-in-place with phases off/on.
## Not a visual approval, not Fold7.
const Person := preload("res://scripts/visuals/village_person.gd")
const Graph := preload("res://scripts/character_core/locomotion_graph.gd")
var checks := 0
var failures: Array[String] = []
var metrics := {}
var stage: Node3D

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("VILLAGE_PERSON_PHASE_FAIL isolated-test environment required")
		quit(2)
		return
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("VILLAGE_PERSON_PHASE_FAIL ", label)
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

func _scenario(enabled: bool) -> Dictionary:
	var body := _actor(enabled)
	var figure: Node = body.get_node("Figure")
	var result := {"youth_mocap": figure._uses_youth_mocap()}
	if not figure._uses_youth_mocap():
		body.free()
		return result
	var seen: Array[int] = []
	figure.locomotion_phase_changed.connect(func(_p: int, c: int) -> void: seen.append(c))
	for i in 40:
		await _tick(body, figure, 0.0, 0.0)
	# Anlauf
	var start_blend := -1.0
	for i in 90:
		var before: String = figure.clip
		await _tick(body, figure, 2.0, 0.0)
		if before == "idle" and figure.clip in ["march", "run"] and start_blend < 0.0:
			start_blend = figure._motion._transition_duration
	result.start_seen = seen.has(Graph.Phase.START)
	result.start_blend = start_blend
	# Bremsen / Auslauf
	seen.clear()
	var stop_blend := -1.0
	for i in 90:
		var before: String = figure.clip
		await _tick(body, figure, 0.0, 0.0)
		if before in ["march", "run"] and figure.clip == "idle" and stop_blend < 0.0:
			stop_blend = figure._motion._transition_duration
	result.brake_seen = seen.has(Graph.Phase.BRAKE)
	result.stop_blend = stop_blend
	for i in 30:
		await _tick(body, figure, 0.0, 0.0)
	# Turn in place: 2.5 rad/s for 1.2 s, then hold still.
	seen.clear()
	var slide := 0.0
	var both := 0.0
	var previous := {"L": _foot(figure, "L"), "R": _foot(figure, "R")}
	var origin := body.global_position
	for i in 72:
		await _tick(body, figure, 0.0, 2.5)
		var moved := {}
		for side: String in ["L", "R"]:
			var now := _foot(figure, side)
			moved[side] = Vector2(now.x - previous[side].x, now.z - previous[side].z).length()
			previous[side] = now
		slide += minf(moved.L, moved.R)
		both += moved.L + moved.R
	result.turn_seen = seen.has(Graph.Phase.TURN_IN_PLACE)
	result.turn_stance_slide_cm = slide * 100.0
	result.turn_total_foot_travel_cm = both * 100.0
	result.turn_body_drift_m = Vector2(body.global_position.x - origin.x, body.global_position.z - origin.z).length()
	var release_jump := 0.0
	for i in 40:
		await _tick(body, figure, 0.0, 0.0)
		for side: String in ["L", "R"]:
			var now := _foot(figure, side)
			release_jump = maxf(release_jump, now.distance_to(previous[side]))
			previous[side] = now
	result.release_max_foot_jump_cm = release_jump * 100.0
	result.final_phase = Graph.phase_name(figure.locomotion_phase)
	body.free()
	return result

func _run() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/visuals/village_person.gd")
	_check(source.contains("LocomotionPhases.next_phase(") and source.contains("LocomotionPhases.smooth_acceleration("), "VillagePerson uses the shared pure phase transition")
	_check(not source.contains("BRAKE_ENTER") and not source.contains("enum Phase"), "no second phase automaton in VillagePerson")
	_check(source.count("move_and_slide") == 0, "VillagePerson has no movement authority")
	stage = Node3D.new()
	root.add_child(stage)
	_floor()
	var before := await _scenario(false)
	var after := await _scenario(true)
	metrics = {"phases_off": before, "phases_on": after}
	if _check(bool(after.get("youth_mocap", false)), "original youth mocap installed (jab_right clip present)"):
		_check(after.start_seen, "Anlauf phase observed")
		_check(absf(float(after.start_blend) - Person.START_BLEND) < 0.001, "Anlauf uses START_BLEND (%.3f)" % float(after.start_blend))
		_check(after.brake_seen, "Bremsen phase observed")
		_check(absf(float(after.stop_blend) - Person.BRAKE_SETTLE_BLEND) < 0.001, "Auslauf settles with BRAKE_SETTLE_BLEND (%.3f)" % float(after.stop_blend))
		_check(after.turn_seen, "turn-in-place phase observed")
		_check(float(after.turn_body_drift_m) < 0.005, "turn adds no body travel")
		_check(float(after.release_max_foot_jump_cm) < 3.0, "no sole pop when the turn ends (%.2f cm)" % float(after.release_max_foot_jump_cm))
		_check(after.final_phase == "idle", "returns to idle")
		if bool(before.get("youth_mocap", false)):
			_check(absf(float(before.start_blend) - 0.20) < 0.001 and absf(float(before.stop_blend) - 0.20) < 0.001, "phases off keeps the original 0.20 s blends")
			_check(float(after.turn_stance_slide_cm) < float(before.turn_stance_slide_cm) * 0.5, "stance-foot slide during turn at least halved (%.1f -> %.1f cm)" % [float(before.turn_stance_slide_cm), float(after.turn_stance_slide_cm)])
	stage.free()
	print("VILLAGE_PERSON_PHASE_METRICS ", JSON.stringify(metrics))
	print("VILLAGE_PERSON_PHASE_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("VILLAGE_PERSON_PHASE_PASS" if failures.is_empty() else "VILLAGE_PERSON_PHASE_FAIL")
	quit(0 if failures.is_empty() else 1)
