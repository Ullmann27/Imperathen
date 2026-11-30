extends "res://tests/motion_core_measurement.gd"
## Read-only extension of the unchanged complete nine-command measurement.
var trace: Array[Dictionary] = []
var command_index: int = -1

func _encode(value: Variant) -> Variant:
	if value is Vector3:
		return [value.x,value.y,value.z]
	if value is Vector2:
		return [value.x,value.y]
	if value is Transform3D:
		var q: Quaternion = value.basis.orthonormalized().get_rotation_quaternion()
		return {"position":_encode(value.origin),"rotation":[q.x,q.y,q.z,q.w]}
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[String(key)] = _encode(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value:
			result.append(_encode(item))
		return result
	return value

func _advance(tree: SceneTree, actor: CharacterCore, observer: RefCounted = null, skin: RefCounted = null) -> bool:
	var ready: bool = await super._advance(tree,actor,observer,skin)
	if observer == null:
		return ready
	if int(observer.get("count")) == 1:
		command_index += 1
	var frame: int = int(observer.get("count"))-1
	if command_index != 3 or frame < 55 or frame > 85:
		return ready
	var rig: Skeleton3D = actor.get_character_skeleton()
	var feet: Node = actor.get("_feet") as Node
	var legs: Array = feet.get("_legs")
	var pair: Array[Dictionary] = []
	for side: int in [0,1]:
		var leg: RefCounted = legs[side]
		var contact: Dictionary = actor.get_foot_contact(side).duplicate(true)
		for key: String in ["animated_hip","release_offset","lock_point","local_lock","lock_normal"]:
			contact[key] = leg.get(key)
		var pose: Dictionary = {}
		for key: String in ["thigh","shin","foot"]:
			var bone: int = int(leg.get(key))
			pose[key] = {"bone":String(rig.get_bone_name(bone)),"local":rig.get_bone_global_pose(bone),"world":rig.global_transform*rig.get_bone_global_pose(bone)}
		contact["pose"] = pose
		pair.append(contact)
	var playback: AnimationNodeStateMachinePlayback = actor.get_animation_tree().get("parameters/Base/playback") as AnimationNodeStateMachinePlayback
	trace.append(_encode({"command":"run","command_index":command_index,"frame":frame,
		"physics_frame":Engine.get_physics_frames(),"body":actor.global_transform,"body_velocity":actor.velocity,
		"speed":actor.get_planar_speed(),"pelvis_offset":actor.get_pelvis_offset(),
		"blend_position":actor.get_animation_tree().get("parameters/Base/Locomotion/blend_position"),
		"loop_position":playback.get_current_play_position(),"loop_length":playback.get_current_length(),
		"contacts":pair}))
	return ready
