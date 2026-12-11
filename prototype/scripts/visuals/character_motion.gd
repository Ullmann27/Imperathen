extends RefCounted
## Own deterministic poses on the imported skin. Directions are solved in the
## actual skeleton rest space; Blender bone roll is never treated as world axes.

const TECHNIQUES := ["jab_left", "jab_right", "hook_left", "hook_right", "uppercut_left", "uppercut_right", "elbow_left", "elbow_right", "headbutt", "front_kick", "side_kick", "high_kick"]
const ARMED_ATTACKS := ["cut_inward", "cut_outward", "thrust", "overhead", "turn_cut"]
const SHIELD_GUARDS := ["guard_front", "guard_high", "guard_low", "guard_left", "guard_right"]
const TIMING := {
	"jab_left": Vector3(0.18, 0.14, 0.62), "jab_right": Vector3(0.21, 0.14, 0.68),
	"hook_left": Vector3(0.27, 0.16, 0.82), "hook_right": Vector3(0.27, 0.16, 0.82),
	"uppercut_left": Vector3(0.30, 0.17, 0.90), "uppercut_right": Vector3(0.30, 0.17, 0.90),
	"elbow_left": Vector3(0.29, 0.16, 0.94), "elbow_right": Vector3(0.29, 0.16, 0.94),
	"headbutt": Vector3(0.23, 0.14, 0.76), "front_kick": Vector3(0.34, 0.20, 1.05),
	"side_kick": Vector3(0.40, 0.22, 1.20), "high_kick": Vector3(0.44, 0.24, 1.30),
}
const CC0Gestures := preload("res://scripts/visuals/cc0_gestures.gd")
const SHARED_GAITS := "res://assets/animations/shared_humanoid_gaits.json"
static var _playback_variants: Dictionary = {}
static var _shared_gaits: Dictionary = {}
static var _shared_gaits_loaded := false
var external_gestures := false

var skeleton: Skeleton3D
var available := false
var civilian := false
var _ids := {}
var _rest: Array[Transform3D] = []
var _global_rest: Array[Transform3D] = []
var _pose: Array[Transform3D] = []
var _parent := PackedInt32Array()
var _height := 1.5
var _leg_length := 0.73
var _personal_stride := 1.0
var _pelvis := Vector3.ZERO
var _feet := {}
var _transition_positions: Array[Vector3] = []
var _transition_rotations: Array[Quaternion] = []
var _transition_remaining := 0.0
var _transition_duration := 0.0
var _transition_follows_motion := false
var _transition_offsets_ready := false
var _transition_position_offsets: Array[Vector3] = []
var _transition_rotation_offsets: Array[Quaternion] = []
var _style_phase := 0.0
var _world_contacts := {}
var _world_supported := {}
var _world_swings := {}
## Feet that were in the air when one gait replaced another. They land along
## the crossfade first; only then may a world contact be captured for them.
var _crossfade_airborne := {}
## Sides that were bearing weight when the gait changed, until they lift off.
var _gait_change_hold := {}
## Ankle height above its standing height (metres) at which a figure on its
## own Meshy clips has its sole down (village_person.world_foot_supported).
## Negative: off. Set only for Marcus' story figure: a foot that was in the air
## when his run gave way to his walk then bears from the frame its sole is down
## instead of sliding along the ground until the crossfade has ended.
var landing_contact_tolerance := -1.0
## Sides that touched down in the last part of their swing during such a
## crossfade; they stay held into the stance that follows.
var _early_landing := {}
## Marcus: sides that bore weight when he set off or changed gait. The new
## clip may already swing such a foot while the crossfade still keeps its sole
## on the ground; it bears until the sole rises instead of being dragged.
var _liftoff_hold := {}
var _world_previous := Transform3D.IDENTITY
var _world_initialized := false
## Horizontal speed of the body over the last solved frame, in metres per second.
var _world_speed := 0.0
var _world_action := ""
var settle_npc_landing := false
var _landing_from_stride := false
var _turn_step_side := ""
var _turn_step_time := 0.0
var _turn_step_from := Transform3D.IDENTITY
var authored_support_report: Dictionary = {}
## Paket 14 terrain contact inside the one world-contact path: a ground ray
## per foot (static layer 1), a smoothed height offset relative to the body's
## support floor and a bounded sole tilt. plant_world_feet() applies it, so the
## existing two-bone leg solve and the minimal pelvis drop resolve it. The
## owner enables it only for the near player; never moves the collision body.
const TERRAIN_MAX_OFFSET := 0.22
const TERRAIN_MAX_TILT := deg_to_rad(20.0)
const TERRAIN_RESPONSE := 20.0
const TERRAIN_PROBE_UP := 0.45
const TERRAIN_PROBE_DOWN := 0.50
var terrain_enabled := false
var terrain_exclude: Array[RID] = []
var terrain_report: Dictionary = {}
var _terrain_active := false
var _terrain_offsets := {"L": 0.0, "R": 0.0}
var _terrain_normals := {"L": Vector3.UP, "R": Vector3.UP}
## Ground offset and tilt that the last solve put into each foot. A crossfade
## starts from that solved pose, so its fading remainder already contains them.
var _terrain_applied := {"L": 0.0, "R": 0.0}
var _terrain_tilted := {"L": false, "R": false}
var _transition_terrain := {"L": 0.0, "R": 0.0}
var _transition_tilted := {"L": false, "R": false}


static func playback_animation(source: Animation, mode: Animation.LoopMode) -> Animation:
	# One immutable variant per live source/mode, shared by both actor drivers.
	# Weak references let unused LOD tracks unload; IDs alone are not enough
	# to identify a source after its resource has been freed and replaced.
	if source.loop_mode == mode:
		return source
	var key := str(source.get_instance_id()) + "/" + str(mode)
	var cached: Dictionary = _playback_variants.get(key, {})
	if not cached.is_empty() and (cached.source as WeakRef).get_ref() == source:
		var animation := (cached.animation as WeakRef).get_ref() as Animation
		if animation and animation.loop_mode == mode:
			return animation
	# Sweep only on a cache miss, never per-frame on the normal shared path.
	for prior_key: String in _playback_variants.keys():
		var prior: Dictionary = _playback_variants[prior_key]
		if (prior.source as WeakRef).get_ref() == null or (prior.animation as WeakRef).get_ref() == null:
			_playback_variants.erase(prior_key)
	var variant := source.duplicate() as Animation
	variant.loop_mode = mode
	_playback_variants[key] = {"source":weakref(source), "animation":weakref(variant)}
	return variant


