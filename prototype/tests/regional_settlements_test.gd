extends SceneTree
const Places := preload("res://scripts/world/land/regional_settlements.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _run() -> void:
	var world := Places.new()
	root.add_child(world)
	for id: String in Places.Roman.IDS:
		var p: Vector2 = world.places[id].center
		var at := Vector3(p.x,0,p.y)
		world.follow(at,12)
		var near: Node3D = world.residents[id]
		var shapes := near.find_children("*","CollisionShape3D",true,false).size()
		check(shapes >= 8 and near.find_children("*","CharacterBody3D",true,false).is_empty(),id+" solid architecture but no actor proxy")
		world.follow(at,17.5)
		check(world.residents[id] == near,id+" no rebuild within working hours")
		world.follow(at,22)
		check(world.residents[id].find_children("*","CollisionShape3D",true,false).size() < shapes,id+" no invisible daytime equipment overnight")
		world.follow(at+Vector3.RIGHT*151,12)
		check(world.residents[id].lod == 1 and world.residents[id].find_children("*","CollisionShape3D",true,false).is_empty(),id+" no remote collision")
		world.follow(at+Vector3.RIGHT*601,12)
		check(world.residents[id].lod == 2 and world.residents[id].get_child_count() in [2,3],id+" batched distant roofline")
		world.follow(at+Vector3.RIGHT*3001,12)
		check(not world.residents.has(id),id+" distant site unloaded")
	world.free()
	print("REGIONAL_SETTLEMENTS_RESULT failures=",failures)
	quit(1 if failures else 0)
