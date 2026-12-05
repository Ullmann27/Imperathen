extends RefCounted
## Shared by the family and market pitchers. Both actors must reach the
## original ceramic before the childhood transaction changes its owner.
signal grip_confirmed

const GRIP := Vector3(0.168, 0.280, 0.0)
const SUPPORT := Vector3(-0.149, 0.173, 0.0)
const PALM := Vector3(0, 0, 0.035)
const CONTACT_M := 0.025
var wait_for_facing := false
var phase := ""
var elapsed := 0.0
var clock := 0.0
var offer_start := Transform3D.IDENTITY
var received_start := Transform3D.IDENTITY
var contact := Vector2(INF, INF)
var sender: Node3D
var receiver: Node3D


func bind(giver: Node3D, taker: Node3D) -> void:
	sender = giver
	receiver = taker


func start() -> bool:
	if not phase.is_empty() or not _available(sender) or not _available(receiver):
		return false
	phase = "approach"
	clock = 0.0
	elapsed = 0.0
	contact = Vector2(INF, INF)
	return true


func receiver_available() -> bool:
	return _available(receiver)


func active() -> bool:
	return phase in ["approach", "offer", "contact", "received"]


func approach() -> Dictionary:
	if not active() or not is_instance_valid(receiver):
		return {}
	var gap: Vector3 = receiver.global_position - sender.global_position
	gap.y = 0.0
	var forward := gap.normalized()
	var step := maxf(0.0, gap.length() - 0.80) if phase == "approach" else 0.0
	return {"direction": forward if step > 0.015 else Vector3.ZERO, "facing": forward, "speed": minf(1.05, step * 4.0)}


func sample(delta: float, jug: Node3D) -> String:
	if phase.is_empty():
		return ""
	if not _available(receiver) or (phase not in ["received", "hold"] and not _available(sender)):
		return "cancel"
	elapsed += delta
	if phase in ["approach", "offer"] and elapsed > 7.0:
		return "cancel"
	if phase == "approach":
		var gap := sender.global_position - receiver.global_position
		var owner := receiver.get_parent() as CharacterBody3D
		if owner != null and Vector2(gap.x, gap.z).length() > 0.02:
			owner.rotation.y = rotate_toward(owner.rotation.y, atan2(-gap.x, -gap.z), 3.2 * delta)
		if wait_for_facing and owner != null:
			var toward := gap.slide(Vector3.UP).normalized()
			if (-owner.global_basis.z).dot(toward) < 0.97 or (-sender.global_basis.z).dot(-toward) < 0.97:
				return ""
		if Vector2(gap.x, gap.z).length() > 0.85 or sender.get("speed") > 0.14:
			return ""
		offer_start = jug.global_transform
		phase = "offer"
		clock = 0.0
	if phase in ["offer", "contact"]:
		clock += delta
		var give_rig: Skeleton3D = sender._motion.skeleton
		var take_rig: Skeleton3D = receiver._motion.skeleton
		var give_shoulder := _bone(give_rig, "Arm_L")
		var take_shoulder := _bone(take_rig, "Arm_R")
		var toward := give_shoulder - take_shoulder
		toward.y = 0.0
		if toward.length_squared() < 0.0001:
			return "cancel"
		var along := toward.normalized()
		var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		var middle := (give_shoulder + take_shoulder) * 0.5
		middle.y = minf(give_shoulder.y, take_shoulder.y) - 0.20
		var goal := Transform3D(basis, middle - basis * ((GRIP + SUPPORT) * 0.5))
		var t := smoothstep(0.0, 0.54, clock)
		jug.global_transform = offer_start.interpolate_with(goal, t)
		contact = Vector2(_reach(sender, "L", jug.global_transform, GRIP, 1.0), _reach(receiver, "R", jug.global_transform, SUPPORT, t))
		if phase == "offer" and clock >= 0.60 and maxf(contact.x, contact.y) <= CONTACT_M:
			phase = "contact"
			grip_confirmed.emit()
			return "contact"
	elif phase in ["received", "hold"]:
		var rig: Skeleton3D = receiver._motion.skeleton
		var left := _bone(rig, "Arm_L")
		var right := _bone(rig, "Arm_R")
		var across: Vector3 = left - right
		across.y = 0.0
		if across.length_squared() < 0.0001:
			return "cancel"
		across = across.normalized()
		var basis := Basis(across, Vector3.UP, across.cross(Vector3.UP))
		var forward := -receiver.get_parent_node_3d().global_basis.z.normalized()
		var hold := (left + right) * 0.5 + forward * 0.22 + Vector3.DOWN * 0.25
		var pose := Transform3D(basis, hold - basis * ((GRIP + SUPPORT) * 0.5))
		clock += delta
		var t := 1.0 if phase == "hold" else smoothstep(0.0, 0.48, clock)
		jug.global_transform = received_start.interpolate_with(pose, t)
		_reach(receiver, "R", jug.global_transform, SUPPORT, 1.0)
		_reach(receiver, "L", jug.global_transform, GRIP, t)
		if t >= 1.0:
			phase = "hold"
	return ""


func received(jug: Node3D) -> void:
	if phase == "contact":
		received_start = jug.global_transform
		clock = 0.0
		phase = "received"
	elif phase.is_empty():
		phase = "hold"


func clear() -> void:
	phase = ""
	clock = 0.0
	elapsed = 0.0


func _available(figure: Node3D) -> bool:
	return is_instance_valid(figure) and figure.is_visible_in_tree() and figure._motion.available and is_instance_valid(figure._motion.skeleton)


func _bone(rig: Skeleton3D, name: String) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(name)).origin)


func _reach(figure: Node3D, side: String, pose: Transform3D, handle: Vector3, weight: float) -> float:
	var rig: Skeleton3D = figure._motion.skeleton
	var basis := rig.global_basis.orthonormalized()
	if rig.get_bone_global_rest(rig.find_bone("Hand_L")).origin.x < 0.0:
		basis *= Basis(Vector3.UP, PI)
	var desired: Vector3 = pose * handle
	_lean_toward(figure, side, desired - basis * PALM, weight)
	figure._motion.reach_world_wrist(side, desired - basis * PALM, basis, weight)
	figure._hands.set_grip(0.72)
	return (_bone(rig, "Hand_" + side) + basis * PALM).distance_to(desired)


## A shorter arm does not stop short of the ceramic: the body leans in from the
## spine by what the straight arm lacks, as a person taking a jug across a stall does.
func _lean_toward(figure: Node3D, side: String, wrist: Vector3, weight: float) -> void:
	var motion = figure._motion
	var rig: Skeleton3D = motion.skeleton
	var size := rig.global_basis.get_scale().y
	var arm: float = (motion._rest[motion._ids["Forearm_" + side]].origin.length() + motion._rest[motion._ids["Hand_" + side]].origin.length()) * size
	var leaned := 0.0
	# The shoulder sinks as it comes forward; two or three corrections settle it.
	for pass_index in 3:
		var shoulder := _bone(rig, "Arm_" + side)
		var lacking := shoulder.distance_to(wrist) - arm * 0.97
		var torso := shoulder.y - _bone(rig, "Spine").y
		if lacking <= 0.002 or torso < 0.05 or leaned >= 38.0:
			return
		var step := minf(rad_to_deg(asin(clampf(lacking / torso, 0.0, 1.0))) * clampf(weight, 0.0, 1.0), 38.0 - leaned)
		motion.water_upper_body(step)
		leaned += step
