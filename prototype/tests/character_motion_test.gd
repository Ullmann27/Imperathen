extends SceneTree
## Actual imported rigs: contact, anatomically directed poses, LOD and grip.

const Person := preload("res://scripts/visuals/village_person.gd")
const Motion := preload("res://scripts/visuals/character_motion.gd")
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var actor := Person.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.configure("player", "italia", 12)
	actor._check_lod = 10000.0
	var skeleton: Skeleton3D = actor.body.find_children("*", "Skeleton3D", true, false)[0]
	actor.sample_pose("idle", 0.25)
	for side: String in ["L", "R"]:
		var wrist := _point(skeleton, "Hand_" + side)
		var elbow := _point(skeleton, "Forearm_" + side)
		var shoulder := _point(skeleton, "Arm_" + side)
		_check(absf(wrist.z - elbow.z) < 0.055, "Idle wrist stays beside the body: " + side)
		_check(shoulder.y - wrist.y > 0.35, "Relaxed arms extend down from the shoulder: " + side)
	var grip: MeshInstance3D = actor.body.find_child("HeroBody", true, false)
	var grip_index := grip.find_blend_shape_by_name("HandGrip")
	_check(grip_index >= 0 and is_equal_approx(grip.get_blend_shape_value(grip_index), 0.18), "Standing hands use a relaxed partial grip")
	var max_stance_error := 0.0
	for frame in 120:
		var phase := float(frame) / 120.0
		actor.sample_pose("march", phase)
		for side: String in ["L", "R"]:
			var offset := 0.0 if side == "R" else 0.5
			if fposmod(phase + offset, 1.0) < 0.53:
				var foot := skeleton.find_bone("Foot_" + side)
				max_stance_error = maxf(max_stance_error, absf(skeleton.get_bone_global_pose(foot).origin.y - skeleton.get_bone_global_rest(foot).origin.y))
	_check(max_stance_error < 0.008, "Planted walking feet retain their measured rest sole height; max error " + str(max_stance_error))
	# The planted foot recedes exactly as far as actual translation advances.
	for metres_per_second: float in [0.45, 1.0, 1.45]:
		var step := 0.005
		actor._motion.locomotion("march", 0.18, metres_per_second)
		var first := _point(skeleton, "Foot_R")
		var phase_delta: float = step * metres_per_second / actor._motion.gait_stride("march", metres_per_second)
		actor._motion.locomotion("march", 0.18 + phase_delta, metres_per_second)
		var second := _point(skeleton, "Foot_R")
		_check(absf((first.z - second.z) - metres_per_second * step) < 0.0004, "Contact displacement matches analog speed " + str(metres_per_second))
	actor.sample_pose("march", 0.03)
	var front_foot := _point(skeleton, "Foot_R").z
	var back_hand := _point(skeleton, "Hand_R").z - _point(skeleton, "Arm_R").z
	_check(front_foot > 0.15 and back_hand < -0.05, "Right hand counters the forward right leg")
	var signatures := {}
	for technique: String in Motion.TECHNIQUES:
		actor.sample_combat(technique, 0.42)
		var signature := ""
		for bone in skeleton.get_bone_count():
			var position := skeleton.get_bone_global_pose(bone).origin
			_check(position.is_finite(), technique + " finite bone " + skeleton.get_bone_name(bone))
			var parent := skeleton.get_bone_parent(bone)
			if parent >= 0:
				var length := position.distance_to(skeleton.get_bone_global_pose(parent).origin)
				_check(absf(length - skeleton.get_bone_rest(bone).origin.length()) < 0.0001, technique + " preserves limb length " + skeleton.get_bone_name(bone))
			if skeleton.get_bone_name(bone) in ["Hand_L", "Hand_R", "Foot_L", "Foot_R", "Head"]:
				signature += str(position.snapped(Vector3.ONE * 0.005))
		_check(not signatures.has(signature), technique + " has a distinct measured pose")
		signatures[signature] = true
		_check(grip.get_blend_shape_value(grip_index) > 0.98, technique + " closes the authored hand morph")
		if technique.ends_with("kick"):
			_check(_point(skeleton, "Foot_R").z > 0.45, technique + " extends toward the authoritative forward target")
		else:
			_check(absf(_point(skeleton, "Foot_L").y - skeleton.get_bone_global_rest(skeleton.find_bone("Foot_L")).origin.y) < 0.008, technique + " support foot stays planted")
	# Entering guard must not drag a supporting sole across the floor.
	# Observe the complete real solver cycle, including guard rise/recovery.
	for technique: String in Motion.TECHNIQUES:
		var drift := 0.0
		for frame in 81:
			actor.sample_combat(technique,float(frame)/80.0)
			for side: String in ["L","R"]:
				if side=="R" and technique.ends_with("kick"):
					continue
				var foot := skeleton.find_bone("Foot_"+side)
				var actual := skeleton.get_bone_global_pose(foot).origin
				var anchor := skeleton.get_bone_global_rest(foot).origin
				drift = maxf(drift,Vector2(actual.x-anchor.x,actual.z-anchor.z).length())
		_check(drift<.001,technique+" support soles remain fixed throughout guard and recovery: "+str(drift))
	actor.sample_combat("uppercut_left", 0.42)
	var reference := _point(skeleton, "Hand_L")
	for level in 4:
		actor._reload(level)
		skeleton = actor.body.find_children("*", "Skeleton3D", true, false)[0]
		_check(_point(skeleton, "Hand_L").distance_to(reference) < 0.0001, "Combat contact pose survives LOD " + str(level))
		var body: MeshInstance3D = actor.body.find_child("HeroBody", true, false)
		_check(body.get_blend_shape_value(body.find_blend_shape_by_name("HandGrip")) > 0.98, "Grip survives LOD " + str(level))
	actor.cancel_action()
	_check(actor._combat_id.is_empty() and actor.clip == "idle", "Pause/interruption removes the controlled combat pose")
	actor.configure("player", "italia", 22)
	actor.sample_pose("train", 0.40)
	_check(not actor.body.find_child("PracticeBlade", true, false).visible, "Age alone never grants a weapon")
	actor.set_equipment(true)
	actor.sample_pose("train", 0.40)
	_check(actor.body.find_child("PracticeBlade", true, false).visible, "Explicit equipment controls the existing blade")
	# Real adult blade authorization and borrowed shield are separate from
	# animation selection. The visual solver must never grant either item.
	var attack_poses := {}
	for style: String in Motion.ARMED_ATTACKS:
		_check(actor.sample_armed_pose(style,.56),style+" can animate the explicitly equipped adult")
		skeleton = actor.body.find_children("*","Skeleton3D",true,false)[0]
		var wrist := _point(skeleton,"Hand_R")
		attack_poses[str(wrist.snapped(Vector3.ONE*.01))] = true
		for bone in skeleton.get_bone_count():
			var parent := skeleton.get_bone_parent(bone)
			var pos := skeleton.get_bone_global_pose(bone).origin
			_check(pos.is_finite(),style+" has finite skeletal coordinates")
			if parent >= 0:
				_check(absf(pos.distance_to(skeleton.get_bone_global_pose(parent).origin)-skeleton.get_bone_rest(bone).origin.length()) < .0002,style+" keeps segment lengths")
	_check(attack_poses.size() == Motion.ARMED_ATTACKS.size(),"All armed moves produce distinct hand paths")
	actor.set_equipment(false)
	_check(not actor.sample_armed_pose("thrust",.56),"An unequipped actor cannot select a blade pose")
	actor.set_loaned_gear(true)
	var guard_poses := {}
	for style: String in Motion.SHIELD_GUARDS:
		_check(actor.sample_armed_pose(style,.5),style+" uses the actual attached shield")
		var shield_hand := _point(skeleton,"Hand_L")
		guard_poses[str(shield_hand.snapped(Vector3.ONE*.01))] = true
		_check(shield_hand.z > .08,style+" keeps the shield hand in front")
	_check(guard_poses.size() == Motion.SHIELD_GUARDS.size(),"Five shield directions have distinct positions")
	actor.sample_armed_pose("guard_high",.5)
	var shield_before := _point(skeleton,"Hand_L")
	actor._reload(3)
	skeleton = actor.body.find_children("*","Skeleton3D",true,false)[0]
	_check(actor._armed_style == "guard_high" and _point(skeleton,"Hand_L").distance_to(shield_before)<.001,"Shield pose survives LOD replacement")
	actor.set_loaned_gear(false)
	_check(not actor.sample_armed_pose("guard_front",.5),"An absent shield cannot be visually equipped by a pose")
	actor.cancel_action()
	actor.drive(1.45)
	actor._process(0.10)
	_check(actor.clip == "march", "Normal movement selects walking")
	actor.drive(3.8)
	actor._process(0.20)
	_check(actor.clip == "run", "Fast movement selects running")
	actor.drive(0.0)
	actor._process(0.20)
	_check(actor.clip == "idle", "Zero actual displacement settles into idle")
	actor.free()
	_test_live_contact_transitions()
	_test_lod_crossfade_continuity()
	_test_single_skeletal_crossfade()
	_test_first_gait_cycle()
	_test_noncanonical_rest_axes()
	print("CHARACTER_MOTION_TEST ", checks, " checks; ", failures.size(), " failed; stance_error_m=", max_stance_error)
	for failure: String in failures:
		push_error(failure)
	quit(0 if failures.is_empty() else 1)


