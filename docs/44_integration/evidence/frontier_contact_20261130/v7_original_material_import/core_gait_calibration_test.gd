extends SceneTree
## Independent native source poses must agree with the actual graph cadence.
## Calibration-only fixture; runtime contact remains a separate native test.
const Factory = preload("res://scripts/character_core/meshy_core_adapter.gd")
const MILITARY: Array[String] = ["unit_legacy_gladiator","unit_legacy_mail_soldier","unit_legacy_roman_legionary_segmentata"]
const FRONTIER_SOURCE: String = "res://assets/characters/frontier_legionary_0.glb"
const UNPROFILED_CIVILIANS: Array[String] = ["unit_legacy_blacksmith","unit_legacy_tunic_villager"]
const SPEED_PRECISION_M_S: float = 0.00002
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var phase_rows: Array[Dictionary] = []
var unprofiled_rows: Array[Dictionary] = []
var _receipt_path: String = "user://core-gait-calibration.json"

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("CORE_GAIT_CALIBRATION_FAIL isolated-test environment required")
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--receipt="):
			_receipt_path = argument.trim_prefix("--receipt=")
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("CORE_GAIT_CALIBRATION_FAIL ",message)
	return ok

func _space(actor: CharacterCore) -> AnimationNodeBlendSpace2D:
	var graph: AnimationNodeBlendTree = actor.get_animation_tree().tree_root as AnimationNodeBlendTree
	var base: AnimationNodeStateMachine = graph.get_node("Base") as AnimationNodeStateMachine
	return base.get_node("Locomotion") as AnimationNodeBlendSpace2D

func _floor() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position.y = -0.1
	var collider: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(80.0,0.2,80.0)
	collider.shape = box
	body.add_child(collider)
	root.add_child(body)

func _tick(actor: CharacterCore) -> bool:
	await physics_frame
	if not _check(actor.advance_external_tick(1.0/60.0),"one real public CharacterCore physics tick"):
		return false
	await actor.get_character_skeleton().skeleton_updated
	return true

func _point_at(space: AnimationNodeBlendSpace2D, speed: float) -> int:
	for index: int in range(space.get_blend_point_count()):
		if space.get_blend_point_position(index).is_equal_approx(Vector2(0.0,speed)):
			return index
	return -1

func _live_phase_sync(actor: CharacterCore, path: String) -> void:
	# Actual public motion on a physical floor exercises the same native
	# clocks as production. No graph flag or invented clip phase is evidence.
	for warmup: int in range(90):
		if not await _tick(actor): return
	var space: AnimationNodeBlendSpace2D = _space(actor)
	var samples: Dictionary = {"walk_run":0,"run_sprint":0}
	var maxima: Dictionary = {"walk_run":0.0,"run_sprint":0.0}
	var frame_ids: Array[int] = []
	for gait: int in [CharacterCore.Gait.WALK,CharacterCore.Gait.RUN,CharacterCore.Gait.SPRINT]:
		_check(actor.request_motion(Vector3.FORWARD,1.0,gait),path+" public gait request accepted")
		for frame: int in range(120):
			if not await _tick(actor): return
			var blend: Vector2 = actor.get_animation_tree().get("parameters/Base/Locomotion/blend_position")
			var walking_blend: bool = blend.y<actor.run_speed
			var pair: Vector2 = Vector2(actor.walk_speed,actor.run_speed) if walking_blend else Vector2(actor.run_speed,actor.sprint_speed)
			if blend.y<=pair.x+0.01 or blend.y>=pair.y-0.01:
				continue
			var label: String = "walk_run" if walking_blend else "run_sprint"
			var phases: Array[float] = []
			for speed: float in [pair.x,pair.y]:
				var index: int = _point_at(space,speed)
				var prefix: String = "parameters/Base/Locomotion/%d/" % index
				var position: float = float(actor.get_animation_tree().get(prefix+"current_position"))
				var duration: float = float(actor.get_animation_tree().get(prefix+"current_length"))
				if not _check(index>=0 and is_finite(position) and is_finite(duration) and duration>0.0,path+" actual contributing native timeline exists"):
					return
				phases.append(fposmod(position/duration,1.0))
			var separation: float = absf(phases[0]-phases[1])
			maxima[label] = maxf(float(maxima[label]),minf(separation,1.0-separation))
			samples[label] += 1
			frame_ids.append(Engine.get_physics_frames())
	for label: String in ["walk_run","run_sprint"]:
		_check(int(samples[label])>=6,path+" actual overlapping native gait window observed: "+label)
		_check(float(maxima[label])<=0.0001,path+" contributing native clips retain the same normalized phase: "+label)
	phase_rows.append({"source":path,"actual_physics_frames":frame_ids,"overlapping_samples":samples,
		"max_native_phase_error_cycles":maxima,"phase_numeric_tolerance_cycles":0.0001})

