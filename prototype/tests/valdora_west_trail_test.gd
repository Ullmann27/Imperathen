extends SceneTree
## Verify this area on the same streaming meshes, near colliders and terrain
## surface used by the game. Geometry only; no campaign or cast bypass.
const Plan := preload("res://scripts/world/world_stream_plan.gd")
const EDGE := Vector2(-322,6)
const GLADE := Vector2(-405,45)
const OUTLOOK := Vector2(-574,-24)
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func _run() -> void:
	_check(Plan.terrain_height(OUTLOOK) > 16.0 and Plan.terrain_height(OUTLOOK) - Plan.terrain_height(GLADE) > 30.0,"a real west ridge rises above the glade and the old basin")
	_check(Plan.terrain_height(Vector2(-28,4)) == 0.0 and is_equal_approx(Plan.terrain_height(Plan.SPRING),Plan.WATER_LEVEL-.72),"village bridge and Weidenhof spring terrain unchanged")
	if "--height-only" in OS.get_cmdline_user_args():
		_finish()
		return
	var trail: Script = load("res://scripts/world/valdora_west_trail.gd") as Script
	var Terrain := load("res://scripts/world/regional_terrain.gd") as Script
	if trail == null or Terrain == null:
		_check(false,"west route and actual streamed terrain are available")
		_finish()
		return
	var scenery: Node3D = Terrain.new()
	root.add_child(scenery)
	var points: PackedVector2Array = trail.route_points()
	var places: Array = trail.landscape_places()
	_check(points[0] == Vector2(-23.2,4.0) and points[-1] == OUTLOOK, "map route connects the original west bridge and real lookout")
	_check(places.map(func(place: Dictionary) -> String: return place.id) == ["west_wood_edge","west_wood_glade","west_ridge_outlook"],"only the three built landscape landmarks enter the map")
	_check(points.has(EDGE) and points.has(GLADE) and points.has(OUTLOOK),"physical track shares the exact three map anchors")
	var max_slope := 0.0
	var walked := 0.0
	var terrain_error := 0.0
	var path_errors := 0
	await physics_frame
	for idx: int in range(1,points.size()):
		var a := points[idx-1]
		var b := points[idx]
		if a.x > -91.0:
			continue # the game's authored village plane and named bridge stay as before
		var spacing := a.distance_to(b)
		if spacing < .01:
			continue
		var direction := a.direction_to(b).orthogonal()
		for offset: float in [-.45,0.0,.45]:
			var shift := direction*offset
			var previous := INF
			var step_count := ceili(spacing / .80)
			for j: int in range(step_count+1):
				var p := a.lerp(b, float(j)/step_count) + shift
				var expected: float = Terrain.surface_height(p)
				var along := a.direction_to(b) * 1.45
				scenery.call("follow",Vector3(p.x,expected,p.y),"low",Vector3(along.x,0,along.y))
				await physics_frame
				var ray := _ray(scenery, Vector3(p.x,expected+2.6,p.y), Vector3(p.x,expected-2.,p.y))
				if ray.is_empty() or ray.collider.name != "GroundCollision":
					path_errors += 1
					continue
				var hit: Vector3 = ray.position
				terrain_error = maxf(terrain_error,absf(hit.y-expected))
				if is_finite(previous):
					max_slope = maxf(max_slope,rad_to_deg(atan2(absf(hit.y-previous),spacing/step_count)))
				previous = hit.y
		walked += spacing
	_check(path_errors == 0 and walked > 455 and terrain_error < .015, "all three lanes have real terrain collision across %.1f m (error %.5f m; obstruction/gap %d)" % [walked,terrain_error,path_errors])
	_check(max_slope < 31.0,"west slope stays below 31 degrees (%.2f measured)" % max_slope)
	for frame: int in 24:
		scenery.call("follow",Vector3(OUTLOOK.x,0,OUTLOOK.y),"low")
		await physics_frame
	var terrain_report: Dictionary = scenery.call("report")
	_check(terrain_report.loaded_sectors <= terrain_report.active_limit and terrain_report.collision_sectors <= terrain_report.collision_limit,"streaming stays under the normal low-profile mesh/physics budgets")
	var trail_meshes := scenery.find_children("WestWoodTrack","MeshInstance3D",true,false)
	var visible_faces := 0
	var down_faces := 0
	for strip: MeshInstance3D in trail_meshes:
		var faces := strip.mesh.get_faces()
		for i: int in range(0,faces.size(),3):
			visible_faces += 1
			if (faces[i+2]-faces[i]).cross(faces[i+1]-faces[i]).y <= 0.0:
				down_faces += 1
	_check(trail_meshes.size() >= 3 and visible_faces > 1300 and down_faces == 0,"track strips have only top-facing triangles, with actual depth-tested material")
	var forest: Array[Node] = scenery.find_children("WestWoods", "Node3D",true,false)
	var near_count := 0
	var population := 0
	var footprint := 0
	for cell: Node in forest:
		footprint += int(cell.get_meta("west_visible_triangles",0))
		population += int(cell.get_meta("west_stem_count",0))
		var stems := cell.get_node_or_null("ForestTrunks") as StaticBody3D
		if stems != null:
			near_count += 1
			var test_shape := stems.get_child(0) as CollisionShape3D
			var start := test_shape.global_position + Vector3(1.2,0,0)
			var hit := _ray(scenery,start,test_shape.global_position-Vector3(.1,0,0))
			_check(not hit.is_empty() and hit.collider == stems,"near visible stem has a real trunk collider")
	_check(forest.size() >= 3 and population >= 125 and footprint > 10000 and footprint < 290000,"west forest has bounded real geometry (sectors %d, stems %d, triangles %d)" % [forest.size(),population,footprint])
	_check(near_count >= 1 and near_count <= terrain_report.collision_limit,"only near terrain sectors receive trunk colliders")
	var origin := Vector3(OUTLOOK.x,Terrain.surface_height(OUTLOOK)+1.55,OUTLOOK.y)
	var village := Vector3(-13,2.4,11)
	_check(_ray(scenery,origin,village).is_empty(),"eye-height lookout has a real terrain sight line back to Valdora")
	var capsule := await _walk_grade(scenery,Terrain)
	_check(float(capsule.traveled) > 31.0 and float(capsule.rise) > 9.0 and float(capsule.grounded_share) > .98,"production-sized capsule walks continuously uphill without a jump or re-placement")
	var snapshot := _stand(scenery)
	for frame: int in 24:
		scenery.call("follow",Vector3(3100,0,-2800),"low")
		await physics_frame
	_check(_stand(scenery).is_empty(),"travel unloads visual and physical forest sectors")
	for frame: int in 24:
		scenery.call("follow",Vector3(OUTLOOK.x,0,OUTLOOK.y),"low")
		await physics_frame
	_check(_stand(scenery) == snapshot,"returning rebuilds the exact original forest layout, not a random refill")
	print("WEST_TRAIL_METRICS ",JSON.stringify({"tested_length_m":walked,"max_track_slope_deg":max_slope,"floor_error_m":terrain_error,"forest_sectors":forest.size(),"stems":population,"streamed_tree_triangles":footprint,"collider_sectors":near_count,"lookout_height":origin.y-1.55,"capsule":capsule}))
	scenery.queue_free()
	await process_frame
	_finish()

