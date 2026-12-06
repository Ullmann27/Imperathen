extends Node3D
## Bounded terrain residency. The village, quarry and Weidenhof share the same ground.
## All sectors share edge spacing: changing detail rings cannot open terrain cracks.

const Plan = preload("res://scripts/world/world_stream_plan.gd")
const Footpath = preload("res://scripts/world/regional_footpath.gd")
const Waystation = preload("res://scripts/world/regional_waystation.gd")
const Quarry = preload("res://scripts/world/regional_quarry.gd")
const WestWoods := preload("res://scripts/world/valdora_west_woods.gd")
const Waters := preload("res://scripts/world/land/regional_waters.gd")
const Woods := preload("res://scripts/world/land/regional_woods.gd")
const Earth := preload("res://scripts/world/land/rhine_earthworks.gd")
var earthworks := {}
var _changed_ground := {}
const GRID := 12
const MESH_BUILD_BUDGET := 2
const COLLIDER_BUILD_BUDGET := 2
const UNLOAD_BUDGET := 8
## A walking capsule can overlap an edge before its center changes sector.
## Keep the adjacent ground ready within one meter, including low quality.
const SUPPORT_MARGIN_M := 1.0
const PREFETCH_SECONDS := 1.5
const MAX_PREFETCH_DISTANCE_M := 12.0
const PREFETCH_MIN_SPEED_M_S := 0.25
const MAX_RESIDENT_SECTORS := 145
const LandSurface = preload("res://scripts/world/land/land_surface.gd")
const AuthoredGround = preload("res://scripts/world/village/brook.gd")
const OPEN_GROUND := Color(0, 0, 0, 1)
## Authored sRGB ground albedo; the material declares vertex_color_is_srgb, which
## is a no-op in the Compatibility renderer and converts in Forward+/Mobile.
## These are the former #67704b/#9b9868/#8c8877 values taken through one
## sRGB-to-linear step: the albedo the north backdrop has always rendered with.
## The former values rendered about 1.8x lighter than the adjoining village
## verge (measured at the east edge of the village ground).
const EARTH_DRY := Color("232912")
const EARTH_FRESH := Color("545023")
const EARTH_STONE := Color("433f2f")
var waystation := Waystation.new()
var sectors: Dictionary = {}
var demand: Dictionary = {}
var _last_cell := ""
var _last_quality := ""
var _last_support_key := ""
var _pending: Array = []
var _retiring: Array[String] = []
var _support_ids: Array[String] = []
var _prefetch_ids: Array[String] = []
var _demand_ids: Dictionary = {}
var _collision_targets: Dictionary = {}
var _collision_order: Array[String] = []
var ground_material: ShaderMaterial
var loaded_triangles := 0
var _last_mesh_builds := 0
var _last_collider_builds := 0
var _last_unloads := 0


func _ready() -> void:
	waystation.name = "Weidenhof"
	add_child(waystation)
	waystation.setup(surface_height)
	ground_material = LandSurface.make_terrain()


