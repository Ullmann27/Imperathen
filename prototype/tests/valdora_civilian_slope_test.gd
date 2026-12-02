extends SceneTree
## Native Valdora slope regression for the two adult frontier civilian rig families.
## Run from the repository root with the approved originals already imported:
## IMPERATHEN_ISOLATED_TEST=1 godot --headless --path prototype --fixed-fps 60 \
##   --script res://tests/valdora_civilian_slope_test.gd -- --report=/absolute/report.json

const World := preload("res://scripts/world/game_world.gd")
const WorldModel := preload("res://scripts/domain/world_model.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Follow := preload("res://scripts/story/companion_follow.gd")
const SoleObserver := preload("res://tests/valdora_gait_sole_observer.gd")
const DT := 1.0 / 60.0
const TICKS := 190
const PEOPLE := ["julia", "marius", "flavia"]
const ROUTES := ["flat_walk", "hill_walk", "hill_jog_stop"]
const MAX_PENETRATION_M := 0.025

var world: World
var failures: PackedStringArray
var results: Dictionary = {}


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("This test requires IMPERATHEN_ISOLATED_TEST=1")
		quit(2)
		return
	Engine.physics_ticks_per_second = 60
	_run.call_deferred()


func _run() -> void:
	var save := WorldModel.new()
	save.new_game("italia", true, true, false, true)
	world = World.new()
	root.add_child(world)
	world.setup(save.data)
	world.set_physics_process(false)
	world.village_life_world.set_physics_process(false)
	for id: String in PEOPLE:
		var actor := world.village_life_world.actors.get(id, world.population.actors.get(id)) as CharacterBody3D
		if actor == null:
			failures.append(id + " missing from live Valdora")
			continue
		var figure := actor.get_node_or_null("Figure") as Person
		if figure == null:
			failures.append(id + " missing production VillagePerson")
			continue
		var spawn := actor.global_transform
		figure.set_process(false)
		results[id] = {}
		for lod: int in [0, 1]:
			figure._reload(lod)
			figure._check_lod = 1000000.0
			var family := "man" if id == "marius" else "woman"
			var expected := "res://assets/characters/frontier_civilian_%s_%d.glb" % [family, lod]
			var label := "%s LOD%d" % [id, lod]
			if figure.active_model_path != expected or figure.detail != lod or not figure._motion.civilian:
				failures.append(label + " missing original " + expected)
				continue
			var entries: Dictionary = {}
			results[id][str(lod)] = {"asset": expected, "routes": entries}
			for route: String in ROUTES:
				var stats: Dictionary = await _drive(actor, figure, route)
				entries[route] = stats
				_verify(label + " " + route, route, stats)
		actor.global_transform = spawn
		actor.velocity = Vector3.ZERO
		figure.reset_motion()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			var file := FileAccess.open(argument.trim_prefix("--report="), FileAccess.WRITE)
			if file == null:
				failures.append("Could not write JSON report")
			else:
				file.store_string(JSON.stringify({"failures": Array(failures), "results": results}, "  ") + "\n")
				file.close()
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("VALDORA_CIVILIAN_SLOPE failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _drive(actor: CharacterBody3D, figure: Person, route: String) -> Dictionary:
	var flat := route == "flat_walk"
	var start := Vector2(-14, -62) if flat else Vector2(0, -77.7)
	var delta := Vector2(8, 0) if flat else Vector2(0, -8)
	await physics_frame
	var origin := _floor_at(start)
	var destination := _floor_at(start + delta)
	if not origin.is_finite() or not destination.is_finite():
		return {}
	# Only scenario placement is direct. All subsequent root motion and
	# collision use the game's physical follow controller on the live map.
	actor.global_position = origin + Vector3.UP * 0.05
	actor.rotation.y = -PI / 2.0 if flat else 0.0
	actor.velocity = Vector3.ZERO
	figure.reset_motion()
	var steer := Follow.new()
	var probe := SoleObserver.new()
	if not probe.bind(figure.body):
		return {}
	for frame: int in 24:
		await physics_frame
		steer.move(actor, actor.global_position, DT, 0.0, 0.0)
		figure.drive(0.0)
		figure._process(DT)
	probe.begin()
	var limit := 3.2 if route == "hill_jog_stop" else 1.45
	for frame: int in TICKS:
		await physics_frame
		var before := actor.global_position
		steer.move(actor, destination, DT, limit, 0.15)
		var travel := actor.global_position - before
		figure.drive(Vector2(travel.x, travel.z).length() / DT)
		figure._process(DT)
		probe.observe(actor, figure, actor.global_rotation.y)
	var stats := probe.result()
	stats["contract"] = probe.contract()
	return stats


func _verify(label: String, route: String, stats: Dictionary) -> void:
	if stats.is_empty() or not bool(stats.get("finite", false)):
		failures.append(label + " missing finite collider, rig or motion observation")
		return
	var slope := route != "flat_walk"
	var jog := route == "hill_jog_stop"
	if stats.grounded_samples != TICKS or stats.foot_floor_samples != TICKS * 2:
		failures.append(label + " missing floor coverage")
	if (slope and stats.max_floor_grade_deg < 17.0) or (not slope and stats.max_floor_grade_deg > 3.0):
		failures.append(label + " wrong terrain grade")
	if stats.travel_m < (7.5 if jog else 3.9) or not stats.clips.has("march"):
		failures.append(label + " route did not exercise the production walk")
	if jog and (not stats.clips.has("run") or not stats.clips.has("idle") or stats.final_speed_m_s > 0.02):
		failures.append(label + " route did not exercise jog followed by a full stop")
	if stats.max_penetration_m > MAX_PENETRATION_M or stats.below_floor_025m_samples > 0:
		failures.append(label + " sole below real terrain: %.2f cm" % (100.0 * stats.max_penetration_m))
	if stats.stance_samples < stats.skeletal_support_samples * (0.95 if slope else 0.80):
		failures.append(label + " too few validated sole contacts")


func _floor_at(at: Vector2) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x, 30, at.y), Vector3(at.x, -12, at.y), 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else Vector3.INF
