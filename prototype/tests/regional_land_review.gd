extends SceneTree
## Real streamed geometry; output is local review material, never a public artifact.
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Far := preload("res://scripts/world/land/far_relief.gd")
const Places := preload("res://scripts/world/land/regional_settlements.gd")
const Look := preload("res://scripts/rendering/village_look.gd")
var ground := Terrain.new()
var sun := DirectionalLight3D.new()
var camera := Camera3D.new()
var environment := Environment.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() not in [1,2] or not args[0].is_absolute_path():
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
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	camera.environment = environment
	camera.far = Far.CAMERA_FAR_M
	stage.add_child(camera)
	camera.current = true
	var targets := {"bridge": Terrain.Plan.Relief.BRIDGE, "ford": Terrain.Plan.Relief.FORD,
		"oakwood": Vector2(-4300,-5900), "western_lake": Terrain.Plan.Relief.WEST_LAKE + Vector2(700,300),
		"western_pass": Vector2(-9500,-10000)}
	var settlements := Places.new()
	stage.add_child(settlements)
	var station := preload("res://scripts/world/regional_waystation.gd").new()
	stage.add_child(station)
	station.setup(Terrain.surface_height)
	settlements.ground_changed.connect(ground.set_earthworks)
	var hours := [12]
	var angles := [0]
	if args.size() == 2:
		targets.clear()
		if args[1]=="ostweg":
			for stand: Dictionary in Terrain.Woods.STANDS:
				var i := int(stand.leg)
				var a := Terrain.Footpath.WAYPOINTS[i]
				var axis := a.direction_to(Terrain.Footpath.WAYPOINTS[i+1])
				targets["wald"+str(i)] = a+axis*(float(stand.start_m)+33)
			targets["weidenhof"] = Terrain.Footpath.WAYPOINTS[2]
		elif args[1] in ["rhine","earth"]:
			settlements.sync_tribes(preload("res://scripts/domain/tribal_world.gd").new_state(58))
		elif args[1] != "roman":
			printerr("Select roman, rhine, earth or ostweg.")
			quit(2)
			return
		if args[1] == "earth":
			var site: Dictionary = settlements.places.tribe_ubii_rhine_s1
			targets["work_pit"] = site.center+Vector2(10,8)
			targets["ditch"] = site.center+Terrain.Earth.rim(site.center,0,Terrain.Earth.radius(site.counts.longhouse)+24.5)
		elif args[1]!="ostweg":
			for id: String in settlements.places:
				if (args[1] == "rhine") == id.begins_with("tribe_"):
					targets[id] = settlements.places[id].center
			hours = [12,22]
			angles = [0,120,240]
	var frames := 0
	for id: String in targets:
		var point: Vector2 = targets[id]
		var target := Vector3(point.x, Terrain.surface_height(point) + 2.0, point.y)
		station.follow_architecture(point)
		far.follow(target, "balanced")
		for i in 45:
			ground.follow(target, "balanced")
		for hour: int in hours:
			settlements.follow(target,hour)
			Look.apply_season_light(0,sun,environment,null)
			Look.apply_solar_time(hour,0,sun,environment,null)
			for angle: int in angles:
				var eye := Vector3(68,42,76) if id != "oakwood" else Vector3(18,9,24)
				if args.size() == 2 and angle == 120:
					eye = Vector3(9,3,14) if not id.begins_with("tribe_") else Vector3(-2,3,15)
				if id in ["work_pit","ditch"]:
					eye = Vector3(6,1.3,-.4) if id=="work_pit" else Vector3(5,2,6)
					target.y = Terrain.cut_surface(point,settlements.cuts)+.16
				camera.position = target + eye.rotated(Vector3.UP,deg_to_rad(angle))
				if args.size()==2 and args[1]=="ostweg":
					var leg := 2 if id=="wald2" else 1
					var axis := Terrain.Footpath.WAYPOINTS[leg].direction_to(Terrain.Footpath.WAYPOINTS[leg+1])
					var toward := point+axis*16 if id!="weidenhof" else Terrain.Footpath.HAMLET
					camera.position = Vector3(point.x,Terrain.surface_height(point)+1.58,point.y)
					target = Vector3(toward.x,Terrain.surface_height(toward)+1.7,toward.y)
				camera.look_at(target)
				await process_frame
				await RenderingServer.frame_post_draw
				var file := id + ("-%02d-%03d" % [hour,angle] if args.size()==2 else "") + ".png"
				if root.get_texture().get_image().save_png(directory.path_join(file)) != OK:
					quit(1)
					return
				frames += 1
	stage.free()
	print("REGIONAL_LAND_REVIEW frames=", frames)
	quit()
