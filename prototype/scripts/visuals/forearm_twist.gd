extends SkeletonModifier3D
## Turns the forearm along its length with the hand.
##
## Meshy's skeleton turns the hand about the forearm's line at the wrist
## alone, which wrings the skin in one ring. The figures are built with two
## more joints on that line (tools/characters/build_story_parent.py); here
## they take half and all of the hand's turn in every frame, after the clip
## is applied. That covers a figure's own clips, the motion library and blends
## alike. A figure without those joints is left as it is.

const SHARES := {"ForearmTwist1": 0.5, "ForearmTwist2": 1.0}
const SIDES := ["L", "R"]

var _joints: Array = []


## Adds the modifier to a skeleton that has the joints; null otherwise.
static func attach(skeleton: Skeleton3D) -> SkeletonModifier3D:
	if skeleton == null or skeleton.find_bone("ForearmTwist2_L") < 0:
		return null
	var existing := skeleton.get_node_or_null("ForearmTwist") as SkeletonModifier3D
	if existing != null:
		return existing
	var modifier: SkeletonModifier3D = load("res://scripts/visuals/forearm_twist.gd").new()
	modifier.name = "ForearmTwist"
	skeleton.add_child(modifier)
	return modifier


## The hand's turn about the forearm's line against its rest, in radians.
static func hand_turn(skeleton: Skeleton3D, side: String) -> float:
	var hand := skeleton.find_bone("Hand_" + side)
	if hand < 0:
		return 0.0
	return _turn(skeleton, hand)


static func _turn(skeleton: Skeleton3D, hand: int) -> float:
	var rest := skeleton.get_bone_rest(hand)
	var line := rest.origin.normalized()
	# What the pose adds to the rest, seen from the forearm.
	var added := (skeleton.get_bone_pose_rotation(hand) * rest.basis.get_rotation_quaternion().inverse()).normalized()
	return wrapf(2.0 * atan2(Vector3(added.x, added.y, added.z).dot(line), added.w), -PI, PI)


## Sets the forearm joints of one skeleton from its hands' poses right now.
static func apply(skeleton: Skeleton3D) -> void:
	for side: String in SIDES:
		var hand := skeleton.find_bone("Hand_" + side)
		if hand < 0:
			continue
		var line := skeleton.get_bone_rest(hand).origin.normalized()
		var turn := _turn(skeleton, hand)
		for joint: String in SHARES:
			var bone := skeleton.find_bone("%s_%s" % [joint, side])
			if bone >= 0:
				skeleton.set_bone_pose_rotation(bone, Quaternion(line, turn * float(SHARES[joint])))


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if _joints.is_empty():
		for side: String in SIDES:
			var hand := skeleton.find_bone("Hand_" + side)
			for joint: String in SHARES:
				var bone := skeleton.find_bone("%s_%s" % [joint, side])
				if hand >= 0 and bone >= 0:
					_joints.append([hand, bone, float(SHARES[joint]), skeleton.get_bone_rest(hand).origin.normalized()])
	for entry: Array in _joints:
		skeleton.set_bone_pose_rotation(entry[1], Quaternion(entry[3], _turn(skeleton, entry[0]) * float(entry[2])))