func _direct_source_speed(player: AnimationPlayer, rig: Skeleton3D, clip: StringName, stance: float) -> float:
	var duration: float = player.get_animation(clip).length
	var speeds: Array[float] = []
	for side: String in ["R","L"]:
		var points: Array[Vector3] = []
		var times: Array[float] = []
		var mean_time: float = 0.0
		var mean_point: Vector3 = Vector3.ZERO
		for index: int in range(5):
			var time: float = duration*(lerpf(0.08,stance-0.08,float(index)/4.0)+(0.5 if side=="L" else 0.0))
			# This separate original model has no CharacterCore or modifiers.
			# Native AnimationPlayer evaluates the source independently of the
			# production graph's read-only Animation-track reconstruction.
			player.play(clip)
			player.seek(time,true)
			player.advance(0.0)
			var point: Vector3 = rig.global_basis*rig.get_bone_global_pose(rig.find_bone("Foot_"+side)).origin
			_check(point.is_finite(),"finite independently evaluated native source pose")
			points.append(point)
			times.append(time)
			mean_point += point/5.0
			mean_time += time/5.0
		var slope: Vector3 = Vector3.ZERO
		var denominator: float = 0.0
		for index: int in range(5):
			var offset: float = times[index]-mean_time
			slope += (points[index]-mean_point)*offset
			denominator += offset*offset
		slope /= denominator
		speeds.append(Vector2(slope.x,slope.z).length())
	return (speeds[0]+speeds[1])*0.5

func _exercise(family: String, lod: int) -> void:
	var path: String = Factory.PATH % [family,lod]
	var actor: CharacterCore = Factory.instantiate_family(family,lod)
	await _exercise_source(path,actor,0.56)

func _exercise_frontier() -> void:
	var actor: CharacterCore = Factory.Scene.instantiate() as CharacterCore
	await _exercise_source(FRONTIER_SOURCE,actor,0.58)

func _exercise_source(path: String, actor: CharacterCore, march_stance: float) -> void:
	if not _check(actor!=null,path+" actual original adapter exists"):
		return
	actor.position.y = 0.05
	root.add_child(actor)
	actor.set_physics_process(false)
	if not _check(actor.is_character_ready(),path+" native graph binds"):
		actor.queue_free()
		await process_frame
		return
	var bound_model: Node3D = actor.get_node_or_null("RigRoot/OriginalRig") as Node3D
	if not _check(bound_model!=null and bound_model.scene_file_path==path,path+" exact original source is bound to the production adapter"):
		actor.queue_free()
		await process_frame
		return
	var model: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	model.rotation.y = PI
	root.add_child(model)
	var player: AnimationPlayer = model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	var skeletons: Array[Node] = model.find_children("*","Skeleton3D",true,false)
	if not _check(player!=null and skeletons.size()==1,path+" independent source rig/player exists"):
		model.queue_free()
		actor.queue_free()
		await process_frame
		return
	var rig: Skeleton3D = skeletons[0] as Skeleton3D
	var space: AnimationNodeBlendSpace2D = _space(actor)
	for clip: StringName in [&"march",&"run"]:
		var observed: float = _direct_source_speed(player,rig,clip,march_stance if clip==&"march" else 0.40)
		_check(is_finite(observed) and observed>0.0,path+" actual source stance travels")
		var points: Array[Dictionary] = []
		for index: int in range(space.get_blend_point_count()):
			var node: AnimationNodeAnimation = space.get_blend_point_node(index) as AnimationNodeAnimation
			if node.animation != clip:
				continue
			var position: Vector2 = space.get_blend_point_position(index)
			var duration: float = player.get_animation(clip).length
			var rate: float = duration/node.timeline_length
			var reproduced: float = observed*rate
			_check(node.use_custom_timeline and node.stretch_time_scale and node.loop_mode==Animation.LOOP_LINEAR,path+" real native retimed loop")
			_check(absf(reproduced-position.y)<=SPEED_PRECISION_M_S,path+" original curve cadence matches actual blend-point speed")
			points.append({"turn":position.x,"body_speed_m_s":position.y,"native_source_speed_m_s":observed,
				"timeline_s":node.timeline_length,"rate":rate,"reproduced_speed_m_s":reproduced})
		_check(points.size()==(3 if clip==&"march" else 6),path+" all turn/sprint blend points verified")
		rows.append({"source":path,"sha256":FileAccess.get_sha256(path),"clip":String(clip),"source_stance_fraction":march_stance if clip==&"march" else 0.40,"points":points})
	player.stop()
	await _live_phase_sync(actor,path)
	model.queue_free()
	actor.queue_free()
	await process_frame