func follow(position: Vector3, quality: String, velocity: Vector3 = Vector3.ZERO) -> void:
	var cell: Vector2i = Plan.sector_for_position(position)
	if not Plan.sector_valid(cell):
		return
	_last_mesh_builds = 0
	_last_collider_builds = 0
	_last_unloads = 0
	var profile := quality if Plan.PROFILES.has(quality) else "balanced"
	var key := Plan.sector_id(cell)
	var next_support := _support_sectors(position, cell)
	var demand_changed := key != _last_cell or profile != _last_quality
	if demand_changed:
		_last_cell = key
		_last_quality = profile
		demand = Plan.plan(position, profile)
		_demand_ids.clear()
		_pending.clear()
		_retiring.clear()
		for entry: Dictionary in demand.get("sectors", []):
			_demand_ids[entry.id] = true
			if not sectors.has(entry.id) or _changed_ground.has(entry.id):
				_pending.append(entry)
		for id: String in sectors.keys():
			if not _demand_ids.has(id):
				_retiring.append(id)
		_retiring.sort_custom(func(a: String, b: String) -> bool:
			var distance_a: float = sectors[a].position.distance_squared_to(position)
			var distance_b: float = sectors[b].position.distance_squared_to(position)
			return distance_a > distance_b if distance_a != distance_b else a < b)
	var next_prefetch := _predictive_support(position, velocity, next_support)
	var support_key := ",".join(next_support) + "|" + ",".join(next_prefetch)
	if demand_changed or support_key != _last_support_key:
		_last_support_key = support_key
		_support_ids = next_support
		_prefetch_ids = next_prefetch
		_refresh_collision_targets()
		_prioritize_support_meshes()
	# Retire old geometry incrementally. During a profile reduction the report
	# exposes the remaining old sectors instead of claiming the new cap is met.
	for _index in mini(UNLOAD_BUDGET, _retiring.size()):
		var id: String = _retiring.pop_front()
		var node: Node3D = sectors[id]
		remove_child(node)
		node.free()
		sectors.erase(id)
		_changed_ground.erase(id)
		_last_unloads += 1
	while _last_mesh_builds < MESH_BUILD_BUDGET and not _pending.is_empty():
		var entry: Dictionary = _pending.front()
		# Immediate ground support has priority over the cosmetic residency cap.
		# Each call retires more meshes than it can create, so even teleports and
		# profile reductions remain under the largest existing profile's cap.
		if not sectors.has(entry.id) and sectors.size() >= int(demand.active_limit) and not _support_ids.has(str(entry.id)):
			break
		_pending.pop_front()
		var sector := _make_sector(entry)
		if sectors.has(entry.id):
			sectors[entry.id].free()
			_changed_ground.erase(entry.id)
		add_child(sector)
		sectors[entry.id] = sector
		_last_mesh_builds += 1
	# Mesh creation and expensive trimesh construction have separate budgets.
	# Promotion of a resident mesh is no longer an unbounded special case.
	for id: String in _collision_order:
		if _last_collider_builds >= COLLIDER_BUILD_BUDGET:
			break
		if sectors.has(id) and not sectors[id].has_node("GroundCollision"):
			_set_collision(sectors[id], true)
			_last_collider_builds += 1
	loaded_triangles = 0
	for node: Node3D in sectors.values():
		loaded_triangles += int(node.get_meta("triangles"))


func _support_sectors(position: Vector3, cell: Vector2i) -> Array[String]:
	var result: Array[String] = [Plan.sector_id(cell)]
	for x_offset: float in [-SUPPORT_MARGIN_M, SUPPORT_MARGIN_M]:
		for z_offset: float in [-SUPPORT_MARGIN_M, SUPPORT_MARGIN_M]:
			var neighbor: Vector2i = Plan.sector_for_position(position + Vector3(x_offset, 0, z_offset))
			var id: String = Plan.sector_id(neighbor)
			if not id.is_empty() and not result.has(id):
				result.append(id)
	return result


## Conservative swept horizontal footprint of the next short travel interval.
## The maximum sweep is much smaller than one cell; at most four cells can
## intersect it. Only already planned cells may be promoted, never synthesized.
func _predictive_support(position: Vector3, velocity: Vector3, immediate: Array[String]) -> Array[String]:
	var result: Array[String] = []
	if not velocity.is_finite():
		return result
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()
	if not is_finite(speed) or speed < PREFETCH_MIN_SPEED_M_S:
		return result
	var travel := horizontal.normalized() * minf(MAX_PREFETCH_DISTANCE_M, speed * PREFETCH_SECONDS)
	var ahead := position + travel
	if not ahead.is_finite():
		return result
	var lo: Vector2i = Plan.sector_for_position(Vector3(minf(position.x, ahead.x) - SUPPORT_MARGIN_M, position.y, minf(position.z, ahead.z) - SUPPORT_MARGIN_M))
	var hi: Vector2i = Plan.sector_for_position(Vector3(maxf(position.x, ahead.x) + SUPPORT_MARGIN_M, position.y, maxf(position.z, ahead.z) + SUPPORT_MARGIN_M))
	if not Plan.sector_valid(lo) or not Plan.sector_valid(hi):
		return result
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var id: String = Plan.sector_id(Vector2i(x, z))
			if _demand_ids.has(id) and not immediate.has(id):
				result.append(id)
	return result


func _refresh_collision_targets() -> void:
	_collision_targets.clear()
	_collision_order.clear()
	for id: String in _support_ids + _prefetch_ids:
		_collision_targets[id] = true
		_collision_order.append(id)
	for entry: Dictionary in demand.get("sectors", []):
		if bool(entry.collision) and not _collision_targets.has(entry.id):
			_collision_targets[entry.id] = true
			_collision_order.append(str(entry.id))
	# Collision removal is cheap and immediate; obsolete physics never remains
	# active solely because an old visual sector is awaiting retirement.
	for id: String in sectors:
		if not _collision_targets.has(id):
			_set_collision(sectors[id], false)


