extends SceneTree
## Source-specific integration: actual imported original model and runtime
## playback route, not a substitute skin or a synthetic Skeleton3D.
const Person = preload("res://scripts/visuals/village_person.gd")
const YouthSoleContact = preload("res://scripts/visuals/youth_sole_contact.gd")
const CLIPS := ["march","run","jab_left","jab_right","hook_left","hook_right","uppercut_left","uppercut_right","front_kick","side_kick","block"]
const FISTS := ["jab_left","jab_right","hook_left","hook_right","uppercut_left","uppercut_right","front_kick","side_kick"]
var failures: Array[String] = []
var checks: int = 0
var max_segment_error: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("YOUTH_MOCAP_FAIL: "+label)


func _sample(rig: Skeleton3D) -> Array[Transform3D]:
	rig.force_update_all_bone_transforms()
	var result: Array[Transform3D] = []
	for index in rig.get_bone_count():
		var pose: Transform3D = rig.get_bone_global_pose(index)
		result.append(pose)
		_check(pose.is_finite(),"Finite pose "+rig.get_bone_name(index))
		var parent: int = rig.get_bone_parent(index)
		if parent >= 0:
			var actual: float = pose.origin.distance_to(rig.get_bone_global_pose(parent).origin)
			var expected: float = rig.get_bone_rest(index).origin.length()
			max_segment_error = maxf(max_segment_error,absf(actual-expected))
	return result


