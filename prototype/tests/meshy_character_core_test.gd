extends SceneTree
## Exact recovered GLBs use the existing core, every LOD, no alternate animation driver.
const Factory = preload("res://scripts/character_core/meshy_core_adapter.gd")
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("MESHY_CORE_FAIL ",label)
	return ok

func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame
		await process_frame

func _feet(actor: CharacterCore, label: String) -> void:
	for side: int in [0,1]:
		var receipt: Dictionary = actor.get_foot_contact(side)
		if not _check(not receipt.is_empty(),label+" native contact receipt"):
			continue
		var target: Vector3 = receipt.target
		var solved: Vector3 = receipt.solved_ankle
		var desired: Vector3 = receipt.desired_target
		_check(bool(receipt.grounded) and bool(receipt.locked) and float(receipt.weight)>.90,label+" planted foot")
		_check(target.is_finite() and solved.is_finite() and desired.is_finite(),label+" finite target and ankle")
		_check(target.distance_to(solved)<.04,label+" 40mm native ankle tolerance")
		_check(target.distance_to(desired)<.04,label+" 40mm intended contact tolerance")

func _run() -> void:
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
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
	_check(Factory.instantiate_family("unknown",0)==null,"Unknown identity rejected")
	for family: String in Factory.FAMILIES:
		for level: int in range(4):
			var label: String = "%s/%d" % [family,level]
			var actor: CharacterCore = Factory.instantiate_family(family,level)
			if not _check(actor!=null,label+" exact imported model exists"):
				continue
			actor.position.y = .05
			stage.add_child(actor)
			if not _check(actor.is_character_ready(),label+" binds existing CharacterCore"):
				actor.free()
				continue
			var rig: Skeleton3D = actor.get_character_skeleton()
			var eq: EquipmentComponent = actor.get_node("EquipmentComponent") as EquipmentComponent
			_check(rig.get_bone_count()==15 and eq.is_equipment_ready(),label+" skeleton and original equipment contract")
			_check(actor.get_animation_tree().active and not actor.get_upper_filter_paths().is_empty(),label+" actual animation graph and upper mask")
			_check(not actor.advance_external_tick(1.0/60.0),label+" automatic tick cannot be duplicated")
			await _frames(90)
			_feet(actor,label+" idle")
			var start: Vector3 = actor.global_position
			_check(actor.request_motion(Vector3.FORWARD,1.0,CharacterCore.Gait.WALK),label+" normal core motion intent")
			await _frames(80)
			_check(actor.get_planar_speed()>.8 and actor.global_position.z < start.z-.8,label+" collision-resolved movement")
			_check(actor.set_upper_body_clip(&"block",1.0),label+" shared upper-body clip")
			await _frames(25)
			_check(float(actor.get_animation_tree().get("parameters/UpperBody/blend_amount"))>.8,label+" filtered animation layer")
			actor.clear_upper_body()
			actor.stop_motion()
			await _frames(90)
			_check(actor.get_planar_speed()<.10,label+" actual stopping")
			_feet(actor,label+" stopped")
			actor.set_physics_process(false)
			var before: Vector3 = actor.global_position
			actor.request_motion(Vector3.RIGHT,1.0,CharacterCore.Gait.WALK)
			for tick: int in range(60):
				await physics_frame
				if not _check(actor.advance_external_tick(1.0/60.0),label+" externally clocked same solver"):
					break
			_check(actor.global_position.x>before.x+.5,label+" external motion actually moves body")
			print("MESHY_CORE_MODEL ",label," path=",actor.get_meta("meshy_core_path"))
			actor.free()
			await _frames(2)
	stage.free()
	print("MESHY_CORE_RESULT checks=%d failures=%d" % [checks,failures.size()])
	print("MESHY_CORE_PASS" if failures.is_empty() else "MESHY_CORE_FAIL")
	quit(0 if failures.is_empty() else 1)
