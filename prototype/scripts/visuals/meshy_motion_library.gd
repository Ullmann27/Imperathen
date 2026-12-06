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
## These four builds retain the complete, unmodified Meshy Idle 4 (action 244).
const IDLE_4_FIGURES := ["story_terentia_r2", "story_philon", "story_rutilus", "story_malchio"]
## Only the dialogue layer and its direct reference have been validated for
## these rigs with non-articulated fingers.
const PORT_GESTURES := ["idle_4", "listening_gesture", "agree_gesture", "talk_with_right_hand_open", "talk_with_hands_open", "talk_with_left_hand_raised"]
const IDLE_4_CALIBRATION := ["idle", "idle_4", 0.1]
## Figures whose own file has no pick-up: another clip both rigs have, as
## Meshy delivered it on each (build_story_parent.py alters no clip outside
## IN_PLACE and STANDING). The player boy of 05.12.2026 was animated by Meshy
## with Catching Breath (action 31), which the library holds as well.
const OWN_CALIBRATION := {"story_player_youth": ["catch_breath", "catching_breath", 0.1]}
const BRIDGE_PATH := "res://assets/meshy/motions/bridges.json"
## Hand shape of a bridged figure per clip category; every other clip: relaxed.
const HAND_SHAPE := {"Punching": "fist", "AttackingwithWeapon": "grip", "Blocking": "fist"}
## How often a library clip is read when it is carried over to a figure.
const SAMPLES_PER_SECOND := 30.0
const LEGS := [["Thigh_L", "Shin_L", "Foot_L"], ["Thigh_R", "Shin_R", "Foot_R"]]

## Measuring tools set this to see the clips as Meshy delivered them.
static var raw_ground := false
const OWN_GROUND_PATH := "res://assets/meshy/characters/ground.json"
static var _own_ground: Dictionary = {}
static var _own_ground_read := false
static var _catalog: Dictionary = {}
static var _packs: Dictionary = {}
static var _donor: Dictionary = {}
static var _calibrations: Dictionary = {}
static var _stands := {}
static var _made: Dictionary = {}
static var _bridges: Dictionary = {}
static var _bridges_read := false
static var _has_clip: Dictionary = {}
## Clips carried over on worker threads (prepare): {asset/key: job}. The
## dictionary itself is only changed on the main thread; a job's state and
## result change under _jobs_lock.
static var _jobs: Dictionary = {}
static var _job_tasks: Dictionary = {}
static var _jobs_lock := Mutex.new()
const JOB_QUEUED := 0
const JOB_RUNNING := 1
const JOB_DONE := 2


