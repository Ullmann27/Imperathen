extends RefCounted
## Upper-arm accents from the already booked Meshy walking clips. The common
## walk still owns pelvis, legs, fingers, world speed and foot contact.
const Motions := preload("res://scripts/visuals/meshy_motion_library.gd")
## Source clip and measured start/cycle as fractions of its native timeline.
## Align the visible swing to the primary walk's alternating step, not to the
## entire (sometimes three-cycle) source file.
const PROFILES := {
	"story_julia": ["walking_woman", 0.06, 1.0],
	"story_gaius": ["casual_walk", 0.294, 1.0 / 3.0],
	"story_felix": ["quick_walk", 0.569, 1.0 / 3.0],
}
const BONES := ["Arm_L", "Arm_R", "Forearm_L", "Forearm_R"]
const MAX_DEGREES := 10.0

var _rig: Skeleton3D
var _animator: AnimationPlayer
var _animation: Animation
var _tracks := {}
var _profile: Array = []
var _key := ""
var sampled_clip := ""

func apply(animator: AnimationPlayer, rig: Skeleton3D, asset: String, phase: float, speed: float) -> void:
	sampled_clip = ""
	if not is_instance_valid(rig) or not is_instance_valid(animator) or not PROFILES.has(asset) or speed <= 0.22:
		return
	if _rig != rig or _animator != animator or _key != asset:
		_bind(animator, rig, asset)
	if _tracks.is_empty():
		return
	var weight := 0.36 * smoothstep(0.22, 0.80, speed)
	var cycle_phase := fposmod(phase, 1.0)
	var at := fposmod(float(_profile[1]) + cycle_phase * float(_profile[2]), 1.0) * _animation.length
	var start := float(_profile[1]) * _animation.length
	# The clipped cycle may not return to the exact arm angle on its last
	# frame. Ease that small seam while leaving the base walk untouched.
	var seam := smoothstep(0.83, 1.0, cycle_phase)
	for bone: int in _tracks:
		var track: int = _tracks[bone]
		var native := rig.get_bone_pose_rotation(bone).normalized()
		var turn := _animation.rotation_track_interpolate(track, at).normalized()
		var beginning := _animation.rotation_track_interpolate(track, start).normalized()
		turn = turn.slerp(beginning, seam)
		var angle := native.angle_to(turn)
		if is_finite(angle) and angle > 0.0001:
			rig.set_bone_pose_rotation(bone, native.slerp(turn, minf(weight, deg_to_rad(MAX_DEGREES) / angle)))
	sampled_clip = str(_profile[0])

func _bind(animator: AnimationPlayer, rig: Skeleton3D, asset: String) -> void:
	_rig = rig
	_animator = animator
	_key = asset
	_animation = null
	_tracks.clear()
	_profile = PROFILES[asset]
	var clip := str(_profile[0])
	if not Motions.ensure(animator, rig, asset, clip):
		return
	_animation = animator.get_animation(clip)
	var native_tracks := Motions._tracks(_animation)
	for label: String in BONES:
		var bone := rig.find_bone(label)
		var track := int((native_tracks.get(label, [-1, -1]) as Array)[0])
		if bone < 0 or track < 0:
			_tracks.clear()
			return
		_tracks[bone] = track
