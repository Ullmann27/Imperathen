extends SceneTree
## Real hidden-parent and hide/show lifecycle on the unchanged imported rig.
const Scene: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")
const SkinMeasurement = preload("res://tests/motion_skin_measurement.gd")
const DT: float = 1.0/60.0
var checks: int = 0
var failures: Array[String] = []
var cases: Array[Dictionary] = []
var receipt: String = "user://core-visibility.json"

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST")!="1":
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--receipt="): receipt = argument.trim_prefix("--receipt=")
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("CORE_VISIBILITY_FAIL ",label)
	return ok

func _floor(stage: Node3D) -> void:
	var floor: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(20.0,0.2,20.0)
	shape.shape = box
	floor.position.y = -0.1
	floor.add_child(shape)
	stage.add_child(floor)

func _tick(actor: CharacterCore) -> bool:
	await physics_frame
	if not actor.is_character_ready(): return false
	var rig: Skeleton3D = actor.get_character_skeleton()
	var done: Array[bool] = [false]
	var callback: Callable = func() -> void: done[0] = true
	rig.skeleton_updated.connect(callback,CONNECT_ONE_SHOT)
	var accepted: bool = actor.advance_external_tick(DT)
	for attempt: int in range(3):
		if done[0]: break
		await process_frame
	if rig.skeleton_updated.is_connected(callback): rig.skeleton_updated.disconnect(callback)
	return accepted and done[0]

func _case(hidden_at_spawn: bool) -> void:
	var label: String = "hidden_parent_spawn" if hidden_at_spawn else "hide_after_ready"
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	_floor(stage)
	var parent: Node3D = Node3D.new()
	parent.visible = not hidden_at_spawn
	stage.add_child(parent)
	var actor: CharacterCore = Scene.instantiate() as CharacterCore
	actor.position.y = 0.05
	parent.add_child(actor)
	actor.set_physics_process(false)
	var same_instance: int = actor.get_instance_id()
	var entry: Dictionary = {"case":label,"ready_at_spawn":actor.is_character_ready()}
	_check(actor.is_character_ready(),label+": original rig binds independently of world visibility")
	if not hidden_at_spawn and actor.is_character_ready():
		for frame: int in range(90):
			if not await _tick(actor): break
		parent.hide()
		entry["hidden_tick_completed"] = await _tick(actor)
		_check(bool(entry.hidden_tick_completed),label+": one real native tick survives world hide")
		entry["foot_enabled_while_hidden"] = bool(actor.get_node("FootPlacement").get("_enabled"))
		_check(bool(entry.foot_enabled_while_hidden),label+": inherited invisibility does not terminally disable feet")
	parent.show()
	entry["ready_after_show"] = actor.is_character_ready()
	_check(bool(entry.ready_after_show),label+": same rig remains ready after show")
	_check(actor.get_instance_id()==same_instance,label+": no replacement actor or rebind workaround")
	if actor.is_character_ready():
		for frame: int in range(90):
			if not await _tick(actor): break
		var skin: RefCounted = SkinMeasurement.new()
		skin.bind(actor.get_node("RigRoot/OriginalRig") as Node3D)
		var observed: Dictionary = skin.sample()
		entry["skin_finite"] = bool(observed.finite)
		entry["sole_penetration_m"] = observed.max_sole_penetration_m
		_check(skin.errors.is_empty() and bool(observed.finite),label+": original visible skin measures finitely")
		_check(observed.max_sole_penetration_m!=null and float(observed.max_sole_penetration_m)<=0.01,label+": unchanged actual 10-mm sole penetration limit")
		entry["contacts"] = []
		for side: int in [0,1]:
			var contact: Dictionary = actor.get_foot_contact(side)
			entry.contacts.append({"grounded":contact.grounded,"locked":contact.locked,"weight":contact.weight,
				"sole_vertex_count":contact.get("sole_vertex_count",0),"target":str(contact.target),"solved":str(contact.solved_ankle)})
			_check(bool(contact.grounded) and bool(contact.locked) and float(contact.weight)>.999,label+": real planted contact resumes "+str(side))
			_check(int(contact.get("sole_vertex_count",0))>0,label+": original sole geometry retained "+str(side))
			_check((contact.target as Vector3).distance_to(contact.solved_ankle as Vector3)<=0.04,label+": original native target tolerance "+str(side))
	cases.append(entry)
	stage.free()
	await process_frame

func _run() -> void:
	await _case(true)
	await _case(false)
	var sources: Dictionary = {}
	for path: String in ["scripts/character_core/foot_placement.gd","scripts/character_core/character_core.gd",
		"scripts/character_core/locomotion_graph.gd","scenes/character_core/imperathen_character.tscn",
		"assets/characters/frontier_legionary_0.glb","tests/core_visibility_test.gd","tests/motion_skin_measurement.gd"]:
		sources[path] = FileAccess.get_sha256("res://"+path)
	var output: FileAccess = FileAccess.open(receipt,FileAccess.WRITE)
	_check(output!=null,"lifecycle receipt opens")
	if output!=null:
		output.store_string(JSON.stringify({"scope":"Actual native world-visibility lifecycle, original model and unchanged geometry limits",
			"checks":checks,"failures":failures,"passed":failures.is_empty(),"sources":sources,"cases":cases},"\t"))
		output.close()
	print("CORE_VISIBILITY_RESULT checks=",checks," failures=",failures.size())
	print("CORE_VISIBILITY_PASS" if failures.is_empty() else "CORE_VISIBILITY_FAIL")
	quit(0 if failures.is_empty() else 1)