func _test_live_contact_transitions() -> void:
	for identity: String in ["hero","companion","resident"]:
		var person := Person.new()
		root.add_child(person)
		person.position.y = .9
		person.set_process(false)
		if identity=="hero": person.configure("player","italia",12)
		elif identity=="companion": person.configure("companion","italia",12)
		else: person.configure_resident("italia",32,"civilian_man",0)
		person._check_lod = 10000.0
		person.reset_motion()
		var previous := {}
		var release_angle := 0.0
		var lod_shift := 0.0
		var release_count := 0
		var finite := true
		for frame in 360:
			var pace := 1.45 if frame<60 else (3.6 if frame<300 else 0.0)
			var turn := 1.6 if frame<180 else -1.6
			person.rotation.y += turn/60.0
			person.position -= person.basis.z*pace/60.0
			person.drive(pace,turn)
			person._process(1.0/60.0)
			var rig: Skeleton3D = person._motion.skeleton
			for side: String in ["L","R"]:
				var foot := rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Foot_"+side))
				var supported: bool = person.world_foot_supported(side)
				finite = finite and foot.is_finite()
				if previous.has(side) and previous[side].supported and not supported:
					var prior: Transform3D = previous[side].foot
					release_angle = maxf(release_angle,rad_to_deg(foot.basis.orthonormalized().get_rotation_quaternion().angle_to(prior.basis.orthonormalized().get_rotation_quaternion())))
					release_count += 1
				previous[side] = {"foot":foot,"supported":supported}
			if frame in [150,260]:
				person._reload(1 if frame==150 else 2)
				person._check_lod = 10000.0
				rig = person._motion.skeleton
				for side: String in ["L","R"]:
					var foot := rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Foot_"+side))
					var before: Transform3D = previous[side].foot
					lod_shift = maxf(lod_shift,foot.origin.distance_to(before.origin))
		_check(finite and release_count>6,identity+" has real finite support-to-swing observations")
		_check(release_angle<=20.0,identity+" releases its planted foot without an orientation snap: "+str(release_angle))
		_check(lod_shift<=.015,identity+" retains world foot contacts through LOD changes: "+str(lod_shift))
		print("LIVE_CONTACT_RESULT ",identity," releases=",release_count," release_angle_deg=",release_angle," lod_shift_m=",lod_shift)
		person.free()


