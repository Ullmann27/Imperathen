extends RefCounted
## Clips of Meshy's animation library for every figure on Meshy's rig.
##
## Each clip was ordered once from Meshy's animation service on one donor
## figure (catalog.json names it) and is stored without a mesh. Meshy turns the
## same motion into different joint turns for each body, by a fixed turn per
## joint; that turn is read here from one clip the figure and the donor both
## have (CALIBRATION), and every other clip is carried over with it. Legs are
## then set so the ankles stand where the donor's stand, at the figure's size.
## Measured against Meshy's own result for the same clip in
## tests/meshy_motion_library_test.gd.
##
## A figure that keeps a skeleton of its own takes the clips through a bridge
## (BRIDGE_PATH, written by tests/meshy_motion_bridge_bake.gd): its joints
## follow named library joints by turns read once from Meshy's rig of its mesh.

const CATALOG_PATH := "res://assets/meshy/motions/catalog.json"
const PACK_PATH := "res://assets/meshy/motions/%s.glb"
## [clip in the figure's own file, the same motion in the library, seconds].
## A clip no later step of the figure's build has altered.
const CALIBRATION := ["pick_up", "male_bend_over_pick_up", 0.1]
const BRIDGE_PATH := "res://assets/meshy/motions/bridges.json"
## Hand shape of a bridged figure per clip category; every other clip: relaxed.
const HAND_SHAPE := {"Punching": "fist", "AttackingwithWeapon": "grip", "Blocking": "fist"}
const LEGS := [["Thigh_L", "Shin_L", "Foot_L"], ["Thigh_R", "Shin_R", "Foot_R"]]

static var _catalog: Dictionary = {}
static var _packs: Dictionary = {}
static var _donor: Dictionary = {}
static var _calibrations: Dictionary = {}
static var _made: Dictionary = {}
static var _bridges: Dictionary = {}
static var _bridges_read := false


static func catalog() -> Dictionary:
	if _catalog.is_empty() and FileAccess.file_exists(CATALOG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
		if parsed is Dictionary:
			_catalog = (parsed as Dictionary).get("clips", {})
	return _catalog


static func has_clip(key: String) -> bool:
	return catalog().has(key) and ResourceLoader.exists(PACK_PATH % str(catalog()[key].pack), "PackedScene")


## Keys of one sub-category ("Punching", "Idle", ...), sorted.
static func clips_of(sub_category: String) -> Array:
	var keys: Array = []
	for key: String in catalog():
		if str(catalog()[key].sub_category) == sub_category and has_clip(key):
			keys.append(key)
	keys.sort()
	return keys


## The bridge of a figure with a skeleton of its own; empty for figures on Meshy's rig.
static func bridge(asset_id: String) -> Dictionary:
	if not _bridges_read:
		_bridges_read = true
		if FileAccess.file_exists(BRIDGE_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BRIDGE_PATH))
			if parsed is Dictionary and (parsed as Dictionary).get("figures") is Dictionary:
				for id: String in (parsed as Dictionary).figures:
					if not _bridges.has(id):
						_bridges[id] = (parsed as Dictionary).figures[id]
	return _bridges.get(asset_id, {})


static func set_bridge(asset_id: String, value: Dictionary) -> void:
	_bridges[asset_id] = value
	_calibrations.erase(asset_id)
	for cache: String in _made.keys():
		if cache.begins_with(asset_id + "/"):
			_made.erase(cache)


## Whether library clips can be carried over to this figure at all.
static func can_carry(animator: AnimationPlayer, asset_id: String) -> bool:
	return animator != null and (animator.has_animation(str(CALIBRATION[0])) or not bridge(asset_id).is_empty())


static func _quaternion(value: Variant) -> Quaternion:
	return Quaternion(float(value[0]), float(value[1]), float(value[2]), float(value[3])).normalized()


## Joints of a skeleton as plain arrays: names, parents, rest.
static func _frame(skeleton: Skeleton3D) -> Dictionary:
	var names: Array = []
	var parents: Array = []
	var rests: Array = []
	var index := {}
	for bone in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(bone))
		parents.append(skeleton.get_bone_parent(bone))
		rests.append(skeleton.get_bone_rest(bone))
		index[skeleton.get_bone_name(bone)] = bone
	return {"names": names, "parents": parents, "rests": rests, "index": index}


