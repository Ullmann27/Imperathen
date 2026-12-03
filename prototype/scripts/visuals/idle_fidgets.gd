extends RefCounted
## What a body does while nobody asks anything of it: a finger at the nose, a
## rub at the neck, a scratch at the forearm or the knee, a look over the
## shoulder. Laid over the standing clip on the same skeleton and the same
## arms; nothing is moved, replaced or stretched. The first step ends it.

const ORDER := ["look_left", "nose", "arm", "look_right", "neck", "knee"]
const FIRST_WAIT := 3.5
const WAIT := Vector2(4.5, 8.0)
const RISE := 0.60
const FALL := 0.45
const CANCEL := 0.16
const HOLD := {"look_left": 1.5, "look_right": 1.7, "nose": 1.5, "arm": 1.9, "neck": 2.0, "knee": 1.7}
const MAX_LEAN := 16.0

var enabled := true
## World point the head should follow while a gesture runs; INF when none.
var gaze := Vector3.INF
var _random := RandomNumberGenerator.new()
var _kind := ""
var _index := 0
var _elapsed := 0.0
var _wait := FIRST_WAIT
var _weight := 0.0
var _releasing := false
var _saved := {}
var _rig: Skeleton3D


func seed_with(identity: String) -> void:
	_random.seed = identity.hash()
	_index = _random.randi() % ORDER.size()


func kind() -> String:
	return _kind


func weight() -> float:
	return _weight


## Hand that is busy with the gesture: "L", "R" or "".
func side() -> String:
	return "R" if _kind in ["nose", "arm", "knee"] else ("L" if _kind == "neck" else "")


## Puts back every joint the last frame's gesture turned.
func restore() -> void:
	if is_instance_valid(_rig):
		for bone: int in _saved:
			_rig.set_bone_pose_rotation(bone, _saved[bone])
	_saved.clear()


func reset() -> void:
	restore()
	_kind = ""
	_weight = 0.0
	_elapsed = 0.0
	_releasing = false
	_wait = FIRST_WAIT
	gaze = Vector3.INF


func advance(delta: float, free: bool) -> void:
	delta = clampf(delta, 0.0, 0.1)
	if not enabled or not free:
		# Asked to do something: let go at once, start waiting afresh.
		_releasing = true
		_wait = FIRST_WAIT
		_weight = move_toward(_weight, 0.0, delta / CANCEL)
		if _weight <= 0.0:
			_kind = ""
			gaze = Vector3.INF
		return
	if _kind.is_empty():
		_releasing = false
		_wait -= delta
		if _wait <= 0.0:
			_kind = ORDER[_index % ORDER.size()]
			_index += 1
			_elapsed = 0.0
		return
	if _releasing:
		_weight = move_toward(_weight, 0.0, delta / CANCEL)
	else:
		_elapsed += delta
		var hold: float = HOLD[_kind]
		var eased := smoothstep(0.0, RISE, _elapsed) * (1.0 - smoothstep(RISE + hold, RISE + hold + FALL, _elapsed))
		_weight = eased
		if _elapsed >= RISE + hold + FALL:
			_weight = 0.0
	if _weight <= 0.0 and (_releasing or _elapsed >= RISE):
		_kind = ""
		_releasing = false
		gaze = Vector3.INF
		_wait = _random.randf_range(WAIT.x, WAIT.y)


