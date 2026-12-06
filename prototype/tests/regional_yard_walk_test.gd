extends SceneTree
## Local collision and eye-height evidence, not a campaign or a travel unlock.
const Sites := preload("res://scripts/world/land/regional_settlements.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const Sim := preload("res://scripts/domain/tribal_world.gd")
const Look := preload("res://scripts/rendering/village_look.gd")
const City := preload("res://scripts/world/city_exploration.gd")
const DT := 1.0/60
var ground: Terrain
var sites: Sites
var walker := CharacterBody3D.new()
var eye := Camera3D.new()
var images := ""
var failures: Array[String] = []
var metres := 0.0
var lost := 0
var speed := 2.9
var country: City.Outskirts

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--stadtland"):
		args.remove_at(args.find("--stadtland"))
		country = City.Outskirts.new()
	var long_roads := args.has("--fernwege")
	if long_roads:
		args.remove_at(args.find("--fernwege"))
		speed = 18.0 # Accelerated collision survey, not a rider or gameplay speed.
	if not args.is_empty():
		if args.size()!=1 or DisplayServer.get_name()=="headless" or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]):
			quit(2)
			return
		images = args[0]
		RenderingServer.render_loop_enabled = false
	var stage := Node3D.new()
	root.add_child(stage)
	if country==null:
		ground = Terrain.new()
		sites = Sites.new()
		stage.add_child(ground)
		stage.add_child(sites)
		sites.ground_changed.connect(ground.set_earthworks)
		sites.sync_tribes(Sim.new_state(58))
	else:
		stage.add_child(country)
		var date := City.Calendar.to_jdn(100,6,1)
		var excluded := {}
		var original := City.dated_city(date,true,excluded)
		stage.add_child(original)
		City.add_monument(stage,"low",date)
		var source := (load(City.CITY_COLLISION) as PackedScene).instantiate() as Node3D
		City.prune_future_city_nodes(source,date,excluded)
		City._remove_legacy_amphitheatre(source)
		stage.add_child(source)
		City.install_static_colliders(stage,source,"CityCollision_")
		source.free()
	stage.add_child(walker)
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	walker.add_child(collider)
	walker.floor_snap_length = .30
	walker.add_child(eye)
	eye.position.y = .67
	eye.current = true
	if not images.is_empty():
		var sky := Sky.new()
		sky.sky_material = ProceduralSkyMaterial.new()
		eye.environment = Environment.new()
		eye.environment.background_mode = Environment.BG_SKY
		eye.environment.sky = sky
		eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		var sun := DirectionalLight3D.new()
		stage.add_child(sun)
		sun.shadow_enabled = true
		Look.apply_solar_time(12,1,sun,eye.environment,null)
	if country!=null:
		for west: bool in [true,false]:
			var route := PackedVector2Array([Vector2(-110 if west else 20,65)])
			route.append_array(PackedVector2Array(City.Outskirts.WEST if west else City.Outskirts.EAST))
			if west: route.append(City.Outskirts.FARM+Vector2(-1,13))
			else:
				for p: Vector2 in Sites.Roman.QUARRY_APPROACH: route.append(City.Outskirts.QUARRY+p)
			await _traverse("rom-west" if west else "rom-ost",route)
	elif long_roads:
		var roads := Terrain.Plan.Highroads.paths(Terrain.Plan.POIS)
		for id: String in roads:
			await _traverse(id,roads[id])
	else:
		for id: String in sites.places:
			await _site(id,sites.places[id])
	stage.free()
	print("REGIONAL_YARD_WALK_RESULT ",JSON.stringify({"failures":failures}))
	quit(0 if failures.is_empty() else 1)

