extends SceneTree
## Real imported cloth and fall geometry at 60 Hz, child/adult and all four LODs.
## The child is the production childhood player (YouthOutfit.for_state: the
## Meshy boy); the adult is whatever the production adult player path loads.
const Person=preload("res://scripts/visuals/village_person.gd")
const Motion=preload("res://scripts/visuals/character_motion.gd")
const SkinFixture=preload("res://tests/motion_skin_measurement.gd")
const YouthOutfit=preload("res://scripts/visuals/youth_outfit.gd")
## Finger joints are posed by the hand grip on every figure; they do not tell
## a played clip from a computed body pose.
const FINGER_PARTS:=["Thumb","Index","Middle","Ring","Pinky","Finger"]
var checks:=0
var failed:=0
var records: Array[Dictionary]=[]


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		failed+=1
		push_error(label)


func _run() -> void:
	for age in [12,18]:
		var actor:=Person.new()
		root.add_child(actor)
		actor.set_process(false)
		actor.position=Vector3(0,.9,0)
		actor.configure("player","italia",age)
		if age<18:
			# Same call order as game_world.gd: the childhood shows the Meshy boy.
			actor.configure_meshy_youth(true,YouthOutfit.MESHY)
		for level in 4:
			actor._reload(level)
			actor._check_lod=100000.0
			print("HERO_CLOTH_GROUNDING age",age," LOD",level," model ",actor.active_model_path)
			if age<18:
				var expected:=String(YouthOutfit.RESOURCES[YouthOutfit.MESHY].path)%level
				_check(actor.active_model_path==expected,"age%d LOD%d measures the Meshy childhood player %s, found '%s'"%[age,level,expected,actor.active_model_path])
			if not is_instance_valid(actor.body) or actor.animator==null:
				_check(false,"HERO_CLOTH_GROUNDING_BLOCKED age%d LOD%d has no body/animator to measure (model '%s')"%[age,level,actor.active_model_path])
				continue
			var skin:=SkinFixture.new()
			skin.bind(actor.body)
			_check(skin.errors.is_empty(),"Actual hero skin binds at age%d LOD%d"%[age,level])
			var actions: Array[String]=["run","side_kick","high_kick","death"]
			for action: String in actions:
				actor.sample_pose(action,0.0)
				var duration: float=Motion.TIMING[action].z if Motion.TIMING.has(action) else actor.animator.current_animation_length
				var count:=maxi(1,ceili(duration*60.0))
				var violations:=0
				var penetration:=0.0
				var finite:=true
				var worst: Dictionary={}
				var worst_sole: Dictionary={}
				var source:=_pose_source(actor,action)
				var played: Dictionary={}
				var deviation:=0.0
				var deviated: Dictionary={}
				for frame in range(count+1):
					var phase:=float(frame)/float(count)
					actor.sample_pose(action,phase)
					actor._motion.skeleton.force_update_all_bone_transforms()
					var off:=_clip_deviation(actor)
					played[off.clip]=true
					deviation=maxf(deviation,float(off.max_deg))
					for bone: String in off.bones_over_5deg:
						deviated[bone]=true
					var sample:=skin.sample()
					finite=finite and bool(sample.finite)
					violations+=int(sample.skin_edge_violations)
					if float(sample.max_sole_penetration_m)>penetration:
						penetration=float(sample.max_sole_penetration_m)
						worst_sole=sample.lowest_sole_vertex.duplicate(true)
						worst_sole.phase=phase
					if float(sample.worst_skin_edge.get("excess_m",0.0))>float(worst.get("excess_m",0.0)):
						worst=sample.worst_skin_edge.duplicate(true)
						worst.phase=phase
				var label:="age%d LOD%d %s"%[age,level,action]
				_check(finite,label+" has finite actual posed geometry")
				_check(violations==0,label+" has no severe skin/cloth edge tears: "+JSON.stringify(worst))
				if action=="death":
					_check(penetration<=.01,label+" sole does not penetrate the actual floor over10mm: "+str(penetration))
				# What was measured: the branch the figure took, the clip its
				# animator played, and how far the measured body (fingers
				# excluded) departs from that clip at the same second.
				print("HERO_CLOTH_GROUNDING_SOURCE ",label," model=",actor.active_model_path," branch=",source,
					" played=",played.keys()," max_body_deviation_from_clip_deg=","%.2f"%deviation,
					" bones_over_5deg=",deviated.keys())
				print("HERO_CLOTH_GROUNDING_RESULT ",label," samples=",count+1," finite=",finite,
					" skin_edge_violations=",violations," max_sole_penetration_m=","%.4f"%penetration)
				records.append({"age":age,"lod":level,"clip":action,"sample_hz":60,"samples":count+1,
					"finite":finite,"skin_edge_violations":violations,"max_sole_penetration_m":penetration,
					"worst_sole":worst_sole,"worst_skin_edge":worst,"model":actor.active_model_path,
					"pose_branch":source,"played_clips":played.keys(),"max_body_deviation_from_clip_deg":deviation,
					"bones_over_5deg":deviated.keys()})
			print("HERO_CLOTH_GROUNDING age",age," LOD",level," measured")
		actor.free()
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		var file:=FileAccess.open(args[0],FileAccess.WRITE)
		file.store_string(JSON.stringify({"checks":checks,"failed":failed,"records":records},"  ")+"\n")
		file.close()
	print("HERO_CLOTH_GROUNDING_TEST ",checks," checks; ",failed," failed")
	quit(0 if failed==0 else 1)


