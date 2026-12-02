extends SceneTree
## Casting is a release criterion. A correctly hidden uncast adult is a missing role.
const Main := preload("res://main.tscn")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const Population := preload("res://scripts/domain/city_population.gd")
const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const City := preload("res://scripts/world/city_exploration.gd")
const Watch := preload("res://scripts/domain/city_watch.gd")
const Waystation := preload("res://scripts/world/regional_waystation.gd")
const District := preload("res://scenes/city_support_district.tscn")
const Trade := preload("res://scripts/city_trade.gd")
const FIXTURE := "res://tests/fixtures/mission_bridge_data/handoff_i02_correct_v5.json"
# Independent source receipts, docs/44_integration/evolution/asset-{sextus,vibius}-stage.json.
const OWNER := {"sextus":"unit_legacy_blacksmith","vibius":"unit_legacy_tunic_villager"}
const HASHES := {
	"sextus":["9087d2b653bde81b6a3542d30561884fabc6b83b9070219922a2dd39e90f0a8d","b0fd3b707dc099fc26c0b09d719b1a29708304de9aeb9caefed672055dee1996","74350801003b757b615507b98d34f003cf7d1396bb0460424bb0421eae152b00","df96173a9ee3f46805cf6d96324e7dadfd32fe994107529fb0e267f19b1495eb"],
	"vibius":["38def67d17497244ea9b066f137480c106f97c40a55e833861253c5e4dece9b0","dd92e8f710dab8a06582586a4a8be96ee9bc0975f305244a3fdb790e88caa487","51a40cf1fc1532f257a4f95402da2c8be717e41342aae5d369756560cf2a010c","18277372f3b3bf56665e1461b57e6b2b422820aac464151a0012a223d62d5c86"]
}
var roles := {}
var origins := {}
var roster_missing: Array[String] = []
var guard_failures: Array[String] = []
var fixture_failures: Array[String] = []
var authority := {}
var report := ""
var missing_owner := ""
var game


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):
			report = arg.trim_prefix("--report=")
		if arg.begins_with("--missing-owner="):
			missing_owner = arg.trim_prefix("--missing-owner=")
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _owner_path(id: String, tier: int) -> String:
	return "res://assets/meshy/characters/%s_%d.glb" % [OWNER[id],tier]


func _sources() -> void:
	for id: String in OWNER:
		var files: Array = []
		var verified := true
		for tier in 4:
			var path := _owner_path(id,tier)
			var hash_value := FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
			var original: bool = hash_value == HASHES[id][tier] and ResourceLoader.exists(path,"PackedScene")
			verified = verified and original
			files.append({"path":path,"actual_sha256":hash_value,"expected_sha256":HASHES[id][tier],"verified":original})
			var other := "vibius" if id == "sextus" else "sextus"
			if Cast.accepts(other,path) or Cast.accepts("caesar",path) or Cast.accepts("flavia",path):
				guard_failures.append(id + " original accepted for another role at LOD " + str(tier))
		if bool(Cast.complete(id)) != verified:
			guard_failures.append(id + " installation disagrees with independently pinned files")
		if not verified and id != missing_owner:
			roster_missing.append("original/" + id)
		authority[id] = {"complete":verified,"files":files}
	for id: String in ["aurelia","flavia","livia","julia","silvanus","caesar","brutus",""]:
		for path: String in ["res://assets/characters/frontier_civilian_woman_0.glb","res://assets/characters/frontier_parent_julia_0.glb","res://assets/village_characters/villager_1.glb"]:
			if Cast.accepts(id,path):
				guard_failures.append("Rejected adult variant accepted for " + id)


