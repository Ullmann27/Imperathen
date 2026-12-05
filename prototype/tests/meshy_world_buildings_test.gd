extends SceneTree
## Meshy buildings (paid image-to-3d of 03.12.2026), see
## docs/44_integration/GEBAEUDE_MESHY_20261204.md.
##
## 1. Profiles and the build report agree; each installed level is the file
##    the private build wrote (SHA-256).
## 2. The loader gives three contiguous distance bands and one wall box that
##    lies inside the building.
## 3. Where the regional yards put them: every Meshy wall box keeps a walker
##    (0.30 m capsule + 0.15 m) off every path centre line, stays off the
##    field rows and does not overlap any other building of its yard.
## 4. On the Aquileia and Ostia quays: the shells stand, do not overlap any
##    other solid, the authored interaction points keep level ground and a
##    walker passes along the open quay.
##
## The levels are private. Without them nothing is measured, so such a run
## is no pass.
const Buildings := preload("res://scripts/visuals/meshy_world_buildings.gd")
const Yard := preload("res://scripts/world/land/settlement_yard.gd")
const Places := preload("res://scripts/world/land/regional_settlements.gd")
const Port := preload("res://scripts/world/port_district.gd")
const PORT_SHELLS := {"aquileia":["bld_stone_barn", "bld_stone_barn", "bld_stone_barn", "bld_taberna"], "ostia":["bld_caupona"]}
const PROFILES := "res://assets/meshy/world_building_profiles.json"
const REPORT := "docs/20_meshy_assets/world-building-build.json"
const CLEAR := 0.45
## Footprints of the small yard props that have no OUTLINES entry (m, square).
const SMALL := {"well":2.4, "trough":2.2, "cart":3.2, "table":2.0, "stall":3.8, "olive":1.2}
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _run() -> void:
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PROFILES)).buildings
	var report_path := ProjectSettings.globalize_path("res://").path_join("..").path_join(REPORT)
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(report_path)).buildings
	check(profiles.size() == 23, "23 building profiles (%d)" % profiles.size())
	for id: String in profiles:
		_profile(id, profiles[id], report.get(id, {}))
	for kind: String in Yard.MESHY:
		var id: String = Yard.MESHY[kind]
		check(profiles.has(id), kind + " names a profiled building")
		check(Yard.MODELS.get(kind, "") == "meshy/buildings/%s_%%d" % id, kind + " loads the levels of " + id)
		if report.has(id):
			var size: Array = report[id].size_m_xyz_godot
			var outline: Vector3 = Yard.OUTLINES.get(kind, Vector3.ZERO)
			check(absf(outline.x - size[0]) < 0.15 and absf(outline.y - size[1]) < 0.15 and absf(outline.z - size[2]) < 0.15,
				"%s distant outline %s matches the derivative %s" % [kind, outline, size])
	var installed := 0
	for kind: String in Yard.MESHY:
		installed += int(Buildings.installed(Yard.MESHY[kind]))
	check(installed == Yard.MESHY.size(), "all %d yard buildings are installed (private levels; without them nothing is measured, so this run is no pass): %d" % [Yard.MESHY.size(), installed])
	if installed == Yard.MESHY.size():
		await _yards()
		await _ports()
	print("MESHY_WORLD_BUILDINGS_RESULT checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _profile(id: String, profile: Dictionary, built: Dictionary) -> void:
	var hex := RegEx.create_from_string("^[0-9a-f]{64}$")
	check(hex.search(str(profile.get("sha256", ""))) != null, id + " pins its source by SHA-256")
	check(str(profile.get("meshy_task", "")).length() >= 13, id + " names its Meshy task")
	var measures := 0
	for name: String in ["height", "length", "depth"]:
		measures += int(profile.has(name))
	check(measures == 1, id + " states exactly one real measure")
	check(not built.is_empty() and built.get("source_sha256", "") == profile.get("sha256", ""), id + " build report used the pinned source")
	if built.is_empty():
		return
	var levels: Array = built.levels
	check(levels.size() == 3, id + " has three levels")
	var size: Array = built.size_m_xyz_godot
	var measure: String = ["height", "length", "depth"].filter(func(n: String) -> bool: return profile.has(n))[0]
	var axis := {"length": 0, "height": 1, "depth": 2}[measure] as int
	check(absf(float(size[axis]) - float(profile[measure])) < 0.01, "%s %s is %.3f m as profiled" % [id, measure, float(size[axis])])
	if not Buildings.installed(id):
		check(false, id + " is installed (private levels; without them nothing is measured, so this run is no pass)")
		return
	for level: int in 3:
		var file := ProjectSettings.globalize_path(Buildings.ROOT % [id, level])
		check(FileAccess.get_sha256(file) == levels[level].sha256, "%s level %d is the built file" % [id, level])
	var node := Buildings.instantiate(id)
	check(node != null and node.get_child_count() >= 4, id + " loads three levels and a wall box")
	if node == null:
		return
	var end := 0.0
	for level: int in 3:
		var meshes := node.get_node("Level%d" % level).find_children("*", "GeometryInstance3D", true, false)
		check(not meshes.is_empty(), "%s level %d has geometry" % [id, level])
		for mesh: GeometryInstance3D in meshes:
			check(is_equal_approx(mesh.visibility_range_begin, end), "%s level %d starts where level %d ends" % [id, level, level - 1])
			# Margins without a fade mode are hysteresis: a gap where a new shell shows nothing.
			check(mesh.visibility_range_begin_margin == 0.0 and mesh.visibility_range_end_margin == 0.0,
				"%s level %d hands over without a hysteresis gap" % [id, level])
		if not meshes.is_empty():
			end = (meshes[0] as GeometryInstance3D).visibility_range_end
	var walls := node.get_node_or_null("Walls") as StaticBody3D
	check(walls != null and walls.collision_layer == 1 and walls.collision_mask == 0, id + " has one static wall box on layer 1")
	if walls != null:
		var box := (walls.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var tolerance := Vector3(0.02, 0.02, 0.02)
		check(box.size.x <= float(size[0]) + tolerance.x and box.size.y <= float(size[1]) + tolerance.y and box.size.z <= float(size[2]) + tolerance.z,
			"%s wall box %s lies inside the building %s" % [id, box.size, size])
		check(box.size.x > float(size[0]) * 0.6 and box.size.z > float(size[2]) * 0.4, "%s wall box %s covers the walls" % [id, box.size])
	node.free()


func _yards() -> void:
	var world := Places.new()
	root.add_child(world)
	for id: String in Places.Roman.IDS:
		var p: Vector2 = world.places[id].center
		world.follow(Vector3(p.x, 0, p.y), 12)
		await process_frame
		var yard: Yard = world.residents[id]
		check(yard.lod == 0, id + " streams in at full detail")
		var shells := []
		var others := []
		for entry: Array in yard.placed:
			var kind: String = entry[0]
			var pose: Transform3D = entry[1]
			if Yard.MESHY.has(kind):
				var foot := Buildings.footprint(Yard.MESHY[kind], Yard._parts(kind, 0))
				shells.append([kind, _rect(pose, Vector2(foot.position.x, foot.position.z), Vector2(foot.end.x, foot.end.z)), pose])
			else:
				var outline := _outline(kind, pose)
				if not outline.is_empty():
					others.append([kind, outline])
		check(not shells.is_empty(), id + " has Meshy buildings")
		for shell: Array in shells:
			var label := "%s %s at %s" % [id, shell[0], Vector2((shell[2] as Transform3D).origin.x, (shell[2] as Transform3D).origin.z)]
			for lane: Array in yard.lanes:
				var a: Vector2 = lane[0]
				var b: Vector2 = lane[1]
				var gap := _distance(shell[1], a, b)
				if lane[3] == "soil":
					check(gap > float(lane[2]) * 0.5 + 0.05, "%s stays off the field row %s-%s (%.2f m)" % [label, a, b, gap])
				else:
					check(gap >= CLEAR, "%s keeps the path %s-%s walkable (%.2f m from its centre line)" % [label, a, b, gap])
			for other: Array in others:
				check(Geometry2D.intersect_polygons(shell[1], other[1]).is_empty(), "%s does not overlap the %s" % [label, other[0]])
			for peer: Array in shells:
				if peer != shell:
					check(Geometry2D.intersect_polygons(shell[1], peer[1]).is_empty(), "%s does not overlap the %s" % [label, peer[0]])
		var shapes := yard.find_children("*", "CollisionShape3D", true, false).size()
		check(shapes >= 8, "%s keeps solid architecture (%d shapes)" % [id, shapes])
	world.free()


func _ports() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var district := Port.new()
	stage.add_child(district)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	for city: String in PORT_SHELLS:
		district.build(city)
		for frame in 3:
			await physics_frame
		var found := []
		for node: Node in district.get_children():
			if node.has_meta("meshy_asset_id"):
				found.append(node.get_meta("meshy_asset_id"))
		found.sort()
		check(found == PORT_SHELLS[city], "%s quay stands on its Meshy shells %s" % [city, found])
		var space := stage.get_world_3d().direct_space_state
		for at: Vector3 in [Vector3(0, 0, 4), Vector3(0, 0, 1), Vector3(1.25, 0, 0)]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at - Vector3.UP, 1))
			check(not hit.is_empty() and absf(hit.position.y) < 0.01, "%s keeps level ground at %s" % [city, at])
		var walls := []
		var solids := []
		for shape: CollisionShape3D in district.find_children("*", "CollisionShape3D", true, false):
			var box := shape.shape as BoxShape3D
			if box == null:
				continue
			var bounds := shape.global_transform * AABB(-box.size * 0.5, box.size)
			# The deck and the mooring curbs lie under a walker's knees.
			if bounds.end.y < 0.35:
				continue
			(walls if shape.get_parent().name == "Walls" else solids).append([shape.get_parent().get_path(), bounds])
		check(walls.size() == found.size(), "%s has one wall box per shell (%d)" % [city, walls.size()])
		for wall: Array in walls:
			for other: Array in solids + walls:
				if other != wall:
					var cut := (wall[1] as AABB).intersection(other[1])
					check(not (cut.has_volume() and cut.size.x > 0.03 and cut.size.z > 0.03),
						"%s shell %s keeps clear of %s" % [city, wall[0], other[0]])
		var walker := PhysicsShapeQueryParameters3D.new()
		walker.shape = capsule
		for step in 57:
			walker.transform = Transform3D(Basis(), Vector3(0, 0.95, -5.5 + step * 0.5))
			check(space.intersect_shape(walker, 1).is_empty(), "%s walker passes the open quay at z %.1f" % [city, -5.5 + step * 0.5])
	stage.free()