func _test_lod_crossfade_continuity() -> void:
	# Real imported same-family rigs, not a synthetic animation stub.
	var actor := Person.new()
	root.add_child(actor)
	actor.configure("player","italia",12)
	actor.set_process(false)
	actor._check_lod=10000.0
	actor.sample_pose("idle",0.25)
	actor.drive(0.0)
	actor.set_conversation_focus(true)
	actor._process(0.04)
	var rig: Skeleton3D = actor._motion.skeleton
	var before: Array[Transform3D] = []
	rig.force_update_all_bone_transforms()
	for bone in rig.get_bone_count():
		before.append(rig.get_bone_global_pose(bone))
	var remaining: float = actor._motion._transition_remaining
	_check(remaining>0.0,"LOD crossfade fixture is partway through a real conversation transition")
	actor._reload(1)
	rig=actor._motion.skeleton
	rig.force_update_all_bone_transforms()
	var max_shift := 0.0
	var max_angle := 0.0
	_check(rig.get_bone_count()==before.size(),"Compatible LOD retains skeleton topology")
	for bone in mini(rig.get_bone_count(),before.size()):
		var pose := rig.get_bone_global_pose(bone)
		max_shift=maxf(max_shift,pose.origin.distance_to(before[bone].origin))
		max_angle=maxf(max_angle,rad_to_deg(pose.basis.orthonormalized().get_rotation_quaternion().angle_to(before[bone].basis.orthonormalized().get_rotation_quaternion())))
	_check(max_shift<0.001 and max_angle<0.1,"LOD swap preserves displayed transition pose: "+str(max_shift)+" m, "+str(max_angle)+" deg")
	_check(is_equal_approx(actor._motion._transition_remaining,remaining),"LOD swap does not restart or terminate crossfade")
	actor._process(0.01)
	_check(is_equal_approx(actor._motion._transition_remaining,remaining-0.01),"Crossfade clock continues after replacement")
	actor._process(remaining)
	_check(actor._motion._transition_remaining==0.0,"Crossfade still reaches its normal end")
	actor.free()


