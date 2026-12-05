extends SceneTree
## Domain contract for the optional bread loop and real migration/save path.
const Model := preload("res://scripts/domain/world_model.gd")
const Survival := preload("res://scripts/domain/player_survival.gd")
const Farm := preload("res://scripts/domain/valdora_farm.gd")
const FIXTURES := "res://tests/fixtures/mission_bridge_data/"
const FILE := "user://valdora_farm_test.json"
const SPOTS := {"plot_east":Vector3(12.5, 1.35, -14.1), "thresh":Vector3(12.5, 1.35, -11.3), "winnow":Vector3(15.6, 1.35, -11.3), "mill":Vector3(15.6, 1.35, -7.7), "oven":Vector3(12.2, 1.35, -7.7)}
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", label)

func _old_save(model: Model, name: String) -> bool:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(FIXTURES + name + ".json"))
	file.close()
	return bool(model.load_game(FILE).ok)

func _work(model: Model, station: String, verb: String, key := "") -> Dictionary:
	model.set_player_position(SPOTS[station])
	return model.execute("farm_work", {"station":station,"verb":verb}, key)

func _run() -> void:
	var model := Model.new()
	_check(_old_save(model, "handoff_i02_correct_v5"), "Actual pre-I03 fixture loads")
	_check(not _work(model, "plot_east", "prepare").ok and not model.data.world_state.has("farm"), "I01–03 own their original objects and are not bypassed")
	_check(_old_save(model, "handoff_i08_report_v5"), "Actual post-I03 fixture loads")
	_check(not model.data.world_state.has("farm") and Survival.available(model.data), "Old save does not get free goods on migration")
	var quest: Dictionary = model.data.village.childhood.duplicate(true)
	var stock: Dictionary = model.data.resources.duplicate(true)
	model.set_player_position(Vector3(-25, 1.35, 29))
	_check(not model.execute("farm_work", {"station":"plot_east","verb":"prepare"}).ok, "No work available away from the station")
	var started := _work(model, "plot_east", "prepare")
	_check(started.ok, "Prepare a plot on the old save: " + str(started.message))
	if not started.ok:
		quit(1)
		return
	_check(_work(model, "plot_east", "sow", "sow_a").ok and model.data.world_state.farm.seed == 1, "A real reserve unit covers sowing, without money")
	_check(_work(model, "plot_east", "sow", "sow_a").ok and model.data.world_state.farm.seed == 1, "Idempotent replay never spends a second seed")
	_check(not _work(model, "plot_east", "sow").ok and not _work(model, "plot_east", "harvest").ok, "Occupied plot and immature crop cannot be exploited")
	_check(not _work(model, "oven", "knead").ok and not _work(model, "mill", "grind").ok, "No skipping production inputs")
	_check(not _work(model, "plot_east", "weed").ok, "Crop must actually emerge before care")
	model.advance(18.0)
	_check(_work(model, "plot_east", "weed").ok and not _work(model, "plot_east", "weed").ok, "Emergence and one effective care pass")
	var growing: Dictionary = model.data.world_state.farm.duplicate(true)
	_check(model.save_game(FILE).ok, "Save crops partway through growth")
	var resumed := Model.new()
	_check(resumed.load_game(FILE).ok and resumed.data.world_state.farm == growing, "Round-trip preserves ownership, timestamps and stage")
	model = resumed
	_check(not _work(model, "plot_east", "harvest").ok, "Care is not maturity")
	# Free play on the world clock (ba67a750) is the same active time that
	# world_seconds already counts; the field must not count it a second time.
	var field_now := Farm._now(model.data)
	var had_roaming: bool = model.data.world_state.has("roaming_seconds")
	var roaming := float(model.data.world_state.get("roaming_seconds", 0.0))
	model.data.world_state.roaming_seconds = roaming + 240.0
	_check(Farm._now(model.data) == field_now, "Free-play time on the world clock does not ripen wheat a second time")
	if had_roaming:
		model.data.world_state.roaming_seconds = roaming
	else:
		model.data.world_state.erase("roaming_seconds")
	model.advance(31.0)
	_check(_work(model, "plot_east", "harvest").ok and model.data.world_state.farm.sheaves == 2, "Mature wheat changes plot and yield once")
	_check(not _work(model, "plot_east", "harvest").ok, "No repeated harvest")
	_check(_work(model, "thresh", "thresh").ok and model.data.world_state.farm.sheaves == 0 and model.data.world_state.farm.unwinnowed == 3, "Thresh actually consumes ears and creates grain with chaff")
	_check(_work(model, "winnow", "winnow").ok and model.data.world_state.farm.unwinnowed == 0 and model.data.world_state.farm.kernels == 2 and model.data.world_state.farm.seed == 2, "Winnowing and coarse sieve separate clean grain and next seed")
	_check(_work(model, "mill", "grind").ok and model.data.world_state.farm.kernels == 0 and model.data.world_state.farm.flour == 2, "Hand mill uses cleaned grain only")
	_check(_work(model, "oven", "knead").ok and model.data.world_state.farm.dough == 2 and model.data.world_state.farm.flour == 0, "Kneading actually converts the flour")
	_check(_work(model, "oven", "fire").ok and not _work(model, "oven", "collect").ok, "Loaded oven cannot deliver cold dough as bread")
	model.advance(14.0)
	_check(_work(model, "oven", "collect").ok and model.data.world_state.farm.bread == 2 and model.data.world_state.farm.dough == 0, "Mature oven batch yields portable bread portions")
	_check(not _work(model, "oven", "collect").ok, "No duplicating bread from a cleared oven")
	model.set_player_position(Vector3(0, 1.35, 10))
	Survival.state(model.data).food = 45.0
	var meal := model.execute("farm_eat", {}, "meal_a")
	_check(meal.ok and model.data.world_state.farm.bread == 1 and Survival.state(model.data).food == 70.0, "Bread is portable and nourishes via existing survival meter: " + str(meal))
	_check(model.execute("farm_eat", {}, "meal_a").ok and model.data.world_state.farm.bread == 1 and Survival.state(model.data).food == 70.0, "Eating command replay spends bread only once")
	_check(model.data.village.childhood.carried == quest.carried and model.data.village.childhood.completed == quest.completed and model.data.resources == stock, "Field ledger cannot duplicate quest parcels or draw from campaign stockpiles")
	model.data.world_state.farm.seed = 9999
	_check(not model.save_game(FILE).ok, "Corrupt farm inventory does not persist")
	print("VALDORA_FARM_RESULT checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
