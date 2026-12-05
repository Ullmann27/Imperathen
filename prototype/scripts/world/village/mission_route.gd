extends RefCounted
## The static grid is baked by querying actual walls, doorways, fences and
## furniture in Godot. NPCs keep moving independently. No walk order is issued.
const Footpath = preload("res://scripts/world/regional_footpath.gd")
const West := preload("res://scripts/world/valdora_west_trail.gd")
const GRID_PATH := "res://assets/world/waystation/valdora_walk_grid.json"
const EAST_GATE := Vector2(46,-13)
static var _grid: AStarGrid2D
static var _bounds: Rect2
static var _detail_grids: Array[Dictionary] = []
var _from := Vector2.INF
var _to := Vector2.INF
var _route := PackedVector2Array()

static func _prepare() -> void:
	if _grid != null:
		return
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GRID_PATH))
	_grid = _grid_from_source(source)
	_bounds = Rect2(_grid.offset,Vector2(_grid.region.size) * _grid.cell_size)
	_detail_grids.clear()
	for detail: Dictionary in source.get("detail_regions",[]):
		var grid: AStarGrid2D = _grid_from_source(detail)
		var entry: Array = detail["entry"]
		_detail_grids.append({"id":String(detail["id"]),"grid":grid,
			"bounds":Rect2(grid.offset,Vector2(grid.region.size)*grid.cell_size),
			"entry":Vector2(float(entry[0]),float(entry[1]))})


## Fine workplace tiles share this existing route authority and file. Their
## bounded extent leaves the village-wide grid and its memory budget intact.
static func _grid_from_source(source: Dictionary) -> AStarGrid2D:
	var rows: Array = source["rows"]
	var cell: float = float(source["cell"])
	var origin: Vector2 = Vector2(float(source["origin"][0]),float(source["origin"][1]))
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(0,0,String(rows[0]).length(),rows.size())
	grid.cell_size = Vector2.ONE*cell
	grid.offset = origin
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for z: int in range(rows.size()):
		var line: String = rows[z]
		for x: int in range(line.length()):
			if line.unicode_at(x)==35:
				grid.set_point_solid(Vector2i(x,z))
	return grid

static func _nearby_cell(point: Vector2) -> Vector2i:
	return _nearby_cell_on(_grid,point)


static func _nearby_cell_on(grid: AStarGrid2D, point: Vector2) -> Vector2i:
	var centre: Vector2i = Vector2i(((point-grid.offset)/grid.cell_size).round())
	# Preserve the original 3-m search reach independently of tile resolution.
	var rings: int = ceili(3.0/grid.cell_size.x)
	for r: int in range(0,rings+1):
		var best: Vector2i = Vector2i(-1,-1)
		var best_distance: float = INF
		for dz: int in range(-r,r+1):
			for dx: int in range(-r,r+1):
				if maxi(absi(dx),absi(dz))!=r:
					continue
				var cell: Vector2i = centre+Vector2i(dx,dz)
				if not grid.region.has_point(cell) or grid.is_point_solid(cell):
					continue
				var distance: float = point.distance_squared_to(grid.get_point_position(cell))
				if distance<best_distance:
					best_distance = distance
					best = cell
		if best.x>=0:
			return best
	return Vector2i(-1,-1)


static func _detail_for(point: Vector2) -> Dictionary:
	for detail: Dictionary in _detail_grids:
		var bounds: Rect2 = detail["bounds"]
		if bounds.has_point(point):
			return detail
	return {}


static func _path_on(grid: AStarGrid2D, start: Vector2, goal: Vector2) -> PackedVector2Array:
	var a: Vector2i = _nearby_cell_on(grid,start)
	var b: Vector2i = _nearby_cell_on(grid,goal)
	if a.x<0 or b.x<0:
		return PackedVector2Array()
	var path: PackedVector2Array = grid.get_point_path(a,b)
	if path.size()<3:
		return path
	var bends: PackedVector2Array = PackedVector2Array([path[0]])
	for i: int in range(1,path.size()-1):
		if (path[i]-path[i-1])!=(path[i+1]-path[i]):
			bends.append(path[i])
	bends.append(path[-1])
	return bends


