extends SceneTree
## Start/stop (Anlauf/Auslauf), braking and turn-in-place phases of the
## existing CharacterCore LocomotionGraph. Part A: pure transition table.
## Part B: real imperathen_character.tscn rig on a physical floor; checks the
## observed phase sequence, bounded additive spine lean/twist and that the
## graph never moves the body (single move_and_slide owner). This does not
## certify visuals, the village player (VillagePerson) or Fold7.
const Graph = preload("res://scripts/character_core/locomotion_graph.gd")
const Scene: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")
var checks: int = 0
var failures: Array[String] = []
var stage: Node3D
var metrics: Dictionary = {}

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("LOCOMOTION_PHASE_FAIL isolated-test environment required")
		quit(2)
		return
	_run.call_deferred()

func _check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("LOCOMOTION_PHASE_FAIL ",label)
	return condition

func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame
		await process_frame

func _pure_table() -> void:
	var P: Dictionary = {"idle":Graph.Phase.IDLE,"start":Graph.Phase.START,"move":Graph.Phase.MOVE,
		"brake":Graph.Phase.BRAKE,"turn":Graph.Phase.TURN_IN_PLACE,"air":Graph.Phase.AIRBORNE}
	_check(Graph.next_phase(P.idle,0.0,0.0,0.0,true)==P.idle,"rest stays idle")
	_check(Graph.next_phase(P.idle,0.05,3.0,0.0,true)==P.idle,"below 0.10 m/s is still rest")
	_check(Graph.next_phase(P.idle,0.3,3.0,0.0,true)==P.start,"leaving rest with acceleration is Anlauf")
	_check(Graph.next_phase(P.idle,0.3,0.5,0.0,true)==P.move,"weak acceleration below START_ENTER is plain move")
	_check(Graph.next_phase(P.start,1.0,0.5,0.0,true)==P.start,"start hysteresis holds above START_EXIT")
	_check(Graph.next_phase(P.start,1.4,0.1,0.0,true)==P.move,"start ends when acceleration settles")
	_check(Graph.next_phase(P.move,1.45,3.0,0.0,true)==P.move,"walk->run speed-up is not a second start")
	_check(Graph.next_phase(P.move,1.2,-2.0,0.0,true)==P.brake,"deceleration enters braking")
	_check(Graph.next_phase(P.move,1.2,-0.7,0.0,true)==P.move,"mild deceleration below BRAKE_ENTER stays move")
	_check(Graph.next_phase(P.brake,0.8,-0.7,0.0,true)==P.brake,"brake hysteresis holds above BRAKE_EXIT")
	_check(Graph.next_phase(P.brake,0.8,-0.1,0.0,true)==P.move,"brake releases when deceleration settles")
	_check(Graph.next_phase(P.brake,0.05,-3.0,0.0,true)==P.idle,"brake reaching rest is idle")
	_check(Graph.next_phase(P.idle,0.0,0.0,0.5,true)==P.turn,"stationary yaw is turn-in-place")
	_check(Graph.next_phase(P.idle,0.0,0.0,-0.5,true)==P.turn,"turn-in-place both directions")
	_check(Graph.next_phase(P.idle,0.0,0.0,0.03,true)==P.idle,"tiny yaw below threshold stays idle")
	_check(Graph.next_phase(P.turn,0.3,2.0,0.5,true)==P.start,"stepping out of a turn is Anlauf")
	_check(Graph.next_phase(P.move,1.0,0.0,0.0,false)==P.air,"airborne overrides")
	_check(Graph.next_phase(P.move,NAN,0.0,0.0,true)==P.idle,"non-finite speed is safe rest")
	_check(Graph.next_phase(P.move,1.0,INF,0.0,true)==P.move,"non-finite acceleration is safe move")
	_check(Graph.lean_target(P.start,5.5)>0.0 and Graph.lean_target(P.start,100.0)<=Graph.MAX_START_LEAN+0.0001,"start lean forward and bounded")
	_check(Graph.lean_target(P.brake,-8.0)<0.0 and Graph.lean_target(P.brake,-100.0)>=-Graph.MAX_BRAKE_LEAN-0.0001,"brake lean backward and bounded")
	_check(is_zero_approx(Graph.lean_target(P.move,5.0)) and is_zero_approx(Graph.lean_target(P.idle,-5.0)),"no lean outside start/brake")
	_check(Graph.twist_target(P.turn,1.0)>0.0 and Graph.twist_target(P.turn,-9.0)>=-Graph.MAX_TURN_TWIST-0.0001,"turn twist follows sign, bounded")
	_check(is_zero_approx(Graph.twist_target(P.move,1.0)),"no twist while travelling")
	_check(Graph.phase_name(P.turn)=="turn_in_place" and Graph.phase_name(99)=="unknown","phase names")

