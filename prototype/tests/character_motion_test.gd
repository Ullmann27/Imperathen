extends SceneTree
## Actual imported rigs: contact, anatomically directed poses, LOD and grip.
##
## Until 04.12.2026 this test measured the generic youth hero_quality_*.glb
## (HeroBody with a HandGrip morph, posed by the procedural CharacterMotion
## gait and combat) and an unnamed adult civilian body. Neither is admitted any
## more. Owner order of 10.12.2026: old figure tests move to the figures the
## game shows today, without switching a check off or loosening a threshold.
## Today's subjects:
## - The 12-year-old Valdora player: the commissioned Meshy boy
##   (story_player_youth, dressed as GameWorld._sync_state does). His own Meshy
##   clips pose him; the procedural solver does not.
## - The 12-year-old player of germania, han, wa and vistula: villager_%d.glb,
##   still posed by the procedural solver. Every solver check of the former
##   hero runs there with its threshold unchanged.
## - The adult player: the commissioned combat figure combat_hero, armed with
##   the issued gladius and scutum (set_service_gear, as GameWorld does).
## - The companion: the Meshy boy Marcus (story_marcus).
## - The resident: Silvanus in his own Meshy figure ("vil:silvanus", built as
##   village_life_world.gd builds residents). An unnamed adult civilian has no
##   figure today; that is asserted, not measured.
## Where a Meshy figure does not meet a former threshold, the check stays, names
## its subject in brackets and fails: it is reported, not hidden. A technique
## without a Meshy clip (the headbutt) is asserted absent, never posed.