func _run() -> void:
	_sources()
	if not missing_owner.is_empty() and (not authority.has(missing_owner) or authority[missing_owner].complete):
		fixture_failures.append("Missing-owner mode needs a genuinely incomplete isolated original set")
	game = Main.instantiate()
	root.add_child(game)
	await _frames(3)
	game._show_menu()
	var source := FileAccess.open(FIXTURE, FileAccess.READ)
	var save := FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	if not source or not save:
		fixture_failures.append("Existing campaign fixture could not be opened")
		_finish()
		return
	save.store_buffer(source.get_buffer(source.get_length()))
	save.close()
	source.close()
	# The real public entry is independently observed first. The protected
	# headless inspection below constructs the normal production projections.
	var before := FileAccess.get_sha256(game.SAVE_PATH)
	game._show_menu()
	var visits := {}
	for action: String in ["continue","new_game","imperial_city_exploration"]:
		game.ui.action_requested.emit(action,{})
		await _frames(2)
		var notice: Button
		for button: Button in game.ui._screen.find_children("*","Button",true,false):
			if button.text == "Zum Hauptmenü" and button.is_visible_in_tree() and not button.disabled:
				notice = button
				break
		visits[action] = {"screen":str(game.screen),"return_button":is_instance_valid(notice),
			"session":bool(game.session_started),"city":is_instance_valid(game.city_exploration)}
		match action:
			"continue":
				if game.screen != "saved_life" or game.session_started or game.world.is_visible_in_tree() or not is_instance_valid(notice):
					guard_failures.append("Incomplete cast must preserve the real saved chronicle and hide the uncast world")
			"imperial_city_exploration":
				var tour = game.city_exploration
				if City.can_tour_architecture():
					if game.screen != "city_exploration" or not is_instance_valid(tour) or not tour.architecture_only or tour.market.available or tour.ambient_people != null or not tour.catalog.is_empty():
						guard_failures.append("Independent architecture tour must exclude adult models and shop actions")
					if is_instance_valid(tour):
						game._leave_city_exploration()
				elif game.screen != "cast_notice":
					guard_failures.append("Tour requires its own original city resources")
			"new_game":
				if not game._start_cast_problem().is_empty() and (game.screen != "cast_notice" or not is_instance_valid(notice) or game.session_started):
					guard_failures.append("Uncast opening requires a visible notice")
		if is_instance_valid(notice):
			notice.pressed.emit()
			await _frames(2)
			if game.screen != "menu":
				guard_failures.append("Cast notice failed to return to menu: "+action)
		else:
			game._show_menu()
	origins["public_menu"] = {"attempts":visits, "saved_bytes_unchanged":FileAccess.get_sha256(game.SAVE_PATH)==before,"menu_world_visible":game.world.is_visible_in_tree()}
	if not game._village_cast_ready() and (game.world.is_visible_in_tree() or FileAccess.get_sha256(game.SAVE_PATH) != before):
		guard_failures.append("Incomplete cast exposed the village or changed its stored campaign through a normal menu action")
	var campaign := Model.new()
	if not campaign.load_game(game.SAVE_PATH).get("ok",false) or campaign.data.player.age != 12:
		fixture_failures.append("Validated I-02 input campaign unavailable")
		_finish()
		return
	game.free()
	game = null
	var world := World.new()
	root.add_child(world)
	world.setup(campaign.data)
	world.set_active(true)
	await _frames(3)
	var domain_ids := {"decimus":"Dorfverwalter"}
	for npc: Dictionary in campaign.data.village.economy.people:
		domain_ids[str(npc.id)] = str(npc.profession)
	for id: String in domain_ids:
		_figure("village_story",id,domain_ids[id],world.village_life_world.actors.get(id))
	for item: Dictionary in Layout.RESIDENTS:
		_figure("village_frontier",item.id,item.occupation,world.population.actors.get(item.id))
	var village_count: int = domain_ids.size() + Layout.RESIDENTS.size()
	if village_count < 41:
		fixture_failures.append("The existing 41-person village roster is incomplete")
	if missing_owner.is_empty():
		var inn = world.regional_terrain.waystation
		inn.update_nearby(Vector3(Waystation.COUNTER.x,1,Waystation.COUNTER.y),campaign.data.village.economy.get("freight",{}),0.0)
		var tertia := inn.find_child("Tertia",true,false) as Person
		_figure("waystation","road:weidenhof_tertia","Verkäuferin",tertia.get_parent() if is_instance_valid(tertia) else null,tertia)
	world.free()
	if not missing_owner.is_empty():
		var still := preload("res://scripts/ui/approved_resident_view.gd").new()
		root.add_child(still)
		var other := "vibius" if missing_owner == "sextus" else "sextus"
		if not still.present(other):
			fixture_failures.append("Intact original gallery preview missing: "+other)
		if still.present(missing_owner) or is_instance_valid(still.model) or not still.model_path.is_empty():
			guard_failures.append("Gallery reused an incomplete or previously viewed adult model")
		still.free()
		_finish()
		return
	# Separate headless inventory. Neither city is presented to the player.
	var market := City.new()
	market.persist = false
	market.campaign = campaign
	market.campaign_path = "user://casting_inventory_city.json"
	root.add_child(market)
	await _frames(5)
	await _campaign_city(market)
	market.free()
	var imperial := City.new()
	imperial.persist = false
	imperial.start_at_colosseum = true
	root.add_child(imperial)
	await _frames(5)
	_imperial_city(imperial)
	imperial.free()
	var district := District.instantiate()
	root.add_child(district)
	await _frames(2)
	for shop: Dictionary in Trade.shop_catalog():
		var person: Person = district._merchants.get(shop.id)
		_figure("district_merchant", "merchant_" + str(shop.id), str(shop.get("label",shop.id)), person.get_parent() if is_instance_valid(person) else null, person)
	district.free()
	_finish()


