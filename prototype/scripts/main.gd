extends Node

const Survival := preload("res://scripts/domain/player_survival.gd")
const Provisions := preload("res://scripts/city_trade_catalog.gd")
const AudioBuses = preload("res://scripts/audio/audio_buses.gd")
const DialoguePlayer = preload("res://scripts/audio/dialogue_player.gd")
const VoiceLines = preload("res://scripts/audio/voice_lines.gd")
const FaceDriver = preload("res://scripts/audio/face_driver.gd")
## Meshy story faces turn their JawOpen morph 6 deg (add_face_shapes.py); the
## FaceDriver speech range is 13 deg, so their morph is scaled by 13/6.
const MESHY_JAW_MORPH_GAIN := 13.0 / 6.0
const ModelScript = preload("res://scripts/domain/world_model.gd")
const GearMarket = preload("res://scripts/domain/gear_market.gd")
const WorldScript = preload("res://scripts/world/game_world.gd")
const Allegiance = preload("res://scripts/domain/campaign_allegiance.gd")
const TravelParty = preload("res://scripts/domain/travel_party.gd")
const UIScript = preload("res://scripts/ui/game_ui.gd")
const AtlasScreen = preload("res://scripts/strategy/atlas_screen.gd")
const Seasons = preload("res://scripts/strategy/season_campaign.gd")
const Origins = preload("res://scripts/strategy/origins.gd")
const ValleyScene = preload("res://scripts/tactics/valley_scene.gd")
const OpeningStory = preload("res://scripts/story/opening_story.gd")
const MissionCinematics = preload("res://scripts/story/mission_cinematics.gd")
const OpeningDirector = preload("res://scripts/cinematic/opening_director.gd")
const OpeningOverlay = preload("res://scripts/ui/opening_overlay.gd")
const OpeningCheckpoint = preload("res://scripts/cinematic/opening_checkpoint.gd")
const VillageLife = preload("res://scripts/story/village_life.gd")
const VillageEconomy = preload("res://scripts/domain/village_economy.gd")
const CombatActions = preload("res://scripts/domain/combat_actions.gd")
const MoveUnlocks = preload("res://scripts/domain/move_unlocks.gd")
const Childhood = preload("res://scripts/story/village_childhood.gd")
const NpcBehavior = preload("res://scripts/domain/npc_behavior.gd")
const CityExploration = preload("res://scripts/world/city_exploration.gd")
const WorldWorkshopScene = preload("res://scenes/world_expansion/preview.tscn")
const RegionalSurvey := preload("res://scripts/world/land/regional_survey.gd")
const I01 = preload("res://scripts/story/i01_three_cups.gd")
const I01Film = preload("res://scripts/story/i01_film.gd")
const I03 = preload("res://scripts/story/i03_shortcut.gd")
const I03Film = preload("res://scripts/story/i03_film.gd")
const I04Film = preload("res://scripts/story/i04_film.gd")
const MarcusModel := preload("res://scripts/visuals/marcus_model.gd")
const MarcusArenaScene := preload("res://scripts/world/marcus_arena.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
const VillageLayout := preload("res://scripts/world/village/village_layout.gd")
const VillageTalks := preload("res://scripts/world/village/village_talks.gd")
const CAST_NOTICE := "Die individuellen Erwachsenenmodelle für diesen Bereich sind noch in Arbeit."
const SAVE_PATH = "user://imperathen_campaign.json"

var model
var world
var ui
var screen := "intro"
var mode := "person"
var _drink_remaining := 0.0
var _drink_origin := Vector3.ZERO
var atlas
var atlas_return := ""
var valley
var valley_demo := false
var session_started := false
var _partial_village := false:
	set(value):
		_partial_village = value
		# Residents without a figure of their own are absent, not unseen.
		if is_instance_valid(world):
			world.set_withhold_unseen(value)
var _prologue_preview := false
var refresh_pending := true
var refresh_elapsed := 0.0
var autosave_elapsed := 0.0
var last_story_id := ""
var command_serial := 0
var run_id := ""
var opening_director
var _last_character_view: Dictionary = {}
var opening_voice := DialoguePlayer.new()
var opening_voice_duration := 0.0
# Films and ordinary conversations share the one existing DialoguePlayer.
var _live_dialogue_screen: String = ""
var _live_dialogue_key: String = ""
var _live_dialogue_speaker: String = ""
var _live_dialogue_queue: Array[String] = []
var _live_dialogue_figure: Node3D
var _live_performers: Array[Node3D] = []
var _live_dialogue_body: Node3D
var _live_dialogue_paused: bool = false
var _speech_face_figure: Node3D
var _speech_forced_detail: bool = false
var _mission_notice_text: String = ""
var opening_overlay
var opening_sequence: Dictionary = {}
var opening_index := 0
var opening_elapsed := 0.0
var opening_paused := false
## Title-to-I-00 bridge time (opening_director.begin_intro_bridge); -1 = none.
var opening_bridge_elapsed := -1.0
var opening_manual := false
var opening_checkpoint_failed := false
## Index of the next unfired cue of the current film beat (room sound).
var _film_cue_cursor := 0
var pending_opening: Dictionary = {}
var frontier_npc := ""
var village_npc := ""
var _village_talk: Dictionary = {}
var village_tab := "overview"
var gear_shop := "market"
var simulation_elapsed := 0.0
var city_exploration
const HarborVisit := preload("res://scripts/world/port_visit.gd")
const HarborStory := preload("res://scripts/domain/port_journeys.gd")
var _map_journey_intent := ""
var _map_trips: Dictionary = {}
var harbor: HarborVisit
var _marcus_arena: MarcusArenaScene
var _world_workshop: Node3D
var _survey: RegionalSurvey
var _survey_return := ""
var _workshop_paused_for_focus := false
var _campaign_market_visit := false
## True only while a film choice beat commits its childhood action.
var _film_committing := false
## A physical well action is transient. Only its completed presentation may
## submit the existing childhood command to the authoritative WorldModel.
var _pending_well_action: Dictionary = {}
var _jug_handoff_committing := ""
var _well_committing := false
var _new_life_from_archive := false


func _init() -> void:
	add_child(opening_voice)


func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	get_window().go_back_requested.connect(_on_go_back_requested)
	run_id = "%s_%s" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	model = ModelScript.new()
	model.new_game()
	model.changed.connect(_mark_changed)
	model.player_rescued.connect(_on_player_rescued)
	world = WorldScript.new()
	add_child(world)
	world.setup(model.data)
	world.action_requested.connect(_on_world_action)
	world.i01_props.jug_action_finished.connect(_on_jug_action_finished)
	world.i01_props.transfer_contact.connect(_on_jug_contact.bind("father_morning"))
	world.i03_props.transfer_contact.connect(_on_jug_contact.bind("i03_service_bring"))
	model.combat_sight_check = world.combat_sight_clear
	model.confirmed_combat_contact.connect(_on_confirmed_combat_contact)
	model.npc_sight_check = world.npc_sight_clear
	model.combat_motion_check = world.combat_safe_motion
	model.npc_observations = world.npc_observations
	model.raid_observations = world.raid_observations
	world.set_raid_physics_authority(true)
	world.set_active(false)
	world.set_mode("city")
	ui = UIScript.new()
	add_child(ui)
	ui.action_requested.connect(_on_ui_action)
	world.hud_prompts = true
	world.set_quality(ui.get_quality())
	_setup_ambient()
	# The title sequence is opaque; the village is not drawn underneath it.
	world.hide()
	if "--city-test" in OS.get_cmdline_user_args() and CityExploration.has_admitted_public_cast():
		screen = "menu"
		_open_city_exploration()
		return
	ui.show_intro()
	if OS.is_debug_build() and OS.has_feature("android"):
		var diagnostics = preload("res://scripts/ui/android_village_diagnostics.gd").new()
		diagnostics.session = self
		add_child(diagnostics)
	print("IMPERATHEN_READY: Godot prototype, intro -> menu -> persistent frontier loop")


func _process(delta: float) -> void:
	_advance_live_dialogue()
	_advance_mission_notice()
	if screen in ["city_exploration", "port_visit", "world_workshop", "regional_survey", "marcus_arena", "saved_life", "saved_chronicle"]:
		return
	if screen == "opening":
		_opening_process(delta)
		return
	if screen == "atlas":
		return
	if screen == "valley":
		if not valley_demo and not valley.paused:
			autosave_elapsed += delta
			if autosave_elapsed >= 15:
				autosave_elapsed = 0
				_save(false)
		return
	if screen == "playing":
		world.set_frontier_time(float(model.data.world_seconds))
		# Compass, local map and the context action follow the live world.
		var navigation: Dictionary = world.navigation_view()
		if mode == "map":
			navigation["map_trips"] = _map_trips
		var player: Vector3 = world.get_player_position()
		navigation["coach_position"] = Vector2(player.x,player.z)
		navigation["coach_walking"] = world._movement_axis().length_squared() >= .01
		ui.update_navigation(navigation)
		autosave_elapsed += delta
		if autosave_elapsed >= 45.0:
			autosave_elapsed = 0.0
			_save(false)
	refresh_elapsed += delta
	if refresh_pending and refresh_elapsed >= 0.12:
		_refresh()


func _physics_process(delta: float) -> void:
	if screen != "playing" or not is_instance_valid(world):
		_drink_remaining = 0.0
		return
	if _drink_remaining > 0.0:
		_advance_drink(delta)
	# Geometry queries, authoritative motion and contact windows share the
	# physics clock. Rendering or a slow UI refresh cannot create extra hits.
	model.set_player_position(world.get_player_position())
	if Childhood.enabled(model.data):
		simulation_elapsed += delta
		var fighting := CombatActions.busy(model.data) or bool(model.data.village.raid.active) or bool(model.data.encounter.active)
		if fighting or simulation_elapsed + 0.000001 >= 0.1:
			_flush_simulation()
	else:
		model.advance(delta,world.take_survival_travel(),world.take_survival_sprint())
	world.sync_combat_state(model.data)


func _on_confirmed_combat_contact(event: Dictionary) -> void:
	if screen=="playing" and is_instance_valid(world) and is_instance_valid(ui):
		world.show_confirmed_impact(event,int(model.data.player.age),not bool(ui.opening_preferences().reduce_motion))


func _flush_simulation() -> void:
	if simulation_elapsed <= 0.0 or not is_instance_valid(world):
		return
	var elapsed := simulation_elapsed
	simulation_elapsed = 0.0
	model.set_player_position(world.get_player_position())
	var free_play := screen == "playing" and mode == "person" and _live_dialogue_screen.is_empty() and _mission_notice_text.is_empty()
	model.advance(elapsed,world.take_survival_travel(),world.take_survival_sprint(),free_play)
	world.sync_combat_state(model.data)


func _unhandled_input(event: InputEvent) -> void:
	if screen in ["port_visit","city_exploration", "marcus_arena"]:
		return
	if screen == "opening":
		return
	if event.is_action_pressed("ui_cancel"):
		if screen=="regional_survey":
			_leave_survey()
			get_viewport().set_input_as_handled()
			return
		if screen == "provisions":
			_pause()
			get_viewport().set_input_as_handled()
			return
		if screen in ["saved_life", "saved_chronicle", "cast_notice", "save_notice", "new_life_confirm", "menu"]:
			_on_go_back_requested()
			get_viewport().set_input_as_handled()
			return
		if screen == "world_workshop":
			_leave_world_workshop()
			get_viewport().set_input_as_handled()
			return
		if screen == "atlas":
			_leave_atlas()
			get_viewport().set_input_as_handled()
			return
		if screen == "playing":
			if mode == "map" and UIScript.guidance_chapter(model.data):
				_set_mode("person")
			else:
				_pause()
		elif screen == "paused":
			_resume()
		get_viewport().set_input_as_handled()


func _on_go_back_requested() -> void:
	if screen=="regional_survey":
		_leave_survey()
		return
	if screen=="port_visit" and is_instance_valid(harbor):
		harbor.pause_visit()
		return
	if screen == "provisions":
		_pause()
		return
	if screen == "new_life_confirm":
		_cancel_life_replace()
		return
	if screen in ["cast_notice","save_notice","saved_life"]:
		_show_menu()
		return
	if screen == "marcus_arena" and is_instance_valid(_marcus_arena):
		_marcus_arena.set_paused(not _marcus_arena.paused)
		return
	# The window signal is the single Android Back entry point. Handling the
	# preceding node notification too would process one request twice.
	if screen == "city_exploration" and is_instance_valid(city_exploration):
		if city_exploration.market.is_open():
			city_exploration.market.close()
		else:
			city_exploration.set_paused(not city_exploration.paused)
	elif screen == "world_workshop":
		_leave_world_workshop()
	elif screen == "opening" and is_instance_valid(opening_overlay):
		opening_overlay.handle_back()
	elif screen == "atlas":
		_leave_atlas()
	elif screen == "valley":
		_leave_valley()
	elif is_instance_valid(ui):
		ui.handle_back()


func _notification(what: int) -> void:
	if screen=="regional_survey" and is_instance_valid(_survey):
		if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
			_survey.set_process(false)
			_survey.pad.reset()
			_survey.look.reset()
		elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
			_survey.set_process(true)
		elif what==NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
		return
	if screen == "marcus_arena" and is_instance_valid(_marcus_arena):
		if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
			_marcus_arena.set_paused(true)
		elif what == NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()
		return
	if not _live_dialogue_screen.is_empty() and screen == _live_dialogue_screen:
		if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
			_live_dialogue_paused = true
			opening_voice.set_paused(true)
		elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
			_live_dialogue_paused = false
			opening_voice.set_paused(false)
	if screen == "world_workshop" and is_instance_valid(_world_workshop):
		if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
			if not _world_workshop.controller.motion_paused:
				_workshop_paused_for_focus = true
				_world_workshop.controller.motion_paused = true
		elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
			if _workshop_paused_for_focus:
				_world_workshop.controller.motion_paused = false
				_workshop_paused_for_focus = false
		elif what == NOTIFICATION_WM_CLOSE_REQUEST:
			# The workshop is a read-only preview entered from the menu.
			# Do not create or alter a campaign save when closing it.
			get_tree().quit()
		return
	if screen == "port_visit" and is_instance_valid(harbor):
		if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
			harbor.pause_visit()
		elif what==NOTIFICATION_WM_CLOSE_REQUEST:
			harbor.remember()
			if model.save_game(SAVE_PATH).ok: get_tree().quit()
		return
	if screen == "city_exploration" and is_instance_valid(city_exploration):
		if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
			city_exploration.set_paused(true)
		elif what == NOTIFICATION_WM_CLOSE_REQUEST:
			if city_exploration.save_state() == OK:
				get_tree().quit()
		return
	if screen == "opening" and what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_opening_set_paused(true)
		_write_opening_checkpoint(false)
		if session_started:
			_save(false)
		return
	if screen == "atlas" and is_instance_valid(atlas):
		if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
			if not atlas.demo and session_started:
				_save(false)
			return
	if screen == "valley" and is_instance_valid(valley):
		if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
			valley.paused = true
			valley.reset_gesture()
			if not valley_demo:
				_save(false)
			return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if session_started and screen == "playing":
			_pause()
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if session_started:
			if screen == "playing":
				_pause()
			_save(false)
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if session_started:
			if not _save(false).get("ok", false):
				_pause()
				return
		get_tree().quit()


func _on_player_rescued() -> void:
	# Return the live capsule before the next autosave samples its position.
	if not session_started:
		return
	if screen=="port_visit" and is_instance_valid(harbor):
		model.data.world_state.port_journeys.city = ""
		model.data.world_state.port_journeys.spot = [HarborStory.SPAWN.x, HarborStory.SPAWN.y]
		_close_harbor()
	world.return_home_after_collapse()
	model.set_player_position(world.get_player_position())
	model.save_game(SAVE_PATH)
	if screen == "city_exploration":
		_leave_city_exploration.call_deferred()
	ui.notify("Du bist ohnmächtig geworden. Nach zwei Stunden Versorgung wachst du zu Hause auf.")


const ValdoraFarm := preload("res://scripts/domain/valdora_farm.gd")
const LocalWeather := preload("res://scripts/domain/local_weather.gd")

func _show_provisions(feedback := "") -> void:
	if not session_started or not Survival.available(model.data):
		return
	screen = "provisions"
	var d: Dictionary = model.data
	var s: Dictionary = d.world_state.get("survival",Survival.fresh())
	var text := "Sättigung %d / 100 · Wasser %d / 100\nAusdauer %d / %d · Stufe %d · %.0f m unter Belastung" % [roundi(s.food),roundi(s.water),roundi(d.village.unarmed.stamina),roundi(Survival.limit(s)),Survival.level(s,d.player.age),s.trained_m]
	var weather := LocalWeather.for_state(d)
	var room := Survival.shelter(d)
	text += "\nWärme %d / 100 · gefühlt %d °C%s%s" % [roundi(float(s.get("warmth",100.0))), roundi(Survival.felt_temperature(d,weather)),
		" · Kleidung nass" if float(s.get("wet",0.0)) > 0.3 else "", "" if room.is_empty() else (" · zu Hause am Herd" if room == "home" else " · im Haus")]
	var choices: Array = []
	if room.is_empty() and d.get("origin_id","") == "italia":
		if Survival.fire_distance(d) <= 2.0*Survival.FIRE_REACH_M:
			choices.append({"label":"Dein Lagerfeuer brennt hier · noch %s Stunden" % ("%.1f" % float(s.get("fire_hours",0.0))).replace(".",","),"action":"make_fire","enabled":false})
		else:
			choices.append({"label":"Lagerfeuer anlegen · %d Holz (Vorrat %d)" % [Survival.FIRE_WOOD,int(d.resources.wood)],"action":"make_fire",
				"enabled":int(d.resources.wood) >= Survival.FIRE_WOOD})
	var water := Survival.source(d)
	if not water.is_empty():
		choices.append({"label":water+" · trinken","action":"drink_at_water","enabled":s.water<99.999})
	if Survival.at_hearth(d):
		if int(d.resources.grain) > 0:
			choices.append({"label":"Getreidebrei essen · 1 Getreide","action":"eat_porridge","enabled":s.food<99.999})
		else:
			choices.append({"label":"Aus dem Familienvorrat essen · heute noch %d" % Survival.home_meals_left(d),"action":"eat_porridge",
				"enabled":s.food<99.999 and Survival.home_meals_left(d) > 0})
	if ValdoraFarm.available(d):
		text += "\nWeizenhof nordöstlich des Dorfplatzes. " + ValdoraFarm.describe(d)
		if ValdoraFarm.bread(d) > 0:
			choices.append({"label":"Eigenes Weizenbrot essen · %d im Vorrat" % ValdoraFarm.bread(d),"action":"farm_eat","enabled":s.food<99.999})
	var bag: Dictionary = d.village.get("city_trade",{}).get("inventory",{})
	for id: String in Survival.ITEMS:
		if int(bag.get(id,0)) > 0:
			choices.append({"label":"%s · %d im Beutel" % [Provisions.ITEMS[id].name,bag[id]],"action":"city_consume","payload":{"item_id":id}})
	if choices.is_empty():
		text += "\nAm Dorfbrunnen kannst du trinken. Am Familientisch gibt es immer etwas zu essen: Brei aus dem Dorfgetreide oder den Familienvorrat."
	if not feedback.is_empty():
		text += "\n" + feedback
	choices.append({"label":"Zur Pause","action":"provisions_back"})
	ui.show_dialog("Versorgung",text,choices)


func _begin_drink() -> void:
	if not session_started or screen not in ["playing","provisions"] or _drink_remaining > 0.0:
		return
	model.set_player_position(world.get_player_position())
	if not Survival.available(model.data) or Survival.source(model.data).is_empty() or Survival.state(model.data).water >= 99.999:
		return
	if screen == "provisions":
		_resume()
	if screen == "playing":
		_drink_origin = world.get_player_position()
		_drink_remaining = 2.5
		ui.notify("Du trinkst. Bleib kurz an der Wasserstelle.")


func _advance_drink(delta: float) -> void:
	var position: Vector3 = world.get_player_position()
	var moved := Vector2(position.x-_drink_origin.x,position.z-_drink_origin.z).length()
	if moved > 0.22 or CombatActions.busy(model.data) or model.data.encounter.active or model.data.village.raid.active:
		_drink_remaining = 0.0
		return
	_drink_remaining = maxf(0.0,_drink_remaining-delta)
	if _drink_remaining <= .000001:
		_drink_remaining = 0.0
		_use_provision("drink_at_water",{})


func _use_provision(action: String, payload: Dictionary) -> void:
	model.set_player_position(world.get_player_position())
	command_serial += 1
	var before: Dictionary = model.data.duplicate(true)
	var result: Dictionary = model.execute(action,payload,"%s_%d" % [run_id,command_serial])
	if result.ok:
		var saved := _save(false)
		if not saved.ok:
			model.data = before
			result = saved
	ui.update_state(_ui_state())
	if screen == "provisions":
		_show_provisions(str(result.message))
	else:
		ui.notify(str(result.message))


func _mark_changed() -> void:
	refresh_pending = true


func _refresh() -> void:
	refresh_pending = false
	refresh_elapsed = 0.0
	world.sync_state(model.data)
	world.set_political_context(model.politics_view())
	ui.update_state(_ui_state())
	ui.set_build_active(world.is_build_active())
	if screen == "playing":
		_check_special_dialog()


func _ui_state() -> Dictionary:
	# Presentation data is derived from the authoritative chapter and never saved.
	var state: Dictionary = model.data.duplicate(true)
	state["can_visit_market"] = _can_visit_market()
	state["frontier_objective"] = model.get_frontier_objective()
	if state.get("village", {}).get("enabled", false):
		state["village_view"] = VillageLife.view(model.data)
		state["village_economy_view"] = VillageEconomy.view(model.data)
		state["childhood_view"] = Childhood.view(model.data)
		state["combat_view"] = CombatActions.view(model.data)
		state["training_view"] = MoveUnlocks.view(model.data)
		state["running"] = world.is_running()
		state["sprinting"] = world.is_sprinting()
	return state


## A lesson command: the model decides, the world shows trainer and pupil.
func _training_command(command: String, payload: Dictionary) -> void:
	var result: Dictionary = model.execute(command, payload)
	ui.notify(str(result.get("message", "")))
	world.show_lesson(result)
	_refresh()
	if result.get("ok", false) and result.get("finished", false):
		_save(false)


func _show_menu() -> void:
	_release_opening()
	frontier_npc = ""
	world.clear_frontier_focus()
	screen = "menu"
	ui.journal_from_save = false
	_partial_village = false
	session_started = false
	world.visible = _village_cast_ready()
	world.set_active(false)
	world.set_mode("city")
	world.set_menu_flight(not bool(ui.opening_preferences().get("reduce_motion", false)))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.origin_id = "italia"
	var has_save := FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_PATH + ".bak")
	var can_resume := false
	if has_save:
		# The menu never swaps the live world or writes a save when presenting its choices.
		var probe := ModelScript.new()
		if probe.load_game(SAVE_PATH).get("ok",false):
			can_resume = world.visible or _supported_village_chapter(probe.data)
	ui.show_menu(has_save,can_resume)
	_log_menu_geometry.call_deferred()


