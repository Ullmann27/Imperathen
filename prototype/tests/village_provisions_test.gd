extends SceneTree
## Cassia sells rations from her table: the one purchase in Valdora that asks
## for no office and no age, so a child who has earned a denarius can spend it.
##
## Everything goes through the real WorldModel: the refusals (not introduced,
## too far away, no money, danger), the purchase, the books it has to balance
## and a save and load afterwards. This does not check the stall in the picture.

const WorldModel = preload("res://scripts/domain/world_model.gd")
const Life = preload("res://scripts/story/village_life.gd")
var checks := 0
var failures: Array[String] = []
var directory := "user://village_provisions_%s" % Time.get_ticks_usec()


func _initialize() -> void:
	_child_without_money()
	_child_with_money()
	_adult_village()
	_cleanup()
	print("VILLAGE_PROVISIONS_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("VILLAGE_PROVISIONS_PASS" if failures.is_empty() else "VILLAGE_PROVISIONS_FAIL")
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _near(model, id: String, offset := Vector2(0.8, 0.6)) -> void:
	var at: Vector2 = Life.actor_position(model.data, id) + offset
	model.set_player_position(Vector3(at.x, 1.0, at.y))


func _offer(model) -> Dictionary:
	for choice: Dictionary in Life.dialogue(model.data, "cassia").get("choices", []):
		if choice.get("command", "") == "village_buy_provisions":
			return choice
	return {}


func _buy(model) -> Dictionary:
	return model.execute("village_buy_provisions", {})


## The new life as the game starts it: a child with no money.
func _child_without_money() -> void:
	var model = WorldModel.new()
	model.new_game("italia", true, true, false, true)
	_near(model, "cassia")
	_check(_offer(model).is_empty(), "Before the introduction nothing is offered for sale")
	var early: Dictionary = _buy(model)
	_check(not early.ok and "vor" in str(early.message), "A stranger is asked to introduce himself first: " + str(early.message))
	_check(model.execute("village_talk", {"npc_id":"cassia", "choice":"meet"}).ok, "The child meets Cassia")
	var offer := _offer(model)
	_check(not offer.is_empty() and not offer.enabled and "Denar" in str(offer.reason), "Without money the offer is shown and says what it costs: " + str(offer.get("reason", "")))
	var before := JSON.stringify(model.data.resources)
	var refused: Dictionary = _buy(model)
	_check(not refused.ok and JSON.stringify(model.data.resources) == before, "Without money nothing changes hands")
	_check(model._validate_state(model.data).is_empty(), "The world stays valid: " + model._validate_state(model.data))


## A development world carries its named fund, so the purchase itself can be
## followed without playing the errands that earn the first denarius.
func _child_with_money() -> void:
	var model = WorldModel.new()
	model.new_game("italia", true, true)
	_near(model, "cassia")
	_check(model.execute("village_talk", {"npc_id":"cassia", "choice":"meet"}).ok, "The child meets Cassia")
	var money := int(model.data.resources.denarii)
	var grain := int(model.data.resources.grain)
	var till := int(model.data.village.economy.stocks.merchant_denarii)
	_near(model, "cassia", Vector2(Life.RANGE + 1.5, 0.0))
	var far: Dictionary = _buy(model)
	_check(not far.ok and int(model.data.resources.denarii) == money, "From across the square nothing is sold: " + str(far.message))
	_check(not bool(_offer(model).get("enabled", true)), "From across the square the offer is held")
	_near(model, "cassia")
	_check(bool(_offer(model).get("enabled", false)), "At the stall with money the offer is open")
	var bought: Dictionary = _buy(model)
	_check(bought.ok, "The purchase goes through: " + str(bought.message))
	_check(int(model.data.resources.denarii) == money - Life.PROVISION_PRICE and int(model.data.resources.grain) == grain + Life.PROVISION_GRAIN,
		"One price paid, the rations received (%d denarii, %d rations)" % [int(model.data.resources.denarii), int(model.data.resources.grain)])
	_check(int(model.data.village.economy.stocks.merchant_denarii) == till + Life.PROVISION_PRICE, "The coin is in Cassia's till")
	_check(model._validate_state(model.data).is_empty(), "The books balance after the purchase: " + model._validate_state(model.data))
	_check(_buy(model).ok and _buy(model).ok, "She sells again while the money lasts")
	_check(int(model.data.resources.denarii) == money - 3 * Life.PROVISION_PRICE and int(model.data.resources.grain) == grain + 3 * Life.PROVISION_GRAIN, "Three purchases add up exactly")
	var path := directory.path_join("bought.json")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	_check(model.save_game(path).ok, "The world saves after shopping")
	var loaded = WorldModel.new()
	var result: Dictionary = loaded.load_game(path)
	_check(result.ok, "The saved world loads: " + str(result.get("message", "")))
	if result.ok:
		_check(int(loaded.data.resources.denarii) == int(model.data.resources.denarii) and int(loaded.data.resources.grain) == int(model.data.resources.grain), "Money and rations survive saving and loading")
		_check(loaded._validate_state(loaded.data).is_empty(), "The loaded world is valid")
	# Danger closes the stall. The childhood allows no raid before its night,
	# so the rule is read on a copy instead of forcing the world into it.
	var warned: Dictionary = model.data.duplicate(true)
	warned.village.raid.status = "warning"
	_check(Life.provisions_reason(model.data).is_empty() and "Gefahr" in Life.provisions_reason(warned), "During a raid warning the stall is closed: " + Life.provisions_reason(warned))


## The earlier village career without a childhood: the same stall, the same price.
func _adult_village() -> void:
	var model = WorldModel.new()
	model.new_game("italia", true, false)
	_near(model, "cassia")
	_check(model.execute("village_talk", {"npc_id":"cassia", "choice":"meet"}).ok, "The newcomer meets Cassia")
	var money := int(model.data.resources.denarii)
	var bought: Dictionary = _buy(model)
	_check(bought.ok and int(model.data.resources.denarii) == money - Life.PROVISION_PRICE, "The stall sells in the village career as well: " + str(bought.message))
	_check(model._validate_state(model.data).is_empty(), "The books balance there too: " + model._validate_state(model.data))


func _cleanup() -> void:
	var absolute := ProjectSettings.globalize_path(directory)
	var folder := DirAccess.open(absolute)
	if folder == null:
		return
	for filename: String in folder.get_files():
		DirAccess.remove_absolute(absolute.path_join(filename))
	DirAccess.remove_absolute(absolute)