func _prioritize_support_meshes() -> void:
	var by_id: Dictionary = {}
	for entry: Dictionary in _pending:
		by_id[entry.id] = entry
	var ordered: Array = []
	for id: String in _support_ids + _prefetch_ids:
		if by_id.has(id):
			ordered.append(by_id[id])
			by_id.erase(id)
	# Restore the canonical demand order after a turn; an obsolete prediction
	# must not keep priority. Never add anything outside the original queue.
	for entry: Dictionary in demand.get("sectors", []):
		if by_id.has(entry.id):
			ordered.append(by_id[entry.id])
	_pending = ordered


func _make_sector(entry: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = "Terrain_" + str(entry.id).replace(":", "_")
	var origin: Array = entry.origin
	node.position = Vector3(float(origin[0]), 0, float(origin[2]))
	# Heights on the sector grid plus one cell of margin: every vertex takes
	# its normal from the height field itself, so shading continues across
	# sector borders (per-sector smoothing would leave a lighting seam).
	var step := Plan.SECTOR_SIZE_M / float(GRID)
	var side := GRID + 3
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	for z in side:
		for x in side:
			heights[z * side + x] = Plan.terrain_height(Vector2(node.position.x + (x - 1) * step, node.position.z + (z - 1) * step))
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var cuts: Array = earthworks.get(entry.id,[])
	var detailed := SurfaceTool.new()
	detailed.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut_tiles := 0
	var origin_xz := Vector2(node.position.x,node.position.z)
	var west_wood := WestWoods.WOOD.intersects(Rect2(Vector2(node.position.x,node.position.z),Vector2.ONE*Plan.SECTOR_SIZE_M))
	for z in GRID:
		for x in GRID:
			if AuthoredGround.replaces_terrain(Vector2(node.position.x + (x + .5) * step, node.position.z + (z + .5) * step)):
				continue
			if not cuts.is_empty():
				var tile := Rect2(origin_xz+Vector2(x,z)*step,Vector2.ONE*step)
				var local := cuts.filter(func(c: Dictionary): return tile.intersects(c.bounds,true))
				if not local.is_empty():
					var i := (z+1)*side+x+1
					Earth.append_tile(detailed,cut_tiles,tile.position,origin_xz,step,Vector4(heights[i],heights[i+1],heights[i+side],heights[i+side+1]),local)
					cut_tiles += 1
					continue
			for corner: Vector2i in [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1), Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]:
				var index := (corner.y + 1) * side + corner.x + 1
				vertices.append(Vector3(corner.x * step, heights[index] - 0.06, corner.y * step))
				normals.append(Vector3(heights[index - 1] - heights[index + 1], 2.0 * step, heights[index - side] - heights[index + side]).normalized())
				var metres := Vector2(node.position.x + corner.x * step, node.position.z + corner.y * step)
				colors.append(WestWoods.ground_tint(metres) if west_wood else OPEN_GROUND)
				uvs.append(metres * 0.04)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	node.set_meta("triangles", vertices.size()/3 + cut_tiles*2*Earth.DIVISIONS*Earth.DIVISIONS)
	var ground_mesh := ArrayMesh.new()
	if not vertices.is_empty(): ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if cut_tiles: detailed.commit(ground_mesh)
	var mesh := MeshInstance3D.new()
	mesh.name = "Ground"
	mesh.mesh = ground_mesh
	mesh.material_override = ground_material
	node.add_child(mesh)
	Footpath.add_entrance(node, Plan.SECTOR_SIZE_M)
	Footpath.add_tracks(node,Plan.SECTOR_SIZE_M,surface_height,Plan.Highroads.segments(Plan.POIS))
	Quarry.add_site(node, Plan.SECTOR_SIZE_M, surface_height)
	WestWoods.add_cell(node, Plan.SECTOR_SIZE_M, surface_height)
	Waters.add_cell(node, Plan.SECTOR_SIZE_M, GRID, heights)
	Woods.add_cell(node, Plan.SECTOR_SIZE_M, surface_height)
	return node

func set_earthworks(next: Dictionary) -> void:
	if earthworks == next: return
	for id: String in sectors.keys():
		if earthworks.get(id,[]) != next.get(id,[]):
			_changed_ground[id] = true
			_last_cell = ""
	earthworks = next