func _test_first_gait_cycle() -> void:
	# Start at the actual first frame, without a warm-up cycle. A release
	# correction must not invent a one-frame delay in the first swing.
	for action: String in ["march", "run"]:
		for hz: float in [30.0, 60.0, 120.0]:
			var person := Person.new()
			root.add_child(person)
			person.position.y = .9
			person.configure("player", "italia", 12)
			person.set_process(false)
			person._check_lod = 10000.0
			person.reset_motion()
			var speed := 1.45 if action == "march" else 3.6
			person.drive(speed)
			person._play(action, 0.0, 0.0)
			var seconds: float = person.locomotion_stride(action) / speed
			var count := ceili(seconds * hz)
			var delta := seconds / float(count)
			var first: Array[Transform3D] = []
			var seam := 0.0
			var support_slip := 0.0
			var anchors := {}
			for frame in range(count * 3 + 1):
				if frame > 0:
					person.position.z -= speed * delta
				person._process(0.0 if frame == 0 else delta)
				var rig: Skeleton3D = person._motion.skeleton
				rig.force_update_all_bone_transforms()
				for bone in rig.get_bone_count():
					var pose := rig.get_bone_global_pose(bone)
					if frame == 0:
						first.append(pose)
					elif frame % count == 0:
						seam = maxf(seam, pose.origin.distance_to(first[bone].origin))
				for side: String in ["L", "R"]:
					if person.world_foot_supported(side):
						var foot := rig.global_transform * _point(rig, "Foot_" + side)
						var anchor: Vector3 = anchors.get(side, foot)
						support_slip = maxf(support_slip, foot.distance_to(anchor))
						anchors[side] = anchor
					else:
						anchors.erase(side)
			_check(seam < .001, action + " repeats its first pose at " + str(hz) + " Hz: " + str(seam))
			_check(support_slip < .015, action + " retains planted feet at " + str(hz) + " Hz: " + str(support_slip))
			print("FIRST_GAIT_CYCLE ", action, " hz=", hz, " seam_m=", seam, " support_slip_m=", support_slip)
			person.free()