## The production branch that poses this action (village_person.gd
## _sample_combat_pose / _play): a Meshy strike clip, the youth capture clip,
## the computed CharacterMotion technique, or the clip the animator plays.
func _pose_source(actor: Person, action: String) -> String:
	var played:=String(actor.animator.current_animation)
	if action in Motion.TECHNIQUES:
		var strike: Array=actor._youth_strike(action)
		if not strike.is_empty() and played==str(strike[0]):
			return "meshy_strike_clip:"+played
		if actor._uses_youth_mocap() and played==action:
			return "youth_capture_clip:"+played
		if actor._motion.available:
			return "computed_pose:CharacterMotion.combat over clip '"+played+"'"
		return "no_technique_pose: clip '"+played+"'"
	if played!=String(actor._file_clip):
		return "fallback_clip:'"+played+"' instead of '"+String(actor._file_clip)+"'"
	return "clip:"+played+(" (owner Meshy figure)" if actor._uses_owner_civilian() else "")+(" +civilian motion rig" if actor._motion.civilian else "")


## Largest rotation (degrees) by which the measured skeleton departs from the
## clip its animator plays at the same second. About zero: the clip itself was
## measured; large: a pose computed on top of or instead of it.
func _clip_deviation(actor: Person) -> Dictionary:
	var animator: AnimationPlayer=actor.animator
	var rig: Skeleton3D=actor._motion.skeleton
	var clip_name:=String(animator.current_animation)
	var result:={"clip":clip_name,"max_deg":0.0,"bones_over_5deg":[]}
	if clip_name.is_empty() or not animator.has_animation(clip_name) or not is_instance_valid(rig):
		result.max_deg=-1.0
		return result
	var animation:=animator.get_animation(clip_name)
	var at:=animator.current_animation_position
	for track in animation.get_track_count():
		if animation.track_get_type(track)!=Animation.TYPE_ROTATION_3D:
			continue
		var bone_name:=String(animation.track_get_path(track).get_concatenated_subnames())
		var bone:=rig.find_bone(bone_name)
		if bone<0 or FINGER_PARTS.any(func(part: String) -> bool: return bone_name.contains(part)):
			continue
		var angle:=rad_to_deg(animation.rotation_track_interpolate(track,at).angle_to(rig.get_bone_pose_rotation(bone)))
		result.max_deg=maxf(float(result.max_deg),angle)
		if angle>5.0:
			(result.bones_over_5deg as Array).append(bone_name)
	return result
