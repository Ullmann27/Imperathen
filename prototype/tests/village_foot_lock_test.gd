extends SceneTree
## Paket 14: foot lock of the village player (VillagePerson + original youth
## mocap) on stairs and slopes. Test geometry mirrors a village step (0.15 m
## rise / 0.32 m run) and a 12 degree hill; the test body is the only mover
## and supplies the same centre support floor game_world gives the figure.
## Metrics per stance foot: ankle-ground gap vs. flat-ground reference
## (+ floats, - sinks), stance slide, pelvis offset vs. flat. Not a visual
## approval, not Fold7. Run with --mode=measure to print without asserting.
const Person := preload("res://scripts/visuals/village_person.gd")
var checks := 0
var failures: Array[String] = []
var metrics := {}
var stage: Node3D
var measure_only := false
var outfit := "armoured"

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("VILLAGE_FOOT_LOCK_FAIL isolated-test environment required")
		quit(2)
		return
	measure_only = OS.get_cmdline_user_args().has("--mode=measure")
	if OS.get_cmdline_user_args().has("--civil"):
		outfit = "civil"
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("VILLAGE_FOOT_LOCK_FAIL ", label)
	return ok

func _box(at: Vector3, size: Vector3, angle := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation = angle
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	stage.add_child(body)

func _build() -> void:
	# Flat field around x = 0.
	_box(Vector3(0, -0.1, 0), Vector3(12, 0.2, 12))
	# Hill at x = 30: plane rising along +x by 12 degrees.
	_box(Vector3(30, 0, 0), Vector3(14, 0.2, 14), Vector3(0, 0, deg_to_rad(12.0)))
	# Stairs at x = 60: steps rising toward -z (0.15 m rise, 0.32 m run).
	for i in 8:
		var top := 0.15 * float(i + 1)
		_box(Vector3(60, top * 0.5 - 0.1, -0.32 * float(i) - 0.16), Vector3(4, top + 0.2, 0.32))
	_box(Vector3(60, -0.1, 3.0), Vector3(4, 0.2, 6))

func _actor(at: Vector3, yaw: float) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)
	stage.add_child(body)
	var figure := Person.new()
	figure.name = "Figure"
	body.add_child(figure)
	figure.configure("player", "italia", 12)
	figure._check_lod = 100000.0
	figure.configure_meshy_youth(true, outfit)
	figure.rotation.y = yaw
	return body

## Same centre-ray support game_world._player_support_floor() returns.
func _support(body: CharacterBody3D) -> float:
	if not body.is_on_floor():
		return INF
	var space := body.get_world_3d().direct_space_state
	var from := body.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.2, 1, [body.get_rid()])
	var hit := space.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() else INF

func _ground(body: CharacterBody3D, at: Vector3) -> float:
	var space := body.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y + 0.6, at.z), Vector3(at.x, at.y - 1.2, at.z), 1, [body.get_rid()])
	var hit := space.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() else NAN

func _bone(figure: Node, name: String) -> Vector3:
	var skeleton: Skeleton3D = figure._motion.skeleton
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin

func _tick(body: CharacterBody3D, figure: Node, target_speed: float) -> void:
	var delta := 1.0 / 60.0
	var planar := Vector3(body.velocity.x, 0, body.velocity.z)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, figure.rotation.y)
	planar = planar.move_toward(forward * target_speed, (6.0 if target_speed > planar.length() else 9.0) * delta)
	body.velocity = Vector3(planar.x, -0.3 if body.is_on_floor() else body.velocity.y - 19.6 * delta, planar.z)
	body.move_and_slide()
	var real := body.get_real_velocity()
	figure.drive(Vector2(real.x, real.z).length(), 0.0)
	figure.youth_ground_floor_y = _support(body)
	await physics_frame
	await process_frame

