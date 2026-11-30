extends SceneTree
## Real imported rigs, public intents and one native tick; final modifier poses.
## No animation clock, transform or quality threshold is replaced by a fixture.
const Factory = preload("res://scripts/character_core/meshy_core_adapter.gd")
const LoopMeasurement = preload("res://tests/motion_core_loops.gd")
const DT: float = 1.0/60.0
const FADE_SECONDS: float = 0.14
## Existing tools/motion_quality_gate.py limits, without changed tolerances.
const MAX_BOUNDARY_M: float = 0.06
const MAX_BOUNDARY_DEG: float = 20.0
const MAX_LINEAR_M_S: float = 12.0
const MAX_ANGULAR_DEG_S: float = 2400.0
const MAX_LOOP_M: float = 0.03
const MAX_LOOP_DEG: float = 12.0
const TIME_EPSILON: float = 0.0001
const MILITARY: Array[String] = ["unit_legacy_gladiator","unit_legacy_mail_soldier","unit_legacy_roman_legionary_segmentata"]
var checks: int = 0
var failures: Array[String] = []
var trace: Array[Dictionary] = []
var cases: Array[Dictionary] = []
var sources: Array[Dictionary] = []
var loop_results: Array[Dictionary] = []
var _loops: RefCounted
var _last: Dictionary = {}
var _label: String = ""
var _frame: int = 0
var _receipt_path: String = "user://core_upper_transition.json"
var _all_lods: bool = false
var _upper_bones: Array[int] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("CORE_UPPER_FAIL isolated-test environment required")
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--all-lods":
			_all_lods = true
		elif argument.begins_with("--receipt="):
			_receipt_path = argument.trim_prefix("--receipt=")
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		var failure: String = _label+": "+label
		failures.append(failure)
		printerr("CORE_UPPER_FAIL ",failure)
	return ok


func _floor(stage: Node3D) -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.position.y = -.1
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(80,.2,80)
	shape.shape = box
	ground.add_child(shape)
	stage.add_child(ground)


func _snapshot(actor: CharacterCore) -> Dictionary:
	var tree: AnimationTree = actor.get_animation_tree()
	var graph: AnimationNodeBlendTree = tree.tree_root as AnimationNodeBlendTree
	var upper: AnimationNodeStateMachine = graph.get_node("UpperClip") as AnimationNodeStateMachine if graph != null else null
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/UpperClip/playback") as AnimationNodeStateMachinePlayback
	if upper == null or playback == null:
		_check(false,"real upper state machine/playback missing")
		return {}
	var current: StringName = playback.get_current_node()
	var fading: StringName = playback.get_fading_from_node()
	var bindings: Dictionary = {}
	for state: StringName in upper.get_node_list():
		var node: AnimationNodeAnimation = upper.get_node(state) as AnimationNodeAnimation
		if node == null:
			continue
		bindings[String(state)] = {"clip":String(node.animation),"loop_mode":node.loop_mode,
			"timeline_length":node.timeline_length,
			"position":tree.get("parameters/UpperClip/%s/current_position" % state)}
	var poses: Array[Transform3D] = []
	var rig: Skeleton3D = actor.get_character_skeleton()
	for bone: int in range(rig.get_bone_count()):
		var pose: Transform3D = rig.get_bone_global_pose(bone)
		if not _check(pose.is_finite() and pose.basis.determinant()!=0.0,"finite final native pose"):
			return {}
		poses.append(pose)
	return {"frame":_frame,"actor":_label,"state":String(current),"fading":String(fading),
		"clip":String(bindings.get(String(current),{}).get("clip","")),
		"fading_clip":String(bindings.get(String(fading),{}).get("clip","")),
		"time":playback.get_current_play_position(),"length":playback.get_current_length(),
		"fading_time":playback.get_fading_from_play_position(),
		"fade_position":playback.get_fading_position(),"fade_length":playback.get_fading_length(),
		"weight":float(tree.get("parameters/UpperBody/blend_amount")),"bindings":bindings,"pose":poses,
		"root_position":[actor.global_position.x,actor.global_position.y,actor.global_position.z]}


