extends SceneTree
## Original imported rigs, final native poses and independently observed skin.
## This focused regression does not replace the full motion or device gate.
const Factory = preload("res://scripts/character_core/meshy_core_adapter.gd")
const SkinMeasurement = preload("res://tests/motion_skin_measurement.gd")
const DT: float = 1.0/60.0
const FAMILIES: Array[String] = ["frontier_legionary","unit_legacy_gladiator",
	"unit_legacy_mail_soldier","unit_legacy_roman_legionary_segmentata"]
## Existing tools/motion_quality_gate.py human and rig limits, unchanged.
const MAX_SLIP_M: float = 0.015
const MAX_PENETRATION_M: float = 0.01
const MAX_LINEAR_M_S: float = 12.0
const MAX_ANGULAR_DEG_S: float = 2400.0
const MAX_SEGMENT_ERROR_M: float = 0.005
## Existing meshy_character_core_test.gd target/ankle tolerance.
const MAX_ANKLE_TARGET_ERROR_M: float = 0.04
const NEAR_GROUND_BAND_M: float = 0.02
const MIN_SUPPORT_FRAMES: int = 6
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var _receipt: String = "user://core_contact_test.json"
var _family_filter: String = ""
var _lod_filter: int = -1
var _label: String = "setup"
var _negative_done: bool = false


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("CORE_CONTACT_FAIL isolated-test environment required")
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--receipt="): _receipt = argument.trim_prefix("--receipt=")
		elif argument.begins_with("--family="): _family_filter = argument.trim_prefix("--family=")
		elif argument.begins_with("--lod="): _lod_filter = int(argument.trim_prefix("--lod="))
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		var failure: String = _label+": "+label
		failures.append(failure)
		printerr("CORE_CONTACT_FAIL ",failure)
	return ok


func _floor(stage: Node3D) -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.position.y = -0.1
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(200.0,0.2,200.0)
	collider.shape = shape
	ground.add_child(collider)
	stage.add_child(ground)


func _pose(actor: CharacterCore) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var rig: Skeleton3D = actor.get_character_skeleton()
	for bone: int in range(rig.get_bone_count()): result.append(rig.get_bone_global_pose(bone))
	return result


func _statistics(phase: String) -> Dictionary:
	return {"phase":phase,"frames":0,"finite":true,"max_linear_speed_m_s":0.0,
		"max_angular_speed_deg_s":0.0,"max_segment_error_m":0.0,"max_sole_penetration_m":0.0,"min_observed_sole_m":INF,
		"max_locked_support_slip_m":0.0,"max_geometric_support_slip_m":0.0,"max_near_ground_slip_m":0.0,
		"max_locked_goal_error_m":0.0,"max_native_receipt_error_m":0.0,"max_pre_ik_sole_receipt_error_m":0.0,"max_final_sole_receipt_error_m":0.0,"release_events":[0,0],"max_swing_basis_error_deg":0.0,
		"skin_edge_violations":0,"both_feet_clear_frames":0,"walking_both_feet_clear_frames":0,"max_body_speed_m_s":0.0,"max_root_step_m":0.0,
		"geometric_support_frames":[0,0],"locked_support_frames":[0,0],"near_ground_frames":[0,0],
		"support_streak":[0,0],"longest_support_streak":[0,0],"actual_swing_frames":[0,0],
		"min_actual_sole_m":[INF,INF],"max_actual_sole_m":[-INF,-INF],
		"max_actual_swing_clearance_m":[0.0,0.0],"raw_first_pose_delta_m":0.0,
		"raw_first_pose_delta_deg":0.0,"first_physical_root_step_m":0.0,"witnesses":{}}


func _vector(value: Vector3) -> Array[float]:
	return [value.x,value.y,value.z]


