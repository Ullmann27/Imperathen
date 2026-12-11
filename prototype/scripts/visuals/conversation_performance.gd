extends RefCounted
## Upper-body layer from the licensed Meshy library on each actor's own rig.
## The voice owns the jaw. Foot locks, fingers, root and head gaze retain their
## authored poses while the speaker phrases and the listener reacts.
const Motions := preload("res://scripts/visuals/meshy_motion_library.gd")
const TRUNK := ["Spine", "Chest", "UpperChest"]
const BONES := TRUNK + ["Clavicle_L", "Clavicle_R", "Arm_L", "Arm_R", "Forearm_L", "Forearm_R"]
## The Meshy figures' own talk clips are these library clips (measured on
## Julia, Silvanus and the boy, 05.12.2026): when the body already plays the
## chosen one, the layer phrases with the next instead of doubling it.
const SPEAKER_SWAP := {"talk_with_hands_open": "talk_with_right_hand_open", "talk_with_right_hand_open": "talk_with_left_hand_raised", "talk_with_left_hand_raised": "talk_with_hands_open"}

## The gesture a feeling adds to a line (scripts/story/line_moods.gd), owner
## request of 11.12.2026: Meshy library clips on the actor's own rig, at their
## own speed, within the same arm and trunk limits as every talk gesture.
## Disappointment shrugs, anger talks with the angry clip, joy opens both hands,
## the one who hears good news agrees. An empty entry means no extra gesture:
## sadness keeps the body still and lets the face and the voice carry it.
const MOOD_GESTURES := {
	"speaker": {"happy": "talk_with_hands_open", "amused": "talk_with_hands_open",
		"disappointed": "shrug", "angry": "stand_talking_angry", "sad": ""},
	"listener": {"happy": "agree_gesture", "amused": "agree_gesture",
		"disappointed": "", "sad": "", "angry": ""},
}

var _skeleton: Skeleton3D
var _clips := {}
var last_source := ""
var last_weight := 0.0


## body_clip and body_seconds name the Meshy clip the body plays under the
## layer (and its length), so the layer never repeats the same gesture.
func sample(animator: AnimationPlayer, skeleton: Skeleton3D, asset: String, speaking: bool, cue: String, seconds: float, span: float, body_clip := "", body_seconds := 0.0, mood := "") -> void:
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
		# The body already plays a Meshy talk clip at 1.0x; the same clip on
		# top would only double it (own talk ~ talk_with_hands_open, measured).
		var clip_seconds := float((Motions.catalog().get(key, {}) as Dictionary).get("seconds", 0.0))
		if key == body_clip or absf(clip_seconds - body_seconds) < .08:
			key = SPEAKER_SWAP[key]
	elif "help" in cue or "joke" in cue or "react" in cue:
		key = "agree_gesture"
	var plain := key
	var by_mood: Dictionary = MOOD_GESTURES["speaker" if speaking else "listener"]
	if by_mood.has(mood):
		key = str(by_mood[mood])
		if key.is_empty():
			return
		if speaking and SPEAKER_SWAP.has(key):
			var mood_seconds := float((Motions.catalog().get(key, {}) as Dictionary).get("seconds", 0.0))
			if key == body_clip or absf(mood_seconds - body_seconds) < .08:
				key = SPEAKER_SWAP[key]

	var delay := .14 if speaking else maxf(.5, span * (.60 if cue.begins_with("i01_") else .37))
	if seconds < delay or span - delay < .45:
		return
	if not _clips.has(key) and key != plain and not Motions.ensure(animator, skeleton, asset, key):
		# A feeling's clip this rig cannot carry falls back to the plain gesture.
		key = plain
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
	# Meshy's clip at its own speed (1.0x): the layer ends with the clip, the
	# line or the shot cap, whichever comes first; a longer clip is cut by the
	# existing fade, never compressed into the window.
	var available := minf(minf(4.0 if speaking else 2.8, take.length), span - delay)
	if available < .45 or seconds >= delay + available:
		return
	var elapsed := seconds - delay
	var weight := smoothstep(0.0, .40, elapsed) * (1.0 - smoothstep(available - .55, available, elapsed))
	var sample_at := clampf(elapsed, 0.0, take.length)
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
