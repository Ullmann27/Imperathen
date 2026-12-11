extends SceneTree
## The public menu loads the original campaign. The regional map, its real
## touch selector and the normal HUD route state agree on the new places.
const Entry := preload("res://main.tscn")
const Model := preload("res://scripts/domain/world_model.gd")
const Chart := preload("res://scripts/ui/regional_cartography.gd")
const Save := "user://imperathen_campaign.json"
const FOOT := {"home_village":Vector2(0,0),"family_home":Vector2(-13,14.7),"wheat_farm":Vector2(12.5,-14.1),"wheat_mill":Vector2(15.6,-7.7)}
const TRIP := {"capua":"Capua","aquileia":"Aquileia","ostia":"Ostia"}
const COUNTER := Vector2(241,117.25)
var game: Node
var checks := 0
var failures := 0
var pictures := ""

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or FileAccess.file_exists(Save):
		quit(2)
		return
	pictures = OS.get_environment("IMPERATHEN_PLACES_CAPTURE_PATH")
	if not pictures.is_empty() and DisplayServer.get_name()!="headless":
		RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)

func _run() -> void:
	var input := FileAccess.open(Save,FileAccess.WRITE)
	input.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i08_report_v5.json"))
	input.close()
	var model := Model.new()
	_check(model.load_game(Save).ok,"The original campaign fixture loads")
	model.set_player_position(Vector3(0,1.35,3.8))
	_check(model.save_game(Save).ok,"Fixture remains a valid Valdora life")
	game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.ui._finish_intro()
	game.ui.action_requested.emit("continue",{})
	for n in 12:
		await physics_frame
	_check(game.screen=="playing","Normal Continue admits actual Valdora")
	var original: Vector3 = game.world.get_player_position()
	var at := Vector2(original.x,original.z)
	var completed: Array = game.model.data.village.childhood.completed.duplicate()
	for id: String in FOOT:
		var map := await _map()
		var item := _index_item(map,id)
		_check(item >= 0,id + " is in the actual map index")
		if item < 0:
			continue
		map.index.get_popup().index_pressed.emit(item)
		_check(map.selected==id and not map.route_button.disabled,id + " has a usable physical route button")
		var dot := Vector2.INF
		for place: Dictionary in Chart.places():
			if place.id == id:
				dot = Chart.position(place)
		_check(dot == FOOT[id] and map.canvas.unproject(map.canvas.project(dot)).distance_to(dot)<.01,id + " marker is on the authentic site")
		map.route_button.pressed.emit()
		await process_frame
		var gps: Dictionary = game.world.navigation_view()
		var path: PackedVector2Array = gps.get("route",PackedVector2Array())
		_check(gps.get("target") == FOOT[id] and not path.is_empty() and path[-1].distance_to(FOOT[id]) < .02,id + " sets a GPS trace with the same exact endpoint")
		_check(_clear_local_route(path,id),id + " route leaves room for the original capsule around the newly placed furniture")
		var now: Vector3 = game.world.get_player_position()
		_check(game.mode=="person" and Vector2(now.x,now.z).distance_to(at)<.015,id + " map action never moves the capsule")
	var map := await _map()
	var mill := _index_item(map,"wheat_mill")
	if mill >= 0:
		map.index.get_popup().index_pressed.emit(mill)
		await _picture("01-Valdora-Weizenhof-und-Muehle")
	for city: String in TRIP:
		map = await _map()
		var id := "trip_"+city
		var index := _index_item(map,id)
		_check(index>=0,TRIP[city]+" is offered in the separate travel group")
		if index < 0:
			continue
		map.index.get_popup().index_pressed.emit(index)
		_check(map.details.text.contains("Weidenhof") and not map.details.text.contains("Luftlinie") and not map.route_button.disabled,TRIP[city]+" is clearly a journey, not a local city marker")
		map.route_button.pressed.emit()
		await process_frame
		var gps: Dictionary = game.world.navigation_view()
		var path: PackedVector2Array = gps.get("route",PackedVector2Array())
		_check(gps.get("target") == COUNTER and not path.is_empty() and path[-1].distance_to(COUNTER)<.02 and str(gps.get("destination_name","")).contains(TRIP[city]),TRIP[city]+" targets the real common boarding spot, with its own destination label")
		_check(game.screen=="playing" and game.mode=="person" and not game.model.data.world_state.has("port_journeys"),TRIP[city]+" GPS does not book a journey")
	_check(game.model.data.village.childhood.completed==completed,"Map does not change campaign IDs or save authority")
	map = await _map()
	var hub := _index_item(map,"willow_station")
	if hub >= 0:
		map.index.get_popup().index_pressed.emit(hub)
		await _picture("02-Weidenhof-drei-tatsaechliche-Fahrten")
	var capua := _index_item(map,"trip_capua")
	if capua >= 0:
		map.index.get_popup().index_pressed.emit(capua)
		await _picture("03-Capua-route-zum-Weidenhof")
	for place: Dictionary in Chart.places():
		_check(not str(place.id).begins_with("trip_") and not str(place.name) in TRIP.values(),"No false geographic marker: "+str(place.id))
	await _prove_ramp()
	print("VALDORA_PLACES_MAP_MAIN_RESULT checks=",checks," failures=",failures)
	game.queue_free()
	quit(0 if failures==0 else 1)