func bind(model: Node3D, is_civilian: bool, actor_identity: String = "", stride_scale: float = 1.0) -> void:
	available = false
	skeleton = null
	civilian = is_civilian
	_personal_stride = stride_scale
	# Stable individuality across LOD replacement and independent actors.
	_style_phase = float(posmod(actor_identity.hash(), 997)) / 997.0
	_ids.clear()
	_rest.clear()
	_global_rest.clear()
	_pose.clear()
	_parent.clear()
	_feet.clear()
	_transition_remaining = 0.0
	reset_world_contacts()
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	skeleton = found[0] as Skeleton3D
	for index in skeleton.get_bone_count():
		_ids[skeleton.get_bone_name(index)] = index
		_rest.append(skeleton.get_bone_rest(index))
		_global_rest.append(skeleton.get_bone_global_rest(index))
		_pose.append(skeleton.get_bone_global_rest(index))
		_parent.append(skeleton.get_bone_parent(index))
	for required: String in ["Pelvis", "Spine", "Head", "Arm_L", "Forearm_L", "Hand_L", "Arm_R", "Forearm_R", "Hand_R", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R"]:
		if not _ids.has(required):
			return
	_pelvis = _origin("Pelvis")
	_height = _origin("Head").y / 0.845
	_feet.L = _origin("Foot_L")
	_feet.R = _origin("Foot_R")
	_leg_length = 0.0
	for side: String in ["L", "R"]:
		_leg_length += (_hip_to_knee(side) + _rest[_ids["Foot_" + side]].origin.length()) * 0.5
	available = true


func capture_transition(seconds: float, follow_motion: bool = false) -> void:
	_transition_remaining = 0.0
	_transition_follows_motion = follow_motion
	_transition_offsets_ready = false
	_transition_position_offsets.clear()
	_transition_rotation_offsets.clear()
	_transition_terrain = _terrain_applied.duplicate() if _terrain_active else {"L": 0.0, "R": 0.0}
	_transition_tilted = _terrain_tilted.duplicate() if _terrain_active else {"L": false, "R": false}
	if not available or seconds <= 0.0:
		return
	_transition_positions.clear()
	_transition_rotations.clear()
	for bone in skeleton.get_bone_count():
		_transition_positions.append(skeleton.get_bone_pose_position(bone))
		_transition_rotations.append(skeleton.get_bone_pose_rotation(bone))
	_transition_duration = seconds
	_transition_remaining = seconds


func advance(delta: float) -> void:
	_transition_remaining = maxf(0.0, _transition_remaining - maxf(0.0, delta))


func capture_lod_transition() -> Dictionary:
	# An LOD change is not an animation event. Keep an active crossfade and
	# its displayed local pose, not merely the destination clip and phase.
	if not available or _transition_remaining <= 0.0:
		return {}
	var joints: Array[Dictionary] = []
	for bone in skeleton.get_bone_count():
		joints.append({
			"name":skeleton.get_bone_name(bone),
			"parent":skeleton.get_bone_parent(bone),
			"rest":skeleton.get_bone_rest(bone),
			"position":skeleton.get_bone_pose_position(bone),
			"rotation":skeleton.get_bone_pose_rotation(bone),
			"scale":skeleton.get_bone_pose_scale(bone)
		})
	return {"joints":joints,"positions":_transition_positions.duplicate(),
		"rotations":_transition_rotations.duplicate(),
		"remaining":_transition_remaining,"duration":_transition_duration,
		"follows_motion":_transition_follows_motion,"offsets_ready":_transition_offsets_ready,
		"position_offsets":_transition_position_offsets.duplicate(),
		"rotation_offsets":_transition_rotation_offsets.duplicate()}


func restore_lod_transition(state: Dictionary) -> bool:
	if not available or state.is_empty():
		return false
	var joints: Array = state.joints
	var count := skeleton.get_bone_count()
	if joints.size()!=count or state.positions.size()!=count or state.rotations.size()!=count:
		return false
	# Do not transfer local poses onto a different rig or anatomical rest
	# shape. A failed compatibility check leaves its own sampled pose intact.
	for bone in count:
		var joint: Dictionary = joints[bone]
		var rest: Transform3D = joint.rest
		if joint.name!=skeleton.get_bone_name(bone) or int(joint.parent)!=skeleton.get_bone_parent(bone) or not rest.is_equal_approx(skeleton.get_bone_rest(bone)):
			return false
	_transition_positions.clear()
	_transition_rotations.clear()
	for bone in count:
		var joint: Dictionary = joints[bone]
		_transition_positions.append(state.positions[bone])
		_transition_rotations.append(state.rotations[bone])
		skeleton.set_bone_pose_position(bone,joint.position)
		skeleton.set_bone_pose_rotation(bone,joint.rotation)
		skeleton.set_bone_pose_scale(bone,joint.scale)
	_transition_duration = float(state.duration)
	_transition_remaining = float(state.remaining)
	_transition_follows_motion = bool(state.get("follows_motion", false))
	_transition_offsets_ready = bool(state.get("offsets_ready", false))
	_transition_position_offsets.assign(state.get("position_offsets", []))
	_transition_rotation_offsets.assign(state.get("rotation_offsets", []))
	if _transition_offsets_ready and (_transition_position_offsets.size() != count or _transition_rotation_offsets.size() != count):
		_transition_follows_motion = false
		_transition_offsets_ready = false
	skeleton.force_update_all_bone_transforms()
	return true


func reset_world_contacts() -> void:
	_world_contacts.clear()
	_world_supported.clear()
	_world_swings.clear()
	_crossfade_airborne.clear()
	_gait_change_hold.clear()
	_early_landing.clear()
	_liftoff_hold.clear()
	_world_initialized = false
	_world_action = ""
	_turn_step_side = ""
	_turn_step_time = 0.0


func world_foot_supported(side: String) -> bool:
	return bool(_world_supported.get(side, false))


## The authored (pre-solve) ankle of this frame is at its standing height.
func _sole_down(side: String) -> bool:
	var foot: int = _ids["Foot_" + side]
	return _pose[foot].origin.y <= skeleton.get_bone_global_rest(foot).origin.y + landing_contact_tolerance


func capture_authored_support() -> Dictionary:
	if not available or not skeleton.is_inside_tree():
		return {}
	skeleton.force_update_all_bone_transforms()
	var result := {}
	for side: String in ["L", "R"]:
		result[side] = skeleton.global_transform * skeleton.get_bone_global_pose(_ids["Foot_" + side]).origin
	return result


func stabilize_authored_support(anchors: Dictionary, lifted_side: String = "", lifted_free: bool = false) -> void:
	# Preserve the imported pose. Only ankle translation in the ground plane
	# is constrained; captured vertical motion, ankle roll and upper-body
	# rotations stay authored. This is a support solve, not a second attack.
	# lifted_free: the kicking leg of a Meshy strike clip is never a support.
	# Its clip steps it in along the floor before the kick (step-in high
	# kick); held at its guard anchor until it rose 2 cm, it jumped the
	# withheld 25 cm in one frame when it was let go, and again when it was
	# caught on the way back (15 m/s against the clip's 11 m/s, 11.12.2026).
	authored_support_report.clear()
	if not available or anchors.is_empty() or not skeleton.is_inside_tree():
		return
	skeleton.force_update_all_bone_transforms()
	for bone in skeleton.get_bone_count():
		_pose[bone] = skeleton.get_bone_global_pose(bone)
	var world := skeleton.global_transform
	var inverse := world.affine_inverse()
	var scale := maxf(0.01, world.basis.get_scale().y * _height / 1.5)
	var targets := {}
	var poles := {}
	var weights := {}
	var lower_pelvis := 0.0
	var shared_shift := Vector3.ZERO
	var total_weight := 0.0
	for side: String in ["L", "R"]:
		var target := world * _pose[_ids["Foot_" + side]]
		var anchor: Vector3 = anchors.get(side, target.origin)
		var weight := 1.0
		if side == lifted_side and lifted_free:
			weight = 0.0
		elif side == lifted_side:
			# The striking leg leaves support according to its real lift, not
			# the render clock or a new combat phase. At the kick apex this
			# weight is zero and the captured foot trajectory is unchanged.
			# Measure relative to the supporting ankle: each LOD's skin-ground
			# bake translates both ankles, and must not change this contact phase.
			var other := "L" if side == "R" else "R"
			var support := world * _pose[_ids["Foot_" + other]].origin
			var other_anchor: Vector3 = anchors.get(other, support)
			var lift := (target.origin.y - support.y) - (anchor.y - other_anchor.y)
			weight = 1.0 - smoothstep(0.02 * scale, 0.10 * scale, lift)
		weights[side] = weight
		shared_shift += Vector3(anchor.x - target.origin.x, 0.0, anchor.z - target.origin.z) * weight
		total_weight += weight
	# Support moves the pelvis before the knees compensate. With one planted
	# foot this retains the complete recorded kick shape relative to the hips;
	# forcing the standing leg alone back to its anchor would stretch cloth
	# weighted across both thighs. This bounded skeleton offset never moves
	# the gameplay root or applies another CharacterBody movement.
	shared_shift = (shared_shift / maxf(total_weight, 0.0001)).limit_length(0.12 * scale)
	if shared_shift.length_squared() > 0.0000000001:
		var pelvis_pose: Transform3D = _pose[_ids.Pelvis]
		_place("Pelvis", pelvis_pose.basis, pelvis_pose.origin + world.basis.inverse() * shared_shift)
		skeleton.force_update_all_bone_transforms()
		for bone in skeleton.get_bone_count():
			_pose[bone] = skeleton.get_bone_global_pose(bone)
	for side: String in ["L", "R"]:
		var original: Transform3D = _pose[_ids["Foot_" + side]]
		var target := world * original
		var anchor: Vector3 = anchors.get(side, target.origin)
		var weight: float = weights[side]
		target.origin.x = lerpf(target.origin.x, anchor.x, weight)
		target.origin.z = lerpf(target.origin.z, anchor.z, weight)
		target = inverse * target
		targets[side] = target
		var hip := _pose[_ids["Thigh_" + side]].origin
		var axis := (original.origin - hip).normalized()
		var pole := _pose[_ids["Shin_" + side]].origin - hip
		pole -= axis * pole.dot(axis)
		poles[side] = pole.normalized() if pole.length_squared() > 0.00000001 else Vector3.BACK
		var reach := _hip_to_knee(side) + _rest[_ids["Foot_" + side]].origin.length() - 0.001
		var horizontal := Vector2(target.origin.x - hip.x, target.origin.z - hip.z).length()
		var vertical := sqrt(maxf(0.0001, reach * reach - horizontal * horizontal))
		lower_pelvis = maxf(lower_pelvis, hip.y - target.origin.y - vertical)
	var lowered := minf(lower_pelvis, 0.12 * _height / 1.5)
	if lowered > 0.0:
		var pelvis_pose: Transform3D = _pose[_ids.Pelvis]
		_place("Pelvis", pelvis_pose.basis, pelvis_pose.origin - Vector3.UP * lowered)
		skeleton.force_update_all_bone_transforms()
		for bone in skeleton.get_bone_count():
			_pose[bone] = skeleton.get_bone_global_pose(bone)
	var error := 0.0
	for side: String in ["L", "R"]:
		var target: Transform3D = targets[side]
		_leg_from_pose(side, target.origin, poles[side])
		_orient("Foot_" + side, target.basis)
		error = maxf(error, _pose[_ids["Foot_" + side]].origin.distance_to(target.origin))
	skeleton.force_update_all_bone_transforms()
	authored_support_report = {"pelvis_lowering_m": lowered, "required_pelvis_lowering_m": lower_pelvis,
		"pelvis_support_shift_m": shared_shift.length(), "max_target_error_m": error, "support_weights": weights}


func capture_world_contacts() -> Dictionary:
	if not available or not _world_initialized:
		return {}
	return {"contacts":_world_contacts.duplicate(true),"supported":_world_supported.duplicate(),
		"swings":_world_swings.duplicate(true),"previous":_world_previous,"action":_world_action,
		"turn_side":_turn_step_side,"turn_time":_turn_step_time,"turn_from":_turn_step_from}


func restore_world_contacts(state: Dictionary) -> void:
	# Transient presentation continuity across an LOD swap, never saved game
	# state. Bone names/rest lengths are rebound to the actual replacement.
	if not available or state.is_empty():
		return
	_world_contacts = state.contacts.duplicate(true)
	_world_supported = state.supported.duplicate()
	_world_swings = state.swings.duplicate(true)
	_world_previous = state.previous
	_world_action = state.action
	_turn_step_side = state.turn_side
	_turn_step_time = state.turn_time
	_turn_step_from = state.turn_from
	_world_initialized = true


func reset_terrain() -> void:
	_terrain_active = false
	_terrain_offsets = {"L": 0.0, "R": 0.0}
	_terrain_normals = {"L": Vector3.UP, "R": Vector3.UP}
	terrain_report = {}


## Sample the ground under each animated ankle once per frame (two rays).
## Returns the lowest smoothed foot offset so the sole-floor pass can keep
## the downhill/lower-step foot on its own ground instead of the centre floor.
func probe_terrain(floor_y: float, delta: float) -> float:
	if not available or not terrain_enabled or not is_finite(floor_y) or not skeleton.is_inside_tree():
		reset_terrain()
		return 0.0
	var space := skeleton.get_world_3d().direct_space_state
	skeleton.force_update_all_bone_transforms()
	var current := skeleton.global_transform
	var weight := 1.0 - exp(-TERRAIN_RESPONSE * maxf(0.0, delta)) if _terrain_active else 1.0
	_terrain_applied = {"L": 0.0, "R": 0.0}
	_terrain_tilted = {"L": false, "R": false}
	var lowest := INF
	var raw := {}
	for side: String in ["L", "R"]:
		var ankle := current * skeleton.get_bone_global_pose(_ids["Foot_" + side]).origin
		var query := PhysicsRayQueryParameters3D.create(Vector3(ankle.x, floor_y + TERRAIN_PROBE_UP, ankle.z), Vector3(ankle.x, floor_y - TERRAIN_PROBE_DOWN, ankle.z), 1, terrain_exclude)
		var hit := space.intersect_ray(query)
		var offset := 0.0
		var normal := Vector3.UP
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			var point: Vector3 = hit.position
			if n.is_finite() and point.is_finite() and n.normalized().dot(Vector3.UP) >= cos(deg_to_rad(50.0)):
				offset = clampf(point.y - floor_y, -TERRAIN_MAX_OFFSET, TERRAIN_MAX_OFFSET)
				normal = n.normalized()
		raw[side] = offset
		_terrain_offsets[side] = lerpf(float(_terrain_offsets[side]), offset, weight)
		var previous: Vector3 = _terrain_normals[side]
		# Nearby upward normals have the same linear and spherical limit, but
		# slerp would try to normalize their potentially subnormal cross axis.
		var tiny_axis := previous.cross(normal).length_squared() <= 1.0e-8
		_terrain_normals[side] = (previous.lerp(normal, weight) if tiny_axis else previous.slerp(normal, weight)).normalized()
		# Only a supporting sole defines the floor; a lifted swing/toe-off
		# foot over lower ground must not pull the whole body down.
		if bool(_world_supported.get(side, true)):
			lowest = minf(lowest, float(_terrain_offsets[side]))
	# A foot that lands while the actor comes to rest takes over its own
	# ground gradually. Counting it at once dropped the body by the whole
	# height difference between both feet in a single frame.
	if _world_action == "idle" and _transition_remaining > 0.0 and _transition_duration > 0.0:
		var settled := smoothstep(0.0, 1.0, 1.0 - _transition_remaining / _transition_duration)
		for side: String in _crossfade_airborne:
			if not bool(_world_supported.get(side, true)):
				var own := float(_terrain_offsets[side])
				lowest = minf(lowest, lerpf(lowest if is_finite(lowest) else own, own, settled))
	if not is_finite(lowest):
		lowest = 0.0
	_terrain_active = true
	terrain_report = {"offset_L": _terrain_offsets.L, "offset_R": _terrain_offsets.R, "raw_L": raw.L, "raw_R": raw.R}
	return lowest


func terrain_uneven() -> bool:
	if not _terrain_active:
		return false
	for side: String in ["L", "R"]:
		if absf(float(_terrain_offsets[side])) > 0.01 or (_terrain_normals[side] as Vector3).dot(Vector3.UP) < cos(deg_to_rad(3.0)):
			return true
	return false


func _terrain_target(side: String, target: Transform3D) -> Transform3D:
	if not _terrain_active:
		return target
	var offset := float(_terrain_offsets[side])
	var normal: Vector3 = _terrain_normals[side]
	var tilt := Vector3.UP.angle_to(normal)
	if absf(offset) < 0.002 and tilt < deg_to_rad(1.0):
		return target
	_terrain_applied[side] = offset
	_terrain_tilted[side] = tilt >= deg_to_rad(1.0)
	# While a crossfade fades out the previous solved pose, the authored foot
	# still carries that share of the earlier ground offset and tilt. Adding
	# the full offset again lifted the foot by up to the whole grade step at
	# every clip change on a slope and let it sink back during the blend.
	var carried := 0.0
	if _transition_remaining > 0.0 and _transition_duration > 0.0:
		carried = 1.0 - smoothstep(0.0, 1.0, 1.0 - _transition_remaining / _transition_duration)
	var adjusted := target
	adjusted.origin.y += offset - float(_transition_terrain[side]) * carried
	if tilt >= deg_to_rad(1.0):
		var axis := Vector3.UP.cross(normal)
		if axis.length_squared() > 0.000001:
			var share := 1.0 - carried if bool(_transition_tilted[side]) else 1.0
			adjusted.basis = Basis(axis.normalized(), minf(tilt, TERRAIN_MAX_TILT) * share) * adjusted.basis
	return adjusted


func _rolling_foot_target(side: String, u: float, stance: float, current: Transform3D, foot: Transform3D) -> Transform3D:
	# Capture only central stance. The recorded heel strike, toe-off,
	# vertical arc and ankle roll are part of the human gait; freezing
	# them would turn the captured walk back into a mechanical march.
	# Some authored jogging takes have a shorter loaded interval than ACCAD.
	var window_scale := minf(1.0, stance / 0.35)
	var central_stance := u >= 0.08 * window_scale and u <= stance - 0.05 * window_scale
	if _crossfade_airborne.has(side):
		# A swing foot of the previous gait is still descending through the
		# crossfade. Capturing it now would lock a sole that hangs in the air
		# and stall its landing; it becomes a support once the blend is done.
		if _transition_remaining > 0.0:
			central_stance = false
		else:
			_crossfade_airborne.erase(side)
	var corrected := foot
	var body_yaw := atan2(current.basis.z.x, current.basis.z.z)
	var contact: Dictionary = _world_contacts.get(side, {})
	if central_stance:
		if contact.is_empty() or u + 0.00001 < float(contact.phase):
			contact = {"transform":foot, "phase":u, "body_yaw":body_yaw}
		contact.phase = u
		var correction := Transform3D(contact.transform).origin - foot.origin
		correction.y = 0.0
		var loading := smoothstep(0.08 * window_scale, 0.17 * window_scale, u)
		var unloading := smoothstep(stance - 0.13 * window_scale, stance - 0.05 * window_scale, u)
		# Unloading hands the sole back to the recorded toe-off of a stride that
		# continues. An actor who is coming to rest keeps standing on this foot;
		# releasing its hold then would slide a sole that still bears weight.
		unloading *= smoothstep(0.35, 1.1, _world_speed)
		# The hold a change of gait left under a sole that is still down is not
		# let go either; it dissolves in the swing. A stride that simply goes on
		# keeps its recorded toe-off.
		if _gait_change_hold.has(side):
			unloading *= 1.0 - smoothstep(0.02, 0.045, correction.length())
		var yaw_offset := angle_difference(body_yaw, float(contact.body_yaw))
		var turning := smoothstep(0.05, 0.30, absf(yaw_offset))
		var weight := loading * (1.0 - unloading * (1.0 - turning))
		corrected.origin += correction.limit_length(lerpf(0.075, 0.18, turning) * current.basis.get_scale().y) * weight
		# Keep the boot bearing while its sole supports the turn. Pitch
		# remains authored so that heel strike and toe-off can roll.
		var counter_yaw := yaw_offset * turning * weight
		corrected.basis = Basis(Vector3.UP, counter_yaw) * foot.basis
		contact.offset = corrected.origin - foot.origin
		contact.counter_yaw = counter_yaw
		_world_contacts[side] = contact
		_world_swings.erase(side)
	else:
		if not contact.is_empty() and (absf(float(contact.get("counter_yaw", 0.0))) > 0.0001 or Vector3(contact.get("offset", Vector3.ZERO)).length() > 0.002):
			_world_swings[side] = {"offset":contact.offset, "yaw":contact.counter_yaw, "phase":u}
		_world_contacts.erase(side)
		_gait_change_hold.erase(side)
		var release: Dictionary = _world_swings.get(side, {})
		if not release.is_empty():
			var elapsed := fposmod(u - float(release.phase), 1.0)
			var release_weight := 1.0 - smoothstep(0.0, 0.16, elapsed)
			corrected.origin += Vector3(release.offset) * release_weight
			corrected.basis = Basis(Vector3.UP, float(release.yaw) * release_weight) * foot.basis
			if release_weight <= 0.0:
				_world_swings.erase(side)
	_world_supported[side] = central_stance
	return corrected


## left_offset: share of the cycle from the right heel strike (phase 0) to the
## left one. Half a cycle unless a figure's own clip measured otherwise
## (an asymmetric run on its own Meshy clip).
func plant_world_feet(action: String, phase: float, delta: float, stance: float, preserve_authored_roll: bool = false, surface_target: Callable = Callable(), left_offset: float = 0.5) -> void:
	# Root translation and turning are owned by the collision body. A local
	# animation alone cannot keep a planted sole at its world contact while the
	# body turns or changes speed. Solve those same, unstretched leg lengths to
	# the saved contact after every authored pose and crossfade has been applied.
	if not available or not skeleton.is_inside_tree():
		return
	var walking := action in ["march", "run", "retreat"]
	var standing := action in ["idle", "talk", "work", "block", "attack", "train", "shoot", "wall", "testudo", "hit"]
	if not walking and not standing:
		reset_world_contacts()
		return
	var current := skeleton.global_transform
	if _world_initialized and current.origin.distance_to(_world_previous.origin) > 0.75:
		reset_world_contacts()
	var travelled := current.origin - _world_previous.origin
	_world_speed = Vector2(travelled.x, travelled.z).length() / delta if _world_initialized and delta > 0.0 else 0.0
	if action != _world_action:
		_landing_from_stride = settle_npc_landing and action == "idle" and _world_action in ["march", "run", "retreat"]
		_crossfade_airborne.clear()
		_gait_change_hold.clear()
		_early_landing.clear()
		_liftoff_hold.clear()
		if (walking or (standing and (_terrain_active or _landing_from_stride))) and _world_action in ["march", "run", "retreat"]:
			for side: String in ["L", "R"]:
				if not bool(_world_supported.get(side, false)):
					_crossfade_airborne[side] = true
				elif walking:
					_gait_change_hold[side] = true
					if landing_contact_tolerance >= 0.0:
						_liftoff_hold[side] = true
		elif walking and landing_contact_tolerance >= 0.0 and not _world_action.is_empty():
			# Marcus sets off from a stand (or a turning step): a standing sole
			# bears until it rises, a foot already lifted lands as above.
			for side: String in ["L", "R"]:
				if bool(_world_supported.get(side, false)):
					_liftoff_hold[side] = true
				else:
					_crossfade_airborne[side] = true
		_world_contacts.clear()
		_world_swings.clear()
		_turn_step_side = ""
		_turn_step_time = 0.0
	_world_action = action
	_world_previous = current
	_world_initialized = true
	skeleton.force_update_all_bone_transforms()
	for bone in skeleton.get_bone_count():
		_pose[bone] = skeleton.get_bone_global_pose(bone)
	var desired := {}
	var targets := {}
	var local_from_world := current.affine_inverse()
	for side: String in ["L", "R"]:
		var u := fposmod(phase + ((1.0 - left_offset) if side == "L" else 0.0), 1.0)
		var supported := standing or u <= stance
		# On sampled ground a foot that was still swinging when the actor
		# stopped is descending through the crossfade; it carries no weight yet.
		var landing := (walking or _terrain_active or _landing_from_stride) and _transition_remaining > 0.0 and _crossfade_airborne.has(side)
		var foot: Transform3D = current * _pose[_ids["Foot_" + side]]
		desired[side] = foot
		if walking and preserve_authored_roll:
			targets[side] = _terrain_target(side, _rolling_foot_target(side, u, stance, current, foot))
			continue
		# Phase the contact is counted at; below zero for a sole that came down
		# before its stance window, so that window's start does not re-capture it.
		var contact_u := u
		var touched_down := false
		if walking:
			# A foot that was in the air when the gait changed keeps following the
			# blend until it is down; capturing it now would hold it in mid-air.
			if landing:
				supported = false
				if landing_contact_tolerance >= 0.0 and _sole_down(side):
					# It is down: it bears from this frame on.
					_crossfade_airborne.erase(side)
					landing = false
					supported = true
					touched_down = true
					if u > stance:
						_early_landing[side] = true
			elif _transition_remaining <= 0.0:
				_crossfade_airborne.erase(side)
			if _early_landing.has(side):
				if u > stance and _sole_down(side):
					supported = true
					contact_u = u - 1.0
				else:
					# Its stance window has begun (the plain rule holds it now),
					# or the sole rose again before it: no longer an early landing.
					_early_landing.erase(side)
			if _liftoff_hold.has(side) and not supported:
				if _transition_remaining > 0.0 and _sole_down(side):
					supported = true
				else:
					_liftoff_hold.erase(side)
		var contact: Dictionary = _world_contacts.get(side, {})
		if supported:
			_world_swings.erase(side)
			if contact.is_empty() or (walking and contact_u + 0.00001 < float(contact.phase)):
				contact = {"transform": foot, "phase": contact_u}
			contact.phase = contact_u
			if touched_down:
				contact.landed = true
			if bool(contact.get("landed", false)):
				# Caught while the crossfade still carries the previous gait, the
				# sole can sit below or above its standing height: hold where it
				# stands on the ground, and let its height follow the clip.
				var standing_at: Transform3D = contact.transform
				standing_at.origin.y = foot.origin.y
				contact.transform = standing_at
			# Preserve only the correction made while this foot was planted.
			# Measuring it after lift-off would also cancel the first authored
			# swing displacement, introducing a frame-rate-dependent delay.
			contact.offset = Transform3D(contact.transform).origin - foot.origin
			_world_contacts[side] = contact
			var held: Transform3D = contact.transform
			if _landing_from_stride:
				# The first idle frame can still be a blended airborne foot.
				# Hold its bearing and let it descend until the idle pose settles.
				held.origin.y = minf(held.origin.y, foot.origin.y)
				if landing_contact_tolerance >= 0.0:
					# Marcus: the crossfade into his idle can dip the blended sole
					# 3-5 cm below its standing height. Held there, his next settling
					# step started under the ground and slid 2-6 cm before it rose
					# (10.12.2026). It descends to the ground, not into it.
					held.origin.y = maxf(held.origin.y, (current * skeleton.get_bone_global_rest(_ids["Foot_" + side])).origin.y)
				contact.transform = held
			if _terrain_active:
				# On sampled terrain the height comes from the current authored
				# foot plus the probed ground offset. A contact captured during a
				# crossfade can still contain last frame's terrain offset; holding
				# its height would apply that offset twice.
				held.origin.y = foot.origin.y
			targets[side] = _terrain_target(side, held)
		else:
			# Releasing a planted foot must not snap its world-locked rotation
			# to the now-turned body. Retain the real release transform and
			# dissipate its positional correction over the lifted swing arc.
			var swing: Dictionary = _world_swings.get(side,{})
			if swing.is_empty():
				var release: Transform3D = contact.get("transform",foot)
				swing = {"from":release,"offset":contact.get("offset",Vector3.ZERO),"phase":u}
				_world_swings[side] = swing
			var progress := clampf((u-float(swing.phase))/maxf(.0001,1.0-float(swing.phase)),0.0,1.0)
			var released: Transform3D = swing.from
			var stepping := released.interpolate_with(foot,smoothstep(0.0,1.0,progress))
			stepping.origin = foot.origin+Vector3(swing.offset)*(1.0-smoothstep(0.0,.65,progress))
			targets[side] = _terrain_target(side, stepping)
			_world_contacts.erase(side)
		_world_supported[side] = supported and not landing
	if _transition_remaining <= 0.0:
		_landing_from_stride = false
		if standing:
			_crossfade_airborne.clear()
	# A stationary actor turns with short alternating steps. Keeping both feet
	# glued through an arbitrarily large turn would cross the legs. These are
	# real lifted swing arcs, while the other foot remains at its saved contact.
	if standing:
		if _turn_step_side.is_empty():
			var largest := 0.0
			for side: String in ["L", "R"]:
				var anchor: Transform3D = targets[side]
				var wanted: Transform3D = _terrain_target(side, desired[side])
				var horizontal := Vector2(wanted.origin.x-anchor.origin.x, wanted.origin.z-anchor.origin.z).length()
				var turn := anchor.basis.orthonormalized().get_rotation_quaternion().angle_to(wanted.basis.orthonormalized().get_rotation_quaternion())
				var demand := maxf(horizontal / 0.09, turn / 0.32)
				if demand > 1.0 and demand > largest:
					largest = demand
					_turn_step_side = side
			if not _turn_step_side.is_empty():
				_turn_step_time = 0.0
				_turn_step_from = targets[_turn_step_side]
		if not _turn_step_side.is_empty():
			_turn_step_time += maxf(0.0, delta)
			var t := minf(1.0, _turn_step_time / 0.24)
			var wanted: Transform3D = _terrain_target(_turn_step_side, desired[_turn_step_side])
			var step := _turn_step_from.interpolate_with(wanted, smoothstep(0.0, 1.0, t))
			step.origin.y += sin(t * PI) * 0.065 * current.basis.get_scale().y
			targets[_turn_step_side] = step
			_world_supported[_turn_step_side] = t >= 1.0
			if t >= 1.0:
				_world_contacts[_turn_step_side] = {"transform": desired[_turn_step_side], "phase": phase}
				_turn_step_side = ""
	if surface_target.is_valid():
		for side: String in targets:
			targets[side] = surface_target.call(side, targets[side], world_foot_supported(side))
	# Lower the pelvis only as far as a saved contact requires. This keeps both
	# the upper and lower leg at their actual rest lengths during a hard stop.
	var lower_pelvis := 0.0
	var support_shift := Vector2.ZERO
	for side: String in targets:
		if walking and preserve_authored_roll and Transform3D(targets[side]).origin.distance_to(Transform3D(desired[side]).origin)<0.001:
			continue
		var target: Vector3 = local_from_world * Transform3D(targets[side]).origin
		var hip := _point("Thigh_" + side)
		var reach := _hip_to_knee(side) + _rest[_ids["Foot_" + side]].origin.length() - 0.001
		var horizontal := Vector2(target.x-hip.x, target.z-hip.z).length()
		var vertical := sqrt(maxf(0.0001, reach*reach-horizontal*horizontal))
		lower_pelvis = maxf(lower_pelvis, hip.y-target.y-vertical)
		if surface_target.is_valid() and world_foot_supported(side) and horizontal > 0.001:
			# When the downhill support foot trails the hip, shift a little weight towards it.
			# This affects only the visual pelvis. The capsule remains the movement authority.
			var drop := maxf(0.0, hip.y - target.y - 0.16)
			var reachable := sqrt(maxf(0.0, reach * reach - drop * drop))
			var needed := maxf(0.0, horizontal - reachable)
			if needed > support_shift.length():
				support_shift = Vector2(target.x - hip.x, target.z - hip.z).normalized() * needed
	if lower_pelvis > 0.0:
		var pelvis_pose: Transform3D = _pose[_ids.Pelvis]
		var weight_shift := Vector3(support_shift.x, 0.0, support_shift.y).limit_length(0.055)
		_place("Pelvis", pelvis_pose.basis, pelvis_pose.origin - Vector3.UP * minf(lower_pelvis, 0.16) + weight_shift)
		# Preserve the authored local upper body after its parent has moved.
		skeleton.force_update_all_bone_transforms()
		for bone in skeleton.get_bone_count():
			_pose[bone] = skeleton.get_bone_global_pose(bone)
	for side: String in targets:
		var world_target: Transform3D = targets[side]
		if walking and preserve_authored_roll and world_target.origin.distance_to(Transform3D(desired[side]).origin)<0.001 and lower_pelvis<=0.0 and world_target.basis.is_equal_approx(Transform3D(desired[side]).basis):
			continue
		var local_target := local_from_world * world_target
		# Keep the authored knee's bend plane. Forcing every imported rig to
		# the same model-space pole can flip a knee while its sole is already
		# at the correct contact, especially during a fast turning stride.
		var hip := _point("Thigh_"+side)
		var axis := (_pose[_ids["Foot_"+side]].origin-hip).normalized()
		var bend := _pose[_ids["Shin_"+side]].origin-hip
		bend -= axis*bend.dot(axis)
		bend = bend.normalized() if bend.length_squared()>.00000001 else Vector3.BACK
		if preserve_authored_roll:
			_leg_from_pose(side, local_target.origin, bend)
		else:
			_leg(side, local_target.origin, bend)
		_orient("Foot_" + side, local_target.basis)
	skeleton.force_update_all_bone_transforms()


## Lift one already solved foot straight up by world metres. The same
## two-bone solve keeps thigh and shin at rest length and the authored knee
## plane; the foot's world orientation, the pelvis and the body stay put.
func raise_foot(side: String, metres: float, preserve_authored_roll: bool = false) -> void:
	if not available or not is_finite(metres) or metres <= 0.0 or not skeleton.is_inside_tree():
		return
	skeleton.force_update_all_bone_transforms()
	for bone in skeleton.get_bone_count():
		_pose[bone] = skeleton.get_bone_global_pose(bone)
	var current := skeleton.global_transform
	var foot: Transform3D = _pose[_ids["Foot_" + side]]
	var target := current.affine_inverse() * (current * foot.origin + Vector3.UP * metres)
	var hip := _point("Thigh_" + side)
	var axis := (foot.origin - hip).normalized()
	var bend := _pose[_ids["Shin_" + side]].origin - hip
	bend -= axis * bend.dot(axis)
	bend = bend.normalized() if bend.length_squared() > .00000001 else Vector3.BACK
	if preserve_authored_roll:
		_leg_from_pose(side, target, bend)
	else:
		_leg(side, target, bend)
	_orient("Foot_" + side, foot.basis)
	skeleton.force_update_all_bone_transforms()


func gait_stride(action: String, metres_per_second: float, turn_rate: float = 0.0) -> float:
	# Tight curves require shorter, quicker steps. Retaining a straight-line
	# stride while the capsule turns 4.5 rad/s can put a locked ankle beyond
	# the real leg's reach; an IK clamp then looks like a sliding support foot.
	var curve_stride := lerpf(1.0, 0.68, smoothstep(0.35, 2.4, absf(turn_rate)))
	var captured := _gait_profile(action)
	if not captured.is_empty():
		return float(captured.stride_per_leg) * _leg_length * _gait_amount(action, metres_per_second) * curve_stride * _personal_stride
	return (1.04 if action == "march" else 2.0) * _height / 1.5 * _gait_amount(action, metres_per_second) * curve_stride * _personal_stride


static func _gait_profile(action: String) -> Dictionary:
	if not _shared_gaits_loaded:
		_shared_gaits_loaded = true
		if FileAccess.file_exists(SHARED_GAITS):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SHARED_GAITS))
			if parsed is Dictionary and int(parsed.get("schema", 0)) == 1:
				var clips: Dictionary = parsed.get("clips", {})
				for gait: String in ["march", "run"]:
					var data: Dictionary = clips.get(gait, {})
					var source: Array = data.get("samples", [])
					if source.size() < 3 or float(data.get("stride_per_leg", 0.0)) <= 0.0:
						continue
					var frames: Array[Dictionary] = []
					for sample: Dictionary in source:
						var frame := {}
						for joint: String in ["pelvis", "spine"]:
							var value: Array = sample[joint]
							frame[joint] = Quaternion(value[0], value[1], value[2], value[3]).normalized()
						for joint: String in ["upper_L", "lower_L", "upper_R", "lower_R"]:
							var value: Array = sample[joint]
							frame[joint] = Vector3(value[0], value[1], value[2]).normalized()
						frames.append(frame)
					_shared_gaits[gait] = {"stride_per_leg": data.stride_per_leg, "frames": frames}
	return _shared_gaits.get(action, {})


