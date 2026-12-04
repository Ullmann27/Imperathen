extends SceneTree
const Person := preload("res://scripts/visuals/village_person.gd")
var out := ""
var who := "youth"
var person: Person
var camera: Camera3D
var queue: Array = []
var wait := 0
var started := false

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--who="):
			who = arg.trim_prefix("--who=")
	process_frame.connect(_step)

func _setup() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(.52, .6, .7)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(.85, .85, .85)
	environment.environment.ambient_light_energy = .8
	root.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	ground.mesh = plane
	root.add_child(ground)
	ground.name = "Ground"
	person = Person.new()
	root.add_child(person)
	if who == "youth":
		person.configure("player", "italia", 12)
		person.configure_meshy_youth(true, "civil")
	else:
		person.configure_resident("italia", 38, "civilian_woman" if who in ["julia", "aurelia", "cassia"] else "civilian_man", 0, null, "vil:" + who)
	person.set_process(false)
	person.set_physics_process(false)
	person._check_lod = 10000.0
	camera = Camera3D.new()
	camera.fov = 36
	root.add_child(camera)
	camera.current = true
	print("FIDGET_MODEL ", person.active_model_path, " clip=", person.clip, " free=", person._fidgets_free())
	for index in person._fidgets.ORDER.size():
		for view: Array in [["front", Vector3(0.6, 1.15, -3.0)], ["side", Vector3(-2.9, 1.15, -0.9)]]:
			queue.append({"index": index, "view": view[0], "at": view[1], "frames": 36})
	queue.append({"index": -1, "view": "walk", "at": Vector3(0.6, 1.15, -3.0), "frames": 0})

func _step() -> void:
	if not started:
		started = true
		_setup()
		return
	if wait > 0:
		wait -= 1
		if wait == 0:
			var shot: Dictionary = queue.pop_front()
			var name := "walk" if int(shot.index) < 0 else String(person._fidgets.ORDER[int(shot.index)])
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, who, name, shot.view])
			print("FIDGET_SHOT ", name, " ", shot.view, " kind=", person._fidgets.kind(), " w=", snappedf(person._fidgets.weight(), 0.01))
		return
	if queue.is_empty():
		quit(0)
		return
	var next: Dictionary = queue[0]
	if int(next.index) >= 0:
		person._fidgets.reset()
		person._fidgets._index = int(next.index)
		person._fidgets._wait = 0.0
		for frame in int(next.frames):
			person._process(1.0 / 30.0)
	else:
		# Mid-gesture, then the first step: the arm must be back with the walk.
		person._fidgets.reset()
		person._fidgets._index = 1
		person._fidgets._wait = 0.0
		for frame in 30:
			person._process(1.0 / 30.0)
		person.drive(1.4)
		for frame in 9:
			person._process(1.0 / 30.0)
		print("FIDGET_AFTER_STEP kind=", person._fidgets.kind(), " w=", person._fidgets.weight(), " clip=", person.clip)
	var rig: Skeleton3D = person._motion.skeleton
	var feet := rig.to_global(rig.get_bone_global_rest(rig.find_bone("Foot_L")).origin).y
	var middle := Vector3(0, feet + 0.80, 0)
	(root.get_node("Ground") as Node3D).position.y = feet
	camera.position = middle + Vector3(next.at) - Vector3(0, 0.95, 0)
	camera.look_at(middle)
	wait = 3
