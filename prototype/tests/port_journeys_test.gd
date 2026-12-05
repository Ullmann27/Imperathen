extends SceneTree
const Model := preload("res://scripts/domain/world_model.gd")
const Story := preload("res://scripts/domain/port_journeys.gd")
const SAVE := "user://imperathen_ports_test.json"
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST")!="1":
		quit(2)
		return
	var model := Model.new()
	model.new_game("italia",true,true,false,true)
	model.set_player_position(Vector3(241,1,119))
	check(not model.execute_port("port_depart",{"city":"aquileia"},SAVE).ok,"New Life keeps the family missions first")
	var f := FileAccess.open(SAVE,FileAccess.WRITE)
	f.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i08_report_v5.json"))
	f.close()
	check(model.load_game(SAVE).ok,"Existing mission save migrates")
	check(not model.data.world_state.has("port_journeys"),"Existing save preserves its exact initial state")
	var objectives: Array = model.data.village.childhood.completed.duplicate()
	model.set_player_position(Vector3(0,1,0))
	check(not model.execute_port("port_depart",{"city":"ostia"},SAVE).ok,"Transit only from the existing Weidenhof counter")
	model.set_player_position(Vector3(241,1.35,119))
	var parked: Array = model.data.player.position.duplicate()
	var old_revision: int = model.data.revision
	check(not model.execute_port("port_depart",{"city":"aquileia"},SAVE + "/file.save").ok and model.data.revision==old_revision,"Failed disk checkpoint leaves no booked journey")
	for city: String in Story.CITIES:
		var key: String = {"capua":"letter","aquileia":"weigh","ostia":"share"}[city]
		var departure := model.execute_port("port_depart",{"city":city},SAVE)
		check(departure.ok,"Departure to "+city+": "+str(departure.message))
		if not departure.ok: break
		check(not model.execute_port("port_depart",{"city":city},SAVE).ok,"Cannot board twice")
		check(not model.execute_port("port_answer",{"choice":key},SAVE).ok,"Answer requires the real contact")
		check(not model.execute_port("port_answer",{"choice":77},SAVE).ok,"Invalid answer type rejected")
		var temp := Model.new()
		check(temp.load_game(SAVE).ok and Story.state(temp.data).city==city,"Suspended visit retains destination")
		model=temp
		model.data.world_state.port_journeys.spot=[1.25,-.2]
		check(model.execute_port("port_answer",{"choice":key},SAVE).ok,"The city contact commits the local decision")
		check(not model.execute_port("port_answer",{"choice":key},SAVE).ok,"One persistent answer per city")
		check(model.execute_port("port_return",{},SAVE).ok,"Return to the same campaign")
		check(Story.state(model.data).city=="" and Vector3(float(model.data.player.position[0]),float(model.data.player.position[1]),float(model.data.player.position[2])).is_equal_approx(Vector3(parked[0],parked[1],parked[2])),"Village position preserved")
		check(model.data.village.childhood.completed==objectives,"All previously completed mission IDs survive")
	check(Story.reports(model.data).size()==3 and Story.first_words(model.data,"ostia").contains("Terentia"),"Port stories cross-reference one another and Valdora")
	check(not Story.valid({"city":"ostia","spot":[NAN,22],"answers":{}}),"Reject non-finite saved position")
	print("PORT_JOURNEYS_RESULT checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)