static func cut_surface(p: Vector2,cuts_by_sector: Dictionary) -> float:
	var h := surface_height(p)
	if cuts_by_sector.is_empty(): return h
	var sector := Plan.sector_for_position(Vector3(p.x,0,p.y))
	var cuts: Array = cuts_by_sector.get(Plan.sector_id(sector),[])
	if cuts.is_empty(): return h
	var origin := Plan.sector_origin(sector)
	var step := Plan.SECTOR_SIZE_M/(GRID*Earth.DIVISIONS)
	var grid := (p-Vector2(origin.x,origin.z))/step
	var a := Vector2(origin.x,origin.z)+grid.floor()*step
	return h-Earth.triangle(Earth.depth(a,cuts),Earth.depth(a+Vector2.RIGHT*step,cuts),
		Earth.depth(a+Vector2.DOWN*step,cuts),Earth.depth(a+Vector2.ONE*step,cuts),grid-grid.floor())


## sRGB albedo of the streamed ground at a global point (also used by the
## north backdrop so its rim carries exactly the terrain colour).
static func ground_color(global_point: Vector3) -> Color:
	var variation := 0.5 + 0.5 * sin(global_point.x * 0.021) * cos(global_point.z * 0.019)
	var earth := EARTH_DRY.lerp(EARTH_FRESH, variation * 0.7)
	if global_point.y > 120:
		earth = earth.lerp(EARTH_STONE, clampf((global_point.y - 120.0) / 140.0, 0, 1))
	return earth


## Height of the generated ground mesh (not the analytic field) at a global
## point: the same sector grid, the same -0.06 offset and the same diagonal
## split as _make_sector. Grid-aligned scenery can rest exactly on it.
static func surface_height(position: Vector2) -> float:
	if not position.is_finite():
		return INF
	var cell: Vector2i = Plan.sector_for_position(Vector3(position.x, 0, position.y))
	var origin: Vector3 = Plan.sector_origin(cell)
	var step := Plan.SECTOR_SIZE_M / float(GRID)
	var local := Vector2((position.x - origin.x) / step, (position.y - origin.z) / step)
	var ix := clampi(floori(local.x), 0, GRID - 1)
	var iz := clampi(floori(local.y), 0, GRID - 1)
	var fx := local.x - ix
	var fz := local.y - iz
	var x0 := origin.x + ix * step
	var z0 := origin.z + iz * step
	var a: float = Plan.terrain_height(Vector2(x0, z0))
	var b: float = Plan.terrain_height(Vector2(x0 + step, z0))
	var c: float = Plan.terrain_height(Vector2(x0, z0 + step))
	var d: float = Plan.terrain_height(Vector2(x0 + step, z0 + step))
	var height := a + (b - a) * fx + (c - a) * fz if fx + fz <= 1.0 else d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)
	return height - 0.06


func _vertex(origin: Vector3, x: float, z: float) -> Vector3:
	var height: float = Plan.terrain_height(Vector2(origin.x + x, origin.z + z))
	return Vector3(x, height - 0.06, z)


func _set_collision(node: Node3D, enabled: bool) -> void:
	var collision := node.get_node_or_null("GroundCollision")
	if enabled and collision == null:
		var body := StaticBody3D.new()
		body.name = "GroundCollision"
		var shape := CollisionShape3D.new()
		shape.shape = (node.get_node("Ground") as MeshInstance3D).mesh.create_trimesh_shape()
		body.add_child(shape)
		node.add_child(body)
		Quarry.add_collision(node)
		WestWoods.add_collision(node)
		Woods.collision(node, true)
	elif not enabled and collision != null:
		node.remove_child(collision)
		collision.free()
		Quarry.remove_collision(node)
		WestWoods.remove_collision(node)
		Woods.collision(node, false)


func report() -> Dictionary:
	var collisions := 0
	for node: Node3D in sectors.values():
		if node.has_node("GroundCollision"):
			collisions += 1
	var pending_collisions := 0
	for id: String in _collision_order:
		if not sectors.has(id) or not sectors[id].has_node("GroundCollision"):
			pending_collisions += 1
	return {"loaded_sectors":sectors.size(), "pending_sectors":_pending.size(),
		"retiring_sectors":_retiring.size(), "pending_collisions":pending_collisions,
		"pending_work":_pending.size() + _retiring.size() + pending_collisions,
		"collision_sectors":collisions, "collision_limit":_collision_targets.size(),
		"support_sectors":_support_ids.size(), "prefetch_sectors":_prefetch_ids.size(), "triangles":loaded_triangles,
		"active_limit":demand.get("active_limit", 0), "resident_limit":MAX_RESIDENT_SECTORS,
		"last_mesh_builds":_last_mesh_builds, "last_collider_builds":_last_collider_builds,
		"last_unloads":_last_unloads, "quality":_last_quality,
		"world_size_m":Plan.WORLD_SIZE_M,
		"inhabited_content":"authored village and Weidenhof; regional Roman and Rhine yards have architecture but no cast"}
