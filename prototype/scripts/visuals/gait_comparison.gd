extends RefCounted
## Opt-in comparison of two retargeted clips, bound to one exact original LOD0.
## The source clip supplies the pose. CharacterBody and VillagePerson own travel,
## the animation clock, crossfades, foot planting, terrain and gaze.
const SOURCE := "69591853d817488edaa8fd9bf8fc1d821eaeaf789f8627b3cd23b41c4ed67997"
var animations := {}
var strides := {}
var stance := {}
var sampled := {"march":0, "run":0}
var bones := PackedInt32Array()
var hips := -1

func bind(profile_path: String, model_path: String, skeleton: Skeleton3D) -> bool:
	if not is_instance_valid(skeleton) or not FileAccess.file_exists(profile_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(profile_path))
	if not parsed is Dictionary or parsed.get("source_sha256") != SOURCE or parsed.get("target") != model_path.get_file():
		return false
	if parsed.get("target_sha256") != FileAccess.get_sha256(model_path):
		return false
	hips = skeleton.find_bone("Pelvis")
	if hips < 0:
		return false
	var names: Array = []
	for gait: String in ["march", "run"]:
		var row: Dictionary = parsed.get("clips", {}).get(gait, {})
		var rotations: Dictionary = row.get("rotations", {})
		var positions: Array = row.get("hips", [])
		if names.is_empty():
			names = rotations.keys()
			for name: String in names:
				var index := skeleton.find_bone(name)
				if index < 0:
					return false
				bones.append(index)
		if rotations.size() != names.size() or positions.size() < 3 or float(row.get("stride_m", 0.0)) <= 0.0:
			return false
		var animation := Animation.new()
		animation.length = 1.0
		var pos_track := animation.add_track(Animation.TYPE_POSITION_3D)
		for f in positions.size():
			var xyz: Array = positions[f]
			animation.position_track_insert_key(pos_track, float(f)/(positions.size()-1), Vector3(xyz[0],xyz[1],xyz[2]))
		for name: String in names:
			var frames: Array = rotations.get(name, [])
			if frames.size() != positions.size():
				return false
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			for f in frames.size():
				var q: Array = frames[f]
				animation.rotation_track_insert_key(track, float(f)/(frames.size()-1), Quaternion(q[0],q[1],q[2],q[3]).normalized())
		animations[gait] = animation
		strides[gait] = float(row.stride_m)
		stance[gait] = float(row.stance_fraction)
	return true

func apply(skeleton: Skeleton3D, action: String, cycle: float) -> void:
	var animation: Animation = animations[action]
	var t := fposmod(cycle, 1.0)
	skeleton.set_bone_pose_position(hips, animation.position_track_interpolate(0, t))
	for i in bones.size():
		skeleton.set_bone_pose_rotation(bones[i], animation.rotation_track_interpolate(i+1, t))
	skeleton.force_update_all_bone_transforms()
	sampled[action] += 1
