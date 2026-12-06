extends SceneTree
## Exercise the same grip entry points as the well on the exact playable rig.
const Person := preload("res://scripts/visuals/village_person.gd")
const BOY := "res://assets/meshy/characters/story_player_youth_0.glb"
var failures: PackedStringArray = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var boy := Person.new()
	root.add_child(boy)
	boy.set_process(false)
	boy.set_physics_process(false)
	boy.configure("player", "italia", 12)
	_check(boy.configure_meshy_youth(true, "meshy") and boy.active_model_path == BOY, "Loaded original playable boy")
	if not failures.is_empty():
		_finish(boy)
		return
	var rig: Skeleton3D = boy._motion.skeleton
	var left := rig.find_bone("LeftHandIndex1")
	var right := rig.find_bone("RightHandIndex1")
	_check(left >= 0 and right >= 0 and boy._hands.jointed(), "Real joints from both hands")
	if not failures.is_empty():
		_finish(boy)
		return
	for path: String in ["grasp", "wrists"]:
		for side in [Vector2(0.1, 1.0), Vector2(1.0, 0.1), Vector2(0.1, 0.1)]:
			var start_l := rig.get_bone_rest(left).basis.get_rotation_quaternion()
			var start_r := rig.get_bone_rest(right).basis.get_rotation_quaternion()
			rig.set_bone_pose_rotation(left, start_l)
			rig.set_bone_pose_rotation(right, start_r)
			if path == "grasp":
				boy.apply_hand_grasps({"hold": side.x}, {"hold": side.y})
			else:
				boy.apply_water_wrists(Vector3.INF, Vector3.INF, Basis.IDENTITY, Vector2.ONE, 0.0, side)
			_check(rig.get_bone_pose_rotation(left).is_equal_approx(start_l) == (side.x < 0.5), path + ": requested left grip " + str(side))
			_check(rig.get_bone_pose_rotation(right).is_equal_approx(start_r) == (side.y < 0.5), path + ": requested right grip " + str(side))
	_finish(boy)

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)

func _finish(boy: Node) -> void:
	print("MESHY_WATER_GRIP_ISOLATION ", JSON.stringify({"checks": checks, "failures": failures}))
	boy.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