# A synthetic Skeleton3D deliberately uses off-axis and negative-axis
# child offsets. The production solver must not rely on bone +Y alignment.
func _test_noncanonical_rest_axes() -> void:
	var model := Node3D.new()
	root.add_child(model)
	var rig := Skeleton3D.new()
	model.add_child(rig)
	var definitions := [
		["Pelvis", "", Vector3(0,1,0)],
		["Spine", "Pelvis", Vector3(0,.3,0)],
		["Head", "Spine", Vector3(0,.3,0)],
		["Arm_L", "Spine", Vector3(.2,.1,0)],
		["Forearm_L", "Arm_L", Vector3(.24,-.11,.04)],
		["Hand_L", "Forearm_L", Vector3(.15,-.12,.08)],
		["Arm_R", "Spine", Vector3(-.2,.1,0)],
		["Forearm_R", "Arm_R", Vector3(-.24,-.11,.04)],
		["Hand_R", "Forearm_R", Vector3(-.15,-.12,.08)],
		["Thigh_L", "Pelvis", Vector3(.12,0,0)],
		["Shin_L", "Thigh_L", Vector3(.07,-.42,.05)],
		["Foot_L", "Shin_L", Vector3(-.04,-.39,.08)],
		["Thigh_R", "Pelvis", Vector3(-.12,0,0)],
		["Shin_R", "Thigh_R", Vector3(-.07,-.42,.05)],
		["Foot_R", "Shin_R", Vector3(.04,-.39,.08)]
	]
	for definition: Array in definitions:
		var index := rig.get_bone_count()
		rig.add_bone(str(definition[0]))
		if not str(definition[1]).is_empty():
			rig.set_bone_parent(index,rig.find_bone(str(definition[1])))
		rig.set_bone_rest(index,Transform3D(Basis.IDENTITY,Vector3(definition[2])))
	var solver := Motion.new()
	solver.bind(model,true,"off-axis-fixture")
	_check(solver.available,"Off-axis fixture binds to the production solver")
	if not solver.available:
		model.free()
		return
	for side: String in ["L","R"]:
		solver._reset()
		var sign_x := 1.0 if side == "L" else -1.0
		var target := solver._origin("Thigh_"+side)+Vector3(.08*sign_x,-.64,.16)
		solver._leg(side,target,Vector3.BACK)
		var wrist := solver._origin("Arm_"+side)+Vector3(.16*sign_x,-.28,.15)
		solver._arm(side,solver._origin("Arm_"+side)+Vector3(0,-.1,.15),wrist)
		rig.force_update_all_bone_transforms()
		_check(_point(rig,"Foot_"+side).distance_to(target)<.001,"Off-axis foot reaches its requested contact "+side)
		_check(_point(rig,"Hand_"+side).distance_to(wrist)<.001,"Off-axis hand reaches its requested grip "+side)
		for name: String in ["Shin_","Foot_","Forearm_","Hand_"]:
			var bone := rig.find_bone(name+side)
			var segment := rig.get_bone_global_pose(bone).origin.distance_to(rig.get_bone_global_pose(rig.get_bone_parent(bone)).origin)
			_check(absf(segment-rig.get_bone_rest(bone).origin.length())<.0001,"Off-axis segment retains its authored length "+name+side)
	for direction: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.FORWARD,Vector3.BACK]:
		var end := direction*.5
		var joint := solver._joint(Vector3.ZERO,end,.4,.4,direction)
		_check(joint.is_finite() and absf(joint.length()-.4)<.0001 and absf(joint.distance_to(end)-.4)<.0001,"Parallel pole preserves both lengths "+str(direction))
	var coincident := solver._joint(Vector3.ZERO,Vector3.ZERO,.4,.4,Vector3.BACK)
	_check(coincident.is_finite() and absf(coincident.length()-.4)<.0001,"Coincident target retains a finite upper segment")
	model.free()


