extends SceneTree
## Public Main, the existing journey controller and two original Capua rigs.
const Entry := preload("res://main.tscn")
const Model := preload("res://scripts/domain/world_model.gd")
const School := preload("res://scripts/domain/capua_ludus.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const SkinProbe := preload("res://tests/motion_skin_measurement.gd")
const RegionalTerrain := preload("res://scripts/world/regional_terrain.gd")
const SAVE := "user://imperathen_campaign.json"
var game: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or FileAccess.file_exists(SAVE):
		quit(2)
		return
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _run() -> void:
	var file := FileAccess.open(SAVE,FileAccess.WRITE)
	file.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i08_report_v5.json"))
	file.close()
	var model := Model.new()
	_check(model.load_game(SAVE).ok,"Existing I08 save is valid")
	# Weidenhof is about 6 m above the valley datum. Use the actual sector
	# surface instead of spawning the test capsule underneath the footprint.
	var counter := Vector2(241,117.25)
	var floor_y := RegionalTerrain.surface_height(counter)
	model.set_player_position(Vector3(counter.x,floor_y+1.15,counter.y))
	_check(model.save_game(SAVE).ok,"Saved outside the stall on the authentic surface")
	game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.ui._finish_intro()
	game.ui.action_requested.emit("continue",{})
	for tick in 60:
		await physics_frame
	var prior: Vector3 = game.world.get_player_position()
	_check(game.screen == "playing" and game.world._player.is_on_floor() and game.world.at_waystation(),"Continue brings the original capsule to the real journey counter: %s" % prior)
	game.world.perform_interaction()
	_check(game.screen == "port_routes","The normal waystation action shows journeys")
	game.ui.action_requested.emit("port_choose",{"city":"capua"})
	for tick in 12:
		await physics_frame
	_check(game.screen == "port_visit" and is_instance_valid(game.harbor),"Public routes take the real player into Capua")
	if not is_instance_valid(game.harbor):
		_finish()
		return
	var visit: Node3D = game.harbor
	var buildings: Node3D = visit.get("district")
	var rutilus: Node3D = buildings.speaker_by_id("rutilus")
	var malchio: Node3D = buildings.speaker_by_id("malchio")
	_check(is_instance_valid(rutilus) and is_instance_valid(malchio),"Both actual adults are present")
	if not is_instance_valid(rutilus) or not is_instance_valid(malchio):
		_finish()
		return
	_check(Cast.accepts("rutilus",rutilus.active_model_path) and Cast.accepts("malchio",malchio.active_model_path) and malchio.active_model_path != rutilus.active_model_path,"Rutilus and Malchio use the exact distinct Registry bodies")
	for person: Node3D in [rutilus,malchio]:
		var measure := SkinProbe.new()
		measure.bind(person.body)
		var feet := measure.sample()
		var height := float(feet.get("lowest_sole_m", INF)) - buildings.global_position.y
		_check(measure.errors.is_empty() and absf(height) <= .045, person.name + " original skinned stance on the district floor: %.3f m" % height)
	_check(buildings.has_node("TrainingCourtyard") and buildings.has_node("SleepingQuartersAndHearth") and buildings.has_node("TwoHouseRecords"),"Visible courtyard and two reachable lived-in buildings")
	var finishes: Dictionary = buildings.get("_materials")
	for family: String in ["sand", "dust", "lime", "wood", "tile", "stone"]:
		var surface := finishes[family] as StandardMaterial3D
		_check(surface.albedo_texture != null and surface.normal_texture != null and surface.uv1_world_triplanar, "Meter-scaled courtyard surfaces carry their real textures: " + family)
	var street := buildings.get_node("StreetBeyondTheLudus")
	_check(street.get_child_count() == 3, "The courtyard opens onto the surrounding roofs of Capua")
	for neighbour: Node3D in street.get_children():
		var facade := AABB()
		for part: MeshInstance3D in neighbour.find_children("*", "MeshInstance3D", true, false):
			var area: AABB = (buildings.global_transform.affine_inverse() * part.global_transform) * part.get_aabb()
			facade = facade.merge(area) if facade.has_volume() else area
		_check(facade.has_volume() and (facade.end.z < -9.25 or facade.position.x > 7.65), "Neighbouring building stays beyond the walkable court")
	await _walk("rutilus")
	_act("rutilus","Auch Malchio anhören")
	await _walk("malchio")
	_act("malchio","Seine Aussage anhören")
	await _walk("ledgers")
	var original_revision: int = game.model.data.revision
	for house: String in ["calavius", "vibius"]:
		_act("ledgers", "Tafel des Hauses " + house.capitalize())
		var shown = game.harbor
		_check(shown.reading.playing and shown.reading.stream.resource_path.ends_with(house+".ogg") and shown.reading.stream.get_length() > 5, "Original German tablet reading: "+house)
		_check(shown.status.text.contains(shown.TABLETS[house].words), "Visible text matches this recording")
		var back := _button(shown, "Zurück zu den Wachstafeln")
		_check(is_instance_valid(back), "Return to the other account or the choice")
		if is_instance_valid(back): back.pressed.emit()
		_check(not shown.reading.playing and game.model.data.revision == original_revision, "Interrupting or rereading commits no decision")
		_button(shown, "Weitergehen").pressed.emit()
	_act("ledgers","Beide Einträge vergleichen")
	_act("ledgers","Beide Tafeln öffentlich bezeugen")
	_check(School.view(game.model.data).get("choice","") == "attest_both", "Choice came through normal conversation UI")
	var leave := _button(visit, "Rückfahrt zum Weidenhof")
	_check(is_instance_valid(leave),"The original return button remains available")
	if is_instance_valid(leave):
		leave.pressed.emit()
	for tick in 35:
		await physics_frame
	var restored: Array = game.model.data.player.position
	var drift := Vector2(restored[0]-prior.x,restored[2]-prior.z).length()
	var departed := bool(School.view(game.model.data).get("departed",false))
	_check(game.screen == "playing" and drift < .02 and departed,"Choice survives returning to the same campaign position: %.3f m drift" % drift)
	_check(game.world._player.is_on_floor(),"Returning to the known Weidenhof floor grounds the live capsule (y %.3f)" % game.world._player.position.y)
	# The public context opens the same journey panel as any city trip.
	game.world.perform_interaction()
	_check(game.screen == "port_routes","Weidenhof opens the actual routes")
	game.ui.action_requested.emit("port_choose",{"city":"capua"})
	for tick in 10:
		await physics_frame
	_check(game.screen == "port_visit" and is_instance_valid(game.harbor),"A normal second visit, not a local replay")
	if not is_instance_valid(game.harbor):
		_finish()
		return
	buildings = game.harbor.district
	_check(not is_instance_valid(buildings.speaker_by_id("malchio")) and is_instance_valid(buildings.speaker()),"Rival house consequence is visible: Malchio’s bench is empty, no stand-in")
	await _walk("rutilus")
	_act("rutilus","Die Nachricht ins Reisebuch nehmen")
	var saved := Model.new()
	_check(saved.load_game(SAVE).ok and School.view(saved.data).get("resolved",false),"The returning consequence is written into the existing campaign save")
	_finish()

func _walk(id: String) -> void:
	var visit: Node3D = game.harbor
	var body := visit.get("body") as CharacterBody3D
	var target: Vector2 = School.CONTACTS[id]
	var started := body.position
	for tick in 510:
		var here := Vector2(body.position.x,body.position.z)
		if here.distance_to(target) < .66:
			break
		var direction := (target - here).normalized()
		var yaw: float = game.world.get("_camera_yaw")
		var axis := Vector2(cos(yaw)*direction.x - sin(yaw)*direction.y,sin(yaw)*direction.x + cos(yaw)*direction.y)
		visit.pad.axis_changed.emit(axis)
		await physics_frame
	visit.pad.axis_changed.emit(Vector2.ZERO)
	for i in 12:
		await physics_frame
	var ended := body.position
	print("CAPUA_ROUTE ",id," travel_m=",started.distance_to(ended)," grounded=",body.is_on_floor())
	_check(Vector2(ended.x,ended.z).distance_to(target) < 1.05 and body.is_on_floor(),id + " reached by normal capsule movement")

func _button(visit: Node, title: String) -> Button:
	for b: Button in visit.find_children("*","Button",true,false):
		if b.text.begins_with(title):
			return b
	return null

func _act(id: String, starts: String) -> void:
	var visit = game.harbor
	var context: Button = visit.school_buttons.get(id)
	_check(is_instance_valid(context) and context.visible,"Visible interact button for " + id)
	if not is_instance_valid(context):
		return
	context.pressed.emit()
	var action := _button(visit,starts)
	_check(is_instance_valid(action) and not action.disabled,"Playable response " + starts)
	if is_instance_valid(action):
		action.pressed.emit()

func _finish() -> void:
	print("CAPUA_LUDUS_MAIN_RESULT checks=",checks," failures=",failures)
	game.queue_free()
	quit(0 if failures == 0 else 1)