func _map() -> Node:
	if game.mode != "map":
		game.ui.action_requested.emit("mode_map",{})
	await process_frame
	return game.ui._regional_map

func _index_item(map: Node, id: String) -> int:
	var popup: PopupMenu = map.index.get_popup()
	for item in popup.item_count:
		if popup.get_item_metadata(item) == id:
			return item
	return -1

func _clear_local_route(path: PackedVector2Array, id: String) -> bool:
	var capsule: CharacterBody3D = game.world._player
	var collision: CollisionShape3D = capsule.find_children("*","CollisionShape3D",false,false)[0]
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.collision_mask = 1
	query.exclude = [capsule.get_rid()]
	var space := capsule.get_world_3d().direct_space_state
	var length := 0.0
	for i in range(1,path.size()):
		length += path[i].distance_to(path[i-1])
		var count := ceili(path[i].distance_to(path[i-1])/.20)
		for j in range(count+1):
			var at := path[i-1].lerp(path[i],j/maxf(float(count),1.0))
			var ramp_height := 0.0
			if id == "family_home" and at.distance_to(FOOT[id]) < .8:
				var ground := PhysicsRayQueryParameters3D.create(Vector3(at.x,.58,at.y),Vector3(at.x,-.15,at.y),1,[capsule.get_rid()])
				var floor_hit := space.intersect_ray(ground)
				if not floor_hit.is_empty() and floor_hit.collider.name in ["EntryRamp","ThresholdLanding"]:
					ramp_height = floor_hit.position.y
			query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x,.91+collision.position.y+ramp_height,at.y))
			for hit: Dictionary in space.intersect_shape(query,8):
				# The capsule is still level while being sampled over the slope.
				# Its real climb is measured separately; no vertical walls are exempt.
				if id == "family_home" and at.distance_to(FOOT[id]) < .8 and hit.collider.name in ["EntryRamp","ThresholdLanding"]:
					continue
				print("MAP_STATIC_CONTACT ",id," at=",at," solid=",hit.collider.name)
				return false
	print("MAP_ROUTE_FREE ",id," metres=",length," end=",path[-1] if not path.is_empty() else Vector2.INF)
	return not path.is_empty()

func _prove_ramp() -> void:
	game.ui.action_requested.emit("mode_person",{})
	var player: CharacterBody3D = game.world._player
	player.position = Vector3(-13,.90,15.65)
	player.velocity = Vector3.ZERO
	for i in 12:
		await physics_frame
	var from := player.position
	var threshold: Vector2 = FOOT.family_home
	for i in 80:
		var toward := Vector3(threshold.x-player.position.x,0,threshold.y-player.position.z)
		if toward.length() <= .17:
			break
		var input := toward.normalized().rotated(Vector3.UP,-float(game.world.get("_camera_yaw")))
		game.ui.action_requested.emit("move_axis",{"x":input.x,"y":input.z})
		await physics_frame
	game.ui.action_requested.emit("move_axis",{"x":0,"y":0})
	for i in 8:
		await physics_frame
	var reached := player.position
	_check(player.is_on_floor() and Vector2(reached.x,reached.z).distance_to(threshold)<.25 and reached.y>from.y+.01,
		"The real player climbs the final mapped ramp with the ordinary movement input")
	print("MAP_RAMP_PHYSICS from=",from," reached=",reached," on_floor=",player.is_on_floor())

func _picture(name: String) -> void:
	if pictures.is_empty() or DisplayServer.get_name()=="headless":
		return
	DirAccess.make_dir_recursive_absolute(pictures)
	game.ui.clear_notification()
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty() and image.save_png(pictures.path_join(name+".png"))==OK,"The actual Main map rendered "+name)
	RenderingServer.render_loop_enabled = false