## Building outline in yard space for a kind the yard placed, or none.
func _outline(kind: String, pose: Transform3D) -> PackedVector2Array:
	if kind in ["domus", "fabrica"]:
		var dims := Vector3(5, 6.7, 9) if kind == "domus" else Vector3(6.4, 4.7, 9.6)
		return _rect(pose, Vector2(0, -dims.z * 0.5), Vector2(dims.x, dims.z * 0.5))
	if Yard.OUTLINES.has(kind):
		# The pose carries the yard's scale; the outline is in model space.
		var half := Vector2(Yard.OUTLINES[kind].x, Yard.OUTLINES[kind].z) * 0.5
		return _rect(pose, -half, half)
	if SMALL.has(kind):
		var side := float(SMALL[kind]) * 0.5
		return _rect(pose, Vector2(-side, -side), Vector2(side, side))
	return PackedVector2Array()


## Rectangle low..high (x, z in the model's own space) placed by pose.
func _rect(pose: Transform3D, low: Vector2, high: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner: Vector2 in [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]:
		var world := pose * Vector3(corner.x, 0, corner.y)
		points.append(Vector2(world.x, world.z))
	return points


## Distance from a path centre segment to a polygon (0 when it crosses it).
func _distance(polygon: PackedVector2Array, a: Vector2, b: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(a, polygon) or Geometry2D.is_point_in_polygon(b, polygon):
		return 0.0
	var best := INF
	for i: int in polygon.size():
		var p := polygon[i]
		var q := polygon[(i + 1) % polygon.size()]
		var pair := Geometry2D.get_closest_points_between_segments(a, b, p, q)
		best = minf(best, pair[0].distance_to(pair[1]))
	return best