## Turns the arm (and for the knee, the waist) of this frame's pose. `motion`
## is the figure's CharacterMotion, already carrying the standing clip.
func apply(motion: RefCounted, head_forward: Vector3, eyes: Vector3) -> void:
	gaze = Vector3.INF
	if _kind.is_empty() or _weight <= 0.0 or not motion.available or not is_instance_valid(motion.skeleton):
		return
	_rig = motion.skeleton
	_rig.force_update_all_bone_transforms()
	var frame := _rig.global_transform
	var to_rig := frame.affine_inverse()
	var size := clampf(absf(_rig.get_bone_global_rest(motion._ids["Head"]).origin.y) / 1.27, 0.7, 1.4)
	var forward := (to_rig.basis * head_forward).normalized() if head_forward.length_squared() > 0.5 else Vector3.BACK
	var face := to_rig * eyes if eyes.is_finite() else _rig.get_bone_global_pose(motion._ids["Head"]).origin + Vector3(0, 0.115, 0.065) * size
	var rub := sin(maxf(0.0, _elapsed - RISE) * TAU * 2.4) * _weight
	match _kind:
		"look_left", "look_right":
			var turn := deg_to_rad(64.0 if _kind == "look_left" else -58.0)
			var away := Basis(Vector3.UP, turn) * Vector3.BACK
			gaze = frame * (face + (away * 4.0 + Vector3(0, -0.25, 0)) * 1.0)
		"nose":
			var tip := face + forward * 0.080 * size + Vector3.DOWN * 0.050 * size
			var wrist := tip + Vector3(-0.030, -0.110, 0.030) * size + Vector3(0, 0.010, 0) * rub
			_reach(motion, "R", wrist, Vector3(-0.7, -1.0, 0.25), Vector3(0, 0, 0.16) * size)
		"neck":
			var nape := _rig.get_bone_global_pose(motion._ids["Head"]).origin
			var wrist := nape + Vector3(0.085, 0.020, -0.085) * size + Vector3(0.012, 0, 0) * rub
			_reach(motion, "L", wrist, Vector3(1.0, 0.55, -0.1), Vector3(0.14, 0, 0.10) * size)
			gaze = frame * (face + Vector3(-0.6, -0.9, 3.0))
		"arm":
			# The left forearm comes up across the belly; the right hand scratches it.
			var chest := (_rig.get_bone_global_pose(motion._ids["Arm_L"]).origin + _rig.get_bone_global_pose(motion._ids["Arm_R"]).origin) * 0.5
			_reach(motion, "L", chest + Vector3(-0.02, -0.27, 0.20) * size, Vector3(1.0, -0.6, 0.1), Vector3(0, 0, 0.06) * size)
			_rig.force_update_all_bone_transforms()
			var spot := _rig.get_bone_global_pose(motion._ids["Forearm_L"]).origin.lerp(_rig.get_bone_global_pose(motion._ids["Hand_L"]).origin, 0.5)
			var wrist := spot + Vector3(-0.105, 0.035, 0.035) * size + Vector3(0.012, 0, 0) * rub
			_reach(motion, "R", wrist, Vector3(-1.0, -0.6, 0.1), Vector3(0, 0, 0.08) * size)
			gaze = frame * (spot + Vector3(0, 0, 0.05))
		"knee":
			# The knee comes up to the hand; the body only bows a little to meet it.
			motion.raise_foot("R", 0.30 * size * _weight)
			_rig.force_update_all_bone_transforms()
			var knee := _rig.get_bone_global_pose(motion._ids["Shin_R"]).origin
			var wrist := knee + Vector3(-0.02, 0.10, 0.07) * size + Vector3(0, 0.012, 0) * rub
			_lean(motion, "R", wrist)
			_reach(motion, "R", wrist, Vector3(-0.9, 0.2, -0.5), Vector3(0, 0, 0.06) * size)
			gaze = frame * (knee + Vector3(0, 0.03, 0.10))

func _keep(bone: int) -> void:
	if not _saved.has(bone):
		_saved[bone] = _rig.get_bone_pose_rotation(bone)


## Two-joint reach of the arm to a wrist point in the skeleton's own space.
## The hand keeps its clip pose on the forearm, so the fingers arrive first.
## The way there bulges by `arc`, so a rising hand passes in front of the body.
func _reach(motion: RefCounted, arm_side: String, wrist: Vector3, pole: Vector3, arc: Vector3) -> void:
	var arm: int = motion._ids["Arm_" + arm_side]
	var fore: int = motion._ids["Forearm_" + arm_side]
	var hand: int = motion._ids["Hand_" + arm_side]
	_keep(arm)
	_keep(fore)
	_rig.force_update_all_bone_transforms()
	var shoulder := _rig.get_bone_global_pose(arm).origin
	var from := _rig.get_bone_global_pose(hand).origin
	var goal := from.lerp(wrist, _weight) + arc * sin(_weight * PI)
	var upper: float = motion._rest[fore].origin.length()
	var lower: float = motion._rest[hand].origin.length()
	if upper + lower < 0.05:
		return
	var axis := goal - shoulder
	if axis.length() < 0.001:
		return
	var reachable := shoulder + axis.normalized() * clampf(axis.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var elbow: Vector3 = motion._joint(shoulder, reachable, upper, lower, pole)
	motion._aim_live_segment(arm, fore, elbow - shoulder)
	motion._aim_live_segment(fore, hand, reachable - _rig.get_bone_global_pose(fore).origin)


## Bends at the waist until the shoulder is within an arm's length of the
## wrist point. Legs, pelvis and the ground contact stay where they are.
func _lean(motion: RefCounted, arm_side: String, wrist: Vector3) -> void:
	var spine: int = motion._ids["Spine"]
	_keep(spine)
	var arm: float = motion._rest[motion._ids["Forearm_" + arm_side]].origin.length() + motion._rest[motion._ids["Hand_" + arm_side]].origin.length()
	var before := _rig.get_bone_pose_rotation(spine)
	var leaned := 0.0
	for pass_index in 4:
		_rig.force_update_all_bone_transforms()
		var shoulder := _rig.get_bone_global_pose(motion._ids["Arm_" + arm_side]).origin
		var lacking := shoulder.distance_to(wrist) - arm * 0.96
		var torso := shoulder.y - _rig.get_bone_global_pose(spine).origin.y
		if lacking <= 0.002 or torso < 0.05 or leaned >= MAX_LEAN:
			break
		var step := minf(rad_to_deg(asin(clampf(lacking / torso, 0.0, 1.0))), MAX_LEAN - leaned)
		if step <= 0.01:
			break
		motion.water_upper_body(step)
		leaned += step
	# The full bend was only measured; the gesture's weight decides how much shows.
	_rig.set_bone_pose_rotation(spine, before)
	_rig.force_update_all_bone_transforms()
	motion.water_upper_body(leaned * _weight)