const Person := preload("res://scripts/visuals/village_person.gd")
const Motion := preload("res://scripts/visuals/character_motion.gd")
const YouthOutfit := preload("res://scripts/visuals/youth_outfit.gd")
const MeshyCharacters := preload("res://scripts/visuals/meshy_character_registry.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const HandPose := preload("res://scripts/visuals/hand_pose.gd")
## Band I childhood (Childhood.enabled: the village has "childhood"), for which
## YouthOutfit.for_state chooses the Meshy boy.
const CHILDHOOD := {"village": {"childhood": {}}}
## Finger joints that close the boy's striking fist in the Meshy strike clips.
const FIST_BONES := ["RightHandIndex1", "RightHandIndex2", "RightHandMiddle1", "RightHandMiddle2", "LeftHandIndex1", "LeftHandIndex2"]
## Origins whose 12-year-old player is still the villager body on the solver.
const PROCEDURAL_ORIGINS := ["germania", "han", "wa", "vistula"]
## A named village man in his own Meshy figure, staged in the npc-regressions job.
const RESIDENT_ID := "silvanus"
var failures: Array[String] = []
var checks := 0
var max_stance_error := 0.0
var boy_stance_error := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var actor := Person.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.configure("player", "italia", 12)
	dress(actor)
	var boy := is_meshy_boy(actor)
	if boy:
		_test_meshy_boy(actor)
	else:
		_check(false, "CHARACTER_MOTION_FIXTURE_FAIL: the Meshy player youth (story_player_youth) is not installed; no boy poses measured")
	_test_adult_player(actor)
	if boy:
		_test_borrowed_shield(actor)
	actor.free()
	for origin: String in PROCEDURAL_ORIGINS:
		_test_solver_body(origin)
	_test_live_contact_transitions()
	_test_lod_crossfade_continuity()
	_test_single_skeletal_crossfade()
	_test_first_gait_cycle()
	_test_noncanonical_rest_axes()
	Person.settle_background_work()
	print("CHARACTER_MOTION_TEST ", checks, " checks; ", failures.size(), " failed; stance_error_m=", max_stance_error, " boy_stance_error_m=", boy_stance_error)
	for failure: String in failures:
		push_error(failure)
	quit(0 if failures.is_empty() else 1)


## As GameWorld._sync_state: configure, then the outfit the state asks for.
## For the other origins configure_meshy_youth changes nothing (no Meshy youth).
func dress(person: Person) -> void:
	person.configure_meshy_youth(true, YouthOutfit.for_state(CHILDHOOD))


func is_meshy_boy(person: Person) -> bool:
	return is_instance_valid(person.animator) and person.meshy_asset_id == MeshyCharacters.PLAYER_YOUTH and person.active_model_path.begins_with(MeshyCharacters.family_prefix(MeshyCharacters.PLAYER_YOUTH))


func is_solver_body(person: Person) -> bool:
	return is_instance_valid(person.body) and person._motion.available and person._motion.civilian and person.active_model_path.begins_with("res://assets/village_characters/villager_")


## Bend of a joint away from its rest orientation, in radians.
func bend(skeleton: Skeleton3D, bone: String) -> float:
	var index := skeleton.find_bone(bone)
	return skeleton.get_bone_rest(index).basis.get_rotation_quaternion().angle_to(skeleton.get_bone_pose_rotation(index))


func _rig(person: Person) -> Skeleton3D:
	return person.body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D


# The former hero's checks (lines 21-97 of the old test) on the Meshy boy.
func _test_meshy_boy(actor: Person) -> void:
	actor._check_lod = 10000.0
	_check(actor._motion.available and not actor._motion.civilian and actor._uses_owner_civilian(), "The Meshy boy's own clips are the single pose owner of his skeleton; no procedural civilian solver")
	var skeleton := _rig(actor)
	actor.sample_pose("idle", 0.25)
	for side: String in ["L", "R"]:
		var wrist := _point(skeleton, "Hand_" + side)
		var elbow := _point(skeleton, "Forearm_" + side)
		var shoulder := _point(skeleton, "Arm_" + side)
		_check(absf(wrist.z - elbow.z) < 0.055, "[boy] Idle wrist stays beside the body: " + side + " " + str(absf(wrist.z - elbow.z)))
		_check(shoulder.y - wrist.y > 0.35, "[boy] Relaxed arms extend down from the shoulder: " + side)
	# The old HandGrip morph (0.18) does not exist on the Meshy boy. His fingers
	# are Meshy joints; HandPose stays disengaged and the idle clip's own keys
	# leave every fist joint bent, none as far as the game's full fist.
	var relaxed := {}
	var partial := not actor._hands.engaged and actor._hands._targets.is_empty()
	for bone: String in FIST_BONES:
		relaxed[bone] = bend(skeleton, bone)
		var fist_angle := deg_to_rad(float(HandPose.MESHY_FIST[int(bone.right(1))]))
		partial = partial and float(relaxed[bone]) > 0.0 and float(relaxed[bone]) < fist_angle
	_check(partial, "[boy] Standing hands use a relaxed partial grip")
	# Stance counted as the game's foot lock counts it on his own clip: from
	# the clip's measured right heel strike, the left one shifted by its own
	# measured share, for the clip's own stance share.
	var offset: float = actor._contact_offset("march")
	var stance: float = actor._contact_stance("march")
	var left: float = actor._left_contact_offset("march")
	for frame in 120:
		var phase := float(frame) / 120.0
		actor.sample_pose("march", phase)
		for side: String in ["L", "R"]:
			if fposmod(phase - offset - (left if side == "L" else 0.0), 1.0) <= stance:
				var foot := skeleton.find_bone("Foot_" + side)
				boy_stance_error = maxf(boy_stance_error, absf(skeleton.get_bone_global_pose(foot).origin.y - skeleton.get_bone_global_rest(foot).origin.y))
	_check(boy_stance_error < 0.008, "[boy] Planted walking feet retain their measured rest sole height; max error " + str(boy_stance_error))
	# The analog contact displacement is a solver property (checked on the
	# solver bodies). On the boy the solver must not pose anything at all.
	for metres_per_second: float in [0.45, 1.0, 1.45]:
		actor.sample_pose("march", 0.18)
		var clip_foot := _point(skeleton, "Foot_R")
		actor._motion.locomotion("march", 0.18, metres_per_second)
		var first := _point(skeleton, "Foot_R")
		actor._motion.locomotion("march", 0.18 + 0.005 * metres_per_second / actor.locomotion_stride("march"), metres_per_second)
		var second := _point(skeleton, "Foot_R")
		_check(first.distance_to(clip_foot) < 1e-7 and second.distance_to(clip_foot) < 1e-7, "[boy] The procedural gait leaves his Meshy clip pose untouched at " + str(metres_per_second))
	# Gait phase 0.03 after the right heel strike, counted from the clip's strike.
	actor.sample_pose("march", fposmod(offset + 0.03, 1.0))
	var front_foot := _point(skeleton, "Foot_R").z
	var back_hand := _point(skeleton, "Hand_R").z - _point(skeleton, "Arm_R").z
	_check(front_foot > 0.15 and back_hand < -0.05, "[boy] Right hand counters the forward right leg")
	var signatures := {}
	var offered := 0
	for technique: String in Motion.TECHNIQUES:
		if not YouthOutfit.shows_technique(CHILDHOOD, technique):
			# No Meshy clip: not offered, and not posed (that would measure an
			# invented pose).
			_check(not Person.PLAYER_YOUTH_TECHNIQUES.has(technique) and technique in YouthOutfit.MESHY_WITHOUT_CLIP, "[boy] " + technique + " has no Meshy clip and is not offered to the Meshy boy")
			continue
		offered += 1
		var strike: Array = Person.PLAYER_YOUTH_TECHNIQUES[technique]
		actor.sample_combat(technique, 0.42)
		_check(actor.animator.current_animation == str(strike[0]), "[boy] " + technique + " plays its own Meshy clip " + str(strike[0]))
		var signature := ""
		for bone in skeleton.get_bone_count():
			var position := skeleton.get_bone_global_pose(bone).origin
			_check(position.is_finite(), "[boy] " + technique + " finite bone " + skeleton.get_bone_name(bone))
			var parent := skeleton.get_bone_parent(bone)
			if parent >= 0:
				var length := position.distance_to(skeleton.get_bone_global_pose(parent).origin)
				_check(absf(length - skeleton.get_bone_rest(bone).origin.length()) < 0.0001, "[boy] " + technique + " preserves limb length " + skeleton.get_bone_name(bone))
			if skeleton.get_bone_name(bone) in ["Hand_L", "Hand_R", "Foot_L", "Foot_R", "Head"]:
				signature += str(position.snapped(Vector3.ONE * 0.005))
		_check(not signatures.has(signature), "[boy] " + technique + " has a distinct measured pose")
		signatures[signature] = true
		# The authored hand morph of the old body is the strike clip's own
		# finger keys here: every fist joint more closed than in the idle.
		var open_joints: Array[String] = []
		for bone: String in FIST_BONES:
			if bend(skeleton, bone) <= float(relaxed[bone]):
				open_joints.append(bone)
		_check(not actor._hands.engaged and open_joints.is_empty(), "[boy] " + technique + " closes the authored hand: open " + str(open_joints))
		if technique.ends_with("kick"):
			_check(_point(skeleton, "Foot_" + str(strike[4])).z > 0.45, "[boy] " + technique + " extends toward the authoritative forward target")
		else:
			var support := absf(_point(skeleton, "Foot_L").y - skeleton.get_bone_global_rest(skeleton.find_bone("Foot_L")).origin.y)
			_check(support < 0.008, "[boy] " + technique + " support foot stays planted: " + str(support))
	_check(offered + YouthOutfit.MESHY_WITHOUT_CLIP.size() == Motion.TECHNIQUES.size(), "[boy] Every technique is either offered with its own Meshy clip or reported without one")
	# Entering guard must not drag a supporting sole across the floor. The boy's
	# support is the one the game captures at his clip's guard frame
	# (_authored_combat_anchors), not the rest pose.
	for technique: String in Motion.TECHNIQUES:
		if not Person.PLAYER_YOUTH_TECHNIQUES.has(technique):
			continue
		var lifted := str((Person.PLAYER_YOUTH_TECHNIQUES[technique] as Array)[4])
		var drift := 0.0
		for frame in 81:
			actor.sample_combat(technique, float(frame) / 80.0)
			var anchors: Dictionary = actor._authored_combat_anchors
			for side: String in ["L", "R"]:
				if side == lifted:
					continue
				if not anchors.has(side):
					drift = INF
					continue
				var actual := skeleton.global_transform * _point(skeleton, "Foot_" + side)
				var anchor: Vector3 = anchors[side]
				drift = maxf(drift, Vector2(actual.x - anchor.x, actual.z - anchor.z).length())
		_check(drift < .001, "[boy] " + technique + " support soles remain fixed throughout guard and recovery: " + str(drift))
	actor.sample_combat("uppercut_left", 0.42)
	var reference := _point(skeleton, "Hand_L")
	var fist := {}
	for bone: String in FIST_BONES:
		fist[bone] = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
	for level in 4:
		actor._reload(level)
		skeleton = _rig(actor)
		_check(_point(skeleton, "Hand_L").distance_to(reference) < 0.0001, "[boy] Combat contact pose survives LOD " + str(level))
		var kept := not actor._hands.engaged and actor._hands._targets.is_empty()
		for bone: String in FIST_BONES:
			var index := skeleton.find_bone(bone)
			kept = kept and index >= 0 and (fist[bone] as Quaternion).angle_to(skeleton.get_bone_pose_rotation(index)) < .001 and bend(skeleton, bone) > float(relaxed[bone])
		_check(kept, "[boy] Grip survives LOD " + str(level))
	actor.cancel_action()
	_check(actor._combat_id.is_empty() and actor.clip == "idle", "[boy] Pause/interruption removes the controlled combat pose")


# Lines 98-145 of the old test: the adult player is the commissioned combat
# figure today, armed with the issued gear the game grants him.
func _test_adult_player(actor: Person) -> void:
	actor.configure("player", "italia", 22)
	dress(actor)
	actor._check_lod = 10000.0
	if not (is_instance_valid(actor.body) and AdultCast.accepts_combat("player", actor.active_model_path)):
		_check(false, "CHARACTER_MOTION_FIXTURE_FAIL: the adult player's commissioned combat figure (%s) is not installed; no adult poses measured" % AdultCast.combat_asset("player"))
		return
	actor.sample_pose("train", 0.40)
	var practice := actor.body.find_child("PracticeBlade", true, false) as Node3D
	_check((practice == null or not practice.visible) and not is_instance_valid(actor._blade) and actor._service_nodes.is_empty(), "Age alone never grants a weapon")
	actor.set_service_gear(true)
	actor.sample_pose("train", 0.40)
	var gladius := actor.body.find_child("ServiceGladius", true, false) as Node3D
	_check(gladius != null and gladius.visible and actor._service_nodes.size() == 2, "Explicit equipment controls the existing blade")
	# Real adult blade authorization and the issued shield are separate from
	# animation selection. The visual solver must never grant either item.
	var skeleton := _rig(actor)
	var attack_poses := {}
	for style: String in Motion.ARMED_ATTACKS:
		_check(actor.sample_armed_pose(style, .56), style + " can animate the explicitly equipped adult")
		skeleton = _rig(actor)
		var wrist := _point(skeleton, "Hand_R")
		attack_poses[str(wrist.snapped(Vector3.ONE * .01))] = true
		for bone in skeleton.get_bone_count():
			var parent := skeleton.get_bone_parent(bone)
			var pos := skeleton.get_bone_global_pose(bone).origin
			_check(pos.is_finite(), style + " has finite skeletal coordinates")
			if parent >= 0:
				_check(absf(pos.distance_to(skeleton.get_bone_global_pose(parent).origin) - skeleton.get_bone_rest(bone).origin.length()) < .0002, style + " keeps segment lengths")
	_check(attack_poses.size() == Motion.ARMED_ATTACKS.size(), "All armed moves produce distinct hand paths")
	actor.set_service_gear(false)
	_check(not actor.sample_armed_pose("thrust", .56), "An unequipped actor cannot select a blade pose")
	actor.set_service_gear(true)
	var guard_poses := {}
	for style: String in Motion.SHIELD_GUARDS:
		_check(actor.sample_armed_pose(style, .5), style + " uses the actual attached shield")
		var scutum := actor.body.find_child("ServiceScutum", true, false) as Node3D
		_check(scutum != null and scutum.visible, style + " shows the issued scutum")
		var shield_hand := _point(skeleton, "Hand_L")
		guard_poses[str(shield_hand.snapped(Vector3.ONE * .01))] = true
		_check(shield_hand.z > .08, style + " keeps the shield hand in front")
	_check(guard_poses.size() == Motion.SHIELD_GUARDS.size(), "Five shield directions have distinct positions")
	actor.sample_armed_pose("guard_high", .5)
	var shield_before := _point(skeleton, "Hand_L")
	actor._reload(3)
	skeleton = _rig(actor)
	_check(actor._armed_style == "guard_high" and _point(skeleton, "Hand_L").distance_to(shield_before) < .001, "Shield pose survives LOD replacement")
	actor.set_service_gear(false)
	_check(not actor.sample_armed_pose("guard_front", .5), "An absent shield cannot be visually equipped by a pose")
	actor.cancel_action()
	_test_drive(actor, "")


# The borrowed shield exists in the game only in the childhood (the boy).
func _test_borrowed_shield(actor: Person) -> void:
	actor.configure("player", "italia", 12)
	dress(actor)
	actor._check_lod = 10000.0
	if not is_meshy_boy(actor):
		_check(false, "CHARACTER_MOTION_FIXTURE_FAIL: reconfiguring the player to 12 did not restore the Meshy boy")
		return
	actor.set_loaned_gear(true)
	var skeleton := _rig(actor)
	var guard_clip := str((Person.PLAYER_YOUTH_CLIPS.block as Array)[0])
	var guard_poses := {}
	for style: String in Motion.SHIELD_GUARDS:
		_check(actor.sample_armed_pose(style, .5), "[boy] " + style + " uses the actual attached shield")
		_check(actor.animator.current_animation == guard_clip, "[boy] " + style + " plays his own Meshy guard clip " + guard_clip)
		var shield_hand := _point(skeleton, "Hand_L")
		guard_poses[str(shield_hand.snapped(Vector3.ONE * .01))] = true
		_check(shield_hand.z > .08, "[boy] " + style + " keeps the shield hand in front")
	_check(guard_poses.size() == Motion.SHIELD_GUARDS.size(), "[boy] Five shield directions have distinct positions: " + str(guard_poses.size()) + " distinct")
	actor.sample_armed_pose("guard_high", .5)
	var shield_before := _point(skeleton, "Hand_L")
	actor._reload(3)
	skeleton = _rig(actor)
	_check(actor._armed_style == "guard_high" and _point(skeleton, "Hand_L").distance_to(shield_before) < .001, "[boy] Shield pose survives LOD replacement")
	actor.set_loaned_gear(false)
	_check(not actor.sample_armed_pose("guard_front", .5), "[boy] An absent shield cannot be visually equipped by a pose")
	actor.cancel_action()
	_test_drive(actor, "[boy] ")


func _test_drive(actor: Person, tag: String) -> void:
	actor.drive(1.45)
	actor._process(0.10)
	_check(actor.clip == "march", tag + "Normal movement selects walking")
	actor.drive(3.8)
	actor._process(0.20)
	_check(actor.clip == "run", tag + "Fast movement selects running")
	actor.drive(0.0)
	actor._process(0.20)
	_check(actor.clip == "idle", tag + "Zero actual displacement settles into idle")


# The former hero's solver checks, unchanged, on the bodies the solver still
# poses today: the 12-year-old players of the other origins.
func _test_solver_body(origin: String) -> void:
	var actor := Person.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.configure("player", origin, 12)
	dress(actor)
	actor._check_lod = 10000.0
	var tag := "[" + origin + " solver] "
	if not is_solver_body(actor):
		_check(false, "CHARACTER_MOTION_FIXTURE_FAIL: the %s 12-year-old player is no villager body on the procedural solver (%s)" % [origin, actor.active_model_path])
		actor.free()
		return
	var skeleton := _rig(actor)
	actor.sample_pose("idle", 0.25)
	for side: String in ["L", "R"]:
		var wrist := _point(skeleton, "Hand_" + side)
		var elbow := _point(skeleton, "Forearm_" + side)
		var shoulder := _point(skeleton, "Arm_" + side)
		_check(absf(wrist.z - elbow.z) < 0.055, tag + "Idle wrist stays beside the body: " + side)
		_check(shoulder.y - wrist.y > 0.35, tag + "Relaxed arms extend down from the shoulder: " + side)
	var stance_error := 0.0
	for frame in 120:
		var phase := float(frame) / 120.0
		actor.sample_pose("march", phase)
		for side: String in ["L", "R"]:
			var offset := 0.0 if side == "R" else 0.5
			if fposmod(phase + offset, 1.0) < 0.53:
				var foot := skeleton.find_bone("Foot_" + side)
				stance_error = maxf(stance_error, absf(skeleton.get_bone_global_pose(foot).origin.y - skeleton.get_bone_global_rest(foot).origin.y))
	max_stance_error = maxf(max_stance_error, stance_error)
	_check(stance_error < 0.008, tag + "Planted walking feet retain their measured rest sole height; max error " + str(stance_error))
	# The planted foot recedes exactly as far as actual translation advances.
	for metres_per_second: float in [0.45, 1.0, 1.45]:
		var step := 0.005
		actor._motion.locomotion("march", 0.18, metres_per_second)
		var first := _point(skeleton, "Foot_R")
		var phase_delta: float = step * metres_per_second / actor._motion.gait_stride("march", metres_per_second)
		actor._motion.locomotion("march", 0.18 + phase_delta, metres_per_second)
		var second := _point(skeleton, "Foot_R")
		_check(absf((first.z - second.z) - metres_per_second * step) < 0.0004, tag + "Contact displacement matches analog speed " + str(metres_per_second))
	actor.sample_pose("march", 0.03)
	var front_foot := _point(skeleton, "Foot_R").z
	var back_hand := _point(skeleton, "Hand_R").z - _point(skeleton, "Arm_R").z
	_check(front_foot > 0.15 and back_hand < -0.05, tag + "Right hand counters the forward right leg")
	var signatures := {}
	for technique: String in Motion.TECHNIQUES:
		actor.sample_combat(technique, 0.42)
		var signature := ""
		for bone in skeleton.get_bone_count():
			var position := skeleton.get_bone_global_pose(bone).origin
			_check(position.is_finite(), tag + technique + " finite bone " + skeleton.get_bone_name(bone))
			var parent := skeleton.get_bone_parent(bone)
			if parent >= 0:
				var length := position.distance_to(skeleton.get_bone_global_pose(parent).origin)
				_check(absf(length - skeleton.get_bone_rest(bone).origin.length()) < 0.0001, tag + technique + " preserves limb length " + skeleton.get_bone_name(bone))
			if skeleton.get_bone_name(bone) in ["Hand_L", "Hand_R", "Foot_L", "Foot_R", "Head"]:
				signature += str(position.snapped(Vector3.ONE * 0.005))
		_check(not signatures.has(signature), tag + technique + " has a distinct measured pose")
		signatures[signature] = true
		if technique.ends_with("kick"):
			_check(_point(skeleton, "Foot_R").z > 0.45, tag + technique + " extends toward the authoritative forward target")
		else:
			_check(absf(_point(skeleton, "Foot_L").y - skeleton.get_bone_global_rest(skeleton.find_bone("Foot_L")).origin.y) < 0.008, tag + technique + " support foot stays planted")
	# Entering guard must not drag a supporting sole across the floor.
	# Observe the complete real solver cycle, including guard rise/recovery.
	for technique: String in Motion.TECHNIQUES:
		var drift := 0.0
		for frame in 81:
			actor.sample_combat(technique, float(frame) / 80.0)
			for side: String in ["L", "R"]:
				if side == "R" and technique.ends_with("kick"):
					continue
				var foot := skeleton.find_bone("Foot_" + side)
				var actual := skeleton.get_bone_global_pose(foot).origin
				var anchor := skeleton.get_bone_global_rest(foot).origin
				drift = maxf(drift, Vector2(actual.x - anchor.x, actual.z - anchor.z).length())
		_check(drift < .001, tag + technique + " support soles remain fixed throughout guard and recovery: " + str(drift))
	actor.sample_combat("uppercut_left", 0.42)
	var reference := _point(skeleton, "Hand_L")
	for level in 4:
		actor._reload(level)
		skeleton = _rig(actor)
		_check(_point(skeleton, "Hand_L").distance_to(reference) < 0.0001, tag + "Combat contact pose survives LOD " + str(level))
	actor.cancel_action()
	_check(actor._combat_id.is_empty() and actor.clip == "idle", tag + "Pause/interruption removes the controlled combat pose")
	_test_drive(actor, tag)
	actor.free()


## Whether a live-contact fixture is the figure the game shows for it today.
func _live_subject(person: Person, identity: String) -> bool:
	match identity:
		"hero":
			return is_meshy_boy(person)
		"companion":
			return is_instance_valid(person.body) and person.active_model_path.begins_with(MeshyCharacters.family_prefix(MeshyCharacters.YOUTH_FRIEND))
		"resident":
			return is_instance_valid(person.body) and AdultCast.complete_in_village(RESIDENT_ID) and AdultCast.accepts(RESIDENT_ID, person.active_model_path)
	return is_solver_body(person)


func _test_live_contact_transitions() -> void:
	# The former resident, an unnamed adult civilian man, has no admitted
	# figure today: he stays absent (and is reported), no body loads.
	var anonymous := Person.new()
	root.add_child(anonymous)
	anonymous.set_process(false)
	anonymous.configure_resident("italia", 32, "civilian_man", 0)
	_check(not is_instance_valid(anonymous.body) and anonymous.active_model_path.is_empty(), "An unnamed adult civilian has no admitted figure today and loads no body")
	anonymous.free()
	for identity: String in ["hero", "companion", "resident", "germania hero", "germania companion"]:
		var person := Person.new()
		root.add_child(person)
		person.position.y = .9
		person.set_process(false)
		match identity:
			"hero":
				person.configure("player", "italia", 12)
				dress(person)
			"companion":
				person.configure("companion", "italia", 12)
			"resident":
				person.configure_resident("italia", 32, "civilian_man", 0, null, "vil:" + RESIDENT_ID)
			"germania hero":
				person.configure("player", "germania", 12)
				dress(person)
			"germania companion":
				person.configure("companion", "germania", 12)
		if not _live_subject(person, identity):
			_check(false, "CHARACTER_MOTION_FIXTURE_FAIL: the live-contact " + identity + " is not today's figure (" + person.active_model_path + "); not measured")
			person.free()
			continue
		person._check_lod = 10000.0
		person.reset_motion()
		var previous := {}
		var release_angle := 0.0
		var lod_shift := 0.0
		var release_count := 0
		var finite := true
		for frame in 360:
			var pace := 1.45 if frame < 60 else (3.6 if frame < 300 else 0.0)
			var turn := 1.6 if frame < 180 else -1.6
			person.rotation.y += turn / 60.0
			person.position -= person.basis.z * pace / 60.0
			person.drive(pace, turn)
			person._process(1.0 / 60.0)
			var rig: Skeleton3D = person._motion.skeleton
			for side: String in ["L", "R"]:
				var foot := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Foot_" + side))
				var supported: bool = person.world_foot_supported(side)
				finite = finite and foot.is_finite()
				if previous.has(side) and previous[side].supported and not supported:
					var prior: Transform3D = previous[side].foot
					release_angle = maxf(release_angle, rad_to_deg(foot.basis.orthonormalized().get_rotation_quaternion().angle_to(prior.basis.orthonormalized().get_rotation_quaternion())))
					release_count += 1
				previous[side] = {"foot": foot, "supported": supported}
			if frame in [150, 260]:
				person._reload(1 if frame == 150 else 2)
				person._check_lod = 10000.0
				rig = person._motion.skeleton
				for side: String in ["L", "R"]:
					var foot := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("Foot_" + side))
					var before: Transform3D = previous[side].foot
					lod_shift = maxf(lod_shift, foot.origin.distance_to(before.origin))
		_check(finite and release_count > 6, identity + " has real finite support-to-swing observations: " + str(release_count) + " releases")
		_check(release_angle <= 20.0, identity + " releases its planted foot without an orientation snap: " + str(release_angle))
		_check(lod_shift <= .015, identity + " retains world foot contacts through LOD changes: " + str(lod_shift))
		print("LIVE_CONTACT_RESULT ", identity, " model=", person.active_model_path.get_file(), " releases=", release_count, " release_angle_deg=", release_angle, " lod_shift_m=", lod_shift)
		person.free()


