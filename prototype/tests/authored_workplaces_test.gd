extends SceneTree
## Production-world acceptance for original workplaces, physical interiors,
## existing residents, bridge access and the unchanged save authority.

const World = preload("res://scripts/world/game_world.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const Catalog = preload("res://scripts/world/village/authored_workplace_catalog.gd")
const Layout = preload("res://scripts/world/village/village_layout.gd")
const Behavior = preload("res://scripts/domain/npc_behavior.gd")
const Childhood = preload("res://scripts/story/village_childhood.gd")
const Life = preload("res://scripts/story/village_life.gd")
const MissionRoute = preload("res://scripts/world/village/mission_route.gd")
const DT: float = 1.0 / 60.0
var _checks: int = 0
var _failures: Array[String] = []
var _manifest: Dictionary = {}
var _walked_metres: float = 0.0
var _max_player_speed: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
		printerr("AUTHORED_WORKPLACES_FAIL ", message)
	return condition


func _run() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Authored workplace acceptance requires IMPERATHEN_ISOLATED_TEST=1")
		quit(2)
		return
	if not _read_inputs():
		_finish()
		return
	var model: Model = Model.new()
	model.new_game("italia", true, true, false, true)
	var before: String = JSON.stringify(model.data)
	var world: World = World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	world._camera_yaw = 0.0
	world._running = false
	await physics_frame
	await physics_frame
	_check(JSON.stringify(model.data) == before, "Scene setup preserves the authoritative WorldModel")
	var workplaces: Node3D = world.regional.get_node_or_null("AuthoredWorkplaces") as Node3D
	if not _check(workplaces != null and bool(workplaces.build_succeeded), "Both original workplaces are built in the production regional village"):
		world.free()
		_finish()
		return
	_check(workplaces.get_child_count() == 3 and workplaces.sites.size() == 2 and is_instance_valid(workplaces.entry_apron), "One scene per original workplace plus its visible entrance apron, without duplicate shells")
	var node_ids: Array[int] = []
	for item: Dictionary in Catalog.SITES:
		var instance: Node3D = workplaces.site_node(String(item["id"]))
		if _check(instance != null, "Runtime scene exists: " + String(item["id"])):
			node_ids.append(instance.get_instance_id())
			_check_geometry(instance, item)
	workplaces.build()
	world.regional.show_origin("italia")
	for index: int in range(Catalog.SITES.size()):
		var instance: Node3D = workplaces.site_node(String(Catalog.SITES[index]["id"]))
		_check(instance != null and instance.get_instance_id() == node_ids[index], "Repeated sync retains the same workplace instance")
	_check_existing_authorities(world, model)
	var navigation_before: int = OS.get_static_memory_usage()
	var navigation_started: int = Time.get_ticks_usec()
	var navigation_probe: PackedVector2Array = MissionRoute.local_path(Vector2(-20.0,4.0),Vector2(Catalog.NERVA_WORK.x,Catalog.NERVA_WORK.z))
	_check(not navigation_probe.is_empty(), "Existing village route authority reaches the authored workplace")
	print("AUTHORED_WORKPLACE_NAVIGATION static_memory_delta_bytes=",OS.get_static_memory_usage()-navigation_before," prepare_microseconds=",Time.get_ticks_usec()-navigation_started)
	var original_required: bool = OS.get_environment("IMPERATHEN_REQUIRE_ORIGINAL_YOUTH") == "1"
	var figure: Node3D = world._figure
	var original_used: bool = figure.youth_outfit == "civil" and figure.active_model_path == figure.youth_path(figure.detail) and figure._uses_youth_mocap()
	_check(not original_required or original_used, "Required production civil youth uses its exact imported family and locomotion binding")
	if original_required and not original_used:
		world.free()
		_finish()
		return
	# Explicit fixture parking leaves the doorway/standing-space probes empty.
	# The real citizen collision layers remain enabled; live routines below
	# restore the original identities and body positions before moving them.
	var parked: Dictionary = {}
	for index: int in range(Catalog.SITES.size()):
		var id: String = Catalog.SITES[index]["resident"]
		var actor: CharacterBody3D = world.population.actors[id]
		parked[id] = actor.position
		actor.position = Vector3(-52.0, 0.0, 4.0 + float(index) * 2.0)
	await physics_frame
	for item: Dictionary in Catalog.SITES:
		await _check_interior(world, item)
		await _check_wall(world, item)
	for id: String in parked:
		var actor: CharacterBody3D = world.population.actors[id]
		actor.position = parked[id]
	world._player.position = Vector3(0.0, 0.95, 8.0)
	world._player.velocity = Vector3.ZERO
	await physics_frame
	await _check_resident_routines(world, model)
	await _check_save_rejoin(world, model)
	world.set_active(false)
	world.free()
	await process_frame
	_finish()


func _read_inputs() -> bool:
	if not _check(FileAccess.file_exists(Catalog.MANIFEST), "Offline bake manifest exists"):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(Catalog.MANIFEST))
	if not _check(parsed is Dictionary, "Offline bake manifest is an object"):
		return false
	_manifest = parsed
	_check(bool(_manifest.get("passed", false)) and _manifest.get("errors", ["missing"]) == [], "Offline exact geometry bake passed without errors")
	_check(_manifest.get("scope", "") == "offline_exact_authored_geometry_bake", "Manifest describes the exact authored geometry bake")
	var rows: Array = _manifest.get("sites", [])
	_check(rows.size() == Catalog.SITES.size(), "Manifest certifies exactly the two required sources")
	for item: Dictionary in Catalog.SITES:
		var id: String = item["id"]
		var matches: Array[Dictionary] = []
		for row: Dictionary in rows:
			if row.get("id", "") == id:
				matches.append(row)
		if not _check(matches.size() == 1, "Unique source manifest: " + id):
			continue
		var row: Dictionary = matches[0]
		_check((row.get("layout_transforms",[]) as Array).size()==Catalog.layout_translations(id).size(), "Manifest records every complete furniture-group correction: "+id)
		_check(FileAccess.get_sha256(Catalog.source_path(id)) == String(item["source_sha256"]) and row.get("source_sha256", "") == item["source_sha256"], "Pinned original GLB bytes: " + id)
		_check(FileAccess.get_sha256(Catalog.scene_path(id)) == row.get("scene_sha256", ""), "Scene is bound to the current bake: " + id)
		_check(FileAccess.get_sha256(Catalog.collision_path(id)) == row.get("collision_sha256", ""), "Collision is bound to the current bake: " + id)
		_check(row.get("collision_mode", "") == "all_transformed_source_triangles" and int(row.get("static_bodies", 0)) == 1 and int(row.get("triangles", 0)) > 0 and row.get("triangles") == row.get("collision_triangles"), "Exact triangle/body contract: " + id)
	var grid: Variant = JSON.parse_string(FileAccess.get_file_as_string(MissionRoute.GRID_PATH))
	_check(grid is Dictionary and (grid as Dictionary).get("workplace_manifest_sha256", "") == FileAccess.get_sha256(Catalog.MANIFEST), "Route grid was baked against this exact workplace manifest")
	if grid is Dictionary:
		var details: Array = (grid as Dictionary).get("detail_regions",[])
		_check(details.size()==Catalog.SITES.size(), "Both bounded interior navigation tiles are packaged with the village grid")
		for detail: Dictionary in details:
			_check(is_equal_approx(float(detail.get("capsule_radius",0.0)),Layout.CITIZEN_RADIUS) and is_equal_approx(float(detail.get("capsule_height",0.0)),1.8), "Fine navigation retains actual full capsule dimensions")
	return _failures.is_empty()