func _sample_gait(action: String, normalized: float) -> Dictionary:
	var profile := _gait_profile(action)
	if profile.is_empty():
		return {}
	var frames: Array = profile.frames
	var position := fposmod(normalized, 1.0) * float(frames.size() - 1)
	var index := mini(floori(position), frames.size() - 2)
	var blend := position - float(index)
	var first: Dictionary = frames[index]
	var second: Dictionary = frames[index + 1]
	var result := {}
	for joint: String in ["pelvis", "spine"]:
		result[joint] = Quaternion(first[joint]).slerp(second[joint], blend).normalized()
	for joint: String in ["upper_L", "lower_L", "upper_R", "lower_R"]:
		result[joint] = Vector3(first[joint]).lerp(second[joint], blend).normalized()
	return result


func _gait_amount(action: String, metres_per_second: float) -> float:
	if metres_per_second < 0.0:
		return 1.0
	return sqrt(clampf(metres_per_second / (3.8 if action == "run" else 1.45), 0.0, 1.0))


func locomotion(action: String, phase: float, metres_per_second: float, turn_rate: float = 0.0, curve_turn_rate: float = INF) -> void:
	if not available or not civilian:
		return
	_reset()
	var scale := _height / 1.5
	var walking := action in ["march", "run"]
	var running := action == "run"
	var cycle := fposmod(phase, 1.0)
	var wave := sin(cycle * TAU)
	var roll := sin(cycle * TAU * 2.0)
	var intensity := _gait_amount(action, metres_per_second) if walking else 0.0
	var captured := _sample_gait(action, cycle) if walking else {}
	# A posed review uses the clip's full gait when no live speed is supplied.
	if walking and metres_per_second < 0.0:
		intensity = 1.0
	# Standing is a grounded posture, not a frozen animation frame. The pelvis
	# shifts over the supporting legs while the head counterbalances the chest.
	var talking := action == "talk"
	var personal := (cycle + _style_phase) * TAU
	var weight_shift := sin(personal)
	var breath := sin(personal * 2.0)
	var gesture := (0.5 - 0.5 * cos(cycle * TAU)) if talking else 0.0
	var sway := (0.008 * wave if walking else (0.022 if talking else 0.016) * weight_shift) * scale
	var lift := ((-0.078 if running else -0.062) + 0.005 * cos(cycle * TAU * 2.0)) * scale * intensity
	var pelvis_basis := Basis(Vector3.UP, deg_to_rad(3.0 * wave * intensity)) * _global_rest[_ids.Pelvis].basis
	if not captured.is_empty():
		pelvis_basis = Basis(Quaternion.IDENTITY.slerp(captured.pelvis, intensity)) * _global_rest[_ids.Pelvis].basis
	if not walking:
		lift = (-0.018 + 0.004 * breath) * scale
		pelvis_basis = Basis(Vector3.FORWARD, deg_to_rad(1.8 * weight_shift)) * Basis(Vector3.UP, deg_to_rad(2.0 * weight_shift)) * _global_rest[_ids.Pelvis].basis
	_place("Pelvis", pelvis_basis, _pelvis + Vector3(sway, lift, 0))
	# A longer, anatomical stride needs room under the hip. Solve that room
	# from each actual femur/shin pair before aiming either leg, instead of
	# silently shortening an unreachable step (visible as sliding).
	var foot_targets := {}
	var lower_pelvis := 0.0
	for side: String in ["L", "R"]:
		var target: Vector3 = _feet[side]
		if walking:
			var u := fposmod(cycle + (0.0 if side == "R" else 0.5), 1.0)
			var stride := gait_stride(action, metres_per_second, curve_turn_rate if is_finite(curve_turn_rate) else turn_rate)
			var stance := 0.32 if running else 0.53
			if u < stance:
				target.z += (0.5 - u / stance) * stride * stance
			else:
				var swing := (u - stance) / (1.0 - stance)
				var t2 := swing * swing
				var t3 := t2 * swing
				# Hermite endpoint tangents retain the stance velocity at toe-off
				# and heel strike. Smoothstep previously stopped the local foot
				# dead at both ends while the collision body kept moving.
				target.z += stride * (stance * (3.0 * t2 - 2.0 * t3 - 0.5) - (1.0 - stance) * (2.0 * t3 - 3.0 * t2 + swing))
				target.y += pow(sin(swing * PI), 1.5) * (0.19 if running else 0.085) * scale
			target.x -= (1.0 if side == "L" else -1.0) * 0.018 * scale
		foot_targets[side] = target
		var hip := _point("Thigh_" + side)
		var reach := _hip_to_knee(side) + _rest[_ids["Foot_" + side]].origin.length() - 0.006
		var horizontal := Vector2(target.x - hip.x, target.z - hip.z).length()
		var vertical := sqrt(maxf(0.0001, reach * reach - horizontal * horizontal))
		lower_pelvis = maxf(lower_pelvis, hip.y - target.y - vertical)
	if lower_pelvis > 0.0:
		_place("Pelvis", pelvis_basis, _pose[_ids.Pelvis].origin - Vector3.UP * minf(lower_pelvis, 0.16 * scale))
	var lean := (4.0 if running else 1.0) * intensity
	var spine_basis := Basis(Vector3.RIGHT, deg_to_rad(lean)) * Basis(Vector3.UP, deg_to_rad(-5.0 * wave * intensity)) * Basis(Vector3.FORWARD, deg_to_rad(clampf(turn_rate, -2.0, 2.0) * 3.0 + roll * 0.6 * intensity)) * _global_rest[_ids.Spine].basis
	var head_basis := Basis(Vector3.UP, deg_to_rad(clampf(turn_rate, -2.0, 2.0) * 7.0)) * _global_rest[_ids.Head].basis
	if not captured.is_empty():
		spine_basis = Basis(Vector3.FORWARD, deg_to_rad(clampf(turn_rate, -2.0, 2.0) * 3.0)) * Basis(Quaternion.IDENTITY.slerp(captured.spine, intensity)) * _global_rest[_ids.Spine].basis
	if not walking:
		spine_basis = Basis(Vector3.RIGHT, deg_to_rad(0.7 * breath + 2.5 * gesture)) * Basis(Vector3.UP, deg_to_rad(-3.0 * weight_shift + 3.0 * gesture)) * Basis(Vector3.FORWARD, deg_to_rad(-1.6 * weight_shift)) * _global_rest[_ids.Spine].basis
		head_basis = Basis(Vector3.UP, deg_to_rad((8.0 if talking else 4.0) * sin(personal))) * Basis(Vector3.RIGHT, deg_to_rad(1.2 * breath + 4.0 * gesture)) * Basis(Vector3.FORWARD, deg_to_rad(-2.0 * weight_shift)) * _global_rest[_ids.Head].basis
	# Retargeted motion may add bounded local torso/head gestures. Feet,
	# pelvis and root translation still come exclusively from this solver.
	if external_gestures and not walking and action in ["idle","talk"]:
		spine_basis *= Basis(CC0Gestures.delta(action,"Spine",cycle))
		head_basis *= Basis(CC0Gestures.delta(action,"Head",cycle))
	_orient("Spine", spine_basis)
	_orient("Head", head_basis)
	for side: String in ["L", "R"]:
		var sign := 1.0 if side == "L" else -1.0
		var u := fposmod(cycle + (0.0 if side == "R" else 0.5), 1.0)
		_leg(side, foot_targets[side], Vector3.BACK)
		var arm_swing := -cos(u * TAU) * (0.24 if running else 0.13) * scale * intensity
		var shoulder := _point("Arm_" + side)
		var elbow := shoulder + Vector3(sign * 0.040, -0.201, arm_swing) * scale
		var wrist := elbow + Vector3(sign * 0.010, -0.201 if not running else -0.165, 0.026 + (0.09 if running else 0.0)) * scale
		if not captured.is_empty():
			# Captured directions, target lengths: a child or short-armed
			# craftswoman never inherits the adult source's bone translations.
			var neutral := Vector3(sign * 0.06, -1.0, 0.03).normalized()
			var upper_direction := neutral.lerp(captured["upper_" + side], intensity).normalized()
			var lower_direction := neutral.lerp(captured["lower_" + side], intensity).normalized()
			elbow = shoulder + upper_direction * _rest[_ids["Forearm_" + side]].origin.length()
			wrist = elbow + lower_direction * _rest[_ids["Hand_" + side]].origin.length()
		if talking:
			var primary := "L" if _style_phase < 0.5 else "R"
			var express := gesture * (1.0 if side == primary else 0.28)
			elbow += Vector3(sign * 0.045, 0.055, 0.085) * scale * express
			wrist += Vector3(sign * 0.045, 0.205, 0.185) * scale * express
		_arm(side, elbow, wrist)
		# The hand follows the forearm, with a small anatomically relaxed angle.
		var lower := _pose[_ids["Forearm_" + side]].basis
		var local_rest: Basis = _rest[_ids["Hand_" + side]].basis
		_orient("Hand_" + side, lower * local_rest)
	skeleton.force_update_all_bone_transforms()


