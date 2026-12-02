extends "res://scripts/world/mounted_rider_pose.gd"
## Runtime-only interaction between the original walking rig and a furnished seat.
const SIT_SECONDS := 0.70
const RISE_SECONDS := 0.55
const MAX_REACH := 0.64
# Coordinates measured on the original civilian wool/35-joint rig at the
# three-legged stool. Both toes and the rear clothing stay on their supports.
const CIVIL_YOUTH := "res://assets/characters/hero_meshy_italia_civil_"
const STANDING_RADIUS := 0.52
const HIP_HEIGHT := 0.146
const HIP_FORWARD := 0.155

var state := ""
var amount := 0.0
var seat: Marker3D
var actor: CharacterBody3D
var person: Node3D
var _feet_at := {}
var _entry: Array[Transform3D] = []
var _landing := Vector3.ZERO
var _approach_time := 0.0

func supports(figure: Node3D) -> bool:
	return is_instance_valid(figure) and str(figure.active_model_path).begins_with(CIVIL_YOUTH)


func nearest(owner: CharacterBody3D) -> Marker3D:
	var foot := owner.global_position
	for child: Node in owner.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:
			foot = child.to_global(Vector3.DOWN * child.shape.height * 0.5)
			break
	var selected: Marker3D
	var closest := MAX_REACH
	for node: Node in owner.get_tree().get_nodes_in_group("valdora_seats"):
		var marker := node as Marker3D
		if not marker.is_visible_in_tree() or not owner.get_parent().is_ancestor_of(marker):
			continue
		var distance := marker.global_position - foot
		var flat := Vector2(distance.x, distance.z).length()
		if flat < 0.23 or flat >= closest or distance.y < 0.28 or distance.y > 0.68:
			continue
		var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.78, marker.global_position + Vector3.UP * 0.1, 1, [owner.get_rid()])
		if owner.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			selected = marker
			closest = flat
	return selected


func begin(owner: CharacterBody3D, figure: Node3D, marker: Marker3D) -> bool:
	if not state.is_empty() or not is_instance_valid(marker) or not supports(figure) or not owner.is_on_floor():
		return false
	actor = owner
	person = figure
	seat = marker
	var outward := (actor.global_position - seat.global_position).slide(Vector3.UP).normalized()
	_landing = seat.global_position + outward * STANDING_RADIUS
	_approach_time = 0.0
	state = "approach" if _distance_to_start() > 0.008 else "turn"
	amount = 0.0
	return true


func _distance_to_start() -> float:
	return (_landing - actor.global_position).slide(Vector3.UP).length()


func approach(delta: float) -> Dictionary:
	_approach_time += delta
	var gap := _distance_to_start()
	if gap <= 0.008 and actor.velocity.slide(Vector3.UP).length() < 0.08:
		state = "turn"
		return {}
	if _approach_time > 2.0:
		cancel()
		return {}
	var travel := (_landing - actor.global_position).slide(Vector3.UP).normalized()
	return {"direction":travel, "facing":travel, "speed":clampf(gap * 6.0, 0.0, 0.65)}


func stand() -> void:
	if state in ["turn", "approach"]:
		cancel()
	elif state in ["sit", "seated"]:
		state = "rise"


func cancel() -> void:
	if is_instance_valid(_figure):
		var same_rig := is_instance_valid(skeleton) and _figure.is_ancestor_of(skeleton) and skeleton.get_bone_count() == _entry.size()
		stop()
		if same_rig:
			# Hand back the captured idle, including fingers and the face, on
			# the very frame the ordinary movement controller resumes.
			for i: int in _entry.size():
				var parent := skeleton.get_bone_parent(i)
				skeleton.set_bone_pose(i, _entry[parent].affine_inverse() * _entry[i] if parent >= 0 else _entry[i])
			skeleton.force_update_all_bone_transforms()
	state = ""
	amount = 0.0
	_entry.clear()
	_feet_at.clear()
	person = null
	actor = null
	seat = null


func advance_seat(delta: float) -> void:
	if not is_instance_valid(seat) or not is_instance_valid(person) or not actor.is_on_floor():
		cancel()
		return
	if state == "turn":
		var outward := actor.global_position - seat.global_position
		var heading := atan2(-outward.x, -outward.z)
		var prev := person.global_rotation.y
		person.global_rotation.y = rotate_toward(prev, heading, delta * 4.2)
		person.drive(0.0, angle_difference(prev, person.global_rotation.y) / maxf(delta, 0.00001))
		if absf(angle_difference(heading, person.global_rotation.y)) > 0.02:
			return
		if not start(person):
			cancel()
			return
		for i: int in skeleton.get_bone_count():
			_entry.append(skeleton.get_bone_global_pose(i))
		for side: String in ["L", "R"]:
			_feet_at[side] = _entry[_ids["Foot_" + side]]
		state = "sit"
	if not is_instance_valid(skeleton) or not person.is_ancestor_of(skeleton):
		cancel()
		return
	amount = move_toward(amount, 0.0 if state == "rise" else 1.0, delta / (RISE_SECONDS if state == "rise" else SIT_SECONDS))
	if state == "rise" and amount <= 0.0:
		cancel()
		return
	_apply_seat()
	if amount >= 1.0:
		state = "seated"


func _apply_seat() -> void:
	# Solve at the real seat surface in rig space, keeping both ankles at
	# the captured standing positions. Only the visual pelvis travels back.
	for i: int in skeleton.get_bone_count():
		_pose[i] = _entry[i]
	var t := smoothstep(0.0, 1.0, amount)
	var root: Transform3D = _entry[_ids.Pelvis]
	var destination := skeleton.to_local(seat.global_position) + Vector3(0, HIP_HEIGHT, HIP_FORWARD) * (_height / 1.5)
	_place("Pelvis", root.basis, root.origin.lerp(destination, t))
	var inclination := deg_to_rad(13.0) * sin(t * PI) + deg_to_rad(3.0) * t
	_orient("Spine", Basis(Vector3.RIGHT, inclination) * _entry[_ids.Spine].basis)
	_orient("Head", _entry[_ids.Head].basis)
	for side: String in ["L", "R"]:
		var foot: Transform3D = _feet_at[side]
		var hip_shift := _point("Thigh_" + side) - _entry[_ids["Thigh_" + side]].origin
		for segment: String in ["Thigh_", "Shin_", "Foot_"]:
			var joint: int = _ids[segment + side]
			_pose[joint].origin += hip_shift
		var leg_bend: Vector3 = (_entry[_ids["Shin_" + side]].origin - _entry[_ids["Thigh_" + side]].origin.lerp(foot.origin, 0.5))
		_leg_from_pose(side, foot.origin, leg_bend.lerp(Vector3.BACK, t).normalized())
		_orient("Foot_" + side, foot.basis)
		var arm := "Arm_" + side
		var elbow := "Forearm_" + side
		var hand := "Hand_" + side
		var knee := _point("Shin_" + side)
		var shoulder := _point(arm)
		var lateral := signf(shoulder.x - _pose[_ids.Pelvis].origin.x)
		var wrist := knee + Vector3(lateral * 0.02, 0.075, -0.035) * (_height / 1.5)
		_arm(side, _entry[_ids[elbow]].origin.lerp(shoulder + Vector3(lateral * 0.035, -0.20, 0.07), t), _entry[_ids[hand]].origin.lerp(wrist, t))
	skeleton.force_update_all_bone_transforms()