static func catalog() -> Dictionary:
	if _catalog.is_empty() and FileAccess.file_exists(CATALOG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
		if parsed is Dictionary:
			_catalog = (parsed as Dictionary).get("clips", {})
	return _catalog


static func has_clip(key: String) -> bool:
	# Asked many times per frame (variants, idle breaks); the files do not change.
	if not _has_clip.has(key):
		_has_clip[key] = catalog().has(key) and ResourceLoader.exists(PACK_PATH % str(catalog()[key].pack), "PackedScene")
	return _has_clip[key]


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
	_stands.erase(asset_id)
	for cache: String in _made.keys():
		if cache.begins_with(asset_id + "/"):
			_made.erase(cache)


## Whether library clips can be carried over to this figure at all.
static func can_carry(animator: AnimationPlayer, asset_id: String) -> bool:
	if animator == null:
		return false
	if asset_id in IDLE_4_FIGURES:
		var own := animator.get_animation("idle") if animator.has_animation("idle") else null
		var entry: Dictionary = catalog().get("idle_4", {})
		return own != null and int(entry.get("action_id", -1)) == 244 and absf(own.length - float(entry.get("seconds", 0.0))) < .045 and has_clip("idle_4")
	return animator.has_animation(str(_calibration_pair(asset_id)[0])) or not bridge(asset_id).is_empty()


static func _calibration_pair(asset_id: String) -> Array:
	if asset_id in IDLE_4_FIGURES:
		return IDLE_4_CALIBRATION
	return OWN_CALIBRATION.get(asset_id, CALIBRATION)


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
			# The importer takes a closing "_loop" off a clip's name; the catalog keeps it.
			for key: String in catalog():
				if str(catalog()[key].pack) == name and not result.has(key) and result.has(key.trim_suffix("_loop")):
					result[key] = result[key.trim_suffix("_loop")]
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
	var key := str(_calibration_pair(asset_id)[1])
	if has_clip(key):
		var source: Animation = _pack(str(catalog()[key].pack)).get(key)
		if source != null and not _donor.is_empty():
			var time := float(_calibration_pair(asset_id)[2])
			var donor_pose := _pose(_donor, source, _tracks(source), time)
			var own_pose := _pose(frame, own, _tracks(own), time)
			for bone in (frame.names as Array).size():
				var name: String = frame.names[bone]
				if (_donor.index as Dictionary).has(name):
					var from := (donor_pose[int(_donor.index[name])] as Transform3D).basis.get_rotation_quaternion()
					result[name] = from.inverse() * (own_pose[bone] as Transform3D).basis.get_rotation_quaternion()
	_calibrations[asset_id] = result
	return result


## Where Meshy stands this figure against the donor, read from the same motion
## on both rigs: the hips over the origin, and each ankle under the hips (a
## body with longer feet or a wider stance keeps them). The ankles' share
## turns with the hips.
static func _stand_place(asset_id: String, own: Animation, frame: Dictionary, size: float) -> Dictionary:
	if _stands.has(asset_id):
		return _stands[asset_id]
	var result := {"hips": Vector3.ZERO, "feet": {}}
	var key := str(_calibration_pair(asset_id)[1])
	var source: Animation = _pack(str(catalog()[key].pack)).get(key) if has_clip(key) else null
	if source != null and own != null and (frame.index as Dictionary).has("Pelvis"):
		var mine: Array = _pose(frame, own, _tracks(own), 0.0)
		var donors: Array = _pose(_donor, source, _tracks(source), 0.0)
		var hips: Vector3 = (mine[int(frame.index.Pelvis)] as Transform3D).origin
		var donor_hips: Transform3D = donors[int(_donor.index.Pelvis)]
		result.hips = Vector3(hips.x - donor_hips.origin.x * size, 0.0, hips.z - donor_hips.origin.z * size)
		for leg: Array in LEGS:
			var foot := str(leg[2])
			if not ((frame.index as Dictionary).has(foot) and (_donor.index as Dictionary).has(foot)):
				continue
			var ankle: Vector3 = (mine[int(frame.index[foot])] as Transform3D).origin
			var donor_ankle: Vector3 = (donors[int(_donor.index[foot])] as Transform3D).origin
			var apart := Vector3(ankle.x - donor_ankle.x * size - result.hips.x, 0.0, ankle.z - donor_ankle.z * size - result.hips.z)
			result.feet[foot] = apart.rotated(Vector3.UP, -_heading(donor_hips.basis))
	_stands[asset_id] = result
	return result


## The way the hips face, as a turn about the upright axis.
static func _heading(basis: Basis) -> float:
	return atan2(basis.z.x, basis.z.z)


## Metres each clip is lifted on this figure to stand on the floor, measured
## on the real triangles of its feet (tests/meshy_sole_contact_test.gd --bake):
## {"own": its own Meshy clips, "library": library clips as it takes them}.
static func figure_ground(asset_id: String) -> Dictionary:
	if not _own_ground_read:
		_own_ground_read = true
		if FileAccess.file_exists(OWN_GROUND_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(OWN_GROUND_PATH))
			if parsed is Dictionary:
				_own_ground = (parsed as Dictionary).get("figures", {})
	return _own_ground.get(asset_id, {})


static func own_ground(asset_id: String) -> Dictionary:
	return figure_ground(asset_id).get("own", {})


## Sets the figure's own clips on the floor: Meshy delivers its standing clips
## with the soles some three centimetres below it and its walk a little above.
## The hips' path is moved by the measured amount, once per shared clip.
static func ground_own(animator: AnimationPlayer, skeleton: Skeleton3D, asset_id: String) -> int:
	var lifts := own_ground(asset_id)
	if raw_ground or animator == null or skeleton == null or lifts.is_empty():
		return 0
	var pelvis := skeleton.find_bone("Pelvis")
	if pelvis < 0:
		return 0
	# Upright in the model, expressed where the hips' path is keyed.
	var to_model := Basis.IDENTITY
	var node: Node = skeleton
	while node != null and node != animator.get_node_or_null(animator.root_node):
		if node is Node3D:
			to_model = (node as Node3D).transform.basis * to_model
		node = node.get_parent()
	var parent := skeleton.get_bone_parent(pelvis)
	if parent >= 0:
		to_model = to_model * skeleton.get_bone_global_rest(parent).basis
	var done := 0
	for clip: String in lifts:
		if not animator.has_animation(clip):
			continue
		var animation := animator.get_animation(clip)
		if animation.has_meta("meshy_grounded"):
			continue
		animation.set_meta("meshy_grounded", true)
		var move: Vector3 = to_model.inverse() * Vector3(0.0, float(lifts[clip]), 0.0)
		var track := int((_tracks(animation).get("Pelvis", [-1, -1]) as Array)[1])
		if track < 0:
			track = animation.add_track(Animation.TYPE_POSITION_3D)
			var prefix := str(animation.track_get_path(0).get_concatenated_names())
			animation.track_set_path(track, NodePath(prefix + ":Pelvis"))
			animation.position_track_insert_key(track, 0.0, skeleton.get_bone_rest(pelvis).origin)
		for key in animation.track_get_key_count(track):
			animation.track_set_key_value(track, key, (animation.track_get_key_value(track, key) as Vector3) + move)
		done += 1
	return done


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
	if asset_id in IDLE_4_FIGURES and key not in PORT_GESTURES:
		return false
	if not has_clip(key) or not can_carry(animator, asset_id):
		return false
	var cache := asset_id + "/" + key
	var animation: Animation = _made.get(cache)
	if animation == null and _jobs.has(cache):
		animation = _collect(cache)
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


## Carries clips over on worker threads before they are played, so the
## frame that first plays one does not wait for it (17-68 ms each on a
## desktop core, several figures in one frame). Everything that reads the
## figure's nodes or fills the shared tables runs here on the main thread;
## the worker only reads what it is handed. Urgent clips (a conversation
## about to start) go ahead of the rest. Returns how many were queued.
static func prepare(animator: AnimationPlayer, skeleton: Skeleton3D, asset_id: String, keys: Array, urgent := false) -> int:
	if animator == null or skeleton == null or not can_carry(animator, asset_id):
		return 0
	_reap()
	var queued := 0
	for key: String in keys:
		if animator.has_animation(key) or not has_clip(key):
			continue
		if asset_id in IDLE_4_FIGURES and key not in PORT_GESTURES:
			continue
		var cache := asset_id + "/" + key
		if _made.has(cache) or _jobs.has(cache):
			continue
		var inputs := _carry_inputs(animator, skeleton, asset_id, key)
		if inputs.is_empty():
			continue
		var job := {"state": JOB_QUEUED, "inputs": inputs, "result": null}
		_jobs_lock.lock()
		_jobs[cache] = job
		_jobs_lock.unlock()
		_job_tasks[cache] = WorkerThreadPool.add_task(func() -> void: _run_job(cache), urgent, "Meshy clip " + cache)
		queued += 1
	return queued


## Whether a clip is ready for this figure without work in the frame.
static func is_ready(animator: AnimationPlayer, asset_id: String, key: String) -> bool:
	if animator != null and animator.has_animation(key):
		return true
	var cache := asset_id + "/" + key
	if _made.has(cache):
		return true
	if not _jobs.has(cache):
		return false
	_jobs_lock.lock()
	var done := int((_jobs[cache] as Dictionary).state) == JOB_DONE
	_jobs_lock.unlock()
	return done


## Clips still being carried over on worker threads.
static func pending() -> int:
	_reap()
	return _jobs.size()


static func _run_job(cache: String) -> void:
	_jobs_lock.lock()
	var job: Dictionary = _jobs.get(cache, {})
	if job.is_empty() or int(job.state) != JOB_QUEUED:
		# Taken by the main thread already (it needed the clip first).
		_jobs_lock.unlock()
		return
	job.state = JOB_RUNNING
	var inputs: Dictionary = job.inputs
	_jobs_lock.unlock()
	var made := _carry_from(inputs)
	_jobs_lock.lock()
	job.result = made
	job.inputs = {}
	job.state = JOB_DONE
	_jobs_lock.unlock()


## The clip of a queued job, now: one still waiting is carried over here,
## one a worker is carrying is waited for.
static func _collect(cache: String) -> Animation:
	_jobs_lock.lock()
	var job: Dictionary = _jobs[cache]
	var state := int(job.state)
	var inputs: Dictionary = {}
	if state == JOB_QUEUED:
		job.state = JOB_RUNNING
		inputs = job.inputs
	_jobs_lock.unlock()
	var made: Animation = null
	if state == JOB_QUEUED:
		made = _carry_from(inputs)
		_jobs_lock.lock()
		job.result = made
		job.inputs = {}
		job.state = JOB_DONE
		_jobs_lock.unlock()
	else:
		if state == JOB_RUNNING:
			WorkerThreadPool.wait_for_task_completion(int(_job_tasks[cache]))
			_job_tasks.erase(cache)
		_jobs_lock.lock()
		made = job.result
		_jobs_lock.unlock()
	_jobs_lock.lock()
	_jobs.erase(cache)
	_jobs_lock.unlock()
	if made != null:
		_made[cache] = made
	_reap()
	return made


## Settles every carry-over still queued or running, when the last figure
## goes (scene change, quit): a queued job is dropped (its task returns at
## once, the clip is carried over again when it is first played), a running
## one is waited for and kept. Without this Godot's exit waited forever for
## worker tasks nobody collected (06.12.2026: headless tests hung in quit()
## with queued Meshy clip jobs; the same applies to quitting the game).
static func settle_all() -> void:
	_jobs_lock.lock()
	for cache: String in _jobs.keys():
		var job: Dictionary = _jobs[cache]
		if int(job.state) == JOB_QUEUED:
			job.state = JOB_DONE
			job.inputs = {}
			job.result = null
	_jobs_lock.unlock()
	for cache: String in _job_tasks.keys():
		WorkerThreadPool.wait_for_task_completion(int(_job_tasks[cache]))
	_job_tasks.clear()
	_jobs_lock.lock()
	for cache: String in _jobs.keys():
		var made: Animation = (_jobs[cache] as Dictionary).result
		if made != null:
			_made[cache] = made
	_jobs.clear()
	_jobs_lock.unlock()


## Hands finished worker results to the cache and releases their tasks.
static func _reap() -> void:
	for cache: String in _job_tasks.keys():
		var task := int(_job_tasks[cache])
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		_job_tasks.erase(cache)
		if not _jobs.has(cache):
			continue
		_jobs_lock.lock()
		var job: Dictionary = _jobs[cache]
		var done := int(job.state) == JOB_DONE
		var made: Animation = job.result
		if done:
			_jobs.erase(cache)
		_jobs_lock.unlock()
		if done and made != null:
			_made[cache] = made


static func _carry_over(animator: AnimationPlayer, skeleton: Skeleton3D, asset_id: String, key: String) -> Animation:
	var inputs := _carry_inputs(animator, skeleton, asset_id, key)
	return null if inputs.is_empty() else _carry_from(inputs)


## What carrying a clip over needs from the figure and the shared tables.
static func _carry_inputs(animator: AnimationPlayer, skeleton: Skeleton3D, asset_id: String, key: String) -> Dictionary:
	var entry: Dictionary = catalog()[key]
	var source: Animation = _pack(str(entry.pack)).get(key)
	if source == null or _donor.is_empty():
		return {}
	var frame := _frame(skeleton)
	var bridged := bridge(asset_id)
	var turns := {}
	var follows: Dictionary = bridged.get("follows", {})
	var own: Animation = null
	if bridged.is_empty():
		own = animator.get_animation(str(_calibration_pair(asset_id)[0]))
		turns = _calibration(asset_id, own, frame)
	else:
		own = animator.get_animation(animator.get_animation_list()[0])
		for joint: String in bridged.get("turns", {}):
			if (frame.index as Dictionary).has(joint) and (_donor.index as Dictionary).has(str(follows.get(joint, joint))):
				turns[joint] = _quaternion(bridged.turns[joint])
	if turns.is_empty() or not (frame.index as Dictionary).has("Pelvis"):
		return {}
	var prefix := str(own.track_get_path(0).get_concatenated_names())
	var size := 1.0
	var donor_leg := _leg_length(_donor, LEGS[0])
	if donor_leg > 0.01 and _leg_length(frame, LEGS[0]) > 0.01:
		size = _leg_length(frame, LEGS[0]) / donor_leg
	# Meshy's clips do not all stand on the ground: the catalog holds the lift
	# each one needs on the donor (tools/characters/scan_meshy_soles.py).
	# A figure measured on its own triangles uses its own lift: the same motion
	# does not stand every body at the same height.
	var ground := 0.0
	if not raw_ground:
		var measured: Dictionary = figure_ground(asset_id).get("library", {})
		ground = float(measured[key]) / size if measured.has(key) else float(entry.get("ground_m", 0.0))
	# Where Meshy stands this figure's hips over its origin, against the donor's
	# (read from the same motion on both): a body rigged a few centimetres
	# further back keeps that place in every carried clip.
	var stand := {"hips": Vector3.ZERO, "feet": {}}
	if bridged.is_empty():
		stand = _stand_place(asset_id, own, frame, size)
	return {"entry": entry, "source": source, "frame": frame, "bridged": bridged, "turns": turns, "follows": follows, "prefix": prefix, "size": size, "ground": ground, "stand": stand}


## The carried clip from _carry_inputs alone: touches no node and changes no
## shared table, so it can run on a worker thread.
static func _carry_from(inputs: Dictionary) -> Animation:
	var entry: Dictionary = inputs.entry
	var source: Animation = inputs.source
	var frame: Dictionary = inputs.frame
	var bridged: Dictionary = inputs.bridged
	var turns: Dictionary = inputs.turns
	var follows: Dictionary = inputs.follows
	var prefix: String = inputs.prefix
	var size: float = inputs.size
	var ground: float = inputs.ground
	var stand: Dictionary = inputs.stand
	var source_tracks := _tracks(source)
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
			result.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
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
	var hips_stand: Vector3 = stand.hips
	var timing: Array = source_tracks.get("Pelvis", [-1, -1])
	var clock: int = int(timing[1]) if int(timing[1]) >= 0 else int(timing[0])
	if clock < 0:
		return null
	# The source is read at an even rate, not at the keys of one joint: the
	# importer thins every track by itself, and a curve through thinned keys
	# overshoots where a limb stops (measured: feet 18 cm through the floor
	# in "sit_lie_bed").
	var steps := maxi(1, ceili(source.length * SAMPLES_PER_SECOND))
	for step in steps + 1:
		var time := minf(source.length, float(step) / SAMPLES_PER_SECOND)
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
		var place := Vector3(donor_place.x * size + hips_stand.x, pelvis_rest.y + (donor_place.y - donor_pelvis_rest.y + ground) * size, donor_place.z * size + hips_stand.z)
		var parent_of_pelvis: int = int(frame.parents[pelvis])
		var pelvis_local := place
		if parent_of_pelvis >= 0:
			pelvis_local = (world[parent_of_pelvis] as Quaternion).inverse() * (place - _origin_of(frame, world, parent_of_pelvis))
		for leg: Array in LEGS:
			_set_leg(frame, world, pelvis, place, leg, donor_pose, size, ground, stand)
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
static func _set_leg(frame: Dictionary, world: Array, pelvis: int, pelvis_place: Vector3, leg: Array, donor_pose: Array, size: float, ground: float = 0.0, stand: Dictionary = {}) -> void:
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
	var aside_m: Vector3 = stand.get("hips", Vector3.ZERO)
	if (stand.get("feet", {}) as Dictionary).has(leg[2]):
		aside_m += (stand.feet[leg[2]] as Vector3).rotated(Vector3.UP, _heading((donor_pose[int(_donor.index.Pelvis)] as Transform3D).basis))
	var goal := Vector3(donor_ankle.x * size + aside_m.x, _rest_height(frame, str(leg[2])) + (donor_ankle.y - donor_rest_height + ground) * size, donor_ankle.z * size + aside_m.z)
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