func imported_ambient(action: String, phase: float) -> void:
	# Military and imported Meshy rigs retain their authored limbs, foot
	# contacts and attached props. Only subtle torso/head turns are supplied
	# here, in their real rest axes, without accumulating frame-to-frame.
	if not available or civilian or action not in ["idle", "talk"]:
		return
	var at := (fposmod(phase, 1.0) + _style_phase) * TAU
	var talking := action == "talk"
	var nod := (1.0 - cos(at * 2.0)) * 0.5
	_rest_turn("Spine", 1.8 * sin(at), 0.7 * sin(at * 2.0), 1.2 * sin(at))
	_rest_turn("Head", (7.0 if talking else 4.0) * sin(at), (3.5 if talking else 1.0) * nod, -1.6 * sin(at))
	skeleton.force_update_all_bone_transforms()


func imported_work(phase: float) -> void:
	# Legacy military rigs have idle/march/combat clips but no authored work
	# track. A real, bounded upper-body working cycle replaces the former
	# motionless idle fallback; legs and planted equipment feet are untouched.
	if not available:
		return
	var effort := sin(clampf(phase, 0.0, 1.0) * PI)
	effort *= effort
	_rest_turn("Spine", 0.0, 4.0 * effort, 0.0)
	_rest_turn("Head", 0.0, 5.0 * effort, 0.0)
	_rest_turn("Arm_R", 0.0, -18.0 * effort, -3.0 * effort)
	_rest_turn("Forearm_R", 0.0, -24.0 * effort, 0.0)
	_rest_turn("Hand_R", 0.0, 8.0 * effort, 0.0)
	skeleton.force_update_all_bone_transforms()


