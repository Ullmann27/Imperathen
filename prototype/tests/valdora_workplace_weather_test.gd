extends SceneTree
## Actual weather, outdoor villager, guard and the original two indoor sites.

const Model := preload("res://scripts/domain/world_model.gd")
const World := preload("res://scripts/world/game_world.gd")
const Behavior := preload("res://scripts/domain/npc_behavior.gd")
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const Weather := preload("res://scripts/domain/local_weather.gd")
const Workplaces := preload("res://scripts/world/village/authored_workplace_catalog.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const Person := preload("res://scripts/visuals/village_person.gd")

var failures: PackedStringArray


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var model := Model.new()
	model.new_game("italia", true, true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	world.village_life_world.set_physics_process(false)
	model.npc_observations = world.npc_observations
	await physics_frame
	await physics_frame
	var residents: Dictionary = world.population.actors
	var original_count := residents.size()
	var people: Dictionary = model.data.village.behavior.people
	var original_roster := people.keys()
	model.data.strategy.turn = 2
	var autumn := Calendar.to_jdn(-58, 9, 1)
	var rain: Dictionary = {}
	for day: int in 90:
		var candidate := Calendar.new_clock(autumn + day, 9 * 3600)
		if float(Weather.sample(candidate, "italia", 2).rain) >= 0.35:
			rain = candidate
			break
	_check(not rain.is_empty(), "A genuine deterministic Valdora rain period must exist")
	if rain.is_empty():
		quit(1)
		return
	model.data.calendar.clock = rain
	_check(float(Weather.for_state(model.data).rain) >= 0.35, "The real decision system reads the selected rain")
	for id: String in ["nerva", "octavia", "flavia", "lucius"]:
		var person: Dictionary = people[id]
		person.fatigue = 5.0
		person.social_need = 7.0
		person.next_decision = model.data.village.behavior.seconds
	model.data.world_seconds = float(model.data.world_seconds) + 0.5
	Behavior.advance(model.data, 0.5, world.npc_sight_clear)
	for id: String in ["nerva", "octavia"]:
		var actor := residents[id] as CharacterBody3D
		var site := Workplaces.site(Workplaces.resident_site(id))
		_check(_roof_at(actor, site.id), id + " must have an original site collider overhead")
		_check(Behavior.view(model.data, id).activity == "work", id + " can carry on at the covered workplace")
	_check(Behavior.view(model.data, "flavia").activity == "weather_pause", "Exposed Flavia actually pauses work")
	_check(Behavior.view(model.data, "lucius").activity == "patrol", "The road guard still keeps patrol duty in rain")
	world.population.sync_behavior(model.data)
	var first_hand := {}
	for tick: int in 80:
		await physics_frame
		world.population.advance_to(world.population.seconds + 0.1)
		if tick == 59:
			for id: String in ["nerva", "octavia"]:
				first_hand[id] = _work_hand(residents[id].get_node("Figure"))
	for id: String in ["nerva", "octavia"]:
		var actor := residents[id] as CharacterBody3D
		var figure: Node3D = actor.get_node("Figure")
		var world_point: Vector3 = Layout.resident(id).at
		var gap := Vector2(actor.position.x - world_point.x, actor.position.z - world_point.z).length()
		_check(gap < 0.15 and figure.speed < 0.08 and figure.clip == "work", id + " performs the real standing work animation at the original station")
		var facing := -actor.global_transform.basis.z
		_check(facing.dot(Vector3.LEFT) > 0.8, id + " faces the authored bench/counter instead of posing toward no task")
		var before: Vector3 = first_hand[id]
		var now := _work_hand(figure)
		_check(before.is_finite() and now.is_finite() and before.distance_to(now) > 0.008, id + " visibly moves its actual working hand at the station")
	_check(residents.size() == original_count and people.keys() == original_roster and Behavior.validate(model.data).is_empty(), "Rain activity requires no new resident IDs, state schema or save migration")
	await _greeting(world, residents.flavia, people.flavia)
	world.free()
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("VALDORA_WORKPLACE_WEATHER_RESULT failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _roof_at(actor: CharacterBody3D, workplace: String) -> bool:
	var from := actor.global_position + Vector3.UP * 1.65
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 6.0, 1, [actor.get_rid()])
	ray.hit_back_faces = true
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	var collider := hit.get("collider") as Node
	while is_instance_valid(collider):
		if str(collider.get_meta("workplace_id", "")) == workplace:
			return true
		collider = collider.get_parent()
	return false


func _work_hand(figure: Node3D) -> Vector3:
	var rig: Skeleton3D = figure._motion.skeleton
	var index := rig.find_bone("Hand_R") if rig != null else -1
	return rig.get_bone_global_pose(index).origin if index >= 0 else Vector3.INF


func _greeting(world: World, actress: CharacterBody3D, intention: Dictionary) -> void:
	var player := world.get_node("Player") as CharacterBody3D
	var boy := player.get_node("Figure") as Person
	var figure := actress.get_node("Figure") as Person
	var foot := actress.global_position
	var target := Vector3.INF
	for offset: Vector3 in [Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]:
		if world.npc_sight_clear(foot, foot + offset * 2.0):
			target = foot + offset * 2.0
			break
	_check(target.is_finite(), "Flavia has one real unobstructed greeting side in Valdora")
	if not target.is_finite():
		return
	player.global_position = target + Vector3.UP * 0.9
	world.population.update_nearby(player.global_position, true)
	intention.activity = "greet"
	intention.reason = "friendly"
	intention.partner = "player"
	for tick: int in 8:
		await physics_frame
		world.population.advance_to(world.population.seconds + 0.1)
	_check(figure._social_focus.target() == boy and figure.clip == "talk", "Flavia looks at the real boy while greeting him")
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.65, 2.2, 0.65)
	shape.shape = box
	wall.add_child(shape)
	wall.position = (target + foot) * 0.5 + Vector3.UP
	world.add_child(wall)
	await physics_frame
	await physics_frame
	world.population.advance_to(world.population.seconds + 0.1)
	_check(not world.npc_sight_clear(foot, target) and figure._social_focus.target() == null and figure.clip != "talk",
		"A real occluder immediately releases greeting gaze and speech")
	wall.queue_free()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
