extends SceneTree
## Bridge for a figure that keeps its own skeleton: the fixed turn per joint
## that carries library clips (meshy_motion_library.gd) over to it.
##
## Read from the two rest poses alone. Trunk, head and feet stand upright in
## both rest poses and take the donor's turn as it is. Arms and legs hang at
## different angles in the two rest poses; their turn first brings the figure's
## limb onto the donor's, so a limb points where the donor's points. A hand is
## laid onto the donor's by the line to its fingers and the side of its thumb.
##
##   godot --headless --path prototype -s res://tests/meshy_motion_bridge_bake.gd -- \
##       --asset=hero_meshy_italia_civil --figure=res://assets/characters/hero_meshy_italia_civil_0.glb \
##       [--check=key,key] [--write]
##
## --check carries clips over and measures them against the donor at the
## figure's size: each wrist as seen from its shoulder, each standing ankle where the
## donor's stands. Arms keep the donor's directions, so a wrist differs by the
## figure's own share of upper arm to forearm. Without --write nothing is stored.
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
## The figure's joint -> the library joint whose turn it follows. A figure with
## one joint for the whole trunk follows the middle of the donor's back.
const FOLLOWS := {"Pelvis": "Pelvis", "Spine": "Chest", "Head": "Head",
	"Arm_L": "Arm_L", "Forearm_L": "Forearm_L", "Hand_L": "Hand_L", "Arm_R": "Arm_R", "Forearm_R": "Forearm_R", "Hand_R": "Hand_R",
	"Thigh_L": "Thigh_L", "Shin_L": "Shin_L", "Foot_L": "Foot_L", "Toe_L": "Toe_L",
	"Thigh_R": "Thigh_R", "Shin_R": "Shin_R", "Foot_R": "Foot_R", "Toe_R": "Toe_R"}
## Limb joint -> the joint its bone ends at (same names in both skeletons).
const LIMB_END := {"Arm_L": "Forearm_L", "Forearm_L": "Hand_L", "Arm_R": "Forearm_R", "Forearm_R": "Hand_R",
	"Thigh_L": "Shin_L", "Shin_L": "Foot_L", "Thigh_R": "Shin_R", "Shin_R": "Foot_R"}
## Hand -> [fingers, thumb] in the figure and in the donor.
const HAND_MARKS := {"Hand_L": [["FingerCurl_L", "Thumb_L"], ["LeftHandMiddle1", "LeftHandThumb1"]],
	"Hand_R": [["FingerCurl_R", "Thumb_R"], ["RightHandMiddle1", "RightHandThumb1"]]}
## Hand shapes read from the figure's own clips: [clip, seconds].
const HAND_SHAPES := {"relaxed": ["idle", 0.0], "fist": ["jab_right", 0.3], "grip": ["attack", 0.3]}
const HAND_JOINTS := ["Palm_L", "FingerCurl_L", "Thumb_L", "Palm_R", "FingerCurl_R", "Thumb_R"]
const REACH := [["Arm_L", "Hand_L"], ["Arm_R", "Hand_R"]]
const ANKLES := ["Foot_L", "Foot_R"]
## Most a wrist may stand away from the donor's, seen from the shoulder, and an
## ankle from the place of the donor's ankle.
const WRIST_LIMIT_M := 0.08
const ANKLE_LIMIT_M := 0.03
## An ankle this little above its standing height carries weight.
const STANDING_M := 0.1

