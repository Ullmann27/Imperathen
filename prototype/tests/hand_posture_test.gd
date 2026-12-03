extends SceneTree
## Hands that fit the posture, read from the joints of every cast figure in
## each of its own clips: how far the wrist bends, how far the hand turns about
## the forearm's line and how much of that turn falls on one joint, and which
## fingers have joints of their own at all.
##
## Meshy gives a finger joints of its own only where it finds the finger in
## the surface; a finger without them follows its neighbour (measured on the
## skin weights, 03.12.2026). A hand needs the thumb and two more jointed
## fingers to close on a handle and to relax beside the thigh; with fewer it
## is a paddle and the figure fails. Fingers that only follow are listed, not
## failed. The nearest tier must keep the hand surface as Meshy delivered it:
## reduced like the rest of the body, the fingers melt into one lump.
##
## Meshy turns the hand about the forearm's line at the wrist alone, up to 120
## degrees in its own clips; turned in one joint the skin of the wrist is
## wrung. A forearm turns along its length: the figures carry two more joints
## on the forearm (build_story_parent.py) which the game turns with the hand
## (scripts/visuals/forearm_twist.gd, applied here as in the game). Measured
## is the largest turn that falls between two neighbouring parts from elbow
## to hand; a figure without those joints carries it all at the wrist and
## fails. The wrist's bend follows what a human wrist can do. A hanging arm
## whose palm is turned to the front or outward is a pose a person can take;
## it is listed, not failed.
##
## Needs the private figures. A missing figure is a failure, not a pass.
## Headless joint measurement: it does not replace the close-up pictures of
## each hand in the real renderer, and it is no device evidence.
const Registry = preload("res://scripts/visuals/meshy_character_registry.gd")
const ForearmTwist = preload("res://scripts/visuals/forearm_twist.gd")
const Person = preload("res://scripts/visuals/village_person.gd")
const HandCare = preload("res://scripts/visuals/hand_care.gd")
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const WRIST_BEND_LIMIT := 85.0
## Largest turn about the forearm's line between two neighbouring parts.
const TURN_STEP_LIMIT := 60.0
## Hand against the elbow: pronation and supination together, from Meshy's
## rest with the palms to the floor.
const HAND_TURN_LIMIT := 150.0
const FINGER_BEND_LIMIT := 120.0
const STEP := 0.1
## Triangles of one hand in the nearest tier (the delivered hands have 1800 to 2700).
const HAND_TRIANGLES := 1500

var checks := 0
var failures: Array[String] = []
var rows: Array = []
var output := ""
var only: Array = []
## "spread": every library clip on one figure of the cast in turn; "all": every
## clip on every figure; "none".
var library_mode := "spread"
var _cast_size := 1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg.begins_with("--only="):
			only = Array(arg.trim_prefix("--only=").split(","))
		elif arg.begins_with("--library="):
			library_mode = arg.trim_prefix("--library=")
	_run.call_deferred()


func _run() -> void:
	# Everyone the game shows as a named person, whatever the source of the figure.
	var cast: Array = [Registry.YOUTH_FRIEND]
	for asset: String in Registry.OWNER_STORY.values():
		if asset not in cast:
			cast.append(asset)
	cast.sort()
	_cast_size = cast.size()
	for index in cast.size():
		if only.is_empty() or cast[index] in only:
			_figure(cast[index], index)
	if only.is_empty():
		await _in_game()
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema": "imperathen.hand-posture/v2", "rows": rows, "failures": failures}, "\t"))
	for failure in failures:
		print("FAIL: " + failure)
	for row: Dictionary in rows:
		for note: String in row.notes:
			print("NOTE: %s %s" % [row.asset, note])
	print("HAND_POSTURE_TEST checks=%d failures=%d figures=%d" % [checks, failures.size(), rows.size()])
	quit(1 if not failures.is_empty() else 0)