func _encode(sample: Dictionary) -> Dictionary:
	var result: Dictionary = sample.duplicate()
	var poses: Array = []
	for pose: Transform3D in sample.pose:
		var rotation: Quaternion = pose.basis.orthonormalized().get_rotation_quaternion()
		poses.append({"position":[pose.origin.x,pose.origin.y,pose.origin.z],
			"rotation":[rotation.x,rotation.y,rotation.z,rotation.w]})
	result.pose = poses
	return result


func _tick(actor: CharacterCore, phase: String) -> Dictionary:
	await physics_frame
	if not _check(actor.advance_external_tick(DT),phase+" accepts exactly one external core tick"):
		return {}
	# Native modifiers are deferred. Capture only inside their final-pose signal.
	await actor.get_character_skeleton().skeleton_updated
	_frame += 1
	var sample: Dictionary = _snapshot(actor)
	if not sample.is_empty():
		sample["phase"] = phase
		_loops.sample(actor,sample.pose)
		trace.append(_encode(sample))
		_last = sample
	return sample


func _distance(before: Dictionary, after: Dictionary, upper_only: bool = false) -> Dictionary:
	var maximum: Dictionary = {"m":0.0,"deg":0.0}
	if before.is_empty() or after.is_empty():
		return maximum
	for bone: int in range(before.pose.size()):
		if upper_only and bone not in _upper_bones:
			continue
		var a: Transform3D = before.pose[bone]
		var b: Transform3D = after.pose[bone]
		maximum.m = maxf(float(maximum.m),a.origin.distance_to(b.origin))
		maximum.deg = maxf(float(maximum.deg),rad_to_deg(a.basis.orthonormalized().get_rotation_quaternion().angle_to(
			b.basis.orthonormalized().get_rotation_quaternion())))
	return maximum


func _window(actor: CharacterCore, phase: String, frames: int, hold: StringName = &"") -> Dictionary:
	var before: Dictionary = _last
	var previous: Dictionary = before
	var first: Dictionary = {}
	var maximum: Dictionary = {"m":0.0,"deg":0.0}
	var movement: Dictionary = {"m":0.0,"deg":0.0}
	for frame: int in range(frames):
		if not hold.is_empty():
			_check(actor.set_upper_body_clip(hold,1.0),phase+" repeated public hold accepted")
		var sample: Dictionary = await _tick(actor,phase)
		if sample.is_empty():
			return {}
		if first.is_empty():
			first = sample
		var step: Dictionary = _distance(previous,sample)
		var spread: Dictionary = _distance(first,sample,true)
		maximum.m = maxf(float(maximum.m),float(step.m))
		maximum.deg = maxf(float(maximum.deg),float(step.deg))
		movement.m = maxf(float(movement.m),float(spread.m))
		movement.deg = maxf(float(movement.deg),float(spread.deg))
		if not hold.is_empty() and frame > 0:
			_check(sample.state==first.state and sample.clip==String(hold),phase+" hold keeps native state")
			_check(float(sample.time)+TIME_EPSILON>=float(previous.time),phase+" hold cannot rewind one-shot timeline")
		previous = sample
	var record: Dictionary = {"actor":_label,"phase":phase,"frames":frames,"first_frame":first.frame,
		"last_frame":previous.frame,"boundary":_distance(before,first),"maximum_adjacent_step":maximum,
		"upper_motion_from_first":movement,"first_state":first.state,"first_time":first.time,
		"last_state":previous.state,"last_time":previous.time}
	cases.append(record)
	return {"before":before,"first":first,"last":previous,"record":record}


func _length(actor: CharacterCore, clip: StringName) -> float:
	var players: Array[Node] = actor.get_node("RigRoot/OriginalRig").find_children("*","AnimationPlayer",true,false)
	if not _check(players.size()==1,"one original imported AnimationPlayer"):
		return 0.0
	var player: AnimationPlayer = players[0] as AnimationPlayer
	if not _check(player.has_animation(clip),"original clip exists: "+String(clip)):
		return 0.0
	var animation: Animation = player.get_animation(clip)
	_check(animation.loop_mode==Animation.LOOP_NONE,"regression uses original one-shot: "+String(clip))
	return animation.length