func _meshes(figure: Node) -> int:
	if not is_instance_valid(figure):
		return 0
	var count := 0
	for mesh: MeshInstance3D in figure.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh != null and mesh.is_visible_in_tree():
			count += 1
	return count


func _role(scope: String, id: String, job: String) -> Dictionary:
	var ticket := scope + "/" + id
	var has_parts: bool = authority.get(id,{}).get("complete",false)
	# A presentation-only slot cannot borrow a named owner's face.
	var approved := scope == "village_story" and has_parts
	var row := {"id":id,"occupation":job,"cast_complete":approved,"observed":false,"visible_meshes":0}
	roles[ticket] = row
	if not approved:
		roster_missing.append(ticket)
	return row


func _figure(scope: String, id: String, job: String, actor: Node, direct: Person = null) -> void:
	var ticket := scope + "/" + id
	var row := _role(scope,id,job)
	if not is_instance_valid(actor):
		fixture_failures.append("Existing gameplay body missing " + ticket)
		return
	var fig := direct if is_instance_valid(direct) else actor.get_node_or_null("Figure") as Person
	if not is_instance_valid(fig):
		fixture_failures.append("No runtime resident projection " + ticket)
		return
	row.observed = true
	row.actor_visible = (actor as Node3D).is_visible_in_tree()
	row.initial_path = fig.active_model_path
	row.identity = fig.resident_id
	row.lods = []
	var prior := fig.detail
	for tier in 4:
		fig._reload(tier)
		var meshes := _meshes(fig)
		var scene := fig.body.scene_file_path if is_instance_valid(fig.body) else ""
		row.visible_meshes = maxi(row.visible_meshes,meshes)
		row.lods.append({"tier":tier,"path":fig.active_model_path,"instanced_scene":scene,"visible_meshes":meshes})
		if row.cast_complete:
			var matching := fig.resident_id == id and fig.active_model_path == _owner_path(id,tier) and scene == fig.active_model_path
			if not matching or (row.actor_visible and meshes == 0):
				guard_failures.append(ticket + " source or visible mesh failed LOD " + str(tier))
		elif meshes > 0:
			guard_failures.append(ticket + " uncast geometry visible in LOD " + str(tier))
		if not authority.has(id) and (_is_owner_path(fig.active_model_path) or _is_owner_path(scene)):
			guard_failures.append(ticket + " borrowed a named owner model")
	if prior in [0,1,2,3]:
		fig._reload(prior)


func _is_owner_path(path: String) -> bool:
	return path.begins_with("res://assets/meshy/characters/unit_legacy_blacksmith_") or path.begins_with("res://assets/meshy/characters/unit_legacy_tunic_villager_")


