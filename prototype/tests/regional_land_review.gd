extends SceneTree
## Real streamed geometry; output is local review material, never a public artifact.
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Far := preload("res://scripts/world/land/far_relief.gd")
var ground := Terrain.new()
var sun := DirectionalLight3D.new()
var camera := Camera3D.new()
var environment := Environment.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() != 1 or not args[0].is_absolute_path():
		printerr("A display and an absolute private capture directory are required.")
		quit(2)
		return
	var directory := args[0]
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		quit(2)
		return
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(ground)
	var far := Far.new()
	stage.add_child(far)
	stage.add_child(sun)
	sun.rotation_degrees = Vector3(-42,-32,0)
	sun.shadow_enabled = true
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	camera.environment = environment
	camera.far = Far.CAMERA_FAR_M
	stage.add_child(camera)
	camera.current = true
	var targets := {"bridge": Terrain.Plan.Relief.BRIDGE, "ford": Terrain.Plan.Relief.FORD,
		"oakwood": Vector2(-4300,-5900), "western_lake": Terrain.Plan.Relief.WEST_LAKE + Vector2(700,300),
		"western_pass": Vector2(-9500,-10000)}
	for id: String in targets:
		var point: Vector2 = targets[id]
		var target := Vector3(point.x, Terrain.surface_height(point) + 2.0, point.y)
		far.follow(target, "balanced")
		for i in 45:
			ground.follow(target, "balanced")
		camera.position = target + Vector3(68,42,76)
		if id == "oakwood":
			camera.position = target + Vector3(18,9,24)
		camera.look_at(target)
		await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(directory.path_join(id + ".png")) != OK:
			quit(1)
			return
	stage.free()
	print("REGIONAL_LAND_REVIEW frames=", targets.size())
	quit()
