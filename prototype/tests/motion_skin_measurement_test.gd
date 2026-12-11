extends SceneTree
const Person=preload("res://scripts/visuals/village_person.gd")
const SkinFixture=preload("res://tests/motion_skin_measurement.gd")
const Registry=preload("res://scripts/visuals/meshy_character_registry.gd")
## Figures that have no approved body in today's cast: adults appear only as a
## named AdultCast figure or a COMBAT_CAST fighter (village_person.gd _path,
## 11d927aaf/43f1ee6d2). Their measurement stays required and red until the
## owner decides their casting; nothing stands in for them in this test.
const BLOCKED:={
	"archer":"resident archer (italia, 32) is not in the approved cast (COMBAT_CAST/OWNER_STORY); Heinz decides the casting",
	"worker":"regional_worker (han, 32) is not in the approved cast (COMBAT_CAST/OWNER_STORY); Heinz decides the casting",
	"unit_roman_signifer":"unit_roman_signifer is not in the approved cast (COMBAT_CAST/OWNER_STORY); Heinz decides the casting"}
## The exact approved Meshy figure each measured identity must show.
const EXPECTED_ASSET:={"meshy":"unit_germanic_axe_fighter","legionary":"combat_legionary","raider":"combat_raider",
	"unit_germanic_axe_fighter":"unit_germanic_axe_fighter","combat_legionary":"combat_legionary"}
var checks:=0
var failed:=0
var blocked:=0


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		failed+=1
		if "_BLOCKED " in label: blocked+=1
		push_error(label)


## A missing body is a red check, never a script error or a timeout.
func _body_present(actor: Person, identity: String, label: String, level: int) -> bool:
	var present:=is_instance_valid(actor.body) and is_instance_valid(actor._motion.skeleton)
	if BLOCKED.has(identity):
		_check(present,identity+"_BLOCKED "+label+" has no measurable body: "+str(BLOCKED[identity]))
	else:
		_check(present,label+" has an actual body and rig")
	if present and EXPECTED_ASSET.has(identity):
		_check(actor.active_model_path==Registry.tier_path(str(EXPECTED_ASSET[identity]),level),label+" measures exactly "+str(EXPECTED_ASSET[identity])+": "+actor.active_model_path)
	print("MOTION_SKIN_BODY ",label," present=",present," model=",actor.active_model_path)
	return present


func _run() -> void:
	for identity: String in ["hero","meshy","legionary","raider","archer","worker"]:
		var actor:=Person.new()
		root.add_child(actor)
		actor.set_process(false)
		actor.position=Vector3(0,.9,0)
		match identity:
			"hero": actor.configure("player","italia",18)
			"meshy":
				# Production route of the axe fighter (village_life_world.gd): an enemy.
				actor.configure("enemy","germania",32)
				actor.configure_meshy("unit_germanic_axe_fighter")
			# Additional approved combat figures (COMBAT_CAST) as measured bodies.
			"legionary": actor.configure("enemy","italia",32)
			"raider": actor.configure("enemy","germania",32)
			# Unchanged previous routes: no approved figure today (BLOCKED).
			"archer": actor.configure_resident("italia",32,"archer")
			"worker": actor.configure("regional_worker","han",32)
		actor._reload(3)
		actor._check_lod=100000.0
		await process_frame
		if not _body_present(actor,identity,identity,3):
			actor.free()
			continue
		var skin:=SkinFixture.new()
		skin.bind(actor.body)
		_check(skin.errors.is_empty(),identity+" actual skin fixture binds")
		var maximum:=0.0
		var packed_count:=0
		for action: String in ["idle","march","run","jab_left","high_kick"]:
			for phase: float in [.03,.24,.56,.91]:
				actor.sample_pose(action,phase)
				actor._motion.skeleton.force_update_all_bone_transforms()
				var accelerated:=skin.sample()
				var vertices: Array[PackedVector3Array]=[]
				for surface: Dictionary in skin.surfaces: vertices.append(surface.last_posed.duplicate())
				var exact:=skin.sample(true)
				packed_count+=int(accelerated.packed_surfaces)
				for surface in skin.surfaces.size():
					var cpu: PackedVector3Array=skin.surfaces[surface].last_posed
					for vertex in cpu.size(): maximum=maxf(maximum,cpu[vertex].distance_to(vertices[surface][vertex]))
				_check(accelerated.finite and exact.finite,identity+" finite actual vertices "+action+" "+str(phase))
				_check(accelerated.skin_edge_violations==exact.skin_edge_violations,identity+" identical skin-edge result "+action)
				_check(absf(float(accelerated.max_sole_penetration_m)-float(exact.max_sole_penetration_m))<.00002,identity+" identical real sole result "+action)
		_check(maximum<.00002,identity+" accelerated and full CPU geometry agree")
		print("MOTION_SKIN_BACKEND ",identity," packed_surfaces=",packed_count," max_vertex_difference_m=",maximum," sentinel_max_m=",skin.packed_validation_error_m)
		actor.free()
	await _test_meshy_world_contacts()
	print("MOTION_SKIN_TEST ",checks," checks; ",failed," failed; ",blocked," of them BLOCKED (casting decision by Heinz)")
	quit(0 if failed==0 else 1)


