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
const WatchSoldier := preload("res://scripts/visuals/watch_meshy_soldier.gd")
const Crowd := preload("res://scripts/world/city_exploration_crowd.gd")
const Characters := preload("res://scripts/visuals/meshy_character_registry.gd")
const CastReport := preload("res://scripts/visuals/adult_cast_report.gd")
const FIXTURE := "res://tests/fixtures/mission_bridge_data/handoff_i02_correct_v5.json"
# Independent source receipts: docs/44_integration/evolution/asset-{sextus,vibius}-stage.json
# and, for every named resident with a Meshy figure of their own, MANIFEST.sha256 of the
# public archive branch figuren-archiv-20261204 (f09c95ff), runtime/prototype/assets/meshy/characters/.
# The town pool cast on 04.12.2026 (hilarus to livia) is pinned to the build manifest of the private
# figure backup stadtfiguren_gebaut_20261204 (stadtfiguren_gebaut_20261204_MANIFEST.tsv, commit 3a41a606).
# These pins are kept apart from the runtime registry on purpose: a figure only counts as cast
# when the installed bytes equal the archived Meshy original.
const OWNER := {"sextus":"unit_legacy_blacksmith", "vibius":"unit_legacy_tunic_villager", "julia":"story_julia", "silvanus":"story_silvanus", "aurelia":"story_aurelia", "decimus":"story_decimus", "cassia":"story_cassia", "severus":"story_severus", "magister_titus":"story_titus", "gaius":"story_gaius", "felix":"story_felix", "octavia":"story_octavia", "hilarus":"story_town_freedman", "marcellus":"story_town_servant", "leontius":"story_town_farmer", "cassian":"story_town_greying_man", "titus":"story_town_cloth_merchant", "naso":"story_town_townsman", "livia":"story_town_woman"}
const HASHES := {
	"sextus":["9087d2b653bde81b6a3542d30561884fabc6b83b9070219922a2dd39e90f0a8d","b0fd3b707dc099fc26c0b09d719b1a29708304de9aeb9caefed672055dee1996","74350801003b757b615507b98d34f003cf7d1396bb0460424bb0421eae152b00","df96173a9ee3f46805cf6d96324e7dadfd32fe994107529fb0e267f19b1495eb"],
	"vibius":["38def67d17497244ea9b066f137480c106f97c40a55e833861253c5e4dece9b0","dd92e8f710dab8a06582586a4a8be96ee9bc0975f305244a3fdb790e88caa487","51a40cf1fc1532f257a4f95402da2c8be717e41342aae5d369756560cf2a010c","18277372f3b3bf56665e1461b57e6b2b422820aac464151a0012a223d62d5c86"],
	"julia":["be1e8df75a4556743fd00d532988861e5be5400d095380246355070954b0e731","5df40414dab0dfa37a982427240f6cfbd57c0672eed17737e2a2bcc757884d2b","d0f17def5027c38093aac84955fa7926e0798f3c7afcbe7f05475379229a8ae9","b1e6239412b30de1b2db2926d1613145e026d323d77d6b9acbc5f356667a0eaa"],
	"silvanus":["c8d7c139ee7f1e2ab2474eb83920cd81fc57c2e70f01f2ceb6bc636b3a652da7","72e11bd3c650b8795a384bc37b2e1c37ed2a9299f6bd4344f047daa81305a291","91bc689da211265a6f4b4951d483af9ed7adb9f8c383d116131a18d8fb2822d6","ff4abd021070db049286d9f0395eb72e74434a42bab6455ad230fef6cf0f363a"],
	"aurelia":["e432c855a25e2b2a40b9b23d7705b9a1b31b8dc613fb42b943f8600bb30e1cf7","c808e0923f1806f5ac0023a945629b31e5d9f6e3e43858ffef6a0c17e0b07da1","55c6c1cfb38c78fd0c40a09b92bbc5cbc7a083274725d1bb5483c58bf7256d3d","5267fd88b21212b088f55b83cc53090b542387498291358326c4c574b2b80b7d"],
	"decimus":["814ad674a83218a3847a6a914a195483a506a1872f5f2f0135a55b1c8b473adb","26c02129b68b25fefd94b7f935fe08ad55103680cb580ff8d4ac672f969fb07d","1ea023fecec9e9f855b3f84bb2319c925cf6486773c6384e4ecdcffe00710174","6cf65d1d73fc8e38392ecdfc161a1e705343baae03e4238a68c5f970d1f2ad89"],
	"cassia":["b55a1f7342ac5b8dd41d76ca0a3bcf8c9c7d6a83af326dc61ac70fffaf5cf3e3","507a2c3b8cfa2d54893193f1960e1ecf643c8ba34c52e4f2148c8f5c828b8c29","92aa21bb6b7c8f8f9de5192da2729a1b1a3e4d06549a3336f09d978f9e352a2d","335d72a69f391a5bd3746468cbe07f8e1d0df23b6860bdc5dc02b77f23bb4960"],
	"severus":["b0a692348beeb2f786839750b7706f1e421f02e132cc63a54016ca35bc8f885c","2cc311b194e99d1331404cf463f6475d7e0e19c794d9b7272975c34c9dbc3ab4","e2e78652e89daea92f381f9678d00100c27379678e53162555c28a0b03ae4a49","f98e1baa1911beb84408e6802051f12183a0e93774357476536774691ab8f5d6"],
	"magister_titus":["793f700c71399df6a93f3882a8cfc94db3eba4ca42ed058afc6402e7c5d16cc3","5b3e260ed2a5dd1e28d70b373428fa346b4e589f34fde8aa98b3cb6e1207fdde","1778d9ec849321548e9c5f84e3583afda3adbc2607dee854577f5cd6651bfd6f","9b96138d987bf0baa7299b1eb3b886845c0ccb041a5f30d7872655bdb7808373"],
	"gaius":["8f55ffe26563a51a70b79386924822f4abcae322e67802b00a13b94c938412e1","b8327d9050f297de083c94aa4965311433af788f3957cb267addbdd69fa471da","1ffc6d093bef0912d76d85c0f3e99f34647fb0c5aef0179e6f027df7cc9dd72d","b6028c4168fb69892fea8103237c7623df74fc36f42a0f6ad05e65f252c727d2"],
	"felix":["32c4d02b236fc8f6a5d58a0cf4a9fc17d50df6dafcc858fd16a9dacfc99e7d26","906995a447385c2f0974fa801f53786880c4f0c8b18318e8aec8c652aca23216","76cf910344dc7444e0f04ccd9919b5b98684f84061ffc7b976e4738b9757951b","ed47f3abfb6b5ee9b798211c32d2c5d1c0322fc41503f37ab1a0505ce8244be5"],
	"octavia":["109965a5751a4fdae91cb6c720127913d82d94f4b5c59a06458ef5f5cf45108d","813d02987cdd709c8b4f2071ae33e2ab38d28f7c7dd54d8235e1b3d248ab2292","39e883978da5b3a9666f6ea6fc71a4556ba7904de607c8a7d707af179602abae","dd1dcf822927f8bb0422809b0887bfa8272ff85b98ce099c25da832b6a4f4451"],
	"hilarus":["b4bc72fbcc8c2a16230e103fe95bf955e3a294e73c9df275374e0b5dd9ec5de9","bc790efe6a4c951ac1d28445b1fe324ef6661589de8e2820392da0dd01bc3b7f","fe4772286f58128faf732190f1c8397a33d3a7110436c81ef3d7336e4a16957a","7c299a5f0ad669b95aedaa78722134adec9eba1e3777e452f988bdfb946855ad"],
	"marcellus":["5832294d9dbbb8a65047a44de5d99c0fc1334f282c58756f18690604871b9d28","3929d29480024ce80354354358df24db5975a2af10f826de951e3f2a59418016","d9e3aec59a4a3d27bf236dd02fd4ad880627f944f2435ad7f1c24aad03ef0f86","fe87b44bbd4caf036226a480a1d63c4a9dede97c47a4610eae7d638c5626960f"],
	"leontius":["37a36b7e8af5db3bed84d5475e51601e55c8f74a25da8a317acd262efe47df08","f7c3aecc754d1a5eddd49a1ad62cdbb7685d7826e16bbc000c3f904d5323742d","8f6e123d29dc8f4cf2e8358664cf606f86a497b5c4e5c61d28fa478845b38461","48ed182fa17ba01dfe063608c21bb1d9bd54af3a1db274627392e9663750ea57"],
	"cassian":["59c4174d4c9e0ba88d1e76c611a5294c5f43887d7e2eeae663aaf49040d90b6c","35c058e2e6918a6ec34002ad4213a56193d3ddf7468a85fe3eefef8a192b5679","793f54876773d95ccec62bbd22d7ef10f02f0a2dabd07a8c35a1c2249bf335ca","6c9b143f68d3f8d10e5a014759a2fef772a2291e42908cb669de7accf6570b85"],
	"titus":["52039315a0216e7a8da2006e077a3e1b8dd40c5fa303db0df56f2d7a893cea60","ec4835c8a87581cd6901ef8b00db1c6f479df822f710fd45e6133271686801ab","38805a01ebaae9d0d8419c34c91500dbaf14c4ffe3ec897b941dee1a83ea83c1","9837943566aaffca7c59a9f045b6d697cd9a20745043c28b099df6366590bab9"],
	"naso":["1e46fbf11e522fecf82298412b1ea36f46e179da916b772cd539042f1a5f6681","cba712296ce5b91d1062fd3bb7c104b70306e7b64d81bd0af49ccba3014d5f22","a833ecbdd0603f5b5caf6ea2da83a4a20d05ab792739d8f7635b1a5ced4dc271","86fb5f4f23e5c03cee06f222639fc0b035ec9db58abd3307018d9edfba8af697"],
	"livia":["539a855d2211dc877265fc0f764f9678c11398d523e63d9c0611ef556a6c269a","574764d1ace4e963ad0827f98070da12b211eb477c9e98c5f0b01c1f7d12463c","b21da3ebe687309116f4d86e8f83ac05a7a50e043269e62de7e92ddfa470ac3c","c6d2f06b1e6273bf9cb77020a2863aebcd137e02682ad5c65c84837a6acc16d9"],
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
				# A saved childhood chapter may resume in a partly cast village (main.gd
				# _continue_game, _partial_village). Every uncast resident must then be
				# absent; that is measured per role on the real projection below. Any
				# other incomplete state keeps the saved chronicle and hides the world.
				var partial_resume: bool = game.screen == "playing" and game.session_started and bool(game._partial_village) and game._supported_village_chapter()
				var chronicle: bool = game.screen == "saved_life" and not game.session_started and not game.world.is_visible_in_tree() and is_instance_valid(notice)
				visits[action]["partial_village"] = partial_resume
				var resumed: bool = game.screen == "playing" and game.session_started
				if not (resumed if game._village_cast_ready() else (partial_resume or chronicle)):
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
	# Only a named Valdora resident can be cast, and only with the pinned figure of
	# their own id (story people and the residents of the village layout alike).
	# A presentation-only slot (city, market, merchant, waystation) cannot borrow a
	# named owner's face.
	var approved := scope in ["village_story","village_frontier"] and has_parts
	# Casting decision by Heinz, 10.12.2026: the commissioned Meshy fighters of
	# COMBAT_CAST (officer, spearman, legionary; first admitted for the I-00
	# legion) may play the market watch. Only that scope, and only while every
	# one of them is installed with all four tiers (WatchSoldier.cast_complete).
	if scope == "market_watch":
		approved = WatchSoldier.cast_complete()
	# Casting decision by Heinz, 11.12.2026 ("Erwachsene ohne eigenes Modell nicht
	# pauschal ausblenden"): an unnamed soldier place of the city layout is played
	# by the commissioned fighter of his role (Crowd.MILITARY_ROLES), the same
	# figures as the watch. Only those places, only with all four tiers installed.
	if scope == "city_layout" and Crowd.MILITARY_ROLES.has(job):
		approved = Cast.combat_complete(str(Crowd.MILITARY_ROLES[job]))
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
	# Every named person's own Meshy figure, pinned here or not yet cast
	# (story_marcus, later story_* deliveries): no other slot may wear it.
	if path.begins_with("res://assets/meshy/characters/story_"):
		return true
	for asset: String in OWNER.values():
		if path.begins_with("res://assets/meshy/characters/" + asset + "_"):
			return true
	return false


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
			row.streamed_pattern = str(city.crowd.entries[index].path)
			if row.cast_complete and Crowd.MILITARY_ROLES.has(str(desc.get("role",""))):
				var fighter := Cast.combat_asset(str(Crowd.MILITARY_ROLES[desc.role]))
				if row.streamed_pattern != Characters.family_prefix(fighter) + "%d.glb":
					guard_failures.append(key+" streams another body than its role's commissioned fighter")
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
		"unbesetzte_rollen":roster_missing,
		# Decision by Heinz, 11.12.2026: missing figures are reported explicitly,
		# as the running game reported them (adult_cast_report.gd).
		"gemeldete_fehlende_benannte":CastReport.named_rows(),"gemeldete_leere_plaetze":CastReport.unnamed_rows(),"originale":authority,"gruppen":summary,"rollen":roles,"stadt":origins,"fehlendes_original":missing_owner}
	if not report.is_empty():
		var file := FileAccess.open(report,FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(data,"  "))
			file.close()
		else:
			fixture_failures.append("Cannot write the casting report")
	print("ADULT_CAST_INVENTORY ",JSON.stringify({"protected":guard_ok,"casting_complete":cast_ok,"required":roles.size(),"missing":roster_missing.size(),"guard_errors":guard_failures.size(),"fixtures":fixture_failures,"groups":summary}))
	print("ADULT_CAST_REPORTED ",JSON.stringify({"named":CastReport.named_rows(),"places":CastReport.unnamed_rows()}))
	if is_instance_valid(game):
		game.free()
	quit(0 if cast_ok else 1)
