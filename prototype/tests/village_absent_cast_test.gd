extends SceneTree
## In the played village a resident without a figure of their own is absent,
## not unseen: no body in the way, no name over empty ground, nobody to talk
## to and nobody for a neighbour to turn to. Development worlds keep everyone.
##
## Runs with whatever figures are installed. Without the private figures every
## resident is absent while the rule is on; that is the rule, not a failure.
## This checks presence and collision, not how the village looks.

const World = preload("res://scripts/world/game_world.gd")
const Model = preload("res://scripts/domain/world_model.gd")
const Layout = preload("res://scripts/world/village/village_layout.gd")
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _everyone(world: Node) -> Dictionary:
	var result := {}
	for source: Dictionary in [world.population.actors, world.village_life_world.actors]:
		for id: String in source:
			result[id] = source[id]
	return result


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	await process_frame
	var people := _everyone(world)
	_check(people.size() >= 40, "The village holds its residents (%d)" % people.size())
	var with_figure := 0
	for id: String in people:
		var actor: CollisionObject3D = people[id]
		_check(actor.visible and actor.collision_layer == Layout.CITIZEN_LAYER, "A development world keeps %s" % id)
		if actor.get_node("Figure").shown():
			with_figure += 1

	world.set_withhold_unseen(true)
	await process_frame
	var absent := 0
	for id: String in people:
		var actor: CollisionObject3D = people[id]
		var seen: bool = actor.get_node("Figure").shown()
		_check(actor.visible == seen, "%s is %s" % [id, "there" if seen else "absent"])
		if seen:
			_check(actor.collision_layer == Layout.CITIZEN_LAYER, "%s stands in the way like anybody" % id)
			continue
		absent += 1
		_check(actor.collision_layer == 0, "Nothing unseen of %s stands in the way" % id)
		_check(not (actor.get_node("Nameplate") as Label3D).visible, "No name hangs where %s would stand" % id)
		var at: Vector3 = actor.global_position
		_check(world.village_life_world.nearest(at + Vector3(0.6, 0.0, 0.4)) != id and world.population.nearest_npc(at + Vector3(0.6, 0.0, 0.4), 3.2) != id,
			"Nobody is offered a talk with absent %s" % id)
		_check(world.village_life_world._physical_partner(id) == null or not world.village_life_world.actors.has(id) and not world.population.actors[id].visible,
			"No neighbour turns to absent %s" % id)
	_check(absent == people.size() - with_figure, "Exactly the residents without a figure are absent (%d of %d)" % [absent, people.size()])
	for id: String in world.village_figures():
		_check((people[id] as Node3D).get_node("Figure").shown(), "Only people who can be seen take part in talks: %s" % id)

	# The rule survives a new look at the state and can be lifted again.
	world.sync_state(model.data)
	await process_frame
	var still := 0
	for id: String in people:
		if not (people[id] as Node3D).visible:
			still += 1
	_check(still == absent, "A fresh sync keeps the absent absent (%d)" % still)
	world.set_withhold_unseen(false)
	world.sync_state(model.data)
	await process_frame
	var back := 0
	for id: String in people:
		if (people[id] as Node3D).visible and (people[id] as CollisionObject3D).collision_layer == Layout.CITIZEN_LAYER:
			back += 1
	_check(back == people.size(), "Without the rule everyone is back (%d of %d)" % [back, people.size()])

	print("VILLAGE_ABSENT_CAST_RESULT checks=%d failures=%d residents=%d with_figure=%d absent=%d" % [checks, failures.size(), people.size(), with_figure, absent])
	print("VILLAGE_ABSENT_CAST_PASS" if failures.is_empty() else "VILLAGE_ABSENT_CAST_FAIL")
	world.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