func _run() -> void:
	# Every installed outfit of the original youth carries the same rig and
	# MoCap clips; the armoured original is required, the civilian variant
	# (D-032) is checked whenever it is installed.
	var outfits: Array[String] = ["armoured"]
	if Person.youth_outfit_installed("civil"):
		outfits.append("civil")
	for outfit: String in outfits:
		_run_outfit(outfit)
	_check(max_segment_error<=0.005,"Unchanged anatomical joint lengths")
	print("YOUTH_MOCAP_RUNTIME_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"outfits":outfits,"max_segment_error_m":max_segment_error,"visual_quality_approved":false,"physical_fold7":false}))
	print("YOUTH_MOCAP_RUNTIME_PASS" if failures.is_empty() else "YOUTH_MOCAP_RUNTIME_FAIL")
	quit(0 if failures.is_empty() else 1)


func _run_outfit(outfit: String) -> void:
	var report_path: String = Person.MESHY_YOUTH_OUTFITS[outfit].motion
	var proof: Variant = JSON.parse_string(FileAccess.get_file_as_string(report_path))
	_check(proof is Dictionary and int(proof.get("rig_joints",0))==35,"Actual motion source manifest "+outfit)
	if not proof is Dictionary:
		return
	var actor := Person.new()
	root.add_child(actor)
	# VillagePerson places its model 0.9 m below the physics capsule's
	# centre. Match the production standing placement above floor y = 0.
	actor.position.y = 0.9
	actor.set_process(false)
	actor.configure("player","italia",12)
	_check(actor.configure_meshy_youth(true,outfit),"Original youth complete "+outfit)
	_check(actor.youth_outfit==outfit,"Requested outfit shown "+outfit)
	for level in 4:
		actor._reload(level)
		actor.set_process(false)
		_check(actor.active_model_path==String(Person.MESHY_YOUTH_OUTFITS[outfit].path)%level,"Exact %s LOD %d"%[outfit,level])
		_check(actor._uses_youth_mocap(),"Original mocap route active")
		var rig: Skeleton3D = actor._motion.skeleton
		if not is_instance_valid(rig) or not is_instance_valid(actor.animator):
			_check(false,"Real skin and animation player available")
			continue
		_check(rig.get_bone_count()==35,"35 real joints at LOD %d"%level)
		for action: String in CLIPS:
			_check(actor.animator.has_animation(action),"Imported "+action)
			if not actor.animator.has_animation(action):
				continue
			var anim: Animation = actor.animator.get_animation(action)
			var samples: int = maxi(2,ceili(anim.length*60.0))
			var first: Array[Transform3D] = []
			var last: Array[Transform3D] = []
			var moved: float = 0.0
			for index in range(samples+1):
				var phase: float = float(index)/float(samples)
				# Advance the same blend clock as production; a manually sampled
				# headless actor does not receive its ordinary _process callback.
				actor._motion.advance(1.0/60.0)
				if action in FISTS:
					actor.sample_combat(action,phase)
					if index==int(samples/2):
						_check(actor.animator.current_animation==action,"Domain selects actual captured action: "+action)
				else:
					actor.sample_pose(action,phase)
				var current: Array[Transform3D] = _sample(rig)
				if index==0:
					first=current
				else:
					for joint in current.size():
						moved=maxf(moved,current[joint].origin.distance_to(first[joint].origin))
				last=current
			_check(moved>0.025,"Real non-frozen motion: "+action)
			if action == "block":
				_check(actor.animator.get_animation("block").loop_mode == Animation.LOOP_NONE,"Captured block is one-shot")
			if action in FISTS:
				actor.cancel_action()
			if action in ["march","run"]:
				_check(absf(actor.locomotion_stride(action)-float(proof.gaits[action].stride_m))<0.001,"Measured stride synchronized")
				var seam: float = 0.0
				for joint in first.size():
					seam=maxf(seam,first[joint].origin.distance_to(last[joint].origin))
				_check(seam<0.03,"Closed gait cycle "+action)
		var fall: Variant = proof.lods[level].get("death_grounding")
		# Older reference artifacts remain measurable, but a newly grounded
		# derivative must carry the exact surface evidence and pass import.
		if fall is Dictionary:
			_check(bool(fall.get("original_derivative_prefix_preserved",false)),"Grounding preserves original derivative bytes")
			_check(bool(fall.get("other_animations_preserved",false)),"Grounding leaves non-death clips unchanged")
			_check(float(fall.after.max_hull_penetration_m)<=.01,"Offline fall surface penetration <= 1 cm")
			actor.youth_ground_floor_y = 0.0
			var death_duration: float = actor.animator.get_animation("death").length
			var death_frames := maxi(2,ceili(death_duration*60.0))
			var lowest_death := INF
			for frame in range(death_frames+1):
				actor.sample_pose("death",float(frame)/float(death_frames))
				lowest_death = minf(lowest_death,actor._youth_soles.measure_lowest())
			print("YOUTH_IMPORTED_FALL ",outfit," LOD ",level," lowest_m=",lowest_death)
			_check(is_finite(lowest_death) and lowest_death>=-.01,"Imported fall sole remains within existing 1 cm floor limit")
			actor.reset_motion()
		# Evaluate the actual skinned sandals after a known floor correction.
		# The renderer must not change the CharacterBody or erase run flight.
		var skin_review: Dictionary = proof.lods[level].get("surface_review",{})
		_check(int(skin_review.get("pose_samples",0))>0,"Actual surface-edge audit present at LOD %d"%level)
		var weapon_review: Dictionary=proof.lods[level].get("weapon_review",{})
		_check(bool(weapon_review.get("separate_weapon_geometry_removed",false)),"Unarmed source has no separate blade geometry")
		var blade: Node=actor.body.find_child("PracticeBlade",true,false)
		_check(blade==null or not blade is MeshInstance3D,"No rendered original weapon mesh at LOD %d"%level)
		_check(actor.animator.has_animation("idle"),"Mesh-calibrated idle is present")
		var idle_review: Dictionary=proof.lods[level].get("clips",{}).get("idle",{})
		_check(int(idle_review.get("frames",0))>0 and is_finite(float(idle_review.get("max_two_sole_height_difference_m",INF))),"Actual neutral sole heights are measured")
		_check(not actor._youth_soles.samples.is_empty(),"Real skinned sole samples at LOD %d"%level)
		var planes: Dictionary=proof.lods[level].get("sole_planes",{})
		_check(planes.has("L") and planes.has("R"),"Calibrated sandal sole planes reported at LOD %d"%level)
		_check(actor._youth_soles.sole_planes.size()==2 and actor._youth_soles.slab_sample_count>0,"Actual sandal slab sampled for grounding at LOD %d"%level)
		for action: String in ["idle","march","run","block"]:
			for f in [0.0,.25,.5,.75]:
				actor.sample_pose(action,f)
				var lowest: float=actor._youth_soles.measure_lowest()
				_check(is_finite(lowest),"Finite rendered sole "+action)
				if not is_finite(lowest):
					continue
				var airborne: float=actor._youth_soles.clearance(action,f)
				var root_position := actor.global_position
				# Deliberately offset the support plane by 3 cm to exercise
				# the corrective path independently of the clip's baseline.
				var ground := lowest-.03-airborne
				actor._youth_soles.apply_to_floor(ground,action,f)
				_check(absf(actor._youth_soles.measure_lowest()-(ground+.003+airborne))<.002,"Sole target including recorded flight "+action)
				_check(actor.global_position.is_equal_approx(root_position),"Sole correction does not move actor root")
				actor._motion.skeleton.force_update_all_bone_transforms()
				_sample(actor._motion.skeleton)
		if outfit=="civil":
			# The civilian build keeps no armour or weapon and ships the wool tunic.
			var body := actor.body.find_child("MeshyYouthBody",true,false) as MeshInstance3D
			var wool := false
			for i in body.mesh.get_surface_count():
				var material := body.mesh.surface_get_material(i)
				wool = wool or (material != null and material.resource_name == "YouthCivilWool")
			_check(wool,"Civilian wool tunic surface at LOD %d"%level)
			var sole_civil: Dictionary = proof.lods[level].get("sole_planes",{})
			var armoured_report: Dictionary = YouthSoleContact.motion_report(Person.MESHY_YOUTH_OUTFITS.armoured.motion)
			if armoured_report.has("lods"):
				_check(JSON.stringify(sole_civil)==JSON.stringify(armoured_report.lods[level].get("sole_planes",{})),"Civil sole planes equal the armoured calibration at LOD %d"%level)
	actor.free()