func _assert_change(window: Dictionary, clip: StringName, expected_outgoing: StringName, require_motion: bool = true) -> void:
	if not _check(not window.is_empty(),String(clip)+" produces native samples"):
		return
	var first: Dictionary = window.first
	var before: Dictionary = window.before
	var record: Dictionary = window.record
	_check(first.clip==String(clip),String(clip)+" starts on the first available native tick")
	_check(float(first.time)>=0.0 and float(first.time)<=DT+TIME_EPSILON,String(clip)+" destination timeline really resets")
	_check(first.state!=before.state,String(clip)+" uses the other native clip state")
	_check(first.fading==before.state and first.fading_clip==String(expected_outgoing),String(clip)+" preserves actual outgoing state during crossfade")
	_check(float(first.fading_time)+TIME_EPSILON>=float(before.time),String(clip)+" outgoing timeline was not reset")
	_check(absf(float(first.fade_length)-FADE_SECONDS)<=TIME_EPSILON and float(first.fade_position)<float(first.fade_length),String(clip)+" native crossfade is genuinely in progress")
	_check(float(first.weight)>.95,String(clip)+" crossfades the occupied layer without fading it out first")
	_check(float(record.boundary.m)<=MAX_BOUNDARY_M,String(clip)+" actual first-pose boundary <= 0.06 m")
	_check(float(record.boundary.deg)<=MAX_BOUNDARY_DEG,String(clip)+" actual first-pose boundary <= 20 degrees")
	_check(float(record.maximum_adjacent_step.m)/DT<=MAX_LINEAR_M_S,String(clip)+" real pose velocity <= 12 m/s")
	_check(float(record.maximum_adjacent_step.deg)/DT<=MAX_ANGULAR_DEG_S,String(clip)+" real angular velocity <= 2400 degrees/s")
	_check(float(window.last.time)>=minf(.20,float(window.last.length)-TIME_EPSILON),String(clip)+" native destination timeline advances")
	if require_motion:
		_check(float(record.upper_motion_from_first.m)>=.003 or float(record.upper_motion_from_first.deg)>=1.0,String(clip)+" actual upper pose is not frozen")


func _mask(actor: CharacterCore) -> void:
	_upper_bones.clear()
	var rig: Skeleton3D = actor.get_character_skeleton()
	for path: NodePath in actor.get_upper_filter_paths():
		var name: String = String(path.get_subname(0))
		_check(name!="Pelvis" and not name.begins_with("Thigh_") and not name.begins_with("Shin_") and not name.begins_with("Foot_"),"original upper filter excludes pelvis and both legs")
		var bone: int = rig.find_bone(name)
		if bone>=0 and bone not in _upper_bones:
			_upper_bones.append(bone)
	_check(not _upper_bones.is_empty(),"actual original upper track mask present")


func _rapid_and_cancel(actor: CharacterCore) -> void:
	actor.clear_upper_body()
	_check(actor.set_upper_body_clip(&"work",1.0),"rapid work accepted")
	var start: Dictionary = await _tick(actor,"rapid-start-work")
	if not _check(not start.is_empty() and not String(start.fading).is_empty(),"rapid setup has a real active crossfade"):
		return
	_check(actor.set_upper_body_clip(&"block",1.0),"intermediate queued block accepted")
	_check(actor.set_upper_body_clip(&"hit",1.0),"latest queued hit accepted")
	var started: bool = false
	for frame: int in range(ceili(FADE_SECONDS/DT)+4):
		var previous: Dictionary = _last
		_check(actor.set_upper_body_clip(&"hit",1.0),"queued hit hold accepted")
		var sample: Dictionary = await _tick(actor,"rapid-await-latest")
		if sample.is_empty():
			return
		_check(sample.clip!="block","superseded intermediate intent never starts")
		if not String(previous.fading).is_empty():
			_check(sample.state==previous.state,"live crossfade finishes before next request")
			for state: String in previous.bindings:
				_check(sample.bindings[state].clip==previous.bindings[state].clip,"no contributing clip node was rewritten")
		if sample.clip=="hit":
			_check(String(previous.fading).is_empty(),"queued target publishes only after native fade completion")
			_check(float(sample.time)<=DT+TIME_EPSILON,"queued destination starts from zero")
			_check(sample.fading==previous.state and sample.fading_clip=="work","queued destination has a real new crossfade")
			var boundary: Dictionary = _distance(previous,sample)
			_check(float(boundary.m)<=MAX_BOUNDARY_M and float(boundary.deg)<=MAX_BOUNDARY_DEG,"queued transition obeys unchanged pose limits")
			started = true
			break
	_check(started,"latest intent starts within one existing fade plus one tick")
	await _window(actor,"rapid-hit-settle",ceili(_length(actor,&"hit")/DT)+20)
	actor.clear_upper_body()
	_check(actor.set_upper_body_clip(&"work",1.0),"cancel setup work accepted")
	await _tick(actor,"cancel-start-work")
	_check(actor.set_upper_body_clip(&"block",1.0),"cancel setup pending block accepted")
	actor.clear_upper_body()
	for frame: int in range(45):
		var sample: Dictionary = await _tick(actor,"cancel-queued-block")
		if sample.is_empty():
			return
		_check(sample.clip!="block","clear cancels an unapplied clip intent")
	_check(float(_last.weight)<.03,"clear retains existing outer-layer fade-out")