func _foot_witness(actor: CharacterCore, state: Dictionary, stats: Dictionary, side: int) -> Dictionary:
	var contact: Dictionary = actor.get_foot_contact(side)
	var local: Vector3 = actor.to_local(contact.animated_ankle)
	var previous: Vector3 = state.raw_previous[side] if state.raw_previous.size()==2 else local
	var feet: Node3D = actor.get_node("FootPlacement") as Node3D
	var leg: RefCounted = feet.get("_legs")[side]
	var tree: AnimationTree = actor.get_animation_tree()
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/Base/playback") as AnimationNodeStateMachinePlayback
	var clocks: Dictionary = {}
	for property: Dictionary in tree.get_property_list():
		var path: String = String(property.name)
		if path.begins_with("parameters/Base/Locomotion/") and (path.ends_with("current_position") or path.ends_with("current_length")):
			clocks[path] = tree.get(path)
	var blend: Vector2 = tree.get("parameters/Base/Locomotion/blend_position")
	return {"phase":stats.phase,"phase_frame":int(stats.frames)+1,"observed_frame":state.frame,
		"side":side,"animated_hip":_vector(leg.get("animated_hip")),"max_reach_m":contact.max_reach,
		"authored_skin_low_m":state.get("authored_skin_low",[null,null])[side],
		"cached_authored_sole_low_m":contact.get("authored_sole_world_min_y",null),
		"cached_authored_sole_lift_m":contact.get("authored_sole_lift",null),
		"solved_sole_clearance_m":contact.get("solved_sole_clearance_m",null),"release_pending":contact.get("release_pending",false),
		"recovery_lift_m":contact.get("recovery_lift_m",0.0),"recovery_requested":contact.get("recovery_requested",false),
		"authored_pose_receipt_error_m":state.get("authored_pose_receipt_error",[null,null])[side],
		"measured_bind_sole_offset_m":contact.get("sole_offset",0.0),
		"body":_vector(actor.global_position),"body_speed_m_s":actor.get_planar_speed(),"motion_state":actor.get_motion_state(),
		"pelvis_offset_m":actor.get_pelvis_offset(),"locked":contact.locked,"grounded":contact.grounded,
		"raw_local":_vector(local),"raw_forward_velocity_m_s":(local-previous).dot(Vector3.FORWARD)/DT,
		"authored_lift_m":maxf(0.0,local.y-float(contact.ankle_height)),
		"animated_ankle":_vector(contact.animated_ankle),"desired_target":_vector(contact.desired_target),
		"target":_vector(contact.target),"solved_ankle":_vector(contact.solved_ankle),
		"release_offset":_vector(leg.get("release_offset")),"last_lock_point":_vector(leg.get("lock_point")),
		"base_state":String(playback.get_current_node()),"base_time":playback.get_current_play_position(),
		"base_length":playback.get_current_length(),"blend_position":[blend.x,blend.y],"clip_clocks":clocks}


func _support_witness(actor: CharacterCore, state: Dictionary, stats: Dictionary, key: int,
		point: Vector3, anchor: Vector3) -> Dictionary:
	var witness: Dictionary = _foot_witness(actor,state,stats,key%2)
	witness.merge({"key":key,"surface_ordinal":key>>32,"vertex":(key&0xFFFFFFFF)>>1,
		"point":_vector(point),"anchor":_vector(anchor),"sole_height_m":point.y})
	return witness


func _sole_lows(skin: RefCounted) -> Array[float]:
	var result: Array[float] = [INF,INF]
	for surface: Dictionary in skin.surfaces:
		if not surface.has("_contact_test_indices"):
			var indices: Array[PackedInt32Array] = [PackedInt32Array(),PackedInt32Array()]
			var feet: PackedInt32Array = surface.feet
			for vertex: int in range(feet.size()):
				if feet[vertex] in [1,2]: indices[feet[vertex]-1].append(vertex)
			surface["_contact_test_indices"] = indices
		var rig: Skeleton3D = surface.rig as Skeleton3D
		var world: PackedVector3Array = rig.global_transform*(surface.last_posed as PackedVector3Array)
		for side: int in [0,1]:
			for vertex: int in surface._contact_test_indices[side]:
				result[side] = minf(result[side],world[vertex].y)
	return result