static func _pack(name: String) -> Dictionary:
	if _packs.has(name):
		return _packs[name]
	var result := {}
	var packed := load(PACK_PATH % name) as PackedScene
	if packed != null:
		var scene := packed.instantiate()
		var players := scene.find_children("*", "AnimationPlayer", true, false)
		var skeletons := scene.find_children("*", "Skeleton3D", true, false)
		if not players.is_empty() and not skeletons.is_empty():
			var player := players[0] as AnimationPlayer
			for clip: String in player.get_animation_list():
				result[clip.get_file()] = player.get_animation(clip)
			if _donor.is_empty():
				_donor = _frame(skeletons[0] as Skeleton3D)
		scene.free()
	_packs[name] = result
	return result


## Track of each joint in an animation: {joint name: [rotation track, position track]}.
static func _tracks(animation: Animation) -> Dictionary:
	var found := {}
	for track in animation.get_track_count():
		var joint := str(animation.track_get_path(track).get_concatenated_subnames())
		var entry: Array = found.get(joint, [-1, -1])
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			entry[0] = track
		elif animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			entry[1] = track
		found[joint] = entry
	return found


## Skeleton-space pose of every joint at one moment of a clip.
static func _pose(frame: Dictionary, animation: Animation, tracks: Dictionary, time: float) -> Array:
	var poses: Array = []
	poses.resize((frame.names as Array).size())
	for bone in poses.size():
		var rest: Transform3D = frame.rests[bone]
		var entry: Array = tracks.get(frame.names[bone], [-1, -1])
		var turn := rest.basis.get_rotation_quaternion()
		var place := rest.origin
		if int(entry[0]) >= 0:
			turn = animation.rotation_track_interpolate(int(entry[0]), time)
		if int(entry[1]) >= 0:
			place = animation.position_track_interpolate(int(entry[1]), time)
		var local := Transform3D(Basis(turn), place)
		var parent: int = frame.parents[bone]
		# Parents come before their children in an imported skeleton.
		poses[bone] = local if parent < 0 else (poses[parent] as Transform3D) * local
	return poses


## The fixed turn per joint between the donor and this figure.
static func _calibration(asset_id: String, own: Animation, frame: Dictionary) -> Dictionary:
	if _calibrations.has(asset_id):
		return _calibrations[asset_id]
	var result := {}
	var key := str(CALIBRATION[1])
	if has_clip(key):
		var source: Animation = _pack(str(catalog()[key].pack)).get(key)
		if source != null and not _donor.is_empty():
			var time := float(CALIBRATION[2])
			var donor_pose := _pose(_donor, source, _tracks(source), time)
			var own_pose := _pose(frame, own, _tracks(own), time)
			for bone in (frame.names as Array).size():
				var name: String = frame.names[bone]
				if (_donor.index as Dictionary).has(name):
					var from := (donor_pose[int(_donor.index[name])] as Transform3D).basis.get_rotation_quaternion()
					result[name] = from.inverse() * (own_pose[bone] as Transform3D).basis.get_rotation_quaternion()
	_calibrations[asset_id] = result
	return result


static func _leg_length(frame: Dictionary, leg: Array) -> float:
	var index: Dictionary = frame.index
	if not (index.has(leg[0]) and index.has(leg[1]) and index.has(leg[2])):
		return 0.0
	return (frame.rests[int(index[leg[1]])] as Transform3D).origin.length() + (frame.rests[int(index[leg[2]])] as Transform3D).origin.length()


static func _rest_height(frame: Dictionary, joint: String) -> float:
	var bone: int = int((frame.index as Dictionary).get(joint, -1))
	var height := 0.0
	while bone >= 0:
		height += (frame.rests[bone] as Transform3D).origin.y
		bone = int(frame.parents[bone])
	return height


## The clip `key` for the figure whose own clips `animator` carries; added to
## the animator under that name. False when the figure cannot take it.
static func ensure(animator: AnimationPlayer, skeleton: Skeleton3D, asset_id: String, key: String) -> bool:
	if animator == null or skeleton == null:
		return false
	if animator.has_animation(key):
		return true
	if not has_clip(key) or not can_carry(animator, asset_id):
		return false
	var cache := asset_id + "/" + key
	var animation: Animation = _made.get(cache)
	if animation == null:
		animation = _carry_over(animator, skeleton, asset_id, key)
		if animation == null:
			return false
		_made[cache] = animation
	var library := animator.get_animation_library("")
	if library == null:
		library = AnimationLibrary.new()
		animator.add_animation_library("", library)
	if not library.has_animation(key):
		library.add_animation(key, animation)
	return true


