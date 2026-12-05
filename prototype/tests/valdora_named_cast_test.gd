extends SceneTree
## The live Valdora population must never put a legacy boy on an unrelated ID.
const Person := preload("res://scripts/visuals/village_person.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Registry := preload("res://scripts/visuals/meshy_character_registry.gd")
const Village := preload("res://scripts/world/village_life_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _run() -> void:
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var village := Village.new()
	root.add_child(village)
	village.set_physics_process(false)
	var before: Dictionary = model.data.duplicate(true)
	village.sync_state(model.data, "balanced")
	var seen := {}
	for id: String in village.actors:
		var figure: Person = village.actors[id].get_node("Figure")
		if is_instance_valid(figure.body):
			_check(Cast.accepts(id, figure.active_model_path), id + " uses its own body")
			_check(not seen.has(figure.active_model_path), id + " has no duplicate body")
			seen[figure.active_model_path] = true
		else:
			_check(not Cast.complete(id), id + " has no approved installed model")
	if OS.get_environment("IMPERATHEN_REQUIRE_VALDORA_CAST") == "1":
		_check(seen.size() >= 5, "real exact named Valdora population")
	for role: String in ["player", "resident", "mentor", "enemy", "recruit"]:
		var figure := Person.new()
		root.add_child(figure)
		figure.configure(role, "italia", 12)
		for tier in 4:
			figure._reload(tier)
			_check(not is_instance_valid(figure.body) and figure.active_model_path.is_empty(),
				role + " without an assigned child at tier " + str(tier))
		figure.free()
	var player := Person.new()
	root.add_child(player)
	player.configure("player", "italia", 12)
	for outfit: String in ["civil", "armoured"]:
		if Person.youth_outfit_installed(outfit):
			_check(player.configure_meshy_youth(true, outfit), outfit + " exact youth activates on a fresh node")
			for tier in 4:
				player._reload(tier)
				_check(is_instance_valid(player.body) and player.active_model_path == player.youth_path(tier), outfit + " exact youth LOD " + str(tier))
			# An imported resource may exist but fail to instantiate as a body.
			# Exercise the second fallback edge without changing any asset files.
			var invalid := PackedScene.new()
			var wrong_root := Node.new()
			invalid.pack(wrong_root)
			wrong_root.free()
			var bad_tier := player.youth_path(0)
			Person.scenes[bad_tier] = invalid
			var existing: Node3D = player.body
			player._reload(0)
			_check(player.body == existing and player.active_model_path == player.youth_path(3), outfit + " broken tier keeps the same working original")
	player.configure_meshy_youth(false)
	_check(not is_instance_valid(player.body) and player.active_model_path.is_empty(), "removing the named original does not restore a legacy boy")
	player.free()
	var marcus := Person.new()
	root.add_child(marcus)
	marcus.configure("companion", "italia", 12)
	for tier in 4:
		marcus._reload(tier)
		_check(marcus.active_model_path == (Registry.PATH % [Registry.YOUTH_FRIEND, tier] if Registry.youth_friend_installed() else ""),
			"Marcus keeps his individual village identity or is withheld, tier " + str(tier))
	marcus.free()
	_check(model.data == before, "no mutation of the story or save")
	village.free()
	print("VALDORA_NAMED_CAST_PASS" if failures == 0 else "VALDORA_NAMED_CAST_FAIL", " checks=", checks, " failures=", failures, " visible_named=", seen.size())
	quit(0 if failures == 0 else 1)