func _exercise(stage: Node3D, family: String, level: int) -> void:
	_label = "%s/%d" % [family,level]
	_last = {}
	_loops = LoopMeasurement.new()
	var actor: CharacterCore = Factory.instantiate_family(family,level)
	if not _check(actor!=null,"exact original source instantiates"):
		return
	actor.position.y = .05
	stage.add_child(actor)
	actor.set_physics_process(false)
	if not _check(actor.is_character_ready(),"existing core and native modifiers bind"):
		actor.queue_free()
		await process_frame
		return
	var path: String = Factory.PATH % [family,level]
	var model: Node3D = actor.get_node("RigRoot/OriginalRig") as Node3D
	_check(String(actor.get_meta("meshy_core_path",""))==path and model.scene_file_path==path,"exact source path remains bound")
	var names: Array[String] = []
	var rig: Skeleton3D = actor.get_character_skeleton()
	for bone: int in range(rig.get_bone_count()):
		names.append(rig.get_bone_name(bone))
	sources.append({"path":path,"source_sha256":FileAccess.get_sha256(path),"family":family,"lod":level,
		"bones":names,"graph_sha256":FileAccess.get_sha256("res://scripts/character_core/locomotion_graph.gd")})
	_mask(actor)
	if not _check(not (await _window(actor,"idle-warmup",90)).is_empty(),"settled native initial poses"):
		actor.queue_free()
		await process_frame
		return
	actor.clear_upper_body()
	_check(actor.set_upper_body_clip(&"work",1.0),"original work accepted")
	var work: Dictionary = await _window(actor,"work-to-authored-end",ceili(_length(actor,&"work")/DT)+20)
	if not _check(not work.is_empty(),"native work samples exist"):
		actor.queue_free()
		await process_frame
		return
	_check(float(work.last.time)>=float(work.last.length)-DT-TIME_EPSILON,"reproducing predecessor condition: actual work timeline at authored end")
	_check(String(work.last.fading).is_empty() and float(work.last.weight)>.95,"work fully occupies layer before replacement")
	var previous_clip: StringName = &"work"
	for clip: StringName in [&"block",&"attack",&"hit"]:
		actor.clear_upper_body()
		_check(actor.set_upper_body_clip(clip,1.0),"clear plus next clip accepted in same tick")
		var window: Dictionary = await _window(actor,"ended-"+String(previous_clip)+"-to-"+String(clip),ceili(_length(actor,clip)/DT)+20)
		_assert_change(window,clip,previous_clip)
		previous_clip = clip
	actor.clear_upper_body()
	_check(actor.set_upper_body_clip(&"hit",1.0),"clear plus same hit accepted in same tick")
	_assert_change(await _window(actor,"explicit-same-hit-replay",ceili(_length(actor,&"hit")/DT)+20),&"hit",&"hit")
	actor.clear_upper_body()
	_check(actor.set_upper_body_clip(&"attack",1.0),"hold setup attack accepted")
	_assert_change(await _window(actor,"repeated-attack-hold",ceili(_length(actor,&"attack")/DT)+20,&"attack"),&"attack",&"hit")
	_check(float(_last.time)>=float(_last.length)-DT-TIME_EPSILON,"same-clip holds reach the real authored end")
	var old_state: String = _last.state
	var old_time: float = _last.time
	_check(not actor.set_upper_body_clip(&"missing_upper_clip",1.0),"missing clip rejected")
	_check(not actor.set_upper_body_clip(&"work",NAN),"nonfinite weight rejected")
	_check(not actor.set_upper_body_clip(&"work",INF),"infinite weight rejected")
	await _tick(actor,"invalid-intents-rejected")
	_check(_last.state==old_state and _last.clip=="attack" and float(_last.time)+TIME_EPSILON>=old_time,"invalid calls cannot change current intent or clock")
	await _rapid_and_cancel(actor)
	# Returning to the still-active clip cancels a different queued intent;
	# it is a hold, unlike an explicit clear followed by reactivation.
	_check(actor.set_upper_body_clip(&"work",1.0),"return-current setup accepted")
	await _window(actor,"return-current-settle",20)
	old_state = _last.state
	old_time = _last.time
	_check(actor.set_upper_body_clip(&"attack",1.0),"unapplied alternate accepted")
	_check(actor.set_upper_body_clip(&"work",.8),"return to current hold accepted")
	await _tick(actor,"return-current-cancels-alternate")
	_check(_last.clip=="work" and _last.state==old_state and float(_last.time)>old_time,"current hold cancels alternate without restart")
	_check(actor.set_upper_body_clip(&"work",0.0),"zero-weight intent accepted as clear")
	await _window(actor,"zero-weight-clear",45)
	_check(float(_last.weight)<.03,"zero weight retains existing fade-out semantics")
	_check(actor.is_character_ready(),"core remains ready after all upper requests")
	# Finish a real wrap's fourth pose if the last command ends on its edge.
	for frame: int in range(4):
		if _loops.complete():
			break
		await _tick(actor,"complete-observed-loop")
	var measured_loops: Dictionary = _loops.result()
	loop_results.append({"actor":_label,"result":measured_loops})
	_check(measured_loops.errors.is_empty(),"native loop recorder has complete actual observations")
	_check(float(measured_loops.metrics.max_loop_seam_m)<=MAX_LOOP_M,"native four-pose loop seam <= 0.03 m")
	_check(float(measured_loops.metrics.max_loop_seam_deg)<=MAX_LOOP_DEG,"native four-pose loop seam <= 12 degrees")
	var outgoing_observed: bool = false
	for stream: String in measured_loops.coverage:
		if stream.begins_with("upper:"):
			outgoing_observed = true
			_check(not bool(measured_loops.coverage[stream].active_at_end),"ended upper loop is reported as inactive")
	_check(outgoing_observed,"actual fading upper idle timeline observed by the recorder")
	# _tick resumes in Skeleton3D.skeleton_updated. Defer destruction until
	# that native signal has returned; freeing its sender here is an error.
	actor.queue_free()
	await process_frame


