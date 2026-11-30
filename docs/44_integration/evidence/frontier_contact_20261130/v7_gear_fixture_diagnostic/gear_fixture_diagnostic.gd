extends SceneTree
const Model = preload("res://scripts/domain/world_model.gd")
const Gear = preload("res://scripts/domain/gear_market.gd")
func _initialize() -> void:
	var model: Model = Model.new()
	model.new_game("italia",true,true)
	var result: Dictionary = model.execute("gear_enable")
	var path: String = "/tmp/imperathen-frontier-work/v7_gear_fixture_diagnostic.json"
	var sources: Dictionary = {}
	for file: String in ["scripts/domain/world_model.gd","scripts/domain/gear_market.gd","assets/shops/gear_catalog.json","assets/troops/item_families.json","tests/gear_fixture_diagnostic.gd"]:
		sources[file] = FileAccess.get_sha256("res://"+file)
	var data: Dictionary = {"scope":"Real original WorldModel and Gear diagnostic in isolated fixture; no domain rule modified",
		"checks":1,"failures":[] if bool(result.get("ok",false)) else ["original gear_enable rejected"],
		"passed":bool(result.get("ok",false)),"sources":sources,"cases":[],
		"gear_enable_result":result,"state_validation":model.call("_validate_state",model.data),
		"catalog_errors":Gear.catalog().get("errors",[]),"village_enabled":model.data.get("village",{}).get("enabled",null)}
	var output: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	output.store_string(JSON.stringify(data,"\t"))
	output.close()
	print(JSON.stringify(data))
	quit(0 if bool(result.get("ok",false)) else 1)
