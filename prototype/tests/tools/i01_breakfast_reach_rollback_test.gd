extends SceneTree
# Original Meshy inputs stay private. This fault injection tests the reach tool,
# not cup contact, gameplay, or the authorship of the source animations.
# Run with: godot --headless --path prototype --script <report script> -- /private/parent/assets
const PINS := {
	"JuliaLap": "ee5c900aae3faf14ecbf43c5f2147c86f2f594266cd84d47913c47f79e72ae1c",
	"Silvanus": "3877eeaceb85cd0c73b3befbc9a3e4f903b1ed8e154029157964a68dd5b63c36",
}
const Probe = preload("res://tests/tools/i01_breakfast_hand_probe.gd")
class FaultProbe extends Probe:
	var reject_step := 0
	var attempts := 0
	func _rotate_bone_to(bone: int, _from: Vector3, _to: Vector3, _fraction: float, _limit: float) -> bool:
		attempts += 1
		if attempts == reject_step:
			return false
		var pose := _rig.get_bone_pose(bone)
		_rig.set_bone_pose(bone, Transform3D(Basis(Vector3.RIGHT, 0.01) * pose.basis, pose.origin))
		return true

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path():
		push_error("Pass the absolute local directory of both unchanged source meshes.")
		quit(2)
		return
	var failures := 0
	for name: String in PINS:
		var file := args[0].path_join(name + ".glb")
		if FileAccess.get_sha256(file) != PINS[name]:
			push_error("Exact original source hash mismatch: " + name)
			quit(2)
			return
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file(file, state) != OK:
			push_error("Missing exact private source mesh: " + name)
			quit(2)
			return
		var model := document.generate_scene(state) as Node3D
		root.add_child(model)
		var rigs := model.find_children("*", "Skeleton3D", true, false)
		var rig := rigs[0] as Skeleton3D if rigs.size() == 1 else null
		if rig == null:
			push_error("No one exact skeleton: " + name)
			quit(2)
			return
		var before: Array[Transform3D] = []
		for i in rig.get_bone_count():
			before.append(rig.get_bone_pose(i))
		var cup := Node3D.new()
		root.add_child(cup)
		cup.global_position = rig.to_global(rig.get_bone_global_pose(rig.find_bone("Spine")).origin) + Vector3(.35,.04,.2)
		for fail_at in range(4):
			for i in before.size():
				rig.set_bone_pose(i, before[i])
			var probe := FaultProbe.new()
			probe.reject_step = fail_at
			probe._rig = rig
			var hand := rig.find_bone("Hand_R")
			for i in range(12):
				probe._vertices.append({"binds":[{"bone":hand,"local":Vector3(.06,0,0),"weight":1.0}]})
			if fail_at != 0:
				probe._cup[Vector3i.ZERO] = PackedVector3Array([cup.global_position + Vector3(.03,.09,.03)])
			var accepted := probe.solve_right_reach(cup,.8,13.0)
			var changed: Array[String] = []
			for i in rig.get_bone_count():
				if not before[i].is_equal_approx(rig.get_bone_pose(i)):
					changed.append(rig.get_bone_name(i))
			print("REJECTED_REACH ", name, " fail_at=", fail_at, " attempts=", probe.attempts, " accepted=", accepted, " changed=", changed)
			if accepted or probe.attempts != fail_at or not changed.is_empty():
				failures += 1
		cup.free()
		model.free()
	quit(0 if failures == 0 else 1)
