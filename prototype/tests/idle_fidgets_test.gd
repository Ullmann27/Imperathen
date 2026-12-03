extends SceneTree
## A standing figure with nothing to do scratches, rubs and looks about; the
## first step ends the gesture and gives the arms back to the walking clip.
## Headless measurement on the installed civil youth; no device evidence.
const Person := preload("res://scripts/visuals/village_person.gd")
const STEP := 1.0 / 30.0

var checks := 0
var failures: Array[String] = []
var _started := false


func _initialize() -> void:
	process_frame.connect(_run)


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _bone(person: Person, name: String) -> Vector3:
	var rig: Skeleton3D = person._motion.skeleton
	rig.force_update_all_bone_transforms()
	return rig.get_bone_global_pose(rig.find_bone(name)).origin


func _arms(person: Person) -> Array:
	var rig: Skeleton3D = person._motion.skeleton
	var poses: Array = []
	for name: String in ["Arm_L", "Forearm_L", "Arm_R", "Forearm_R", "Spine", "Thigh_R", "Shin_R"]:
		poses.append(rig.get_bone_pose_rotation(rig.find_bone(name)))
	return poses


func _figure() -> Person:
	var person := Person.new()
	root.add_child(person)
	person.configure("player", "italia", 12)
	person.configure_meshy_youth(true, "civil")
	person.set_process(false)
	person.set_physics_process(false)
	person._check_lod = 10000.0
	return person


func _run() -> void:
	if _started:
		return
	_started = true
	var person := _figure()
	# The same figure, driven frame for frame alike, that never makes a gesture.
	var plain := _figure()
	plain.position = Vector3(3, 0, 0)
	plain._fidgets.enabled = false
	_check(person.active_model_path.begins_with("res://assets/characters/hero_meshy_italia_civil_"), "the civil youth is the figure under test (%s)" % person.active_model_path)
	var fidgets = person._fidgets
	# Nothing happens in the first seconds of standing.
	for frame in int((fidgets.FIRST_WAIT - 0.5) / STEP):
		person._process(STEP)
		plain._process(STEP)
	_check(fidgets.kind().is_empty() and fidgets.weight() == 0.0, "no gesture before %.1f s of standing" % fidgets.FIRST_WAIT)
	var seen := {}
	for index in fidgets.ORDER.size():
		fidgets.reset()
		fidgets._index = index
		fidgets._wait = 0.0
		var kind: String = fidgets.ORDER[index]
		var rest_hand := _bone(person, "Hand_R")
		var peak := 0.0
		var nearest := INF
		for frame in int((fidgets.RISE + float(fidgets.HOLD[kind]) * 0.5) / STEP) + 2:
			person._process(STEP)
			plain._process(STEP)
			peak = maxf(peak, fidgets.weight())
			var head := _bone(person, "Head")
			match kind:
				"nose":
					nearest = minf(nearest, _bone(person, "Hand_R").distance_to(head + Vector3(0, 0.03, 0.06)))
				"neck":
					nearest = minf(nearest, _bone(person, "Hand_L").distance_to(head + Vector3(0, 0, -0.06)))
				"arm":
					nearest = minf(nearest, _bone(person, "Hand_R").distance_to(_bone(person, "Forearm_L").lerp(_bone(person, "Hand_L"), 0.5)))
				"knee":
					nearest = minf(nearest, _bone(person, "Hand_R").distance_to(_bone(person, "Shin_R")))
		seen[kind] = true
		_check(fidgets.kind() == kind and peak > 0.99, "%s: the gesture runs at full weight while standing (peak %.2f)" % [kind, peak])
		if kind.begins_with("look"):
			var turned := absf(person._gaze._head_angles.x)
			_check(turned > deg_to_rad(35.0), "%s: the head turns well to the side (%.0f deg)" % [kind, rad_to_deg(turned)])
		else:
			_check(nearest < 0.22, "%s: the wrist comes within 22 cm of the place it scratches (%.1f cm)" % [kind, nearest * 100.0])
			var busy := "Hand_L" if kind == "neck" else "Hand_R"
			_check(_bone(person, busy).distance_to(rest_hand if busy == "Hand_R" else rest_hand) > 0.05, "%s: the hand leaves its hanging place" % kind)
		# The first step: the gesture is gone within a quarter second.
		person.drive(1.4)
		plain.drive(1.4)
		var frames := 0
		while fidgets.weight() > 0.0 and frames < 30:
			person._process(STEP)
			plain._process(STEP)
			frames += 1
		_check(float(frames) * STEP <= 0.25, "%s: a step ends the gesture within 0.25 s (%.2f s)" % [kind, float(frames) * STEP])
		_check(person.clip in ["march", "run"], "%s: the figure walks (%s)" % [kind, person.clip])
		# With the gesture gone the walking pose is the clip's own: the figure
		# that never made a gesture agrees joint for joint.
		person._process(STEP)
		plain._process(STEP)
		var with_history := _arms(person)
		var without := _arms(plain)
		var widest := 0.0
		for joint in without.size():
			widest = maxf(widest, (with_history[joint] as Quaternion).angle_to(without[joint]))
		_check(widest < 0.002, "%s: nothing of the gesture is left on the walking arms, waist or leg (%.3f deg apart)" % [kind, rad_to_deg(widest)])
		person.drive(0.0)
		plain.drive(0.0)
		for frame in 20:
			person._process(STEP)
			plain._process(STEP)
	_check(seen.size() == fidgets.ORDER.size(), "every gesture was shown (%d)" % seen.size())
	# Carrying, talking or being posed keeps the hands where they are.
	fidgets.reset()
	fidgets._wait = 0.0
	person.set_jug_carry(true)
	for frame in 60:
		person._process(STEP)
	_check(fidgets.kind().is_empty(), "no gesture while the pitcher is carried")
	person.set_jug_carry(false)
	print("IDLE_FIDGETS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("IDLE_FIDGETS_PASS" if failures.is_empty() else "IDLE_FIDGETS_FAIL")
	quit(0 if failures.is_empty() else 1)