func _skin_sample(actor: CharacterCore, skin: RefCounted, state: Dictionary, stats: Dictionary) -> void:
	var measured: Dictionary = skin.sample()
	stats.finite = bool(stats.finite) and bool(measured.finite)
	stats.skin_edge_violations += int(measured.skin_edge_violations)
	if not measured.worst_skin_edge.is_empty():
		var previous: Dictionary = stats.witnesses.get("skin_edge",{}).get("edge",{})
		if float(measured.worst_skin_edge.excess_m)>float(previous.get("excess_m",-1.0)):
			stats.witnesses["skin_edge"] = {"observed_frame":state.frame,"phase_frame":int(stats.frames)+1,
				"edge":measured.worst_skin_edge.duplicate(true),"pre_ik_edge":state.get("authored_skin_edge",{}).duplicate(true),
				"feet":[_foot_witness(actor,state,stats,0),_foot_witness(actor,state,stats,1)]}
	if measured.max_sole_penetration_m == null:
		stats.finite = false
	else:
		stats.max_sole_penetration_m = maxf(float(stats.max_sole_penetration_m),float(measured.max_sole_penetration_m))
		stats.min_observed_sole_m = minf(float(stats.min_observed_sole_m),float(measured.lowest_sole_m))
	var next_near: Dictionary = {}
	var next_support: Dictionary = {}
	var next_locked: Dictionary = {}
	var near_hits: Array[bool] = [false,false]
	var support_hits: Array[bool] = [false,false]
	var locked_hits: Array[bool] = [false,false]
	for key: int in measured.contact_points:
		var side: int = key%2
		var point: Vector3 = measured.contact_points[key]
		var near_anchor: Vector3 = state.near.get(key,point)
		next_near[key] = near_anchor
		near_hits[side] = true
		var near_slip: float = Vector2(point.x-near_anchor.x,point.z-near_anchor.z).length()
		if near_slip > float(stats.max_near_ground_slip_m):
			stats.witnesses["near_ground"] = _support_witness(actor,state,stats,key,point,near_anchor)
		stats.max_near_ground_slip_m = maxf(float(stats.max_near_ground_slip_m),near_slip)
		# The constructed collision box has its real top at y=0. This group
		# is independent of production grounded/locked flags. Its positive
		# separation tolerance is the existing body's physical safe margin.
		if point.y <= actor.safe_margin:
			var support_anchor: Vector3 = state.support.get(key,point)
			next_support[key] = support_anchor
			support_hits[side] = true
			var support_slip: float = Vector2(point.x-support_anchor.x,point.z-support_anchor.z).length()
			if support_slip > float(stats.max_geometric_support_slip_m):
				stats.witnesses["geometric_support"] = _support_witness(actor,state,stats,key,point,support_anchor)
			stats.max_geometric_support_slip_m = maxf(float(stats.max_geometric_support_slip_m),support_slip)
		var contact: Dictionary = actor.get_foot_contact(side)
		if bool(contact.grounded) and bool(contact.locked):
			var locked_anchor: Vector3 = state.locked.get(key,point)
			next_locked[key] = locked_anchor
			locked_hits[side] = true
			stats.max_locked_support_slip_m = maxf(float(stats.max_locked_support_slip_m),Vector2(point.x-locked_anchor.x,point.z-locked_anchor.z).length())
	if not support_hits[0] and not support_hits[1]:
		stats.both_feet_clear_frames += 1
		if actor.get_motion_state() in [CharacterCore.Gait.IDLE,CharacterCore.Gait.WALK,CharacterCore.Gait.TURN]:
			stats.walking_both_feet_clear_frames += 1
	state.near = next_near
	state.support = next_support
	state.locked = next_locked
	var lows: Array[float] = _sole_lows(skin)
	state["last_final_sole_lows"] = lows
	state["last_native_locked"] = [bool(actor.get_foot_contact(0).locked),bool(actor.get_foot_contact(1).locked)]
	state.raw_previous = []
	for side: int in [0,1]:
		state.raw_previous.append(actor.to_local(actor.get_foot_contact(side).animated_ankle))
		var contact: Dictionary = actor.get_foot_contact(side)
		if bool(contact.grounded):
			var surface_point: Vector3 = contact.surface_point
			var actual_clearance: float = lows[side]-surface_point.y
			stats.max_final_sole_receipt_error_m = maxf(float(stats.max_final_sole_receipt_error_m),absf(actual_clearance-float(contact.get("solved_sole_clearance_m",INF))))
		stats.min_actual_sole_m[side] = minf(float(stats.min_actual_sole_m[side]),lows[side])
		stats.max_actual_sole_m[side] = maxf(float(stats.max_actual_sole_m[side]),lows[side])
		stats.near_ground_frames[side] += int(near_hits[side])
		stats.geometric_support_frames[side] += int(support_hits[side])
		stats.locked_support_frames[side] += int(locked_hits[side])
		stats.support_streak[side] = int(stats.support_streak[side])+1 if support_hits[side] else 0
		stats.longest_support_streak[side] = maxi(int(stats.longest_support_streak[side]),int(stats.support_streak[side]))
		if not bool(actor.get_foot_contact(side).locked):
			stats.max_actual_swing_clearance_m[side] = maxf(float(stats.max_actual_swing_clearance_m[side]),lows[side])
			stats.actual_swing_frames[side] += int(lows[side]>NEAR_GROUND_BAND_M)