func _floor() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(0,-0.1,0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(120,0.2,120)
	shape.shape = box
	body.add_child(shape)
	stage.add_child(body)

func _run() -> void:
	_pure_table()
	stage = Node3D.new()
	root.add_child(stage)
	_floor()
	var actor: CharacterCore = Scene.instantiate() as CharacterCore
	actor.position = Vector3(0,0.05,0)
	stage.add_child(actor)
	if not _check(actor.is_character_ready(),"real rig and graph bind"):
		_finish()
		return
	var seen: Array[int] = []
	actor.locomotion_phase_changed.connect(func(_previous: int,current: int) -> void: seen.append(current))
	await _frames(60)
	_check(actor.get_locomotion_phase()==Graph.Phase.IDLE,"settled actor is idle (%s)" % actor.get_locomotion_phase_name())
	var skeleton: Skeleton3D = actor.get_character_skeleton()
	var spine: int = skeleton.find_bone(String(actor.spine_name))
	# --- Anlauf: walk forward from rest.
	seen.clear()
	var max_lean: float = 0.0
	var start_blend_error: float = 0.0
	var start_samples: int = 0
	actor.request_motion(Vector3.FORWARD,1.0,CharacterCore.Gait.RUN)
	for frame: int in range(90):
		await physics_frame
		await process_frame
		max_lean = maxf(max_lean,actor.get_body_lean().x)
		if actor.get_locomotion_phase()==Graph.Phase.START:
			var blend: Vector2 = actor.get_animation_tree().get("parameters/Base/Locomotion/blend_position")
			start_blend_error += absf(blend.y-actor.get_planar_speed())
			start_samples += 1
	_check(seen.has(Graph.Phase.START),"Anlauf observed from rest (%s)" % [seen])
	_check(actor.get_locomotion_phase()==Graph.Phase.MOVE,"cruise settles into move (%s)" % actor.get_locomotion_phase_name())
	_check(max_lean>deg_to_rad(0.5) and max_lean<=deg_to_rad(5.0)+0.0001,"forward start lean visible and bounded (%.2f deg)" % rad_to_deg(max_lean))
	_check(absf(actor.get_body_lean().x)<deg_to_rad(1.0),"lean decays at cruise (%.2f deg)" % rad_to_deg(actor.get_body_lean().x))
	metrics["start_lean_max_deg"] = rad_to_deg(max_lean)
	metrics["start_mean_blend_speed_error_mps"] = start_blend_error/maxf(1.0,float(start_samples))
	metrics["start_frames"] = start_samples
	# --- Bremsen / Auslauf: release input at run speed.
	seen.clear()
	var min_lean: float = 0.0
	var cruise_speed: float = actor.get_planar_speed()
	var spine_before: Basis = skeleton.get_bone_global_pose(spine).basis
	var spine_turned: float = 0.0
	actor.stop_motion()
	for frame: int in range(90):
		var before: Vector3 = actor.global_position
		await physics_frame
		await process_frame
		min_lean = minf(min_lean,actor.get_body_lean().x)
		if actor.get_locomotion_phase()==Graph.Phase.BRAKE:
			var angle: float = spine_before.get_rotation_quaternion().angle_to(skeleton.get_bone_global_pose(spine).basis.get_rotation_quaternion())
			spine_turned = maxf(spine_turned,angle)
		_check(actor.global_position.distance_to(before)<cruise_speed/50.0+0.01,"braking never adds travel beyond the body solver")
	_check(seen.has(Graph.Phase.BRAKE),"braking observed (%s)" % [seen])
	_check(actor.get_locomotion_phase()==Graph.Phase.IDLE,"comes to rest idle (%s)" % actor.get_locomotion_phase_name())
	_check(min_lean<-deg_to_rad(0.5) and min_lean>=-deg_to_rad(7.0)-0.0001,"backward brake lean visible and bounded (%.2f deg)" % rad_to_deg(min_lean))
	_check(actor.get_planar_speed()<0.10,"body actually stopped")
	metrics["brake_lean_min_deg"] = rad_to_deg(min_lean)
	metrics["brake_spine_delta_deg"] = rad_to_deg(spine_turned)
	metrics["cruise_speed_mps"] = cruise_speed
	await _frames(40)
	_check(absf(actor.get_body_lean().x)<deg_to_rad(0.5),"lean returns to authored pose at rest")
	# --- Turn-in-place: face backwards without travel.
	seen.clear()
	var max_twist: float = 0.0
	var start_position: Vector3 = actor.global_position
	var max_blend_y: float = 0.0
	actor.request_facing(Vector3.BACK)
	for frame: int in range(70):
		await physics_frame
		await process_frame
		max_twist = maxf(max_twist,absf(actor.get_body_lean().y))
		if actor.get_locomotion_phase()==Graph.Phase.TURN_IN_PLACE:
			var blend: Vector2 = actor.get_animation_tree().get("parameters/Base/Locomotion/blend_position")
			max_blend_y = maxf(max_blend_y,blend.y)
	_check(seen.has(Graph.Phase.TURN_IN_PLACE),"turn-in-place observed (%s)" % [seen])
	_check(max_twist>deg_to_rad(0.5) and max_twist<=deg_to_rad(8.0)+0.0001,"shoulders lead turn, bounded (%.2f deg)" % rad_to_deg(max_twist))
	_check(max_blend_y<0.05,"no march cycle leaks into turn-in-place (blend y %.3f)" % max_blend_y)
	var drift: Vector2 = Vector2(actor.global_position.x-start_position.x,actor.global_position.z-start_position.z)
	_check(drift.length()<0.02,"turn-in-place adds no root travel (%.4f m)" % drift.length())
	_check(Vector3.FORWARD.rotated(Vector3.UP,actor.global_rotation.y).dot(Vector3.BACK)>0.95,"actor finished facing back")
	await _frames(40)
	_check(actor.get_locomotion_phase()==Graph.Phase.IDLE,"turn settles to idle")
	metrics["turn_twist_max_deg"] = rad_to_deg(max_twist)
	metrics["turn_drift_m"] = drift.length()
	# --- Static authority contract: graph contains no body motion writes.
	var source: String = FileAccess.get_file_as_string("res://scripts/character_core/locomotion_graph.gd")
	_check(not source.contains("move_and_slide") and not source.contains("global_position") and not source.contains(".velocity") and not source.contains("global_transform") and not source.contains("root_motion"),"graph has no movement authority or root motion")
	var core: String = FileAccess.get_file_as_string("res://scripts/character_core/character_core.gd")
	_check(core.count("move_and_slide()")==1,"CharacterCore keeps exactly one move_and_slide call")
	actor.free()
	_finish()

func _finish() -> void:
	if is_instance_valid(stage):
		stage.free()
	print("LOCOMOTION_PHASE_METRICS ",JSON.stringify(metrics))
	print("LOCOMOTION_PHASE_RESULT checks=%d failures=%d" % [checks,failures.size()])
	print("LOCOMOTION_PHASE_PASS" if failures.is_empty() else "LOCOMOTION_PHASE_FAIL")
	quit(0 if failures.is_empty() else 1)