func _rest_turn(name: String, yaw: float, pitch: float, roll_angle: float) -> void:
	var bone: int = _ids[name]
	var global_basis := _global_rest[bone].basis.orthonormalized()
	var turn := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.FORWARD, deg_to_rad(roll_angle))
	var local_turn := global_basis.inverse() * turn * global_basis
	var rotation := _rest[bone].basis.get_rotation_quaternion() * local_turn.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, rotation.normalized())


func combat(technique: String, progress: float) -> void:
	if not available or not technique in TECHNIQUES:
		return
	_reset()
	var timing: Vector3 = TIMING[technique]
	var peak := (timing.x + timing.y * 0.50) / timing.z
	var at := clampf(progress, 0.0, 1.0)
	var extension := smoothstep(0.0, peak, at) if at <= peak else 1.0 - smoothstep(peak, 1.0, at)
	var prepare := sin(clampf(at / peak, 0.0, 1.0) * PI) if at < peak else 0.0
	# Raising relaxed hands into guard needs time of its own. The former
	# 12%-of-clip ramp snapped the forearms through >60 degrees in one frame
	# during short jabs. Guard is established before the contact window and
	# settles over the recovery; authoritative hit timings stay unchanged.
	var guard := smoothstep(0.0, 0.28, at) * (1.0 - smoothstep(0.72, 1.0, at))
	var scale := _height / 1.5
	var sign := 1.0 if technique.ends_with("left") else -1.0
	var twist := 0.0
	if technique.begins_with("hook"):
		twist = sign * lerpf(-18.0 * prepare, 32.0 * extension, extension)
	elif technique.begins_with("elbow"):
		# A compact horizontal elbow is driven by the trunk. The striking
		# hand stays folded beside the head; it never becomes a renamed jab.
		twist = -sign * (34.0 * extension - 12.0 * prepare)
	elif technique.begins_with("jab") or technique.begins_with("uppercut"):
		twist = sign * (16.0 * extension - 7.0 * prepare)
	elif technique == "side_kick":
		twist = 72.0 * extension
	var dip := -0.020 * guard - (0.045 * prepare if technique.begins_with("uppercut") else 0.0)
	var shift := Vector3(-sign * 0.020 * extension, dip, 0.020 * extension) * scale
	_place("Pelvis", Basis(Vector3.UP, deg_to_rad(twist * (0.8 if technique == "side_kick" else 0.35))) * _global_rest[_ids.Pelvis].basis, _pelvis + shift)
	var lean := 0.0
	if technique == "headbutt":
		lean = 22.0 * extension - 8.0 * prepare
	elif technique.ends_with("kick"):
		lean = -8.0 * extension
	_orient("Spine", Basis(Vector3.RIGHT, deg_to_rad(lean)) * Basis(Vector3.UP, deg_to_rad(twist)) * _global_rest[_ids.Spine].basis)
	_orient("Head", Basis(Vector3.RIGHT, deg_to_rad((18.0 if technique == "headbutt" else -3.0) * extension)) * _global_rest[_ids.Head].basis)
	for side: String in ["L", "R"]:
		var side_sign := 1.0 if side == "L" else -1.0
		var shoulder := _point("Arm_" + side)
		var relaxed_wrist := shoulder + Vector3(side_sign * 0.055, -0.403, 0.027) * scale
		var guarded_wrist := Vector3(side_sign * 0.14, _origin("Head").y - 0.07, 0.22) * scale
		# The scaled head height is already in model units.
		guarded_wrist.y = _origin("Head").y - 0.07 * scale
		if technique == "side_kick":
			guarded_wrist = guarded_wrist.rotated(Vector3.UP, deg_to_rad(twist))
		var wrist := relaxed_wrist.lerp(guarded_wrist, guard)
		var elbow := shoulder + Vector3(side_sign * 0.055, -0.20, 0.12 * guard) * scale
		if side_sign == sign and technique.begins_with("elbow"):
			# Define a folded arm using its actual two segment lengths. A wrist
			# target alone leaves the elbow's bend plane underdetermined near
			# the shoulder and can flip it or send the strike backwards.
			var upper_length: float = _rest[_ids["Forearm_" + side]].origin.length()
			var lower_length: float = _rest[_ids["Hand_" + side]].origin.length()
			var relaxed_elbow := _joint(shoulder, relaxed_wrist, upper_length, lower_length,
				Vector3(side_sign * 0.055, -0.20, 0.0))
			var upper_rest := (relaxed_elbow - shoulder).normalized()
			var lower_rest := (relaxed_wrist - relaxed_elbow).normalized()
			var upper_chamber := Vector3(side_sign * 0.96, -0.25, -0.08).normalized()
			var upper_strike := Vector3(-side_sign * 0.16, -0.05, 0.986).normalized()
			var lower_chamber := Vector3(-side_sign * 0.95, 0.18, 0.25).normalized()
			var lower_strike := Vector3(side_sign * 0.10, 0.28, -0.95).normalized()
			var upper_direction := upper_rest.slerp(upper_chamber.slerp(upper_strike, extension), guard).normalized()
			var lower_direction := lower_rest.slerp(lower_chamber.slerp(lower_strike, extension), guard).normalized()
			elbow = shoulder + upper_direction * upper_length
			wrist = elbow + lower_direction * lower_length
		if side_sign == sign and (technique.begins_with("jab") or technique.begins_with("hook") or technique.begins_with("uppercut")):
			if technique.begins_with("jab"):
				wrist = wrist.lerp(shoulder + Vector3(-side_sign * 0.035, -0.025, 0.405) * scale, extension)
				elbow = elbow.lerp(shoulder + Vector3(side_sign * 0.020, -0.030, 0.20) * scale, extension)
			elif technique.begins_with("hook"):
				var arc := lerpf(side_sign * 0.34, -side_sign * 0.13, extension)
				wrist = wrist.lerp(Vector3(arc, _origin("Head").y - 0.10, 0.30 * scale), guard)
				elbow = shoulder + Vector3(side_sign * 0.18, -0.025, 0.10 + 0.07 * extension) * scale
			else:
				wrist = wrist.lerp(shoulder + Vector3(-side_sign * 0.10, -0.17 + 0.30 * extension, 0.20 + 0.11 * extension) * scale, guard)
				elbow = shoulder + Vector3(side_sign * 0.055, -0.19, 0.04 + 0.09 * extension) * scale
		_arm(side, elbow, wrist)
		_aim("Hand_" + side, _pose[_ids["Forearm_" + side]].basis.y)
		var foot: Vector3 = _feet[side]
		# Weight transfer comes from pelvis/knee flexion. Sliding both soles
		# seven centimetres along the floor to enter guard was not a step.
		# The support feet remain fixed; only the authored kicking leg lifts.
		var bend := Vector3.BACK
		if technique.ends_with("kick") and side == "R":
			# The kicking foot leaves and re-enters its floor contact vertically.
			# Extending along a straight line from the rest contact slid the
			# landing sole about 2 cm over the floor inside the contact band.
			var reach := extension * smoothstep(0.03, 0.15, extension)
			if technique == "front_kick":
				foot += Vector3(0.02 * reach, 0.55 * extension + 0.15 * prepare, 0.57 * reach) * scale
			elif technique == "side_kick":
				foot += Vector3(-0.01 * reach, 0.65 * extension + 0.12 * prepare, 0.67 * reach) * scale
				bend = Vector3(-0.8, 0.0, 0.6)
			else:
				foot += Vector3(-0.04 * reach, 1.15 * extension, 0.63 * reach) * scale
		_leg(side, foot, bend)
		if technique.ends_with("kick") and side == "R":
			var angle := -55.0 if technique == "side_kick" else (-25.0 if technique == "front_kick" else 14.0)
			var pitch := extension * smoothstep(0.03, 0.15, extension)
			_orient("Foot_R", Basis(Vector3.RIGHT, deg_to_rad(angle * pitch)) * _global_rest[_ids.Foot_R].basis)
	skeleton.force_update_all_bone_transforms()