func _stand(terrain: Node3D) -> Dictionary:
	var placements := {}
	for grove: Node in terrain.find_children("WestWoods","Node3D",true,false):
		placements[grove.get_parent().name] = grove.get_meta("west_stem_transforms").duplicate()
	return placements

func _walk_grade(terrain: Node3D, ground: Script) -> Dictionary:
	var start := Vector2(-501,39)
	var destination := Vector2(-532,33)
	var first_y: float = ground.surface_height(start)
	var walker := CharacterBody3D.new()
	walker.collision_layer = 0
	walker.collision_mask = 1
	walker.floor_snap_length = .25
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .28
	capsule.height = 1.8
	shape.shape = capsule
	walker.add_child(shape)
	terrain.add_child(walker)
	walker.position = Vector3(start.x,first_y+.91,start.y)
	var on_floor := 0
	var ticks := 0
	for step: int in 1800:
		var here := Vector2(walker.position.x,walker.position.z)
		if here.distance_to(destination) <= .045:
			break
		var heading := here.direction_to(destination) * 1.45
		walker.velocity.x = heading.x
		walker.velocity.z = heading.y
		walker.velocity.y = maxf(walker.velocity.y-9.8/60.0,-20.0)
		terrain.call("follow",walker.position,"low",walker.velocity)
		await physics_frame
		walker.move_and_slide()
		ticks += 1
		on_floor += int(walker.is_on_floor())
	var result := {"traveled":Vector2(walker.position.x,walker.position.z).distance_to(start),"rise":walker.position.y-.91-first_y,"grounded_share":float(on_floor)/maxi(1,ticks),"ticks":ticks}
	walker.free()
	for frame: int in 24:
		terrain.call("follow",Vector3(OUTLOOK.x,0,OUTLOOK.y),"low")
		await physics_frame
	return result

func _ray(stage: Node3D, origin: Vector3, destination: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin,destination,1)
	query.hit_back_faces = false
	return stage.get_world_3d().direct_space_state.intersect_ray(query)

func _finish() -> void:
	print("VALDORA_WEST_TRAIL ",checks," checks / ",failures," failures")
	quit(0 if failures == 0 else 1)