func _test_lod_crossfade_continuity() -> void:
	# Real imported same-family rigs, not a synthetic animation stub.
	var actor := Person.new()
	root.add_child(actor)
	actor.configure("player", "italia", 12)
	dress(actor)
	actor.set_process(false)
	if not is_meshy_boy(actor):
		_check(false, "CHARACTER_MOTION_FIXTURE_FAIL: no Meshy boy for the LOD crossfade fixture")
		actor.free()
		return
	actor._check_lod = 10000.0
	actor.sample_pose("idle", 0.25)
	actor.drive(0.0)
	actor.set_conversation_focus(true)
	actor._process(0.04)
	var rig: Skeleton3D = actor._motion.skeleton
	var before: Array[Transform3D] = []
	rig.force_update_all_bone_transforms()
	for bone in rig.get_bone_count():
		before.append(rig.get_bone_global_pose(bone))
	var remaining: float = actor._motion._transition_remaining
	_check(remaining > 0.0, "LOD crossfade fixture is partway through a real conversation transition")
	actor._reload(1)
	rig = actor._motion.skeleton
	rig.force_update_all_bone_transforms()
	var max_shift := 0.0
	var max_angle := 0.0
	_check(rig.get_bone_count() == before.size(), "Compatible LOD retains skeleton topology")
	for bone in mini(rig.get_bone_count(), before.size()):
		var pose := rig.get_bone_global_pose(bone)
		max_shift = maxf(max_shift, pose.origin.distance_to(before[bone].origin))
		max_angle = maxf(max_angle, rad_to_deg(pose.basis.orthonormalized().get_rotation_quaternion().angle_to(before[bone].basis.orthonormalized().get_rotation_quaternion())))
	_check(max_shift < 0.001 and max_angle < 0.1, "LOD swap preserves displayed transition pose: " + str(max_shift) + " m, " + str(max_angle) + " deg")
	_check(is_equal_approx(actor._motion._transition_remaining, remaining), "LOD swap does not restart or terminate crossfade")
	actor._process(0.01)
	_check(is_equal_approx(actor._motion._transition_remaining, remaining - 0.01), "Crossfade clock continues after replacement")
	actor._process(remaining)
	_check(actor._motion._transition_remaining == 0.0, "Crossfade still reaches its normal end")
	actor.free()


