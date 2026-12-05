extends RefCounted
## Meshy buildings: paid image-to-3d results of 03.12.2026, made metric by
## `tools/art/build_meshy_world_props.py --kind buildings` (profiles with the
## source SHA-256 in assets/meshy/world_building_profiles.json).
##
## They are closed shells. They stand as scenery the player walks around; they
## are never entered and never replace a walk-in home, a workplace or a stock
## counted by the simulation. The levels are private derivatives: where they
## are not installed (public CI) nothing is placed and nothing stands in.
const Art := preload("res://scripts/world/village_art.gd")
const ROOT := "res://assets/meshy/buildings/%s_%d.glb"
const LEVELS := 3
## Level 0 up to NEAR, level 1 up to MID, level 2 up to the caller's far limit (m).
const NEAR := 45.0
const MID := 140.0
const FAR := 600.0
## A body walks into the walls between these heights. Lower parts (a kiln's
## stone ring, a doorstep) and higher parts (eaves, an awning) do not widen the
## collider, so nobody is stopped by an invisible wall under a roof edge.
const BODY_LOW := 0.3
const BODY_HIGH := 1.7

static var _footprints := {}
static var _installed := {}


static func installed(stable_id: String) -> bool:
	if not _installed.has(stable_id):
		var found := true
		for level: int in LEVELS:
			found = found and ResourceLoader.exists(ROOT % [stable_id, level], "PackedScene")
		_installed[stable_id] = found
	return _installed[stable_id]


## The three levels under one node, origin under the middle of the base.
## With `solid` a box collider covers the walls (footprint at body height,
## full building height). Returns null when the building is not installed.
static func instantiate(stable_id: String, solid: bool = true, far: float = FAR) -> Node3D:
	if not installed(stable_id):
		return null
	var result := Node3D.new()
	result.name = stable_id
	result.set_meta("meshy_asset_id", stable_id)
	var bands := [Vector2(0.0, NEAR), Vector2(NEAR, MID), Vector2(MID, maxf(far, MID + 1.0))]
	for level: int in LEVELS:
		var packed := load(ROOT % [stable_id, level]) as PackedScene
		var node: Node3D = packed.instantiate() as Node3D if packed != null else null
		if node == null:
			result.free()
			return null
		node.name = "Level%d" % level
		# Imported proxies must not block anything; the box below is the only body.
		for body: CollisionObject3D in node.find_children("*", "CollisionObject3D", true, false):
			body.collision_layer = 0
			body.collision_mask = 0
		var band: Vector2 = bands[level]
		for mesh: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
			# No margins: without a fade mode Godot uses them as hysteresis, and
			# a shell that appears 41-49 m away would show no level at all.
			mesh.visibility_range_begin = band.x
			mesh.visibility_range_begin_margin = 0.0
			mesh.visibility_range_end = band.y
			mesh.visibility_range_end_margin = 0.0
		result.add_child(node)
	if solid:
		var foot := footprint(stable_id, parts(result.get_node("Level0") as Node3D))
		if foot.size.x > 0.2 and foot.size.z > 0.2:
			Art.box_collider(result, foot.size, foot.get_center()).name = "Walls"
	return result


## [mesh, pose] pairs of a level, poses in the level's own space.
static func parts(level: Node3D) -> Array:
	var found := []
	for item: Node in level.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		if mesh.mesh == null:
			continue
		var pose := mesh.transform
		var walk := mesh.get_parent()
		while walk != null and walk != level:
			if walk is Node3D:
				pose = (walk as Node3D).transform * pose
			walk = walk.get_parent()
		found.append([mesh.mesh, pose])
	return found


## Walls at body height in the building's own space: x/z from the vertices
## between BODY_LOW and BODY_HIGH, y from the ground to the full height.
## `level_parts` are [mesh, pose] pairs of level 0 (see parts()).
static func footprint(stable_id: String, level_parts: Array) -> AABB:
	if _footprints.has(stable_id):
		return _footprints[stable_id]
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var top := 0.0
	for part: Array in level_parts:
		var mesh: Mesh = part[0]
		var pose: Transform3D = part[1]
		for surface: int in mesh.get_surface_count():
			for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var point := pose * vertex
				top = maxf(top, point.y)
				if point.y < BODY_LOW or point.y > BODY_HIGH:
					continue
				low = Vector2(minf(low.x, point.x), minf(low.y, point.z))
				high = Vector2(maxf(high.x, point.x), maxf(high.y, point.z))
	var box := AABB()
	if high.x > low.x and high.y > low.y:
		box = AABB(Vector3(low.x, 0.0, low.y), Vector3(high.x - low.x, top, high.y - low.y))
	_footprints[stable_id] = box
	return box
