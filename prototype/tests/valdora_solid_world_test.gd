extends SceneTree
## Solid world and houses, measured with the real player controller in the
## real Valdora scene: every solid wall, piece of furniture and the well is
## approached walking and running; the family home is entered, left and
## entered again through its own door. Headless physics only: no device,
## emulator or visual acceptance.

const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const DT := 1.0 / 60.0
const RADIUS := 60.0
const APPROACH_M := 1.7
const TICKS := {"walk": 150, "run": 96}

var output := ""
var list_only := false
var limit := 0
var ghost := false
var failures: Array[String] = []
var checks := 0
var world: Node3D
var player: CharacterBody3D
var model: Model
var saved := {}
var rows: Array = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
		elif arg == "--list":
			list_only = true
		elif arg.begins_with("--limit="):
			limit = int(arg.trim_prefix("--limit="))
		elif arg == "--probe-ghost":
			# Negative probe: a body pushed forward without collision response.
			ghost = true
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Run isolated: IMPERATHEN_ISOLATED_TEST=1")
		quit(2)
		return
	Engine.physics_ticks_per_second = 60
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: " + label)
	return ok


func _run() -> void:
	model = Model.new()
	model.new_game("italia", true, true, false, true)
	world = World.new()
	root.add_child(world)
	world.set_physics_process(false)
	world.set_quality("balanced")
	world.setup(model.data)
	world.set_active(true)
	player = world.get_node("Player") as CharacterBody3D
	world.village_life_world.set_physics_process(false)
	for i in 24:
		await physics_frame
	saved = model.data.duplicate(true)
	var figure := player.get_node("Figure")
	if not _check(str(figure.get("active_model_path")) == "res://assets/characters/hero_meshy_italia_civil_0.glb" or str(figure.get("active_model_path")).begins_with("res://assets/characters/hero_meshy_italia_civil_"),
			"The player is the original civil youth, found " + str(figure.get("active_model_path"))):
		_finish()
		return
	var solids := _solids()
	if list_only:
		for solid: Dictionary in solids:
			print("SOLID %s | %s | size %.2f x %.2f x %.2f | at %.1f, %.1f, %.1f" % [solid.kind, solid.path, solid.size.x, solid.size.y, solid.size.z, solid.center.x, solid.center.y, solid.center.z])
		print("SOLIDS %d" % solids.size())
		quit(0)
		return
	await _house()
	var by_kind := {}
	var tested := 0
	for solid: Dictionary in solids:
		if limit > 0 and tested >= limit:
			break
		var counted := await _approach(solid)
		if counted > 0:
			tested += 1
			by_kind[solid.kind] = int(by_kind.get(solid.kind, 0)) + 1
	for kind: String in ["wall", "furniture", "well"]:
		_check(int(by_kind.get(kind, 0)) > 0 or limit > 0, "At least one %s of the real scene was approached" % kind)
	_finish(by_kind)


## Every solid body near the village centre that the player's capsule collides
## with, as an axis-aligned footprint in world space.
func _solids() -> Array:
	var found: Array = []
	var well := AABB()
	for node: Node in world.find_children("*", "CollisionShape3D", true, false):
		var shape_node := node as CollisionShape3D
		var body := shape_node.get_parent() as CollisionObject3D
		if body == null or body is CharacterBody3D or shape_node.disabled or shape_node.shape == null:
			continue
		if not body is StaticBody3D or (body.collision_layer & player.collision_mask) == 0:
			continue
		var box := _world_box(shape_node)
		if box.size == Vector3.ZERO or Vector2(box.get_center().x, box.get_center().z).length() > RADIUS:
			continue
		var path := str(world.get_path_to(shape_node))
		var lower := path.to_lower()
		if lower.contains("village_well/"):
			# The rim is a ring of low boxes; it is one solid for the walker.
			well = box if well.size == Vector3.ZERO else well.merge(box)
			continue
		# Floors, ramps and thresholds are walked on, not walked into.
		if box.size.y < 0.55 or box.position.y + box.size.y < 0.75:
			continue
		var kind := "other"
		if lower.contains("well") or lower.contains("brunnen"):
			kind = "well"
		elif lower.contains("table") or lower.contains("bench") or lower.contains("bed") or lower.contains("shelf") or lower.contains("counter") or lower.contains("hearth") or lower.contains("oven") or lower.contains("chest") or lower.contains("stall") or lower.contains("loom") or lower.contains("anvil"):
			kind = "furniture"
		elif lower.contains("wall") or lower.contains("door") or lower.contains("house") or lower.contains("home"):
			kind = "wall"
		found.append({"kind": kind, "path": path, "center": box.get_center(), "size": box.size, "box": box})
	if well.size != Vector3.ZERO:
		found.append({"kind": "well", "path": "village_well", "center": well.get_center(), "size": well.size, "box": well})
	return found


