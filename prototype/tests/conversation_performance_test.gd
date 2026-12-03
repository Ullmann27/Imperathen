extends SceneTree
## Measure delivered motion against the same actor, base clip and voice clock.
const Person := preload("res://scripts/visuals/village_person.gd")
const LOWER := ["Pelvis", "Thigh_L", "Thigh_R", "Shin_L", "Shin_R", "Foot_L", "Foot_R"]
const ARMS := ["Arm_L", "Arm_R", "Forearm_L", "Forearm_R"]
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	for name_id: String in ["julia", "player"]:
		var actor := Person.new()
		root.add_child(actor)
		if name_id == "julia":
			check(actor.configure_named_adult("julia", 38), "Julia's original")
		else:
			actor.configure("player", "italia", 12)
			actor.configure_meshy_youth(true, "civil")
		actor.set_cinematic_detail(true)
		var skeleton: Skeleton3D = actor._motion.skeleton
		check(is_instance_valid(skeleton), name_id+" original skeleton")
		if not is_instance_valid(skeleton):
			actor.free()
			continue
		for speaking in [true, false]:
			var t := 1.3 if speaking else 6.9
			actor.sample_pose("talk" if speaking else "idle", fposmod(t / (1.7 if speaking else 3.6), 1))
			var base := {}
			for joint: String in LOWER + ARMS:
				var i := skeleton.find_bone(joint)
				check(i >= 0, name_id+" joint "+joint)
				if i >= 0: base[joint] = skeleton.get_bone_pose(i)
			check(actor.sample_dialogue_performance(speaking, "i01_react_help", t, 9.1), name_id+" actor animated")
			var layer = actor._dialog_performance
			check(layer.last_source == ("talk_with_hands_open" if speaking else "agree_gesture"), name_id+" calibrated clip "+layer.last_source)
			var peak := 0.0
			for joint: String in base:
				var pose := skeleton.get_bone_pose(skeleton.find_bone(joint))
				if joint in LOWER:
					check(pose.is_equal_approx(base[joint]), name_id+" foot chain "+joint)
				else:
					var angle := rad_to_deg(pose.basis.get_rotation_quaternion().angle_to((base[joint] as Transform3D).basis.get_rotation_quaternion()))
					peak = maxf(peak, angle)
			check(peak > 2.0 and peak <= (28.1 if speaking else 16.1), name_id+" measured arm motion "+str(peak))
			print("CONVERSATION_JOINTS ",name_id," speaking=",speaking," clip=",layer.last_source," largest_arm_change_deg=",peak)
			actor.sample_dialogue_performance(speaking, "i01_react_help", 9.1, 9.1)
			check(is_zero_approx(layer.last_weight), name_id+" blend released on line end")
		actor.set_jug_carry(true)
		check(not actor.sample_dialogue_performance(true,"i01_react_help",1.3,9.1),name_id+" protected prop grip")
		actor.free()
	print("CONVERSATION_PERFORMANCE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
