extends SceneTree
## The film changes only the visibility of the existing Valdora vegetation.
const Director := preload("res://scripts/cinematic/opening_director.gd")

class VillageFixture extends Node3D:
	var vegetation := Node3D.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := VillageFixture.new()
	root.add_child(world)
	world.add_child(world.vegetation)
	var director := Director.new()
	root.add_child(director)
	director._world = world
	var problems: PackedStringArray = []
	var checks := 0
	for was_visible: bool in [true, false]:
		world.vegetation.visible = was_visible
		director.active = true
		for shot: String in ["aquileia_detail", "legions_rain", "caesar_orders", "labienus_orders", "legions_depart"]:
			director.shot_id = shot
			director._apply_grade(1.0)
			checks += 1
			if world.vegetation.visible:
				problems.append("Valdora plants leaked into " + shot)
		director.shot_id = "player"
		director._apply_grade(1.0)
		checks += 1
		if world.vegetation.visible != was_visible:
			problems.append("Player handoff did not restore original visibility")
		director.shot_id = "legions_rain"
		director._apply_grade(1.0)
		director.finish()
		checks += 1
		if world.vegetation.visible != was_visible:
			problems.append("Closing the film did not restore original visibility")
		director._apply_grade(1.0)
		checks += 1
		if world.vegetation.visible != was_visible:
			problems.append("Inactive director changed vegetation")
	print("I00_VEGETATION ", JSON.stringify({"checks": checks, "failures": problems}))
	director.queue_free()
	world.queue_free()
	await process_frame
	quit(0 if problems.is_empty() else 1)
