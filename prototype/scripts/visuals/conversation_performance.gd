extends RefCounted
## Upper-body layer from the licensed Meshy library on each actor's own rig.
## The voice owns the jaw. Foot locks, fingers, root and head gaze retain their
## authored poses while the speaker phrases and the listener reacts.
const Motions := preload("res://scripts/visuals/meshy_motion_library.gd")
const TRUNK := ["Spine", "Chest", "UpperChest"]
const BONES := TRUNK + ["Clavicle_L", "Clavicle_R", "Arm_L", "Arm_R", "Forearm_L", "Forearm_R"]

var _skeleton: Skeleton3D
var _clips := {}
var last_source := ""
var last_weight := 0.0


func sample(animator: AnimationPlayer, skeleton: Skeleton3D, asset: String, speaking: bool, cue: String, seconds: float, span: float) -> void:
	last_weight = 0.0
	last_source = ""
	if asset.is_empty() or not is_instance_valid(skeleton) or not is_instance_valid(animator):
		return
	if _skeleton != skeleton:
		_skeleton = skeleton
		_clips.clear()

	var key := "listening_gesture"
	if speaking:
		key = "talk_with_right_hand_open"
		if "joke" in cue or "react" in cue:
			key = "talk_with_hands_open"
		elif "report" in cue or "warning" in cue:
			key = "talk_with_left_hand_raised"
	elif "help" in cue or "joke" in cue or "react" in cue:
		key = "agree_gesture"

	var delay := .14 if speaking else maxf(.5, span * (.60 if cue.begins_with("i01_") else .37))
	var available := minf(4.0 if speaking else 2.8, span - delay)
	if available < .45 or seconds < delay or seconds >= delay + available:
		return
	if not _clips.has(key):
		if not Motions.ensure(animator, skeleton, asset, key):
			return
		var animation := animator.get_animation(key)
		var source := Motions._tracks(animation)
		var tracks := {}
		for label: String in BONES:
			var index := skeleton.find_bone(label)
			var track := int(source.get(label, [-1, -1])[0])
			if index >= 0 and track >= 0:
				tracks[index] = track
		_clips[key] = {"animation": animation, "tracks": tracks}

	var entry: Dictionary = _clips[key]
	var take: Animation = entry.animation
	var elapsed := seconds - delay
	var weight := smoothstep(0.0, .40, elapsed) * (1.0 - smoothstep(available - .55, available, elapsed))
	var sample_at := clampf(elapsed / available, 0, 1) * take.length
	for index: int in entry.tracks:
		var original := skeleton.get_bone_pose_rotation(index).normalized()
		var goal := take.rotation_track_interpolate(entry.tracks[index], sample_at).normalized()
		var angle := original.angle_to(goal)
		var max_angle := deg_to_rad(28.0 if speaking else 16.0)
		if skeleton.get_bone_name(index) in TRUNK:
			max_angle = deg_to_rad(8.0)
		if is_finite(angle) and angle > .0001:
			skeleton.set_bone_pose_rotation(index, original.slerp(goal, weight * minf(.78, max_angle / angle)))
	last_source = key
	last_weight = weight