func _test_first_gait_cycle() -> void:
	# Start at the actual first frame, without a warm-up cycle. A release
	# correction must not invent a one-frame delay in the first swing. The
	# first frame is the right heel strike: phase 0 of the solver's own cycle,
	# the clip's measured strike on the Meshy boy (where the foot lock counts
	# its stance from).
	for subject: String in ["boy", "germania"]:
		var tag := "[boy] " if subject == "boy" else "[germania solver] "
		for action: String in ["march", "run"]:
			for hz: float in [30.0, 60.0, 120.0]:
				var person := Person.new()
				root.add_child(person)
				person.position.y = .9
				person.configure("player", "italia" if subject == "boy" else "germania", 12)
				dress(person)
				person.set_process(false)
				if not (is_meshy_boy(person) if subject == "boy" else is_solver_body(person)):
					_check(false, "CHARACTER_MOTION_FIXTURE_FAIL: no " + subject + " figure for the first gait cycle (" + person.active_model_path + ")")
					person.free()
					continue
				person._check_lod = 10000.0
				person.reset_motion()
				var speed := 1.45 if action == "march" else 3.6
				person.drive(speed)
				person._play(action, person._contact_offset(action), 0.0)
				var seconds: float = person.locomotion_stride(action) / speed
				var count := ceili(seconds * hz)
				var delta := seconds / float(count)
				var first: Array[Transform3D] = []
				var seam := 0.0
				var support_slip := 0.0
				var anchors := {}
				# Frames with a planted foot: without any, a zero slip measures nothing.
				var planted := {"L": 0, "R": 0}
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
							planted[side] += 1
							var foot := rig.global_transform * _point(rig, "Foot_" + side)
							var anchor: Vector3 = anchors.get(side, foot)
							support_slip = maxf(support_slip, foot.distance_to(anchor))
							anchors[side] = anchor
						else:
							anchors.erase(side)
				_check(seam < .001, tag + action + " repeats its first pose at " + str(hz) + " Hz: " + str(seam))
				_check(int(planted.L) > 0 and int(planted.R) > 0, tag + action + " observes a planted left and right foot at " + str(hz) + " Hz: " + str(planted))
				_check(support_slip < .015, tag + action + " retains planted feet at " + str(hz) + " Hz: " + str(support_slip))
				print("FIRST_GAIT_CYCLE ", subject, " ", action, " hz=", hz, " seam_m=", seam, " support_slip_m=", support_slip, " planted_frames=", planted)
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
		person.configure_resident("italia", 35, "civilian_man", 3, null, "vil:" + RESIDENT_ID)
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


## The resident's work clip is the one the game plays for "work": a Meshy
## figure on its own clips takes it from the Meshy library (CLIP_VARIANTS).
func _check_ready_crossfade(actor: Person, reference: Person) -> bool:
	var ready: bool = actor._motion.available and reference._motion.available and is_instance_valid(actor.animator) and is_instance_valid(reference.animator) and AdultCast.accepts(RESIDENT_ID, actor.active_model_path)
	if ready:
		ready = actor.can_play(actor._clip_variant("work")) and reference.can_play(reference._clip_variant("work")) and actor._motion.skeleton.get_bone_count()==reference._motion.skeleton.get_bone_count()
	_check(ready,"Single crossfade fixture uses a real bound resident work clip (" + RESIDENT_ID + ")")
	return ready