func armed_pose(action: String, progress: float, has_shield: bool) -> bool:
	# Presentation only. Existing authoritative attack/defence clocks still
	# determine damage, contact and stamina. Never award an item or a hit here.
	var guarding := action in SHIELD_GUARDS
	if not available or (not guarding and action not in ARMED_ATTACKS) or (guarding and not has_shield):
		return false
	if not is_finite(progress):
		return false
	_reset()
	var at := clampf(progress, 0.0, 1.0)
	var scale := _height / 1.5
	var brace := smoothstep(0.0, 0.13, at) * (1.0 - smoothstep(0.84, 1.0, at))
	var windup := sin(clampf(at / 0.30, 0.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.30, 0.56, at))
	var sweep := smoothstep(0.27, 0.56, at) * (1.0 - smoothstep(0.70, 1.0, at))
	var turn := float({"cut_inward":28.0, "cut_outward":-25.0, "thrust":12.0, "overhead":4.0, "turn_cut":48.0,
		"guard_front":0.0, "guard_high":0.0, "guard_low":0.0, "guard_left":12.0, "guard_right":-12.0}.get(action,0.0))
	var twist := turn * (brace if guarding else sweep - 0.55 * windup)
	var crouch := (0.065 if action == "guard_low" else 0.038) * brace
	_place("Pelvis", Basis(Vector3.UP, deg_to_rad(twist * 0.30)) * _global_rest[_ids.Pelvis].basis,
		_pelvis + Vector3(-0.012 * brace, -crouch, 0.012 * brace) * scale)
	_orient("Spine", Basis(Vector3.UP,deg_to_rad(twist)) * Basis(Vector3.RIGHT,deg_to_rad(4.0 * brace)) * _global_rest[_ids.Spine].basis)
	_orient("Head", Basis(Vector3.UP,deg_to_rad(twist * 0.18)) * _global_rest[_ids.Head].basis)
	# Targets are relative to the actual rig's shoulders. The same two-bone
	# solver clamps to each person's limb lengths and retains both support feet.
	var right := _point("Arm_R")
	var left := _point("Arm_L")
	var relaxed_r := Vector3(-0.055,-0.36,0.04)
	var ready_r := Vector3(-0.10,-0.22,0.16)
	var right_target := relaxed_r.lerp(ready_r,brace)
	var hand_yaw := 0.0
	var hand_pitch := 0.0
	if not guarding:
		var chamber := Vector3(-0.24,-0.10,-0.07)
		var contact := Vector3(0.17,-0.09,0.28)
		var follow := Vector3(0.12,-0.20,0.13)
		match action:
			"cut_outward":
				chamber = Vector3(0.12,-0.11,0.22)
				contact = Vector3(-0.28,-0.09,0.22)
				follow = Vector3(-0.20,-0.21,0.08)
			"thrust":
				chamber = Vector3(-0.10,-0.20,-0.04)
				contact = Vector3(-0.01,-0.05,0.38)
				follow = Vector3(-0.06,-0.16,0.27)
			"overhead":
				chamber = Vector3(-0.08,0.19,0.04)
				contact = Vector3(-0.02,-0.08,0.33)
				follow = Vector3(-0.07,-0.28,0.21)
			"turn_cut":
				chamber = Vector3(-0.26,-0.13,-0.08)
				contact = Vector3(0.20,-0.06,0.25)
				follow = Vector3(0.15,-0.19,0.12)
		right_target = _armed_arc(relaxed_r,chamber,contact,follow,at)
		hand_yaw = twist * 0.75
		hand_pitch = (-35.0 * windup + 22.0 * sweep) if action == "overhead" else -12.0 * sweep
	_arm("R",right + Vector3(-0.15,-0.16,0.06)*scale,right + right_target*scale)
	_orient("Hand_R",Basis(Vector3.UP,deg_to_rad(hand_yaw))*Basis(Vector3.RIGHT,deg_to_rad(hand_pitch))*_global_rest[_ids.Hand_R].basis)
	var relaxed_l := Vector3(0.055,-0.36,0.04)
	var guard_l := Vector3(-0.11,-0.18,0.25) if has_shield else Vector3(0.07,-0.19,0.14)
	var shield_yaw := 0.0
	var shield_pitch := 0.0
	match action:
		"guard_high":
			guard_l = Vector3(-0.10,0.07,0.24)
			shield_pitch = -18.0
		"guard_low":
			guard_l = Vector3(-0.09,-0.34,0.20)
			shield_pitch = 18.0
		"guard_left":
			guard_l = Vector3(0.17,-0.13,0.23)
			shield_yaw = 25.0
		"guard_right":
			guard_l = Vector3(-0.24,-0.13,0.25)
			shield_yaw = -25.0
	_arm("L",left + Vector3(0.13,-0.17,0.04)*scale,left + relaxed_l.lerp(guard_l,brace)*scale)
	_orient("Hand_L",Basis(Vector3.UP,deg_to_rad(shield_yaw*brace))*Basis(Vector3.RIGHT,deg_to_rad(shield_pitch*brace))*_global_rest[_ids.Hand_L].basis)
	for side: String in ["L","R"]:
		_leg(side,_feet[side],Vector3.BACK)
	skeleton.force_update_all_bone_transforms()
	return true