static func _carry_over(animator: AnimationPlayer, skeleton: Skeleton3D, asset_id: String, key: String) -> Animation:
	var entry: Dictionary = catalog()[key]
	var source: Animation = _pack(str(entry.pack)).get(key)
	if source == null or _donor.is_empty():
		return null
	var frame := _frame(skeleton)
	var bridged := bridge(asset_id)
	var turns := {}
	var follows: Dictionary = bridged.get("follows", {})
	var own: Animation = null
	if bridged.is_empty():
		own = animator.get_animation(str(CALIBRATION[0]))
		turns = _calibration(asset_id, own, frame)
	else:
		own = animator.get_animation(animator.get_animation_list()[0])
		for joint: String in bridged.get("turns", {}):
			if (frame.index as Dictionary).has(joint) and (_donor.index as Dictionary).has(str(follows.get(joint, joint))):
				turns[joint] = _quaternion(bridged.turns[joint])
	if turns.is_empty() or not (frame.index as Dictionary).has("Pelvis"):
		return null
	var prefix := str(own.track_get_path(0).get_concatenated_names())
	var source_tracks := _tracks(source)
	var size := 1.0
	var donor_leg := _leg_length(_donor, LEGS[0])
	if donor_leg > 0.01 and _leg_length(frame, LEGS[0]) > 0.01:
		size = _leg_length(frame, LEGS[0]) / donor_leg
	var result := Animation.new()
	result.length = source.length
	result.loop_mode = Animation.LOOP_LINEAR if bool(entry.get("loop", false)) else Animation.LOOP_NONE
	var names: Array = frame.names
	var rotation_tracks: Array = []
	for bone in names.size():
		var track := -1
		if turns.has(names[bone]):
			track = result.add_track(Animation.TYPE_ROTATION_3D)
			result.track_set_path(track, NodePath(prefix + ":" + str(names[bone])))
			# The packs keep every second frame; a curve through them follows quick hands.
			result.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
		elif not bridged.is_empty():
			# A joint the library does not move keeps one fixed turn for the whole
			# clip, so nothing of the clip before stays in it.
			var fixed := result.add_track(Animation.TYPE_ROTATION_3D)
			result.track_set_path(fixed, NodePath(prefix + ":" + str(names[bone])))
			var shape: Dictionary = (bridged.get("hand_shapes", {}) as Dictionary).get(str(HAND_SHAPE.get(str(entry.sub_category), "relaxed")), {})
			var turn: Quaternion = _quaternion(shape[names[bone]]) if shape.has(names[bone]) else (frame.rests[bone] as Transform3D).basis.get_rotation_quaternion()
			result.rotation_track_insert_key(fixed, 0.0, turn)
		rotation_tracks.append(track)
	var pelvis: int = int(frame.index.Pelvis)
	var pelvis_track := result.add_track(Animation.TYPE_POSITION_3D)
	result.track_set_path(pelvis_track, NodePath(prefix + ":Pelvis"))
	var donor_pelvis: int = int(_donor.index.Pelvis)
	var donor_pelvis_rest: Vector3 = (_donor.rests[donor_pelvis] as Transform3D).origin
	var pelvis_rest: Vector3 = (frame.rests[pelvis] as Transform3D).origin
	var timing: Array = source_tracks.get("Pelvis", [-1, -1])
	var clock: int = int(timing[1]) if int(timing[1]) >= 0 else int(timing[0])
	if clock < 0:
		return null
	for step in source.track_get_key_count(clock):
		var time := source.track_get_key_time(clock, step)
		var donor_pose := _pose(_donor, source, source_tracks, time)
		# Skeleton-space turn of every joint, then the place of the pelvis.
		var world: Array = []
		world.resize(names.size())
		for bone in names.size():
			var name: String = names[bone]
			if turns.has(name):
				world[bone] = (donor_pose[int(_donor.index[str(follows.get(name, name))])] as Transform3D).basis.get_rotation_quaternion() * (turns[name] as Quaternion)
			else:
				var parent_turn: Quaternion = world[int(frame.parents[bone])] if int(frame.parents[bone]) >= 0 else Quaternion.IDENTITY
				world[bone] = parent_turn * (frame.rests[bone] as Transform3D).basis.get_rotation_quaternion()
		var donor_place: Vector3 = (donor_pose[donor_pelvis] as Transform3D).origin
		var place := Vector3(donor_place.x * size, pelvis_rest.y + (donor_place.y - donor_pelvis_rest.y) * size, donor_place.z * size)
		var parent_of_pelvis: int = int(frame.parents[pelvis])
		var pelvis_local := place
		if parent_of_pelvis >= 0:
			pelvis_local = (world[parent_of_pelvis] as Quaternion).inverse() * (place - _origin_of(frame, world, parent_of_pelvis))
		for leg: Array in LEGS:
			_set_leg(frame, world, pelvis, place, leg, donor_pose, size)
		for bone in names.size():
			if int(rotation_tracks[bone]) < 0:
				continue
			var parent: int = int(frame.parents[bone])
			var local: Quaternion = world[bone] if parent < 0 else (world[parent] as Quaternion).inverse() * (world[bone] as Quaternion)
			result.rotation_track_insert_key(int(rotation_tracks[bone]), time, local.normalized())
		result.position_track_insert_key(pelvis_track, time, pelvis_local)
	return result