## The figure as the game shows it: the forearm joints follow the hand by
## themselves while a clip plays, nobody has to ask for it.
func _in_game() -> void:
	var person := Person.new()
	root.add_child(person)
	if not person.configure_named_adult("julia", 34) or not is_instance_valid(person.body):
		_check(false, "The game shows Julia as her own figure")
		person.queue_free()
		return
	var skeleton := person.body.find_child("Skeleton3D", true, false) as Skeleton3D
	_check(skeleton.get_node_or_null("ForearmTwist") != null, "The game's figure carries the forearm turn")
	var player := person.body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var twist := skeleton.get_node_or_null("ForearmTwist") as SkeletonModifier3D
	# The skeleton hands back the clip's pose after each frame; what the
	# forearm joints were turned to is read at the moment the turn is applied.
	var seen := 0.0
	var step := 0.0
	var applied := {"frames": 0, "hand": 0.0, "left": 0.0}
	if twist != null:
		twist.modification_processed.connect(func() -> void:
			applied.frames = int(applied.frames) + 1
			for side: String in ["L", "R"]:
				var joint := skeleton.find_bone("ForearmTwist2_" + side)
				if joint < 0:
					continue
				var hand := absf(ForearmTwist.hand_turn(skeleton, side))
				var line := skeleton.get_bone_rest(skeleton.find_bone("Hand_" + side)).origin.normalized()
				var pose := skeleton.get_bone_pose_rotation(joint)
				var taken := absf(wrapf(2.0 * atan2(Vector3(pose.x, pose.y, pose.z).dot(line), pose.w), -PI, PI))
				if hand > float(applied.hand):
					applied.hand = hand
					applied.left = absf(hand - taken))
	if player.has_animation("talk"):
		player.play("talk")
		for frame in 12:
			player.seek(0.8 + frame * 0.1, true)
			await process_frame
			await process_frame
	seen = float(applied.hand)
	step = float(applied.left)
	_check(int(applied.frames) > 0, "The forearm turn runs in the game's frames (%d)" % int(applied.frames))
	_check(seen > deg_to_rad(60.0) and step < deg_to_rad(5.0), "While Julia talks in the game her hand turns %.0f degrees and the forearm goes with it (%.0f left at the wrist)" % [rad_to_deg(seen), rad_to_deg(step)])
	person.queue_free()


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures.append(text)


func _figure(asset: String, turn: int = 0) -> void:
	var path: String = Registry.PATH % [asset, 0]
	if not ResourceLoader.exists(path, "PackedScene"):
		_check(false, asset + ": figure is not installed")
		return
	var scene: Node3D = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)
	var row := {"asset": asset, "fingers": {}, "triangles": {}, "notes": [], "clips": {}}
	for side: String in ["L", "R"]:
		var hand := skeleton.find_bone("Hand_" + side)
		var found := {}
		for finger: String in FINGERS:
			found[finger] = _chain(skeleton, hand, finger).size()
		row.fingers[side] = found
		var jointed := FINGERS.filter(func(finger: String) -> bool: return int(found[finger]) >= 3)
		_check("Thumb" in jointed and jointed.size() >= 3, "%s: hand %s is a paddle, finger joints: %s" % [asset, side, ", ".join(jointed) if not jointed.is_empty() else "none"])
		if jointed.size() < FINGERS.size():
			(row.notes as Array).append("hand %s: %s follow a neighbouring finger" % [side, ", ".join(FINGERS.filter(func(finger: String) -> bool: return finger not in jointed))])
		var triangles := _hand_triangles(scene, skeleton, side)
		row.triangles[side] = triangles
		_check(triangles >= HAND_TRIANGLES, "%s: hand %s has %d triangles in the nearest tier, the fingers are reduced away" % [asset, side, triangles])
	var turned_palms: Array[String] = []
	for clip: String in player.get_animation_list():
		if clip == "RESET":
			continue
		var length := player.get_animation(clip).length
		var worst := {"bend": 0.0, "turn": 0.0, "turn_step": 0.0, "finger": 0.0, "palm_out": 0.0}
		var worst_joint := ""
		player.play(clip)
		var time := 0.0
		while time <= length:
			player.seek(time, true)
			ForearmTwist.apply(skeleton)
			for side: String in ["L", "R"]:
				var measured := _hand(skeleton, side)
				if float(measured.finger) > float(worst.finger):
					worst_joint = str(measured.finger_joint)
				for key: String in worst:
					worst[key] = maxf(float(worst[key]), float(measured[key]))
			time += STEP
		row.clips[clip] = worst
		_check(float(worst.bend) <= WRIST_BEND_LIMIT, "%s %s: wrist bends %.0f degrees" % [asset, clip, worst.bend])
		_check(float(worst.turn_step) <= TURN_STEP_LIMIT, "%s %s: %.0f degrees of the hand's turn fall on one joint" % [asset, clip, worst.turn_step])
		_check(float(worst.turn) <= HAND_TURN_LIMIT, "%s %s: hand turned %.0f degrees against the elbow" % [asset, clip, worst.turn])
		_check(float(worst.finger) <= FINGER_BEND_LIMIT, "%s %s: finger joint %s bends %.0f degrees" % [asset, clip, worst_joint, worst.finger])
		if float(worst.palm_out) > 0.0:
			turned_palms.append(clip)
	if not turned_palms.is_empty():
		(row.notes as Array).append("a hanging arm's palm is turned to the front or outward in: " + ", ".join(turned_palms))
	if library_mode != "none" and Library.can_carry(player, asset):
		row.library = _library(asset, turn, skeleton, player)
	rows.append(row)
	scene.free()