func _tick(actor: CharacterCore, skin: RefCounted, state: Dictionary, stats: Dictionary) -> bool:
	await physics_frame
	var before: Vector3 = actor.global_position
	if not _check(actor.advance_external_tick(DT),"one accepted external physics tick"):
		return false
	var rig: Skeleton3D = actor.get_character_skeleton()
	var authored: Array[Basis] = []
	for name: String in ["Foot_L","Foot_R"]:
		authored.append(rig.global_basis.orthonormalized()*rig.get_bone_global_pose(rig.find_bone(name)).basis)
	var source_pose_errors: Array[float] = []
	for side: int in [0,1]:
		var foot: int = rig.find_bone("Foot_L" if side==0 else "Foot_R")
		source_pose_errors.append((rig.global_transform*rig.get_bone_global_pose(foot)).origin.distance_to(actor.get_foot_contact(side).animated_ankle))
	var authored_measurement: Dictionary = skin.sample()
	state["authored_skin_edge"] = authored_measurement.worst_skin_edge
	stats["pre_ik_skin_edge_violations"] = int(stats.get("pre_ik_skin_edge_violations",0))+int(authored_measurement.skin_edge_violations)
	state["authored_skin_low"] = _sole_lows(skin)
	state["authored_pose_receipt_error"] = source_pose_errors
	for side: int in [0,1]:
		var contact: Dictionary = actor.get_foot_contact(side)
		var error: float = absf(float(state.authored_skin_low[side])-float(contact.get("authored_sole_world_min_y",INF)))
		stats.max_pre_ik_sole_receipt_error_m = maxf(float(stats.max_pre_ik_sole_receipt_error_m),error)
	if state.has("last_native_locked"):
		for side: int in [0,1]:
			var contact: Dictionary = actor.get_foot_contact(side)
			if bool(state.last_native_locked[side]) and not bool(contact.locked) and bool(contact.grounded):
				stats.release_events[side] += 1
				_check(float(state.last_final_sole_lows[side])>actor.safe_margin,"horizontal release follows independently observed final sole clearance")
	await rig.skeleton_updated
	state.frame += 1
	var current: Array[Transform3D] = _pose(actor)
	var frame_linear: float = 0.0
	var frame_angular: float = 0.0
	for bone: int in range(current.size()):
		var pose: Transform3D = current[bone]
		if not pose.is_finite() or pose.basis.determinant()==0.0:
			stats.finite = false
			continue
		var parent: int = rig.get_bone_parent(bone)
		if parent >= 0:
			stats.max_segment_error_m = maxf(float(stats.max_segment_error_m),absf(pose.origin.distance_to(current[parent].origin)-rig.get_bone_rest(bone).origin.length()))
		if bone < state.previous.size():
			var previous: Transform3D = state.previous[bone]
			frame_linear = maxf(frame_linear,pose.origin.distance_to(previous.origin)/DT)
			frame_angular = maxf(frame_angular,rad_to_deg(pose.basis.orthonormalized().get_rotation_quaternion().angle_to(previous.basis.orthonormalized().get_rotation_quaternion()))/DT)
	state.previous = current
	stats.max_linear_speed_m_s = maxf(float(stats.max_linear_speed_m_s),frame_linear)
	stats.max_angular_speed_deg_s = maxf(float(stats.max_angular_speed_deg_s),frame_angular)
	stats.max_body_speed_m_s = maxf(float(stats.max_body_speed_m_s),actor.get_planar_speed())
	stats.max_root_step_m = maxf(float(stats.max_root_step_m),actor.global_position.distance_to(before))
	if String(stats.phase)=="sprint" and int(stats.frames)==10:
		# Preserve the exact tick of the independently reproduced old reach
		# failure, including both native clip clocks, even after it is fixed.
		stats.witnesses["previous_sprint_failure_tick"] = _foot_witness(actor,state,stats,0)
	if int(stats.frames)==0:
		# Report the old raw rig-space statistic honestly. At sprint a fixed
		# world support itself moves 90 mm/tick in rig space; this is not an
		# independently established temporal discontinuity or a changed limit.
		stats.raw_first_pose_delta_m = frame_linear*DT
		stats.raw_first_pose_delta_deg = frame_angular*DT
		stats.first_physical_root_step_m = actor.global_position.distance_to(before)
	for side: int in [0,1]:
		var contact: Dictionary = actor.get_foot_contact(side)
		var bone: int = rig.find_bone("Foot_L" if side==0 else "Foot_R")
		var world: Transform3D = rig.global_transform*current[bone]
		stats.max_native_receipt_error_m = maxf(float(stats.max_native_receipt_error_m),world.origin.distance_to(contact.solved_ankle))
		if bool(contact.locked):
			var goal_error: float = world.origin.distance_to(contact.desired_target)
			if goal_error>float(stats.max_locked_goal_error_m):
				stats.witnesses["locked_ankle_goal"] = _foot_witness(actor,state,stats,side)
			stats.max_locked_goal_error_m = maxf(float(stats.max_locked_goal_error_m),goal_error)
		elif float(contact.weight)>.999:
			var actual: Quaternion = (rig.global_basis.orthonormalized()*current[bone].basis).orthonormalized().get_rotation_quaternion()
			stats.max_swing_basis_error_deg = maxf(float(stats.max_swing_basis_error_deg),rad_to_deg(actual.angle_to(authored[side].orthonormalized().get_rotation_quaternion())))
	_skin_sample(actor,skin,state,stats)
	stats.frames += 1
	return true


