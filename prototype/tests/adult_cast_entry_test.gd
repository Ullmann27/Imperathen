extends SceneTree
## Exercise the same entry points as the menu and confirm a held scene never overwrites a life.
const Entry := preload("res://main.tscn")
const Checkpoint := preload("res://scripts/cinematic/opening_checkpoint.gd")
const Childhood := preload("res://scripts/story/village_childhood.gd")
const Support := preload("res://tests/i03_support.gd")
const Model := preload("res://scripts/domain/world_model.gd")
var failures: Array[String] = []
var count := 0

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	count += 1
	if not value:
		failures.append(label)
		printerr("CAST_ENTRY_FAILURE ", label)

func _run() -> void:
	# The scratch save belongs to the isolated test. Simulate an existing
	# session whose contents the cast preflight must not load, truncate or migrate.
	var save := "user://imperathen_campaign.json"
	var paths := [save, save + ".bak", Checkpoint.PATH]
	var sentinel := "Gespeicherter Testlebenslauf vor der Modellprüfung"
	for path: String in paths:
		if FileAccess.file_exists(path):
			quit(2)
			return
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(sentinel)
		file.close()
	var game := Entry.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.ui._finish_intro()
	await process_frame
	_check(game.screen == "menu" and not game.world.visible, "menu does not show the unfinished village")
	for action: String in ["new_game","confirm_new_game"]:
		game._on_ui_action(action, {})
		_check(game.screen == "cast_notice" and not game.session_started, "visible missing first-scene cast for " + action)
		game._on_go_back_requested()
		_check(game.screen == "menu", "back from " + action)
	game._on_ui_action("continue", {})
	_check(game.screen == "save_notice" and not game.session_started, "invalid primary and backup report the actual loading error")
	game._on_go_back_requested()
	for action: String in ["city_exploration","imperial_city_exploration"]:
		game._on_ui_action(action, {})
		await process_frame
		var city = game.city_exploration
		_check(game.screen == "city_exploration" and is_instance_valid(city), "real stand-alone tour " + action)
		if is_instance_valid(city):
			_check(city.architecture_only and city.city_available and city.youth_available and city.figure.active_model_path.begins_with("res://assets/characters/hero_meshy_italia_"), "original city and walking youth " + action)
			_check(city.arena_rehearsal == null and city.catalog.is_empty() and city.ambient_people == null and not city.crowd.is_inside_tree() and city.resident_view == null and city.street_watch == null, "no uncast city actor or model park " + action)
			_check(not city.market.available and not city._bag_button.visible, "no personless city trade " + action)
			city._open_market(false)
			_check(not city.market.is_open() and is_instance_valid(city.get_node_or_null("FlavianAmphitheatre")), "real dated monument and closed shop " + action)
			var before: Vector3 = city.player.position
			city._touch_move.y = -1.0
			for i in 45:
				await physics_frame
			_check(city.player.position.distance_to(before) > .3, "normal controls move the original player " + action)
			game._leave_city_exploration()
			await process_frame
		_check(game.screen == "menu" and not game.world.visible and not game.session_started, "tour returns to menu " + action)
	game._on_ui_action("preview_prologue", {})
	_check(game.screen == "opening" and game.opening_sequence.id == "i00_aquileia" and not game.session_started, "read-only I-00 starts from menu")
	game._opening_skip()
	game._opening_next()
	await process_frame
	_check(game.screen == "menu" and not game.session_started and not game.world.visible, "prologue returns without entering the family mission")
	game._on_ui_action("world_workshop", {})
	await process_frame
	_check(game.screen == "world_workshop" and is_instance_valid(game._world_workshop), "settlement workshop remains accessible")
	game._leave_world_workshop()
	await process_frame
	_check(game.screen == "menu", "workshop can return")
	for path: String in paths:
		_check(FileAccess.get_file_as_string(path) == sentinel, "save intact " + path)
	var original := FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/handoff_i02_correct_v5.json")
	var valid_backup := FileAccess.open(save + ".bak", FileAccess.WRITE)
	valid_backup.store_buffer(original)
	valid_backup.close()
	game._on_ui_action("continue", {})
	_check(game.screen == "saved_life" and not game.session_started and not game.world.visible, "recover genuine campaign through its validated backup")
	var world_id := str(game.model.data.world_id)
	var position: Variant = game.model.data.player.duplicate(true)
	game._on_ui_action("saved_chronicle", {})
	_check(game.screen == "saved_chronicle" and game.ui._view_state == "journal" and str(game.ui._state.world_id) == world_id, "Codex reads the restored campaign")
	game.ui._show_journal(false, "people")
	var back: Button = game.ui._screen.find_child("CodexResume",true,false)
	_check(is_instance_valid(back) and back.text == "Zum Spielstand", "each archive tab returns to the saved life")
	game._on_ui_action("save", {})
	game._on_go_back_requested()
	_check(game.screen == "saved_life", "Android back from the Codex")
	game._on_ui_action("atlas", {})
	_check(game.screen == "atlas" and not game.atlas.demo and game.atlas.data == game.model.data.strategy and not game.atlas.can_act, "young player's actual historical atlas without premature campaign actions")
	game._on_go_back_requested()
	_check(game.screen == "saved_life", "historical atlas returns to the same saved life")
	game._on_go_back_requested()
	_check(game.screen == "menu" and not game.session_started and game.model.data.player == position, "menu return preserves stored position and ends no live session")
	_check(FileAccess.get_file_as_string(save) == sentinel and FileAccess.get_file_as_bytes(save+".bak") == original and FileAccess.get_file_as_string(Checkpoint.PATH) == sentinel, "browsing recovered save and Android back preserve all three files")
	# Reach the individual Sextus lesson from the real I-02 backup, via
	# authored command targets and choices. No quest field is fabricated.
	var forge := Model.new()
	_check(forge.load_game(save).ok, "read the genuine childhood fixture")
	var reached := false
	for i in 70:
		var step := Childhood.view(forge.data)
		if step.get("stage") == "i04_topic":
			reached = true
			break
		if not _advance_to_workshop(forge, step):
			break
	_check(reached, "arrive at Sextus' anvil through actual mission commands")
	if reached:
		var stored := forge.save_game(save)
		_check(stored.ok, "persist the genuine I-04 anvil stage")
		var before := FileAccess.get_sha256(save)
		game._show_menu()
		game._on_ui_action("continue", {})
		await process_frame
		_check(game.screen == "playing" and game.session_started and game.world.is_visible_in_tree() and game._partial_village, "ordinary Continue enters the saved playable anvil visit")
		_check(game._available_speaker("sextus") and game.world._figure.active_model_path.begins_with("res://assets/characters/hero_meshy_italia"), "original Sextus and original playable youth on the live world")
		var life: Dictionary = game.model.data.duplicate(true)
		game._on_world_action("village_npc", {"npc_id":"cassia"})
		_check(game.screen == "playing" and game.model.data == life, "unavailable Cassia cannot talk or change a relationship")
		game._on_world_action("frontier_talk", {"npc_id":"aelia"})
		_check(game.screen == "playing" and game.model.data == life, "unavailable frontier resident cannot talk")
		_check(before == FileAccess.get_sha256(save), "loading does not change the stored anvil stage")
		game._on_world_action("village_npc", {"npc_id":"sextus"})
		_check(game.screen == "village_dialog" and game.village_npc == "sextus", "real reachable Sextus conversation")
		game._on_ui_action("village_command", {"command":"village_childhood_action", "args":{"action_id":"i04_topic_craft"}})
		_check(game.model.data.village.childhood.screenplay.i04_topic == "craft", "the authored dialogue button actually commits the smith choice")
		if not game.AdultCast.complete("silvanus"):
			_check(not game.session_started and not game.world.visible and game.screen == "saved_life", "at the missing father the normal smith visit stops after the committed action")
		var restored := Model.new()
		_check(restored.load_game(save).ok and Childhood.current_step(restored.data).id == "apprentice_permission" and restored.data.village.childhood.screenplay.i04_topic == "craft", "fresh load retains the choice and the next required actor")
	game.queue_free()
	await process_frame
	print("ADULT_CAST_ENTRY ", count - failures.size(), "/", count, " ", failures)
	quit(0 if failures.is_empty() else 1)


func _advance_to_workshop(model, step: Dictionary) -> bool:
	var id := str(step.get("stage",""))
	if id.begins_with("i03_"):
		return Support.play_stage(model).ok
	if not step.has("point") or step.get("actions",[]).is_empty():
		return false
	var at: Vector2 = step.point
	model.set_player_position(Vector3(at.x, 1.35, at.y))
	var npc := str(step.get("target_npc",""))
	if not npc.is_empty() and not bool(Childhood.relationship(model.data,npc).get("met",false)):
		model.execute("village_talk",{"npc_id":npc,"choice":"meet"})
	step = Childhood.view(model.data)
	var action := str(step.actions[0].payload.action_id)
	if id == "i04_work":
		action = "i04_watch"
	return model.execute("village_childhood_action",{"action_id":action}).ok