func _run() -> void:
	if not _check(Engine.physics_ticks_per_second==60,"regression requires actual 60-Hz physics"):
		quit(2)
		return
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	_floor(stage)
	if _all_lods:
		for family: String in MILITARY:
			for level: int in range(4):
				await _exercise(stage,family,level)
	else:
		await _exercise(stage,"unit_legacy_gladiator",0)
	stage.free()
	var output: FileAccess = FileAccess.open(_receipt_path,FileAccess.WRITE)
	_check(output!=null,"receipt path opens")
	if output != null:
		output.store_string(JSON.stringify({"status":"PASS" if failures.is_empty() else "FAIL",
			"engine":Engine.get_version_info(),"checks":checks,"failures":failures,"sources":sources,
			"limits":{"transition_m":MAX_BOUNDARY_M,"transition_deg":MAX_BOUNDARY_DEG,
				"linear_m_s":MAX_LINEAR_M_S,"angular_deg_s":MAX_ANGULAR_DEG_S,
				"loop_m":MAX_LOOP_M,"loop_deg":MAX_LOOP_DEG},
			"scope":"Native upper state/clock/reset/blend/hold/cancel regression; no whole-family contact, visual or device approval",
			"pose_signal":"Skeleton3D.skeleton_updated","sample_hz":60,"cases":cases,"loops":loop_results,"trace":trace},"\t"))
		output.close()
	print("CORE_UPPER_RESULT checks=%d failures=%d sources=%d frames=%d" % [checks,failures.size(),sources.size(),trace.size()])
	print("CORE_UPPER_PASS" if failures.is_empty() else "CORE_UPPER_FAIL")
	quit(0 if failures.is_empty() else 1)
