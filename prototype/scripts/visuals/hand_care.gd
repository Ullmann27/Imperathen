extends SkeletonModifier3D
## Keeps wrists and finger joints within what a hand can do, in every frame.
##
## A figure's own clips are tended when it is built
## (tools/characters/build_story_parent.py). The motion library, blends
## between clips and reached poses are not: there a wrist bent up to a right
## angle and finger joints folded back on themselves. The same limits apply
## here after the clip, so every pose a Meshy figure shows passes them. On a
## hand whose fingers are one piece of surface the four fingers follow the
## middle finger, as in the build.

## The hand's bend away from the forearm's line.
const WRIST_BEND := 80.0
## The hand's turn about the forearm's line against its rest. The two forearm
## joints take half of it each (forearm_twist.gd): just under 60 degrees
## between two neighbouring parts.
const WRIST_TURN := 118.0
## Bend of a finger's first, second and third joint against its rest.
const FINGER_BEND := {1: 95.0, 2: 110.0, 3: 80.0}
const THUMB_BEND := 70.0
const FINGERS := ["Index", "Middle", "Ring", "Pinky"]
const SIDES := {"L": "Left", "R": "Right"}
## Which hands of which figure move as a whole (measured at build time).
const HANDS_PATH := "res://assets/meshy/characters/hands.json"

static var _whole_hands := {}
static var _whole_hands_read := false

## Side words ("Left", "Right") whose four fingers follow the middle finger.
var together: Array = []
var _wrists: Array = []
var _limited: Array = []
var _following: Array = []
var _bound := false


## Hands of a figure that move as a whole; empty for separate fingers.
static func whole_hands(asset_id: String) -> Array:
	if not _whole_hands_read:
		_whole_hands_read = true
		if FileAccess.file_exists(HANDS_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HANDS_PATH))
			if parsed is Dictionary and (parsed as Dictionary).get("moved_as_a_whole") is Dictionary:
				_whole_hands = (parsed as Dictionary).moved_as_a_whole
	var found: Variant = _whole_hands.get(asset_id, [])
	return found if found is Array else []


## Adds the modifier to a skeleton with finger joints; null otherwise. It is
## placed first, so the forearm's turn follows the tended hand.
static func attach(skeleton: Skeleton3D, asset_id: String) -> SkeletonModifier3D:
	if skeleton == null or skeleton.find_bone("LeftHandMiddle1") < 0:
		return null
	var existing := skeleton.get_node_or_null("HandCare") as SkeletonModifier3D
	if existing != null:
		return existing
	var modifier: SkeletonModifier3D = load("res://scripts/visuals/hand_care.gd").new()
	modifier.name = "HandCare"
	modifier.set("together", whole_hands(asset_id))
	skeleton.add_child(modifier)
	skeleton.move_child(modifier, 0)
	return modifier


## Tends one skeleton's hands right now (for sampled poses and checks).
static func apply(skeleton: Skeleton3D, asset_id: String) -> void:
	var plan := _plan(skeleton, whole_hands(asset_id))
	_tend(skeleton, plan.wrists, plan.following, plan.limited)


static func _plan(skeleton: Skeleton3D, whole: Array) -> Dictionary:
	var wrists: Array = []
	var limited: Array = []
	var following: Array = []
	for side: String in SIDES:
		var hand := skeleton.find_bone("Hand_" + side)
		if hand >= 0:
			var rest := skeleton.get_bone_rest(hand)
			wrists.append([hand, rest.basis.get_rotation_quaternion(), rest.origin.normalized()])
		var word: String = SIDES[side]
		for joint: int in FINGER_BEND:
			var lead := skeleton.find_bone("%sHandMiddle%d" % [word, joint])
			for finger: String in FINGERS + ["Thumb"]:
				var bone := skeleton.find_bone("%sHand%s%d" % [word, finger, joint])
				if bone < 0:
					continue
				var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				if word in whole and finger not in ["Middle", "Thumb"] and lead >= 0:
					# The middle finger's turn, carried over in the space of the hand at rest.
					var lead_world := skeleton.get_bone_global_rest(lead).basis.get_rotation_quaternion()
					var own_world := skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
					following.append([bone, lead, rest, skeleton.get_bone_rest(lead).basis.get_rotation_quaternion(), own_world.inverse() * lead_world])
				limited.append([bone, rest, deg_to_rad(THUMB_BEND if finger == "Thumb" else float(FINGER_BEND[joint]))])
	return {"wrists": wrists, "limited": limited, "following": following}


static func _tend(skeleton: Skeleton3D, wrists: Array, following: Array, limited: Array) -> void:
	for entry: Array in wrists:
		var rest: Quaternion = entry[1]
		var line: Vector3 = entry[2]
		# What the pose adds to the rest, seen from the forearm: a turn about
		# the forearm's line (left alone) and a bend away from it.
		var added := (skeleton.get_bone_pose_rotation(entry[0]) * rest.inverse()).normalized()
		if added.w < 0.0:
			added = -added
		var along := Vector3(added.x, added.y, added.z).dot(line)
		var turn := Quaternion(along * line.x, along * line.y, along * line.z, added.w)
		turn = turn.normalized() if turn.length_squared() > 0.000001 else Quaternion.IDENTITY
		var bend := (added * turn.inverse()).normalized()
		if bend.w < 0.0:
			bend = -bend
		var angle := 2.0 * acos(clampf(bend.w, -1.0, 1.0))
		var turned := wrapf(2.0 * atan2(along, added.w), -PI, PI)
		if angle > deg_to_rad(WRIST_BEND) or absf(turned) > deg_to_rad(WRIST_TURN):
			if angle > deg_to_rad(WRIST_BEND):
				bend = Quaternion.IDENTITY.slerp(bend, deg_to_rad(WRIST_BEND) / angle)
			if absf(turned) > deg_to_rad(WRIST_TURN):
				turn = Quaternion(line, signf(turned) * deg_to_rad(WRIST_TURN))
			skeleton.set_bone_pose_rotation(entry[0], (bend * turn * rest).normalized())
	for entry: Array in following:
		var lead_added := (entry[3] as Quaternion).inverse() * skeleton.get_bone_pose_rotation(entry[1])
		var carry: Quaternion = entry[4]
		skeleton.set_bone_pose_rotation(entry[0], ((entry[2] as Quaternion) * carry * lead_added * carry.inverse()).normalized())
	for entry: Array in limited:
		var rest: Quaternion = entry[1]
		var added := (rest.inverse() * skeleton.get_bone_pose_rotation(entry[0])).normalized()
		if added.w < 0.0:
			added = -added
		var angle := 2.0 * acos(clampf(added.w, -1.0, 1.0))
		if angle > float(entry[2]):
			skeleton.set_bone_pose_rotation(entry[0], (rest * Quaternion.IDENTITY.slerp(added, float(entry[2]) / angle)).normalized())


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if not _bound:
		_bound = true
		var plan := _plan(skeleton, together)
		_wrists = plan.wrists
		_limited = plan.limited
		_following = plan.following
	_tend(skeleton, _wrists, _following, _limited)
