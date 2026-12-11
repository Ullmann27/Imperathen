extends SceneTree
## Natural motion of the figures the game actually shows today.
##
## Until 04.12.2026 this test measured the generic youth hero_quality_*.glb and
## the anonymous frontier_civilian_woman body. Neither is admitted any more:
## the 12-year-old player of Valdora is the commissioned Meshy boy
## (story_player_youth, dressed by GameWorld._sync_state through
## configure_meshy_youth), and an unnamed adult civilian has no figure of her
## own (AdultCast, VillagePerson._path; she stays absent and is reported).
## Owner order of 10.12.2026: old figure tests are moved to today's figures
## without switching any check off. Every former check is kept below; where
## today's figure works differently the check measures the same property on
## the path the game really uses, and a capability the figure does not have
## (the headbutt: no Meshy clip) is asserted as absent, never posed.
const Person = preload("res://scripts/visuals/village_person.gd")
const Motion = preload("res://scripts/visuals/character_motion.gd")
const Combat = preload("res://scripts/domain/combat_actions.gd")
const YouthOutfit = preload("res://scripts/visuals/youth_outfit.gd")
const MeshyCharacters = preload("res://scripts/visuals/meshy_character_registry.gd")
const MeshyMotions = preload("res://scripts/visuals/meshy_motion_library.gd")
const AdultCast = preload("res://scripts/visuals/adult_cast.gd")
## Band I childhood (Childhood.enabled: the village has "childhood"), for which
## YouthOutfit.for_state chooses the Meshy boy.
const CHILDHOOD := {"village": {"childhood": {}}}
## The same childhood as the domain reads it for the player (origin and age).
const PLAYED_CHILDHOOD := {"origin_id": "italia", "player": {"age": 12}, "village": {"childhood": {}}}
## The resident who idles, talks in a focused conversation and walks: a named
## village adult in her own Meshy figure, built like village_life_world.gd does
## (configure_resident(..., "vil:aurelia")). Staged in the npc-regressions job.
const RESIDENT_ID := "aurelia"
## Finger joints that close the boy's striking fist in the Meshy strike clips.
const FIST_BONES := ["RightHandIndex1", "RightHandIndex2", "RightHandMiddle1", "RightHandMiddle2", "LeftHandIndex1", "LeftHandIndex2"]
class TrackedResident extends Person:
	var loaded_paths: Array[String] = []
	func _instantiate(path: String) -> Node3D:
		loaded_paths.append(path)
		return super._instantiate(path)

var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func rig(person: Person) -> Skeleton3D:
	return person.body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D