func _village_cast_ready() -> bool:
	for resident: Dictionary in VillageLayout.RESIDENTS:
		if int(resident.age) >= 18 and not AdultCast.complete_in_village(resident.id):
			return false
	for resident: Dictionary in VillageEconomy.PEOPLE:
		if not AdultCast.complete_in_village(resident.id):
			return false
	return AdultCast.complete("decimus")


func _show_cast_notice(message: String = CAST_NOTICE) -> void:
	if not session_started:
		screen = "cast_notice"
		ui.show_dialog("Figuren in Arbeit", message, [{"label":"Zum Hauptmenü", "action":"cancel_new_game"}])
	else:
		ui.notify(message)


func _start_cast_problem() -> String:
	if ui.origin_id == "italia":
		if not AdultCast.complete("julia") or not AdultCast.complete("silvanus"):
			return "Für den ersten Familienmorgen fehlen Julias und Silvanus’ individuelle Figuren."
	else:
		# The regional player and companion currently resolve to the same
		# legacy villager mesh. The Italian original belongs to another pair.
		return "Für die begehbare Geschichte dieser Herkunft fehlen die individuellen Figuren des Spielerpaars."
	return ""


func _supported_village_chapter(candidate: Dictionary = {}) -> bool:
	var state: Dictionary = model.data if candidate.is_empty() else candidate
	if not Childhood.active(state) or state.origin_id != "italia" or state.player.age != 12:
		return false
	if state.encounter.active or state.village.raid.active or not state.story.choices.is_empty():
		return false
	var outfit := preload("res://scripts/visuals/youth_outfit.gd")
	# The village friend Marcus is his own figure (story_marcus), never the
	# separate arena Marcus; without him the chapter waits instead of swapping.
	if not outfit.ready_for(state) or not preload("res://scripts/visuals/meshy_character_registry.gd").youth_friend_installed():
		return false
	var step := Childhood.current_step(state)
	var target := str(step.get("npc", ""))
	if target not in ["", "player", "marcus"] and not AdultCast.complete_in_village(target):
		return false
	var id := str(step.get("id",""))
	var mission := str(step.get("mission", Childhood.SOURCE_MISSION_BY_STEP.get(id,"")))
	match mission:
		"I-01":
			return AdultCast.complete("julia") and AdultCast.complete("silvanus")
		"I-02":
			# The neighbourhood basket goes from Julia to Aurelia and back.
			return AdultCast.complete("julia") and AdultCast.complete("aurelia")
		"I-03":
			# Cassia's stall and the way home to Julia; Marcus is checked above.
			return AdultCast.complete("julia") and AdultCast.complete("cassia")
		"I-06":
			return AdultCast.complete("cassia") and AdultCast.complete("sextus")
		"I-04":
			# The delivered bundle can open the two-adult introduction. The
			# independent work and later anvil conversation feature only Sextus.
			if id in ["i04_stack_take","i04_stack_put","i04_topic","smith_trial"]:
				return AdultCast.complete("sextus")
			return AdultCast.complete("silvanus") and AdultCast.complete("sextus")
		"I-07":
			# The round with Decimus and the watchman, Aurelia's parcel for him,
			# the day at the gate and Cassia's message: every one of them speaks.
			for needed: String in ["julia", "silvanus", "aurelia", "decimus", "cassia", "severus"]:
				if not AdultCast.complete(needed):
					return false
			return true
		"I-08":
			# The tracks on the north path are looked at alone; Decimus takes the report.
			return AdultCast.complete("decimus")
		"I-09":
			# The last ordinary evening at home.
			return AdultCast.complete("julia") and AdultCast.complete("silvanus")
		"":
			# A night at home between two missions belongs to the family house.
			return bool(step.get("rest", false)) and AdultCast.complete("julia") and AdultCast.complete("silvanus")
		"I-05":
			if id == "rest_first":
				# The first day ends at home with both parents.
				return AdultCast.complete("julia") and AdultCast.complete("silvanus")
			return AdultCast.complete("sextus") and id in ["forge_bellows","forge_anvil","forge_quench"]
	return false


func _available_speaker(actor_id: String) -> bool:
	var figure = world.get_cinematic_figure(actor_id)
	if not is_instance_valid(figure):
		var actor = world.population.actors.get(actor_id)
		figure = actor.get_node_or_null("Figure") if is_instance_valid(actor) and actor.visible else null
	if not is_instance_valid(figure) or not is_instance_valid(figure.body) or not figure.body.is_visible_in_tree():
		return false
	if figure.age >= 18:
		return AdultCast.complete(actor_id) and AdultCast.accepts(actor_id, figure.active_model_path)
	return actor_id in ["player", "marcus"]


func _hold_loaded_scene() -> void:
	_release_opening()
	_stop_opening_voice()
	pending_opening = {}
	session_started = false
	_partial_village = false
	_show_saved_life()


func _show_saved_life() -> void:
	# The loaded campaign stays authoritative. The detached campaign view has
	# no world clock, NPC prompts or automatic position/checkpoint writes.
	screen = "saved_life"
	world.hide()
	world.set_active(false)
	var objective := str(model.get_frontier_objective().get("title", ""))
	if Childhood.enabled(model.data):
		var step := Childhood.current_step(model.data)
		objective = str(step.get("objective", objective))
	var message := "Alter: %d Jahre." % int(model.data.player.age)
	if not objective.is_empty():
		message += " Aktuelle Aufgabe: " + objective
	message += "\nDiesen Abschnitt kannst du in dieser Installation noch nicht weiterspielen. Dein bisheriger Stand bleibt erhalten. Du kannst ihn in der Chronik oder im Atlas ansehen oder nach Bestätigung ein neues Leben beginnen."
	ui.show_dialog("Dein Spielstand", message, [
		{"label":"Chronik lesen", "action":"saved_chronicle"},
		{"label":"Weltatlas öffnen", "action":"atlas"},
		{"label":"Neues Leben beginnen", "action":"new_game"},
		{"label":"Zum Hauptmenü", "action":"cancel_new_game"}])


func _open_saved_chronicle() -> void:
	screen = "saved_chronicle"
	ui.journal_from_save = true
	ui.update_state(_ui_state())
	ui._show_journal(false, "chronicle")


func _preview_historical_prologue() -> void:
	if screen != "menu" or session_started:
		return
	_prologue_preview = true
	var sequence: Dictionary = OpeningStory.historical_prologue().duplicate(true)
	sequence["objective_title"] = "Ende des Prologs"
	sequence["objective_text"] = "Aquileia, 58 v. Chr."
	sequence["handoff_label"] = "Zurück zum Hauptmenü"
	_begin_opening(sequence)
	opening_director.prepare_preview_ground(world.regional_terrain,world.get_quality_profile())


func _request_new_game() -> void:
	if screen not in ["menu", "saved_life"]:
		return
	_new_life_from_archive = screen == "saved_life"
	var problem := _start_cast_problem()
	if not problem.is_empty():
		if _new_life_from_archive:
			ui.notify(problem)
		else:
			_show_cast_notice(problem)
		return
	if FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_PATH + ".bak"):
		screen = "new_life_confirm"
		world.set_active(false)
		ui.show_dialog("Ein neues Leben", "Wenn du neu beginnst, wird dein bisheriger Spielstand ersetzt. Die automatische Sicherung ist kein Archiv für frühere Partien. Möchtest du neu beginnen?", [
			{"label": "Neues Leben beginnen", "action": "confirm_new_game"},
			{"label": "Abbrechen", "action": "cancel_life_replace"}
		])
	else:
		_start_new_game()


func _cancel_life_replace() -> void:
	if screen != "new_life_confirm":
		return
	if _new_life_from_archive:
		_show_saved_life()
	else:
		_show_menu()


func _start_new_game() -> void:
	var problem := _start_cast_problem()
	if not problem.is_empty():
		_show_cast_notice(problem)
		return
	_release_opening()
	pending_opening = {}
	# The player-facing entry is the only regular start: no own money (Game
	# Direction 26.11.2026); development/test worlds keep their named fund.
	model.new_game(ui.origin_id, true, true, false, true)
	simulation_elapsed = 0.0
	last_story_id = ""
	world.setup(model.data)
	world.show()
	_partial_village = not _village_cast_ready()
	session_started = true
	autosave_elapsed = 0.0
	mode = "person"
	world.set_active(false)
	var saved := _save(false)
	if saved.get("ok", false):
		_begin_opening(OpeningStory.historical_prologue() if Childhood.enabled(model.data) else OpeningStory.sequence(str(model.data.origin_id)))
		print("IMPERATHEN_SESSION_STARTED: saved frontier world")
	else:
		_resume()


func _continue_game() -> void:
	if screen != "menu":
		return
	session_started = false
	simulation_elapsed = 0.0
	var result: Dictionary = model.load_game(SAVE_PATH)
	if not result.get("ok", false):
		screen = "save_notice"
		ui.show_dialog("Spielstand konnte nicht geladen werden", str(result.get("message", "")), [{"label":"Zum Hauptmenü","action":"cancel_new_game"}])
		return
	_partial_village = not _village_cast_ready()
	if _partial_village and not _supported_village_chapter():
		_partial_village = false
		refresh_pending = false
		_show_saved_life()
		return
	world.show()
	world.setup(model.data)
	pending_opening = {}
	session_started = true
	last_story_id = ""
	var port_id: String = HarborStory.state(model.data).city
	if not port_id.is_empty():
		if HarborVisit.installed(port_id):
			_start_harbor(port_id)
		else:
			_hold_loaded_scene()
		return
	if not _restore_opening():
		_resume()
		ui.notify(str(result.get("message", "Spielstand geladen.")))
	print("IMPERATHEN_CONTINUED")