func _campaign_city(city: City) -> void:
	if not is_instance_valid(city) or not is_instance_valid(city.resident_view) or city.living_city == null:
		fixture_failures.append("Campaign city did not start its authoritative residential simulation")
		return
	var life = city.living_city.life
	var view = city.resident_view
	for frame in 45:
		view._physics_process(1.0/60)
	var professions := {}
	var actual_profiles := {}
	var initial_streamed: int = view.actors.size()
	for index in life.state.residents.size():
		var npc: Dictionary = life.state.residents[index]
		if life.age(npc) < 18:
			continue
		var id := Population.resident_id(index)
		var job := str(npc.get("role",""))
		professions[job] = int(professions.get(job,0)) + 1
		var added := false
		if not view.actors.has(index) and not actual_profiles.has(job):
			# Test one real member of each profession at their own saved position.
			# The normal materializer retains its geometry and walkability tests.
			var point: Vector3 = life.position_of(index,int(life.state.t))
			if point.is_finite():
				added = view._materialize(index,npc,point)
		if view.actors.has(index):
			_figure("campaign_city",id,job,view.actors[index])
			actual_profiles[job] = id
			if added:
				view._retire(index)
		else:
			_role("campaign_city",id,job)
	origins.campaign_city = {"total_population":life.state.residents.size(),"adult_professions":professions,"nearby_at_entry":initial_streamed,"streamed_professions":actual_profiles}
	if actual_profiles.size() != professions.size():
		fixture_failures.append("Required city occupations missing native body observations: "+str(professions.keys().filter(func(job): return not actual_profiles.has(job))))
	if professions.is_empty():
		fixture_failures.append("Missing city employment catalogue")
	for watchman: Dictionary in Watch.roster(city.campaign.data):
		var row := _role("market_watch",str(watchman.uid),str(watchman.rank))
		row.name = watchman.name
		row.observed = is_instance_valid(city.street_watch)
		if row.observed and _meshes(city.street_watch) > 0 and not row.cast_complete:
			guard_failures.append("Visible uncast market watch "+str(watchman.uid))
	_raw_city(city)


func _raw_city(city: Node) -> void:
	var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(city.crowd.LAYOUT))
	if not document is Dictionary or not document.get("entries") is Array:
		fixture_failures.append("Historical city layout catalogue missing")
		return
	for desc: Dictionary in document.entries:
		var key := "city_layout/" + str(desc.id)
		var row: Dictionary = roles.get(key,{})
		if row.is_empty():
			row = _role("city_layout",str(desc.id),str(desc.get("role","")))
			row.source_pattern = desc.path
		for index in city.crowd.entries.size():
			if city.crowd.entries[index].id != desc.id:
				continue
			row.selected_by_streamer = true
			if city.crowd.active.has(index):
				var actor: Node = city.crowd.active[index]
				row.observed = true
				row.visible_meshes = _meshes(actor)
			if not row.cast_complete:
				guard_failures.append(key+" uncast standalone PackedScene remains eligible for streaming")


func _imperial_city(city: Node) -> void:
	if not is_instance_valid(city.ambient_people):
		fixture_failures.append("Normal imperial city ambient population missing")
	else:
		origins["imperial_default_market_pairs"] = city.ambient_people.citizens.size()
		# The highest supported profile configures the whole six-pair catalogue.
		var configuration: Dictionary = city.ambient_people.setup(city.get_node("RomanCity"),city.camera,"very_high")
		if not configuration.get("ok",false) or city.ambient_people.citizens.size() != 6:
			fixture_failures.append("Imperial market cannot instantiate its six authored pairs")
		for pair: Dictionary in city.ambient_people.citizens:
			for who: String in ["vendor","visitor"]:
				var fig: Person = pair[who+"_figure"]
				_figure("imperial_market",who+"_"+str(pair.shop),who,fig.get_parent(),fig)
	_raw_city(city)


func _finish() -> void:
	var summary := {}
	for key: String in roles:
		var scope := key.get_slice("/",0)
		if not summary.has(scope):
			summary[scope] = {"required":0,"approved":0,"observed":0,"visible":0}
		var row: Dictionary = roles[key]
		summary[scope].required += 1
		summary[scope].approved += int(bool(row.cast_complete))
		summary[scope].observed += int(bool(row.observed))
		summary[scope].visible += int(int(row.visible_meshes)>0)
	var guard_ok := guard_failures.is_empty() and fixture_failures.is_empty()
	var cast_ok := guard_ok and roster_missing.is_empty()
	var data := {"fixture_failures":fixture_failures,"schutz_ok":guard_ok,"besetzung_vollstaendig":cast_ok,"guard_failures":guard_failures,
		"unbesetzte_rollen":roster_missing,"originale":authority,"gruppen":summary,"rollen":roles,"stadt":origins,"fehlendes_original":missing_owner}
	if not report.is_empty():
		var file := FileAccess.open(report,FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(data,"  "))
			file.close()
		else:
			fixture_failures.append("Cannot write the casting report")
	print("ADULT_CAST_INVENTORY ",JSON.stringify({"protected":guard_ok,"casting_complete":cast_ok,"required":roles.size(),"missing":roster_missing.size(),"guard_errors":guard_failures.size(),"fixtures":fixture_failures,"groups":summary}))
	if is_instance_valid(game):
		game.free()
	quit(0 if cast_ok else 1)
