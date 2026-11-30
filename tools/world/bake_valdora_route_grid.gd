extends SceneTree
## Bake the actual village's static obstructions on the walker's layer.
## Run Godot with --path prototype --script ../tools/world/bake_valdora_route_grid.gd.
const World = preload("res://scripts/world/game_world.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const Workplaces = preload("res://scripts/world/village/authored_workplace_catalog.gd")
const DETAIL_MARGIN: float = 1.5
const OUTPUT := "res://assets/world/waystation/valdora_walk_grid.json"

func _initialize() -> void:
	bake.call_deferred()

func bake() -> void:
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_physics_process(false)
	var workplaces: Node3D = world.regional.get_node_or_null("AuthoredWorkplaces") as Node3D
	if workplaces == null or not bool(workplaces.build_succeeded) or workplaces.sites.size() != Workplaces.SITES.size():
		printerr("Cannot bake route grid without both original workplace collisions")
		world.free()
		quit(1)
		return
	await physics_frame
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.26
	capsule.radius = 0.28
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	# Civilian feet and furniture have separate bodies. Ignore temporary actors
	# and attached gear, include the walls, props, fences and all thresholds.
	var excluded: Array[RID] = []
	for body: CharacterBody3D in world.find_children("*","CharacterBody3D",true,false):
		excluded.append(body.get_rid())
	query.exclude = excluded
	var rows := []
	var blocked := 0
	for z in 197:
		var row := ""
		for x in 237:
			var at := Vector2(-59+x*0.5,-57+z*0.5)
			query.transform = Transform3D(Basis.IDENTITY,Vector3(at.x,1.10,at.y))
			var obstructed := not space.intersect_shape(query,1).is_empty()
			row += "#" if obstructed else "."
			blocked += int(obstructed)
		rows.append(row)
	blocked += _close_isolated_cells(rows)
	var details: Array[Dictionary] = _bake_workplace_details(space,excluded)
	if blocked < 100 or blocked > 30000 or details.size()!=Workplaces.SITES.size() or not _workplace_connections(rows):
		printerr("No valid walk grid")
		world.free()
		quit(1)
		return
	var file: FileAccess = FileAccess.open(OUTPUT,FileAccess.WRITE)
	if file == null:
		printerr("Cannot write the validated walk grid")
		world.free()
		quit(1)
		return
	file.store_string(JSON.stringify({"origin":[-59,-57],"cell":0.5,"rows":rows,
		"workplace_manifest_sha256":FileAccess.get_sha256(Workplaces.MANIFEST),"detail_regions":details},"\t")+"\n")
	file.close()
	print("VALDORA_ROUTE_GRID samples=",237*197," blocked=",blocked)
	world.queue_free()
	await process_frame
	quit()

## Empty samples inside closed furniture are solid for route guidance. Retain
## the outdoor component and the interiors actually connected by a doorway.
func _close_isolated_cells(rows: Array, seed: Vector2i = Vector2i(118,120)) -> int:
	var width := str(rows[0]).length()
	var height := rows.size()
	var reached := PackedByteArray()
	reached.resize(width * height)
	var stack: Array[Vector2i] = [seed] # Default 0,3: central village street
	while not stack.is_empty():
		var point: Vector2i = stack.pop_back()
		if point.x < 0 or point.y < 0 or point.x >= width or point.y >= height:
			continue
		var index := point.y * width + point.x
		if reached[index] or str(rows[point.y]).unicode_at(point.x) != 46:
			continue
		reached[index] = 1
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			stack.append(point + step)
	var blocked := 0
	for z in height:
		var masked := ""
		for x in width:
			var walkable := bool(reached[z * width + x])
			blocked += int(not walkable and str(rows[z]).unicode_at(x) == 46)
			masked += "." if walkable else "#"
		rows[z] = masked
	return blocked


## Keep the existing world-wide grid at 0.5 m. Exact original furniture needs
## finer sampling only inside the two small workplace plots; bake bounded tiles
## with the full resident radius, never shrink bodies or remove geometry.
func _bake_workplace_details(space: PhysicsDirectSpaceState3D, excluded: Array[RID]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.height = 1.80
	capsule.radius = 0.29
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = excluded
	var samples: int = 0
	var started: int = Time.get_ticks_usec()
	for item: Dictionary in Workplaces.SITES:
		var spacing: float = float(item["navigation_cell"])
		var at: Vector3 = item["at"]
		var size: Vector2 = item["footprint"]
		var low: Vector2 = Vector2(at.x,at.z)-size*0.5-Vector2.ONE*DETAIL_MARGIN
		var high: Vector2 = Vector2(at.x,at.z)+size*0.5+Vector2.ONE*DETAIL_MARGIN
		low = (low/spacing).floor()*spacing
		var dimensions: Vector2i = Vector2i(((high-low)/spacing).ceil())+Vector2i.ONE
		var rows: Array[String] = []
		for z: int in range(dimensions.y):
			var row: String = ""
			for x: int in range(dimensions.x):
				var point: Vector2 = low+Vector2(x,z)*spacing
				# Query the real support, including the original 15-cm threshold.
				# A fixed-height capsule would incorrectly seal that open doorway.
				var floor_y: float = _detail_support(space,point,excluded)
				var blocked: bool = not is_finite(floor_y)
				if not blocked:
					query.transform = Transform3D(Basis.IDENTITY,Vector3(point.x,floor_y+0.91,point.y))
					blocked = not space.intersect_shape(query,1).is_empty()
				row += "#" if blocked else "."
			rows.append(row)
		var entry: Vector3 = Workplaces.world_point(item,item["entry"])
		var seed: Vector2i = Vector2i(((Vector2(entry.x,entry.z)-low)/spacing).round())
		_close_isolated_cells(rows,seed)
		var points: Array[Vector3] = [item["entry"],item["work"]]
		for room: Vector3 in item["rooms"]:
			points.append(room)
		var valid: bool = true
		for local: Vector3 in points:
			var point: Vector3 = Workplaces.world_point(item,local)
			if not _sample_on(rows,low,spacing,Vector2(point.x,point.z),spacing):
				printerr("Disconnected precise workplace interior: ",item["id"]," ",local)
				valid = false
		if valid:
			result.append({"id":String(item["id"]),"origin":[low.x,low.y],"cell":spacing,
				"entry":[entry.x,entry.z],"rows":rows,"capsule_radius":capsule.radius,"capsule_height":capsule.height})
		print("WORKPLACE_DETAIL_GRID ",item["id"]," cells=",dimensions.x*dimensions.y," size=",dimensions," passed=",valid)
		samples += dimensions.x*dimensions.y
	print("WORKPLACE_DETAIL_GRID_TOTAL samples=",samples," seconds=",float(Time.get_ticks_usec()-started)/1000000.0)
	return result


## Coarse geometry retains the previous village threshold and connected
## component. All entrances also have to join that actual outdoor component.
func _workplace_connections(rows: Array) -> bool:
	var valid: bool = true
	for item: Dictionary in Workplaces.SITES:
		var at: Vector3 = Workplaces.world_point(item,item["entry"])
		if not _sample_on(rows,Vector2(-59.0,-57.0),0.5,Vector2(at.x,at.z),0.55):
			printerr("Disconnected workplace entrance in village grid: ",item["id"])
			valid = false
	for point: Vector2 in [Vector2(-36.0,-20.6),Vector2(-36.0,-0.6),Vector2(-36.0,4.0),Vector2(-28.0,4.0),Vector2(-20.0,4.0)]:
		if not _sample_on(rows,Vector2(-59.0,-57.0),0.5,point,0.55):
			printerr("Disconnected authored resident access: ",point)
			valid = false
	return valid


func _sample_on(rows: Array, origin: Vector2, spacing: float, point: Vector2, maximum: float) -> bool:
	var centre: Vector2i = Vector2i(((point-origin)/spacing).round())
	for dz: int in range(-1,2):
		for dx: int in range(-1,2):
			var cell: Vector2i = centre+Vector2i(dx,dz)
			if cell.y<0 or cell.y>=rows.size() or cell.x<0 or cell.x>=String(rows[0]).length():
				continue
			var sample: Vector2 = origin+Vector2(cell)*spacing
			if sample.distance_to(point)<=maximum and String(rows[cell.y]).unicode_at(cell.x)==46:
				return true
	return false


func _detail_support(space: PhysicsDirectSpaceState3D, point: Vector2, excluded: Array[RID]) -> float:
	var highest: float = -INF
	# Small paving joints must not falsely sink the whole planning capsule.
	# All samples are actual upward-facing collision triangles below 30 cm;
	# furniture tops and roofs never become walking support for this tile.
	for offset: Vector2 in [Vector2.ZERO,Vector2(0.14,0.0),Vector2(-0.14,0.0),Vector2(0.0,0.14),Vector2(0.0,-0.14),Vector2(0.28,0.0),Vector2(-0.28,0.0),Vector2(0.0,0.28),Vector2(0.0,-0.28),Vector2(0.20,0.20),Vector2(-0.20,0.20),Vector2(0.20,-0.20),Vector2(-0.20,-0.20)]:
		var at: Vector2 = point+offset
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(at.x,0.30,at.y),Vector3(at.x,-0.30,at.y),1,excluded)
		var hit: Dictionary = space.intersect_ray(ray)
		if not hit.is_empty() and (hit["normal"] as Vector3).dot(Vector3.UP)>=0.75:
			highest = maxf(highest,(hit["position"] as Vector3).y)
	return highest
