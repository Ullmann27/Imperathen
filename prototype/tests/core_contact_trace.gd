extends SceneTree
## Diagnostic only: original rig, production physics, graph and IK untouched.
const Factory = preload("res://scripts/character_core/meshy_core_adapter.gd")
const SkinMeasurement = preload("res://tests/motion_skin_measurement.gd")
const DT: float = 1.0/60.0
var _output: String = "/workspace/scratch/474b79265092/audit/assets_reset/core_contact_baseline.json"
var _family: String = "unit_legacy_gladiator"
var _lod: int = 0
var _skin_enabled: bool = false
var _rows: Array[Dictionary] = []
var _errors: Array[String] = []
var _tick_count: int = 0
var _anchors: Dictionary = {}
var _max_slip: float = 0.0
var _previous_pose: Array[Transform3D] = []
var _native_max_linear: float = 0.0
var _native_max_angular: float = 0.0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): _output = argument.trim_prefix("--output=")
		elif argument.begins_with("--family="): _family = argument.trim_prefix("--family=")
		elif argument.begins_with("--lod="): _lod = int(argument.trim_prefix("--lod="))
		elif argument == "--skin": _skin_enabled = true
	_run.call_deferred()

func _v(value: Vector3) -> Array[float]:
	return [value.x,value.y,value.z]

func _tick(actor: CharacterCore, phase: String, skin: RefCounted, record: bool = true) -> bool:
	await physics_frame
	var before: Vector3 = actor.global_position
	var previous_targets: Array[Vector3] = []
	for side: int in [0,1]:
		previous_targets.append(actor.get_foot_contact(side).target)
	if not actor.advance_external_tick(DT):
		_errors.append("Core tick failed at "+phase)
		return false
	await actor.get_character_skeleton().skeleton_updated
	_tick_count += 1
	var native_linear: float = 0.0
	var native_angular: float = 0.0
	var current_pose: Array[Transform3D] = []
	var rig: Skeleton3D = actor.get_character_skeleton()
	for bone: int in range(rig.get_bone_count()):
		var pose: Transform3D = rig.get_bone_global_pose(bone)
		current_pose.append(pose)
		if bone < _previous_pose.size():
			var previous: Transform3D = _previous_pose[bone]
			native_linear = maxf(native_linear,pose.origin.distance_to(previous.origin)/DT)
			native_angular = maxf(native_angular,rad_to_deg(pose.basis.orthonormalized().get_rotation_quaternion().angle_to(previous.basis.orthonormalized().get_rotation_quaternion()))/DT)
	_previous_pose = current_pose
	if not record: return true
	_native_max_linear = maxf(_native_max_linear,native_linear)
	_native_max_angular = maxf(_native_max_angular,native_angular)
	var row: Dictionary = {"frame":_tick_count,"phase":phase,"speed":actor.get_planar_speed(),
		"body":_v(actor.global_position),"body_delta":_v(actor.global_position-before),
		"pelvis":actor.get_pelvis_offset(),"native_linear":native_linear,"native_angular":native_angular,"feet":[]}
	var feet: Node3D = actor.get_node("FootPlacement") as Node3D
	var legs: Array = feet.get("_legs")
	for side: int in [0,1]:
		var contact: Dictionary = actor.get_foot_contact(side)
		var leg: RefCounted = legs[side]
		var raw: Vector3 = contact.animated_ankle
		var lock: Vector3 = leg.get("lock_point")
		var hip: Vector3 = leg.get("animated_hip")
		row.feet.append({"side":side,"grounded":contact.grounded,"locked":contact.locked,"weight":contact.weight,
			"target_previous":_v(previous_targets[side]),"target":_v(contact.target),
			"desired":_v(contact.desired_target),"solved":_v(contact.solved_ankle),
			"raw_world":_v(raw),"raw_body_local":_v(actor.to_local(raw)),
			"lock":_v(lock),"raw_hip":_v(hip),"surface":_v(contact.surface_point),
			"ankle_height":contact.ankle_height,"reach":contact.max_reach})
	if _skin_enabled:
		var observed: Dictionary = skin.sample()
		var anchors: Dictionary = {}
		var points: Array[Dictionary] = []
		var worst_points: Dictionary = {}
		var contact_count: int = 0
		for key: int in observed.contact_points:
			var contact: Dictionary = actor.get_foot_contact(key%2)
			if not bool(contact.grounded) or not bool(contact.locked): continue
			var point: Vector3 = observed.contact_points[key]
			var anchor: Vector3 = _anchors.get(key,point)
			anchors[key] = anchor
			var slip: float = Vector2(point.x-anchor.x,point.z-anchor.z).length()
			_max_slip = maxf(_max_slip,slip)
			contact_count += 1
			var side: int = key%2
			if not worst_points.has(side) or slip > float(worst_points[side].slip):
				worst_points[side] = {"key":key,"point":_v(point),"anchor":_v(anchor),"slip":slip}
		_anchors = anchors
		for side: int in worst_points: points.append(worst_points[side])
		row["sole_points"] = points
		row["sole_contact_count"] = contact_count
		row["penetration"] = observed.max_sole_penetration_m
	_rows.append(row)
	return true

func _run() -> void:
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position.y = -0.1
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(80.0,0.2,80.0)
	shape.shape = box
	floor_body.add_child(shape)
	stage.add_child(floor_body)
	var actor: CharacterCore = Factory.instantiate_family(_family,_lod)
	if actor == null:
		printerr("CONTACT_TRACE_FAIL source adapter failed")
		quit(2)
		return
	actor.position.y = 0.05
	stage.add_child(actor)
	actor.set_physics_process(false)
	if not actor.is_character_ready():
		printerr("CONTACT_TRACE_FAIL core bind failed")
		quit(2)
		return
	var skin: RefCounted = SkinMeasurement.new()
	if _skin_enabled:
		skin.bind(actor.get_node("RigRoot/OriginalRig"))
		_errors.append_array(skin.errors)
	for frame: int in range(90):
		if not await _tick(actor,"warmup",skin,false): break
	for phase: String in ["idle","march","run","stop"]:
		if phase in ["march","run"]:
			actor.request_motion(Vector3.FORWARD,1.0,CharacterCore.Gait.RUN if phase=="run" else CharacterCore.Gait.WALK)
		else:
			actor.stop_motion()
		for frame: int in range(240 if phase in ["march","run"] else 60):
			if not await _tick(actor,phase,skin): break
	var result: Dictionary = {"engine":Engine.get_version_info(),"family":_family,"lod":_lod,
		"source_sha256":FileAccess.get_sha256(String(actor.get_meta("meshy_core_path"))),
		"foot_source_sha256":FileAccess.get_sha256("res://scripts/character_core/foot_placement.gd"),
		"graph_source_sha256":FileAccess.get_sha256("res://scripts/character_core/locomotion_graph.gd"),
		"core_source_sha256":FileAccess.get_sha256("res://scripts/character_core/character_core.gd"),
		"errors":_errors,"max_linear_speed_m_s":_native_max_linear,"max_angular_speed_deg_s":_native_max_angular,
		"max_support_slip_m":_max_slip if _skin_enabled else null,"rows":_rows}
	var output: FileAccess = FileAccess.open(_output,FileAccess.WRITE)
	if output == null:
		printerr("CONTACT_TRACE_FAIL cannot write ",_output)
		quit(2)
		return
	output.store_string(JSON.stringify(result))
	output.close()
	print("CONTACT_TRACE_PASS family=",_family," lod=",_lod," frames=",_rows.size()," errors=",_errors.size()," file=",_output)
	await process_frame
	stage.free()
	quit(0 if _errors.is_empty() else 1)