func _armed_arc(start: Vector3, chamber: Vector3, contact: Vector3, follow: Vector3, phase: float) -> Vector3:
	# Continuous, ease-in/ease-out key pose interpolation; no frame teleport.
	if phase < 0.30:
		return start.lerp(chamber,smoothstep(0.0,0.30,phase))
	if phase < 0.56:
		return chamber.lerp(contact,smoothstep(0.30,0.56,phase))
	if phase < 0.72:
		return contact.lerp(follow,smoothstep(0.56,0.72,phase))
	return follow.lerp(start,smoothstep(0.72,1.0,phase))


func _blend_transition() -> void:
	if _transition_remaining <= 0.0:
		return
	var weight := smoothstep(0.0, 1.0, 1.0 - _transition_remaining / _transition_duration)
	# A frozen outgoing pose suppresses the swing velocity on every walk/run
	# switch, even when both clips have the same normalized contact phase.
	# Locomotion instead carries the *difference* from its first destination
	# pose. The destination keeps advancing; only that residual fades away.
	# Other actions retain the established pose crossfade and combat timing.
	if _transition_follows_motion and not _transition_offsets_ready:
		for bone in skeleton.get_bone_count():
			_transition_position_offsets.append(_transition_positions[bone] - skeleton.get_bone_pose_position(bone))
			_transition_rotation_offsets.append((_transition_rotations[bone] * skeleton.get_bone_pose_rotation(bone).inverse()).normalized())
		_transition_offsets_ready = true
	for bone in skeleton.get_bone_count():
		if _transition_follows_motion:
			var rotation := _transition_rotation_offsets[bone].slerp(Quaternion.IDENTITY, weight) * skeleton.get_bone_pose_rotation(bone)
			skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone) + _transition_position_offsets[bone] * (1.0 - weight))
			skeleton.set_bone_pose_rotation(bone, rotation.normalized())
		else:
			skeleton.set_bone_pose_position(bone, _transition_positions[bone].lerp(skeleton.get_bone_pose_position(bone), weight))
			skeleton.set_bone_pose_rotation(bone, _transition_rotations[bone].slerp(skeleton.get_bone_pose_rotation(bone), weight))
	skeleton.force_update_all_bone_transforms()


func blend_transition() -> void:
	# The actor calls this after its final pose owner (imported work/attack,
	# military idle or procedural locomotion). Otherwise entering a raw work
	# clip bypasses the captured transition and visibly teleports the limbs.
	if available:
		_blend_transition()


## Carrying is a local two-bone presentation overlay, not a replacement
## locomotion clip. The spine, root, legs and authored arm lengths stay intact.
func carry_left(weight: float = 1.0) -> void:
	if not available or not is_instance_valid(skeleton):
		return
	weight = clampf(weight, 0.0, 1.0)
	if weight <= 0.0:
		return
	for name: String in ["Arm_L","Forearm_L","Hand_L"]:
		if not _ids.has(name):
			return
	var arm: int = _ids.Arm_L
	var fore: int = _ids.Forearm_L
	var hand: int = _ids.Hand_L
	skeleton.force_update_all_bone_transforms()
	var authored := {arm: skeleton.get_bone_pose_rotation(arm), fore: skeleton.get_bone_pose_rotation(fore), hand: skeleton.get_bone_pose_rotation(hand)}
	var shoulder := skeleton.get_bone_global_pose(arm).origin
	var upper := _rest[fore].origin.length()
	var lower := _rest[hand].origin.length()
	var reach := upper+lower
	if reach < .05 or not is_finite(reach):
		return
	var side := 1.0 if _global_rest[arm].origin.x >= 0.0 else -1.0
	# Both imported character families face +Z in skeleton rest space.
	var wrist := shoulder+Vector3(side*.10,-.60,.47)*reach
	var elbow := _joint(shoulder,wrist,upper,lower,Vector3(side*.7,-1.0,-.2))
	_aim_live_segment(arm,fore,elbow-shoulder)
	_aim_live_segment(fore,hand,wrist-skeleton.get_bone_global_pose(fore).origin)
	# An upright jug requires a wrist orientation independent of arm swing.
	var parent_basis := skeleton.get_bone_global_pose(fore).basis.orthonormalized()
	var upright := _global_rest[hand].basis.orthonormalized()
	skeleton.set_bone_pose_rotation(hand,(parent_basis.inverse()*upright).get_rotation_quaternion())
	if weight < 1.0:
		# Picking up or setting down the jug eases the arm between the
		# authored swing and the carry hold instead of snapping in one frame.
		for bone: int in [arm, fore, hand]:
			skeleton.set_bone_pose_rotation(bone, authored[bone].slerp(skeleton.get_bone_pose_rotation(bone), weight))
	skeleton.force_update_all_bone_transforms()


