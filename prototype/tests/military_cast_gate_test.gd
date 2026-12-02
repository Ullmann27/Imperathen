extends SceneTree
## Verifies both tactical representations and the production city encounter fail
## closed without changing their simulation, roster, or source motion clocks.

const Soldier := preload("res://scripts/visuals/soldier_visual.gd")
const Valley := preload("res://scripts/tactics/valley_scene.gd")
const TribalSoldier := preload("res://scripts/visuals/valley_tribal_soldier.gd")
const Far := preload("res://scripts/visuals/far_ranks.gd")
const WatchPatrol := preload("res://scripts/world/city_watch_patrol.gd")

class Host extends Node3D:
	var notice := ""
	func _market_message(value: String) -> void:
		notice = value

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(not Soldier.has_admitted_formation_cast(), "Battle unavailable without an admitted roster")
	for role: String in Soldier.ROLES:
		var actor := Soldier.new()
		root.add_child(actor)
		actor.configure(role, 2)
		for detail in [0, 1, 2, 1, 0]:
			actor.set_detail(detail)
			_check(Soldier._scene(role, detail) == null and actor.get_child_count() == 0 and actor.player == null, "No body or animation instantiation for %s tier %d" % [role, detail])
		_check(Soldier.far_mesh(role) == null, "No fallback silhouette for " + role)
		_check(absf(Soldier.clip_length(role, "attack") - 0.8) < 0.000001 and absf(Soldier.clip_length(role, "death") - 1.2) < 0.000001, "Archived simulation timing is retained for " + role)
		actor.free()
	var tribal := TribalSoldier.new()
	tribal.family = "forest_swordsman"
	root.add_child(tribal)
	_check(tribal.get_child_count() == 0, "Subclass cannot bypass the production cast guard")
	tribal.free()
	var far := Far.new()
	root.add_child(far)
	far.sync({"officer": [Transform3D.IDENTITY], "forest_swordsman": [Transform3D.IDENTITY]})
	_check(far.get_child_count() == 0, "Neither Roman nor Tribal far bypass creates bodies")
	far.free()
	var valley := Valley.new()
	var old := JSON.stringify(valley.model.snapshot())
	root.add_child(valley)
	await process_frame
	_check(valley.actors.is_empty() and not valley.is_processing() and valley.get_child_count() == 0, "Direct Valley entry fails closed without an invisible battle")
	_check(JSON.stringify(valley.model.snapshot()) == old, "Blocked representation consumes no battle step or stored orders")
	valley.free()
	var city := Host.new()
	var watch := WatchPatrol.new()
	root.add_child(city)
	city.add_child(watch)
	_check(not watch.setup(city, null, null) and city.notice.contains("nicht verfügbar"), "City watch is explicitly unavailable rather than an invisible obstacle")
	_check(watch.bodies.is_empty() and watch.find_children("*", "CollisionObject3D", true, false).is_empty(), "Unavailable watch creates no collision or combat actor")
	city.free()
	print("MILITARY_CAST_GATE ", checks - failures, "/", checks)
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", label)