func _point(skeleton: Skeleton3D, name: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func _test_single_skeletal_crossfade() -> void:
	# Two actual imported residents, same identity/LOD. One samples the
	# unblended target; the other goes through the production _play path.
	# A second native blend must not alter the manual crossfade weights.
	var actor := Person.new()
	var reference := Person.new()
	for person: Person in [actor,reference]:
		root.add_child(person)
		person.set_process(false)
		person.configure_resident("italia", 35, "civilian_man", 3, null, "vil:marcellus")
		person._reload(0)
		person._check_lod = 10000.0
	if not _check_ready_crossfade(actor,reference):
		actor.free()
		reference.free()
		return
	actor.sample_pose("idle",0.37)
	var rig: Skeleton3D = actor._motion.skeleton
	var ref_rig: Skeleton3D = reference._motion.skeleton
	var before_positions: Array[Vector3] = []
	var before_rotations: Array[Quaternion] = []
	for bone: int in range(rig.get_bone_count()):
		before_positions.append(rig.get_bone_pose_position(bone))
		before_rotations.append(rig.get_bone_pose_rotation(bone))
	const DURATION: float = 0.20
	actor._play("work",0.23,DURATION)
	for dt: float in [0.05,0.05,0.05]:
		actor._motion.advance(dt)
		actor.animator.advance(dt)
		actor.phase = actor.animator.current_animation_position / actor.animator.current_animation_length
		actor._apply_motion()
		reference.sample_pose("work",actor.phase)
		var weight: float = smoothstep(0.0,1.0,1.0-actor._motion._transition_remaining/DURATION)
		var maximum_position: float = 0.0
		var maximum_rotation: float = 0.0
		for bone: int in range(rig.get_bone_count()):
			var expected_pos: Vector3 = before_positions[bone].lerp(ref_rig.get_bone_pose_position(bone),weight)
			var expected_rot: Quaternion = before_rotations[bone].slerp(ref_rig.get_bone_pose_rotation(bone),weight)
			maximum_position = maxf(maximum_position,expected_pos.distance_to(rig.get_bone_pose_position(bone)))
			maximum_rotation = maxf(maximum_rotation,rad_to_deg(expected_rot.angle_to(rig.get_bone_pose_rotation(bone))))
		_check(maximum_position < 0.001 and maximum_rotation < 0.1,"A single skeletal crossfade matches the real imported target: %f m / %f deg" % [maximum_position,maximum_rotation])
	actor._motion.advance(DURATION)
	actor.animator.advance(0.01)
	actor.phase = actor.animator.current_animation_position / actor.animator.current_animation_length
	actor._apply_motion()
	reference.sample_pose("work",actor.phase)
	var end_error: float = 0.0
	for bone: int in range(rig.get_bone_count()):
		end_error = maxf(end_error,rig.get_bone_pose_position(bone).distance_to(ref_rig.get_bone_pose_position(bone)))
	_check(actor._motion._transition_remaining==0.0 and end_error<0.001,"Crossfade reaches the unmodified destination without lingering native blend")
	actor.free()
	reference.free()


func _check_ready_crossfade(actor: Person, reference: Person) -> bool:
	var ready: bool = actor._motion.available and reference._motion.available and is_instance_valid(actor.animator) and is_instance_valid(reference.animator)
	if ready:
		ready = actor.animator.has_animation("work") and reference.animator.has_animation("work") and actor._motion.skeleton.get_bone_count()==reference._motion.skeleton.get_bone_count()
	_check(ready,"Single crossfade fixture uses a real bound resident work clip")
	return ready
