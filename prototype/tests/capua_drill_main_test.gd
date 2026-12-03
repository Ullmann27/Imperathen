extends SceneTree
## The actual original player watches the existing adults in the normal
## Capua visit. The actors, their clips and the school conversation are real.
const Entry := preload("res://main.tscn")
const Model := preload("res://scripts/domain/world_model.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Terrain := preload("res://scripts/world/regional_terrain.gd")
const SkinProbe := preload("res://tests/motion_skin_measurement.gd")
const SAVE := "user://imperathen_campaign.json"
const WATCH := Vector2(0.0,.90)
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
		printerr("FAIL: ",label)

func _run() -> void:
	var input := FileAccess.open(SAVE,FileAccess.WRITE)
	input.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i08_report_v5.json"))
	input.close()
	var model := Model.new()
	_check(model.load_game(SAVE).ok,"The earned campaign save loads")
	var board := Vector2(241,117.25)
	model.set_player_position(Vector3(board.x,Terrain.surface_height(board)+1.15,board.y))
	_check(model.save_game(SAVE).ok,"Saved at the authentic Weidenhof trip counter")
	game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.ui._finish_intro()
	game.ui.action_requested.emit("continue",{})
	for i in 60:
		await physics_frame
	_check(game.screen=="playing" and game.world.at_waystation(),"Normal Continue enters the real trip counter")
	game.world.perform_interaction()
	_check(game.screen=="port_routes","Open the original journeys control")
	game.ui.action_requested.emit("port_choose",{"city":"capua"})
	for i in 12:
		await physics_frame
	var visit: Node3D = game.harbor
	_check(game.screen=="port_visit" and is_instance_valid(visit),"The ordinary journey enters the normal Capua visit")
	if not is_instance_valid(visit):
		_finish()
		return
	var court: Node3D = visit.district
	var boy: CharacterBody3D = visit.body
	var origin := boy.position
	for tick in 360:
		var here := Vector2(boy.position.x,boy.position.z)
		if here.distance_to(WATCH)<.28:
			break
		var direction := (WATCH-here).normalized()
		var yaw: float = game.world.get("_camera_yaw")
		visit.pad.axis_changed.emit(Vector2(cos(yaw)*direction.x-sin(yaw)*direction.y,sin(yaw)*direction.x+cos(yaw)*direction.y))
		await physics_frame
	visit.pad.axis_changed.emit(Vector2.ZERO)
	for i in 12:
		await physics_frame
	_check(origin.distance_to(boy.position)>2.4 and Vector2(boy.position.x,boy.position.z).distance_to(WATCH)<.43 and boy.is_on_floor(),"Normal touch input walks the original child to the sign on the real floor")
	print("CAPUA_DRILL_WATCH metres=",origin.distance_to(boy.position))
	var rutilus: Node3D = court.speaker_by_id("rutilus")
	var malchio: Node3D = court.speaker_by_id("malchio")
	_check(is_instance_valid(rutilus) and is_instance_valid(malchio),"Both actors have their actual rigs")
	if not is_instance_valid(rutilus) or not is_instance_valid(malchio):
		_finish()
		return
	_check(Cast.accepts("rutilus",rutilus.active_model_path) and Cast.accepts("malchio",malchio.active_model_path) and rutilus.active_model_path != malchio.active_model_path,"Nobody is duplicated or replaced")
	_check(court.has_method("practice_phase"),"The live registered court exposes its active practice phase")
	if not court.has_method("practice_phase"):
		_finish()
		return
	var initial: Dictionary = game.model.data.world_state.get("capua_ludus",{}).duplicate(true)
	var original_player := boy.position
	var r_place := rutilus.get_parent() as CharacterBody3D
	var m_place := malchio.get_parent() as CharacterBody3D
	var actors := {"rutilus":rutilus,"malchio":malchio}
	var skin := {}
	for id: String in actors:
		var probe := SkinProbe.new()
		probe.bind(actors[id].body)
		_check(probe.errors.is_empty(),id+" own skinned soles can be measured")
		skin[id] = probe
	var travelled := Vector2.ZERO
	var walked_ticks := Vector2i.ZERO
	var both_walked := 0
	var minimum_gap := INF
	var deepest_sole := 0.0
	var highest_contact := 0.0
	var low_sample := {}
	var phases: Array[String] = []
	for tick in 780:
		var before_r := r_place.position
		var before_m := m_place.position
		await physics_frame
		var phase := str(court.call("practice_phase"))
		if phase.is_empty():
			if not phases.is_empty():
				break
			continue
		if phase not in phases:
			phases.append(phase)
		minimum_gap = minf(minimum_gap,r_place.position.distance_to(m_place.position))
		if phase in ["step_in","step_out"]:
			travelled += Vector2(before_r.distance_to(r_place.position),before_m.distance_to(m_place.position))
			var r_marching: bool = rutilus.clip == "march" and rutilus.animator.current_animation == "march" and rutilus.speed > .18
			var m_marching: bool = malchio.clip == "march" and malchio.animator.current_animation == "march" and malchio.speed > .18
			walked_ticks += Vector2i(int(r_marching),int(m_marching))
			both_walked += int(r_marching and m_marching)
			if tick%8 == 0:
				for who: String in skin:
					var measured: Dictionary = skin[who].sample()
					var lowest := float(measured.get("lowest_sole_m",INF)) - court.global_position.y - .002
					if lowest<deepest_sole:
						deepest_sole = lowest
						low_sample = {"actor":who,"phase":phase,"time":court.get("_practice_seconds"),"clip":actors[who].clip,"speed":actors[who].speed}
					highest_contact = maxf(highest_contact,lowest)
	_check(phases == ["line_up","ready","step_in","hold","step_out","finish"],"Visible approach, hold and return play in order: " + str(phases))
	_check(travelled.x>1.45 and travelled.y>1.44 and min(walked_ticks.x,walked_ticks.y)>35 and both_walked>25,"Both visible adults really pace their own clips")
	_check(minimum_gap>2.0 and deepest_sole>=-.026 and highest_contact<.075,"They keep physically separate and the real feet remain near their floor")
	_check(Vector2(boy.position.x,boy.position.z).distance_to(Vector2(original_player.x,original_player.z))<.003 and not game.world._figure._has_sword,"Original child stays an unarmed observer")
	_check(game.model.data.world_state.get("capua_ludus",{})==initial and not rutilus._has_sword and not malchio._has_sword,"No choice, hit or weapon is invented by the drill")
	print("CAPUA_DRILL phases=",phases," travel_m=",travelled," step_ticks=",walked_ticks," simultaneous_ticks=",both_walked," min_actor_gap_m=",minimum_gap," lowest_sole_m=",deepest_sole," highest_contact_m=",highest_contact," low=",low_sample)
	# Wait for the next deliberate repeat, then use an actual dialogue action.
	for tick in 800:
		await physics_frame
		if str(court.call("practice_phase")) == "step_in" and minf(rutilus.speed,malchio.speed) > .3:
			break
	_check(str(court.call("practice_phase")) == "step_in" and minf(rutilus.speed,malchio.speed) > .3,"Both are moving when the real conversation interrupts the exercise")
	var context: Button = visit.school_buttons.get("rutilus")
	_check(is_instance_valid(context) and context.visible,"Rutilus can be addressed at the real visit’s school control")
	if is_instance_valid(context):
		context.pressed.emit()
		var stop := r_place.position
		var stop_m := m_place.position
		for i in 28:
			await physics_frame
		_check(visit.modal and str(court.call("practice_phase")).is_empty() and r_place.position.distance_to(stop)<.015 and m_place.position.distance_to(stop_m)<.015,"The actual conversation stops both men without a snap or resumed step")
		_check(rutilus.is_processing() and malchio.is_processing(),"Both original actors return to the ordinary presentation clock on interruption")
		print("CAPUA_DRILL_INTERRUPTION metres=",[r_place.position.distance_to(stop),m_place.position.distance_to(stop_m)])
		visit._walk()
	# Test both presentations supplied by the existing house story; explicitly
	# clear the ordinary retry interval so it cannot hide a false positive.
	var branch: Dictionary = game.model.data.duplicate(true)
	branch.world_state.capua_ludus = {"malchio_status":"estranged"}
	court.sync_state(branch)
	court.set("_next_practice",0.0)
	for i in 60:
		await physics_frame
	_check(is_instance_valid(court.speaker_by_id("malchio")) and str(court.call("practice_phase")).is_empty(),"Estranged men are still present but no longer train together")
	branch.world_state.capua_ludus = {"malchio_status":"transferred"}
	court.sync_state(branch)
	court.set("_next_practice",0.0)
	for i in 60:
		await physics_frame
	_check(not is_instance_valid(court.speaker_by_id("malchio")) and str(court.call("practice_phase")).is_empty(),"House consequence removes the exercise without a replacement")
	_finish()

func _finish() -> void:
	print("CAPUA_DRILL_MAIN_RESULT checks=",checks," failures=",failures)
	game.queue_free()
	quit(0 if failures==0 else 1)