## Skeleton-space place of a joint above the pelvis (the armature's own root).
static func _origin_of(frame: Dictionary, world: Array, bone: int) -> Vector3:
	var parent: int = int(frame.parents[bone])
	var rest: Transform3D = frame.rests[bone]
	return rest.origin if parent < 0 else _origin_of(frame, world, parent) + (world[parent] as Quaternion) * rest.origin


## Turns thigh and shin so the ankle stands where the donor's stands, at this
## figure's size. The knee keeps the side it bends to; the foot keeps its turn.
static func _set_leg(frame: Dictionary, world: Array, pelvis: int, pelvis_place: Vector3, leg: Array, donor_pose: Array, size: float) -> void:
	var index: Dictionary = frame.index
	if not (index.has(leg[0]) and index.has(leg[1]) and index.has(leg[2]) and (_donor.index as Dictionary).has(leg[2])):
		return
	var thigh: int = int(index[leg[0]])
	var shin: int = int(index[leg[1]])
	var foot: int = int(index[leg[2]])
	if int(frame.parents[thigh]) != pelvis or int(frame.parents[shin]) != thigh or int(frame.parents[foot]) != shin:
		return
	var upper := (frame.rests[shin] as Transform3D).origin
	var lower := (frame.rests[foot] as Transform3D).origin
	var hip: Vector3 = pelvis_place + (world[pelvis] as Quaternion) * (frame.rests[thigh] as Transform3D).origin
	var knee: Vector3 = hip + (world[thigh] as Quaternion) * upper
	var ankle: Vector3 = knee + (world[shin] as Quaternion) * lower
	var donor_foot: int = int(_donor.index[leg[2]])
	var donor_ankle: Vector3 = (donor_pose[donor_foot] as Transform3D).origin
	var donor_rest_height := _rest_height(_donor, str(leg[2]))
	var goal := Vector3(donor_ankle.x * size, _rest_height(frame, str(leg[2])) + (donor_ankle.y - donor_rest_height) * size, donor_ankle.z * size)
	var reach := goal - hip
	var first := upper.length()
	var second := lower.length()
	var distance := clampf(reach.length(), absf(first - second) + 0.001, first + second - 0.001)
	if reach.length() < 0.001:
		return
	var axis := reach.normalized()
	var along := (first * first - second * second + distance * distance) / (2.0 * distance)
	var aside := sqrt(maxf(first * first - along * along, 0.0))
	var bend := (knee - hip) - axis * (knee - hip).dot(axis)
	if bend.length() < 0.0005:
		bend = (world[thigh] as Quaternion) * Vector3.FORWARD
		bend -= axis * bend.dot(axis)
	var new_knee := hip + axis * along + bend.normalized() * aside
	var new_ankle := hip + axis * distance
	world[thigh] = Quaternion(knee - hip, new_knee - hip).normalized() * (world[thigh] as Quaternion) if not (knee - hip).normalized().is_equal_approx((new_knee - hip).normalized()) else world[thigh]
	var shin_before := (ankle - knee).normalized()
	var shin_after := (new_ankle - new_knee).normalized()
	if not shin_before.is_equal_approx(shin_after):
		world[shin] = Quaternion(shin_before, shin_after).normalized() * (world[shin] as Quaternion)