func _walking_support_valid(stats: Dictionary) -> bool:
	return int(stats.walking_both_feet_clear_frames)==0


func _accept(stats: Dictionary) -> void:
	_check(_walking_support_valid(stats),"walking idle and turning retain at least one real geometric support")
	_check(bool(stats.finite),"all actual bone and skin measurements are finite")
	_check(float(stats.max_pre_ik_sole_receipt_error_m)<=.00002,"cached pre-IK sole agrees with independent full original skin within 20 micrometres")
	_check(float(stats.max_final_sole_receipt_error_m)<=.00002,"solved clearance agrees with independent final skin within 20 micrometres")
	_check(int(stats.skin_edge_violations)==0,"no real skin-edge tearing")
	_check(float(stats.max_segment_error_m)<=MAX_SEGMENT_ERROR_M,"unchanged 5-mm rig segment bound")
	_check(float(stats.max_linear_speed_m_s)<=MAX_LINEAR_M_S,"unchanged 12-m/s joint bound")
	_check(float(stats.max_angular_speed_deg_s)<=MAX_ANGULAR_DEG_S,"unchanged 2400-degree/s joint bound")
	_check(float(stats.max_sole_penetration_m)<=MAX_PENETRATION_M,"unchanged 10-mm actual sole penetration bound")
	_check(float(stats.max_locked_support_slip_m)<=MAX_SLIP_M,"unchanged 15-mm existing locked skin-contact bound")
	_check(float(stats.max_geometric_support_slip_m)<=MAX_SLIP_M,"15-mm independent geometric support bound")
	_check(float(stats.max_locked_goal_error_m)<=MAX_ANKLE_TARGET_ERROR_M,"existing 40-mm intended ankle contact bound")
	_check(float(stats.max_native_receipt_error_m)<=.00002,"final skin/rig pose agrees with native contact receipt")
	_check(float(stats.max_swing_basis_error_deg)<=.1,"actual free-foot orientation retains the pre-IK original basis")
	_check(float(stats.max_body_speed_m_s)<=5.45 and float(stats.max_root_step_m)<=.12,"existing physical sprint and root-step bounds")
	for side: int in [0,1]:
		# Original Frontier0 stance is .58/.40; military stance is .56/.40. A quarter of
		# actual frames plus a six-frame episode rejects absent/flickering
		# contacts; vertex count alone could falsely pass a single frame.
		_check(int(stats.geometric_support_frames[side])>=ceili(float(stats.frames)*.25),"both feet have substantial actual support time: "+str(side))
		_check(int(stats.locked_support_frames[side])>=ceili(float(stats.frames)*.25),"production cannot pass by never locking: "+str(side))
		_check(int(stats.longest_support_streak[side])>=MIN_SUPPORT_FRAMES,"real continuous support lasts at least 100 ms: "+str(side))
		if String(stats.phase) in ["march","run","sprint"]:
			_check(int(stats.actual_swing_frames[side])>=2,"actual sole leaves the 2-cm near-ground band: "+str(side))


