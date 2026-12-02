extends SceneTree
## An unchanged older save drives two real residents on their authored routes.

const Model := preload("res://scripts/domain/world_model.gd")
const World := preload("res://scripts/world/game_world.gd")
const Behavior := preload("res://scripts/domain/npc_behavior.gd")
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const Weather := preload("res://scripts/domain/local_weather.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const IDS := ["gaius", "sabina"]

var failures: PackedStringArray


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var save_path := "user://valdora-trade-routines-control.json"
	var write_control := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--control="):
			save_path = arg.trim_prefix("--control=")
		if arg == "--write-control":
			write_control = true
	if write_control or not FileAccess.file_exists(save_path):
		var before := Model.new()
		before.new_game("italia", true, true)
		for id: String in IDS:
			var data: Dictionary = before.data.village.behavior.people[id]
			var item := Layout.resident(id)
			var start: Vector3 = item.at
			var first: Vector3 = item.route[0]
			var point := start.move_toward(first, 0.4)
			data.position = [point.x, point.y, point.z]
			data.route_distance = 0.4
			data.route_direction = -1
		var saved := before.save_game(save_path)
		if not saved.ok:
			printerr("Could not write control save")
			quit(1)
			return
	var checksum := FileAccess.get_sha256(save_path)
	var model := Model.new()
	if not model.load_game(save_path).ok:
		printerr("Could not read the previous save")
		quit(1)
		return
	var people: Dictionary = model.data.village.behavior.people
	var roster := people.keys()
	_check(roster.size() == 44 and IDS.all(func(id: String) -> bool: return people.has(id)), "The expanded roster retains both unchanged former resident IDs")
	for id: String in IDS:
		_check(is_equal_approx(float(people[id].route_distance), 0.4) and people[id].route_direction == -1, "The saved route position and direction survive on " + id)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	world.village_life_world.set_physics_process(false)
	await physics_frame
	await physics_frame
	var autumn := Calendar.to_jdn(-58, 9, 1)
	var day := -1
	for offset: int in 60:
		if float(Weather.sample(Calendar.new_clock(autumn + offset, 9 * 3600 + 1800), "italia", 0).rain) < 0.35 \
				and float(Weather.sample(Calendar.new_clock(autumn + offset, 14 * 3600 + 1800), "italia", 0).rain) < 0.35:
			day = autumn + offset
			break
	_check(day >= 0, "A genuine dry morning and afternoon exist on the real autumn calendar")
	if day < 0:
		quit(1)
		return
	_decide_clock(model.data, day, 9 * 3600 + 1800)
	_check(Behavior.view(model.data, "gaius").activity == "errand", "Gaius carries out the pottery errand in the morning")
	_check(Behavior.view(model.data, "sabina").activity == "work", "Sabina still tends the original cloth stand in the morning")
	var before := _distances(world)
	await _step(world, model.data, 130)
	var morning := _distances(world)
	_check(morning.gaius - before.gaius > 3.0 and absf(morning.sabina - before.sabina) < 1.0,
		"Morning travel is performed only by Gaius's real body along his own corridor")
	_decide_clock(model.data, day, 14 * 3600 + 1800)
	_check(Behavior.view(model.data, "gaius").activity == "work", "Gaius returns to the pottery yard after the morning errand")
	_check(Behavior.view(model.data, "sabina").activity == "errand", "Sabina leaves the cloth stand for her own afternoon errand")
	await _step(world, model.data, 130)
	var afternoon := _distances(world)
	_check(afternoon.sabina - morning.sabina > 3.0 and morning.gaius - afternoon.gaius > 2.0,
		"Sabina walks the eastern corridor while Gaius physically retraces his own route")
	_check(FileAccess.get_sha256(save_path) == checksum and people.keys() == roster and Behavior.validate(model.data).is_empty(),
		"Different timings and tasks add no save fields, rename no people, and never write back the old file")
	print("VALDORA_TRADE_ROUTES before=", before, " morning=", morning, " afternoon=", afternoon, " save_sha256=", checksum)
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("VALDORA_TRADE_ROUTINES_RESULT failures=", failures.size())
	world.free()
	quit(0 if failures.is_empty() else 1)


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


func _distances(world: World) -> Dictionary:
	var observed: Dictionary = world.population.behavior_observations()
	return {"gaius": float(observed.gaius.route_distance), "sabina": float(observed.sabina.route_distance)}


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