func _world_box(node: CollisionShape3D) -> AABB:
	var local := AABB()
	var shape := node.shape
	if shape is BoxShape3D:
		local = AABB(-shape.size * 0.5, shape.size)
	elif shape is CylinderShape3D:
		local = AABB(Vector3(-shape.radius, -shape.height * 0.5, -shape.radius), Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0))
	elif shape is CapsuleShape3D:
		local = AABB(Vector3(-shape.radius, -shape.height * 0.5, -shape.radius), Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0))
	elif shape is SphereShape3D:
		local = AABB(Vector3.ONE * -shape.radius, Vector3.ONE * shape.radius * 2.0)
	elif shape is ConvexPolygonShape3D and not shape.points.is_empty():
		local = AABB(shape.points[0], Vector3.ZERO)
		for point: Vector3 in shape.points:
			local = local.expand(point)
	else:
		var mesh := shape.get_debug_mesh()
		if mesh == null:
			return AABB()
		local = mesh.get_aabb()
	return node.global_transform * local


func _floor_at(point: Vector2, from_y: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, from_y, point.y), Vector3(point.x, from_y - 6.0, point.y), 1)
	query.exclude = [player.get_rid()]
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() else NAN


func _overlap() -> float:
	var deepest := 0.0
	for node: Node in player.get_children():
		if not node is CollisionShape3D or node.disabled or node.shape == null:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = node.shape
		query.transform = node.global_transform
		query.collision_mask = player.collision_mask
		query.exclude = [player.get_rid()]
		var pairs := world.get_world_3d().direct_space_state.collide_shape(query, 16)
		for pair in range(0, pairs.size() - 1, 2):
			deepest = maxf(deepest, pairs[pair].distance_to(pairs[pair + 1]))
	return deepest


## True while the player's vertical axis is inside any solid shape at the
## height of the approached body.
func _inside_matter(box: AABB) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = Vector3(player.global_position.x, clampf(player.global_position.y, box.position.y + 0.08, box.position.y + box.size.y - 0.08), player.global_position.z)
	query.collision_mask = player.collision_mask
	query.collide_with_areas = false
	query.exclude = [player.get_rid()]
	for hit: Dictionary in world.get_world_3d().direct_space_state.intersect_point(query, 8):
		if hit.collider is StaticBody3D:
			return true
	return false


func _place(point: Vector2, floor_y: float) -> void:
	model.data = saved.duplicate(true)
	model.set_player_position(Vector3(point.x, floor_y + 0.93, point.y))
	world.setup(model.data)
	world.set_active(true)
	world._camera_yaw = 0.0


func _drive(axis: Vector2, running: bool, ticks: int) -> void:
	for tick in ticks:
		await physics_frame
		world.set_touch_move(axis)
		world.set_running(running)
		world._move_player(DT)


## Walk and run at the middle of each free side of the solid. The capsule may
## touch it and slide along it; its axis may never be inside solid matter.
func _approach(solid: Dictionary) -> int:
	var box: AABB = solid.box
	var center := Vector2(box.get_center().x, box.get_center().z)
	var half := Vector2(box.size.x, box.size.z) * 0.5
	var counted := 0
	for side: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var reach := half.x if absf(side.x) > 0.5 else half.y
		var start := center + side * (reach + APPROACH_M)
		var floor_y := _floor_at(start, box.position.y + box.size.y + 1.5)
		if not is_finite(floor_y) or floor_y > box.position.y + box.size.y - 0.5 or floor_y < box.position.y - 1.2:
			continue
		for gait: String in ["walk", "run"]:
			_place(start, floor_y)
			await physics_frame
			await physics_frame
			if _overlap() > 0.02 or Vector2(player.global_position.x, player.global_position.z).distance_to(start) > 0.35:
				# The approach lane itself is occupied; this side is not reachable on foot.
				break
			# Sliding round a small or turned solid is walking; the body axis
			# inside solid matter is not, on any tick.
			var entered := 0
			for tick in int(TICKS[gait]) + 30:
				var pushing: bool = tick < int(TICKS[gait])
				if ghost and pushing:
					await physics_frame
					player.global_position += Vector3(-side.x, 0, -side.y) * 1.45 * DT
				else:
					await _drive(-side if pushing else Vector2.ZERO, gait == "run" and pushing, 1)
				if _inside_matter(box):
					entered += 1
			var at := Vector2(player.global_position.x, player.global_position.z)
			var depth := _overlap()
			counted += 1
			rows.append({"kind": solid.kind, "path": solid.path, "side": [side.x, side.y], "gait": gait,
				"stopped_at_m": (at - center).dot(side) - reach, "ticks_inside": entered, "overlap_m": depth})
			_check(entered == 0, "%s %s: %s from side (%d,%d) puts the body axis inside solid matter for %d ticks" % [solid.kind, solid.path, gait, int(side.x), int(side.y), entered])
			_check(depth <= 0.03, "%s %s: %s from side (%d,%d) leaves %.1f cm unresolved overlap" % [solid.kind, solid.path, gait, int(side.x), int(side.y), depth * 100.0])
	return counted