## Target a wrist in world metres without changing the imported bone lengths.
## Returns residual distance; unreachable contacts are not claimed to be exact.
func reach_world_wrist(side: String, target: Vector3, world_basis: Basis, weight: float = 1.0) -> float:
	if not available or not is_instance_valid(skeleton) or not target.is_finite():
		return INF
	var arm: int = _ids["Arm_"+side]
	var fore: int = _ids["Forearm_"+side]
	var hand: int = _ids["Hand_"+side]
	skeleton.force_update_all_bone_transforms()
	var shoulder := skeleton.get_bone_global_pose(arm).origin
	var blend := clampf(weight,0.0,1.0)
	var current_hand := skeleton.get_bone_global_pose(hand)
	var wrist := current_hand.origin.lerp(skeleton.to_local(target),blend)
	var upper := _rest[fore].origin.length()
	var lower := _rest[hand].origin.length()
	if upper+lower < .05:
		return INF
	var axis := wrist-shoulder
	if axis.length() < .001:
		axis = Vector3.BACK*.001
	var distance := clampf(axis.length(),absf(upper-lower)+.001,upper+lower-.001)
	var reachable := shoulder+axis.normalized()*distance
	var sign_side := 1.0 if _global_rest[arm].origin.x>=0.0 else -1.0
	var elbow := _joint(shoulder,reachable,upper,lower,Vector3(sign_side*.8,-1.0,-.2))
	_aim_live_segment(arm,fore,elbow-shoulder)
	_aim_live_segment(fore,hand,reachable-skeleton.get_bone_global_pose(fore).origin)
	var local_basis := skeleton.global_basis.orthonormalized().inverse()*world_basis.orthonormalized()*_global_rest[hand].basis.orthonormalized()
	local_basis = Basis(current_hand.basis.orthonormalized().get_rotation_quaternion().slerp(local_basis.get_rotation_quaternion(),blend))
	var parent_basis := skeleton.get_bone_global_pose(fore).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(hand,(parent_basis.inverse()*local_basis).get_rotation_quaternion())
	skeleton.force_update_all_bone_transforms()
	return skeleton.to_global(skeleton.get_bone_global_pose(hand).origin).distance_to(target)


## The well reach bends the existing spine at its joint. It never stretches
## the torso, shifts the collision body or moves the supporting leg chain.
func water_upper_body(lean_degrees: float) -> void:
	if not available or not is_instance_valid(skeleton) or not is_finite(lean_degrees):
		return
	var spine: int = _ids.Spine
	var parent := skeleton.get_bone_parent(spine)
	skeleton.force_update_all_bone_transforms()
	var pose := skeleton.get_bone_global_pose(spine)
	var leaned := Basis(Vector3.RIGHT,deg_to_rad(clampf(lean_degrees,0.0,72.0)))*pose.basis.orthonormalized()
	if parent >= 0:
		leaned = skeleton.get_bone_global_pose(parent).basis.orthonormalized().inverse()*leaned
	skeleton.set_bone_pose_rotation(spine,leaned.get_rotation_quaternion())
	skeleton.force_update_all_bone_transforms()


func _aim_live_segment(bone: int,child: int,toward: Vector3) -> void:
	var current := skeleton.get_bone_global_pose(bone)
	var segment := skeleton.get_bone_global_pose(child).origin-current.origin
	if segment.length_squared() < .000001 or toward.length_squared() < .000001:
		return
	var rotation := Quaternion(segment.normalized(),toward.normalized())
	var basis := Basis(rotation)*current.basis.orthonormalized()
	var parent := skeleton.get_bone_parent(bone)
	if parent >= 0:
		basis = skeleton.get_bone_global_pose(parent).basis.orthonormalized().inverse()*basis
	skeleton.set_bone_pose_rotation(bone,basis.get_rotation_quaternion())
	skeleton.force_update_all_bone_transforms()


func _reset() -> void:
	for bone in _rest.size():
		skeleton.set_bone_pose_position(bone, _rest[bone].origin)
		skeleton.set_bone_pose_rotation(bone, _rest[bone].basis.get_rotation_quaternion())
		skeleton.set_bone_pose_scale(bone, Vector3.ONE)
		_pose[bone] = _global_rest[bone]


func _origin(name: String) -> Vector3:
	return _global_rest[_ids[name]].origin


func _point(name: String) -> Vector3:
	var bone: int = _ids[name]
	var parent := _parent[bone]
	return _pose[parent] * _rest[bone].origin if parent >= 0 else _rest[bone].origin


func _place(name: String, basis: Basis, point: Vector3) -> void:
	var bone: int = _ids[name]
	var parent := _parent[bone]
	var transform := Transform3D(basis.orthonormalized(), point)
	var local := _pose[parent].affine_inverse() * transform if parent >= 0 else transform
	skeleton.set_bone_pose_position(bone, local.origin)
	skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())
	_pose[bone] = transform


func _orient(name: String, basis: Basis) -> void:
	_place(name, basis, _point(name))


func _aim(name: String, toward: Vector3, child: String = "") -> void:
	var source: Basis = _global_rest[_ids[name]].basis
	var direction := toward.normalized()
	if direction.length_squared() < 0.5:
		return
	# Imported rigs need not place their next joint on local +Y.
	# Align the actual rest segment, not an assumed bone axis. End
	# effectors with no anatomical child retain their authored Y convention.
	var rest_axis := source.y.normalized()
	if not child.is_empty():
		var child_rest: Transform3D = _rest[_ids[child]]
		var segment := source * child_rest.origin
		if _parent[_ids[child]] != _ids[name]:
			segment = _origin(child) - _origin(name)
		if segment.length_squared() > 0.00000001:
			rest_axis = segment.normalized()
	_orient(name, Basis(Quaternion(rest_axis, direction)) * source)


func _arm(side: String, elbow: Vector3, wrist: Vector3) -> void:
	# Solve lengths first; aiming independently would visually stretch a punch.
	var shoulder := _point("Arm_" + side)
	var upper := _rest[_ids["Forearm_" + side]].origin.length()
	var lower := _rest[_ids["Hand_" + side]].origin.length()
	var solved := _joint(shoulder, wrist, upper, lower, elbow - shoulder)
	_aim("Arm_" + side, solved - shoulder, "Forearm_" + side)
	_aim("Forearm_" + side, wrist - _point("Forearm_" + side), "Hand_" + side)


func _leg(side: String, foot: Vector3, bend: Vector3) -> void:
	var hip := _point("Thigh_" + side)
	var upper := _hip_to_knee(side)
	var lower := _rest[_ids["Foot_" + side]].origin.length()
	var knee := _joint(hip, foot, upper, lower, bend)
	_aim("Thigh_" + side, knee - hip, "Shin_" + side)
	_follow_to_knee(side)
	_aim("Shin_" + side, foot - _point("Shin_" + side), "Foot_" + side)
	_orient("Foot_" + side, _global_rest[_ids["Foot_" + side]].basis)


func _leg_from_pose(side: String, foot: Vector3, bend: Vector3) -> void:
	# Imported motion contains twist around the long axis as well as a joint
	# direction. Rebuilding from rest with _aim loses that twist even when the
	# requested foot is already correct, visibly tearing the weighted tunic.
	var hip_pose: Transform3D = _pose[_ids["Thigh_" + side]]
	var shin_pose: Transform3D = _pose[_ids["Shin_" + side]]
	var foot_pose: Transform3D = _pose[_ids["Foot_" + side]]
	var upper := _hip_to_knee(side)
	var lower := _rest[_ids["Foot_" + side]].origin.length()
	var knee := _joint(hip_pose.origin, foot, upper, lower, bend)
	var original_upper := (shin_pose.origin - hip_pose.origin).normalized()
	var original_lower := (foot_pose.origin - shin_pose.origin).normalized()
	var upper_swing := Quaternion(original_upper, (knee - hip_pose.origin).normalized())
	_orient("Thigh_" + side, Basis(upper_swing) * hip_pose.basis)
	_follow_to_knee(side)
	var lower_swing := Quaternion(original_lower, (foot - _point("Shin_" + side)).normalized())
	_orient("Shin_" + side, Basis(lower_swing) * shin_pose.basis)
	_orient("Foot_" + side, foot_pose.basis)


## Hip to knee at rest. Most rigs hang the shin straight under the thigh;
## the legionary's own Meshy rig (combat_legionary) hangs it under a helper
## bone (Bone_008), 0.163 m from the knee where the thigh is 0.392 m long.
## The shin's own offset then measured the helper, not the thigh, and the
## planted feet pulled his legs into a split (11.12.2026).
func _hip_to_knee(side: String) -> float:
	var shin: int = _ids["Shin_" + side]
	var thigh: int = _ids["Thigh_" + side]
	if _parent[shin] == thigh:
		return _rest[shin].origin.length()
	return (_global_rest[shin].origin - _global_rest[thigh].origin).length()


## After the thigh turned, carry any helper bone between thigh and shin
## along with it (its own local pose kept), so the knee is read where the
## turned thigh put it. No helper bone: nothing to do.
func _follow_to_knee(side: String) -> void:
	var thigh: int = _ids["Thigh_" + side]
	var chain: Array[int] = []
	var bone: int = _parent[_ids["Shin_" + side]]
	while bone >= 0 and bone != thigh:
		chain.push_front(bone)
		bone = _parent[bone]
	if bone != thigh:
		return
	for between: int in chain:
		_pose[between] = _pose[_parent[between]] * skeleton.get_bone_pose(between)


func _joint(start: Vector3, finish: Vector3, upper: float, lower: float, bend: Vector3) -> Vector3:
	var delta := finish - start
	var distance := clampf(delta.length(), absf(upper - lower) + 0.0001, upper + lower - 0.0001)
	# Coincident endpoints still need a finite, nonzero solve axis.
	var direction := delta.normalized() if delta.length_squared() > 0.000000000001 else Vector3.BACK
	var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var normal := bend - direction * bend.dot(direction)
	if normal.length_squared() < 0.0001:
		# Choose the least-aligned cardinal axis; a fixed RIGHT fallback
		# degenerates for a horizontal +X/-X limb with a parallel pole.
		var axis := Vector3.RIGHT
		if absf(direction.y) < absf(direction.x):
			axis = Vector3.UP
		if absf(direction.z) < absf(direction.dot(axis)):
			axis = Vector3.BACK
		normal = axis - direction * direction.dot(axis)
	return start + direction * along + normal.normalized() * sqrt(maxf(0.0, upper * upper - along * along))