func _test_meshy_world_contacts() -> void:
	# A valid ankle trajectory does not prove that its actual skin is planted.
	# LOD smoothing previously mixed a rigid sole into the shin: the ankle
	# remained fixed while the Germanic LOD3 sole slid more than 17 mm.
	for identity: String in ["unit_germanic_axe_fighter","combat_legionary","unit_roman_signifer"]:
		for level in [0,3]:
			var actor:=Person.new()
			root.add_child(actor)
			actor.set_process(false)
			match identity:
				"unit_germanic_axe_fighter":
					# Production route of the axe fighter (village_life_world.gd): an enemy.
					actor.configure("enemy","germania",32)
					actor.configure_meshy(identity)
				# Additional approved combat figure (COMBAT_CAST legionary).
				"combat_legionary": actor.configure("enemy","italia",32)
				"unit_roman_signifer":
					# Unchanged previous route: no approved figure today (BLOCKED).
					actor.configure_resident("italia",32,"legionary")
					actor.configure_meshy(identity)
			actor._reload(level)
			actor._check_lod=100000.0
			await process_frame
			var label:="%s LOD%d" % [identity,level]
			if not _body_present(actor,identity,label,level):
				actor.free()
				continue
			var skin:=SkinFixture.new()
			skin.bind(actor.body)
			_check(skin.errors.is_empty(),label+" actual contact skin binds")
			for action: String in ["march","run"]:
				actor.position=Vector3(0,.9,0)
				actor.reset_motion()
				var speed:=1.45 if action=="march" else 3.6
				actor.drive(speed)
				actor._play(action,0.0,0.0)
				var seconds:=actor.locomotion_stride(action)/speed
				var frames:=int(ceil(seconds*60.0))
				var elapsed:=0.0
				var anchors:={}
				var contacts:={"L":0,"R":0}
				var max_slip:=0.0
				var max_penetration:=0.0
				var skin_edges:=0
				var finite:=true
				for frame in frames+1:
					var target:=float(frame)/frames*seconds
					var delta:=target-elapsed
					actor.position.z-=speed*delta
					actor._process(delta)
					actor._motion.skeleton.force_update_all_bone_transforms()
					var observed:=skin.sample()
					finite=finite and bool(observed.finite)
					max_penetration=maxf(max_penetration,float(observed.max_sole_penetration_m))
					skin_edges+=int(observed.skin_edge_violations)
					var next_anchors:={}
					for key: int in observed.contact_points:
						var side:="R" if key%2==1 else "L"
						if not actor.world_foot_supported(side): continue
						contacts[side]+=1
						var point: Vector3=observed.contact_points[key]
						var anchor: Vector3=anchors.get(key,point)
						max_slip=maxf(max_slip,Vector2(point.x-anchor.x,point.z-anchor.z).length())
						next_anchors[key]=anchor
					anchors=next_anchors
					elapsed=target
				_check(finite,label+" finite live "+action+" skin")
				for side: String in ["L","R"]:
					_check(contacts[side]>0,label+" live "+action+" has actual "+side+" sole contacts")
				# Existing motion-gate limits, unchanged by this regression.
				_check(max_slip<=.015,label+" live "+action+" planted sole slip: "+str(max_slip))
				_check(max_penetration<=.01,label+" live "+action+" sole penetration: "+str(max_penetration))
				_check(skin_edges==0,label+" live "+action+" skin remains connected")
				print("MOTION_SKIN_CONTACT ",label," ",action," samples=",contacts," slip_m=",max_slip," penetration_m=",max_penetration," skin_edge_violations=",skin_edges)
			actor.free()