## The motion library on this figure, as the game shows it: carried over to
## the figure, then tended by HandCare and ForearmTwist. Also counts what the
## clips would do to the hand untended.
func _library(asset: String, turn: int, skeleton: Skeleton3D, player: AnimationPlayer) -> Dictionary:
	var keys: Array = Library.catalog().keys()
	keys.sort()
	var worst := {"bend": 0.0, "turn": 0.0, "turn_step": 0.0, "finger": 0.0}
	var where := {"bend": "", "turn": "", "turn_step": "", "finger": ""}
	var raw_worst := {"bend": 0.0, "finger": 0.0}
	var raw_over := {"bend": 0, "finger": 0}
	var sampled := 0
	var not_carried: Array[String] = []
	for index in keys.size():
		if library_mode == "spread" and index % _cast_size != turn % _cast_size:
			continue
		var key: String = keys[index]
		if not Library.ensure(player, skeleton, asset, key):
			not_carried.append(key)
			continue
		sampled += 1
		var length := player.get_animation(key).length
		var clip_raw := {"bend": 0.0, "finger": 0.0}
		player.play(key)
		var time := 0.0
		while time <= length:
			player.seek(time, true)
			for side: String in ["L", "R"]:
				var raw := _hand(skeleton, side)
				for name: String in clip_raw:
					clip_raw[name] = maxf(float(clip_raw[name]), float(raw[name]))
			HandCare.apply(skeleton, asset)
			ForearmTwist.apply(skeleton)
			for side: String in ["L", "R"]:
				var measured := _hand(skeleton, side)
				for name: String in worst:
					if float(measured[name]) > float(worst[name]):
						worst[name] = float(measured[name])
						where[name] = key if name != "finger" else "%s (%s)" % [key, str(measured.finger_joint)]
			time += STEP
		for name: String in clip_raw:
			raw_worst[name] = maxf(float(raw_worst[name]), float(clip_raw[name]))
		if float(clip_raw.bend) > WRIST_BEND_LIMIT:
			raw_over.bend = int(raw_over.bend) + 1
		if float(clip_raw.finger) > FINGER_BEND_LIMIT:
			raw_over.finger = int(raw_over.finger) + 1
	_check(sampled > 0 and not_carried.is_empty(), "%s: %d library clips could not be carried over (%s)" % [asset, not_carried.size(), ", ".join(not_carried.slice(0, 4))])
	_check(float(worst.bend) <= WRIST_BEND_LIMIT, "%s library: wrist bends %.0f degrees in %s" % [asset, worst.bend, where.bend])
	_check(float(worst.turn_step) <= TURN_STEP_LIMIT, "%s library: %.0f degrees of the hand's turn fall on one joint in %s" % [asset, worst.turn_step, where.turn_step])
	_check(float(worst.finger) <= FINGER_BEND_LIMIT, "%s library: finger joint bends %.0f degrees in %s" % [asset, worst.finger, where.finger])
	return {"clips": sampled, "worst": worst, "where": where, "untended_worst": raw_worst, "untended_clips_over_limit": raw_over}


## Triangles of the skinned surface whose three corners mostly follow the hand
## of one side or its fingers.
func _hand_triangles(scene: Node, skeleton: Skeleton3D, side: String) -> int:
	var hand := skeleton.find_bone("Hand_" + side)
	var family := {hand: true}
	var stack := Array(skeleton.get_bone_children(hand))
	while not stack.is_empty():
		var bone: int = stack.pop_back()
		family[bone] = true
		stack.append_array(Array(skeleton.get_bone_children(bone)))
	var count := 0
	for instance: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if instance.skin == null:
			continue
		var bound := {}
		for index in instance.skin.get_bind_count():
			var name := instance.skin.get_bind_name(index)
			var bone := skeleton.find_bone(name) if not name.is_empty() else instance.skin.get_bind_bone(index)
			if family.has(bone):
				bound[index] = true
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var per := bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var of_hand := PackedByteArray()
			of_hand.resize(bones.size() / per)
			for vertex in of_hand.size():
				var share := 0.0
				for slot in per:
					if bound.has(bones[vertex * per + slot]):
						share += weights[vertex * per + slot]
				of_hand[vertex] = 1 if share > 0.5 else 0
			for corner in range(0, indices.size(), 3):
				if of_hand[indices[corner]] + of_hand[indices[corner + 1]] + of_hand[indices[corner + 2]] == 3:
					count += 1
	return count


func _chain(skeleton: Skeleton3D, hand: int, finger: String) -> Array:
	var result := []
	if hand < 0:
		return result
	var stack := Array(skeleton.get_bone_children(hand))
	while not stack.is_empty():
		var bone: int = stack.pop_back()
		var name := skeleton.get_bone_name(bone)
		if name.contains("Hand" + finger) and not name.ends_with("4") and not name.ends_with("_End"):
			result.append(bone)
		stack.append_array(Array(skeleton.get_bone_children(bone)))
	return result