func _resume() -> void:
	if _partial_village and not _supported_village_chapter():
		_hold_loaded_scene()
		return
	if not _live_dialogue_screen.is_empty() or not _mission_notice_text.is_empty():
		_stop_opening_voice()
	if screen == "opening":
		_opening_set_paused(false)
		return
	if not session_started:
		_show_menu()
		return
	frontier_npc = ""
	village_npc = ""
	world.clear_frontier_focus()
	if not pending_opening.is_empty():
		if not _save(false).get("ok", false):
			_pause()
			return
		var next_opening: Dictionary = pending_opening
		pending_opening = {}
		_begin_opening(next_opening)
		return
	screen = "playing"
	world.set_mode(mode)
	world.set_active(true)
	ui.show_game(_ui_state())
	ui.set_mode(mode)
	refresh_pending = true


func _pause() -> void:
	if not _live_dialogue_screen.is_empty() or not _mission_notice_text.is_empty():
		_stop_opening_voice()
	if screen == "opening":
		_opening_set_paused(true)
		return
	if not session_started:
		return
	_flush_simulation()
	screen = "paused"
	world.set_active(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_pause()
	print("IMPERATHEN_PAUSED")


func _save(show_feedback: bool = true) -> Dictionary:
	if screen == "port_visit" and is_instance_valid(harbor):
		harbor.remember()
		return model.save_game(SAVE_PATH)
	if not session_started:
		return {"ok": false, "message": "Es läuft noch keine Partie."}
	_flush_simulation()
	model.set_player_position(world.get_player_position())
	if screen == "valley" and not valley_demo:
		model.checkpoint_valley(valley.model)
	var result: Dictionary = model.save_game(SAVE_PATH)
	if screen == "opening":
		_write_opening_checkpoint(false)
	elif bool(result.get("ok", false)) and not pending_opening.is_empty():
		OpeningCheckpoint.write(str(model.data.world_id), str(pending_opening.id), 0, false)
	if show_feedback or not result.get("ok", false):
		ui.notify(str(result.get("message", "Spielstand gespeichert.")))
	return result


func _request_menu() -> void:
	if not _live_dialogue_screen.is_empty() or not _mission_notice_text.is_empty():
		_stop_opening_voice()
	if not session_started:
		_show_menu()
		return
	screen = "dialog"
	world.set_active(false)
	ui.show_dialog("Zurück zur Übersicht", "Deine Siedlung und alle bestätigten Entscheidungen werden vor der Rückkehr gespeichert.", [
		{"label": "Speichern und Hauptmenü", "action": "confirm_menu"},
		{"label": "Weiterspielen", "action": "resume"}
	])


func _set_mode(next_mode: String) -> void:
	if screen != "playing" or (next_mode == "city" and UIScript.guidance_chapter(model.data)):
		return
	_flush_simulation()
	mode = next_mode
	world.set_mode(mode)
	if mode == "map":
		_map_trips = _map_trip_catalog()
		var navigation: Dictionary = world.navigation_view()
		navigation["map_trips"] = _map_trips
		ui.update_navigation(navigation)
	ui.set_mode(mode)


func _map_trip_catalog() -> Dictionary:
	var data: Dictionary = model.data
	if data.get("origin_id", "") != "italia" or not data.get("village", {}).get("enabled",false):
		return {}
	var reason := "Die Reisen öffnen nach den ersten Dorfaufgaben."
	if Childhood.enabled(data) and _can_visit_market():
		# Ask the very same journey authority about departure conditions.
		# Only the preview sits at the counter. Never move or save the hero.
		var preview := data.duplicate(false)
		preview.player = data.player.duplicate(false)
		preview.player.position = [HarborStory.COUNTER.x,data.player.position[1],HarborStory.COUNTER.y]
		reason = HarborStory.travel_reason(preview)
	var result := {}
	for city: String in HarborStory.CITIES:
		var label: String = HarborStory.CITIES[city].name
		var why := reason
		if why.is_empty() and not HarborVisit.installed(city):
			why = "Die Originalbesetzung für diese Fahrt fehlt."
		result["trip_"+city] = {"name":label,"enabled":why.is_empty(),"reason":why}
	return result


func _select_map_route(id: String) -> void:
	if id.begins_with("trip_"):
		var current: Dictionary = _map_trip_catalog().get(id,{})
		if not current.get("enabled",false):
			return
		if world.select_route("travel_counter", "Weidenhof · weiter nach %s" % current.name):
			_map_journey_intent = id.trim_prefix("trip_")
			_set_mode("person")
	elif world.select_route(id):
		_map_journey_intent = ""
		_set_mode("person")


func _on_ui_action(action: String, payload: Dictionary) -> void:
	if screen=="port_routes":
		if action=="port_choose": _depart_harbor(str(payload.get("city","")))
		elif action=="port_market":
			screen = "playing"
			_open_city_exploration(true,true)
		elif action=="resume": _resume()
		return
	if action == "provisions" and screen == "paused":
		_show_provisions()
		return
	if screen == "provisions":
		if action == "provisions_back":
			_pause()
		elif action == "drink_at_water":
			_begin_drink()
		elif action in ["eat_porridge","city_consume","farm_eat"]:
			_use_provision(action,payload)
		elif action == "make_fire":
			_use_provision("make_fire",{"at":world.campfire_spot()})
		return
	if screen == "saved_life" and action not in ["saved_chronicle", "atlas", "cancel_new_game", "new_game"]:
		return
	if screen == "saved_chronicle":
		if action == "resume":
			_show_saved_life()
		return
	if screen == "opening" and action != "quality_changed":
		return
	match action:
		"touch_camera_managed": world.set_touch_camera_managed(bool(payload.get("enabled", false)))
		"movement_pace":
			if screen == "playing":
				world.set_running(bool(payload.get("running", false)),bool(payload.get("sprinting", false)))
		"select_technique": world.set_selected_technique(str(payload.get("technique", "jab_left")))
		"camera_look":
			if screen == "playing":
				world.apply_camera_look(Vector2(float(payload.get("x", 0)), float(payload.get("y", 0))))
		"camera_zoom":
			if screen == "playing":
				world.apply_camera_zoom(float(payload.get("factor", 1.0)))
		"village_unarmed_guard", "village_unarmed_dodge":
			if screen == "playing":
				_command(action, {})
		"combat_palette":
			if screen == "playing":
				ui.show_combat_palette(_ui_state())
		"training_palette":
			if screen == "playing":
				ui.show_training_palette(_ui_state())
		"training_begin", "training_attempt", "training_stop":
			if screen == "playing":
				_training_command(action, payload)

		"gear_panel": _show_gear_panel(str(payload.get("shop_id", "market")))
		"gear_command": _gear_command(str(payload.get("command", "")), payload.get("args", {}))
		"party_folio", "party_wheel": _show_party(action)
		"party_command": _party_command(str(payload.get("command", "")), payload.get("args", {}))
		"village_panel": _show_village_panel(str(payload.get("tab", "overview")))
		"village_command": _village_command(str(payload.get("command", "")), payload.get("args", {}))
		"village_close": _resume()
		"village_block", "village_dodge":
			if screen == "playing":
				var defense_result := _command(action, {})
				if defense_result.get("ok", false):
					world.cue_village_defense(action)
		"atlas_demo": _open_atlas(true)
		"world_workshop": _open_world_workshop()
		"regional_survey": _open_survey()
		"city_exploration": _open_city_exploration(false, false, true)
		"imperial_city_exploration": _open_city_exploration(false, false, true, "rome_arena")
		"campaign_market": _open_city_exploration(true)
		"regional_goal":
			if screen == "village_panel":
				if world.select_route(str(payload.get("id","mission"))):
					_map_journey_intent = ""
					_resume()
		"saved_chronicle":
			if screen == "saved_life":
				_open_saved_chronicle()
		"atlas": _open_atlas(false)
		"marcus_arena": _open_marcus_arena()
		"valley_demo": _open_valley(true)
		"valley": _open_valley(false)
		"intro_finished": _show_menu()
		"preview_prologue": _preview_historical_prologue()
		"new_game": _request_new_game()
		"confirm_new_game":
			if screen == "new_life_confirm":
				_start_new_game()
		"cancel_life_replace": _cancel_life_replace()
		"cancel_new_game": _show_menu()
		"continue": _continue_game()
		"pause": _pause()
		"resume": _resume()
		"village_talk_reply": _answer_village_talk(str(payload.get("reply", "")))
		"save": _save()
		"menu": _request_menu()
		"confirm_menu":
			if _save(false).get("ok", false):
				_show_menu()
			else:
				_pause()
		"quit":
			if session_started and not _save(false).get("ok", false):
				return
			get_tree().quit()
		"mode_person": _set_mode("person")
		"mode_city": _set_mode("city")
		"mode_map": _set_mode("map")
		"map_route":
			if screen=="playing" and mode=="map":
				_select_map_route(str(payload.get("id","mission")))
		"quality_changed":
			var selected_profile: String = str(payload.get("profile", "balanced"))
			world.set_quality(selected_profile)
			if is_instance_valid(valley):
				valley.set_quality(selected_profile)
		"move_axis":
			if screen == "playing":
				world.set_touch_move(Vector2(float(payload.get("x", 0.0)), float(payload.get("y", 0.0))))
		"interact":
			if screen == "playing":
				world.perform_interaction()
		"attack":
			if screen == "playing":
				world.perform_attack(str(payload.get("technique", "")))
		"cancel_build":
			if screen == "playing":
				world.set_build_mode(false)
		"build":
			if screen == "playing":
				_set_mode("city")
				world.set_build_mode(true)
				ui.notify("Wähle einen freien Bauplatz auf der markierten Fläche. Kosten: 8 Holz.")
		"companion_help", "companion_decline":
			_resume()
			# Legacy careers only. The childhood decides nothing about Marcus by
			# a button; I-03 stores what actually happened on the market errand.
			if Childhood.enabled(model.data):
				return
			var companion_result := _command("choose_companion", {"choice": "help" if action == "companion_help" else "decline"})
			if companion_result.get("ok", false):
				ui.notify(OpeningStory.companion_reply(model.data))
			else:
				_show_companion()
		"i01_contact_marcus":
			_resume()
			_command("village_childhood_action", {"action_id":"i01_contact_marcus"})
		"train", "recruit": _command(action, payload)
		"skirmish": _command("start_skirmish", payload)
		"story_choice":
			_resume()
			var choice_result := _command("choose_story", payload)
			if not choice_result.get("ok", false):
				last_story_id = ""
				_check_special_dialog()
		"frontier_choice": _choose_frontier(payload)
		"frontier_close":
			if screen == "frontier_dialog":
				_resume()
		"death_menu": _show_menu()
		_:
			ui.notify("Diese Aktion ist im Prototyp noch nicht verfügbar: " + action)


func _on_world_action(action: String, payload: Dictionary) -> void:
	if action == "drink_at_water" and screen == "playing":
		_begin_drink()
		return
	if action == "eat_porridge" and screen == "playing":
		# Hungry at the family table: the interact button serves the meal.
		_use_provision("eat_porridge",{})
		return
	if action == "combat_interrupt":
		_flush_simulation()
		model.interrupt_combat()
		return
	if action == "build_mode_changed":
		if ui != null:
			ui.set_build_active(bool(payload.get("active", false)))
		return
	if screen != "playing":
		return
	match action:
		"village_unarmed_attack":
			_command(action, payload)
		"farm_hint":
			var station := ValdoraFarm.nearest(model.data,world.get_player_position())
			if not station.is_empty() and station == str(payload.get("station","")):
				ui.notify(str(ValdoraFarm.offer(model.data,station).hint))
		"farm_work":
			var work := _command(action,payload)
			if work.ok:
				world.farm_scene.cue(str(payload.get("verb","")))
		"companion_interact": _show_companion()
		"village_npc": _show_village_npc(str(payload.get("npc_id", "")))
		"village_talk_join": _show_village_talk(payload)
		"village_panel": _show_village_panel("overview")
		"freight_receipt": ui.notify(preload("res://scripts/domain/regional_freight.gd").status(model.data.village.economy))
		"waystation_market":
			if world.at_waystation() and _can_visit_market():
				if HarborStory.travel_reason(model.data).is_empty():
					_show_harbor_routes()
				else:
					_open_city_exploration(true,true)
			else:
				ui.notify("Die Reise zum Stadtmarkt ist während dieser Aufgabe unterbrochen.")
		"kalkhof_wait":
			_flush_simulation()
			var seconds: int = world.kalkhof_wait_seconds()
			if seconds > 0:
				var wait_result: Dictionary = model.wait_at_kalkhof(seconds)
				ui.notify(wait_result.message)
				if wait_result.ok: _refresh()
		"politics_records": _show_council_records()
		"combat_palette", "training_palette", "training_attempt": _on_ui_action(action,payload)
		"village_block", "village_dodge": _on_ui_action(action, payload)
		"frontier_talk": _show_frontier(str(payload.get("npc_id", "")))
		"mode_person", "mode_city", "mode_map": _on_ui_action(action, payload)
		"pause": _pause()
		_:
			_command(action, payload)


func _command(command: String, payload: Dictionary) -> Dictionary:
	if _partial_village:
		var npc := str(payload.get("npc_id", ""))
		var action := str(payload.get("action_id", ""))
		if action.begins_with("i01_contact_"):
			npc = action.trim_prefix("i01_contact_")
		if not npc.is_empty() and not _available_speaker(npc):
			ui.notify(CAST_NOTICE)
			return {"ok":false, "message":CAST_NOTICE}
	var chapter_choice := screen == "frontier_dialog" and command == "frontier_choice"
	var political_choice := screen == "village_dialog" and village_npc == "decimus" and command in ["politics_help", "politics_audience"]
	var party_choice := screen in ["party_wheel","party_folio","village_dialog","dialog"] and (command == "choose_adult_path" or TravelParty.COMMAND_FIELDS.has(command) or Allegiance.COMMAND_FIELDS.has(command))
	var village_choice := screen in ["village_panel", "village_dialog"] and command.begins_with("village_")
	var gear_choice := screen == "gear_panel" and GearMarket.COMMAND_FIELDS.has(command)
	if screen != "playing" and not chapter_choice and not village_choice and not political_choice and not party_choice and not gear_choice and not _film_committing:
		return {"ok": false, "message": "Die Welt ist pausiert."}
	if command == "village_childhood_action" and not _well_committing and (not _pending_well_action.is_empty() or (screen == "playing" and is_instance_valid(world.i01_props) and world.i01_props.water_interaction_active() and str(payload.get("action_id","")) != "i01_meal")):
		return {"ok":false,"message":"Warte, bis die Wasserhandlung abgeschlossen ist."}
	_flush_simulation()
	model.set_player_position(world.get_player_position())
	command_serial += 1
	var realtime_combat := CombatActions.COMMAND_FIELDS.has(command)
	# Real-time button presses are guarded by the active movement, not stored
	# as thousands of permanent economic orders. Their consequences are saved.
	var command_id := "" if realtime_combat else "%s_%d" % [run_id, command_serial]
	var political_command := command.begins_with("politics_")
	var investigation_command := command.begins_with("village_investigation_")
	var farm_work := command == "farm_work"
	var durable_change := farm_work or command in ["choose_adult_path","village_dispatch_grain"] or investigation_command or political_command or TravelParty.COMMAND_FIELDS.has(command) or Allegiance.COMMAND_FIELDS.has(command) or gear_choice
	var previous_data: Dictionary = model.data.duplicate(true) if durable_change else {}
	if command == "village_childhood_action" or party_choice or investigation_command:
		# Presence checks (Marcus at the lane or the stall) use the bodies as
		# they stand now, not an older observation.
		model.capture_npc_observations()
	var previous_childhood_step: Dictionary = Childhood.current_step(model.data) if command == "village_childhood_action" and Childhood.enabled(model.data) else {}
	if command == "village_childhood_action" and not _well_committing and payload.size() == 1 and typeof(payload.get("action_id")) == TYPE_STRING and payload.action_id == "i01_well":
		var why := I01.reason(model.data, "i01_well")
		if not why.is_empty():
			ui.notify(why)
			return {"ok":false,"message":why}
		if not is_instance_valid(world.i01_props):
			return {"ok":false,"message":"Die Wasserhandlung ist gerade nicht verfügbar."}
		_pending_well_action = {"world_id":str(model.data.world_id), "payload":payload.duplicate(true)}
		world.i01_props.begin_jug_action("i01_well")
		_refresh()
		return {"ok":true,"pending":true,"message":"Du schöpfst Wasser. Der Krug ist noch leer."}
	if command == "village_childhood_action" and payload.size() == 1 and payload.get("action_id") in ["father_morning", "i03_service_bring"] and _jug_handoff_committing != payload.action_id:
		var father: bool = payload.action_id == "father_morning"
		var reason := "Die Übergabe ist noch nicht an der Reihe."
		if father and previous_childhood_step.get("id") == "father_morning":
			for choice: Dictionary in Childhood.view(model.data).actions:
				if choice.payload.get("action_id") == "father_morning":
					reason = str(choice.reason)
					break
		elif not father:
			reason = Childhood.i03_reason(model.data, "i03_service_bring")
		if not reason.is_empty():
			return {"ok": false, "message": reason}
		if screen in ["village_dialog", "village_panel"]:
			_resume()
		var props: Node3D = world.i01_props if father else world.i03_props
		if screen != "playing" or not props.begin_handoff():
			return {"ok": false, "message": "Die Übergabe ist gerade nicht möglich."}
		return {"ok": true, "pending": true, "message": "Du reichst deinem Vater den Krug." if father else "Du reichst Cassia den Krug."}
	var result: Dictionary = model.execute(command, payload, command_id)
	if result.get("ok",false) and command == "village_childhood_action" and not _well_committing and is_instance_valid(world.i01_props):
		world.i01_props.begin_jug_action(str(payload.get("action_id","")))
	if not _film_committing and (not result.get("ok", false) or (not realtime_combat and command not in ["receive_damage", "train"])):
		ui.notify(str(result.get("message", "")))
	_refresh()
	var persisted := true
	if result.get("ok", false) and (command in ["choose_companion", "train", "recruit", "resolve_skirmish", "choose_story", "frontier_talk", "frontier_choice"] or (command.begins_with("village_") and not realtime_combat and command not in ["village_strike", "village_block", "village_dodge"]) or durable_change or model.data.progress.stage in ["aftermath", "fallen"]):
		persisted = bool(_save(false).get("ok", false))
		if durable_change and not persisted:
			model.data = previous_data
			_refresh()
			var save_feedback := "Decimus' Eintrag konnte nicht gespeichert werden. Die Änderung wurde zurückgenommen." if political_command else "Der Gefährtenauftrag konnte nicht gespeichert werden. Die Änderung wurde zurückgenommen."
			if investigation_command:
				save_feedback = "Die Aussage konnte nicht gespeichert werden. Sie wurde zurückgenommen."
			if gear_choice:
				save_feedback = "Die Ausrüstungsbuchung konnte nicht gespeichert werden. Sie wurde zurückgenommen."
			if command == "village_dispatch_grain":
				save_feedback = "Der Ladeschein konnte nicht gespeichert werden. Getreide und Denare bleiben am Ausgangsort."
			if farm_work:
				save_feedback = "Die Feldarbeit konnte nicht gespeichert werden. Vorräte und Bearbeitung bleiben unverändert."
			ui.notify(save_feedback)
			return {"ok": false, "message": save_feedback}
	if _partial_village and result.get("ok",false) and not _supported_village_chapter():
		if persisted:
			_hold_loaded_scene()
		else:
			_pause()
		return result
	# The return with water starts the next film; do not make the boy repeat
	# breakfast as a second interaction after his actual pouring action.
	if result.get("ok",false) and persisted and screen == "playing" and command == "village_childhood_action" and str(payload.get("action_id","")) == "i01_pour":
		world.i01_props.begin_film_pour()
		var breakfast := _command("village_childhood_action",{"action_id":"i01_meal"})
		if not breakfast.get("ok",false):
			world.i01_props.settle_film_pour()
		return result
	if result.get("ok", false) and command == "train" and not Childhood.enabled(model.data):
		if persisted:
			_begin_opening(OpeningStory.adulthood(model.data))
		else:
			pending_opening = OpeningStory.adulthood(model.data)
			_pause()
	elif result.get("ok",false) and not previous_childhood_step.is_empty() and not _film_committing:
		var following: Dictionary = Childhood.current_step(model.data)
		var transition := MissionCinematics.sequence_for(model.data,previous_childhood_step,following)
		if not transition.is_empty():
			if persisted:
				_begin_opening(transition)
			else:
				pending_opening = transition
				_pause()
		elif persisted and screen == "playing" and str(previous_childhood_step.get("id", "")) == "i01_choice":
			# VID-A v4: the choice is made by walking; Julia answers in the
			# room, voiced, while the boy keeps control.
			_play_room_line(str(result.get("message", "")), "julia")
		elif persisted and screen == "playing":
			_play_mission_notice(str(result.get("message","")),previous_childhood_step,following)
	return result


func _on_jug_contact(world_id: String, action: String) -> void:
	if screen != "playing" or world_id != str(model.data.get("world_id", "")) or not _jug_handoff_committing.is_empty():
		return
	_jug_handoff_committing = action
	_command("village_childhood_action", {"action_id": action})
	_jug_handoff_committing = ""


func _on_jug_action_finished(action: String, completed: bool) -> void:
	if action != "i01_well" or _pending_well_action.is_empty():
		return
	# Clear before invoking the command: repeated notifications and scene/save
	# cancellation cannot submit the same physical action a second time.
	var pending := _pending_well_action
	_pending_well_action = {}
	if not completed:
		if screen == "playing" and str(model.data.world_id) == str(pending.world_id):
			ui.notify("Die Wasserhandlung wurde abgebrochen. Der Krug bleibt leer.")
		return
	if screen != "playing" or str(model.data.world_id) != str(pending.world_id):
		return
	_well_committing = true
	_command("village_childhood_action", pending.payload)
	_well_committing = false


func _refresh_gear_sites() -> void:
	model.gear_sites = {}
	var here: Vector3 = world.get_player_position()
	var residents: Node3D = world.village_life_world
	if is_instance_valid(residents):
		for shop_id: String in ["market", "smith", "outfitter"]:
			var npc_id: String = {"market": "cassia", "smith": "sextus", "outfitter": "severus"}[shop_id]
			var actor: Variant = residents.actors.get(npc_id)
			if is_instance_valid(actor) and actor.visible and VillageLife.is_available(model.data, npc_id):
				var at: Vector3 = residents.actor_position(npc_id)
				if at.is_finite() and (here.distance_to(at) > GearMarket.RANGE or world.npc_sight_clear(here, at)):
					model.gear_sites[shop_id] = at
	if Childhood.enabled(model.data):
		var point: Vector2 = Childhood.POINTS["family_rest"]
		model.gear_sites["home"] = Vector3(point.x, 1.2925, point.y)


func _show_gear_panel(shop_id: String = "market", feedback: String = "") -> void:
	if not session_started or screen not in ["paused", "gear_panel"]:
		return
	if int(model.data.player.get("age", 0)) < 18 or not model.data.village.get("enabled", false):
		return
	var catalog := GearMarket.catalog()
	if not catalog.get("errors", []).is_empty() or not catalog.shops.has(shop_id):
		ui.notify("Der Ausrüstungskatalog ist nicht verfügbar.")
		return
	_flush_simulation()
	world.set_active(false)
	screen = "gear_panel"
	gear_shop = shop_id
	model.set_player_position(world.get_player_position())
	_refresh_gear_sites()
	if not GearMarket.enabled(model.data):
		var result := _command("gear_enable", {})
		if not result.get("ok", false):
			_pause()
			ui.notify(str(result.get("message", "")))
			return
	ui.show_gear_panel(GearMarket.view(model.data, gear_shop, model.gear_sites), feedback)


func _gear_command(command: String, args: Dictionary) -> void:
	if screen != "gear_panel" or not GearMarket.COMMAND_FIELDS.has(command) or command == "gear_enable":
		return
	_refresh_gear_sites()
	var result := _command(command, args)
	_show_gear_panel(gear_shop, str(result.get("message", "")))


func _show_party(page: String, feedback := "") -> void:
	if not session_started or screen not in ["playing","party_wheel","party_folio"]:
		return
	_flush_simulation()
	world.set_active(false)
	screen = page
	var data: Dictionary = model.party_view()
	var figures := {}
	if page == "party_folio":
		for member: Dictionary in data.members:
			var uid := str(member.actor_uid)
			var figure_id := "marcus" if uid == TravelParty.FRIEND else TravelParty.local_id(model.data, uid)
			figures[uid] = world.get_cinematic_figure(figure_id)
	ui.show_party(page, data, figures, feedback)


func _party_command(command: String, args: Dictionary) -> void:
	if command != "choose_adult_path" and not TravelParty.COMMAND_FIELDS.has(command) and not Allegiance.COMMAND_FIELDS.has(command):
		return
	var uid := str(args.get("actor_uid", ""))
	var invite := command in ["party_invite","party_hire","party_mend"]
	if invite:
		if (screen != "village_dialog" or uid != "vil:" + village_npc) and (screen != "dialog" or village_npc != model.data.companion.id or uid != TravelParty.FRIEND):
			return
	elif screen not in ["party_wheel","party_folio"]:
		return
	var result := _command(command, args)
	var message := str(result.get("message", ""))
	if invite or (screen == "party_wheel" and result.get("ok", false)) or (command == "party_train" and result.get("ok", false)):
		_resume()
		ui.notify(message)
	elif screen == "party_folio":
		_show_party(screen, message)


func _invite_choice(uid: String) -> Dictionary:
	if model.data.world_state.get("party", {}).get("members", {}).get(uid, {}).get("status", "") == "active":
		return {}
	var person := TravelParty.resident(model.data, uid)
	if not person.is_empty() and (not person.alive or int(person.health) <= 0):
		return {}
	return {"id":"travel_together", "label":"Um persönliche Begleitung bitten", "command":"party_invite",
		"payload":{"actor_uid":uid}, "enabled":true, "reason":""}


func _show_village_panel(tab := "overview") -> void:
	if not session_started or not model.data.get("village", {}).get("enabled", false):
		return
	if screen not in ["playing", "village_panel", "paused"]:
		return
	village_tab = tab if tab in ["overview", "work", "people", "map"] else "overview"
	screen = "village_panel"
	world.set_active(false)
	world.clear_frontier_focus()
	ui.show_village_panel(_ui_state(), village_tab)


func _show_village_npc(npc_id: String) -> void:
	if screen != "playing" or not VillageLife.has_npc(model.data,npc_id):
		return
	if _partial_village and not _available_speaker(npc_id):
		_show_cast_notice()
		return
	model.set_player_position(world.get_player_position())
	model.capture_npc_observations()
	var at: Vector2 = VillageLife.actor_position(model.data, npc_id)
	var player: Vector3 = world.get_player_position()
	if Vector2(player.x, player.z).distance_to(at) > VillageLife.RANGE:
		ui.notify("Geh näher, um das Gespräch zu beginnen.")
		return
	if not VillageLife.relationship(model.data,npc_id).get("met",false):
		var result := _command("village_talk", {"npc_id":npc_id, "choice":"meet"})
		if not result.get("ok", false):
			return
	village_npc = npc_id
	screen = "village_dialog"
	world.set_active(false)
	world.focus_village_npc(npc_id)
	var dialog: Dictionary = _npc_dialog(npc_id)
	ui.show_village_dialog(dialog)
	_play_live_dialogue(str(dialog.get("text", "")), npc_id, world.get_cinematic_figure(npc_id))
	print("IMPERATHEN_VILLAGE_DIALOG: " + npc_id)


## The player steps up to two residents who are talking and joins in. Nothing
## is credited: it is a conversation, not a task.
func _show_village_talk(offer: Dictionary) -> void:
	if screen != "playing":
		return
	var first := str(offer.get("a", ""))
	var second := str(offer.get("b", ""))
	var names: Array = [_village_talk_name(first), _village_talk_name(second)]
	var dialog: Dictionary = VillageTalks.join_offer(str(offer.get("topic", "")), names[0], names[1])
	if dialog.is_empty():
		return
	_village_talk = {"a": first, "b": second, "topic": str(offer.get("topic", "")), "names": names}
	screen = "dialog"
	world.set_active(false)
	var choices: Array = []
	for reply: Dictionary in dialog.replies:
		choices.append({"label": str(reply.label), "action": "village_talk_reply", "payload": {"reply": str(reply.id)}, "enabled": true, "reason": ""})
	choices.append({"label": "Zuhören und weitergehen", "action": "resume", "enabled": true, "reason": ""})
	ui.show_dialog(str(dialog.title), str(dialog.text), choices)
	print("IMPERATHEN_VILLAGE_TALK_JOINED: %s %s %s" % [first, second, _village_talk.topic])


func _answer_village_talk(reply: String) -> void:
	if screen != "dialog" or _village_talk.is_empty():
		return
	var names: Array = _village_talk.names
	var said: Dictionary = VillageTalks.answer(str(_village_talk.topic), reply, names[0], names[1])
	if said.is_empty():
		return
	var speaker := str(_village_talk.a) if int(said.who) == 0 else str(_village_talk.b)
	_village_talk = {}
	ui.show_dialog(str(said.speaker), str(said.text), [{"label": "Weitergehen", "action": "resume", "enabled": true, "reason": ""}])
	_play_live_dialogue(str(said.text), speaker, world.get_cinematic_figure(speaker))
	print("IMPERATHEN_VILLAGE_TALK_ANSWERED: %s %s" % [speaker, reply])


func _village_talk_name(id: String) -> String:
	for resident: Dictionary in VillageLayout.RESIDENTS:
		if str(resident.id) == id:
			return str(resident.name)
	if VillageLife.NPCS.has(id):
		return str(VillageLife.NPCS[id].name)
	return id.capitalize()


func _village_command(command: String, args: Dictionary) -> void:
	if command.begins_with("village_investigation_") and (screen != "village_dialog" or village_npc != str(args.get("npc_id","decimus"))):
		return
	var political_choice := screen == "village_dialog" and village_npc == "decimus" and command in ["politics_help", "politics_audience"]
	if command in ["party_invite","party_hire"]:
		_party_command(command, args)
		return
	if not political_choice and (not command.begins_with("village_") or screen not in ["playing", "village_panel", "village_dialog"]):
		return
	var previous_screen := screen
	var result := _command(command, args)
	if screen in ["opening", "paused", "saved_life"]:
		return
	if previous_screen == "village_panel":
		var state := _ui_state()
		state["village_feedback"] = str(result.get("message", ""))
		ui.show_village_panel(state, village_tab)
	elif previous_screen == "village_dialog" and not village_npc.is_empty():
		world.focus_village_npc(village_npc)
		var dialog := _npc_dialog(village_npc)
		dialog["feedback"] = str(result.get("message", ""))
		ui.show_village_dialog(dialog)
		var said := str(dialog.get("text", ""))
		if result.get("ok", false) and str(args.get("action_id", "")) in ["i01_talk", "i01_help", "i01_yard"]:
			# The chosen morning is answered with Julia's recorded reaction.
			said = str(result.get("message", ""))
		_play_live_dialogue(said, village_npc, world.get_cinematic_figure(village_npc))


func _npc_dialog(npc_id: String) -> Dictionary:
	var dialog := VillageLife.dialogue(model.data, npc_id)
	# The neighbour errand has its own dialogue and choices. Opening it
	# should not prepend a daily greeting or offer the child a paid hire.
	var step := Childhood.current_step(model.data) if Childhood.enabled(model.data) else {}
	if str(step.get("npc", "")) == npc_id and step.get("id", "") in ["i02_basket", "i02_correct"]:
		return dialog
	if not Childhood.companion_specs(model.data).has(npc_id):
		dialog = _dialog_with_behavior(dialog, npc_id)
	if npc_id == "decimus" and VillageLife.relationship(model.data, npc_id).get("met", false):
		_append_political_choices(dialog, model.politics_view())
	if VillageLife.has_npc(model.data,npc_id) and not TravelParty.protected(model.data):
		var uid := "vil:" + npc_id
		var invite := _invite_choice(uid)
		if not invite.is_empty():
			var bond := VillageLife.relationship(model.data, npc_id)
			if (npc_id == "silvanus" and Childhood.enabled(model.data)) or TravelParty.willing_resident(model.data,uid):
				dialog.choices.append(invite)
			if npc_id in ["aurelia","varro"] and bond.get("met", false):
				var role := "Heilerin" if npc_id == "aurelia" else "Ortskundigen"
				# The offer says beforehand whether the contract can be made:
				# the wage, and for a child the father who has to agree to it.
				var contract := TravelParty.apply(model.data.duplicate(true), "party_hire", {"actor_uid":uid})
				dialog.choices.append({"id":"hire_specialist", "command":"party_hire",
					"label":"Als %s anwerben · 2 Denare pro Tag" % role, "payload":{"actor_uid":uid},
					"enabled":bool(contract.get("ok", false)), "reason":"" if contract.get("ok", false) else str(contract.get("message", ""))})
	return dialog


func _append_political_choices(dialog: Dictionary, politics: Dictionary) -> void:
	if not bool(politics.get("can_discuss", false)) or dialog.is_empty():
		return
	var choices: Array = dialog.get("choices", [])
	for option: Dictionary in politics.get("options", []):
		if option.command not in ["politics_help", "politics_audience"]:
			continue
		var args: Dictionary = option.get("args", {})
		choices.append({"id": str(option.command) + "_" + str(args.get("route", "")),
			"command": option.command, "payload": args, "label": option.label,
			"enabled": option.enabled, "reason": option.get("reason", "")})
	dialog["choices"] = choices
	var recommendation: Dictionary = politics.get("recommendation", {})
	if recommendation.is_empty():
		dialog["text"] += "\n\nAm Südweg ist eine Bohle locker. Ich brauche Holz für die Reparatur. Wenn du keins hast, schau vom festen Rand aus nach, wo die Auflage fehlt."
	else:
		dialog["text"] += "\n\nDeine Hilfe steht auf meiner Tafel. Meine Empfehlung bleibt. Wenn du erwachsen bist, nehme ich mir Zeit für dein Anliegen."


func _show_council_records() -> void:
	if not _live_dialogue_screen.is_empty() or not _mission_notice_text.is_empty():
		_stop_opening_voice()
	var politics: Dictionary = model.politics_view()
	var recommendation: Dictionary = politics.get("recommendation", {})
	var text := "Südweg · Prüfen, ob die Bohlen am Ablauf fest aufliegen."
	if not recommendation.is_empty():
		var note := "Vier Holzstücke zur Ausbesserung übernommen." if recommendation.route == "wood" else "Meldung über die ausgespülte Auflage angenommen."
		text = "%s\n\nSüdweg · %s\nPersönliche Empfehlung von Decimus vermerkt." % [recommendation.date, note]
		if not str(politics.get("learning", "")).is_empty():
			text += "\nAus der Dorfhilfe gelernt · " + str(politics.learning)
	var reports := HarborStory.reports(model.data)
	if not reports.is_empty():
		text += "\n\nNachrichten für Valdora\n" + "\n".join(reports)
	village_npc = ""
	screen = "village_dialog"
	world.set_active(false)
	ui.show_village_dialog({"title": "Amtstafel · Ratstube von Valdora", "text": text, "choices": []})


func _dialog_with_behavior(original: Dictionary, npc_id: String) -> Dictionary:
	var dialog: Dictionary = original.duplicate(true)
	var behavior: Dictionary = NpcBehavior.view(model.data, npc_id)
	var greeting := str(behavior.get("greeting", ""))
	if not greeting.is_empty() and not dialog.is_empty():
		dialog["text"] = greeting + "\n\n" + str(dialog.get("text", ""))
	return dialog


func _show_frontier(npc_id: String) -> void:
	if screen != "playing":
		return
	if _partial_village and not _available_speaker(npc_id):
		_show_cast_notice()
		return
	var dialog: Dictionary = {} if Childhood.enabled(model.data) else model.get_frontier_dialog(npc_id)
	if dialog.is_empty():
		var person: Dictionary = world.get_frontier_npc_info(npc_id)
		if person.is_empty():
			return
		var delta: Vector3 = world.get_player_position() - world.get_frontier_npc_position(npc_id)
		if Vector2(delta.x, delta.z).length() > 3.0:
			ui.notify("Geh näher, um das Gespräch zu beginnen.")
			return
		dialog = {"npc_id": npc_id, "title": "%s · %s" % [person.get("name", "Dorfbewohner"), person.get("occupation", "")], "text": str(person.get("greeting", "Guten Tag. Auf dem Markt erfährst du, was unser Dorf bewegt.")), "choices": []}
	else:
		var result := _command("frontier_talk", {"npc_id": npc_id})
		if not result.get("ok", false):
			return
		dialog = model.get_frontier_dialog(npc_id)
	frontier_npc = npc_id
	screen = "frontier_dialog"
	world.set_active(false)
	world.focus_frontier_npc(npc_id)
	var shown: Dictionary = _dialog_with_behavior(dialog, npc_id)
	ui.show_frontier_dialog(shown)
	_play_live_dialogue(str(shown.get("text", "")), npc_id, world._gaze_dialog_actor)
	print("IMPERATHEN_FRONTIER_DIALOG: " + npc_id)


func _choose_frontier(payload: Dictionary) -> void:
	if screen != "frontier_dialog" or frontier_npc.is_empty():
		return
	if payload.get("npc_id") != frontier_npc or not payload.get("choice") is String:
		ui.notify("Diese Antwort gehört nicht zum geöffneten Gespräch.")
		return
	_command("frontier_choice", {"npc_id": frontier_npc, "choice": payload.choice})
	var dialog: Dictionary = model.get_frontier_dialog(frontier_npc)
	if dialog.is_empty():
		_resume()
	else:
		var shown: Dictionary = _dialog_with_behavior(dialog, frontier_npc)
		ui.show_frontier_dialog(shown)
		_play_live_dialogue(str(shown.get("text", "")), frontier_npc, world._gaze_dialog_actor)


func _show_companion() -> void:
	var companion: Dictionary = model.data.get("companion", {})
	var childhood_view: Dictionary = Childhood.view(model.data)
	var stage := str(childhood_view.get("stage", ""))
	if Childhood.enabled(model.data) and stage in ["i03_marcus", "i03_farewell"]:
		# I-03 VID-A / VID-C start when the boy actually reaches Marcus. No
		# film, reward or stand-in while Marcus is absent or out of reach.
		model.capture_npc_observations()
		var first_option := "i03_together" if stage == "i03_marcus" else "i03_home_apart"
		var blocked := Childhood.i03_reason(model.data, first_option)
		if not blocked.is_empty():
			ui.notify(blocked)
			return
		var film: Dictionary = I03Film.vid_a(model.data, Childhood.i03_ctx(model.data)) if stage == "i03_marcus" else I03Film.vid_c(model.data, Childhood.i03_ctx(model.data))
		_begin_opening(film)
		return
	if Childhood.enabled(model.data) and not companion.get("met", false) and str(model.data.village.childhood.screenplay.get("i03s", "")) == "pending" and not str(model.data.village.childhood.screenplay.get("i03_route", "")).is_empty():
		# During the errand Marcus has his own business; he only says where he is headed.
		model.capture_npc_observations()
		var boy_at: Vector3 = world.get_player_position()
		var friend_at: Vector3 = world._companion.global_position
		if Vector2(boy_at.x-friend_at.x, boy_at.z-friend_at.z).length() > Childhood.NPC_RANGE or not world._companion.visible:
			ui.notify("Geh näher zu Marcus, um mit ihm zu sprechen.")
			return
		screen = "dialog"
		world.set_active(false)
		world.focus_companion_gaze()
		var phrase: String = "»Erst das Salz. Wir sehen uns an Cassias Stand.«"
		ui.show_dialog("Marcus · auf dem Weg zum Markt", phrase, [{"label":"Weitergehen", "action":"resume", "enabled":true, "reason":""}])
		_play_live_dialogue(phrase, "marcus", world.get_cinematic_figure("marcus"))
		return
	if Childhood.enabled(model.data) and not companion.get("met", false):
		# Before I-03 Marcus only greets. The former hut dialogue ("4 Holz
		# teilen") belongs to legacy careers and never sets a companion choice.
		model.capture_npc_observations()
		var here: Vector3 = world.get_player_position()
		var marcus_at: Vector3 = world._companion.global_position
		if Vector2(here.x-marcus_at.x, here.z-marcus_at.z).length() > Childhood.NPC_RANGE or not world._companion.visible:
			ui.notify("Geh näher zu Marcus, um mit ihm zu sprechen.")
			return
		screen = "dialog"
		world.set_active(false)
		var greeting_choices: Array = []
		var greeting := "»Morgen! Ich muss weiter, der Eimer wartet nicht.«"
		if I01.contact_open(model.data, "marcus"):
			greeting = I01.contact_line("marcus")
			var why := Childhood.i01_reason(model.data, "i01_contact_marcus")
			greeting_choices.append({"label":"Kurz zuhören und antworten", "action":"i01_contact_marcus", "enabled":why.is_empty(), "reason":why})
		greeting_choices.append({"label":"Weitergehen", "action":"resume", "enabled":true, "reason":""})
		world.focus_companion_gaze()
		ui.show_dialog("Marcus · am Brunnen", greeting, greeting_choices)
		_play_live_dialogue(greeting, "marcus", world.get_cinematic_figure("marcus"))
		return
	if companion.get("met", false):
		model.capture_npc_observations()
		var player: Vector3 = world.get_player_position()
		var at: Vector3 = world._companion.global_position
		if Vector2(player.x-at.x, player.z-at.z).length() > Childhood.NPC_RANGE or not world._companion.visible:
			ui.notify("Geh näher, um das Gespräch zu beginnen.")
			return
		var authored := Childhood.companion_dialogue(model.data, "marcus") if Childhood.enabled(model.data) else {"title":Origins.PEOPLES[model.data.origin_id].companion,"text":OpeningStory.companion_reply(model.data)}
		if authored.is_empty():
			authored = {"title":"Marcus · Valdora", "text":"»Was hast du heute vor?«"}
		var options := []
		var invite := _invite_choice(TravelParty.FRIEND)
		var mending := TravelParty.mending_choice(model.data)
		if not mending.is_empty() and not TravelParty.protected(model.data):
			# Kreative spätere Gesprächsoption. Die ursprünglichen I-03-Zeilen
			# und die dokumentierte Entscheidung bleiben im Drehbuch erhalten.
			var line := "»Mein Tragegestell ist gebrochen. Wenn du mir helfen willst, brauche ich zwei Streben.«"
			var label := "Hilfe beim Tragegestell zusagen"
			if mending == "deliver":
				line = "»Hast du die zwei Holzstücke für unser Tragegestell?«"
				label = "Tragegestell gemeinsam reparieren · 2 Holz"
			authored.text += "\n\n" + line
			options.append({"label":label,"action":"party_command","payload":{"command":"party_mend","args":{"actor_uid":TravelParty.FRIEND,"step":mending}}})
			options.append({"label":"Gespräch beenden","action":"resume"})
		elif not invite.is_empty() and not TravelParty.protected(model.data):
			options.append({"label":invite.label,"action":"party_command","payload":{"command":invite.command,"args":invite.payload}})
			options.append({"label":"Gespräch beenden","action":"resume"})
		screen = "dialog"
		village_npc = str(companion.id)
		world.set_active(false)
		world.focus_companion_gaze()
		world._companion.get_node("Figure").set_conversation_focus(true)
		ui.show_dialog(str(authored.title), str(authored.text), options)
		if model.data.origin_id == "italia":
			_play_live_dialogue(str(authored.text), "marcus", world.get_cinematic_figure("marcus"))
		return
	screen = "dialog"
	world.set_active(false)
	world.focus_companion_gaze()
	var dialogue: Dictionary = OpeningStory.companion_dialog(model.data)
	ui.show_dialog(str(dialogue.title), str(dialogue.text), dialogue.choices)
	if model.data.origin_id == "italia":
		_play_live_dialogue(str(dialogue.text), "marcus", world.get_cinematic_figure("marcus"))


func _begin_opening(sequence: Dictionary, start_index: int = 0) -> void:
	# Play -> film (and one film into the next) hands the room over like
	# film -> play: the world going quiet and the film taking the room are
	# applied together, so eaves and hearth never stop and restart in between.
	var room: Node = world.room_sound if is_instance_valid(world) and is_instance_valid(world.room_sound) else null
	if room != null:
		room.begin_handover()
	_begin_opening_now(sequence, start_index)
	if is_instance_valid(room):
		room.end_handover()


func _begin_opening_now(sequence: Dictionary, start_index: int) -> void:
	if _partial_village:
		for beat: Dictionary in sequence.get("beats", []):
			var id := str(beat.get("actor_id", ""))
			if id not in ["", "chronik", "player", "marcus"] and not _available_speaker(id):
				_hold_loaded_scene()
				return
	_release_opening()
	if sequence.get("beats", []).is_empty():
		screen = "playing"
		_resume()
		return
	frontier_npc = ""
	world.clear_frontier_focus()
	opening_sequence = sequence.duplicate(true)
	var beats: Array = opening_sequence.beats
	beats.append({"id": "objective_handoff", "shot_id": "player", "speaker": "", "role": "",
		"text": str(sequence.get("objective_text", "")), "duration": 0.0,
		"chapter": str(sequence.get("title", "")), "location": str(sequence.get("location", "")),
		"objective": true, "final": true,
		"objective_title": str(sequence.get("objective_title", "Dein nächster Schritt")),
		"objective_text": str(sequence.get("objective_text", "")),
		"advance_label": str(sequence.get("handoff_label","Weiter nach Valdora" if str(sequence.get("id","")) == "i00_aquileia" else ("Zur Ausbildung" if int(model.data.player.age) >= 18 else "Selbst spielen")))})
	screen = "opening"
	mode = "person"
	world.set_mode(mode)
	world.set_active(false)
	world.set_build_mode(false)
	world.prepare_cinematic_camera()
	ui.show_cinematic()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var preferences: Dictionary = ui.opening_preferences()
	opening_manual = bool(preferences.get("manual_reading", false))
	opening_index = clampi(start_index, 0, beats.size() - 1)
	opening_paused = false
	opening_checkpoint_failed = false
	opening_director = OpeningDirector.new()
	add_child(opening_director)
	opening_director.setup(world)
	opening_overlay = OpeningOverlay.new()
	add_child(opening_overlay)
	opening_overlay.configure(preferences)
	opening_overlay.advance_requested.connect(_opening_next)
	opening_overlay.pause_requested.connect(func(): _opening_set_paused(not opening_paused))
	opening_overlay.skip_requested.connect(_opening_skip)
	opening_overlay.reading_mode_changed.connect(_opening_reading_changed)
	opening_overlay.choice_requested.connect(_opening_choose)
	# A fresh I-00 opens on the halted title legion and cuts to the standing
	# 3D formation; its film clock starts after the bridge (Regie A).
	if opening_index == 0 and str(opening_sequence.id) == "i00_aquileia" and opening_director.begin_intro_bridge(bool(preferences.get("reduce_motion", false))):
		opening_bridge_elapsed = 0.0
		# Picture only, through the overlay's existing silent presentation, so
		# Back, Pause, Weiter and Überspringen work during the bridge too. No
		# beat is added: the sequence, its IDs and checkpoints are unchanged.
		var first: Dictionary = opening_sequence.beats[0]
		opening_overlay.present({"id": "", "silent": true, "speaker": "", "text": "",
			"chapter": str(first.get("chapter", "")), "location": str(first.get("location", ""))}, 0, beats.size())
		opening_overlay.set_progress(0.0)
		opening_director.set_paused(opening_paused)
	else:
		_opening_present()
	print("IMPERATHEN_OPENING_STARTED " + str(opening_sequence.id))


func _opening_present() -> void:
	if screen != "opening" or not is_instance_valid(opening_overlay):
		return
	var beat: Dictionary = opening_sequence.beats[opening_index]
	if is_instance_valid(world.i01_props) and (opening_sequence.id != I01Film.VID_B or opening_index > 0):
		world.i01_props.settle_film_pour()
	if is_instance_valid(world.room_sound):
		world.room_sound.set_film_active(str(opening_sequence.id) in [I01Film.VID_A, I01Film.VID_B])
	if bool(beat.get("await_choice", false)) and not _film_choice_open(beat) and opening_index < opening_sequence.beats.size() - 1:
		# Resumed after the choice was committed: never offer or commit it twice.
		opening_index += 1
		_opening_present()
		return
	opening_elapsed = 0.0
	var shown: Dictionary = beat.duplicate(true)
	shown["choice_open"] = _film_choice_open(beat)
	opening_overlay.present(shown, opening_index, opening_sequence.beats.size())
	opening_overlay.set_paused(opening_paused)
	_last_character_view.clear()
	if bool(beat.get("final",false)) and opening_sequence.id != "i00_aquileia" and opening_director.active and not ui.opening_preferences().reduce_motion:
		var lens: Camera3D = opening_director.camera
		if is_instance_valid(lens) and lens.global_position.distance_to(world.get_player_position()) < 6.0:
			_last_character_view = {"pose":lens.global_transform,"fov":lens.fov}
	var cut := _beat_cut(beat, 0.0)
	# Materialize the actual close rig before the speech driver takes references.
	opening_director.prepare_cinematic_cast(str(cut.shot_id), str(cut.actor_id))
	opening_director.prepare_cinematic_cast(str(cut.shot_id), str(beat.get("speaker_id", "")))
	_update_opening_voice(beat)
	opening_director.mission_actor_id = str(cut.actor_id)
	opening_director.focus_key = str(beat.get("anchor", ""))
	_start_film_cues(beat)
	if is_instance_valid(world):
		# A jump or reload lands on the same body as an unbroken viewing.
		if opening_sequence.id == I01Film.VID_A:
			world.sample_film_wake(str(beat.get("id", "")), 0.0)
			world.sample_film_turn(str(beat.get("id", "")), 0.0)
		else:
			world.settle_film_wake()
			world.settle_film_turn()
	opening_director.begin_beat(_film_line_actor(beat), str(beat.get("id", "")), _beat_seconds(beat), str(beat.get("line_id", "")))
	opening_director.play(str(cut.shot_id), maxf(0.1, _beat_seconds(beat) * float(cut.span)), bool(ui.opening_preferences().reduce_motion), 0.0)
	# One clock drives subtitle timing and camera travel. Reading mode can hold
	# the finished composition without skipping a sentence or simulating time.
	opening_director.set_process(false)
	opening_director.set_paused(opening_paused)
	if bool(beat.get("final", false)):
		opening_director.sample(str(cut.shot_id), 1.0, opening_elapsed)
		if not _last_character_view.is_empty():
			opening_director.camera.global_transform = _last_character_view.pose
			opening_director.camera.fov = _last_character_view.fov
			world.begin_story_camera_return(_last_character_view.pose,_last_character_view.fov)
		opening_overlay.set_progress(1.0)
	else:
		opening_overlay.set_progress(0.0)
	_write_opening_checkpoint(false)
	_log_opening_geometry.call_deferred()
	if bool(beat.get("final", false)) and bool(opening_sequence.get("auto_handoff", false)):
		# VID-A v4: the last framing is the start pose of play. No objective
		# card and no button; the camera returns from the film lens.
		_opening_finish()


func _update_opening_voice(beat: Dictionary) -> void:
	_stop_opening_voice()
	if bool(beat.get("silent", false)) or bool(beat.get("final", false)) or bool(beat.get("await_choice", false)):
		return
	var phrase := str(beat.get("text", ""))
	var speaker := str(beat.get("speaker", ""))
	var line := VoiceLines.find(phrase,speaker)
	if line.is_empty() or str(line.speaker_id) != VoiceLines.speaker_id(speaker):
		return
	var stream := VoiceLines.stream_for(line)
	if stream == null:
		return
	_bind_voice_face(world.get_cinematic_figure(str(line.speaker_id)))
	opening_voice.play(phrase, speaker)
	opening_voice.set_paused(opening_paused)
	opening_voice_duration = stream.get_length()


## Drives the speaker's mouth from the playing recording (film and room lines).
func _bind_voice_face(speaker_figure: Node3D) -> void:
	if is_instance_valid(speaker_figure):
		var face := FaceDriver.new()
		face.jaw_morph_gain = MESHY_JAW_MORPH_GAIN if str(speaker_figure.get("active_model_path")).begins_with("res://assets/meshy/characters/") else 1.0
		face.jaw_morph_cap = float(speaker_figure.call("face_jaw_cap")) if speaker_figure.has_method("face_jaw_cap") else 1.0
		face.blink_enabled = false
		face.process_priority = 20
		opening_voice.add_child(face)
		var bound: Dictionary = face.bind(speaker_figure)
		if bool(bound.mouth_output_bound):
			_claim_speech_face(speaker_figure, false)
			opening_voice.face = face
		else:
			face.set_process(false)
			face.queue_free()


## Only exact recorded phrases of the actual speaker may be played.
## Social status and dynamically generated paragraphs remain written text
## unless they themselves have an exact recording.
func _play_live_dialogue(text: String, speaker: String, figure: Node3D) -> void:
	if screen not in ["village_dialog", "frontier_dialog", "dialog"]:
		return
	if not is_instance_valid(figure) or not figure.is_visible_in_tree():
		_stop_opening_voice()
		return
	var sid: String = VoiceLines.speaker_id(speaker)
	var phrases: Array[String] = []
	var whole: Dictionary = VoiceLines.find(text, sid)
	if not whole.is_empty() and VoiceLines.stream_for(whole) != null and not VoiceLines.viseme_track(whole).is_empty():
		phrases.append(text)
	else:
		for paragraph: String in text.split("\n\n", false):
			var line: Dictionary = VoiceLines.find(paragraph, sid)
			if not line.is_empty() and VoiceLines.stream_for(line) != null and not VoiceLines.viseme_track(line).is_empty():
				phrases.append(paragraph)
	var identity: String = sid + ":" + JSON.stringify(phrases).sha256_text()
	if _live_dialogue_screen == screen and _live_dialogue_key == identity and _live_dialogue_figure == figure:
		return
	_stop_opening_voice()
	if phrases.is_empty():
		return
	_live_dialogue_screen = screen
	_live_dialogue_key = identity
	_live_dialogue_speaker = sid
	_live_dialogue_figure = figure
	_live_dialogue_queue.assign(phrases)
	# Keep exactly this speaking original actor at its authored near tier.
	# The film's pre-existing LOD ownership is never taken away.
	_claim_speech_face(figure, true)
	opening_voice.set_paused(false)
	_advance_live_dialogue()
	# One exact recording of the whole line: the subtitle follows its length.
	if phrases.size() == 1 and phrases[0] == text:
		var stream: AudioStream = VoiceLines.stream_for(whole)
		if stream != null:
			ui.pace_dialogue_line(stream.get_length())


func _claim_speech_face(figure: Node3D, near_detail: bool) -> void:
	if not is_instance_valid(figure):
		return
	_speech_face_figure = figure
	if near_detail and figure.has_method("set_cinematic_detail") and not bool(figure.get("_cinematic_detail")):
		_speech_forced_detail = true
		figure.set_cinematic_detail(true)
	if figure.has_method("_set_speech_mouth_authority"):
		figure._set_speech_mouth_authority(true)


func _release_speech_face() -> void:
	if is_instance_valid(_speech_face_figure):
		if _speech_face_figure.has_method("_set_speech_mouth_authority"):
			_speech_face_figure._set_speech_mouth_authority(false)
		if _speech_forced_detail and _speech_face_figure.has_method("set_cinematic_detail"):
			_speech_face_figure.set_cinematic_detail(false)
	_speech_face_figure = null
	_speech_forced_detail = false


func _bind_live_voice_face() -> void:
	if not is_instance_valid(_live_dialogue_figure):
		return
	# All callers supply the existing VillagePerson figure. Its imported body
	# may change on a LOD switch; never retain the previous body's face.
	var body: Node3D = _live_dialogue_figure.get("body") as Node3D
	if not is_instance_valid(body):
		body = _live_dialogue_figure
	if _live_dialogue_body == body and is_instance_valid(opening_voice.face):
		return
	if is_instance_valid(opening_voice.face):
		opening_voice.face.clear()
		opening_voice.face.set_process(false)
		opening_voice.face.queue_free()
		opening_voice.face = null
	_live_dialogue_body = body
	var face := FaceDriver.new()
	face.jaw_morph_gain = MESHY_JAW_MORPH_GAIN if str(_live_dialogue_figure.get("active_model_path")).begins_with("res://assets/meshy/characters/") else 1.0
	face.jaw_morph_cap = float(_live_dialogue_figure.call("face_jaw_cap")) if is_instance_valid(_live_dialogue_figure) and _live_dialogue_figure.has_method("face_jaw_cap") else 1.0
	face.blink_enabled = false
	face.process_priority = 20
	opening_voice.add_child(face)
	var bound: Dictionary = face.bind(body)
	if not bool(bound.mouth_output_bound):
		# A blinking or cloth-only model is not a speaking face. Preserve the
		# audio/subtitles and explicitly report that facial output is missing.
		if opening_voice.is_active():
			opening_voice.current["mouth_output_bound"] = false
		face.set_process(false)
		face.queue_free()
		return
	opening_voice.face = face
	if opening_voice.is_active():
		var entry: Dictionary = VoiceLines.find_line_id(str(opening_voice.current.get("line_id","")))
		face.set_track(VoiceLines.viseme_track(entry), opening_voice.clock)
		opening_voice.current["mouth_output_bound"] = face._has_mouth_outputs()


func _advance_live_dialogue() -> void:
	if _live_dialogue_screen.is_empty():
		return
	if screen != _live_dialogue_screen or not is_instance_valid(_live_dialogue_figure) or not _live_dialogue_figure.is_visible_in_tree():
		_stop_opening_voice()
		return
	if _live_dialogue_paused:
		return
	if opening_voice.is_active():
		if _live_dialogue_body != _live_dialogue_figure.get("body"):
			_bind_live_voice_face()
		var seconds: float = maxf(opening_voice.clock(),0.0)
		var length: float = opening_voice._duration
		var cue_id: String = str(opening_voice.current.get("line_id","")).to_lower()
		for actor: Node3D in [_live_dialogue_figure,world.get_cinematic_figure("player")]:
			if is_instance_valid(actor) and actor.has_method("sample_dialogue_performance"):
				if actor.sample_dialogue_performance(actor==_live_dialogue_figure,cue_id,seconds,length) and not _live_performers.has(actor):
					_live_performers.append(actor)
		return
	if _live_dialogue_queue.is_empty():
		_rest_live_performers()
		if is_instance_valid(opening_voice.face):
			opening_voice.face.clear()
			opening_voice.face.set_process(false)
			opening_voice.face.queue_free()
			opening_voice.face = null
		return
	_bind_live_voice_face()
	var phrase: String = _live_dialogue_queue.pop_front()
	opening_voice.play(phrase, _live_dialogue_speaker)


## A successful non-cinematic mission result can already have an exact
## Chronik recording. Play that confirmed message only after persistence;
## never replay a stale authored result instead of a branch's actual outcome.
func _play_mission_notice(message: String, previous: Dictionary, following: Dictionary) -> void:
	if screen != "playing" or message.is_empty() or previous.is_empty() or previous.get("id","") == following.get("id",""):
		return
	if not _mission_notice_text.is_empty():
		_stop_opening_voice()
	if opening_voice.is_active():
		# Do not steal the established film or character conversation channel.
		return
	var entry: Dictionary = VoiceLines.find(message,"Chronik")
	if entry.is_empty() or entry.get("speaker_id") != "narrator":
		return
	var stream: AudioStream = VoiceLines.stream_for(entry)
	if stream == null:
		return
	_stop_opening_voice()
	_mission_notice_text = message
	# Existing notice is the subtitle, held for the complete original recording.
	ui._show_notice(message,stream.get_length())
	opening_voice.set_paused(false)
	opening_voice.play(message,"Chronik")


## A recorded line spoken in the world (Raumzeile): voice, mouth and the
## notice as subtitle, without locking input. Only the exact recording of the
## actual speaker plays; otherwise the ordinary notice text stays silent.
func _play_room_line(text: String, speaker: String) -> bool:
	if screen != "playing" or text.is_empty():
		return false
	var entry: Dictionary = VoiceLines.find(text, speaker)
	if entry.is_empty() or str(entry.get("speaker_id", "")) != VoiceLines.speaker_id(speaker):
		return false
	var stream: AudioStream = VoiceLines.stream_for(entry)
	if stream == null:
		return false
	_stop_opening_voice()
	_mission_notice_text = text
	ui._show_notice(text, stream.get_length())
	_bind_voice_face(world.get_cinematic_figure(str(entry.speaker_id)))
	opening_voice.set_paused(false)
	opening_voice.play(text, speaker)
	return true


func _advance_mission_notice() -> void:
	if _mission_notice_text.is_empty():
		return
	if screen != "playing" or not opening_voice.is_active() or not is_instance_valid(ui) or not is_instance_valid(ui._toast_label) or ui._toast_label.text != _mission_notice_text:
		_stop_opening_voice()


func _rest_live_performers() -> void:
	for actor in _live_performers:
		if is_instance_valid(actor):
			actor.reset_motion()
	_live_performers.clear()


func _stop_opening_voice() -> void:
	_rest_live_performers()
	opening_voice.stop()
	_mission_notice_text = ""
	if is_instance_valid(opening_voice.face):
		opening_voice.face.set_process(false)
		opening_voice.face.queue_free()
		opening_voice.face = null
	_release_speech_face()
	opening_voice_duration = 0.0
	_live_dialogue_screen = ""
	_live_dialogue_key = ""
	_live_dialogue_speaker = ""
	_live_dialogue_queue.clear()
	_live_dialogue_figure = null
	_live_dialogue_body = null
	_live_dialogue_paused = false


func _opening_process(delta: float) -> void:
	if opening_paused or not is_instance_valid(opening_overlay):
		return
	if opening_bridge_elapsed >= 0.0:
		opening_bridge_elapsed += maxf(0.0, delta)
		if opening_bridge_elapsed >= OpeningDirector.INTRO_BRIDGE_SECONDS:
			_end_intro_bridge()
		else:
			opening_director.sample_intro_bridge(opening_bridge_elapsed)
		return
	var beat: Dictionary = opening_sequence.beats[opening_index]
	if bool(beat.get("final", false)):
		return
	var duration := _beat_seconds(beat)
	opening_elapsed = minf(duration, opening_elapsed + maxf(0.0, delta))
	_fire_film_cues(beat, opening_elapsed)
	if opening_sequence.id == I01Film.VID_A and is_instance_valid(world):
		world.sample_film_wake(str(beat.get("id", "")), opening_elapsed)
		world.sample_film_turn(str(beat.get("id", "")), opening_elapsed)
	if opening_sequence.id == I01Film.VID_B and opening_index == 0 and is_instance_valid(world.i01_props):
		world.i01_props.sample_film_pour(opening_elapsed)
	var cut := _beat_cut(beat, opening_elapsed / duration)
	if str(cut.shot_id) != opening_director.shot_id or str(cut.actor_id) != opening_director.mission_actor_id:
		# A cut inside the line (reaction shot): same clock, new composition.
		opening_director.mission_actor_id = str(cut.actor_id)
		# Sample the correct shot fraction and absolute line time immediately;
		# do not introduce a transient zero-phase pose at the cut.
		opening_director.play(str(cut.shot_id), maxf(0.1, duration * float(cut.span)), bool(ui.opening_preferences().reduce_motion), opening_elapsed, float(cut.local))
		opening_director.set_paused(opening_paused)
	else:
		opening_director.sample(str(cut.shot_id), float(cut.local), opening_elapsed)
	opening_overlay.set_progress(opening_elapsed / duration)
	# AwaitChoice holds only this scene (HB S. 29); the composition stays.
	# Silent pauses carry no sentence, so reading mode does not hold them.
	if opening_elapsed >= duration and (not opening_manual or bool(beat.get("silent", false))) and not _film_choice_open(beat):
		_opening_next()


## Beat length on the film clock: authored minimum or the recording, plus an
## authored hold after the recording (VID-A v4) instead of the reading time.
func _beat_seconds(beat: Dictionary) -> float:
	var hold := float(beat.get("hold", 0.0)) if opening_voice_duration > 0.0 else 0.0
	return maxf(0.1, maxf(float(beat.duration), opening_voice_duration + hold))


## A beat's cues (VID-A v4): room sound changes and single sounds on the beat
## clock; gazes are sampled by the director. Entering a beat first applies the
## end state of every earlier cue, so a skip, jump or reload lands on the same
## hammer, knife and gaze as an unbroken viewing.
func _start_film_cues(beat: Dictionary) -> void:
	_film_cue_cursor = 0
	var cues: Array = beat.get("cues", [])
	var state := I01Film.cue_state(opening_sequence, opening_index)
	if is_instance_valid(opening_director):
		opening_director.set_film_cues(cues, state.gaze)
	for who: String in state.mood:
		_film_face_mood(who, str(state.mood[who]))
	if not is_instance_valid(world) or not is_instance_valid(world.room_sound):
		return
	if not str(state.hammer).is_empty():
		world.room_sound.set_hammer(str(state.hammer))
	if state.knife != null:
		world.room_sound.set_knife(bool(state.knife))
	_fire_film_cues(beat, 0.0)


func _fire_film_cues(beat: Dictionary, seconds: float) -> void:
	var cues: Array = beat.get("cues", [])
	while _film_cue_cursor < cues.size() and float(cues[_film_cue_cursor].get("at", 0.0)) <= seconds + 0.0001:
		var cue: Dictionary = cues[_film_cue_cursor]
		_film_cue_cursor += 1
		if str(cue.get("kind", "")) == "mood":
			_film_face_mood(str(cue.who), str(cue.mood))
			continue
		if not is_instance_valid(world) or not is_instance_valid(world.room_sound):
			continue
		match str(cue.get("kind", "")):
			"hammer":
				world.room_sound.set_hammer(str(cue.mode))
			"knife":
				world.room_sound.set_knife(bool(cue.on))
			"sfx":
				world.room_sound.play_event(str(cue.id), world.room_sound.PLACES.get(str(cue.get("place", ""))))
			"clip":
				var figure: Node3D = world.get_cinematic_figure(str(cue.who))
				if is_instance_valid(figure) and figure.has_method("can_play") and figure.can_play(str(cue.clip)):
					figure.cue(str(cue.clip))


## A film cue's feeling on a face (scripts/story/line_moods.gd): a silent
## reaction keeps it until a line or a later cue sets another.
func _film_face_mood(who: String, mood: String) -> void:
	var figure: Node3D = world.get_cinematic_figure(who) if is_instance_valid(world) else null
	if is_instance_valid(figure) and figure.has_method("set_face_mood"):
		figure.set_face_mood(mood)


## The shot of a beat at a normalized time. A beat may list "cuts"
## ([{at, shot_id, actor_id}], ascending "at" in 0..1) to change the shot size
## or show a reaction while the same line continues. Returns the shot, the
## actor it frames, the cut's share of the beat and the time inside the cut.
func _film_line_actor(beat: Dictionary) -> String:
	if bool(beat.get("silent",false)) or bool(beat.get("final",false)) or bool(beat.get("await_choice",false)):
		return ""
	var speaker := VoiceLines.speaker_id(str(beat.get("speaker_id",beat.get("speaker",""))))
	return "" if speaker in ["","narrator","player"] else speaker


func _film_actor_speaks(beat: Dictionary, actor_id: String) -> bool:
	var speaker := _film_line_actor(beat)
	return not speaker.is_empty() and (actor_id.is_empty() or VoiceLines.speaker_id(actor_id) == speaker)


func _beat_cut(beat: Dictionary, fraction: float) -> Dictionary:
	var result := {"shot_id":str(beat.shot_id), "actor_id":str(beat.get("actor_id", "")), "span":1.0, "local":clampf(fraction, 0.0, 1.0)}
	var cuts: Array = beat.get("cuts", [])
	if cuts.is_empty() or bool(ui.opening_preferences().reduce_motion):
		return result
	var begin := 0.0
	var finish := 1.0
	for index in cuts.size():
		var at := clampf(float(cuts[index].get("at", 0.0)), 0.0, 1.0)
		if fraction + 0.000001 < at:
			finish = at
			break
		begin = at
		finish = 1.0
		result.shot_id = str(cuts[index].get("shot_id", beat.shot_id))
		result.actor_id = str(cuts[index].get("actor_id", beat.get("actor_id", "")))
	result.span = maxf(0.02, finish - begin)
	result.local = clampf((fraction - begin) / float(result.span), 0.0, 1.0)
	return result


## Ends the title bridge and starts the first I-00 beat on its own clock.
func _end_intro_bridge() -> void:
	if opening_bridge_elapsed < 0.0:
		return
	opening_bridge_elapsed = -1.0
	if is_instance_valid(opening_director):
		opening_director.end_intro_bridge()
	_opening_present()


func _opening_next() -> void:
	if screen != "opening" or opening_paused:
		return
	if opening_bridge_elapsed >= 0.0:
		# Advance during the bridge shows the first line; it never skips it.
		_end_intro_bridge()
		return
	if _film_choice_open(opening_sequence.beats[opening_index]):
		return
	if opening_index >= opening_sequence.beats.size() - 1:
		_opening_finish()
		return
	opening_index += 1
	_opening_present()


func _opening_skip() -> void:
	if screen != "opening":
		return
	if opening_bridge_elapsed >= 0.0:
		opening_bridge_elapsed = -1.0
		if is_instance_valid(opening_director):
			opening_director.end_intro_bridge()
	# Skipping cinematics still explains the objective, then waits for the player.
	# An open decision is never skipped or made for the player (HB S. 29, T20).
	var target: int = opening_sequence.beats.size() - 1
	for index in range(opening_index, opening_sequence.beats.size()):
		if _film_choice_open(opening_sequence.beats[index]):
			target = index
			break
	opening_index = target
	opening_paused = false
	_opening_present()


func _film_choice_open(beat: Dictionary) -> bool:
	if not bool(beat.get("await_choice", false)) or not Childhood.enabled(model.data):
		return false
	return str(Childhood.current_step(model.data).get("id", "")) == str(beat.get("choice_step", ""))


## A film choice is committed by the same checked childhood transaction as the
## in-world dialogue. The following beats are rebuilt from the new state.
func _opening_choose(action_id: String) -> void:
	if screen != "opening" or opening_paused or opening_sequence.is_empty():
		return
	var beat: Dictionary = opening_sequence.beats[opening_index]
	if not _film_choice_open(beat):
		return
	var offered := false
	for option: Dictionary in beat.get("choices", []):
		offered = offered or str(option.get("action_id", "")) == action_id
	if not offered:
		return
	_film_committing = true
	var result := _command("village_childhood_action", {"action_id": action_id})
	_film_committing = false
	if not result.get("ok", false):
		if is_instance_valid(opening_overlay):
			opening_overlay.show_choice_feedback(str(result.get("message", "")))
		return
	var next_index := opening_index + 1
	var rebuilt := _film_sequence(str(opening_sequence.get("id", "")))
	if rebuilt.is_empty():
		_opening_finish()
		return
	_begin_opening(rebuilt, next_index)
	print("IMPERATHEN_FILM_CHOICE " + action_id)


func _film_sequence(sequence_id: String) -> Dictionary:
	if sequence_id == "childhood_home":
		return OpeningStory.childhood(model.data)
	if sequence_id == I01Film.VID_B:
		return I01Film.restore(model.data, sequence_id)
	if sequence_id in I03Film.IDS:
		return I03Film.restore(model.data, sequence_id, Childhood.i03_ctx(model.data))
	if sequence_id in I04Film.IDS:
		return I04Film.restore(model.data, sequence_id, Childhood.i04_ctx(model.data))
	return {}


func _opening_set_paused(value: bool) -> void:
	if screen != "opening":
		return
	opening_paused = value
	opening_voice.set_paused(value)
	if is_instance_valid(opening_overlay):
		opening_overlay.set_paused(value)
	if is_instance_valid(opening_director):
		opening_director.set_paused(value)
	_log_opening_geometry.call_deferred()


func _log_opening_geometry() -> void:
	if not OS.is_debug_build() or screen != "opening" or not is_inside_tree() or is_queued_for_deletion():
		return
	# Bound one-shot signals are disconnected when this node is freed.
	# An awaited coroutine would instead resume after scene destruction.
	var tree := get_tree()
	if not tree.process_frame.is_connected(_log_opening_geometry_next_frame):
		tree.process_frame.connect(_log_opening_geometry_next_frame, CONNECT_ONE_SHOT)


func _log_opening_geometry_next_frame() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or screen != "opening":
		return
	var tree := get_tree()
	if not tree.process_frame.is_connected(_emit_opening_geometry):
		tree.process_frame.connect(_emit_opening_geometry, CONNECT_ONE_SHOT)


func _emit_opening_geometry() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or screen != "opening" or not is_instance_valid(opening_overlay):
		return
	var buttons := {}
	for name_key: String in ["OpeningSkip", "OpeningAdvance", "OpeningPause"]:
		var button := opening_overlay.find_child(name_key, true, false) as Button
		if button != null and button.is_visible_in_tree():
			var point: Vector2 = get_viewport().get_screen_transform() * button.get_global_rect().get_center()
			buttons[name_key] = [point.x, point.y]
	print("IMPERATHEN_OPENING_READY " + JSON.stringify({"sequence": str(opening_sequence.id),
		"index": opening_index, "final": opening_index == opening_sequence.beats.size() - 1,
		"paused": opening_paused, "elapsed": opening_elapsed, "world_seconds": model.data.world_seconds,
		"companion_choice": model.data.companion.choice, "buttons": buttons}))


func _opening_reading_changed(value: bool) -> void:
	opening_manual = value
	ui.set_opening_reading(value)


func _write_opening_checkpoint(completed: bool) -> void:
	if _prologue_preview or opening_sequence.is_empty() or model == null:
		return
	var result := OpeningCheckpoint.write(str(model.data.world_id), str(opening_sequence.id), opening_index, completed, OpeningCheckpoint.PATH, _film_version(opening_sequence))
	opening_checkpoint_failed = result != OK


## Version of an I-01 film for its checkpoint; other films keep the plain record.
func _film_version(sequence: Dictionary) -> int:
	return int(sequence.get("version", 0)) if str(sequence.get("id", "")) in [I01Film.VID_A, I01Film.VID_B] else 0


func _restore_opening() -> bool:
	var checkpoint: Dictionary = OpeningCheckpoint.read(str(model.data.world_id))
	if checkpoint.is_empty() or bool(checkpoint.completed):
		return false
	var sequence: Dictionary = {}
	var sequence_id := str(checkpoint.sequence_id)
	if Childhood.enabled(model.data):
		if sequence_id == "i00_aquileia":
			sequence = OpeningStory.historical_prologue()
		elif sequence_id == "childhood_home":
			sequence = OpeningStory.childhood(model.data)
		elif sequence_id == I01Film.VID_B:
			sequence = I01Film.restore(model.data, sequence_id)
		elif sequence_id in I03Film.IDS:
			sequence = I03Film.restore(model.data, sequence_id, Childhood.i03_ctx(model.data))
		elif sequence_id in I04Film.IDS:
			sequence = I04Film.restore(model.data, sequence_id, Childhood.i04_ctx(model.data))
		elif sequence_id.begins_with(MissionCinematics.PREFIX):
			sequence = MissionCinematics.restore(model.data,sequence_id)
	else:
		sequence = OpeningStory.sequence(str(model.data.origin_id)) if int(model.data.player.age) < 18 else OpeningStory.adulthood(model.data)
	if sequence.is_empty() or str(sequence.id) != sequence_id:
		return false
	if int(checkpoint.index) > sequence.beats.size():
		return false
	var index := int(checkpoint.index)
	if _film_version(sequence) != int(checkpoint.get("sequence_version", 0)):
		# A beat index of an older film version: the film starts again; it
		# has written nothing into the campaign.
		index = 0
	_begin_opening(sequence, index)
	return true


func _opening_finish() -> void:
	if screen != "opening":
		return
	if _prologue_preview:
		_prologue_preview = false
		_show_menu()
		return
	var chain_to := str(opening_sequence.get("chain_to", ""))
	var finished_id := str(opening_sequence.get("id", ""))
	# The watch choice advances the objective inside the first film, where
	# the ordinary command-triggered transition is intentionally suppressed.
	if finished_id == I04Film.VID_A and chain_to == I04Film.VID_B and Childhood.enabled(model.data):
		if str(Childhood.current_step(model.data).get("id", "")) == "i04_topic":
			var next_film: Dictionary = _film_sequence(chain_to)
			if not next_film.is_empty():
				# Keep the old final beat recoverable until the next film's
				# own atomic checkpoint replaces it.
				_begin_opening(next_film)
				if opening_checkpoint_failed:
					ui.notify("Der Fortschritt der Schmiedeszene konnte nicht gespeichert werden. Beim Fortsetzen kann die letzte Übergabe erneut erscheinen.")
				print("IMPERATHEN_OPENING_CHAINED " + finished_id + " -> " + chain_to)
				return
	_write_opening_checkpoint(true)
	var checkpoint_failed := opening_checkpoint_failed
	var return_view := _last_character_view.duplicate()
	var to_childhood := chain_to == "childhood_home" and Childhood.enabled(model.data)
	# Film -> play: the film releases the room before the world resumes. One
	# hand-over keeps eaves and hearth running at their loop position; if the
	# resume ends elsewhere (menu, held scene) the room still falls silent.
	var room: Node = world.room_sound if not to_childhood and is_instance_valid(world) and is_instance_valid(world.room_sound) else null
	if room != null:
		room.begin_handover()
	_release_opening()
	if to_childhood:
		_begin_opening(OpeningStory.childhood(model.data))
		if checkpoint_failed:
			ui.notify("Der Prolog-Fortschritt konnte nicht gespeichert werden. Die Kindheitsszene läuft weiter; beim Fortsetzen kann der Prolog erneut erscheinen.")
		print("IMPERATHEN_OPENING_CHAINED " + finished_id + " -> childhood_home")
		return
	screen = "playing"
	_resume()
	if room != null:
		room.end_handover()
	if screen == "playing" and mode == "person" and not return_view.is_empty():
		world.begin_story_camera_return(return_view.pose,return_view.fov)
	if checkpoint_failed:
		ui.notify("Der Vorspann-Fortschritt konnte nicht gespeichert werden. Beim Fortsetzen kann die Szene erneut erscheinen.")
	print("IMPERATHEN_OPENING_COMPLETE")


func _release_opening() -> void:
	_last_character_view.clear()
	if not opening_sequence.is_empty() and is_instance_valid(world.i01_props):
		world.i01_props.settle_film_pour()
	if is_instance_valid(world):
		world.settle_film_wake()
		world.settle_film_turn()
	if is_instance_valid(world) and is_instance_valid(world.room_sound):
		world.room_sound.set_film_active(false)
	_stop_opening_voice()
	opening_bridge_elapsed = -1.0
	if is_instance_valid(opening_director):
		opening_director.finish()
		opening_director.queue_free()
	opening_director = null
	if is_instance_valid(opening_overlay):
		opening_overlay.finish()
		opening_overlay.queue_free()
	opening_overlay = null
	opening_sequence = {}
	opening_paused = false


func _check_special_dialog() -> void:
	if int(model.data.get("player", {}).get("health", 1)) <= 0:
		screen = "dialog"
		world.set_active(false)
		ui.show_dialog("Dein Weg endet hier", "Die Niederlage gehört zu diesem Lebenslauf. Du kannst zum Hauptmenü zurückkehren und ein neues Leben beginnen.", [{"label": "Zum Hauptmenü", "action": "death_menu"}])
		return
	var story: Dictionary = model.data.get("story", {})
	var choices: Array = story.get("choices", [])
	var story_id := str(story.get("id", JSON.stringify([story.get("title", ""), story.get("text", ""), choices]).sha256_text()))
	if not choices.is_empty() and story_id != last_story_id and not story_id.is_empty():
		last_story_id = story_id
		screen = "dialog"
		world.set_active(false)
		ui.show_dialog(str(story.get("title", "Deine Geschichte")), str(story.get("text", "")), choices)


func _setup_ambient() -> void:
	# Headless runs have no audio device. The dummy backend retains asynchronous
	# playback until its audio tick, so logic checks intentionally remain silent.
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	if not ResourceLoader.exists("res://assets/frontier_ambience.wav"):
		return
	var ambience := AudioStreamPlayer.new()
	ambience.name = "FrontierAmbience"
	ambience.stream = load("res://assets/frontier_ambience.wav")
	ambience.volume_db = -15.0
	AudioBuses.ensure_layout()
	ambience.bus = AudioBuses.AMBIENCE
	add_child(ambience)
	ambience.finished.connect(ambience.play)
	ambience.play()


func _exit_tree() -> void:
	if is_instance_valid(world) and world.get_parent() == null:
		world.free()
	var ambience := get_node_or_null("FrontierAmbience") as AudioStreamPlayer
	if ambience != null:
		ambience.stop()
		ambience.stream = null


func _log_menu_geometry() -> void:
	# Debug builds expose only this button's screen coordinates so Android smoke
	# checks can tap the actual laid-out control without guessed pixel positions.
	if not OS.is_debug_build() or screen != "menu" or not is_inside_tree() or is_queued_for_deletion():
		return
	var tree := get_tree()
	if not tree.process_frame.is_connected(_log_menu_geometry_next_frame):
		tree.process_frame.connect(_log_menu_geometry_next_frame, CONNECT_ONE_SHOT)


func _log_menu_geometry_next_frame() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or screen != "menu":
		return
	var tree := get_tree()
	if not tree.process_frame.is_connected(_emit_menu_geometry):
		tree.process_frame.connect(_emit_menu_geometry, CONNECT_ONE_SHOT)


func _emit_menu_geometry() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or screen != "menu":
		return
	var button := _find_start_button(ui)
	if button != null:
		var center := button.get_global_rect().get_center()
		var position := get_viewport().get_screen_transform() * center
		print("IMPERATHEN_MENU_READY " + JSON.stringify({"new_game": [position.x, position.y]}))


func _find_start_button(node: Node) -> Button:
	if node is Button and node.text == "Neues Leben":
		return node
	for child: Node in node.get_children():
		var found := _find_start_button(child)
		if found != null:
			return found
	return null


func _open_marcus_arena() -> void:
	if screen != "menu" or is_instance_valid(_marcus_arena):
		return
	if not MarcusModel.installed():
		ui.notify("Marcus’ Originalmodell ist in dieser Installation nicht vollständig.")
		return
	_marcus_arena = MarcusArenaScene.new()
	_marcus_arena.profile = ui.get_quality()
	_marcus_arena.leave_requested.connect(_leave_marcus_arena)
	world.set_active(false)
	world.hide()
	remove_child(world)
	ui.hide()
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	screen = "marcus_arena"
	add_child(_marcus_arena)


func _leave_marcus_arena() -> void:
	if not is_instance_valid(_marcus_arena):
		return
	remove_child(_marcus_arena)
	_marcus_arena.queue_free()
	_marcus_arena = null
	add_child(world)
	world.get_node("WorldCamera").current = true
	ui.process_mode = Node.PROCESS_MODE_INHERIT
	ui.show()
	_show_menu()


func _open_valley(demo: bool) -> void:
	if not demo and not ValleyScene.has_admitted_formation_cast():
		_show_cast_notice()
		return
	if valley != null:
		return
	if demo:
		if screen != "menu":
			return
	elif screen not in ["paused", "playing"] or not model.data.progress.skirmish_won or not model.data.story.choices.is_empty():
		ui.notify("Verteidige zuerst das Dorf und schließe die Folgeentscheidung ab.")
		return
	valley = ValleyScene.new()
	if demo:
		valley.set_tactical_overview(true)
		valley.message = "Formationsübersicht · Die Marken zeigen Position und Blickrichtung."
	valley.hud.requested.connect(func(action: String, arg: String):
		if action == "quality":
			ui.set_quality(arg)
	)
	if not demo and not model.data.valley.is_empty():
		if not valley.model.restore(model.data.valley.snapshot):
			valley.free()
			valley = null
			ui.notify("Das Talgefecht konnte nicht wiederhergestellt werden.")
			return
	if not demo:
		var appointment: String = valley.Rules.campaign_authority(model.data)
		valley.model.set_commander(appointment)
		valley.message = "Dir wird für diesen Einsatz die Passwache unterstellt." if appointment != "" else "Du beobachtest das Gefecht ohne eigenes Kommando."
	valley_demo = demo
	valley.profile = ui.get_quality()
	valley.leave_requested.connect(_leave_valley)
	valley.battle_finished.connect(_valley_finished)
	world.set_active(false)
	world.hide()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	ui.hide()
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	screen = "valley"
	autosave_elapsed = 0.0
	add_child(valley)


func _valley_finished() -> void:
	if not valley_demo:
		_save(false)


func _leave_valley() -> void:
	if not valley_demo and not _save(false).ok:
		valley.paused = true
		valley.message = "Speichern fehlgeschlagen. Bitte erneut versuchen."
		return
	var was_demo := valley_demo
	valley_demo = false
	remove_child(valley)
	valley.queue_free()
	valley = null
	world.process_mode = Node.PROCESS_MODE_INHERIT
	ui.process_mode = Node.PROCESS_MODE_INHERIT
	world.show()
	ui.show()
	world.get_node("WorldCamera").current = true
	if was_demo:
		_show_menu()
	else:
		_resume()


func _open_atlas(demo: bool) -> void:
	if atlas or (screen != "menu" if demo else screen not in ["paused","playing","saved_life"]):
		return
	atlas_return = screen
	atlas = AtlasScreen.new()
	atlas.demo = demo
	atlas.data = Seasons.new_game(ui.origin_id) if demo else model.data.strategy
	atlas.selected = atlas.data.home
	atlas.pass_status = "" if demo else model.data.valley.get("outcome","")
	atlas.young = not demo and model.data.player.age < 18
	if not demo:
		# One world state for the atlas: the date of the world clock and the
		# tribal situation of this save, which keeps living in frame budgets
		# while the atlas pauses the walkable world.
		atlas.time = model.world_time()
		atlas.tribes = model.data.tribes
		if atlas_return != "saved_life":
			atlas.tribes_pump = model.pump_tribes
	atlas.can_act = demo or (model.data.progress.skirmish_won and model.data.story.choices.is_empty() and not model.data.progress.career_terminal)
	world.hide()
	world.set_active(false)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	ui.hide()
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	screen = "atlas"
	atlas.leave_requested.connect(_leave_atlas)
	atlas.acted.connect(_act_atlas)
	add_child(atlas)


func _act_atlas(command: String,target: String) -> void:
	if not atlas or not atlas.can_act:
		return
	var result: Dictionary
	if atlas.demo:
		result = Seasons.act(atlas.data,command,target)
	else:
		var previous: Dictionary = model.data.duplicate(true) if atlas_return == "saved_life" else {}
		result = model.act_region(command,target)
		atlas.data = model.data.strategy
		atlas.time = model.world_time()
		if result.ok:
			# The detached atlas has no loaded village body whose position
			# could be saved. Persist only the actual authoritative state.
			var saved: Dictionary = model.save_game(SAVE_PATH) if atlas_return == "saved_life" else _save(false)
			if not saved.ok:
				if not previous.is_empty():
					model.data = previous
					atlas.data = model.data.strategy
					atlas.time = model.world_time()
					atlas.tribes = model.data.tribes
					result.message = str(saved.message)
				else:
					result.message += " " + saved.message
	atlas.refresh(result.message)


func _leave_atlas() -> void:
	if not atlas:
		return
	if not atlas.demo and atlas_return != "saved_life" and not _save(false).ok:
		atlas.refresh("Der Spielstand konnte nicht geschrieben werden.")
		return
	remove_child(atlas)
	atlas.queue_free()
	atlas = null
	world.show()
	world.process_mode = Node.PROCESS_MODE_INHERIT
	ui.process_mode = Node.PROCESS_MODE_INHERIT
	ui.show()
	if atlas_return == "saved_life":
		_show_saved_life()
	elif atlas_return == "menu":
		_show_menu()
	elif atlas_return == "paused":
		_pause()
	else:
		_resume()


func _can_visit_market() -> bool:
	var data: Dictionary = model.data
	if not data.get("village", {}).get("enabled", false) or data.progress.career_terminal:
		return false
	if TravelParty.protected(data) or not data.story.choices.is_empty():
		return false
	return not Childhood.enabled(data) or str(data.village.childhood.screenplay.get("i01", "")) in ["complete", "legacy"]


func _open_survey() -> void:
	if _survey!=null or screen not in ["menu","city_exploration"]: return
	if screen=="city_exploration":
		if _campaign_market_visit or not city_exploration.paused: return
		city_exploration.process_mode = Node.PROCESS_MODE_DISABLED
		city_exploration.hide()
		city_exploration._hud.hide()
	else:
		world.set_menu_flight(false)
		world.hide()
		ui.hide()
		ui.process_mode = Node.PROCESS_MODE_DISABLED
	_survey_return = screen
	screen = "regional_survey"
	_survey = RegionalSurvey.new()
	_survey.allow_city_walk = _survey_return=="menu" or city_exploration.outskirts!=null
	if _survey_return=="city_exploration" and city_exploration.outskirts!=null:
		var p := Vector2(city_exploration.player.position.x,city_exploration.player.position.z)
		_survey.first_place = "rome_farm" if p.distance_to(CityExploration.Outskirts.FARM)<150 else ("rome_quarry" if p.distance_to(CityExploration.Outskirts.QUARRY)<150 else "rome_forum")
	# This is a fixed museum date, never the default title-screen world's year.
	_survey.tribes = preload("res://scripts/domain/tribal_world.gd").new_state(58,"bc58_rhine")
	_survey.profile = world.get_quality_profile()
	_survey.leave_requested.connect(_leave_survey)
	_survey.walk_requested.connect(_walk_from_survey)
	add_child(_survey)

func _walk_from_survey(id: String) -> void:
	if not is_instance_valid(_survey) or not _survey.allow_city_walk or _survey.selected!=id or not id.begins_with("rome_"):
		return
	if not CityExploration.can_tour_architecture():
		_survey.caption.text = "Zum Gehen in Rom fehlt die Originalfigur oder die Stadtgeometrie."
		return
	_leave_survey()
	if screen=="menu":
		_open_city_exploration(false,false,true,id)
	elif not city_exploration.go_to_survey_place(id):
		city_exploration._market_message("Dieser Ortswechsel ist zurzeit nicht möglich.")

func _leave_survey() -> void:
	if not is_instance_valid(_survey): return
	remove_child(_survey)
	_survey.queue_free()
	_survey = null
	screen = _survey_return
	_survey_return = ""
	if screen=="city_exploration":
		city_exploration.show()
		city_exploration._hud.show()
		city_exploration.process_mode = Node.PROCESS_MODE_INHERIT
		city_exploration.set_paused(false)
	else:
		ui.process_mode = Node.PROCESS_MODE_INHERIT
		ui.show()
		_show_menu()

## Open the existing real asset workshop without replacing the main scene or
## starting a second campaign. Keep the parked world's lifecycle under Main.
func _open_world_workshop() -> void:
	if screen != "menu" or is_instance_valid(_world_workshop):
		return
	var candidate := WorldWorkshopScene.instantiate() as Node3D
	if candidate == null:
		ui.notify("Die Weltwerkstatt konnte nicht geöffnet werden.")
		return
	_world_workshop = candidate
	_workshop_paused_for_focus = false
	_world_workshop.return_requested.connect(_leave_world_workshop)
	world.set_active(false)
	world.hide()
	# Reuse the city lifecycle: parking the actual world outside the tree
	# removes its WorldEnvironment, lights, physics and camera authority.
	# Main's existing _exit_tree frees a detached world when closing the app.
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var old_camera := world.get_node("WorldCamera") as Camera3D
	old_camera.current = false
	remove_child(world)
	ui.hide()
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	screen = "world_workshop"
	add_child(_world_workshop)
	if not _world_workshop.load_error.is_empty():
		var reason: String = _world_workshop.load_error
		_leave_world_workshop()
		ui.notify(reason)
		return
	_world_workshop.set_quality(ui.get_quality())


func _leave_world_workshop() -> void:
	if not is_instance_valid(_world_workshop):
		return
	_world_workshop.controller.motion_paused = true
	_world_workshop.hide()
	_world_workshop.set_controls_visible(false)
	_world_workshop.process_mode = Node.PROCESS_MODE_DISABLED
	remove_child(_world_workshop)
	_world_workshop.queue_free()
	_world_workshop = null
	_workshop_paused_for_focus = false
	add_child(world)
	world.process_mode = Node.PROCESS_MODE_INHERIT
	ui.process_mode = Node.PROCESS_MODE_INHERIT
	world.show()
	ui.show()
	(world.get_node("WorldCamera") as Camera3D).current = true
	_show_menu()


func _show_harbor_routes() -> void:
	screen = "port_routes"
	world.set_active(false)
	var choices := []
	var cities: Array = HarborStory.CITIES.keys()
	var preference := ""
	if cities.has(_map_journey_intent):
		cities.erase(_map_journey_intent)
		cities.push_front(_map_journey_intent)
		preference = " Kartenwunsch: %s." % HarborStory.CITIES[_map_journey_intent].name
	for city: String in cities:
		var ready := HarborVisit.installed(city)
		choices.append({"label":HarborStory.CITIES[city].route,"action":"port_choose",
			"payload":{"city":city},"enabled":ready,"reason":"" if ready else "Die Originalbesetzung fehlt."})
	choices.append({"label":"Zum bisherigen Stadtmarkt","action":"port_market","enabled":CityExploration.has_admitted_public_cast(),"reason":"Die Marktbesetzung ist noch offen."})
	choices.append({"label":"Am Weidenhof bleiben","action":"resume","enabled":true,"reason":""})
	ui.show_dialog("Reisen vom Weidenhof","Die Fuhrleute nehmen dich auf ihrer Handelsfahrt mit."+preference,choices)


func _depart_harbor(city: String) -> void:
	if screen!="port_routes" or not world.at_waystation() or not HarborVisit.installed(city): return
	_flush_simulation()
	model.set_player_position(world.get_player_position())
	var ticket: Dictionary = model.execute_port("port_depart",{"city":city},SAVE_PATH)
	if not ticket.ok:
		ui.notify(str(ticket.message))
		return
	if not _map_journey_intent.is_empty():
		world.select_route("mission")
	_map_journey_intent = ""
	_start_harbor(city)


func _start_harbor(city: String) -> void:
	harbor = HarborVisit.new()
	add_child(harbor)
	screen = "port_visit"
	ui.hide()
	harbor.returned.connect(_close_harbor)
	harbor.open(self,city)


func _close_harbor() -> void:
	harbor.restore()
	harbor.queue_free()
	harbor = null
	ui.show()
	screen = "playing"
	_resume()


func _open_city_exploration(campaign_visit := false, from_road := false, imperial_visit := false, start_place := "") -> void:
	if campaign_visit and not CityExploration.has_admitted_public_cast():
		_show_cast_notice("Für den Kampagnenmarkt fehlen die individuellen Händler und Stadtbewohner.")
		return
	if not campaign_visit and not CityExploration.can_tour_architecture():
		_show_cast_notice("Für den Stadtrundgang fehlen die Stadtgeometrie oder das Originalmodell des Jungen.")
		return
	var passengers: Array[CharacterBody3D] = []
	if is_instance_valid(city_exploration):
		return
	if campaign_visit:
		if (screen != ("playing" if from_road else "paused")) or (from_road and not world.at_waystation()) or not session_started or not _can_visit_market():
			return
		if not _save(false).ok:
			return
		passengers = world._story_companions.departing_for_market(model.data, world.get_player_position())
		model.npc_observations = Callable()
	elif screen != "menu":
		return
	_campaign_market_visit = campaign_visit
	world.set_active(false)
	world.hide()
	# Hidden village bodies would otherwise obstruct the separate test city.
	remove_child(world)
	ui.hide()
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	city_exploration = CityExploration.new()
	city_exploration.architecture_only = not campaign_visit and not CityExploration.has_admitted_public_cast()
	city_exploration.profile = ui.get_quality()
	if campaign_visit:
		city_exploration.campaign = model
		city_exploration.party_visit.passengers = passengers
		city_exploration.campaign_path = SAVE_PATH
		city_exploration.world_jdn = int(model.data.calendar.clock.jdn)
		# The same authored monument is available in the persistent campaign
		# whenever the authoritative historical date permits it.
		city_exploration.use_flavian_kit = true
	elif imperial_visit:
		city_exploration.world_jdn = preload("res://scripts/domain/world_calendar.gd").to_jdn(100, 6, 1)
		city_exploration.with_outskirts = true
		city_exploration.use_flavian_kit = true
		# Starting at a chosen sight must not overwrite any saved walk.
		city_exploration.persist = start_place.is_empty()
		city_exploration.save_path = "user://imperathen_imperial_city_exploration.json"
		city_exploration.start_at_colosseum = start_place=="rome_arena"
	elif "--horse-test" in OS.get_cmdline_user_args():
		city_exploration.enable_riding_trial = true
		city_exploration.persist = false
	city_exploration.leave_requested.connect(_leave_city_exploration)
	city_exploration.landscape_requested.connect(_open_survey)
	city_exploration.story_requested.connect(_start_story_from_city)
	screen = "city_exploration"
	add_child(city_exploration)
	if not start_place.is_empty() and not city_exploration.start_at_colosseum and not city_exploration.go_to_survey_place(start_place):
		city_exploration._market_message("Dieser Ortswechsel ist zurzeit nicht möglich.")

func _start_story_from_city() -> void:
	if _campaign_market_visit:
		return
	# The city tour has its own save. Starting the campaign must go through
	# the normal confirmation and must never delete an existing life silently.
	_leave_city_exploration()
	_request_new_game()

func _leave_city_exploration() -> void:
	if not is_instance_valid(city_exploration):
		return
	city_exploration.party_visit.return_to_village()
	remove_child(city_exploration)
	city_exploration.queue_free()
	city_exploration = null
	add_child(world)
	ui.process_mode = Node.PROCESS_MODE_INHERIT
	ui.show()
	world.get_node("WorldCamera").current = true
	if _campaign_market_visit:
		model.npc_observations = world.npc_observations
		_campaign_market_visit = false
		world.show()
		_resume()
	else:
		_show_menu()