func joint(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin

func clip_fingerprint(animation: Animation) -> PackedByteArray:
	var tracks := []
	for track in animation.get_track_count():
		var values := []
		for key in animation.track_get_key_count(track):
			values.append([animation.track_get_key_time(track,key),animation.track_get_key_value(track,key)])
		tracks.append([animation.track_get_type(track),animation.track_get_path(track),values])
	return var_to_bytes([animation.length,tracks])

## As GameWorld._sync_state: configure, then the outfit the state asks for.
## For the other origins configure_meshy_youth changes nothing (no Meshy youth).
func dress(person: Person) -> void:
	person.configure_meshy_youth(true, YouthOutfit.for_state(CHILDHOOD))

func is_meshy_boy(person: Person) -> bool:
	return is_instance_valid(person.animator) and person.meshy_asset_id == MeshyCharacters.PLAYER_YOUTH and person.active_model_path.begins_with(MeshyCharacters.family_prefix(MeshyCharacters.PLAYER_YOUTH))

## Bend of a joint away from its rest orientation, in radians.
func bend(skeleton: Skeleton3D, bone: String) -> float:
	var index := skeleton.find_bone(bone)
	return skeleton.get_bone_rest(index).basis.get_rotation_quaternion().angle_to(skeleton.get_bone_pose_rotation(index))

func finish() -> void:
	Person.settle_background_work()
	print("NATURAL_MOTION_TEST ", checks, " checks, ", failures, " failed")
	quit(0 if failures==0 else 1)

func run() -> void:
	var person := Person.new()
	root.add_child(person)
	person.set_process(false)
	person.configure("player", "italia", 12)
	dress(person)
	if not is_meshy_boy(person):
		check(false, "NATURAL_MOTION_FIXTURE_FAIL: the Meshy player youth (story_player_youth) is not installed; no poses measured")
		person.free()
		finish()
		return
	# The boy's own file, read past the cache: MeshyMotions.ground_own sets the
	# shared imported march and run on the floor in place.
	var source_path := person.active_model_path
	var original := (ResourceLoader.load(source_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene).instantiate() as Node3D
	var original_player := original.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var original_idle := original_player.get_animation("idle")
	var fingerprint := clip_fingerprint(original_idle)
	# The imported resource every live boy shares (the old test's load()).
	var shared := (load(source_path) as PackedScene).instantiate() as Node3D
	var shared_idle := (shared.find_child("AnimationPlayer", true, false) as AnimationPlayer).get_animation("idle")
	print("NATURAL_MOTION_FIGURE player=", source_path)
	check(fingerprint == clip_fingerprint(person.animator.get_animation("idle")), "The integrated pose solver preserves the imported animation tracks")
	check(person._motion.available and not person._motion.civilian and person._uses_owner_civilian(), "The actual Meshy actor's own clips are the single pose owner of the actual skeleton; no procedural civilian solver")
	for action: String in ["idle", "march", "run"]:
		var old_clip := original_player.get_animation(action)
		var new_clip := person.animator.get_animation(action)
		# Two documented game changes: the closed walk loop (OWNER_LOOP_GAPS)
		# and the hips set on the floor (ground.json "own"). Nothing else.
		var gap := float((MeshyCharacters.OWNER_LOOP_GAPS.get(MeshyCharacters.PLAYER_YOUTH, {}) as Dictionary).get(action, 0.0))
		var lift := Vector3(0, float(MeshyMotions.own_ground(MeshyCharacters.PLAYER_YOUTH).get(action, 0.0)), 0)
		var preserved := is_equal_approx(old_clip.length + gap, new_clip.length) and old_clip.get_track_count() == new_clip.get_track_count()
		for track in old_clip.get_track_count():
			var hips := old_clip.track_get_type(track) == Animation.TYPE_POSITION_3D and str(old_clip.track_get_path(track)).ends_with(":Pelvis")
			preserved = preserved and old_clip.track_get_path(track) == new_clip.track_get_path(track) and old_clip.track_get_key_count(track) == new_clip.track_get_key_count(track)
			for key in old_clip.track_get_key_count(track):
				preserved = preserved and old_clip.track_get_key_time(track, key) == new_clip.track_get_key_time(track, key)
				if hips:
					preserved = preserved and (old_clip.track_get_key_value(track, key) + lift).is_equal_approx(new_clip.track_get_key_value(track, key))
				else:
					preserved = preserved and old_clip.track_get_key_value(track, key) == new_clip.track_get_key_value(track, key)
		check(preserved, action+" preserves all imported tracks and timing while the single solver controls the actual skeleton (loop gap %.4f s, hips %.4f m)" % [gap, lift.y])
	for origin: String in ["italia", "germania", "han", "wa", "vistula"]:
		person.configure("player", origin, 12)
		dress(person)
		for level in [0, 3]:
			person._reload(level)
			var skeleton := rig(person)
			person.sample_pose("idle", .25)
			for side: String in ["L", "R"]:
				var shoulder := joint(skeleton, "Arm_"+side)
				var elbow := joint(skeleton, "Forearm_"+side)
				var wrist := joint(skeleton, "Hand_"+side)
				var length := shoulder.distance_to(elbow)+elbow.distance_to(wrist)
				check(wrist.y < shoulder.y-length*.85 and absf(wrist.z-shoulder.z)<length*.2, "%s LOD%d idle %s wrist hangs beside the torso" % [origin, level, side])
			# Phase 0 is the right heel strike, as the game's foot lock counts it
			# (_contact_offset: the Meshy walk strikes later in its clip).
			var offset := person._contact_offset("march")
			for phase: float in [0, .5]:
				person.sample_pose("march", fposmod(offset+phase, 1.0))
				var left := joint(skeleton,"Hand_L").z-joint(skeleton,"Arm_L").z
				var right := joint(skeleton,"Hand_R").z-joint(skeleton,"Arm_R").z
				check(left*right<-.002 and (left>0)==(phase==0), "%s LOD%d real arm swing alternates around the torso" % [origin, level])
	person.configure("player", "italia", 12)
	dress(person)
	person._reload(0)
	check(is_meshy_boy(person), "The Valdora player is the Meshy boy again after the other origins")
	var skeleton := rig(person)
	person.sample_pose("march", 0)
	var spine_before := skeleton.get_bone_pose_rotation(skeleton.find_bone("Spine"))
	var head_before := skeleton.get_bone_pose_rotation(skeleton.find_bone("Head"))
	person.sample_pose("march", .25)
	check(spine_before.angle_to(skeleton.get_bone_pose_rotation(skeleton.find_bone("Spine")))>.01, "Walking retains actual spine counter-motion")
	check(head_before.angle_to(skeleton.get_bone_pose_rotation(skeleton.find_bone("Head")))>.01, "Walking retains actual head counter-motion")
	var signatures := {}
	var foot_heights := {}
	var offered: Array[String] = []
	for action: String in Motion.TECHNIQUES:
		if not YouthOutfit.shows_technique(CHILDHOOD, action):
			# No Meshy clip: the boy is not offered the technique, and the test
			# does not pose it (that would measure an invented pose).
			check(not Person.PLAYER_YOUTH_TECHNIQUES.has(action) and action in YouthOutfit.MESHY_WITHOUT_CLIP, action+" has no Meshy clip and is not offered to the Meshy boy")
			continue
		offered.append(action)
		var strike: Array = Person.PLAYER_YOUTH_TECHNIQUES[action]
		check(person.cue_unarmed(action), action+" is an available actual animation cue")
		# The domain's clock for the boy who plays the childhood: his own clip
		# from guard to guard at the clip's own speed (11.12.2026); a parked
		# technique (Person.NATURAL_TEMPO_PARKED) keeps the shared clock.
		var domain_seconds := Combat.duration(action, PLAYED_CHILDHOOD)
		check(is_equal_approx(person._combat_duration, domain_seconds), action+" visual cue duration matches the authoritative recovery contract")
		check(action in Person.NATURAL_TEMPO_PARKED or is_equal_approx(domain_seconds, float(strike[3]) - float(strike[1])), action+" lasts its Meshy clip from guard to guard at the clip's own speed")
		# The kicking foot of the Meshy clip (the step-in high kick kicks left),
		# at its highest over the technique: each clip lands its blow at its
		# own share of the technique since it plays at its own speed.
		var kicking := str(strike[4]) if not str(strike[4]).is_empty() else "R"
		var highest := -INF
		for step in 21:
			person.sample_pose(action, step / 20.0)
			highest = maxf(highest, joint(skeleton,"Foot_"+kicking).y)
		foot_heights[action] = highest
		person.sample_pose(action, .4)
		check(person.animator.current_animation == str(strike[0]), action+" plays its own Meshy clip "+str(strike[0]))
		var pose := []
		for bone: String in ["Hand_L", "Hand_R", "Foot_R", "Head"]:
			pose.append(joint(skeleton,bone))
		signatures[var_to_str(pose)] = true
		var blade := person.body.find_child("PracticeBlade",true,false) as Node3D
		check((blade == null or not blade.visible) and not is_instance_valid(person._blade), action+" remains unarmed")
		person._reload(3)
		check(person.clip==action and is_equal_approx(person.phase,.4) and person._combat_id==action and person._combat_external, action+" keeps the authoritative sampled impact pose across LOD changes")
		person._reload(0)
		skeleton = rig(person)
	check(offered.size() + YouthOutfit.MESHY_WITHOUT_CLIP.size() == Motion.TECHNIQUES.size(), "Every technique is either offered with its own Meshy clip or reported without one")
	check(signatures.size()==offered.size(), "All %d offered techniques have distinct actual skeletal impact poses" % offered.size())
	check(float(foot_heights.high_kick)>float(foot_heights.front_kick)+.20, "High kick raises the actual foot above the front-kick height")
	person.sample_combat("hook_left", .4)
	var authoritative_hand := joint(skeleton, "Hand_L")
	person._process(2.0)
	check(person._combat_external and is_equal_approx(person.phase,.4) and joint(skeleton,"Hand_L").distance_to(authoritative_hand)<.0001, "Render updates cannot advance a combat pose sampled from the model clock")
	person.cue_unarmed("jab_left")
	# The jab lasts its clip from guard to guard (1.0 s at its own speed);
	# the old 0.8 s kept 0.18 s after the shared 0.62 s.
	person._process(person._combat_duration + .18)
	check(person.clip=="idle", "Completed technique returns to normal locomotion")
	var previous := person.clip
	check(not person.cue_unarmed("invalid") and person.clip==previous, "Unknown actions do not replace a valid pose")
	var neighbour := Person.new()
	root.add_child(neighbour)
	neighbour.set_process(false)
	neighbour.configure("player", "italia", 12)
	dress(neighbour)
	check(is_meshy_boy(neighbour), "The second live actor is the same Meshy boy")
	check(person.animator.get_animation("idle")==neighbour.animator.get_animation("idle"), "Live actors share imported animation resources without rebaking them")
	check(person._motion != neighbour._motion and person._motion.skeleton != neighbour._motion.skeleton, "Each visible actor owns its own skeletal pose")
	check(fingerprint==clip_fingerprint(shared_idle), "Original source idle animation remains unchanged")
	person.set_loaned_gear(true)
	var helmet := person.body.find_child("LoanedPracticeHelmet", true, false) as BoneAttachment3D
	var shield := person.body.find_child("LoanedPracticeShield", true, false) as BoneAttachment3D
	check(helmet!=null and shield!=null and helmet.bone_name=="Head" and shield.bone_name=="Hand_L", "Borrowed helmet and practice shield follow actual named bones")
	check(helmet.visible and shield.visible and not helmet.override_pose and not shield.override_pose, "Borrowed props do not override the actor's pose")
	await process_frame
	check(helmet.global_position.distance_to(skeleton.global_transform * joint(skeleton, "Head")) < .001, "The visible borrowed helmet follows the actual head transform")
	check(shield.global_position.distance_to(skeleton.global_transform * joint(skeleton, "Hand_L")) < .001, "The visible borrowed shield follows the actual left hand transform")
	var props := person.body.find_children("LoanedPractice*", "BoneAttachment3D", true, false).size()
	person.set_loaned_gear(true)
	check(person.body.find_children("LoanedPractice*", "BoneAttachment3D", true, false).size()==props, "Repeated state sync does not duplicate borrowed props")
	person.sample_pose("jab_right", .4)
	await process_frame
	check(shield.global_position.distance_to(skeleton.global_transform * joint(skeleton, "Hand_L")) < .001, "Borrowed shield follows the Meshy strike clip's moving guard hand")
	# The striking fist at LOD0, and the same joints of the relaxed idle hand.
	var fist := {}
	for bone: String in FIST_BONES:
		fist[bone] = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
	neighbour.sample_pose("idle", .25)
	var relaxed := {}
	for bone: String in FIST_BONES:
		relaxed[bone] = bend(rig(neighbour), bone)
	person._reload(3)
	helmet = person.body.find_child("LoanedPracticeHelmet", true, false) as BoneAttachment3D
	shield = person.body.find_child("LoanedPracticeShield", true, false) as BoneAttachment3D
	check(helmet!=null and shield!=null and helmet.visible and shield.visible and person.clip=="jab_right", "LOD reload retains the loaned props and active motion")
	# The old body closed its hand with a HandGrip morph; the Meshy boy closes
	# it with his strike clip's own finger keys. The low LOD must keep that fist:
	# the same joint rotations as LOD0 and every joint more closed than at rest.
	var low_skeleton := rig(person)
	var fist_kept := not person._hands.engaged and person._hands._targets.is_empty()
	for bone: String in FIST_BONES:
		var index := low_skeleton.find_bone(bone)
		fist_kept = fist_kept and index >= 0 and (fist[bone] as Quaternion).angle_to(low_skeleton.get_bone_pose_rotation(index)) < .001 and bend(low_skeleton, bone) > float(relaxed[bone])
	check(fist_kept, "Loaned gear retains the Meshy clip's closed striking hand at the low LOD")
	person.set_loaned_gear(false)
	check(not helmet.visible and not shield.visible, "Returning loaned gear removes it from the actual scene")
	var loaned_blade := person.body.find_child("PracticeBlade",true,false) as Node3D
	check((loaned_blade == null or not loaned_blade.visible) and not is_instance_valid(person._blade), "Loaned practice gear does not expose a blade")
	var camera := Camera3D.new()
	root.add_child(camera)
	# The former subject, an unnamed adult civilian woman, has no admitted
	# figure today: she stays absent (and is reported), no frontier body loads.
	var anonymous := TrackedResident.new()
	root.add_child(anonymous)
	anonymous.set_process(false)
	anonymous.profile = "low"
	anonymous.position = Vector3(0, 0, 12)
	anonymous.configure_resident("italia", 42, "civilian_woman", 5, camera)
	check(anonymous.loaded_paths.is_empty() and not is_instance_valid(anonymous.body) and anonymous.active_model_path.is_empty(), "An unnamed adult civilian has no admitted figure today and loads no frontier body")
	anonymous.free()
	var resident_asset := str(MeshyCharacters.OWNER_STORY[RESIDENT_ID])
	var resident := TrackedResident.new()
	root.add_child(resident)
	resident.set_process(false)
	resident.profile = "low"
	resident.position = Vector3(0, 0, 12)
	if not AdultCast.complete_in_village(RESIDENT_ID):
		check(false, "NATURAL_MOTION_RESIDENT_BLOCKED: Aurelia's own Meshy figure (%s_0..3.glb) is not installed; no resident poses measured" % resident_asset)
	else:
		resident.configure_resident("italia", 42, "civilian_woman", 5, camera, "vil:" + RESIDENT_ID)
		print("NATURAL_MOTION_FIGURE resident=", resident.active_model_path)
		check(resident.loaded_paths == [MeshyCharacters.tier_path(resident_asset, 2)] and AdultCast.accepts(RESIDENT_ID, resident.active_model_path) and resident.detail == 2, "Resident construction loads only the correct appearance and camera/profile LOD")
		check(resident.identity == "resident_" + RESIDENT_ID and resident.resident_id == RESIDENT_ID and resident.age == 42 and resident.profile == "low", "Atomic resident construction retains its complete identity and profile")
		resident.configure_resident("italia", 42, "civilian_woman", 5, camera, "vil:" + RESIDENT_ID)
		check(resident.loaded_paths.size() == 1, "Repeated resident configuration does not load another body")
		resident.sample_pose("march", .25)
		camera.position = resident.position + Vector3(0, 0, 1)
		resident.refresh_lod(camera)
		check(resident.detail == 0 and resident.clip == "march" and is_equal_approx(resident.phase, .25) and resident.active_model_path == MeshyCharacters.tier_path(resident_asset, 0), "A nearby resident still upgrades normally without losing animation phase")
		# Grounded standing and speech use the actual skeleton, not a moving
		# whole-model transform. A long conversation must not time out.
		resident.sample_pose("idle", .15)
		var standing_rig := rig(resident)
		var pelvis_before := joint(standing_rig,"Pelvis")
		var head_rotation := standing_rig.get_bone_pose_rotation(standing_rig.find_bone("Head"))
		var planted := joint(standing_rig,"Foot_L")
		resident.sample_pose("idle", .65)
		check(joint(standing_rig,"Pelvis").distance_to(pelvis_before) > .006, "Idle shifts body weight through the actual pelvis")
		check(head_rotation.angle_to(standing_rig.get_bone_pose_rotation(standing_rig.find_bone("Head"))) > .015, "Idle includes changing head orientation")
		check(joint(standing_rig,"Foot_L").distance_to(planted) < .012, "Idle weight shift preserves the support foot")
		resident.sample_pose("talk",0.0)
		var hand_l := joint(standing_rig,"Hand_L")
		var hand_r := joint(standing_rig,"Hand_R")
		resident.sample_pose("talk",.5)
		check(maxf(hand_l.distance_to(joint(standing_rig,"Hand_L")),hand_r.distance_to(joint(standing_rig,"Hand_R"))) > .06, "Speech produces an actual arm gesture")
		resident._check_lod = 10000.0
		resident.set_conversation_focus(true)
		for tick in 25:
			resident._process(.20)
		check(resident.clip == "talk" and resident._conversation_focused, "A focused dialogue stays animated beyond one imported clip duration")
		resident.set_conversation_focus(false)
		check(resident.clip == "idle" and not resident._conversation_focused, "Leaving dialogue settles into idle")
		resident.set_conversation_focus(true)
		resident.drive(1.2)
		check(resident.clip == "march" and not resident._conversation_focused, "Actual locomotion interrupts stationary speech")
	resident.free()
	camera.free()
	neighbour.free()
	person.free()
	original.free()
	shared.free()
	finish()