## Run one scenario; samples ankle/pelvis during central stance.
func _scenario(label: String, at: Vector3, yaw: float, speed: float, frames: int, reference: Dictionary) -> Dictionary:
	var body := _actor(at, yaw)
	var figure: Node = body.get_node("Figure")
	if not figure._uses_youth_mocap() or figure.youth_outfit != outfit:
		body.free()
		return {"youth_mocap": false}
	for i in 45:
		await _tick(body, figure, 0.0)
	var gaps := {"L": [], "R": []}
	var heights := {"L": [], "R": []}
	var pelvis: Array = []
	var slide_max := 0.0
	var slide_sum := 0.0
	var slide_count := 0
	var stance_start := {}
	var stance_extent := {"L": 0.0, "R": 0.0}
	var sole_gap: Array = []
	for i in frames:
		await _tick(body, figure, speed)
		var floor_y: float = figure.youth_ground_floor_y
		if not is_finite(floor_y):
			continue
		pelvis.append(_bone(figure, "Pelvis").y - floor_y)
		var lowest: float = figure._youth_soles.last_lowest_world_y
		for side: String in ["L", "R"]:
			var u := fposmod(float(figure.phase) + (0.5 if side == "L" else 0.0), 1.0)
			var standing: bool = figure.clip == "idle" or (u >= 0.12 and u <= 0.40)
			var ankle := _bone(figure, "Foot_" + side)
			if standing:
				var ground := _ground(body, ankle)
				if is_finite(ground):
					heights[side].append(ankle.y - ground)
					gaps[side].append(ankle.y - ground - float(reference.get("ankle_" + side, 0.0)))
				if not stance_start.has(side):
					stance_start[side] = ankle
				var d := Vector2(ankle.x - stance_start[side].x, ankle.z - stance_start[side].z).length()
				stance_extent[side] = maxf(stance_extent[side], d)
			elif stance_start.has(side):
				slide_max = maxf(slide_max, stance_extent[side])
				slide_sum += stance_extent[side]
				slide_count += 1
				stance_start.erase(side)
				stance_extent[side] = 0.0
		if is_finite(lowest):
			sole_gap.append(lowest - floor_y)
	if figure.clip == "idle":
		for side: String in ["L", "R"]:
			if stance_start.has(side):
				slide_max = maxf(slide_max, stance_extent[side])
				slide_sum += stance_extent[side]
				slide_count += 1
	var result := {"youth_mocap": true, "label": label, "climbed_m": body.global_position.y - at.y}
	var worst := 0.0
	for side: String in ["L", "R"]:
		var values: Array = gaps[side]
		var mean := 0.0
		var lo := INF
		var hi := -INF
		for v: float in values:
			mean += v / maxf(1.0, values.size())
			lo = minf(lo, v)
			hi = maxf(hi, v)
		var hmean := 0.0
		for v: float in heights[side]:
			hmean += v / maxf(1.0, heights[side].size())
		result["gap_" + side + "_mean_cm"] = mean * 100.0
		result["gap_" + side + "_min_cm"] = lo * 100.0 if is_finite(lo) else 0.0
		result["gap_" + side + "_max_cm"] = hi * 100.0 if is_finite(hi) else 0.0
		result["ankle_" + side] = hmean
		worst = maxf(worst, maxf(absf(lo) if is_finite(lo) else 0.0, absf(hi) if is_finite(hi) else 0.0))
	result.worst_abs_gap_cm = worst * 100.0
	result.stance_slide_max_cm = slide_max * 100.0
	result.stance_slide_mean_cm = slide_sum / maxf(1.0, slide_count) * 100.0
	var pmean := 0.0
	for v: float in pelvis:
		pmean += v / maxf(1.0, pelvis.size())
	result.pelvis_height = pmean
	result.pelvis_offset_cm = (pmean - float(reference.get("pelvis_height", pmean))) * 100.0
	var below := 0
	for v: float in sole_gap:
		if v < -0.01:
			below += 1
	result.sole_below_floor_frames = below
	result.frames = frames
	result.terrain = figure._motion.terrain_report.duplicate()
	result.held_contacts = figure._turn_contacts_active
	result.sole_correction_cm = float(figure._youth_soles.last_correction_m) * 100.0
	body.free()
	return result

func _run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	_build()
	await physics_frame
	var flat_idle := await _scenario("flat_idle", Vector3(0, 0.95, 0), 0.0, 0.0, 60, {})
	if not _check(bool(flat_idle.get("youth_mocap", false)), "original youth mocap installed"):
		_finish()
		return
	var flat_walk := await _scenario("flat_walk", Vector3(0, 0.95, 4), 0.0, 1.3, 150, {})
	var idle_ref := {"ankle_L": flat_idle.ankle_L, "ankle_R": flat_idle.ankle_R, "pelvis_height": flat_idle.pelvis_height}
	var walk_ref := {"ankle_L": flat_walk.ankle_L, "ankle_R": flat_walk.ankle_R, "pelvis_height": flat_walk.pelvis_height}
	# Hill rises along +x; facing -z puts the left foot downhill, right uphill.
	var hill_idle := await _scenario("hill_cross_idle", Vector3(30, 0.98, 0), 0.0, 0.0, 60, idle_ref)
	var hill_traverse := await _scenario("hill_cross_walk", Vector3(30, 0.98, 4), 0.0, 1.3, 150, walk_ref)
	var hill_up := await _scenario("hill_up_walk", Vector3(26, (26.0 - 30.0) * tan(deg_to_rad(12.0)) + 1.0, 0), -PI * 0.5, 1.3, 150, walk_ref)
	# Standing on a stair edge facing along it (+x): one foot per step.
	var stair_edge := await _scenario("stair_edge_idle", Vector3(60, 0.45 + 0.95, -0.65), PI * 0.5, 0.0, 60, idle_ref)
	metrics = {"flat_idle": flat_idle, "flat_walk": flat_walk, "hill_cross_idle": hill_idle,
		"hill_cross_walk": hill_traverse, "hill_up_walk": hill_up, "stair_edge_idle": stair_edge}
	if not measure_only:
		_check(float(flat_walk.stance_slide_max_cm) < 1.0, "flat walk stance slide stays below 1 cm (%.2f)" % float(flat_walk.stance_slide_max_cm))
		_check(float(hill_idle.worst_abs_gap_cm) < 1.0, "hill cross idle: both soles within 1 cm (%.1f)" % float(hill_idle.worst_abs_gap_cm))
		_check(float(stair_edge.worst_abs_gap_cm) < 1.0, "stair edge idle: both soles within 1 cm (%.1f)" % float(stair_edge.worst_abs_gap_cm))
		_check(absf(float(hill_traverse.gap_L_mean_cm)) < 2.5 and absf(float(hill_traverse.gap_R_mean_cm)) < 2.5, "hill traverse stance gap mean within 2.5 cm")
		_check(float(hill_idle.pelvis_offset_cm) >= -16.5 and float(stair_edge.pelvis_offset_cm) >= -16.5, "pelvis lowered at most 16 cm")
	_finish()

func _finish() -> void:
	if is_instance_valid(stage):
		stage.free()
	print("VILLAGE_FOOT_LOCK_METRICS ", JSON.stringify(metrics))
	print("VILLAGE_FOOT_LOCK_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("VILLAGE_FOOT_LOCK_PASS" if failures.is_empty() else "VILLAGE_FOOT_LOCK_FAIL")
	quit(0 if failures.is_empty() else 1)
