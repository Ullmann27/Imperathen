extends SceneTree
## Native population, compatible save loading, and different physical routes.

const Model := preload("res://scripts/domain/world_model.gd")
const World := preload("res://scripts/world/game_world.gd")
const Behavior := preload("res://scripts/domain/npc_behavior.gd")
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const Weather := preload("res://scripts/domain/local_weather.gd")
const Registry := preload("res://scripts/domain/person_registry.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const IDS := ["terentia", "licinia"]
var failures: PackedStringArray


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var fresh := Model.new()
	fresh.new_game("italia", true, true)
	var old_save := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--control="):
			old_save = arg.trim_prefix("--control=")
	if old_save.is_empty():
		old_save = "user://valdora-members-old-layout.json"
		var legacy := fresh.data.duplicate(true)
		for id: String in IDS:
			legacy.village.behavior.people.erase(id)
		_write(old_save, legacy)
	var previous_digest := FileAccess.get_sha256(old_save)
	var envelope := JSON.parse_string(FileAccess.get_file_as_string(old_save)) as Dictionary
	var legacy := JSON.parse_string(envelope.payload) as Dictionary
	var loaded := Model.new()
	if not _check(loaded.load_game(old_save).ok, "The prior native save can be loaded"):
		_finish()
		return
	var residents: Dictionary = loaded.data.village.behavior.people
	var original: Dictionary = legacy.village.behavior.people
	var expected := original.keys()
	expected.append_array(IDS)
	_check(residents.size() == 44 and expected.all(func(id: String) -> bool: return residents.has(id)), "Two new household roles extend the previous exact 42 records")
	var prior_equal := true
	for id: String in original:
		prior_equal = prior_equal and _same(residents[id], original[id])
	_check(prior_equal and FileAccess.get_sha256(old_save) == previous_digest, "Every old resident record and the old save bytes remain unchanged")
	var corrupt := legacy.duplicate(true)
	corrupt.village.behavior.people.erase("gaius")
	var broken := "user://valdora-members-corrupt-layout.json"
	_write(broken, corrupt)
	_check(not loaded.load_game(broken).ok and loaded.data.village.behavior.people == residents, "A missing pre-existing resident is rejected, not repaired or installed")
	if residents.has("terentia"):
		var partial := legacy.duplicate(true)
		partial.village.behavior.people.terentia = residents.terentia
		var incomplete := "user://valdora-members-incomplete-additions.json"
		_write(incomplete, partial)
		_check(not loaded.load_game(incomplete).ok and loaded.data.village.behavior.people == residents,
			"A partially amended old roster cannot be mistaken for either valid layout")
	var roundtrip := "user://valdora-members-after-migration.json"
	var restored := Model.new()
	_check(loaded.save_game(roundtrip).ok and restored.load_game(roundtrip).ok and _same(restored.data.village.behavior.people, residents),
		"A normal save after migration reopens with the same 44 records and no extra additions")
	var world := World.new()
	root.add_child(world)
	world.setup(loaded.data)
	world.set_active(true)
	world.set_physics_process(false)
	world.village_life_world.set_physics_process(false)
	await physics_frame
	await physics_frame
	_check(world.population.actors.size() + world.village_life_world.actors.size() == 43, "Valdora has 43 actual resident bodies")
	if not _check(IDS.all(func(id: String) -> bool: return world.population.actors.has(id)), "Both additional household members have their own scene bodies"):
		world.free()
		_finish()
		return
	var figures: Array[Node3D] = []
	for id: String in IDS:
		var body := world.population.actors[id] as CharacterBody3D
		var figure := body.get_node("Figure") as Node3D
		figures.append(figure)
		_check(body.visible and body.collision_layer == 8 and figure._motion.available and Registry.collect(loaded.data).people.has("vil:" + id),
			id + " is a visible animated resident with a unique persistent identity and real collision")
		_check(_clear_corridor(world, Layout.resident(id)), id + " has a clear native route from start to finish")
	_check(figures[0].identity != figures[1].identity, "The two inhabitants have distinct native figure instances")
	var start := _routes(world)
	var day := _dry_day()
	_check(day >= 0, "Both selected times use dry native weather")
	if day < 0:
		world.free()
		_finish()
		return
	_decide_clock(loaded.data, day, 10 * 3600 + 1800)
	_check(Behavior.view(loaded.data, "terentia").activity == "errand" and Behavior.view(loaded.data, "licinia").activity == "work",
		"Terentia makes a pottery delivery while Licinia works at her weaving station")
	await _step(world, loaded.data, 90)
	var morning := _routes(world)
	_check(morning.terentia - start.terentia > 1.0 and absf(morning.licinia - start.licinia) < 0.3, "The mornings leave the two colliding bodies on genuinely different tasks")
	_check(figures[1].clip == "work" and figures[1].speed < 0.08, "Licinia shows the real standing work clip at her own station")
	_decide_clock(loaded.data, day, 15 * 3600 + 1800)
	_check(Behavior.view(loaded.data, "terentia").activity == "work" and Behavior.view(loaded.data, "licinia").activity == "errand",
		"Licinia takes the south road in the afternoon while Terentia works at the pots")
	await _step(world, loaded.data, 90)
	var afternoon := _routes(world)
	_check(afternoon.licinia - morning.licinia > 2.0 and morning.terentia - afternoon.terentia > 1.0, "The two bodies take different real paths without teleporting")
	_check(figures[0].clip == "work" and figures[0].speed < 0.08, "Terentia shows the real standing work clip after returning")
	print("VALDORA_HOUSEHOLD_ROUTES before=", start, " morning=", morning, " afternoon=", afternoon, " old_save_sha256=", previous_digest)
	world.free()
	_finish()


func _write(path: String, data: Dictionary) -> void:
	var json := JSON.stringify(data, "", true, true)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format": Model.SAVE_FORMAT, "format_version": 1, "payload": json, "sha256": json.sha256_text()}))
	file.close()


func _dry_day() -> int:
	var start := Calendar.to_jdn(-58, 9, 1)
	for offset: int in 60:
		if float(Weather.sample(Calendar.new_clock(start + offset, 10 * 3600 + 1800), "italia", 0).rain) < 0.35 \
				and float(Weather.sample(Calendar.new_clock(start + offset, 15 * 3600 + 1800), "italia", 0).rain) < 0.35:
			return start + offset
	return -1


func _decide_clock(data: Dictionary, day: int, second: int) -> void:
	data.calendar.clock = Calendar.new_clock(day, second)
	for id: String in IDS:
		var person: Dictionary = data.village.behavior.people[id]
		person.fatigue = 5.0
		person.social_need = 7.0
		person.next_decision = data.village.behavior.seconds
	data.world_seconds = float(data.world_seconds) + 0.5
	Behavior.advance(data, 0.5)
	for id: String in data.village.behavior.people:
		if id not in IDS:
			data.village.behavior.people[id].activity = "rest"
			data.village.behavior.people[id].reason = "tired"


func _step(world: World, data: Dictionary, ticks: int) -> void:
	world.population.sync_behavior(data)
	for tick: int in ticks:
		await physics_frame
		world.population.advance_to(world.population.seconds + 0.1)


func _routes(world: World) -> Dictionary:
	var observed: Dictionary = world.population.behavior_observations()
	return {"terentia": float(observed.terentia.route_distance), "licinia": float(observed.licinia.route_distance)}


func _clear_corridor(world: World, item: Dictionary) -> bool:
	var points: Array = [item.at]
	points.append_array(item.route)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.70
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.margin = 0.015
	var space := world.get_world_3d().direct_space_state
	for i: int in points.size() - 1:
		var start: Vector3 = points[i]
		var end: Vector3 = points[i + 1]
		var steps := maxi(1, ceili(start.distance_to(end) / 0.45))
		for step: int in steps + 1:
			query.transform = Transform3D(Basis.IDENTITY, start.lerp(end, float(step) / steps) + Vector3.UP * 1.02)
			if not space.intersect_shape(query, 1).is_empty():
				return false
	return true


func _check(ok: bool, label: String) -> bool:
	if not ok:
		failures.append(label)
	return ok


func _same(left: Variant, right: Variant) -> bool:
	if typeof(left) in [TYPE_FLOAT, TYPE_INT] and typeof(right) in [TYPE_FLOAT, TYPE_INT]:
		return float(left) == float(right)
	if left is Dictionary and right is Dictionary:
		if left.size() != right.size():
			return false
		for key: String in left:
			if not right.has(key) or not _same(left[key], right[key]):
				return false
		return true
	if left is Array and right is Array:
		if left.size() != right.size():
			return false
		for index: int in left.size():
			if not _same(left[index], right[index]):
				return false
		return true
	return left == right


func _finish() -> void:
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("VALDORA_HOUSEHOLD_MEMBERS_RESULT failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