## The family home: stand inside, leave through the door, come back in, leave
## and enter once more. Inside means on the raised house floor within the walls.
func _house() -> void:
	var home := {}
	for entry: Dictionary in Layout.HOMES:
		if entry.id == "baker_home":
			home = entry
	var origin: Vector3 = home.at
	# Off the door axis and clear of the parents' places at table and hearth.
	var inside := Vector2(origin.x + 1.0, origin.z + 1.3)
	var inside_floor := _floor_at(inside, 2.4)
	if not _check(is_finite(inside_floor) and absf(inside_floor - Layout.HOUSE_FLOOR) < 0.12, "baker_home has a raised walkable floor at its centre (%.2f m)" % inside_floor):
		return
	var outside := Vector2(origin.x, origin.z + 6.2)
	var log: Array = []
	_place(inside, inside_floor)
	await _drive(Vector2.ZERO, false, 20)
	var legs := [["leave", outside], ["enter", inside], ["leave", outside], ["enter", inside]]
	for leg: Array in legs:
		var reached := await _walk_to(leg[1], 420)
		var at := player.global_position
		var floor_y := at.y - 0.93
		var on_house_floor := absf(_floor_at(Vector2(at.x, at.z), at.y + 0.2) - Layout.HOUSE_FLOOR) < 0.12
		log.append({"leg": leg[0], "reached": reached, "at": [at.x, at.y, at.z], "on_house_floor": on_house_floor, "overlap_m": _overlap()})
		_check(reached, "baker_home: %s through the real door reaches its mark (stopped %.2f m short)" % [leg[0], Vector2(at.x, at.z).distance_to(leg[1])])
		_check(on_house_floor == (leg[0] == "enter"), "baker_home: after %s the player stands %s the raised house floor" % [leg[0], "on" if leg[0] == "enter" else "off"])
		_check(_overlap() <= 0.03, "baker_home: no unresolved overlap after " + str(leg[0]))
		if not is_finite(floor_y):
			break
	rows.append({"kind": "house", "path": "baker_home", "legs": log})


## Steer straight at the mark through the door axis: first line up with the
## doorway, then walk through. No path helper, only stick input.
func _walk_to(mark: Vector2, budget: int) -> bool:
	var door_x := -13.0
	for tick in budget:
		var at := Vector2(player.global_position.x, player.global_position.z)
		var target := mark
		# Pass the wall line on the door axis.
		if signf(at.y - 13.4) != signf(mark.y - 13.4) and absf(at.x - door_x) > 0.12:
			target = Vector2(door_x, at.y)
		elif signf(at.y - 13.4) != signf(mark.y - 13.4):
			target = Vector2(door_x, mark.y)
		var to := target - at
		if at.distance_to(mark) < 0.25:
			await _drive(Vector2.ZERO, false, 20)
			return true
		await _drive(to.normalized(), false, 1)
	return false


func _finish(by_kind: Dictionary = {}) -> void:
	var report := {"schema": "imperathen.valdora-solid-world/v1", "android_device_test": false, "graphical": false,
		"presentation": "headless Linux, 60 Hz, real player controller", "checks": checks, "failures": failures,
		"approached": by_kind, "rows": rows}
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(report, " ") + "\n")
	print("VALDORA_SOLID_WORLD_RESULT checks=%d failures=%d approached=%s" % [checks, failures.size(), JSON.stringify(by_kind)])
	print("VALDORA_SOLID_WORLD_PASS" if failures.is_empty() and checks > 0 else "VALDORA_SOLID_WORLD_FAIL")
	quit(0 if failures.is_empty() and checks > 0 else 1)