func _negative_controls(actor: CharacterCore, skin: RefCounted, state: Dictionary) -> Dictionary:
	var initial: Vector3 = actor.global_position
	# This is a separate controlled experiment after all positive windows.
	# Its own initial geometry is measured before either intentional fault;
	# positive-window continuity anchors above are never reset or replaced.
	var control: Dictionary = state.duplicate(true)
	control.near = {}
	control.support = {}
	control.locked = {}
	var baseline: Dictionary = _statistics("physical_negative_baseline")
	_skin_sample(actor,skin,control,baseline)
	var shifted: Dictionary = _statistics("physical_slip_negative")
	# A separate deliberate physical rig displacement, never a forged metric
	# or an edited contact flag. The actual skin must visibly move in space.
	actor.global_position += Vector3(0.025,0.0,0.0)
	_skin_sample(actor,skin,control.duplicate(true),shifted)
	_check(float(shifted.max_geometric_support_slip_m)>.015,"independent observer rejects a real 25-mm support slide")
	_check(float(shifted.max_locked_support_slip_m)>.015,"existing skin-contact observer rejects a real 25-mm support slide")
	_check(absf(float(shifted.max_geometric_support_slip_m)-.025)<=.00002,"observed slide matches the independently imposed physical displacement")
	actor.global_position = initial+Vector3(0.0,-0.02,0.0)
	var submerged: Dictionary = _statistics("physical_penetration_negative")
	_skin_sample(actor,skin,control.duplicate(true),submerged)
	_check(float(submerged.max_sole_penetration_m)>.015,"observer detects an actual 20-mm penetration")
	_check(absf(float(baseline.min_observed_sole_m)-float(submerged.min_observed_sole_m)-.02)<=.00002,"observed sole-height change matches the imposed 20-mm displacement")
	actor.global_position = initial+Vector3.UP*.02
	var lifted_state: Dictionary = state.duplicate(true)
	lifted_state.near = {}
	lifted_state.support = {}
	lifted_state.locked = {}
	var lifted: Dictionary = _statistics("actual_walking_flight_control")
	_skin_sample(actor,skin,lifted_state,lifted)
	_check(actor.get_motion_state()==CharacterCore.Gait.IDLE,"upward-displacement control uses the real idle gait")
	_check(not _walking_support_valid(lifted),"actual 20-mm upward displacement is rejected as unsupported walking/idle flight")
	actor.global_position = initial
	return {"actual_upward_translation_m":.02,"observed_unsupported_idle_frames":lifted.walking_both_feet_clear_frames,"actual_slide_m":.025,"measured_slide_m":shifted.max_geometric_support_slip_m,
		"actual_downward_translation_m":.02,"measured_penetration_m":submerged.max_sole_penetration_m}


