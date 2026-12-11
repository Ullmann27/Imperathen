extends RefCounted
## Model-axis rotation deltas from explicitly admitted Motion_18 actions.
## This does not own actor position, joint translations, root motion or grounding.

const PATH := "res://assets/animations/motion18_profiles.json"
const SOURCE_SHA256 := "4ebeb193f4ef97ccaef88e3f3765a656e4a0e2eda6f14ecc7f19e8ef43e145f0"
const UPPER := ["Spine", "Head", "Arm_L", "Forearm_L", "Hand_L", "Arm_R", "Forearm_R", "Hand_R"]
const LEGS := ["Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R"]
const PARENTS := {"Spine":"Pelvis", "Head":"Spine", "Arm_L":"Spine", "Forearm_L":"Arm_L", "Hand_L":"Forearm_L",
	"Arm_R":"Spine", "Forearm_R":"Arm_R", "Hand_R":"Forearm_R", "Thigh_L":"Pelvis", "Shin_L":"Thigh_L",
	"Foot_L":"Shin_L", "Thigh_R":"Pelvis", "Shin_R":"Thigh_R", "Foot_R":"Shin_R"}
const IDENTITIES := {"Caesar_ProudWalk":"hist:caesar", "Brutus_RestrainedWalk":"hist:brutus", "Brutus_Guilt":"hist:brutus",
	"NPC_GreetWarm":"npc:adult", "NPC_ExplainMarket":"npc:adult", "NPC_ForgeRest":"npc:adult",
	"NPC_ListenConcern":"npc:adult"}

static var _cache: Dictionary = {}
static var _loaded := false

var _skeleton: Skeleton3D
var _profile: Dictionary
var _binding: Dictionary = {}
var _prior: Dictionary = {}


static func select_clip(id: String, identity: String) -> Dictionary:
	if not IDENTITIES.has(id) or IDENTITIES[id] != identity:
		return {}
	if not _loaded:
		_loaded = true
		var text := FileAccess.get_file_as_string(PATH)
		var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
		if data is Dictionary and data.get("schema") == 1 and data.get("source_sha256") == SOURCE_SHA256 and data.get("fps") == 24:
			var clips: Variant = data.get("clips")
			if clips is Dictionary:
				_cache = clips
	var profile: Variant = _cache.get(id)
	if not profile is Dictionary or profile.get("identity") != identity or not _valid_profile(profile):
		return {}
	return profile


static func _valid_profile(profile: Dictionary) -> bool:
	var frames := int(profile.get("frames", 0))
	var duration := float(profile.get("duration", 0.0))
	var tracks: Variant = profile.get("rotation_model_deltas")
	var mode: String = profile.get("mode", "")
	if frames < 2 or absf(duration - float(frames - 1) / 24.0) > 0.00001 or not tracks is Dictionary or mode not in ["once", "loop"]:
		return false
	var bones: Array = UPPER + LEGS if mode == "loop" else UPPER
	if tracks.size() != bones.size():
		return false
	for bone: String in bones:
		var track: Variant = tracks.get(bone)
		if not track is Array or track.size() != frames:
			return false
		for row: Variant in track:
			if not row is Array or row.size() != 4:
				return false
			for c: Variant in row:
				if not (c is float or c is int):
					return false
			var q := Quaternion(row[0], row[1], row[2], row[3])
			if not q.is_finite() or absf(q.length_squared() - 1.0) > 0.0001:
				return false
	return true


static func rotation_at(profile: Dictionary, bone: String, time: float) -> Quaternion:
	var track: Array = profile.rotation_model_deltas.get(bone, [])
	if track.is_empty():
		return Quaternion.IDENTITY
	var duration := float(profile.duration)
	var t := fposmod(time, duration) if profile.mode == "loop" else clampf(time, 0.0, duration)
	var key := clampf(t / duration * float(track.size() - 1), 0.0, float(track.size() - 1))
	var a: Array = track[int(key)]
	var b: Array = track[mini(int(key) + 1, track.size() - 1)]
	return Quaternion(a[0], a[1], a[2], a[3]).normalized().slerp(
		Quaternion(b[0], b[1], b[2], b[3]).normalized(), fposmod(key, 1.0))


func bind(rig: Skeleton3D, id: String, identity: String, upper_only: bool = true) -> bool:
	restore()
	_skeleton = null
	_binding.clear()
	_profile = select_clip(id, identity)
	if _profile.is_empty() or not is_instance_valid(rig):
		return false
	var bones := UPPER
	if not upper_only and _profile.mode == "loop":
		bones = UPPER + LEGS
	for bone: String in bones:
		var joint := rig.find_bone(bone)
		var parent := rig.find_bone(PARENTS[bone])
		if joint < 0 or parent < 0:
			_binding.clear()
			return false
		var ancestor := rig.get_bone_parent(joint)
		while ancestor >= 0 and ancestor != parent:
			ancestor = rig.get_bone_parent(ancestor)
		if ancestor != parent:
			_binding.clear()
			return false
		_binding[bone] = [joint, rig.get_bone_global_rest(joint).basis.orthonormalized().get_rotation_quaternion()]
	_skeleton = rig
	return true


func duration() -> float:
	return float(_profile.get("duration", 0.0))


func apply(time: float, weight: float) -> int:
	if not is_instance_valid(_skeleton) or weight <= 0.0:
		return 0
	# Track and restore our own changes before the upstream animator or
	# another layer runs. This also handles native clips with static channels.
	for bone: String in _binding:
		var joint: int = _binding[bone][0]
		var rest: Quaternion = _binding[bone][1]
		var delta := rest.inverse() * rotation_at(_profile, bone, time) * rest
		var before := _skeleton.get_bone_pose_rotation(joint)
		_prior[joint] = before
		_skeleton.set_bone_pose_rotation(joint, before * Quaternion.IDENTITY.slerp(delta, clampf(weight, 0.0, 1.0)))
	return _binding.size()


func restore() -> void:
	if is_instance_valid(_skeleton):
		for joint: int in _prior:
			_skeleton.set_bone_pose_rotation(joint, _prior[joint])
	_prior.clear()
