extends SceneTree
## Native controlled 5.4-m/s world advance and deliberate bone discontinuities.
## Synthetic diagnostic rig only; not an animation-family acceptance receipt.
const Observer = preload("res://tests/motion_core_observer.gd")
const LIMIT_M: float = 0.06
const LIMIT_DEG: float = 20.0
var checks: int = 0
var failures: Array[String] = []
var evidence: Array[Dictionary] = []
var _receipt_path: String = "user://core-transition-controls.json"

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("CORE_TRANSITION_FAIL isolated-test environment required")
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
		printerr("CORE_TRANSITION_FAIL ",message)
	return ok

func _sample(rig: Skeleton3D) -> Array[Transform3D]:
	return [rig.get_bone_global_pose(0)]

func _record(name: String, earlier: Array[Transform3D], before: Array[Transform3D],
		after: Array[Transform3D], frames: Array[int], hz: int = 60) -> Dictionary:
	var result: Dictionary = Observer.transition_sample(earlier,before,after,frames,hz)
	evidence.append({"case":name,"result":result})
	return result

func _invalid(result: Dictionary, name: String) -> void:
	_check(not bool(result.valid) and not result.errors.is_empty(),name+" fails closed")
	_check(result.metrics.max_transition_position_jump_m==null and result.metrics.max_transition_rotation_jump_deg==null,name+" cannot masquerade as zero jump")

func _run() -> void:
	if not _check(Engine.physics_ticks_per_second==60,"actual engine uses 60-Hz physics"):
		quit(2)
		return
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	var ground: StaticBody3D = StaticBody3D.new()
	var ground_shape: CollisionShape3D = CollisionShape3D.new()
	var ground_box: BoxShape3D = BoxShape3D.new()
	ground_box.size = Vector3(20.0,0.2,20.0)
	ground_shape.shape = ground_box
	ground.position.y = -0.1
	ground.add_child(ground_shape)
	stage.add_child(ground)
	var body: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.25
	shape.shape = capsule
	body.add_child(shape)
	body.position.y = 0.9
	var rig: Skeleton3D = Skeleton3D.new()
	rig.add_bone("ControlledFoot")
	body.add_child(rig)
	stage.add_child(body)
	# Settle the moving capsule on its real floor before the control;
	# initial collision recovery is genuine acceleration.
	for settle: int in range(90):
		await physics_frame
		body.velocity = Vector3(5.4,-0.5,0.0)
		body.move_and_slide()
	var world_anchor: Vector3 = Vector3(body.global_position.x,0.0,body.global_position.z)
	var samples: Array = []
	var frames: Array[int] = []
	var roots: Array[Vector3] = []
	for index: int in range(5):
		await physics_frame
		var previous: Vector3 = body.global_position
		body.velocity = Vector3(5.4,-0.5,0.0)
		body.move_and_slide()
		rig.set_bone_pose_position(0,rig.to_local(world_anchor))
		rig.set_bone_pose_rotation(0,Quaternion(Vector3.UP,deg_to_rad(5.0*float(index))))
		_check(absf((body.global_position-previous).x-0.09)<0.00001,"native 5.4-m/s body advances nine centimetres per tick")
		_check(rig.to_global(rig.get_bone_global_pose(0).origin).distance_to(world_anchor)<0.00001,"controlled native foot remains at its actual world anchor")
		if index>=2:
			samples.append(_sample(rig))
			frames.append(Engine.get_physics_frames())
			roots.append(body.global_position)
	var clean: Dictionary = _record("continuous_world_motion",samples[0],samples[1],samples[2],frames)
	_check(bool(clean.valid),"complete native frame history accepted")
	_check(absf(float(clean.raw_adjacent.max_position_delta_m)-0.09)<0.00001,"raw nine-centimetre rig-space delta remains visible")
	_check(float(clean.metrics.max_transition_position_jump_m)<0.00001,"ordinary world advance is no discontinuity")
	_check(float(clean.metrics.max_transition_rotation_jump_deg)<0.1,"continuous native five-degree rotation has only floating-point residual")
	var baseline: Transform3D = samples[2][0]
	for offset: float in [0.07,-0.07]:
		rig.set_bone_pose_position(0,baseline.origin+Vector3(offset,0.0,0.0))
		var jump: Dictionary = _record("injected_position_"+str(offset),samples[0],samples[1],_sample(rig),frames)
		_check(bool(jump.valid) and float(jump.metrics.max_transition_position_jump_m)>LIMIT_M,"actual seven-centimetre injected jump remains blocked in either direction")
		if offset>0.0:
			_check(float(jump.raw_adjacent.max_position_delta_m)<LIMIT_M,"counter-motion injection exposes the old raw-delta false negative")
	rig.set_bone_pose_position(0,baseline.origin)
	rig.set_bone_pose_rotation(0,Quaternion(Vector3.UP,deg_to_rad(25.0))*baseline.basis.get_rotation_quaternion())
	var turn: Dictionary = _record("injected_rotation_25_degrees",samples[0],samples[1],_sample(rig),frames)
	_check(bool(turn.valid) and float(turn.metrics.max_transition_rotation_jump_deg)>LIMIT_DEG,"actual rotation discontinuity above twenty degrees remains blocked")
	var empty: Array[Transform3D] = []
	_invalid(_record("missing_pre_command_pose",empty,samples[1],samples[2],frames),"missing pose")
	_invalid(_record("unequal_frame_spacing",samples[0],samples[1],samples[2],[frames[0]-1,frames[1],frames[2]]),"unequal frame spacing")
	_invalid(_record("duplicate_frame",samples[0],samples[1],samples[2],[frames[0],frames[1],frames[1]]),"duplicate frame")
	_invalid(_record("wrong_tick_rate",samples[0],samples[1],samples[2],frames,30),"wrong tick rate")
	var invalid: Array[Transform3D] = [Transform3D(Basis.IDENTITY,Vector3(NAN,0.0,0.0))]
	_invalid(_record("nonfinite_pose",samples[0],samples[1],invalid,frames),"nonfinite pose")
	var output: FileAccess = FileAccess.open(_receipt_path,FileAccess.WRITE)
	_check(output!=null,"receipt path opens")
	if output != null:
		var encoded_roots: Array = []
		for point: Vector3 in roots: encoded_roots.append([point.x,point.y,point.z])
		output.store_string(JSON.stringify({"status":"PASS" if failures.is_empty() else "FAIL","checks":checks,
			"failures":failures,"engine":Engine.get_version_info(),"limits":{"transition_m":LIMIT_M,"transition_deg":LIMIT_DEG},
			"observer_sha256":FileAccess.get_sha256("res://tests/motion_core_observer.gd"),
			"test_sha256":FileAccess.get_sha256("res://tests/motion_core_transition_test.gd"),
			"actual_body_world_positions":encoded_roots,"controls":evidence,
			"scope":"Native controlled physics/bone counterexamples and deliberate fault injection; no production-model release approval"},"\t"))
		output.close()
	stage.queue_free()
	await process_frame
	print("CORE_TRANSITION_RESULT checks=%d failures=%d" % [checks,failures.size()])
	print("CORE_TRANSITION_PASS" if failures.is_empty() else "CORE_TRANSITION_FAIL")
	quit(0 if failures.is_empty() else 1)