func _site(id: String, site: Dictionary) -> void:
	var route := PackedVector2Array()
	match id:
		"western_farm": route = PackedVector2Array([Vector2(-1,43),Vector2(-1,13),Vector2(-1,-2)])
		"eastern_quarries":
			route.append(Vector2(-44,2))
			route.append_array(PackedVector2Array(Sites.Roman.QUARRY_APPROACH))
		"river_town":
			var lane := (Sites.Roman.LANE_WEST+Sites.Roman.LANE_EAST)*.5
			route = PackedVector2Array([Vector2(29,45),Vector2(lane,45),Vector2(lane,2),Vector2(lane,-36),Vector2(28,-36)])
		_:
			var radius := Terrain.Earth.radius(site.counts.longhouse)
			route = PackedVector2Array([Terrain.Earth.rim(site.center,PI*.5,radius+33),Vector2.ZERO])
	for i in route.size(): route[i] += Vector2(site.center)
	await _traverse(id,route)

func _traverse(id: String, route: PackedVector2Array) -> void:
	var start := route[0]
	var floor_m := City.Outskirts.floor_height(start) if country!=null else Terrain.cut_surface(start,sites.cuts)
	walker.position = Vector3(start.x,floor_m+1.2,start.y)
	if start==Terrain.Plan.Relief.BRIDGE:
		# The deck, not the riverbed, is the departure surface for both eastern legs.
		walker.position.y = Terrain.Plan.Relief.shore(start).y+3.0+1.2
	walker.velocity = Vector3.ZERO
	metres = 0.0
	lost = 0
	for i in 45:
		await physics_frame
		_stream()
		_step(Vector2.ZERO)
	if not walker.is_on_floor():
		failures.append(id+": no floor on approach")
		return
	await _picture(id+"-hinweg",route[1])
	for i in range(1,route.size()):
		if not await _walk(id,route[i]): return
		if id=="river_town" and i==2: await _picture(id+"-gasse",route[i+1])
	await _picture(id+"-ort",route[-2])
	if id=="river_town": await _picture(id+"-basilika",Vector2(sites.places[id].center)+Vector2(27,-54))
	for i in range(route.size()-2,-1,-1):
		if not await _walk(id,route[i]): return
	await _picture(id+"-zurueck",route[1])
	if lost>0: failures.append("%s: %d ungrounded steps" % [id,lost])
	print("YARD_RETURN ",JSON.stringify({"id":id,"metres":metres,"lost":lost,"end_error":_here().distance_to(start)}))

func _here() -> Vector2:
	return Vector2(walker.position.x,walker.position.z)

func _stream() -> void:
	if country!=null:
		country.follow(_here())
	else:
		ground.follow(walker.position,"low",walker.velocity)
		sites.follow(walker.position,12)

func _step(axis: Vector2) -> void:
	walker.velocity = Vector3(axis.x*speed,-.3 if walker.is_on_floor() else walker.velocity.y-19.6*DT,axis.y*speed)
	walker.move_and_slide()

func _walk(id: String, target: Vector2) -> bool:
	var budget := ceili((_here().distance_to(target)*1.3+3)/(speed*DT))
	for i in budget:
		if _here().distance_to(target)<.09: return true
		await physics_frame
		var prev := _here()
		_stream()
		_step((target-prev).limit_length(speed*DT)/(speed*DT))
		metres += prev.distance_to(_here())
		lost += int(not walker.is_on_floor())
	var walls := []
	for i in walker.get_slide_collision_count():
		var hit := walker.get_slide_collision(i)
		var shape := hit.get_collider_shape() as CollisionShape3D
		if shape: walls.append([str(shape.global_position),str(shape.shape.get_class()),str(hit.get_normal())])
	failures.append("%s blocked at %s heading for %s; contacts %s" % [id,_here(),target,walls])
	return false

func _picture(id: String, aim: Vector2) -> void:
	if images.is_empty(): return
	eye.look_at(Vector3(aim.x,eye.global_position.y,aim.y))
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image==null or image.is_empty() or image.save_jpg(images.path_join(id+".jpg"),.9)!=OK:
		failures.append("Missing eye-height frame: "+id)
	RenderingServer.render_loop_enabled = false
