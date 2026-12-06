extends RefCounted
## Re-binds skin that Meshy's auto-rigger tied to helper bones no clip moves.
##
## Found 06.12.2026 on Titus (story_town_cloth_merchant) and on every Meshy
## archer (combat_archer), all four detail levels: next to the real arms the
## rig carries a second, A-posed arm chain (Bone_024..Bone_033) hanging from
## the head. No Meshy clip keys those bones, so the share of arm skin bound to
## them stays up where the arm was in the bind pose while the real arm hangs
## down: the upper and lower arms swell to twice their width ("verzogene
## Arme"). The same rigger bound some archer shoe points to a helper under
## the left forearm.
##
## Nothing is animated here and no clip changes: a skin bind on such a helper
## bone is moved to the real bone it lies on (within MAX_GAP_M of that bone's
## segment), with its bind pose corrected so the bind pose of the mesh stays
## exactly where it was. From then on that skin follows the Meshy clip of the
## real arm, hand or foot like the rest of the limb. Helpers on the head or
## neck (hair, caps, veils, braids) and helpers far from any limb (skirts,
## quivers, cloth) keep their binding.

const MeshyFaceBinding := preload("res://scripts/visuals/meshy_face_binding.gd")
const MARK := "imperathen_meshy_rig_repair"
const MAX_GAP_M := 0.05
const KEEP := ["Head", "Neck"]
const MOVING_RAD := 0.05
const MOVING_M := 0.01
static var _helper := RegEx.create_from_string("^Bone_\\d+$")


static func _is_helper(name: String) -> bool:
	return _helper.search(name) != null


static func _segment_gap(point: Vector3, from: Vector3, to: Vector3) -> float:
	var line := to - from
	var share := clampf((point - from).dot(line) / maxf(line.length_squared(), 1e-8), 0.0, 1.0)
	return point.distance_to(from + line * share)


## Bone index of each helper no clip moves -> index of the real bone it lies on.
static func targets(skeleton: Skeleton3D, moving: Dictionary) -> Dictionary:
	var segments: Array = []
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone)
		if _is_helper(name):
			continue
		var head := skeleton.get_bone_global_rest(bone).origin
		var tail := head
		for child: int in skeleton.get_bone_children(bone):
			if not _is_helper(skeleton.get_bone_name(child)):
				tail = skeleton.get_bone_global_rest(child).origin
				break
		segments.append([bone, head, tail])
	var result := {}
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone)
		if not _is_helper(name) or moving.has(name):
			continue
		var point := skeleton.get_bone_global_rest(bone).origin
		var best := -1
		var gap := INF
		for segment: Array in segments:
			var distance := _segment_gap(point, segment[1], segment[2])
			if distance < gap:
				gap = distance
				best = int(segment[0])
		if best >= 0 and best != skeleton.get_bone_parent(bone) and gap <= MAX_GAP_M and skeleton.get_bone_name(best) not in KEEP:
			result[bone] = best
	return result


## Names of the bones some clip of the figure turns or shifts away from their
## rest. Meshy also exports constant keys for helpers (an archer's shoe helper
## under the right forearm is keyed at its rest in every clip): keys alone do
## not count as motion.
static func moving_bones(body: Node, skeleton: Skeleton3D) -> Dictionary:
	var result := {}
	for player: AnimationPlayer in body.find_children("*", "AnimationPlayer", true, false):
		for clip: StringName in player.get_animation_list():
			var animation := player.get_animation(clip)
			for track in animation.get_track_count():
				var name := str(animation.track_get_path(track).get_concatenated_subnames())
				if result.has(name):
					continue
				var bone := skeleton.find_bone(name)
				if bone < 0:
					continue
				var rest := skeleton.get_bone_rest(bone)
				var kind := animation.track_get_type(track)
				for key in animation.track_get_key_count(track):
					var value: Variant = animation.track_get_key_value(track, key)
					if kind == Animation.TYPE_ROTATION_3D and (value as Quaternion).angle_to(rest.basis.get_rotation_quaternion()) > MOVING_RAD:
						result[name] = true
						break
					if kind == Animation.TYPE_POSITION_3D and (value as Vector3).distance_to(rest.origin) > MOVING_M:
						result[name] = true
						break
	return result


## Repairs the skins of one instantiated Meshy figure. Skins are shared by
## every instance of the same file, so the work happens once per file; the
## return value is the number of binds moved (0 when nothing was wrong or the
## file was already repaired). The face of a figure listed in
## face_binding.json is bound to its head here as well (meshy_face_binding.gd).
static func repair(body: Node) -> int:
	if body == null:
		return 0
	MeshyFaceBinding.apply(body)
	var meshes: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin != null and not mesh.skin.has_meta(MARK):
			meshes.append(mesh)
	if meshes.is_empty():
		return 0
	var skeletons := body.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return 0
	var skeleton := skeletons[0] as Skeleton3D
	var moves := targets(skeleton, moving_bones(body, skeleton))
	var moved := 0
	for mesh in meshes:
		var skin := mesh.skin
		if not moves.is_empty():
			for bind in skin.get_bind_count():
				var bind_name := skin.get_bind_name(bind)
				var bone := skeleton.find_bone(bind_name) if bind_name != &"" else skin.get_bind_bone(bind)
				if not moves.has(bone):
					continue
				var real: int = moves[bone]
				var keep_rest := skeleton.get_bone_global_rest(real).affine_inverse() * skeleton.get_bone_global_rest(bone)
				skin.set_bind_pose(bind, keep_rest * skin.get_bind_pose(bind))
				if bind_name != &"":
					skin.set_bind_name(bind, skeleton.get_bone_name(real))
				else:
					skin.set_bind_bone(bind, real)
				moved += 1
		skin.set_meta(MARK, true)
	return moved