static func _joined(first: PackedVector2Array, second: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = first.duplicate()
	for point: Vector2 in second:
		if result.is_empty() or result[-1].distance_squared_to(point)>0.000001:
			result.append(point)
	return result


static func local_path(start: Vector2, goal: Vector2) -> PackedVector2Array:
	_prepare()
	var first: Dictionary = _detail_for(start)
	var last: Dictionary = _detail_for(goal)
	if not first.is_empty() and not last.is_empty() and first["id"]==last["id"]:
		return _path_on(first["grid"] as AStarGrid2D,start,goal)
	var departure: Vector2 = first["entry"] if not first.is_empty() else start
	var arrival: Vector2 = last["entry"] if not last.is_empty() else goal
	var middle: PackedVector2Array = _path_on(_grid,departure,arrival)
	if middle.is_empty():
		return PackedVector2Array()
	var result: PackedVector2Array = PackedVector2Array()
	if not first.is_empty():
		result = _path_on(first["grid"] as AStarGrid2D,start,departure)
		if result.is_empty():
			return result
	result = _joined(result,middle)
	if not last.is_empty():
		var ending: PackedVector2Array = _path_on(last["grid"] as AStarGrid2D,arrival,goal)
		if ending.is_empty():
			return ending
		result = _joined(result,ending)
	return result

static func _west_path(start: Vector2, goal: Vector2) -> PackedVector2Array:
	var trail := Curve2D.new()
	for point in West.route_points():
		trail.add_point(point)
	var a := trail.get_closest_offset(start)
	var b := trail.get_closest_offset(goal)
	var path := PackedVector2Array([start,trail.sample_baked(a)])
	var distances := PackedFloat32Array([0.0])
	for i in range(1,trail.point_count):
		distances.append(distances[-1]+trail.get_point_position(i-1).distance_to(trail.get_point_position(i)))
	for n in trail.point_count:
		var i := n if a <= b else trail.point_count-1-n
		if distances[i] > minf(a,b) and distances[i] < maxf(a,b):
			path.append(trail.get_point_position(i))
	return _joined(path,PackedVector2Array([trail.sample_baked(b),goal]))


static func _gate_for(point: Vector2) -> Vector2:
	return West.ENTRY if point.x < _bounds.position.x else EAST_GATE


static func _outside_path(start: Vector2, goal: Vector2, gate: Vector2) -> PackedVector2Array:
	return _west_path(start,goal) if gate == West.ENTRY else Footpath.route_between(start,goal)


func route(start: Vector2, goal: Vector2) -> PackedVector2Array:
	if _from.distance_squared_to(start) < 1.44 and _to.distance_squared_to(goal) < 0.36:
		return _route
	_from = start
	_to = goal
	_prepare()
	var inside_start := _bounds.has_point(start)
	var inside_goal := _bounds.has_point(goal)
	var from_gate := _gate_for(start)
	var to_gate := _gate_for(goal)
	if inside_start and inside_goal:
		_route = local_path(start,goal)
	elif inside_start:
		_route = local_path(start,to_gate)
		if not _route.is_empty():
			_route = _joined(_route,_outside_path(to_gate,goal,to_gate))
	elif inside_goal:
		var arrival := local_path(from_gate,goal)
		_route = _joined(_outside_path(start,from_gate,from_gate),arrival) if not arrival.is_empty() else arrival
	elif from_gate == to_gate:
		_route = _outside_path(start,goal,from_gate)
	else:
		var crossing := local_path(from_gate,to_gate)
		_route = crossing
		if not crossing.is_empty():
			_route = _joined(_joined(_outside_path(start,from_gate,from_gate),crossing),_outside_path(to_gate,goal,to_gate))
	return _route
