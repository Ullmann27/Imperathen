extends SceneTree
## Native approach testing at the two original sheltered workplace stations.
## The work-into-rest checks retain the full workplace gate's 14 cm / 1 cm contract.

const World := preload("res://scripts/world/game_world.gd")
const WorldModel := preload("res://scripts/domain/world_model.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Observer := preload("res://tests/valdora_gait_sole_observer.gd")
const WORKERS := ["octavia", "nerva"]

var failures: PackedStringArray
var world: World


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var model := WorldModel.new()
	model.new_game("italia", true, true, false, true)
	world = World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	world.village_life_world.set_physics_process(false)
	await physics_frame
	await physics_frame
	var population: Node3D = world.population
	for person: Dictionary in model.data.village.behavior.people.values():
		person.activity = "rest"
		person.reason = "tired"
	population.sync_behavior(model.data)
	for id: String in WORKERS:
		for tick_seconds: float in [0.1, 1.0 / 60.0]:
			await _sample_approach(model.data, id, tick_seconds)
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("VALDORA_WORKPLACE_STOPPING_RESULT failures=", failures.size())
	world.free()
	quit(0 if failures.is_empty() else 1)


func _sample_approach(data: Dictionary, id: String, delta: float) -> void:
	var actor := world.population.actors[id] as CharacterBody3D
	var figure := actor.get_node("Figure") as Person
	var station: Vector3 = Layout.resident(id).at
	var approach: Vector3 = world.population._workplace_ground_point(actor, station + Vector3.RIGHT)
	var label := "%s %d Hz" % [id, roundi(1.0 / delta)]
	if not approach.is_finite():
		failures.append(label + " missing actual floor in the work corridor")
		return
	# Individual scenario placement uses the caller's exact original floor.
	# Everything thereafter comes through the real population sweeps.
	actor.global_position = approach
	actor.rotation.y = PI / 2.0
	actor.set_meta("walking_velocity", Vector3.ZERO)
	actor.set_meta("yielding", false)
	world.population._route_distances[id] = 1.0
	figure.set_process(false)
	figure._reload(0)
	figure._check_lod = 100000.0
	figure.reset_motion()
	var probe := Observer.new()
	if not probe.bind(figure.body):
		failures.append(label + " missing measurable original soles")
		return
	probe.begin()
	var intention: Dictionary = data.village.behavior.people[id]
	intention.activity = "work"
	intention.reason = "daily_work"
	var peak_speed := 0.0
	for tick: int in ceili(7.5 / delta):
		await physics_frame
		world.population.advance_to(world.population.seconds + delta)
		figure._process(delta)
		probe.observe(actor, figure, actor.global_rotation.y)
		peak_speed = maxf(peak_speed, figure.speed)
		if actor.position.distance_to(station) < 0.14:
			break
	var entered := actor.position
	var arriving_speed := figure.speed
	if entered.distance_to(station) >= 0.14 or entered.distance_to(approach) < 0.60 or peak_speed < 0.15:
		failures.append(label + " did not really walk into the existing arrival zone")
	intention.activity = "rest"
	intention.reason = "tired"
	for tick: int in roundi(0.5 / delta):
		await physics_frame
		world.population.advance_to(world.population.seconds + delta)
		figure._process(delta)
		probe.observe(actor, figure, actor.global_rotation.y)
	var drift: float = actor.position.distance_to(entered)
	var soles := probe.result()
	print("VALDORA_APPROACH ", label, " arrival_gap_cm=", 100.0 * entered.distance_to(station),
		" arrival_m_s=", arriving_speed, " drift_cm=", 100.0 * drift, " peak_m_s=", peak_speed,
		" sole_support_samples=", soles.stance_samples, " max_sole_penetration_m=", soles.max_penetration_m)
	if drift >= 0.01 or figure.speed >= 0.06:
		failures.append(label + " did not hold within the existing 1-cm criterion")
	if soles.foot_floor_samples == 0 or soles.stance_samples == 0 or not soles.finite:
		failures.append(label + " failed to preserve actual skinned sole support")
