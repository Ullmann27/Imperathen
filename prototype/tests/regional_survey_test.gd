extends SceneTree
const Entry := preload("res://main.tscn")
const City := preload("res://scripts/world/city_exploration.gd")
var issues: Array[String] = []
var images := ""
var with_original := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--mit-figur"):
		args.remove_at(args.find("--mit-figur"))
		with_original = true
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST")!="1" or (not args.is_empty() and (args.size()!=1 or DisplayServer.get_name()=="headless" or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]))):
		printerr("Isolated profile required; optional private existing image directory and display.")
		quit(2)
		return
	if args.size(): images = args[0]
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok: issues.append(why)

func _saves() -> Dictionary:
	var result := {}
	for file: String in ["imperathen_campaign.json","imperathen_campaign.json.bak","imperathen_city_exploration.json","imperathen_imperial_city_exploration.json"]:
		var path := "user://"+file
		if FileAccess.file_exists(path): result[file]=FileAccess.get_sha256(path)
	return result

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	root.content_scale_size = Vector2i.ZERO
	var game = Entry.instantiate()
	root.add_child(game)
	var before := _saves()
	game._show_menu()
	var player_pos: Vector3 = game.world.get_player_position()
	var clock: Dictionary = game.model.data.calendar.clock.duplicate(true)
	game.ui.find_child("MenuExtras",true,false).pressed.emit()
	game.ui.find_child("RegionalSurveyEntry",true,false).pressed.emit()
	await process_frame
	var view = game._survey
	if view==null:
		printerr("The actual menu button did not open the tour")
		quit(1)
		return
	_check(view.camera.get_world_3d()!=game.world.get_world_3d(),"Camera must be isolated from the campaign")
	_check(view.stops.has("tribe_ubii_rhine_s1"),"Historical regional survey includes the loaded Rhine settlements")
	view.find_child("SurveyEpoch",true,false).pressed.emit()
	_check(view.selected=="rome_forum" and view.yards.kalkhof==null,"City switch must leave the regional inn and its audio")
	view.find_child("SurveyRange",true,false).pressed.emit()
	var near: float = view.camera.position.distance_to(Vector3(view.focus.x,2.4,view.focus.y))
	view.find_child("SurveyRange",true,false).pressed.emit()
	_check(view.camera.position.distance_to(Vector3(view.focus.x,2.4,view.focus.y))>near+50,"Overview control must move the actual camera")
	view.find_child("SurveyEpoch",true,false).pressed.emit()
	_check(view.selected=="river_town","City/land button must return to the regional city")
	for id: String in ["kalkhof","road_wood","western_farm","river_bridge","eastern_quarries","river_town","tribe_ubii_rhine_s1","rome_forum","rome_arena","rome_farm","rome_quarry","river_town"]:
		if not view.stops.has(id):
			_check(false,"Missing stop "+id)
			continue
		for i in view.index.item_count:
			if view.index.get_item_metadata(i)==id: view.index.item_selected.emit(i)
		for frame in 36: await process_frame
		_check(view.selected==id and view.camera.current,"Failed jump to "+id)
		_check(view.walk.visible==id.begins_with("rome_"),"A Rome walk cannot move the character into the republican period")
		if id.begins_with("rome_"):
			_check(view.rome.has_node("FlavianAmphitheatre") and view.rome.find_child("Forum_Piazza",true,false)!=null,"Original dated Rome not loaded")
		elif id=="river_town":
			_check(view.yards.residents.has(id) and view.yards.residents[id].lod==0 and (view.rome==null or not view.rome.visible),"Ripa must stream near buildings on return")
		_check(view.stage.find_children("*","CharacterBody3D",true,false).is_empty(),"Unexpected survey actor at "+id)
		await _picture(id)
		print("SURVEY_STOP ",id)
	game._on_go_back_requested()
	await process_frame
	_check(game.screen=="menu" and not game.session_started and not is_instance_valid(game._survey),"Back must release the survey without starting a life")
	_check(game.world.get_player_position()==player_pos and game.model.data.calendar.clock==clock and _saves()==before,"Tour must leave the character, time and save files untouched")
	if with_original: await _walk_original(game)
	game.free()
	print("REGIONAL_SURVEY_RESULT ",JSON.stringify(issues))
	quit(0 if issues.is_empty() else 1)