func _case(family: String, level: int) -> void:
	_label = family+"/"+str(level)
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	_floor(stage)
	var actor: CharacterCore
	if family=="frontier_legionary":
		actor = (load("res://scenes/character_core/imperathen_character.tscn") as PackedScene).instantiate() as CharacterCore
	else:
		actor = Factory.instantiate_family(family,level)
	if not _check(actor!=null,"exact original family/LOD exists"):
		stage.free()
		return
	actor.position.y = .05
	stage.add_child(actor)
	actor.set_physics_process(false)
	if not _check(actor.is_character_ready(),"existing CharacterCore binds original rig"):
		stage.free()
		return
	var model: Node3D = actor.get_node("RigRoot/OriginalRig") as Node3D
	var expected: String = "res://assets/characters/frontier_legionary_0.glb" if family=="frontier_legionary" else "res://assets/meshy/characters/%s_%d.glb" % [family,level]
	_check(model.scene_file_path==expected,"no substitute model or animation owner")
	_check(is_equal_approx(actor.walk_speed,1.45) and is_equal_approx(actor.run_speed,3.8) and is_equal_approx(actor.sprint_speed,5.4),"intended body speeds remain unchanged")
	var digest: String = FileAccess.get_sha256(expected)
	var skin: RefCounted = SkinMeasurement.new()
	skin.bind(model)
	_check(skin.errors.is_empty(),"actual original skin binds without errors")
	for frame: int in range(90):
		await physics_frame
		if not actor.advance_external_tick(DT):
			_check(false,"warmup accepts the sole physics clock")
			break
		await actor.get_character_skeleton().skeleton_updated
	var state: Dictionary = {"previous":_pose(actor),"near":{},"support":{},"locked":{},"raw_previous":[],"frame":0}
	var record: Dictionary = {"family":family,"lod":level,"source_sha256":digest,
		"physical_support_positive_tolerance_m":actor.safe_margin,"near_ground_band_m":NEAR_GROUND_BAND_M,"phases":[]}
	for phase: String in ["idle","march","run","sprint","stop"]:
		_label = family+"/"+str(level)+"/"+phase
		actor.clear_upper_body()
		if phase in ["march","run","sprint"]:
			var gait: int = CharacterCore.Gait.WALK if phase=="march" else (CharacterCore.Gait.RUN if phase=="run" else CharacterCore.Gait.SPRINT)
			_check(actor.request_motion(Vector3.FORWARD,1.0,gait),"normal public locomotion intent accepted")
		else:
			actor.stop_motion()
		var stats: Dictionary = _statistics(phase)
		for frame: int in range(60 if phase=="idle" else (120 if phase=="stop" else 240)):
			if not await _tick(actor,skin,state,stats): break
		_accept(stats)
		record.phases.append(stats)
	if not _negative_done:
		_label = family+"/"+str(level)+"/physical-negative-controls"
		record["negative_controls"] = _negative_controls(actor,skin,state)
		_negative_done = true
	_check(FileAccess.get_sha256(expected)==digest,"original GLB bytes unchanged")
	records.append(record)
	await process_frame
	stage.free()
	print("CORE_CONTACT_CASE ",family,"/",level," completed")


func _run() -> void:
	if not _check(_family_filter.is_empty() or _family_filter in FAMILIES,"known family filter") or not _check(_lod_filter in [-1,0,1,2,3],"valid LOD filter"):
		quit(2)
		return
	if not _check(not (_family_filter=="frontier_legionary" and _lod_filter>0),"Frontier source supports only its actual LOD0"):
		quit(2)
		return
	for family: String in FAMILIES:
		if not _family_filter.is_empty() and _family_filter!=family: continue
		for level: int in range(1 if family=="frontier_legionary" else 4):
			if _lod_filter>=0 and _lod_filter!=level: continue
			await _case(family,level)
	_check(not records.is_empty(),"at least one actual original-model case completed")
	var sources: Dictionary = {}
	for path: String in ["scripts/character_core/foot_placement.gd","scripts/character_core/foot_alignment_modifier.gd",
		"scripts/character_core/locomotion_graph.gd","scripts/character_core/character_core.gd",
		"tests/motion_skin_measurement.gd","tests/core_contact_test.gd",
		"scenes/character_core/imperathen_character.tscn","assets/characters/frontier_legionary_0.glb"]:
		sources[path] = FileAccess.get_sha256("res://"+path)
	var result: Dictionary = {"engine":Engine.get_version_info(),"scope":"Independent original Frontier0 and twelve military LOD contact regression with actual pre-IK and final skin; no full release/device acceptance",
		"checks":checks,"failures":failures,"passed":failures.is_empty(),"sources":sources,"cases":records,
		"unchanged_limits":{"max_support_slip_m":MAX_SLIP_M,"max_sole_penetration_m":MAX_PENETRATION_M,
		"max_linear_speed_m_s":MAX_LINEAR_M_S,"max_angular_speed_deg_s":MAX_ANGULAR_DEG_S},
		"near_ground_note":"The full 2-cm band is reported without production flags; height proximity alone does not prove load-bearing contact.",
		"transition_note":"Raw first-pose rig deltas and physical root motion are reported separately; the existing full transition gate remains mandatory."}
	var output: FileAccess = FileAccess.open(_receipt,FileAccess.WRITE)
	if not _check(output!=null,"native receipt file opens"):
		quit(2)
		return
	result.checks = checks
	output.store_string(JSON.stringify(result,"\t"))
	output.close()
	print("CORE_CONTACT_RESULT checks=",checks," failures=",failures.size()," cases=",records.size())
	print("CORE_CONTACT_PASS" if failures.is_empty() else "CORE_CONTACT_FAIL")
	quit(0 if failures.is_empty() else 1)