func _hand(skeleton: Skeleton3D, side: String) -> Dictionary:
	var result := {"bend": 0.0, "turn": 0.0, "turn_step": 0.0, "finger": 0.0, "palm_out": 0.0, "finger_joint": ""}
	var forearm := skeleton.find_bone("Forearm_" + side)
	var hand := skeleton.find_bone("Hand_" + side)
	if forearm < 0 or hand < 0:
		return result
	# Computed from the joints' own poses: the skeleton's stored global poses
	# are not refreshed between two seeks of one frame (the first version of
	# this test read them and reported the same wrist for every clip).
	var forearm_pose := _posed(skeleton, forearm)
	var hand_pose := _posed(skeleton, hand)
	var along := (hand_pose.origin - forearm_pose.origin).normalized()
	# What the pose adds to the hand's rest, seen from the forearm: split into
	# the turn about the forearm's line and the bend away from it.
	var rest := skeleton.get_bone_rest(hand)
	var line := rest.origin.normalized()
	var added := (skeleton.get_bone_pose_rotation(hand) * rest.basis.get_rotation_quaternion().inverse()).normalized()
	var about := Vector3(added.x, added.y, added.z).dot(line)
	var turn := Quaternion(line.x * about, line.y * about, line.z * about, added.w)
	var total := 0.0
	if turn.length_squared() > 0.000001:
		turn = turn.normalized()
		total = wrapf(2.0 * atan2(about, added.w), -PI, PI)
		var swing := added * turn.inverse()
		result.bend = rad_to_deg(2.0 * acos(clampf(absf(swing.w), 0.0, 1.0)))
	else:
		total = PI
	result.turn = rad_to_deg(absf(total))
	# From elbow to hand: forearm (no turn), the forearm's turn joints, the hand.
	var before := 0.0
	for joint: String in ["ForearmTwist1", "ForearmTwist2"]:
		var bone := skeleton.find_bone("%s_%s" % [joint, side])
		if bone < 0:
			continue
		var pose := skeleton.get_bone_pose_rotation(bone)
		var taken := wrapf(2.0 * atan2(Vector3(pose.x, pose.y, pose.z).dot(line), pose.w), -PI, PI)
		result.turn_step = maxf(float(result.turn_step), rad_to_deg(absf(taken - before)))
		before = taken
	result.turn_step = maxf(float(result.turn_step), rad_to_deg(absf(total - before)))
	for finger: String in FINGERS:
		for bone: int in _chain(skeleton, hand, finger):
			var local := skeleton.get_bone_rest(bone).basis.orthonormalized().inverse() * skeleton.get_bone_pose(bone).basis.orthonormalized()
			var bent := rad_to_deg(2.0 * acos(clampf(absf(local.get_rotation_quaternion().w), 0.0, 1.0)))
			if bent > float(result.finger):
				result.finger = bent
				result.finger_joint = skeleton.get_bone_name(bone)
	# A hanging arm: the palm belongs to the thigh or a little to the back.
	var middle := _chain(skeleton, hand, "Middle")
	var pinky := _chain(skeleton, hand, "Pinky")
	if along.dot(Vector3.DOWN) > 0.8 and not middle.is_empty() and not pinky.is_empty():
		var normal := _palm(skeleton, hand, middle, pinky, false)
		# In the rest pose the arms are spread and the palms face the floor.
		var rest_normal := _palm(skeleton, hand, middle, pinky, true)
		if rest_normal.dot(Vector3.DOWN) < 0.0:
			normal = -normal
		var pelvis := _posed(skeleton, skeleton.find_bone("Pelvis")).origin
		var inward := Vector3(pelvis.x - hand_pose.origin.x, 0.0, 0.0).normalized()
		if normal.dot(inward) < -0.35 or normal.dot(Vector3.BACK) > 0.75:
			result.palm_out = 1.0
	return result


func _palm(skeleton: Skeleton3D, hand: int, middle: Array, pinky: Array, rest: bool) -> Vector3:
	var first: int = _nearest(skeleton, hand, middle)
	var second: int = _nearest(skeleton, hand, pinky)
	var origin := skeleton.get_bone_global_rest(hand).origin if rest else _posed(skeleton, hand).origin
	var a := (skeleton.get_bone_global_rest(first).origin if rest else _posed(skeleton, first).origin) - origin
	var b := (skeleton.get_bone_global_rest(second).origin if rest else _posed(skeleton, second).origin) - origin
	return a.cross(b).normalized()


## Where a joint stands in the skeleton right now, from the joints' own poses.
func _posed(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(bone)
	var parent := skeleton.get_bone_parent(bone)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose


func _nearest(skeleton: Skeleton3D, hand: int, chain: Array) -> int:
	for bone: int in chain:
		if skeleton.get_bone_parent(bone) == hand:
			return bone
	return chain[0]