func _picture(id: String) -> void:
	if images.is_empty(): return
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image!=null and not image.is_empty() and image.save_jpg(images.path_join(id+".jpg"),.9)==OK,"Missing frame "+id)
	RenderingServer.render_loop_enabled = false

func _walk_original(game) -> void:
	game.ui.find_child("MenuExtras",true,false).pressed.emit()
	game.ui.find_child("RegionalSurveyEntry",true,false).pressed.emit()
	game._survey.find_child("SurveyEpoch",true,false).pressed.emit()
	var walk: Button = game._survey.find_child("SurveyWalk",true,false)
	_check(walk.is_visible_in_tree() and not walk.disabled,"Dated forum must admit the original city player")
	walk.pressed.emit()
	await process_frame
	var city: City = game.city_exploration
	if city==null or not city.youth_available or city.figure.active_model_path!=city.figure.youth_path(city.figure.detail):
		_check(false,"Original city player required; no substitute takes this walk")
		return
	var saved := _saves()
	_check(Vector2(city.player.position.x,city.player.position.z).distance_to(Vector2(-41,-54))<1,"Direct entry lands on the original forum")
	var destinations := city.find_child("OutskirtsDestinations",true,false) as OptionButton
	if destinations==null:
		_check(false,"Missing character travel control")
		return
	var body_id := city.player.get_instance_id()
	for west: bool in [true,false]:
		var id := "rome_farm" if west else "rome_quarry"
		city.set_paused(true)
		destinations.item_selected.emit(1 if west else 2)
		for i in 12: await physics_frame
		_check(not city.paused and city.player.is_on_floor(),"Grounded character arrival: "+id)
		await _picture(id+"-figur-ankunft")
		city.set_paused(true)
		var parked := city.player.position
		city.find_child("LandscapeSurvey",true,false).pressed.emit()
		await process_frame
		if game._survey==null:
			_check(false,"Missing survey from the paused city")
			return
		_check(game._survey.selected==id,"Overview must open at the character's settlement")
		game._survey.find_child("SurveyBack",true,false).pressed.emit()
		_check(game.screen=="city_exploration" and not city.paused and city.player.position==parked and city.player.get_instance_id()==body_id,"Return must restore the same character")
		var road := PackedVector2Array(City.Outskirts.WEST if west else City.Outskirts.EAST)
		road.reverse()
		road.append(Vector2(-388 if west else 388,65))
		if not city._running: city._toggle_pace()
		var metres := 0.0
		for returning: bool in [false,true]:
			if returning: road.reverse()
			for dest: Vector2 in road:
				var here := Vector2(city.player.position.x,city.player.position.z)
				var budget := ceili((here.distance_to(dest)+6)*60/City.RUN_SPEED*1.6)+60
				var lost := 0
				for frame in budget:
					if here.distance_to(dest)<.35: break
					var direction := here.direction_to(dest)
					city._yaw = atan2(-direction.x,-direction.y)
					city._pad.axis_changed.emit(Vector2.UP)
					await physics_frame
					var next := Vector2(city.player.position.x,city.player.position.z)
					metres += here.distance_to(next)
					lost += int(not city.player.is_on_floor())
					here = next
				if here.distance_to(dest)>=.35 or lost>0:
					_check(false,"%s: at %s heading for %s, ungrounded steps %d" % [id,here,dest,lost])
					city._pad.axis_changed.emit(Vector2.ZERO)
					return
			city._pad.axis_changed.emit(Vector2.ZERO)
			await _picture(id+("-figur-zurueck" if returning else "-figur-stadt"))
		print("ORIGINAL_RETURN ",id," metres=",metres," model=",city.figure.active_model_path)
	city.set_paused(true)
	destinations.item_selected.emit(3)
	_check(city.player.position==City.State.SPAWN and not city.paused,"Return to the city centre uses the original body")
	city.set_paused(true)
	city.find_child("LandscapeSurvey",true,false).pressed.emit()
	game._survey.select_place("rome_arena")
	game._survey.find_child("SurveyWalk",true,false).pressed.emit()
	_check(city.player.get_instance_id()==body_id and city.player.position.distance_to(City.State.SPAWN)>80 and not city.paused,"From a running free tour, reuse the body at the selected sight")
	city._request_leave()
	await process_frame
	_check(game.screen=="menu" and not is_instance_valid(game.city_exploration),"Exit must release the city and reconnect the menu world")
	_check(_saves()==saved and not game.session_started,"Disposable original tour must not start or overwrite a life")