func _check_geometry(instance: Node3D, item: Dictionary) -> void:
	var id: String = item["id"]
	_check(instance.position.is_equal_approx(item["at"]), "Catalog placement is used: " + id)
	_check(instance.get_meta("source_model", "") == Catalog.source_path(id), "Runtime retains original provenance: " + id)
	var bodies: Array[Node] = instance.find_children("*", "StaticBody3D", true, false)
	if not _check(bodies.size() == 1, "Exactly one static body: " + id):
		return
	var body: StaticBody3D = bodies[0] as StaticBody3D
	var shape: CollisionShape3D = body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if not _check(shape != null and shape.shape is ConcavePolygonShape3D and body.collision_layer == 1, "Native triangle collision on the production world layer: " + id):
		return
	var collision: ConcavePolygonShape3D = shape.shape as ConcavePolygonShape3D
	var actual: PackedVector3Array = collision.get_faces()
	var expected: PackedVector3Array = PackedVector3Array()
	var vertices_colored: int = 0
	for child: Node in instance.get_node("OriginalVisuals").find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh.mesh == null:
			continue
		var transform: Transform3D = instance.global_transform.affine_inverse() * mesh.global_transform
		for vertex: Vector3 in mesh.mesh.get_faces():
			expected.append(transform * vertex)
		for surface: int in range(mesh.mesh.get_surface_count()):
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_COLOR] is PackedColorArray and not (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
				vertices_colored += 1
				var material: BaseMaterial3D = mesh.get_active_material(surface) as BaseMaterial3D
				_check(material != null and material.vertex_color_use_as_albedo and not material.vertex_color_is_srgb, "Original linear glTF COLOR_0 is bound: " + id + "/" + String(mesh.name))
	print("AUTHORED_WORKPLACE_GEOMETRY ",id," vertices=",expected.size()," colored_surfaces=",vertices_colored)
	if _check(actual.size() == expected.size() and not actual.is_empty(), "No source triangles were dropped or substituted: " + id):
		var worst: float = 0.0
		for index: int in range(actual.size()):
			worst = maxf(worst, actual[index].distance_to(expected[index]))
		_check(worst <= 0.00005, "Every baked vertex matches its transformed original within 50 micrometres: " + id)


func _check_existing_authorities(world: World, model: Model) -> void:
	_check(world.population.actors.size() == Layout.RESIDENTS.size() and Layout.RESIDENTS.size() == 28, "All 28 ambient resident identities are used without duplicates")
	_check(world.village_life_world.actors.size() == 15, "Existing story/economic residents remain present")
	_check(world.regional.house_count == Layout.HOMES.size() and Layout.HOMES.size() == 20, "All existing homes remain in place")
	for home: Dictionary in Layout.HOMES:
		var house: Node3D = world.regional.get_node_or_null(NodePath(home["id"])) as Node3D
		_check(house != null and house.position.is_equal_approx(home["at"]), "Original home retained: " + String(home["id"]))
	_check(Childhood.POINTS["bellows"] == Vector2(32.7, -28.4) and Childhood.POINTS["anvil"] == Vector2(32.8, -26.2) and Childhood.POINTS["quench"] == Vector2(32.7, -23.8), "Sextus's existing teaching forge and quest coordinates remain unchanged")
	for id: String in ["julia", "silvanus", "sextus"]:
		var canonical: Vector2 = Life.actor_position(model.data, id)
		var actual: Vector3 = world.village_life_world.actor_position(id)
		_check(Vector2(actual.x, actual.z).is_equal_approx(canonical), "Existing narrative authority stays aligned: " + id)
	for item: Dictionary in Catalog.SITES:
		var id: String = item["resident"]
		var resident: CharacterBody3D = world.population.actors[id]
		_check(resident.collision_layer == Layout.CITIZEN_LAYER and resident.get_meta("resident_id", "") == id, "Original resident body/identity owns workplace attendance: " + id)
		_check(Layout.resident(id)["at"] == Catalog.world_point(item, item["work"]), "Existing routine points to the authored workplace: " + id)
	_check(model._validate_state(model.data).is_empty(), "No extra economy or save schema is introduced")


func _place_player(world: World, point: Vector3) -> void:
	# Fixture placement happens only before a traversal. All subsequent motion
	# goes through the unmodified production input/movement/grounding methods.
	world._player.position = point + Vector3.UP * 0.95
	world._player.velocity = Vector3.ZERO
	world._touch_move = Vector2.ZERO
	for frame: int in range(35):
		await physics_frame
		world._move_player(DT)
	_check(world._player.is_on_floor() and is_finite(world._player_support_floor()), "Production capsule settles on actual authored support")


func _walk_to(world: World, target: Vector3, label: String, max_frames: int = 900) -> bool:
	var reached: bool = false
	var previous: Vector3 = world._player.position
	var last_progress: Vector3 = previous
	var stalled: int = 0
	for frame: int in range(max_frames):
		var offset: Vector2 = Vector2(target.x-world._player.position.x,target.z-world._player.position.z)
		if offset.length() <= 0.04:
			reached = true
			break
		world._touch_move = offset.normalized() * minf(1.0, offset.length() / 0.30)
		await physics_frame
		world._move_player(DT)
		world._animate_figure()
		var position: Vector3 = world._player.position
		var travel: float = Vector2(position.x-previous.x,position.z-previous.z).length()
		_walked_metres += travel
		_max_player_speed = maxf(_max_player_speed, travel / DT)
		previous = position
		if position.distance_to(last_progress) >= 0.04:
			last_progress = position
			stalled = 0
		else:
			stalled += 1
		if stalled > 100 or not position.is_finite() or position.y < -0.5:
			break
	world._touch_move = Vector2.ZERO
	for frame: int in range(12):
		await physics_frame
		world._move_player(DT)
	_check(reached, label + ": actual input-controlled body reaches " + str(target) + " (actual " + str(world._player.position) + ")")
	var supported: bool = world._player.is_on_floor() and is_finite(world._player_support_floor())
	if not supported:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(world._player.global_position,world._player.global_position+Vector3.DOWN*1.3,1,[world._player.get_rid()])
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
		print("AUTHORED_GROUND_DIAGNOSTIC ",label," target=",target," actual=",world._player.global_position," on_floor=",world._player.is_on_floor()," velocity=",world._player.velocity," support=",world._player_support_floor()," ray=",hit)
	_check(supported, label + ": actual floor supports the body")
	if world._figure._uses_youth_mocap():
		_check(is_equal_approx(world._figure.youth_ground_floor_y,world._player_support_floor()), label + ": original youth receives the measured floor")
	return reached


func _check_interior(world: World, item: Dictionary) -> void:
	var id: String = item["id"]
	var entry: Vector3 = Catalog.world_point(item, item["entry"])
	for index: int in range((item["rooms"] as Array).size()):
		var destination: Vector3 = Catalog.world_point(item, item["rooms"][index])
		await _place_player(world, entry)
		var route: PackedVector2Array = MissionRoute.local_path(Vector2(entry.x,entry.z),Vector2(destination.x,destination.z))
		if not _check(route.size() >= 2, "%s room %d has a route from its real doorway" % [id,index]):
			continue
		var complete: bool = true
		var size: Vector2 = item["footprint"]
		var site_at: Vector3 = item["at"]
		for point: Vector2 in route:
			var local: Vector2 = point-Vector2(site_at.x,site_at.z)
			var interior: bool = absf(local.x)<=size.x*0.5 and absf(local.y)<=size.y*0.5
			var entry_lane: bool = absf(local.x)<=0.5 and local.y>=size.y*0.5 and local.y<=5.6
			if not _check(interior or entry_lane,"%s room %d uses its front doorway and interior corridor" % [id,index]):
				complete = false
				break
		if not complete:
			continue
		for point: Vector2 in route:
			if not await _walk_to(world,Vector3(point.x,0.0,point.y),"%s room %d route" % [id,index]):
				complete = false
				break
		if complete:
			complete = await _walk_to(world,destination,"%s usable interior %d" % [id,index])
			_check_interior_overlap(world,"%s interior %d" % [id,index])
		print("AUTHORED_WORKPLACE_ROOM ",id," index=",index," reached=",complete)


func _check_interior_overlap(world: World, label: String) -> void:
	var shape: CollisionShape3D
	for child: Node in world._player.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is CapsuleShape3D:
			shape = child as CollisionShape3D
			break
	if not _check(shape!=null, label+": actual production capsule exists"):
		return
	var source: CapsuleShape3D = shape.shape as CapsuleShape3D
	var inner: CapsuleShape3D = CapsuleShape3D.new()
	inner.radius = source.radius-0.002
	inner.height = source.height-0.004
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = inner
	query.transform = shape.global_transform
	query.collision_mask = 1
	query.exclude = [world._player.get_rid()]
	_check(world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(), label+": capsule does not penetrate original geometry beyond 2-mm contact allowance")


func _check_wall(world: World, item: Dictionary) -> void:
	var start: Vector3 = Catalog.world_point(item,item["wall_from"])
	var target: Vector3 = Catalog.world_point(item,item["wall_to"])
	await _place_player(world,start)
	var before: Vector3 = world._player.position
	var motion: Vector3 = target-start
	var hit: KinematicCollision3D = world._player.move_and_collide(motion)
	_check(hit != null and world._player.position.distance_to(before) < motion.length()-0.20, "Real solid wall blocks the production capsule: " + String(item["id"]))


func _check_resident_routines(world: World, model: Model) -> void:
	var ledger_before: String = JSON.stringify(model.data.resources)
	for person: Dictionary in model.data.village.behavior.people.values():
		person["activity"] = "rest"
		person["reason"] = "tired"
	world.population.sync_behavior(model.data)
	for item: Dictionary in Catalog.SITES:
		var id: String = item["resident"]
		var actor: CharacterBody3D = world.population.actors[id]
		var identity: int = actor.get_instance_id()
		var person: Dictionary = model.data.village.behavior.people[id]
		var original: Vector3 = actor.position
		person["activity"] = "explore"
		person["reason"] = "curiosity"
		var crossed_bridge: bool = false
		for tick: int in range(1100):
			var previous: Vector3 = actor.position
			await physics_frame
			world.population.advance_to(world.population.seconds + 0.1)
			if not _check(actor.position.distance_to(previous) <= 0.25, "Resident advances by a swept bounded step: " + id):
				break
			if actor.position.x > -31.0 and actor.position.x < -25.0 and absf(actor.position.z-4.0)<0.3:
				crossed_bridge = crossed_bridge or actor.position.y>0.04
			if Vector2(actor.position.x+16.0,actor.position.z-4.0).length()<0.16:
				break
		print("AUTHORED_RESIDENT_ROUTE ",id," end=",actor.position," original=",original," crossed_bridge=",crossed_bridge," progress=",world.population.behavior_observations()[id])
		_check(crossed_bridge and actor.position.distance_to(original)>15.0 and actor.position.x>-17.0, "Existing resident exits the workplace and physically crosses the raised west bridge: " + id)
		person["activity"] = "work"
		person["reason"] = "daily_work"
		for tick: int in range(1100):
			await physics_frame
			world.population.advance_to(world.population.seconds + 0.1)
			if actor.position.distance_to(original)<0.14:
				break
		_check(actor.position.distance_to(original)<0.15 and actor.get_instance_id()==identity, "Same resident returns through the doorway to the real work position: " + id)
		person["activity"] = "rest"
		person["reason"] = "tired"
		var resting: Vector3 = actor.position
		for tick: int in range(5):
			await physics_frame
			world.population.advance_to(world.population.seconds + 0.1)
		_check(actor.position.distance_to(resting)<0.01, "Existing behavior authority can stop workplace attendance: " + id)
	_check(JSON.stringify(model.data.resources)==ledger_before, "Physical workplaces do not manufacture economic resources")
	Behavior.observe(model.data,world.npc_observations())
	_check(model._validate_state(model.data).is_empty(), "Real workplace observations satisfy the existing save schema")


func _check_save_rejoin(world: World, model: Model) -> void:
	# A prior-revision Nerva record remains valid and keeps its physical pose.
	var person: Dictionary = model.data.village.behavior.people["nerva"]
	person["position"] = [32.0,0.0,-11.0]
	person["observed"] = true
	person["route_distance"] = 0.0
	person["activity"] = "work"
	person["reason"] = "daily_work"
	var path: String = "user://authored_workplace_restore_%d.json" % Time.get_ticks_usec()
	var saved: Dictionary = model.save_game(path)
	var restored: Model = Model.new()
	var loaded: Dictionary = restored.load_game(path)
	for suffix: String in ["", ".bak", ".tmp", ".bak.tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	if not _check(bool(saved.get("ok",false)) and bool(loaded.get("ok",false)), "Existing WorldModel saves/loads the old workplace observation"):
		return
	world.setup(restored.data)
	world.set_physics_process(false)
	await physics_frame
	await physics_frame
	var actor: CharacterBody3D = world.population.actors["nerva"]
	var original: Vector3 = Vector3(32.0,0.0,-11.0)
	_check(actor.position.is_equal_approx(original), "Old save restores its exact observed position before any new route movement")
	var travelled: float = 0.0
	for tick: int in range(1400):
		var previous: Vector3 = actor.position
		await physics_frame
		world.population.advance_to(world.population.seconds+0.1)
		var step: float = actor.position.distance_to(previous)
		travelled += step
		_check(step<=0.25, "Old-save rejoin uses bounded physical movement")
		if actor.position.distance_to(Catalog.NERVA_WORK)<0.15:
			break
	_check(travelled>0.5 and actor.position.distance_to(Catalog.NERVA_WORK)<0.15, "Old saved position reconnects all the way to the real workplace through the existing village grid")
	Behavior.observe(restored.data,world.npc_observations())
	_check(restored._validate_state(restored.data).is_empty(), "Rejoined physical observations remain valid in the original WorldModel")


func _finish() -> void:
	_check(_max_player_speed<=World.WALK_SPEED+0.08, "Production traversal retains ordinary walking speed")
	print("AUTHORED_WORKPLACES_RESULT checks=",_checks," failures=",_failures.size()," walked_metres=",snappedf(_walked_metres,0.01)," max_speed=",snappedf(_max_player_speed,0.001))
	print("AUTHORED_WORKPLACES_PASS" if _failures.is_empty() else "AUTHORED_WORKPLACES_FAIL")
	quit(0 if _failures.is_empty() else 1)
