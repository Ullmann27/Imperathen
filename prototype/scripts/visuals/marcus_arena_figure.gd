extends "res://scripts/visuals/village_person.gd"
## Local additive breath on the named practice avatar. Only the authoritative
## guard budget requests it. Imported locomotion, locked feet and root own the
## lower body; cached local rotations are restored before the next pose.
var winded := false
var _breath_weight := 0.0
var _breath_time := 0.0
var _base_spine := Quaternion.IDENTITY
var _base_head := Quaternion.IDENTITY
var _posed_rig: Skeleton3D


func _process(delta: float) -> void:
	if is_instance_valid(_posed_rig):
		_posed_rig.set_bone_pose_rotation(_posed_rig.find_bone("Spine"), _base_spine)
		_posed_rig.set_bone_pose_rotation(_posed_rig.find_bone("Head"), _base_head)
	_posed_rig = null
	super._process(delta)
	_breath_weight = move_toward(_breath_weight, 1.0 if winded and speed < 0.1 and clip == "idle" else 0.0, delta * 4.0)
	if _breath_weight <= 0.0 or not is_instance_valid(_motion.skeleton):
		_breath_time = 0.0
		return
	_breath_time += delta
	var rig := _motion.skeleton
	var spine := rig.find_bone("Spine")
	var head := rig.find_bone("Head")
	if spine < 0 or head < 0:
		return
	_posed_rig = rig
	_base_spine = rig.get_bone_pose_rotation(spine)
	_base_head = rig.get_bone_pose_rotation(head)
	var wave := 0.5 - 0.5 * cos(TAU * _breath_time / 0.85)
	var lean := deg_to_rad(8.0 + 5.0 * wave) * _breath_weight
	rig.set_bone_pose_rotation(spine, _base_spine * Quaternion(Vector3.RIGHT, lean))
	rig.set_bone_pose_rotation(head, _base_head * Quaternion(Vector3.RIGHT, -lean * 0.5))
