extends SceneTree
## The actual parked-port campaign transaction, both choices and return.
const Model := preload("res://scripts/domain/world_model.gd")
const Ports := preload("res://scripts/domain/port_journeys.gd")
const SAVE := "user://capua_ludus_test.json"
const FIXTURE := "res://tests/fixtures/mission_bridge_data/handoff_i08_report_v5.json"
var checks := 0
var failures := 0

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _visit() -> Model:
	var file := FileAccess.open(SAVE,FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes(FIXTURE))
	file.close()
	var model := Model.new()
	_check(model.load_game(SAVE).ok,"Read the unchanged older Valdora campaign")
	_check(not model.data.world_state.has("capua_ludus"),"Old save needs no fabricated encounters")
	model.set_player_position(Vector3(241,1.35,119))
	var result := model.execute_port("port_depart",{"city":"capua"},SAVE)
	_check(result.ok,"Real timber-and-road journey from Weidenhof: " + str(result.message))
	return model

func _do(model: Model, action: String, at: Vector2, path := SAVE) -> bool:
	model.data.world_state.port_journeys.spot = [at.x,at.y]
	return bool(model.call("execute_ludus",action,path).ok)

func _run() -> void:
	var blank := Model.new()
	_check(blank.has_method("execute_ludus"),"The normal native campaign owns Capua story and writes its transaction")
	if failures > 0:
		quit(1)
		return
	var results := []
	for choice: String in ["attest_both", "pledge_rutilus"]:
		var model := _visit()
		if Ports.state(model.data).city != "capua":
			break
		var completed: Array = model.data.village.childhood.completed.duplicate()
		var age := int(model.data.player.age)
		var parked: Array = model.data.player.position.duplicate()
		_check(not _do(model,"hear_rutilus",Vector2(0,4)),"Distant Rutilus cannot be reached through UI spoofing")
		_check(not _do(model,"hear_rutilus",Vector2(1.25,-1),SAVE+"/blocked"),"Write failure cannot create a first meeting")
		_check(not model.data.world_state.has("capua_ludus"),"Failed writes and remote buttons change nothing")
		_check(_do(model,"hear_rutilus",Vector2(1.25,-1)),"Admit Rutilus at his place")
		_check(not _do(model,choice,Vector2(3.4,-4.4)),"No coerced decision before hearing Malchio and reading records")
		_check(_do(model,"hear_malchio",Vector2(-3.4,-3.6)),"Hear Malchio as a person, not a reskinned opponent")
		_check(_do(model,"read_ledgers",Vector2(3.4,-4.4)),"Compare the rival houses' two receipts")
		_check(_do(model,choice,Vector2(3.4,-4.4)),"Commit the chosen branch")
		_check(not _do(model,"start_fight",Vector2(3.4,-4.4)),"No new combat or adult action in childhood")
		_check(not _do(model,"receive_news",Vector2(1.25,-1)),"No returning consequence in the same visit")
		var returned := model.execute_port("port_return",{},SAVE)
		_check(returned.ok and model.data.player.position == parked,"Return is real and the village capsule never moves into Capua save coordinates")
		_check(model.execute_port("port_depart",{"city":"capua"},SAVE).ok,"A separate return visit")
		var resumed := Model.new()
		_check(resumed.load_game(SAVE).ok,"Reload middling travel after the decision")
		model = resumed
		_check(_do(model,"receive_news",Vector2(1.25,-1)),"Only after departure/re-entry is the branch's consequence available")
		_check(not _do(model,"receive_news",Vector2(1.25,-1)),"The consequence is not booked twice")
		var record: Dictionary = model.data.world_state.capua_ludus
		_check(record.choice == choice and record.resolved and record.departed,"Choice, absence and consequence are persisted")
		results.append(record.malchio_status)
		_check(int(model.data.player.age) == age and model.data.village.childhood.completed == completed,"Capua does not age or redirect the child campaign")
	_check(results == ["transferred","estranged"],"The rival choices return different consequences")
	print("CAPUA_LUDUS_RESULT checks=",checks," failures=",failures," outcomes=",results)
	quit(0 if failures == 0 else 1)