var options := {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--"):
			options[arg.trim_prefix("--").get_slice("=", 0)] = arg.get_slice("=", 1) if "=" in arg else "1"
	_run.call_deferred()


func _place(frame: Dictionary, pose: Array, joint: String) -> Vector3:
	return (pose[int(frame.index[joint])] as Transform3D).origin


func _turn(frame: Dictionary, pose: Array, joint: String) -> Quaternion:
	return (pose[int(frame.index[joint])] as Transform3D).basis.get_rotation_quaternion()


## Orientation of a hand from the line to its fingers and the side of its thumb.
func _hand(frame: Dictionary, pose: Array, hand: String, marks: Array) -> Basis:
	var along := (_place(frame, pose, marks[0]) - _place(frame, pose, hand)).normalized()
	var thumb := _place(frame, pose, marks[1]) - _place(frame, pose, hand)
	var aside := (thumb - along * thumb.dot(along)).normalized()
	return Basis(aside, along, aside.cross(along))


func _length(frame: Dictionary, rest: Array, pair: Array) -> float:
	var middle: String = LIMB_END[pair[0]]
	return (_place(frame, rest, middle) - _place(frame, rest, pair[0])).length() + (_place(frame, rest, pair[1]) - _place(frame, rest, middle)).length()


func _stored(turn: Quaternion) -> Array:
	return [snappedf(turn.x, 0.000001), snappedf(turn.y, 0.000001), snappedf(turn.z, 0.000001), snappedf(turn.w, 0.000001)]


func _run() -> void:
	var asset := str(options.get("asset", ""))
	var figure_path := str(options.get("figure", ""))
	if asset.is_empty() or not ResourceLoader.exists(figure_path, "PackedScene") or Library.catalog().is_empty():
		print("MESHY_MOTION_BRIDGE_FAIL the figure (private) or the motion catalog is missing")
		quit(1)
		return
	var figure: Node3D = (load(figure_path) as PackedScene).instantiate()
	root.add_child(figure)
	var skeleton: Skeleton3D = figure.find_children("*", "Skeleton3D", true, false)[0]
	var animator: AnimationPlayer = figure.find_children("*", "AnimationPlayer", true, false)[0]
	var frame: Dictionary = Library._frame(skeleton)
	var first := str(Library.catalog().keys()[0])
	Library._pack(str(Library.catalog()[first].pack))
	var donor: Dictionary = Library._donor
	var donor_rest: Array = Library._pose(donor, Animation.new(), {}, 0.0)
	var own_rest: Array = Library._pose(frame, Animation.new(), {}, 0.0)
	var turns := {}
	var follows := {}
	for joint: String in FOLLOWS:
		var from: String = FOLLOWS[joint]
		if not (frame.index.has(joint) and donor.index.has(from)):
			continue
		var onto := Quaternion.IDENTITY
		if LIMB_END.has(joint):
			var own_line := (_place(frame, own_rest, LIMB_END[joint]) - _place(frame, own_rest, joint)).normalized()
			var donor_line := (_place(donor, donor_rest, LIMB_END[from]) - _place(donor, donor_rest, from)).normalized()
			if not own_line.is_equal_approx(donor_line):
				onto = Quaternion(own_line, donor_line)
		elif HAND_MARKS.has(joint):
			var marks: Array = HAND_MARKS[joint]
			if frame.index.has(marks[0][0]) and frame.index.has(marks[0][1]) and donor.index.has(marks[1][0]) and donor.index.has(marks[1][1]):
				onto = (_hand(donor, donor_rest, from, marks[1]) * _hand(frame, own_rest, joint, marks[0]).inverse()).get_rotation_quaternion()
		turns[joint] = _stored((_turn(donor, donor_rest, from).inverse() * onto * _turn(frame, own_rest, joint)).normalized())
		follows[joint] = from
	var shapes := {}
	for shape: String in HAND_SHAPES:
		var own_clip := str(HAND_SHAPES[shape][0])
		if not animator.has_animation(own_clip):
			continue
		var animation := animator.get_animation(own_clip)
		var tracks: Dictionary = Library._tracks(animation)
		var values := {}
		for joint: String in HAND_JOINTS:
			if tracks.has(joint) and int(tracks[joint][0]) >= 0:
				values[joint] = _stored(animation.rotation_track_interpolate(int(tracks[joint][0]), float(HAND_SHAPES[shape][1])))
		shapes[shape] = values
	var bridge := {"follows": follows, "turns": turns, "hand_shapes": shapes,
		"note": "From the rest poses of the donor and of this figure's own skeleton (tests/meshy_motion_bridge_bake.gd)."}
	print("MESHY_MOTION_BRIDGE %s joints=%d hand_shapes=%s" % [asset, turns.size(), str(shapes.keys())])
	Library.set_bridge(asset, bridge)
	var failures := 0
	for library_key: String in str(options.get("check", "")).split(",", false):
		if not Library.ensure(animator, skeleton, asset, library_key):
			print("MESHY_MOTION_BRIDGE_CHECK_FAIL %s cannot be carried over" % library_key)
			failures += 1
			continue
		var carried := animator.get_animation(library_key)
		var carried_tracks: Dictionary = Library._tracks(carried)
		var source: Animation = Library._pack(str(Library.catalog()[library_key].pack)).get(library_key)
		var source_tracks: Dictionary = Library._tracks(source)
		var worst := {"Head_deg": 0.0, "Foot_L": 0.0, "Foot_R": 0.0}
		var size := _length(frame, own_rest, ["Thigh_L", "Foot_L"]) / _length(donor, donor_rest, ["Thigh_L", "Foot_L"])
		# At the stored moments of the clip; between them both sides are only drawn through.
		var clock: int = int(source_tracks.Pelvis[1])
		for step in source.track_get_key_count(clock):
			var at := source.track_get_key_time(clock, step)
			var own: Array = Library._pose(frame, carried, carried_tracks, at)
			var theirs: Array = Library._pose(donor, source, source_tracks, at)
			for ankle: String in ANKLES:
				var goal := _place(donor, theirs, ankle) * size
				goal.y = _place(frame, own_rest, ankle).y + (_place(donor, theirs, ankle).y - _place(donor, donor_rest, ankle).y) * size
				# A foot in the air may lie beyond the reach of a shorter leg; a standing foot may not.
				if goal.y - _place(frame, own_rest, ankle).y < STANDING_M:
					worst[ankle] = maxf(float(worst.get(ankle, 0.0)), goal.distance_to(_place(frame, own, ankle)))
			for pair: Array in REACH:
				# The hand from its shoulder, as a share of the arm's own length.
				var own_length := _length(frame, own_rest, pair)
				var own_reach := (_place(frame, own, pair[1]) - _place(frame, own, pair[0])) / own_length
				var donor_reach := (_place(donor, theirs, pair[1]) - _place(donor, theirs, pair[0])) / _length(donor, donor_rest, pair)
				worst[pair[1]] = maxf(float(worst.get(pair[1], 0.0)), own_reach.distance_to(donor_reach) * own_length)
			var own_head := _turn(frame, own, "Head") * _turn(frame, own_rest, "Head").inverse()
			var donor_head := _turn(donor, theirs, "Head") * _turn(donor, donor_rest, "Head").inverse()
			worst.Head_deg = maxf(float(worst.Head_deg), rad_to_deg(own_head.angle_to(donor_head)))
		var wrist := maxf(float(worst.Hand_L), float(worst.Hand_R))
		var ankle_apart := maxf(float(worst.Foot_L), float(worst.Foot_R))
		print("MESHY_MOTION_BRIDGE_CHECK %s wrists=%.0f/%.0f mm ankles=%.0f/%.0f mm head=%.1f deg" % [library_key, float(worst.Hand_L) * 1000.0,
			float(worst.Hand_R) * 1000.0, float(worst.Foot_L) * 1000.0, float(worst.Foot_R) * 1000.0, float(worst.Head_deg)])
		if wrist > WRIST_LIMIT_M or ankle_apart > ANKLE_LIMIT_M or float(worst.Head_deg) > 0.5:
			failures += 1
	if options.has("write") and failures == 0:
		var all := {}
		if FileAccess.file_exists(Library.BRIDGE_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(Library.BRIDGE_PATH))
			if parsed is Dictionary:
				all = parsed
		if not all.has("schema"):
			all = {"schema": "imperathen.meshy-motion-bridges/v1", "figures": {}}
		all.figures[asset] = bridge
		var file := FileAccess.open(Library.BRIDGE_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(all, " ", true) + "\n")
		file.close()
		print("MESHY_MOTION_BRIDGE_WRITTEN " + Library.BRIDGE_PATH)
	print("MESHY_MOTION_BRIDGE_PASS" if failures == 0 else "MESHY_MOTION_BRIDGE_FAIL")
	quit(1 if failures > 0 else 0)