func _unprofiled_civilian(family: String, lod: int) -> void:
	var path: String = Factory.PATH % [family,lod]
	var actor: CharacterCore = Factory.instantiate_family(family,lod)
	if not _check(actor!=null,path+" actual unprofiled civilian adapter exists"):
		return
	root.add_child(actor)
	actor.set_physics_process(false)
	if not _check(actor.is_character_ready(),path+" existing unprofiled civilian core remains ready"):
		actor.queue_free()
		await process_frame
		return
	var space: AnimationNodeBlendSpace2D = _space(actor)
	var model: Node3D = actor.get_node_or_null("RigRoot/OriginalRig") as Node3D
	if not _check(model!=null and model.scene_file_path==path,path+" exact original unprofiled civilian is bound"):
		actor.queue_free()
		await process_frame
		return
	var player: AnimationPlayer = model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if not _check(player!=null,path+" original unprofiled animation player exists"):
		actor.queue_free()
		await process_frame
		return
	_check(space.get_blend_point_count()==12,path+" all original fallback blend points exist")
	_check(space.sync_mode!=AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_MUTABLE,path+" unprofiled source receives no unproven phase calibration")
	var points: Array[Dictionary] = []
	for index: int in range(space.get_blend_point_count()):
		var node: AnimationNodeAnimation = space.get_blend_point_node(index) as AnimationNodeAnimation
		if not _check(node!=null and node.timeline_length>0.0,path+" real fallback native timeline exists"):
			continue
		var point: Vector2 = space.get_blend_point_position(index)
		var expected_rate: float = actor.sprint_speed/actor.run_speed if point.y>actor.run_speed else 1.0
		var actual_rate: float = player.get_animation(node.animation).length/node.timeline_length
		_check(absf(actual_rate-expected_rate)<0.00001,path+" unprofiled source receives no guessed military or Frontier calibration")
		points.append({"clip":String(node.animation),"turn":point.x,"body_speed_m_s":point.y,
			"expected_rate":expected_rate,"actual_rate":actual_rate,"timeline_s":node.timeline_length})
	unprofiled_rows.append({"source":path,"sha256":FileAccess.get_sha256(path),"points":points,
		"native_sync_mode":space.sync_mode,"scope":"Existing unprofiled fallback; no claimed stride calibration"})
	actor.queue_free()
	await process_frame

func _run() -> void:
	_floor()
	for family: String in MILITARY:
		for lod: int in range(4):
			await _exercise(family,lod)
	await _exercise_frontier()
	for family: String in UNPROFILED_CIVILIANS:
		for lod: int in range(4):
			await _unprofiled_civilian(family,lod)
	_check(rows.size()==26,"all twelve military originals plus exact Frontier0 and both gait clips observed")
	_check(phase_rows.size()==13,"all twelve military originals plus exact Frontier0 native gait transitions observed")
	_check(unprofiled_rows.size()==8,"both original unprofiled civilian families and all four LODs observed")
	var output: FileAccess = FileAccess.open(_receipt_path,FileAccess.WRITE)
	_check(output!=null,"receipt path opens")
	if output != null:
		output.store_string(JSON.stringify({"status":"PASS" if failures.is_empty() else "FAIL",
			"engine":Engine.get_version_info(),"checks":checks,"failures":failures,"clips":rows,"native_phase_checks":phase_rows,"unprofiled_sources":unprofiled_rows,
			"graph_sha256":FileAccess.get_sha256("res://scripts/character_core/locomotion_graph.gd"),
			"test_sha256":FileAccess.get_sha256("res://tests/core_gait_calibration_test.gd"),
			"scope":"Independent native source-curve, graph-cadence and actual public-gait phase regression; no contact or release approval"},"\t"))
		output.close()
	print("CORE_GAIT_CALIBRATION_RESULT checks=%d failures=%d clips=%d" % [checks,failures.size(),rows.size()])
	print("CORE_GAIT_CALIBRATION_PASS" if failures.is_empty() else "CORE_GAIT_CALIBRATION_FAIL")
	quit(0 if failures.is_empty() else 1)
