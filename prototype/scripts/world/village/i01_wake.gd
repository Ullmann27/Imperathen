extends RefCounted
## VID-A v4, shots E1-E2 (docs/16_opening/I01_BECHER_EINSTIEG_REGIE_20261210.md):
## the boy sleeps on his pallet and wakes when the hammering starts. Every
## motion is a purchased Meshy library clip, judged on the boy's own render
## before it was wired in (tests/meshy_clip_review.gd, 10.12.2026):
## sleep_normally lies on the back, wake_up_and_look_up lifts the head. Code
## only chooses the clip and places the body on the pallet.
##
## From E3 on he stands where the film and the game expect him (HOME): the cut
## from the wake close-up to the shot over his shoulder is the ellipsis.
## stand_up_1 is not played here: from the family pallet the table and the
## open door leaf stand between the boy and his father at the door (measured
## 10.12.2026, tests/i01_family_eyeline_test.gd needs that look in E3), and
## the rise itself would only run off screen.

const SLEEP := "sleep_normally"
const WAKE := "wake_up_and_look_up"
const CLIPS := [SLEEP, WAKE]
## Kit pallets are 1.8 m long; their sleeping surface is the kit top.
const SLEEP_GROUP := "valdora_sleep_places"
## How far the body lies off the pallet's centre toward the room (the place's
## +Z; wall props face the room). wake_up_and_look_up spreads the arms: on the
## family pallet, centred, the boy's right fingers went 11.5 cm into the west
## wall from 1.1 s on and the arm showed as a stump (measured 10.12.2026:
## wall 0.445 m, table 0.41 m from the centre; tests/i01_flow_test.gd). 14 cm
## keeps the fingers clear of the wall and the shoulders 12 cm inside the
## pallet's edge; the other hand lies under the table edge, out of the bed
## shot. Placement only, the clip is unchanged.
const ROOM_SHIFT := 0.14


## The boy's body for a VID-A beat at a beat second. Empty means he stands as
## the rest of the film and the game expect him.
static func body(beat_id: String, seconds: float) -> Dictionary:
	match beat_id:
		"i01_a_room":
			return {"clip": SLEEP, "seconds": seconds, "loop": true, "from": 0.0}
		"i01_a_wake":
			return {"clip": WAKE, "seconds": seconds, "loop": false, "from": 0.0}
	return {}


## Normalized clip time for sample_pose: a loop wraps, a one-shot holds its
## last frame.
static func normalized(pose: Dictionary, length: float) -> float:
	if length <= 0.0:
		return 0.0
	var seconds := maxf(0.0, float(pose.get("seconds", 0.0)))
	if bool(pose.get("loop", false)):
		return fposmod(seconds, length) / length
	return clampf(seconds / length, 0.0, 1.0)


## Facing that lays the body along a sleeping place: Meshy's lying clips put
## the head on the figure's +Z, the place's +X is the head end.
static func yaw(place: Transform3D) -> float:
	var head := place.basis.x
	return atan2(head.x, head.z)


## Figure origin that puts the hips at their reference second on the centre
## of the sleeping surface. `offset` is the hips' horizontal world offset
## from the figure origin at that second (VillagePerson.root_offset).
static func origin(place: Transform3D, offset: Vector3, centre_height: float) -> Vector3:
	var centre := place.origin
	return Vector3(centre.x - offset.x, centre.y + centre_height, centre.z - offset.z)


## Horizontal offset of the lying body from the pallet's centre toward the room.
static func room_shift(place: Transform3D) -> Vector3:
	var room := Vector3(place.basis.z.x, 0.0, place.basis.z.z)
	return room.normalized() * ROOM_SHIFT if room.length() > 0.001 else Vector3.ZERO


## The sleeping place nearest to a point, or null beyond `reach` metres.
static func nearest_place(tree: SceneTree, near: Vector3, reach: float) -> Node3D:
	var best: Node3D = null
	var best_distance := reach
	for node: Node in tree.get_nodes_in_group(SLEEP_GROUP):
		var place := node as Node3D
		if place == null or not place.is_inside_tree():
			continue
		var distance := Vector2(place.global_position.x - near.x, place.global_position.z - near.z).length()
		if distance < best_distance:
			best = place
			best_distance = distance
	return best
